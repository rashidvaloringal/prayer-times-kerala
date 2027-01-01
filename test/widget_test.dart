import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:niskara_samayam/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ml');
    final directory = await Directory.systemTemp.createTemp('niskara-samayam-test-');
    Hive.init(directory.path);
    await Hive.openBox<String>('kerala_prayer_data');
  });

  tearDownAll(() async {
    await Hive.close();
  });

  testWidgets('app starts with the Malayalam product shell', (tester) async {
    await tester.pumpWidget(const NiskaraSamayamApp());
    expect(find.text('നിസ്കാര സമയം'), findsOneWidget);
    expect(find.text('കേരളം'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
  });
}
