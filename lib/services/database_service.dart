import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import '../models/technician_profile.dart';
import '../models/user_model.dart';

/// Local SQLite database service singleton.
class DatabaseService {
  static const _schemaVersion = 3;
  static const _tables = <String>[
    'users',
    'technician_profiles',
    'locations',
    'orders',
    'reviews',
    'notifications',
    'chats',
    'activity_logs',
  ];

  static DatabaseService? _instance;
  DatabaseFactory? _databaseFactory;
  String? _databasePath;
  Database? _database;
  bool _isInitialized = false;

  DatabaseService._({DatabaseFactory? databaseFactory, String? databasePath})
      : _databaseFactory = databaseFactory,
        _databasePath = databasePath;

  @visibleForTesting
  factory DatabaseService.forTesting(
    DatabaseFactory databaseFactory, {
    String databasePath = ':memory:',
  }) {
    return DatabaseService._(
      databaseFactory: databaseFactory,
      databasePath: databasePath,
    );
  }

  static DatabaseService get instance {
    _instance ??= DatabaseService._();
    return _instance!;
  }

  bool get isInitialized => _isInitialized;

  /// Opens durable native storage or the browser SQLite-WASM database.
  Future<void> initialize() async {
    if (_isInitialized) return;

    _databaseFactory ??= kIsWeb ? databaseFactoryFfiWeb : databaseFactory;
    _databasePath ??=
        kIsWeb ? 'goban.db' : '${await getDatabasesPath()}/goban.db';
    _database = await _databaseFactory!.openDatabase(
      _databasePath!,
      options: OpenDatabaseOptions(
        version: _schemaVersion,
        onConfigure: _configureConnection,
        onCreate: _createOrUpgradeLegacySchema,
        onUpgrade: _upgradeSchema,
      ),
    );
    _isInitialized = true;
  }

  Future<void> _configureConnection(Database database) async {
    // SQLite disables foreign keys by default for each newly opened connection.
    await database.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _createOrUpgradeLegacySchema(Database database, int _) async {
    if (await _tableExists(database, 'users')) {
      await _rebuildSchema(database);
    } else {
      await _createSchema(database);
    }
  }

  Future<void> _upgradeSchema(
    Database database,
    int oldVersion,
    int _,
  ) async {
    if (oldVersion < _schemaVersion) {
      await _rebuildSchema(database);
    }
  }

  Future<bool> _tableExists(DatabaseExecutor database, String table) async {
    final result = await database.rawQuery(
      "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?",
      [table],
    );
    return result.isNotEmpty;
  }

  Future<void> _rebuildSchema(Database database) async {
    await database.transaction((transaction) async {
      final existingTables = <String>{};
      for (final table in _tables) {
        if (await _tableExists(transaction, table)) {
          existingTables.add(table);
          await transaction.execute(
            'CREATE TEMP TABLE _goban_legacy_$table AS SELECT * FROM $table',
          );
        }
      }

      // Child tables must be removed before their parents while FKs are active.
      for (final table in const [
        'reviews',
        'chats',
        'notifications',
        'activity_logs',
        'orders',
        'locations',
        'technician_profiles',
        'users',
      ]) {
        if (existingTables.contains(table)) {
          await transaction.execute('DROP TABLE $table');
        }
      }

      await _createSchema(transaction);
      await _restoreCompatibleData(transaction, existingTables);

      for (final table in existingTables) {
        await transaction.execute('DROP TABLE _goban_legacy_$table');
      }
    });
  }

  Future<void> _restoreCompatibleData(
    DatabaseExecutor database,
    Set<String> existingTables,
  ) async {
    if (existingTables.contains('users')) {
      await database.execute('''
        INSERT INTO users (
          id, email, phone, full_name, role, password_hash, avatar_url,
          is_banned, created_at
        )
        SELECT
          id,
          email,
          CASE
            WHEN phone IS NOT NULL AND rowid != (
              SELECT MIN(duplicate.rowid)
              FROM _goban_legacy_users duplicate
              WHERE duplicate.phone = legacy.phone
            ) THEN NULL
            ELSE phone
          END,
          full_name,
          role,
          password_hash,
          avatar_url,
          CASE WHEN is_banned = 1 THEN 1 ELSE 0 END,
          created_at
        FROM _goban_legacy_users legacy
        WHERE role IN ('customer', 'technician', 'admin')
      ''');
    }

    if (existingTables.contains('technician_profiles')) {
      await database.execute('''
        INSERT INTO technician_profiles (
          id, shop_name, lat, lng, address, services, price_estimate,
          is_online, is_verified, ktp_url, sim_url, stnk_url, shop_photo_url,
          rating_avg, total_orders, created_at
        )
        SELECT
          id, shop_name, lat, lng, address, services,
          CASE WHEN price_estimate >= 0 THEN price_estimate ELSE NULL END,
          CASE WHEN is_online = 1 THEN 1 ELSE 0 END,
          CASE WHEN is_verified = 1 THEN 1 ELSE 0 END,
          ktp_url, sim_url, stnk_url, shop_photo_url,
          CASE WHEN rating_avg BETWEEN 0 AND 5 THEN rating_avg ELSE 0 END,
          CASE WHEN total_orders >= 0 THEN total_orders ELSE 0 END,
          created_at
        FROM _goban_legacy_technician_profiles legacy
        WHERE lat BETWEEN -90 AND 90
          AND lng BETWEEN -180 AND 180
          AND EXISTS (SELECT 1 FROM users WHERE users.id = legacy.id)
      ''');
    }

    if (existingTables.contains('locations')) {
      await database.execute('''
        INSERT INTO locations (
          id, name, lat, lng, category, address, phone, photo_url, added_by,
          status, created_at
        )
        SELECT id, name, lat, lng, category, address, phone, photo_url, added_by,
          status, created_at
        FROM _goban_legacy_locations legacy
        WHERE lat BETWEEN -90 AND 90
          AND lng BETWEEN -180 AND 180
          AND category IN ('tambal_ban', 'service_motor', 'kedua')
          AND status IN ('pending', 'approved', 'rejected')
          AND EXISTS (SELECT 1 FROM users WHERE users.id = legacy.added_by)
      ''');
    }

    if (existingTables.contains('orders')) {
      await database.execute('''
        INSERT INTO orders (
          id, customer_id, technician_id, service_type, description, status,
          customer_lat, customer_lng, customer_address, price, payment_method,
          distance_km, created_at, accepted_at, completed_at
        )
        SELECT
          id, customer_id, technician_id, service_type, description, status,
          customer_lat, customer_lng, customer_address,
          CASE WHEN price >= 0 THEN price ELSE NULL END,
          payment_method,
          CASE WHEN distance_km >= 0 THEN distance_km ELSE NULL END,
          created_at, accepted_at, completed_at
        FROM _goban_legacy_orders legacy
        WHERE customer_lat BETWEEN -90 AND 90
          AND customer_lng BETWEEN -180 AND 180
          AND status IN ('waiting', 'accepted', 'ongoing', 'completed', 'cancelled')
          AND (payment_method IS NULL OR payment_method IN ('cash', 'transfer'))
          AND EXISTS (SELECT 1 FROM users WHERE users.id = legacy.customer_id)
          AND (technician_id IS NULL OR EXISTS (
            SELECT 1 FROM users WHERE users.id = legacy.technician_id
          ))
      ''');
    }

    if (existingTables.contains('reviews')) {
      await database.execute('''
        INSERT INTO reviews (id, order_id, reviewer_id, rating, comment, created_at)
        SELECT id, order_id, reviewer_id, rating, comment, created_at
        FROM _goban_legacy_reviews legacy
        WHERE rating BETWEEN 1 AND 5
          AND EXISTS (SELECT 1 FROM orders WHERE orders.id = legacy.order_id)
          AND EXISTS (SELECT 1 FROM users WHERE users.id = legacy.reviewer_id)
      ''');
    }

    if (existingTables.contains('notifications')) {
      await database.execute('''
        INSERT INTO notifications (id, user_id, title, body, data, read, created_at)
        SELECT id, user_id, title, body, data,
          CASE WHEN read = 1 THEN 1 ELSE 0 END, created_at
        FROM _goban_legacy_notifications legacy
        WHERE EXISTS (SELECT 1 FROM users WHERE users.id = legacy.user_id)
      ''');
    }

    if (existingTables.contains('chats')) {
      await database.execute('''
        INSERT INTO chats (id, order_id, sender_id, message, created_at)
        SELECT id, order_id, sender_id, message, created_at
        FROM _goban_legacy_chats legacy
        WHERE EXISTS (SELECT 1 FROM orders WHERE orders.id = legacy.order_id)
          AND EXISTS (SELECT 1 FROM users WHERE users.id = legacy.sender_id)
      ''');
    }

    if (existingTables.contains('activity_logs')) {
      await database.execute('''
        INSERT INTO activity_logs (id, actor_id, order_id, action, detail, created_at)
        SELECT id, actor_id, order_id, action, detail, created_at
        FROM _goban_legacy_activity_logs
      ''');
    }
  }

  Future<void> _createSchema(DatabaseExecutor database) async {
    await database.execute('''
      CREATE TABLE IF NOT EXISTS users (
        id TEXT PRIMARY KEY,
        email TEXT UNIQUE NOT NULL,
        phone TEXT UNIQUE,
        full_name TEXT NOT NULL,
        role TEXT NOT NULL CHECK (role IN ('customer','technician','admin')),
        password_hash TEXT NOT NULL,
        avatar_url TEXT,
        is_banned INTEGER NOT NULL DEFAULT 0 CHECK (is_banned IN (0, 1)),
        created_at TEXT DEFAULT (datetime('now'))
      )
    ''');

    await database.execute('''
      CREATE TABLE IF NOT EXISTS technician_profiles (
        id TEXT PRIMARY KEY REFERENCES users(id),
        shop_name TEXT,
        lat REAL NOT NULL CHECK (lat BETWEEN -90 AND 90),
        lng REAL NOT NULL CHECK (lng BETWEEN -180 AND 180),
        address TEXT,
        services TEXT NOT NULL DEFAULT '[]',
        price_estimate INTEGER CHECK (price_estimate IS NULL OR price_estimate >= 0),
        is_online INTEGER NOT NULL DEFAULT 0 CHECK (is_online IN (0, 1)),
        is_verified INTEGER NOT NULL DEFAULT 0 CHECK (is_verified IN (0, 1)),
        ktp_url TEXT,
        sim_url TEXT,
        stnk_url TEXT,
        shop_photo_url TEXT,
        rating_avg REAL NOT NULL DEFAULT 0 CHECK (rating_avg BETWEEN 0 AND 5),
        total_orders INTEGER NOT NULL DEFAULT 0 CHECK (total_orders >= 0),
        created_at TEXT DEFAULT (datetime('now'))
      )
    ''');

    await database.execute('''
      CREATE TABLE IF NOT EXISTS locations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        lat REAL NOT NULL CHECK (lat BETWEEN -90 AND 90),
        lng REAL NOT NULL CHECK (lng BETWEEN -180 AND 180),
        category TEXT NOT NULL CHECK (category IN ('tambal_ban','service_motor','kedua')),
        address TEXT,
        phone TEXT,
        photo_url TEXT,
        added_by TEXT NOT NULL REFERENCES users(id),
        status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','approved','rejected')),
        created_at TEXT DEFAULT (datetime('now'))
      )
    ''');

    await database.execute('''
      CREATE TABLE IF NOT EXISTS orders (
        id TEXT PRIMARY KEY,
        customer_id TEXT NOT NULL REFERENCES users(id),
        technician_id TEXT REFERENCES users(id),
        service_type TEXT NOT NULL,
        description TEXT,
        status TEXT NOT NULL DEFAULT 'waiting' CHECK (status IN ('waiting','accepted','ongoing','completed','cancelled')),
        customer_lat REAL NOT NULL CHECK (customer_lat BETWEEN -90 AND 90),
        customer_lng REAL NOT NULL CHECK (customer_lng BETWEEN -180 AND 180),
        customer_address TEXT,
        price INTEGER CHECK (price IS NULL OR price >= 0),
        payment_method TEXT CHECK (payment_method IN ('cash','transfer')),
        distance_km REAL CHECK (distance_km IS NULL OR distance_km >= 0),
        created_at TEXT DEFAULT (datetime('now')),
        accepted_at TEXT,
        completed_at TEXT
      )
    ''');

    await database.execute('''
      CREATE TABLE IF NOT EXISTS reviews (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_id TEXT NOT NULL REFERENCES orders(id) UNIQUE,
        reviewer_id TEXT NOT NULL REFERENCES users(id),
        rating INTEGER NOT NULL CHECK (rating BETWEEN 1 AND 5),
        comment TEXT,
        created_at TEXT DEFAULT (datetime('now'))
      )
    ''');

    await database.execute('''
      CREATE TABLE IF NOT EXISTS notifications (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id TEXT NOT NULL REFERENCES users(id),
        title TEXT NOT NULL,
        body TEXT,
        data TEXT,
        read INTEGER NOT NULL DEFAULT 0 CHECK (read IN (0, 1)),
        created_at TEXT DEFAULT (datetime('now'))
      )
    ''');

    await database.execute('''
      CREATE TABLE IF NOT EXISTS chats (
        id TEXT PRIMARY KEY,
        order_id TEXT NOT NULL REFERENCES orders(id),
        sender_id TEXT NOT NULL REFERENCES users(id),
        message TEXT NOT NULL,
        created_at TEXT DEFAULT (datetime('now'))
      )
    ''');

    await database.execute('''
      CREATE TABLE IF NOT EXISTS activity_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        actor_id TEXT NOT NULL,
        order_id TEXT,
        action TEXT NOT NULL,
        detail TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await _createIndexes(database);
  }

  Future<void> _createIndexes(DatabaseExecutor database) async {
    for (final statement in const [
      'CREATE INDEX IF NOT EXISTS idx_tech_online ON technician_profiles (is_online, is_verified)',
      'CREATE INDEX IF NOT EXISTS idx_tech_verified ON technician_profiles (is_verified)',
      'CREATE INDEX IF NOT EXISTS idx_locations_status ON locations (status)',
      'CREATE INDEX IF NOT EXISTS idx_orders_customer ON orders (customer_id, status)',
      'CREATE INDEX IF NOT EXISTS idx_orders_customer_created ON orders (customer_id, created_at DESC)',
      'CREATE INDEX IF NOT EXISTS idx_orders_technician ON orders (technician_id, status)',
      'CREATE INDEX IF NOT EXISTS idx_orders_technician_created ON orders (technician_id, created_at DESC)',
      'CREATE INDEX IF NOT EXISTS idx_orders_status_created ON orders (status, created_at DESC)',
      'CREATE INDEX IF NOT EXISTS idx_orders_created ON orders (created_at DESC)',
      'CREATE INDEX IF NOT EXISTS idx_notifications_user ON notifications (user_id, read)',
      'CREATE INDEX IF NOT EXISTS idx_notifications_user_created ON notifications (user_id, created_at DESC)',
      'CREATE INDEX IF NOT EXISTS idx_chats_order ON chats (order_id, created_at DESC)',
      'CREATE INDEX IF NOT EXISTS idx_activity_logs_order ON activity_logs (order_id, created_at DESC)',
      'CREATE INDEX IF NOT EXISTS idx_activity_logs_actor ON activity_logs (actor_id, created_at DESC)',
    ]) {
      await database.execute(statement);
    }
  }

  /// Execute a raw SQL query and return results as List<Map>.
  Future<List<Map<String, dynamic>>> query(
    String sql, [
    List<dynamic>? params,
  ]) async {
    return _database!.rawQuery(sql, params);
  }

  /// Execute a write SQL statement.
  Future<void> execute(String sql, [List<dynamic>? params]) async {
    await _database!.execute(sql, params);
  }

  /// Stores a durable, non-sensitive audit record for a user action.
  Future<void> recordActivity({
    required String actorId,
    String? orderId,
    required String action,
    String? detail,
  }) {
    return execute(
      '''INSERT INTO activity_logs (actor_id, order_id, action, detail, created_at)
         VALUES (?, ?, ?, ?, ?)''',
      [actorId, orderId, action, detail, DateTime.now().toIso8601String()],
    );
  }

  /// Persists a technician application and role promotion as one unit of work.
  Future<UserModel> submitTechnicianApplication(
    TechnicianProfile profile,
  ) async {
    return _database!.transaction((transaction) async {
      final updatedUsers = await transaction.update(
        'users',
        {'role': 'technician'},
        where: 'id = ?',
        whereArgs: [profile.id],
      );
      if (updatedUsers != 1) {
        throw StateError('User tidak ditemukan');
      }

      await transaction.execute(
        '''INSERT INTO technician_profiles (
             id, shop_name, lat, lng, address, services, price_estimate,
             is_online, is_verified, ktp_url, sim_url, stnk_url, shop_photo_url,
             rating_avg, total_orders, created_at
           ) VALUES (?, ?, ?, ?, ?, ?, ?, 0, 0, ?, ?, ?, ?, 0, 0, ?)
           ON CONFLICT(id) DO UPDATE SET
             shop_name = excluded.shop_name,
             lat = excluded.lat,
             lng = excluded.lng,
             address = excluded.address,
             services = excluded.services,
             price_estimate = excluded.price_estimate,
             is_online = excluded.is_online,
             is_verified = excluded.is_verified,
             ktp_url = excluded.ktp_url,
             sim_url = excluded.sim_url,
             stnk_url = excluded.stnk_url,
             shop_photo_url = excluded.shop_photo_url,
             rating_avg = excluded.rating_avg,
             total_orders = excluded.total_orders,
             created_at = excluded.created_at''',
        [
          profile.id,
          profile.shopName,
          profile.lat,
          profile.lng,
          profile.address,
          TechnicianProfile.serializeServices(profile.services),
          profile.priceEstimate,
          profile.ktpUrl,
          profile.simUrl,
          profile.stnkUrl,
          profile.shopPhotoUrl,
          profile.createdAt.toIso8601String(),
        ],
      );

      final users = await transaction.query(
        'users',
        where: 'id = ?',
        whereArgs: [profile.id],
      );
      return UserModel.fromMap(users.single);
    });
  }

  /// Ensures one internal admin account exists for first-run local operation.
  /// Kept separate from schema initialization so unit tests start empty.
  Future<void> ensureInternalAdminSeeded() async {
    final existing = await query(
      "SELECT id FROM users WHERE role = 'admin' LIMIT 1",
    );
    if (existing.isNotEmpty) return;

    final passwordHash = sha256.convert(utf8.encode('admin123')).toString();
    await execute(
      '''INSERT OR IGNORE INTO users (
           id, email, full_name, role, password_hash, created_at
         ) VALUES (?, ?, ?, 'admin', ?, ?)''',
      [
        'admin-goban-internal',
        'admin@goban.id',
        'Admin GO-BAN',
        passwordHash,
        DateTime.now().toIso8601String(),
      ],
    );
  }

  /// Retained for existing callers. Local SQLite has no remote sync endpoint.
  Future<void> sync() async {}

  /// Close the database connection.
  Future<void> close() async {
    await _database?.close();
    _database = null;
    _isInitialized = false;
  }
}
