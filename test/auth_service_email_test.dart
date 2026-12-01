import 'package:flutter_test/flutter_test.dart';
import 'package:goban/core/constants/enums.dart';
import 'package:goban/features/auth/bloc/auth_bloc.dart';
import 'package:goban/features/auth/bloc/auth_event.dart';
import 'package:goban/features/auth/bloc/auth_state.dart';
import 'package:goban/models/technician_profile.dart';
import 'package:goban/services/auth_service.dart';
import 'package:goban/services/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('registers a customer, logs in, and restores the saved session',
      () async {
    final database = DatabaseService.forTesting(databaseFactoryFfi);
    final sessions = _MemorySessionStorage();
    await database.initialize();

    final registration = AuthService(db: database, sessionStorage: sessions);
    final registered = await registration.register(
      email: 'customer@example.com',
      password: 'correct-horse-battery-staple',
      fullName: 'Customer One',
      role: UserRole.customer.name,
      phone: '08123456789',
    );
    final users = await database.query(
      'SELECT email, full_name, role, password_hash FROM users WHERE id = ?',
      [registered.id],
    );

    expect(registered.role, UserRole.customer);
    expect(users.single['email'], 'customer@example.com');
    expect(users.single['full_name'], 'Customer One');
    expect(users.single['role'], UserRole.customer.name);
    expect(
        users.single['password_hash'], isNot('correct-horse-battery-staple'));
    expect(sessions.values['auth_token'], isNotEmpty);
    expect(sessions.values['user_id'], registered.id);

    await registration.logout();
    expect(registration.isAuthenticated, isFalse);

    final login = AuthService(db: database, sessionStorage: sessions);
    final loggedIn = await login.login(
      email: 'customer@example.com',
      password: 'correct-horse-battery-staple',
    );
    final restored = await AuthService(db: database, sessionStorage: sessions)
        .tryAutoLogin();

    expect(loggedIn.id, registered.id);
    expect(restored, isNotNull);
    expect(restored!.id, registered.id);
    expect(restored.role, UserRole.customer);

    await database.close();
  });

  test('rejects public registration as an admin', () async {
    final database = DatabaseService.forTesting(databaseFactoryFfi);
    await database.initialize();
    final service = AuthService(
      db: database,
      sessionStorage: _MemorySessionStorage(),
    );

    expect(
      service.register(
        email: 'admin@example.com',
        password: 'correct-horse-battery-staple',
        fullName: 'Untrusted Admin',
        role: UserRole.admin.name,
      ),
      throwsA(isA<AuthException>()),
    );

    expect(await database.query('SELECT id FROM users'), isEmpty);
    await database.close();
  });

  test('promotes an applied customer in the active and restored session',
      () async {
    final database = DatabaseService.forTesting(databaseFactoryFfi);
    final sessions = _MemorySessionStorage();
    await database.initialize();
    final service = AuthService(db: database, sessionStorage: sessions);
    final customer = await service.register(
      email: 'apply@example.com',
      password: 'correct-horse-battery-staple',
      fullName: 'Applicant One',
      role: UserRole.customer.name,
    );

    final promoted = await service.submitTechnicianApplication(
      TechnicianProfile(
        id: customer.id,
        shopName: 'Bengkel Applicant',
        lat: -6.2,
        lng: 106.8,
        address: 'Jakarta',
        services: const ['tambal_ban'],
        priceEstimate: 15000,
        createdAt: DateTime(2026),
      ),
    );
    final restored = await AuthService(db: database, sessionStorage: sessions)
        .tryAutoLogin();

    expect(promoted.role, UserRole.technician);
    expect(service.currentUser!.role, UserRole.technician);
    expect(restored!.role, UserRole.technician);

    await database.close();
  });

  test('publishes the promoted technician through AuthBloc', () async {
    final database = DatabaseService.forTesting(databaseFactoryFfi);
    final sessions = _MemorySessionStorage();
    await database.initialize();
    final service = AuthService(db: database, sessionStorage: sessions);
    final customer = await service.register(
      email: 'bloc-apply@example.com',
      password: 'correct-horse-battery-staple',
      fullName: 'Bloc Applicant',
      role: UserRole.customer.name,
    );
    final bloc = AuthBloc(authService: service);
    addTearDown(bloc.close);

    bloc.add(
      AuthTechnicianApplicationRequested(
        TechnicianProfile(
          id: customer.id,
          shopName: 'Bengkel Bloc',
          lat: -6.2,
          lng: 106.8,
          address: 'Jakarta',
          services: const ['tambal_ban'],
          priceEstimate: 15000,
          createdAt: DateTime(2026),
        ),
      ),
    );

    final state = await bloc.stream.firstWhere(
      (state) => state is AuthAuthenticated,
    ) as AuthAuthenticated;
    expect(state.user.role, UserRole.technician);

    await database.close();
  });

  test('rejects profile fields exceeding service boundary limits', () async {
    final database = DatabaseService.forTesting(databaseFactoryFfi);
    await database.initialize();
    final service = AuthService(
      db: database,
      sessionStorage: _MemorySessionStorage(),
    );
    await service.register(
      email: 'profile@example.com',
      password: 'correct-horse-battery-staple',
      fullName: 'Profile User',
      role: UserRole.customer.name,
    );

    expect(
      service.updateProfile(fullName: 'x' * 101),
      throwsA(isA<AuthException>()),
    );
    expect(
      service.submitTechnicianApplication(
        TechnicianProfile(
          id: service.currentUser!.id,
          shopName: 'Bengkel Aman',
          lat: -6.2,
          lng: 106.8,
          services: const ['tambal_ban'],
          priceEstimate: 100000001,
          createdAt: DateTime(2026),
        ),
      ),
      throwsA(isA<AuthException>()),
    );

    await database.close();
  });
}

class _MemorySessionStorage implements AuthSessionStorage {
  final values = <String, String>{};

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write({required String key, required String value}) async {
    values[key] = value;
  }
}
