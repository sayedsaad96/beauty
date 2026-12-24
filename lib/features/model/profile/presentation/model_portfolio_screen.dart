import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/model/profile/data/model_profile_repository.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class ModelPortfolioScreen extends ConsumerStatefulWidget {
  const ModelPortfolioScreen({super.key});

  @override
  ConsumerState<ModelPortfolioScreen> createState() =>
      _ModelPortfolioScreenState();
}

class _ModelPortfolioScreenState extends ConsumerState<ModelPortfolioScreen> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  List<ModelPortfolioItemData> _items = const [];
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
          .read(modelProfileRepositoryProvider)
          .fetchPortfolio();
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

  Future<void> _upload() async {
    if (_busy) return;
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final bytes = await file.readAsBytes();
      final decoded = await decodeImageFromList(bytes);
      final res = await ref
          .read(modelProfileRepositoryProvider)
          .uploadAndAddPortfolioItem(
            sourceBytes: bytes,
            width: decoded.width,
            height: decoded.height,
            intentId: _uuid.v4(),
          );
      if (!mounted) return;
      setState(() => _busy = false);
      if (res.isSuccess) {
        await _load();
      } else {
        AppToast.show(
          context,
          res.error!.messageKey,
          tone: AppToastTone.danger,
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      AppToast.show(
        context,
        AppLocalizations.of(context)!.designErrorMessage,
        tone: AppToastTone.danger,
      );
    }
  }

  Future<void> _toggleHidden(ModelPortfolioItemData item, bool hidden) async {
    if (_busy) return;
    setState(() => _busy = true);
    final res = await ref
        .read(modelProfileRepositoryProvider)
        .togglePortfolioHidden(
          item: item,
          hidden: hidden,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    if (res.isSuccess) {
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
      appBar: AppTopBar(title: l10n.modelPortfolioTitle),
      body: SafeArea(
        top: false,
        child: AsyncStateView<List<ModelPortfolioItemData>>(
          status: _status,
          data: _items,
          onRetry: _load,
          dataBuilder: (context, items) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.plumDeep,
                  borderRadius: BeautyRadii.md,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(BeautySpacing.space12),
                  child: Text(
                    l10n.modelPortfolioPrivacyBanner,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.champagne,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: BeautySpacing.space12),
              AppButton(
                label: l10n.modelPortfolioUploadCta,
                loading: _busy,
                onPressed: _upload,
              ),
              const SizedBox(height: BeautySpacing.space16),
              if (items.isEmpty)
                EmptyState(message: l10n.modelPortfolioEmpty)
              else
                for (final item in items) ...[
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          item.caption ??
                              item.workType ??
                              l10n.homeLookFallbackTitle,
                          style: textTheme.titleSmall,
                        ),
                        if (item.isFromCollaboration) ...[
                          const SizedBox(height: BeautySpacing.space4),
                          Text(
                            l10n.modelPortfolioCollabRightsNote,
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.warning,
                            ),
                          ),
                        ],
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(l10n.modelPortfolioHiddenLabel),
                          value: item.isHidden,
                          onChanged: (v) => _toggleHidden(item, v),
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
