import 'package:flutter_test/flutter_test.dart';
import 'package:niskara_samayam/domain/masjid_profile.dart';

void main() {
  test('creates seven independent default masjid profiles', () {
    final profiles = MasjidProfile.defaults();
    expect(profiles, hasLength(7));
    expect(profiles.map((profile) => profile.id).toSet(), hasLength(7));
  });
}
