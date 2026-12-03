import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  await Supabase.initialize(
    url: 'https://esawieeauuoscbiamhwf.supabase.co',
    publishableKey: 'sb_publishable_efe3N9ctmFbS1ISAwSFJpQ_hrbEikq2',
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'Beauty',
      home: Scaffold(
        body: Center(
          child: Text('Hello, Beauty!'),
        ),
      )
    );
  }
}