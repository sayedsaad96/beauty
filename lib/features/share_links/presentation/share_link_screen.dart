import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/brand_settings/data/brand_settings_repository.dart';
import 'package:beauty/features/brand_settings/domain/brand_settings_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

class ShareLinkScreen extends ConsumerStatefulWidget {
  const ShareLinkScreen({required this.brandId, this.onBack, super.key});

  final String brandId;
  final VoidCallback? onBack;

  @override
  ConsumerState<ShareLinkScreen> createState() => _ShareLinkScreenState();
}

class _ShareLinkScreenState extends ConsumerState<ShareLinkScreen> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  BrandSettingsModel? _model;
  String _shareUrl = '';
  bool _rotating = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final data = await ref
          .read(brandSettingsRepositoryProvider)
          .fetchSettings(widget.brandId);
      if (!mounted) return;
      setState(() {
        _model = data;
        _shareUrl = data.shareUrl ?? '';
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _rotate() async {
    if (_rotating) return;
    setState(() => _rotating = true);
    final res = await ref
        .read(brandSettingsRepositoryProvider)
        .rotateShareLink(brandId: widget.brandId, intentId: _uuid.v4());
    if (!mounted) return;
    setState(() {
      _rotating = false;
      if (res.isSuccess && res.value!.isNotEmpty) {
        _shareUrl = res.value!;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppTopBar(
        title: l10n.shareLinkTitle,
        backLabel: l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<BrandSettingsModel>(
          status: _status,
          data: _model,
          onRetry: _load,
          dataBuilder: (context, model) => Padding(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(l10n.shareLinkDescription),
                      const SizedBox(height: BeautySpacing.space12),
                      SelectableText(
                        _shareUrl.isEmpty ? '—' : _shareUrl,
                        textDirection: TextDirection.ltr,
                      ),
                      const SizedBox(height: BeautySpacing.space16),
                      AppButton(
                        label: l10n.shareLinkCopyCta,
                        onPressed: _shareUrl.isEmpty
                            ? null
                            : () async {
                                await Clipboard.setData(
                                  ClipboardData(text: _shareUrl),
                                );
                                if (context.mounted) {
                                  AppToast.show(
                                    context,
                                    l10n.shareLinkCopied,
                                    tone: AppToastTone.success,
                                  );
                                }
                              },
                      ),
                      const SizedBox(height: BeautySpacing.space8),
                      AppButton(
                        label: l10n.shareLinkShareCta,
                        variant: AppButtonVariant.outline,
                        onPressed: _shareUrl.isEmpty
                            ? null
                            : () => SharePlus.instance.share(
                                ShareParams(text: _shareUrl),
                              ),
                      ),
                      const SizedBox(height: BeautySpacing.space8),
                      AppButton(
                        label: l10n.shareLinkRotateCta,
                        variant: AppButtonVariant.ghost,
                        loading: _rotating,
                        onPressed: _rotating ? null : _rotate,
                      ),
                      const SizedBox(height: BeautySpacing.space8),
                      Text(
                        l10n.shareLinkRotateNote,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
