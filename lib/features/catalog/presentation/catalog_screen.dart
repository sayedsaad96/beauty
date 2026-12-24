import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/catalog/data/catalog_repository.dart';
import 'package:beauty/features/catalog/domain/catalog_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({required this.brandId, this.onBack, super.key});

  final String brandId;
  final VoidCallback? onBack;

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  CatalogOverview? _overview;
  String? _inlineError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _status = AsyncViewStatus.loading;
      _inlineError = null;
    });
    try {
      final data = await ref
          .read(catalogRepositoryProvider)
          .fetchCatalog(widget.brandId);
      if (!mounted) return;
      if (!data.canManageServices && !data.canManagePricing) {
        setState(() {
          _overview = data;
          _status = AsyncViewStatus.forbidden;
        });
        return;
      }
      setState(() {
        _overview = data;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _saveBranchConfig({
    required BranchServiceConfig config,
    required double price,
    required bool isActive,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final res = await ref
        .read(catalogRepositoryProvider)
        .upsertBranchService(
          brandId: widget.brandId,
          branchServiceId: config.id,
          branchId: config.branchId,
          serviceId: config.serviceId,
          priceAmount: price,
          durationMin: config.durationMin,
          prepBufferMin: config.prepBufferMin,
          cleanupBufferMin: config.cleanupBufferMin,
          locationModes: config.locationModes,
          depositMode: config.depositMode,
          depositValue: config.depositValue,
          requiresApproval: config.requiresApproval,
          holdPolicy: config.holdPolicy,
          maxQuantity: config.maxQuantity,
          isActive: isActive,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    if (!res.isSuccess) {
      final key = res.error?.messageKey.toUpperCase() ?? '';
      setState(() {
        _inlineError = key.contains('RESOURCE')
            ? l10n.catalogMissingResourceRuleError
            : l10n.onboardingSaveFailed;
      });
      return;
    }
    setState(() => _inlineError = null);
    AppToast.show(context, l10n.catalogSavedToast, tone: AppToastTone.success);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    return Scaffold(
      appBar: AppTopBar(
        title: l10n.catalogTitle,
        backLabel: widget.onBack == null ? null : l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<CatalogOverview>(
          status: _status,
          data: _overview,
          onRetry: _load,
          dataBuilder: (context, overview) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceAccent,
                  borderRadius: BeautyRadii.md,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(BeautySpacing.space12),
                  child: Text(l10n.catalogPriceEditNotice),
                ),
              ),
              if (_inlineError != null) ...[
                const SizedBox(height: BeautySpacing.space12),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.dangerContainer,
                    borderRadius: BeautyRadii.md,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(BeautySpacing.space12),
                    child: Text(
                      _inlineError!,
                      style: TextStyle(color: colors.danger),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: BeautySpacing.space16),
              for (final service in overview.services) ...[
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        service.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        service.categoryName,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: BeautySpacing.space12),
                      for (final cfg in service.branchConfigs)
                        _BranchServiceRow(
                          config: cfg,
                          canManagePricing: overview.canManagePricing,
                          canManageServices: overview.canManageServices,
                          onSave: (price, active) => _saveBranchConfig(
                            config: cfg,
                            price: price,
                            isActive: active,
                          ),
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
    );
  }
}

class _BranchServiceRow extends StatefulWidget {
  const _BranchServiceRow({
    required this.config,
    required this.canManagePricing,
    required this.canManageServices,
    required this.onSave,
  });

  final BranchServiceConfig config;
  final bool canManagePricing;
  final bool canManageServices;
  final void Function(double price, bool active) onSave;

  @override
  State<_BranchServiceRow> createState() => _BranchServiceRowState();
}

class _BranchServiceRowState extends State<_BranchServiceRow> {
  late final _priceCtrl = TextEditingController(
    text: widget.config.priceAmount.toStringAsFixed(0),
  );
  late bool _active = widget.config.isActive;

  @override
  void dispose() {
    _priceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.only(bottom: BeautySpacing.space12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${widget.config.branchName} · ${widget.config.durationMin} د',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: BeautySpacing.space8),
          if (widget.canManagePricing)
            AppTextField(
              label: l10n.brandOnboardingPriceLabel,
              controller: _priceCtrl,
              keyboardType: TextInputType.number,
            ),
          if (widget.canManageServices)
            AppSwitch(
              label: l10n.catalogActiveLabel,
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
          const SizedBox(height: BeautySpacing.space8),
          AppButton(
            label: l10n.designSave,
            variant: AppButtonVariant.outline,
            onPressed: () {
              final price =
                  double.tryParse(_priceCtrl.text.trim()) ??
                  widget.config.priceAmount;
              widget.onSave(price, _active);
            },
          ),
        ],
      ),
    );
  }
}
