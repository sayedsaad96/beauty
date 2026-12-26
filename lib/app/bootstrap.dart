import 'package:beauty/app/app.dart';
import 'package:beauty/app/router/routes.dart';
import 'package:beauty/core/env/env.dart';
import 'package:beauty/core/supabase/secure_session_storage.dart';
import 'package:beauty/core/time/cairo_time.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> bootstrap({
  required String flavor,
  Map<String, WidgetBuilder> devRoutes = const {},
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  LucideIcons.forceCompileTimeTreeShaking();
  final env = Env.fromEnvironment(expectedFlavor: flavor);
  await initializeTimeFormatting();
  await Supabase.initialize(
    url: env.supabaseUrl,
    publishableKey: env.supabasePublishableKey,
    authOptions: FlutterAuthClientOptions(
      localStorage: SecureSessionStorage.forUrl(env.supabaseUrl),
    ),
  );
  final hasSession = Supabase.instance.client.auth.currentSession != null;
  runApp(
    App(
      env: env,
      devRoutes: devRoutes,
      initialLocation: hasSession ? AppRoutes.clientHome : AppRoutes.splash,
      enablePlatformIntegration: true,
    ),
  );
}
