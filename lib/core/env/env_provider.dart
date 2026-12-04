import 'package:beauty/core/env/env.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final envProvider = Provider<Env>(
  (ref) => throw StateError('Env must be provided at the app root.'),
);
