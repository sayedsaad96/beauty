import 'dart:async';

import 'package:beauty/app/router/routes.dart';
import 'package:beauty/core/env/env.dart';
import 'package:beauty/core/env/env_provider.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/core/links/attribution_token_store.dart';
import 'package:beauty/core/links/deep_link_handler.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/auth/data/auth_repository.dart';
import 'package:beauty/features/notifications/data/push_token_manager.dart';
import 'package:beauty/features/role_switch/presentation/capabilities_provider.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

const appLocalizationDelegates = [
  AppLocalizations.delegate,
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  cupertino.GlobalCupertinoLocalizations.delegate,
];

class App extends StatelessWidget {
  const App({
    required this.env,
    this.devRoutes = const {},
    this.initialLocation = AppRoutes.clientHome,
    this.onSystemExit,
    this.enablePlatformIntegration = false,
    super.key,
  });

  final Env env;
  final Map<String, WidgetBuilder> devRoutes;
  final String initialLocation;
  final VoidCallback? onSystemExit;
  final bool enablePlatformIntegration;

  @override
  Widget build(BuildContext context) {
    final routes = env.flavor == 'dev'
        ? devRoutes
        : const <String, WidgetBuilder>{};
    return ProviderScope(
      overrides: [envProvider.overrideWithValue(env)],
      child: _RoutedApp(
        env: env,
        devRoutes: routes,
        initialLocation: initialLocation,
        onSystemExit: onSystemExit,
        enablePlatformIntegration: enablePlatformIntegration,
      ),
    );
  }
}

class _RoutedApp extends ConsumerStatefulWidget {
  const _RoutedApp({
    required this.env,
    required this.devRoutes,
    required this.initialLocation,
    this.onSystemExit,
    this.enablePlatformIntegration = false,
  });

  final Env env;
  final Map<String, WidgetBuilder> devRoutes;
  final String initialLocation;
  final VoidCallback? onSystemExit;
  final bool enablePlatformIntegration;

  @override
  ConsumerState<_RoutedApp> createState() => _RoutedAppState();
}

class _RoutedAppState extends ConsumerState<_RoutedApp>
    with WidgetsBindingObserver {
  DeepLinkHandler? _deepLinkHandler;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(ref.read(featureFlagsProvider).refresh());
    if (widget.enablePlatformIntegration) {
      _deepLinkHandler = DeepLinkHandler(
        linkDomain: widget.env.linkDomain,
        client: ref.read(shareLinkClientProvider),
        attributionStore: ref.read(attributionTokenStoreProvider),
        onNavigate: (loc) => _router.go(loc),
      );
      unawaited(_deepLinkHandler!.attachAppLinks(ref.read(appLinksProvider)));
      final pushMgr = ref.read(pushTokenManagerProvider);
      unawaited(
        pushMgr.attachNotificationOpenHandler(
          currentUserId: () =>
              ref.read(authRepositoryProvider).currentSession()?.userId,
          onNavigate: (loc) => _router.go(loc),
        ),
      );
      final session = ref.read(authRepositoryProvider).currentSession();
      if (session != null) {
        unawaited(pushMgr.syncForSignedInUser(userId: session.userId));
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(featureFlagsProvider).refresh());
    }
  }

  late final GoRouter _router = createAppRouter(
    env: widget.env,
    ref: ref,
    devRoutes: widget.devRoutes,
    initialLocation: widget.initialLocation,
    onSystemExit: widget.onSystemExit,
  );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_deepLinkHandler?.dispose());
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(userCapabilitiesProvider, (_, _) => _router.refresh());
    if (widget.enablePlatformIntegration) {
      ref.listen(currentAuthSessionProvider, (prev, next) {
        if (next != null && next.userId != prev?.userId) {
          unawaited(
            ref
                .read(pushTokenManagerProvider)
                .syncForSignedInUser(userId: next.userId),
          );
        } else if (next == null && prev != null) {
          unawaited(
            ref
                .read(pushTokenManagerProvider)
                .unregisterCurrentDevice()
                .catchError((Object _) {}),
          );
        }
      });
    }
    return MaterialApp.router(
      theme: AppTheme.light(),
      routerConfig: _router,
      locale: const Locale('ar'),
      localizationsDelegates: appLocalizationDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      onGenerateTitle: (context) => AppLocalizations.of(context)!.appTitle,
    );
  }
}
