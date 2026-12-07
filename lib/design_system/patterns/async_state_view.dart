import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/decorations.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/motion.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

enum AsyncViewStatus {
  loading,
  data,
  empty,
  error,
  offline,
  authExpired,
  forbidden,
  notFound,
}

class AsyncStateView<T> extends StatelessWidget {
  const AsyncStateView({
    required this.status,
    required this.dataBuilder,
    this.data,
    this.message,
    this.onRetry,
    this.onSignIn,
    this.lowEnd = false,
    super.key,
  });
  final AsyncViewStatus status;
  final Widget Function(BuildContext, T) dataBuilder;
  final T? data;
  final String? message;
  final VoidCallback? onRetry;
  final VoidCallback? onSignIn;
  final bool lowEnd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return switch (status) {
      AsyncViewStatus.loading => LoadingSkeleton(lowEnd: lowEnd),
      AsyncViewStatus.data => dataBuilder(context, data as T),
      AsyncViewStatus.empty => EmptyState(message: message),
      AsyncViewStatus.error => ErrorState(
        message: message ?? l10n.designErrorMessage,
        onRetry: onRetry,
      ),
      AsyncViewStatus.offline => OfflineBanner(onReconnect: onRetry),
      AsyncViewStatus.authExpired => AuthExpiredView(onSignIn: onSignIn),
      AsyncViewStatus.forbidden => const RestrictedView(
        variant: RestrictedVariant.permissionDenied,
      ),
      AsyncViewStatus.notFound => _StatePanel(
        title: l10n.designNotFound,
        artwork: const Icon(LucideIcons.searchX),
      ),
    };
  }
}

class LoadingSkeleton extends StatefulWidget {
  const LoadingSkeleton({this.lowEnd = false, super.key});
  final bool lowEnd;
  @override
  State<LoadingSkeleton> createState() => _LoadingSkeletonState();
}

class _LoadingSkeletonState extends State<LoadingSkeleton>
    with SingleTickerProviderStateMixin {
  late final _shimmer = AnimationController(
    vsync: this,
    duration: BeautyMotion.shimmerLoop,
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateAnimation();
  }

  @override
  void didUpdateWidget(covariant LoadingSkeleton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateAnimation();
  }

  void _updateAnimation() {
    if (!widget.lowEnd && BeautyMotion.of(context).loopsEnabled) {
      if (!_shimmer.isAnimating) _shimmer.repeat();
    } else {
      _shimmer.stop();
    }
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    return Semantics(
      label: AppLocalizations.of(context)!.designLoading,
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _shimmer,
          builder: (context, child) {
            final shimmer = Color.lerp(
              colors.surfaceAccent,
              colors.surfaceMuted,
              (0.5 - _shimmer.value).abs() * 2,
            )!;
            return Padding(
              padding: const EdgeInsets.all(BeautySpacing.space16),
              child: Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: shimmer,
                      borderRadius: BeautyRadii.archSm(56),
                    ),
                    child: const SizedBox(width: 56, height: 72),
                  ),
                  const SizedBox(width: BeautySpacing.space16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < 3; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: BeautySpacing.space4,
                            ),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: shimmer,
                                borderRadius: BeautyRadii.pill,
                              ),
                              child: const SizedBox(
                                height: BeautySpacing.space8,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({this.message, super.key});
  final String? message;
  @override
  Widget build(BuildContext context) => _StatePanel(
    title: AppLocalizations.of(context)!.designEmpty,
    message: message,
    artwork: const Stack(
      alignment: AlignmentDirectional.centerEnd,
      children: [
        Padding(
          padding: EdgeInsetsDirectional.only(end: BeautySpacing.space8),
          child: ArchImage(width: 56, height: 72),
        ),
        Sparkle(size: 18),
      ],
    ),
  );
}

class ErrorState extends StatelessWidget {
  const ErrorState({required this.message, this.onRetry, super.key});
  final String message;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return _StatePanel(
      title: l10n.designError,
      message: message,
      artwork: const Icon(LucideIcons.circleAlert),
      action: onRetry == null
          ? null
          : AppButton(label: l10n.designRetry, onPressed: onRetry),
    );
  }
}

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({this.onReconnect, super.key});
  final VoidCallback? onReconnect;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.warningContainer,
        borderRadius: BeautyRadii.md,
      ),
      child: Padding(
        padding: const EdgeInsets.all(BeautySpacing.space12),
        child: Wrap(
          spacing: BeautySpacing.space12,
          runSpacing: BeautySpacing.space8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ExcludeSemantics(
              child: Icon(LucideIcons.wifiOff, color: colors.warning),
            ),
            Text(l10n.designOffline, style: TextStyle(color: colors.warning)),
            if (onReconnect != null)
              AppButton(
                label: l10n.designRetry,
                variant: AppButtonVariant.ghost,
                onPressed: onReconnect,
              ),
          ],
        ),
      ),
    );
  }
}

class AuthExpiredView extends StatelessWidget {
  const AuthExpiredView({this.onSignIn, super.key});
  final VoidCallback? onSignIn;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return _StatePanel(
      title: l10n.designAuthExpired,
      artwork: const Icon(LucideIcons.lock),
      action: onSignIn == null
          ? null
          : AppButton(label: l10n.designSignIn, onPressed: onSignIn),
    );
  }
}

enum RestrictedVariant { permissionDenied, notAllowed, signIn }

class RestrictedView extends StatelessWidget {
  const RestrictedView({required this.variant, this.onSignIn, super.key});
  final RestrictedVariant variant;
  final VoidCallback? onSignIn;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return _StatePanel(
      title: switch (variant) {
        RestrictedVariant.permissionDenied => l10n.designForbidden,
        RestrictedVariant.notAllowed => l10n.designNotAllowed,
        RestrictedVariant.signIn => l10n.designSignInRequired,
      },
      artwork: const Icon(LucideIcons.shieldAlert),
      action: variant == RestrictedVariant.signIn && onSignIn != null
          ? AppButton(label: l10n.designSignIn, onPressed: onSignIn)
          : null,
    );
  }
}

class _StatePanel extends StatelessWidget {
  const _StatePanel({
    required this.title,
    this.message,
    required this.artwork,
    this.action,
  });
  final String title;
  final String? message;
  final Widget artwork;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(BeautySpacing.space16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: IconTheme.merge(
            data: IconThemeData(
              size: 32,
              color: BeautyTokens.of(context).bronzeText,
            ),
            child: artwork,
          ),
        ),
        const SizedBox(height: BeautySpacing.space12),
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        if (message != null) ...[
          const SizedBox(height: BeautySpacing.space4),
          Text(message!, textAlign: TextAlign.center),
        ],
        if (action != null) ...[
          const SizedBox(height: BeautySpacing.space12),
          action!,
        ],
      ],
    ),
  );
}
