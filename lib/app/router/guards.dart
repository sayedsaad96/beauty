import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/role_switch/domain/capabilities.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

enum RouteGuardOutcome {
  allow,
  restrictedSignIn,
  restrictedNotAllowed,
  restrictedUntrustedBusiness,
  restrictedPermissionDenied,
}

/// Evaluates UX-only route guards against server-returned [capabilities].
/// Authorization is always enforced server-side (ADR-20, ADR-34).
RouteGuardOutcome evaluateRouteGuard(
  String location,
  UserCapabilities capabilities,
) {
  final path = Uri.tryParse(location)?.path ?? location;

  if (path == '/models' ||
      path.startsWith('/models/') ||
      path == '/castings' ||
      path.startsWith('/castings/') ||
      path == '/collabs' ||
      path.startsWith('/collabs/')) {
    if (!capabilities.isAuthenticated) {
      return RouteGuardOutcome.restrictedSignIn;
    }
    if (capabilities.canAccessCollaborations) {
      return RouteGuardOutcome.allow;
    }
    if (capabilities.hasAnyBrand && !capabilities.hasTrustedBrand) {
      return RouteGuardOutcome.restrictedUntrustedBusiness;
    }
    return RouteGuardOutcome.restrictedNotAllowed;
  }

  if (path == '/mua' || path.startsWith('/mua/')) {
    if (!capabilities.isAuthenticated) {
      return RouteGuardOutcome.restrictedSignIn;
    }
    return capabilities.hasMakeupArtist
        ? RouteGuardOutcome.allow
        : RouteGuardOutcome.restrictedPermissionDenied;
  }

  if (path == '/center' || path.startsWith('/center/')) {
    if (!capabilities.isAuthenticated) {
      return RouteGuardOutcome.restrictedSignIn;
    }
    return capabilities.hasBeautyCenter
        ? RouteGuardOutcome.allow
        : RouteGuardOutcome.restrictedPermissionDenied;
  }

  if (path == '/model' || path.startsWith('/model/')) {
    if (!capabilities.isAuthenticated) {
      return RouteGuardOutcome.restrictedSignIn;
    }
    return capabilities.isModel
        ? RouteGuardOutcome.allow
        : RouteGuardOutcome.restrictedPermissionDenied;
  }

  if (path == '/onboarding/brand' ||
      path == '/onboarding/model' ||
      path == '/account/profile' ||
      path == '/account/phone' ||
      path == '/account/deletion' ||
      path == '/account/export') {
    if (!capabilities.isAuthenticated) {
      return RouteGuardOutcome.restrictedSignIn;
    }
    return RouteGuardOutcome.allow;
  }

  return RouteGuardOutcome.allow;
}

class RestrictedRouteScreen extends StatelessWidget {
  const RestrictedRouteScreen({
    required this.outcome,
    required this.onBackHome,
    this.onSignIn,
    super.key,
  });

  final RouteGuardOutcome outcome;
  final VoidCallback onBackHome;
  final VoidCallback? onSignIn;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    final variant = switch (outcome) {
      RouteGuardOutcome.restrictedSignIn => RestrictedVariant.signIn,
      RouteGuardOutcome.restrictedPermissionDenied =>
        RestrictedVariant.permissionDenied,
      RouteGuardOutcome.restrictedNotAllowed ||
      RouteGuardOutcome.restrictedUntrustedBusiness ||
      RouteGuardOutcome.allow => RestrictedVariant.notAllowed,
    };

    final explanation = switch (outcome) {
      RouteGuardOutcome.restrictedNotAllowed =>
        l10n.restrictedModelForClientBody,
      RouteGuardOutcome.restrictedUntrustedBusiness =>
        l10n.restrictedUntrustedBrandBody,
      RouteGuardOutcome.restrictedPermissionDenied => l10n.restrictedBranchBody,
      RouteGuardOutcome.restrictedSignIn || RouteGuardOutcome.allow => null,
    };

    return Scaffold(
      appBar: AppTopBar(
        title: l10n.restrictedRouteTitle,
        backLabel: l10n.designBack,
        onBack: onBackHome,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RestrictedView(
                  variant: variant,
                  onSignIn: outcome == RouteGuardOutcome.restrictedSignIn
                      ? onSignIn
                      : null,
                ),
                if (explanation != null) ...[
                  const SizedBox(height: BeautySpacing.space8),
                  Text(
                    explanation,
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: BeautySpacing.space16),
                AppButton(
                  label: l10n.restrictedBackHome,
                  variant: AppButtonVariant.outline,
                  onPressed: onBackHome,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
