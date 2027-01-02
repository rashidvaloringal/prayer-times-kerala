import 'package:flutter_test/flutter_test.dart';
import 'package:niskara_samayam/domain/prayer_event.dart';

void main() {
  group('IqamaRule', () {
    final prayer = DateTime(2027, 1, 2, 5, 10);

    test('adds configured delay to prayer time', () {
      const rule = IqamaRule(enabled: true, delayMinutes: 20);
      expect(rule.resolve(prayer), DateTime(2027, 1, 2, 5, 30));
    });

    test('returns null when disabled', () {
      const rule = IqamaRule(enabled: false, delayMinutes: 20);
      expect(rule.resolve(prayer), isNull);
    });

    test('rejects fixed iqama time not after prayer time', () {
      final rule = IqamaRule(
        enabled: true,
        delayMinutes: 0,
        fixedTime: DateTime(2027, 1, 2, 5, 0),
      );
      expect(rule.resolve(prayer), isNull);
    });
  });
}
