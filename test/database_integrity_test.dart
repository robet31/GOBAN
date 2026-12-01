import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:goban/models/technician_profile.dart';
import 'package:goban/services/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late DatabaseService service;

  setUp(() {
    service = DatabaseService.forTesting(databaseFactoryFfi);
  });

  tearDown(() async {
    await service.close();
  });

  test('enforces foreign keys and schema value constraints', () async {
    await service.initialize();

    expect(
      await service.query('PRAGMA foreign_keys'),
      [
        {'foreign_keys': 1},
      ],
    );
    await expectLater(
      service.execute(
        '''INSERT INTO technician_profiles (id, lat, lng)
           VALUES ('missing-user', 0, 0)''',
      ),
      throwsA(isA<DatabaseException>()),
    );

    await _insertUser(service, id: 'user-1', phone: '08123456789');
    await expectLater(
      _insertUser(service, id: 'user-2', phone: '08123456789'),
      throwsA(isA<DatabaseException>()),
    );
    await expectLater(
      service.execute("UPDATE users SET is_banned = 2 WHERE id = 'user-1'"),
      throwsA(isA<DatabaseException>()),
    );
    await expectLater(
      service.execute(
        '''INSERT INTO technician_profiles (id, lat, lng, is_online)
           VALUES ('user-1', 91, 0, 0)''',
      ),
      throwsA(isA<DatabaseException>()),
    );
    await expectLater(
      service.execute(
        '''INSERT INTO technician_profiles (id, lat, lng, is_online)
           VALUES ('user-1', 0, 0, 2)''',
      ),
      throwsA(isA<DatabaseException>()),
    );
    await expectLater(
      service.execute(
        '''INSERT INTO locations (name, lat, lng, category, added_by)
           VALUES ('Invalid place', -91, 0, 'tambal_ban', 'user-1')''',
      ),
      throwsA(isA<DatabaseException>()),
    );
    await expectLater(
      service.execute(
        '''INSERT INTO orders (
             id, customer_id, service_type, customer_lat, customer_lng, price
           ) VALUES ('order-1', 'user-1', 'repair', -6.2, 106.8, -1)''',
      ),
      throwsA(isA<DatabaseException>()),
    );
    await expectLater(
      service.execute(
        '''INSERT INTO notifications (user_id, title, read)
           VALUES ('user-1', 'Invalid read state', 2)''',
      ),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('creates indexes for the active local query patterns', () async {
    await service.initialize();

    final indexes = await service.query('''
      SELECT name FROM sqlite_master
      WHERE type = 'index' AND name LIKE 'idx_%'
      ORDER BY name
    ''');
    final names = indexes.map((index) => index['name']).toSet();

    expect(
      names,
      containsAll(<String>{
        'idx_tech_online',
        'idx_tech_verified',
        'idx_locations_status',
        'idx_orders_customer',
        'idx_orders_customer_created',
        'idx_orders_technician',
        'idx_orders_technician_created',
        'idx_orders_status_created',
        'idx_orders_created',
        'idx_notifications_user',
        'idx_notifications_user_created',
        'idx_chats_order',
      }),
    );
  });

  test('promotes a customer and upserts the technician profile atomically',
      () async {
    await service.initialize();
    await _insertUser(service, id: 'customer-1', phone: '08123456789');

    final promoted = await service.submitTechnicianApplication(
      _application('customer-1'),
    );

    expect(promoted.role.name, 'technician');
    expect(
      await service
          .query('SELECT role FROM users WHERE id = ?', ['customer-1']),
      [
        {'role': 'technician'},
      ],
    );
    expect(
      await service.query(
        'SELECT shop_name, services FROM technician_profiles WHERE id = ?',
        ['customer-1'],
      ),
      [
        {'shop_name': 'Bengkel Satu', 'services': '["tambal_ban"]'},
      ],
    );
  });

  test('rolls back a customer promotion when profile persistence fails',
      () async {
    await service.initialize();
    await _insertUser(service, id: 'customer-1', phone: '08123456789');

    await expectLater(
      service.submitTechnicianApplication(
        _application('customer-1').copyWith(lat: 91),
      ),
      throwsA(isA<DatabaseException>()),
    );

    expect(
      await service
          .query('SELECT role FROM users WHERE id = ?', ['customer-1']),
      [
        {'role': 'customer'},
      ],
    );
    expect(
      await service.query(
        'SELECT id FROM technician_profiles WHERE id = ?',
        ['customer-1'],
      ),
      isEmpty,
    );
  });

  test('upgrades a legacy local schema without losing compatible data',
      () async {
    final path = '${Directory.systemTemp.path}${Platform.pathSeparator}'
        'goban-database-upgrade-${DateTime.now().microsecondsSinceEpoch}.db';
    final legacy = await databaseFactoryFfi.openDatabase(path);
    addTearDown(() => databaseFactoryFfi.deleteDatabase(path));
    await legacy.execute('''
      CREATE TABLE users (
        id TEXT PRIMARY KEY,
        email TEXT UNIQUE NOT NULL,
        phone TEXT,
        full_name TEXT NOT NULL,
        role TEXT NOT NULL,
        password_hash TEXT NOT NULL,
        avatar_url TEXT,
        is_banned INTEGER DEFAULT 0,
        created_at TEXT
      )
    ''');
    await legacy.execute('''
      CREATE TABLE technician_profiles (
        id TEXT PRIMARY KEY REFERENCES users(id),
        shop_name TEXT,
        lat REAL NOT NULL,
        lng REAL NOT NULL,
        address TEXT,
        services TEXT NOT NULL DEFAULT '[]',
        price_estimate INTEGER,
        is_online INTEGER DEFAULT 0,
        is_verified INTEGER DEFAULT 0,
        ktp_url TEXT,
        sim_url TEXT,
        stnk_url TEXT,
        shop_photo_url TEXT,
        rating_avg REAL DEFAULT 0,
        total_orders INTEGER DEFAULT 0,
        created_at TEXT
      )
    ''');
    await legacy.execute('''
      INSERT INTO users (id, email, phone, full_name, role, password_hash)
      VALUES ('legacy-user', 'legacy@example.com', '0800', 'Legacy', 'technician', 'hash')
    ''');
    await legacy.execute('''
      INSERT INTO technician_profiles (id, lat, lng, is_online, is_verified)
      VALUES ('legacy-user', -6.2, 106.8, 1, 1)
    ''');
    await legacy.close();

    service =
        DatabaseService.forTesting(databaseFactoryFfi, databasePath: path);
    await service.initialize();

    expect(
      await service
          .query('SELECT phone FROM users WHERE id = ?', ['legacy-user']),
      [
        {'phone': '0800'},
      ],
    );
    expect(
      await service.query(
          'SELECT is_online FROM technician_profiles WHERE id = ?',
          ['legacy-user']),
      [
        {'is_online': 1},
      ],
    );
    await expectLater(
      _insertUser(service, id: 'new-user', phone: '0800'),
      throwsA(isA<DatabaseException>()),
    );
    await expectLater(
      service.execute('DELETE FROM users WHERE id = ?', ['legacy-user']),
      throwsA(isA<DatabaseException>()),
    );
  });
}

Future<void> _insertUser(
  DatabaseService service, {
  required String id,
  required String phone,
}) {
  return service.execute(
    '''INSERT INTO users (id, email, phone, full_name, role, password_hash)
       VALUES (?, ?, ?, ?, 'customer', 'hash')''',
    [id, '$id@example.com', phone, id],
  );
}

TechnicianProfile _application(String userId) => TechnicianProfile(
      id: userId,
      shopName: 'Bengkel Satu',
      lat: -6.2,
      lng: 106.8,
      address: 'Jakarta',
      services: const ['tambal_ban'],
      priceEstimate: 15000,
      createdAt: DateTime(2026),
    );
