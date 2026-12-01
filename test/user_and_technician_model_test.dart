import 'package:flutter_test/flutter_test.dart';
import 'package:goban/core/constants/enums.dart';
import 'package:goban/models/technician_profile.dart';
import 'package:goban/models/user_model.dart';
import 'package:goban/services/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('preserves customer and technician roles through user serialization',
      () {
    final createdAt = DateTime.utc(2026, 9, 30, 7, 0);

    for (final role in [UserRole.customer, UserRole.technician]) {
      final user = UserModel(
        id: '${role.name}-1',
        email: '${role.name}@example.com',
        fullName: role.label,
        role: role,
        createdAt: createdAt,
      );

      final restored = UserModel.fromMap(user.toMap());

      expect(user.toMap()['role'], role.name);
      expect(restored.role, role);
    }
  });

  test('round-trips technician services through SQLite serialization',
      () async {
    final database = DatabaseService.forTesting(databaseFactoryFfi);
    await database.initialize();
    const services = ['tambal_ban', 'ganti_oli', 'servis_mesin'];
    final profile = TechnicianProfile(
      id: 'technician-1',
      shopName: 'Bengkel Siaga',
      lat: -6.2,
      lng: 106.8,
      services: services,
      isOnline: true,
      isVerified: true,
      createdAt: DateTime.utc(2026, 9, 30, 7, 0),
    );
    final user = UserModel(
      id: profile.id,
      email: 'technician@example.com',
      fullName: 'Teknisi Satu',
      role: UserRole.technician,
      createdAt: profile.createdAt,
    );

    await database.execute(
      '''INSERT INTO users (id, email, full_name, role, password_hash, created_at)
         VALUES (?, ?, ?, ?, ?, ?)''',
      [
        user.id,
        user.email,
        user.fullName,
        user.role.name,
        'hash',
        user.createdAt.toIso8601String(),
      ],
    );
    await database.execute(
      '''INSERT INTO technician_profiles (
           id, shop_name, lat, lng, services, is_online, is_verified, created_at
         ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)''',
      [
        profile.id,
        profile.shopName,
        profile.lat,
        profile.lng,
        profile.toMap()['services'],
        1,
        1,
        profile.createdAt.toIso8601String(),
      ],
    );

    final rows = await database.query(
      'SELECT * FROM technician_profiles WHERE id = ?',
      [profile.id],
    );
    final restored = TechnicianProfile.fromMap(rows.single);

    expect(
        rows.single['services'], '["tambal_ban","ganti_oli","servis_mesin"]');
    expect(restored.services, services);
    expect(restored.isOnline, isTrue);
    expect(restored.isVerified, isTrue);

    await database.close();
  });
}
