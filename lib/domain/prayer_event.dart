enum PrayerKey { fajr, sunrise, dhuhr, asr, maghrib, isha }

class PrayerEvent {
  const PrayerEvent({
    required this.key,
    required this.label,
    required this.time,
    this.iqamaTime,
  });

  final PrayerKey key;
  final String label;
  final DateTime time;
  final DateTime? iqamaTime;

  bool get hasIqama => iqamaTime != null;
}

class IqamaRule {
  const IqamaRule({
    required this.enabled,
    required this.delayMinutes,
    this.fixedTime,
  }) : assert(delayMinutes >= 0);

  final bool enabled;
  final int delayMinutes;
  final DateTime? fixedTime;

  DateTime? resolve(DateTime prayerTime) {
    if (!enabled) return null;
    final candidate = fixedTime ??
        prayerTime.add(Duration(minutes: delayMinutes));
    if (!candidate.isAfter(prayerTime)) return null;
    return candidate;
  }
}
