import 'package:flutter_test/flutter_test.dart';
import 'package:niskara_samayam/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app starts with the Malayalam product shell', (tester) async {
    await tester.pumpWidget(const NiskaraSamayamApp());
    await tester.pump();
    expect(find.text('നിസ്കാര സമയം'), findsOneWidget);
    expect(find.text('കേരളം'), findsOneWidget);
  });
}
