import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:niskara_samayam/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ml');
  });

  testWidgets('modern Malayalam prayer dashboard opens', (tester) async {
    await tester.pumpWidget(const NiskaraSamayamApp());
    await tester.pump();
    expect(find.text('നിസ്കാര സമയം'), findsOneWidget);
    expect(find.text('കേരളം · Offline'), findsOneWidget);
  });
}
