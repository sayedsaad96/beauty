import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/plans/subscriptions_p1/domain/subscription_p1_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class SubscriptionP1Repository {
  Future<SubscriptionShellSnapshot> fetchEntitlementSnapshot(String brandId);

  Future<Result<String, CommandError>> verifyReceipt({
    required String brandId,
    required String storeTxRef,
    required String billingChannel,
    required String planCode,
    required String receiptState,
    required double netAmountEgp,
    required double taxAmountEgp,
    DateTime? verifiedUntil,
    required String intentId,
  });
}

SubscriptionLifecycleState mapSubscriptionLifecycleState(String? rawState) =>
    switch (rawState) {
      'PAID_ACTIVE' => SubscriptionLifecycleState.active,
      'PAID_CANCEL_SCHEDULED' => SubscriptionLifecycleState.cancelled,
      'PAID_EXPIRED' => SubscriptionLifecycleState.refunded,
      _ => SubscriptionLifecycleState.none,
    };

SubscriptionShellSnapshot mapSubscriptionSnapshot({
  required String? entitlementSource,
  required String? subscriptionState,
}) {
  final source = (entitlementSource ?? '').toUpperCase();
  final hasPaidVerified =
      source.startsWith('PAID') || subscriptionState == 'PAID_ACTIVE';
  final hasActivePromoGrant = source.startsWith('PROMO');
  return SubscriptionShellSnapshot(
    lifecycleState: mapSubscriptionLifecycleState(subscriptionState),
    hasPaidVerified: hasPaidVerified,
    hasActivePromoGrant: hasActivePromoGrant,
  );
}

class SupabaseSubscriptionP1Repository implements SubscriptionP1Repository {
  const SupabaseSubscriptionP1Repository(this._ref, this._client);

  final Ref _ref;
  final SupabaseClient _client;

  @override
  Future<SubscriptionShellSnapshot> fetchEntitlementSnapshot(
    String brandId,
  ) async {
    if (brandId.trim().isEmpty) {
      return const SubscriptionShellSnapshot(
        lifecycleState: SubscriptionLifecycleState.none,
        hasPaidVerified: false,
        hasActivePromoGrant: false,
      );
    }

    final entitlementRow = await _client
        .from('v_my_brand_entitlement')
        .select('brand_id,source,expires_at')
        .eq('brand_id', brandId)
        .maybeSingle();

    final stateRow = await _client
        .from('subscription_states')
        .select('brand_id,state,paid_verified_until')
        .eq('brand_id', brandId)
        .maybeSingle();

    return mapSubscriptionSnapshot(
      entitlementSource: entitlementRow?['source'] as String?,
      subscriptionState: stateRow?['state'] as String?,
    );
  }

  @override
  Future<Result<String, CommandError>> verifyReceipt({
    required String brandId,
    required String storeTxRef,
    required String billingChannel,
    required String planCode,
    required String receiptState,
    required double netAmountEgp,
    required double taxAmountEgp,
    DateTime? verifiedUntil,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'subscription.verifyReceipt',
          {
            'store_tx_ref': storeTxRef.trim(),
            'billing_channel': billingChannel,
            'plan_code': planCode.trim(),
            'receipt_state': receiptState,
            'net_amount_egp': netAmountEgp,
            'tax_amount_egp': taxAmountEgp,
            'verified_until': verifiedUntil?.toUtc().toIso8601String(),
          },
          aggregateId: brandId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }
}

final subscriptionP1RepositoryProvider = Provider<SubscriptionP1Repository?>((
  ref,
) {
  try {
    return SupabaseSubscriptionP1Repository(
      ref,
      ref.watch(supabaseClientProvider),
    );
  } catch (_) {
    return null;
  }
});

final subscriptionShellAsyncProvider =
    FutureProvider.family<SubscriptionShellSnapshot, String>((
      ref,
      brandId,
    ) async {
      final enabled = ref
          .watch(featureFlagsProvider)
          .value
          .isEnabled('PAID_SUBSCRIPTIONS');
      if (!enabled || brandId.trim().isEmpty) {
        return ref.watch(subscriptionShellProvider);
      }
      final repo = ref.watch(subscriptionP1RepositoryProvider);
      if (repo == null) return ref.watch(subscriptionShellProvider);
      return repo.fetchEntitlementSnapshot(brandId);
    });
