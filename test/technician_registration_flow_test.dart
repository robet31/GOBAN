import 'package:flutter_test/flutter_test.dart';
import 'package:goban/models/technician_profile.dart';

void main() {
  group('TechnicianProfile services serialization', () {
    test('round-trips services as a JSON list', () {
      const services = ['tambal_ban', 'ganti_oli', 'servis_mesin'];

      final serialized = TechnicianProfile.serializeServices(services);
      final restored = TechnicianProfile.deserializeServices(serialized);

      expect(serialized, '["tambal_ban","ganti_oli","servis_mesin"]');
      expect(restored, services);
    });

    test('reads legacy comma-separated services safely', () {
      final services = TechnicianProfile.deserializeServices(
        ' tambal_ban, ,ganti_oli , servis_mesin ',
      );

      expect(services, ['tambal_ban', 'ganti_oli', 'servis_mesin']);
    });

    test('reads list values returned directly by a database adapter', () {
      final services = TechnicianProfile.deserializeServices(
        ['tambal_ban', 'ganti_oli'],
      );

      expect(services, ['tambal_ban', 'ganti_oli']);
    });

    test('ignores blank and non-string entries from malformed list data', () {
      final services = TechnicianProfile.deserializeServices(
        ['tambal_ban', 42, ' ', null, 'ganti_oli'],
      );

      expect(services, ['tambal_ban', 'ganti_oli']);
    });
  });
}
