import 'dart:async';

import 'package:blunderlog/core/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

/// Os testes conferem os textos em português; os do inglês estão em idioma_test.dart.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  setUp(() => english = false);
  await testMain();
}
