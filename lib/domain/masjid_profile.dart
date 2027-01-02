import 'prayer_event.dart';

class MasjidProfile {
  const MasjidProfile({
    required this.id,
    required this.name,
    this.description = '',
    this.locationId,
    this.iqamaRules = const {},
    this.enabled = true,
  });

  final String id;
  final String name;
  final String description;
  final String? locationId;
  final Map<PrayerKey, IqamaRule> iqamaRules;
  final bool enabled;

  MasjidProfile copyWith({
    String? name,
    String? description,
    String? locationId,
    Map<PrayerKey, IqamaRule>? iqamaRules,
    bool? enabled,
  }) => MasjidProfile(
    id: id,
    name: name ?? this.name,
    description: description ?? this.description,
    locationId: locationId ?? this.locationId,
    iqamaRules: iqamaRules ?? this.iqamaRules,
    enabled: enabled ?? this.enabled,
  );

  static List<MasjidProfile> defaults() => List.generate(
    7,
    (index) => MasjidProfile(
      id: 'masjid-${index + 1}',
      name: 'മസ്ജിദ് ${index + 1}',
    ),
  );
}
