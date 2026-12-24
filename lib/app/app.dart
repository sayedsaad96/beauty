import 'dart:async';

import 'package:beauty/app/router/routes.dart';
import 'package:beauty/core/env/env.dart';
import 'package:beauty/core/env/env_provider.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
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
    super.key,
  });

  final Env env;
  final Map<String, WidgetBuilder> devRoutes;
  final String initialLocation;
  final VoidCallback? onSystemExit;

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
  });

  final Env env;
  final Map<String, WidgetBuilder> devRoutes;
  final String initialLocation;
  final VoidCallback? onSystemExit;

  @override
  ConsumerState<_RoutedApp> createState() => _RoutedAppState();
}

class _RoutedAppState extends ConsumerState<_RoutedApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(ref.read(featureFlagsProvider).refresh());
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
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(userCapabilitiesProvider, (_, _) => _router.refresh());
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
