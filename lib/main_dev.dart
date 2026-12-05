import 'package:beauty/app/bootstrap.dart';
import 'package:beauty/design_system/catalog/catalog_screen.dart';

Future<void> main() => bootstrap(
  flavor: 'dev',
  devRoutes: {'/design-system': (_) => const CatalogScreen()},
);
