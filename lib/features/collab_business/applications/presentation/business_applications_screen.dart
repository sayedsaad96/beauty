import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/collab_business/applications/data/applications_repository.dart';
import 'package:beauty/features/collab_shared/terms_editor/domain/terms_models.dart';
import 'package:beauty/features/collab_shared/terms_editor/presentation/terms_editor_sheet.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class BusinessApplicationsScreen extends ConsumerStatefulWidget {
  const BusinessApplicationsScreen({
    required this.brandId,
    this.castingId,
    this.onBack,
    super.key,
  });

  final String brandId;
  final String? castingId;
  final VoidCallback? onBack;

  @override
  ConsumerState<BusinessApplicationsScreen> createState() =>
      _BusinessApplicationsScreenState();
}

class _BusinessApplicationsScreenState
    extends ConsumerState<BusinessApplicationsScreen> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  List<BrandCastingApplicationItem> _items = const [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final list = await ref
          .read(brandApplicationsRepositoryProvider)
          .fetchApplications(
            brandId: widget.brandId,
            castingId: widget.castingId,
          );
      if (!mounted) return;
      setState(() {
        _items = list;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _respond(BrandCastingApplicationItem item, String action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final res = await ref
        .read(brandApplicationsRepositoryProvider)
        .respond(
          applicationId: item.id,
          expectedVersion: item.version,
          action: action,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    final l10n = AppLocalizations.of(context)!;
    if (res.isSuccess) {
      AppToast.show(
        context,
        l10n.applicationsUpdatedToast,
        tone: AppToastTone.success,
      );
      await _load();
    } else {
      AppToast.show(context, res.error!.messageKey, tone: AppToastTone.danger);
    }
  }

  Future<void> _openOfferEditor(BrandCastingApplicationItem item) async {
    final agreementId = item.agreementId;
    if (agreementId == null) return;
    final initial = CollaborationTermsDraft(
      startsAt: DateTime.now().toUtc().add(const Duration(days: 3)),
      endsAt: DateTime.now().toUtc().add(const Duration(days: 3, hours: 3)),
      venueType: 'STUDIO',
      venueName: 'Studio',
      venueAddressText: 'Address',
      compensationType: 'TFP',
    );
    final updated = await showModalBottomSheet<CollaborationTermsDraft>(
      context: context,
      isScrollControlled: true,
      builder: (_) => TermsEditorSheet(
        initialTerms: initial,
        versionNo: item.agreementVersion,
        counterpartySigned: item.counterpartySigned,
      ),
    );
    if (updated == null || !mounted || _busy) return;
    setState(() => _busy = true);
    final res = await ref
        .read(brandApplicationsRepositoryProvider)
        .sendOffer(
          agreementId: agreementId,
          expectedVersion: item.agreementVersion,
          terms: updated,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    final l10n = AppLocalizations.of(context)!;
    if (res.isSuccess) {
      AppToast.show(
        context,
        l10n.applicationsOfferSentToast,
        tone: AppToastTone.success,
      );
      await _load();
    } else {
      AppToast.show(context, res.error!.messageKey, tone: AppToastTone.danger);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(title: l10n.applicationsTitle, onBack: widget.onBack),
      body: SafeArea(
        top: false,
        child: AsyncStateView<List<BrandCastingApplicationItem>>(
          status: _status,
          data: _items,
          onRetry: _load,
          dataBuilder: (context, items) => RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.all(BeautySpacing.gutter),
              children: [
                if (items.isEmpty)
                  EmptyState(message: l10n.applicationsEmpty)
                else
                  for (final item in items) ...[
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.origin,
                                  style: textTheme.titleSmall,
                                ),
                              ),
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: colors.surfaceMuted,
                                  borderRadius: BeautyRadii.pill,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: BeautySpacing.space8,
                                    vertical: BeautySpacing.space4,
                                  ),
                                  child: Text(
                                    item.status,
                                    style: textTheme.labelSmall,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (item.note != null &&
                              item.note!.trim().isNotEmpty) ...[
                            const SizedBox(height: BeautySpacing.space8),
                            Text(item.note!, style: textTheme.bodySmall),
                          ],
                          const SizedBox(height: BeautySpacing.space12),
                          Wrap(
                            spacing: BeautySpacing.space8,
                            runSpacing: BeautySpacing.space8,
                            children: [
                              if (item.canRespond && item.status == 'SUBMITTED')
                                AppButton(
                                  label: l10n.applicationsShortlistCta,
                                  variant: AppButtonVariant.outline,
                                  size: AppButtonSize.sm,
                                  onPressed: _busy
                                      ? null
                                      : () => _respond(item, 'SHORTLIST'),
                                ),
                              if (item.agreementId != null)
                                AppButton(
                                  label: l10n.applicationsOfferCta,
                                  size: AppButtonSize.sm,
                                  onPressed: _busy
                                      ? null
                                      : () => _openOfferEditor(item),
                                ),
                              if (item.canRespond)
                                AppButton(
                                  label: l10n.applicationsDeclineCta,
                                  variant: AppButtonVariant.destructive,
                                  size: AppButtonSize.sm,
                                  onPressed: _busy
                                      ? null
                                      : () => _respond(item, 'DECLINE'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: BeautySpacing.space12),
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
