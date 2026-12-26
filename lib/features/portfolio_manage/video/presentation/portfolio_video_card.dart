import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/portfolio_manage/video/data/portfolio_video_repository.dart';
import 'package:beauty/features/portfolio_manage/video/domain/portfolio_video_rules.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

/// Flag-gated short portfolio video preview card (`PORTFOLIO_VIDEO`, default OFF).
/// Never autoplays on cellular networks and enforces server validation via
/// `portfolio.validateVideo` when metadata is supplied (FR-B09, FR-B14).
class PortfolioVideoCard extends ConsumerStatefulWidget {
  const PortfolioVideoCard({
    required this.title,
    required this.durationSeconds,
    this.posterMediaId,
    this.sizeBytes,
    this.mimeType = 'video/mp4',
    this.isOnCellular = false,
    this.onPlay,
    this.onValidated,
    super.key,
  });

  final String title;
  final int durationSeconds;
  final String? posterMediaId;
  final int? sizeBytes;
  final String mimeType;
  final bool isOnCellular;
  final VoidCallback? onPlay;
  final ValueChanged<String>? onValidated;

  @override
  ConsumerState<PortfolioVideoCard> createState() => _PortfolioVideoCardState();
}

class _PortfolioVideoCardState extends ConsumerState<PortfolioVideoCard> {
  static const _uuid = Uuid();
  bool _validating = false;
  String? _statusMessage;
  bool _isError = false;

  Future<void> _validateWithServer(bool flagEnabled) async {
    final posterId = widget.posterMediaId;
    final sizeBytes = widget.sizeBytes;
    if (posterId == null || sizeBytes == null) return;

    final localCheck = validatePortfolioVideo(
      flagEnabled: flagEnabled,
      durationSeconds: widget.durationSeconds,
      sizeBytes: sizeBytes,
      hasPosterFrame: posterId.trim().isNotEmpty,
    );
    if (!localCheck.allowed) {
      setState(() {
        _isError = true;
        _statusMessage = localCheck.errorMessage;
      });
      return;
    }

    final repo = ref.read(portfolioVideoRepositoryProvider);
    if (repo == null) {
      setState(() {
        _isError = true;
        _statusMessage = 'خدمة التحقق من الفيديو غير متاحة حاليًا.';
      });
      return;
    }

    setState(() {
      _validating = true;
      _statusMessage = null;
      _isError = false;
    });
    final res = await repo.validateVideo(
      durationSeconds: widget.durationSeconds,
      sizeBytes: sizeBytes,
      mimeType: widget.mimeType,
      posterMediaId: posterId,
      intentId: _uuid.v4(),
    );
    if (!mounted) return;
    if (res.isSuccess) {
      final stateLabel = res.value!;
      setState(() {
        _validating = false;
        _isError = false;
        _statusMessage = 'تم التحقق من الفيديو من الخادم ($stateLabel).';
      });
      widget.onValidated?.call(stateLabel);
      AppToast.show(context, 'تم التحقق من مواصفات الفيديو.');
    } else {
      final msg = res.error?.code == 'FEATURE_DISABLED'
          ? 'رفع الفيديو غير مفعّل حاليًا (بانتظار قرار FR-B14).'
          : 'تعذّر التحقق من الفيديو (${res.error?.code ?? 'ERROR'}).';
      setState(() {
        _validating = false;
        _isError = true;
        _statusMessage = msg;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    bool enabled;
    try {
      enabled = ref
          .watch(featureFlagsProvider)
          .value
          .isEnabled('PORTFOLIO_VIDEO');
    } catch (_) {
      enabled = false;
    }

    final textTheme = Theme.of(context).textTheme;
    final colors = BeautyTokens.of(context);

    if (!enabled) {
      return AppCard(
        child: Row(
          children: [
            Icon(LucideIcons.videoOff, color: colors.onSurfaceVariant),
            const SizedBox(width: BeautySpacing.space12),
            Expanded(
              child: Text(
                'الفيديو القصير معطّل حاليًا بانتظار اعتماد التكلفة والسلامة (FR-B14).',
                style: textTheme.bodySmall,
              ),
            ),
          ],
        ),
      );
    }

    final canValidate =
        widget.posterMediaId != null && widget.sizeBytes != null;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surfaceMuted,
              borderRadius: BeautyRadii.md,
            ),
            child: Padding(
              padding: const EdgeInsets.all(BeautySpacing.space16),
              child: Column(
                children: [
                  const Icon(LucideIcons.clapperboard),
                  const SizedBox(height: BeautySpacing.space8),
                  Text(widget.title, style: textTheme.titleSmall),
                  Text(
                    '${widget.durationSeconds} ثانية',
                    style: textTheme.labelSmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: BeautySpacing.space8),
          Text(
            widget.isOnCellular
                ? 'أنتِ على بيانات الهاتف — لا يتم التشغيل التلقائي على بيانات الهاتف.'
                : 'لا يتم التشغيل التلقائي على بيانات الهاتف.',
            style: textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          if (_statusMessage != null) ...[
            const SizedBox(height: BeautySpacing.space8),
            Text(
              _statusMessage!,
              style: textTheme.bodySmall?.copyWith(
                color: _isError ? colors.error : colors.onSurface,
              ),
            ),
          ],
          if (canValidate) ...[
            const SizedBox(height: BeautySpacing.space8),
            AppButton(
              label: _validating
                  ? 'جارٍ التحقق من الفيديو...'
                  : 'التحقق من صلاحية الفيديو',
              variant: AppButtonVariant.primary,
              onPressed: _validating
                  ? null
                  : () => _validateWithServer(enabled),
            ),
          ],
          const SizedBox(height: BeautySpacing.space8),
          AppButton(
            label: 'تشغيل الفيديو',
            variant: AppButtonVariant.outline,
            onPressed: widget.onPlay,
          ),
        ],
      ),
    );
  }
}
