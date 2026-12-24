import 'package:flutter_riverpod/flutter_riverpod.dart';

enum SubscriptionLifecycleState {
  none,
  active,
  restorePending,
  cancelled,
  refunded,
}

enum EntitlementTierSource { free, promoGrant, paidVerified }

/// Canonical precedence: verified paid subscription first, then promo grant, then free (FR-M02).
EntitlementTierSource resolveEntitlementPrecedence({
  required bool hasPaidVerified,
  required bool hasActivePromoGrant,
}) {
  if (hasPaidVerified) return EntitlementTierSource.paidVerified;
  if (hasActivePromoGrant) return EntitlementTierSource.promoGrant;
  return EntitlementTierSource.free;
}

class SubscriptionShellSnapshot {
  const SubscriptionShellSnapshot({
    required this.lifecycleState,
    required this.hasPaidVerified,
    required this.hasActivePromoGrant,
  });

  final SubscriptionLifecycleState lifecycleState;
  final bool hasPaidVerified;
  final bool hasActivePromoGrant;

  EntitlementTierSource get effectiveSource => resolveEntitlementPrecedence(
    hasPaidVerified: hasPaidVerified,
    hasActivePromoGrant: hasActivePromoGrant,
  );
}

final subscriptionShellProvider = Provider<SubscriptionShellSnapshot>(
  (ref) => const SubscriptionShellSnapshot(
    lifecycleState: SubscriptionLifecycleState.none,
    hasPaidVerified: false,
    hasActivePromoGrant: false,
  ),
);
