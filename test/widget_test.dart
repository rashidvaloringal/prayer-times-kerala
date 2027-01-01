import 'package:flutter_test/flutter_test.dart';
import 'package:niskara_samayam/main.dart';

void main() {
  testWidgets('app starts with the Malayalam product shell', (tester) async {
    await tester.pumpWidget(const NiskaraSamayamApp());
    expect(find.byType(NiskaraSamayamApp), findsOneWidget);
  });
}
