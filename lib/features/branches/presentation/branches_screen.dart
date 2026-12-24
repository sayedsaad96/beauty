import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/branches/data/branches_repository.dart';
import 'package:beauty/features/branches/domain/branch_models.dart';
import 'package:beauty/features/branches/presentation/branch_editor_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class BranchesScreen extends ConsumerStatefulWidget {
  const BranchesScreen({required this.brandId, this.onBack, super.key});

  final String brandId;
  final VoidCallback? onBack;

  @override
  ConsumerState<BranchesScreen> createState() => _BranchesScreenState();
}

class _BranchesScreenState extends ConsumerState<BranchesScreen> {
  AsyncViewStatus _status = AsyncViewStatus.loading;
  BranchesOverview? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final result = await ref
          .read(branchesRepositoryProvider)
          .fetchBranches(widget.brandId);
      if (!mounted) return;
      setState(() {
        _data = result;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  void _openEditor(BranchesOverview overview, {BranchModel? branch}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => BranchEditorScreen(
          brandId: widget.brandId,
          areas: overview.areas,
          initial: branch,
          onBack: () => Navigator.of(routeContext).pop(),
          onSaved: () {
            Navigator.of(routeContext).pop();
            _load();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final title = (_data?.isBeautyCenter ?? true)
        ? l10n.branchesTitle
        : l10n.branchesMuaTitle;
    return Scaffold(
      appBar: AppTopBar(
        title: title,
        backLabel: widget.onBack == null ? null : l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<BranchesOverview>(
          status: _status,
          data: _data,
          onRetry: _load,
          dataBuilder: (context, overview) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              Text(
                l10n.branchesTimezoneNote,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: BeautySpacing.space12),
              if (overview.isBeautyCenter) ...[
                AppButton(
                  label: l10n.branchesAddCta,
                  onPressed: () => _openEditor(overview),
                ),
                const SizedBox(height: BeautySpacing.space16),
              ],
              for (final branch in overview.branches) ...[
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        branch.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: BeautySpacing.space4),
                      Text(
                        '${overview.areas[branch.areaId] ?? ''} · ${branch.status}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: BeautySpacing.space12),
                      AppButton(
                        label: l10n.branchesTitle,
                        variant: AppButtonVariant.outline,
                        onPressed: () => _openEditor(overview, branch: branch),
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
