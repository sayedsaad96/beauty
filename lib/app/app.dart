import 'package:beauty/core/env/env.dart';
import 'package:beauty/core/env/env_provider.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const appLocalizationDelegates = [
  AppLocalizations.delegate,
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  cupertino.GlobalCupertinoLocalizations.delegate,
];

class App extends StatelessWidget {
  const App({required this.env, this.devRoutes = const {}, super.key});

  final Env env;
  final Map<String, WidgetBuilder> devRoutes;

  @override
  Widget build(BuildContext context) {
    final routes = env.flavor == 'dev'
        ? devRoutes
        : const <String, WidgetBuilder>{};
    return ProviderScope(
      overrides: [envProvider.overrideWithValue(env)],
      child: MaterialApp(
        theme: AppTheme.light(),
        routes: routes,
        locale: const Locale('ar'),
        localizationsDelegates: appLocalizationDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        onGenerateTitle: (context) => AppLocalizations.of(context)!.appTitle,
        home: _Home(showCatalog: routes.containsKey('/design-system')),
      ),
    );
  }
}

class _Home extends StatelessWidget {
  const _Home({required this.showCatalog});

  final bool showCatalog;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(AppLocalizations.of(context)!.appTitle),
            if (showCatalog)
              AppButton(
                label: AppLocalizations.of(context)!.designCatalog,
                onPressed: () => Navigator.pushNamed(context, '/design-system'),
              ),
          ],
        ),
      ),
    );
  }
}
