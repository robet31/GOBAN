import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goban/core/constants/enums.dart';
import 'package:goban/features/orders/bloc/order_bloc.dart';
import 'package:goban/features/orders/bloc/order_event.dart';
import 'package:goban/services/database_service.dart';
import 'package:goban/services/notification_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('creates an order for the customer who placed it', () async {
    dotenv.testLoad(fileInput: 'NTFY_BASE_URL=https://invalid.local');
    final database = DatabaseService.forTesting(databaseFactoryFfi);
    await database.initialize();
    await database.execute(
      '''INSERT INTO users (id, email, full_name, role, password_hash)
         VALUES (?, ?, ?, ?, ?)''',
      [
        'other-customer',
        'other@example.com',
        'Other Customer',
        'customer',
        'hash'
      ],
    );
    await database.execute(
      '''INSERT INTO users (id, email, full_name, role, password_hash)
         VALUES (?, ?, ?, ?, ?)''',
      ['customer-1', 'customer@example.com', 'Customer', 'customer', 'hash'],
    );
    await database.execute(
      '''INSERT INTO users (id, email, full_name, role, password_hash)
         VALUES (?, ?, ?, ?, ?)''',
      [
        'technician-1',
        'technician@example.com',
        'Technician',
        'technician',
        'hash'
      ],
    );
    await _insertTechnicianProfile(database, 'technician-1');

    final bloc = OrderBloc(
      db: database,
      notifications: NotificationService(db: database),
    );
    bloc.add(const OrderCreate(
      customerId: 'customer-1',
      technicianId: 'technician-1',
      serviceType: 'tambal_ban',
      customerLat: -6.21,
      customerLng: 106.81,
      paymentMethod: PaymentMethod.cash,
    ));

    await bloc.stream.firstWhere((state) => state is OrderCreated);
    final orders = await database.query('SELECT customer_id FROM orders');

    expect(orders, [
      {'customer_id': 'customer-1'},
    ]);

    await bloc.close();
    await database.close();
  });

  test('moves a created order through accept, ongoing, and complete', () async {
    dotenv.testLoad(fileInput: 'NTFY_BASE_URL=https://invalid.local');
    final database = DatabaseService.forTesting(databaseFactoryFfi);
    await database.initialize();
    await _insertUser(database, 'customer-1', UserRole.customer);
    await _insertUser(database, 'technician-1', UserRole.technician);
    await _insertTechnicianProfile(database, 'technician-1');
    final bloc = OrderBloc(
      db: database,
      notifications: NotificationService(db: database),
    );

    bloc.add(const OrderCreate(
      customerId: 'customer-1',
      technicianId: 'technician-1',
      serviceType: 'tambal_ban',
      customerLat: -6.21,
      customerLng: 106.81,
      paymentMethod: PaymentMethod.cash,
    ));
    final created = await bloc.stream
        .firstWhere((state) => state is OrderCreated) as OrderCreated;

    bloc.add(
        OrderAccept(orderId: created.order.id, technicianId: 'technician-1'));
    await _expectOrderStatus(bloc, OrderStatus.accepted);
    var order = await _orderRow(database, created.order.id);
    expect(order['technician_id'], 'technician-1');
    expect(order['accepted_at'], isNotNull);

    bloc.add(OrderStartService(
      orderId: created.order.id,
      technicianId: 'technician-1',
    ));
    await _expectOrderStatus(bloc, OrderStatus.ongoing);

    bloc.add(OrderComplete(
      orderId: created.order.id,
      technicianId: 'technician-1',
      finalPrice: 65000,
    ));
    await _expectOrderStatus(bloc, OrderStatus.completed);
    order = await _orderRow(database, created.order.id);
    final profile = await database.query(
      'SELECT total_orders FROM technician_profiles WHERE id = ?',
      ['technician-1'],
    );

    expect(order['price'], 65000);
    expect(order['completed_at'], isNotNull);
    expect(profile.single['total_orders'], 1);
    final activity = await database.query(
      'SELECT action, actor_id FROM activity_logs WHERE order_id = ? ORDER BY id',
      [created.order.id],
    );
    expect(
      activity,
      [
        {'action': 'order_created', 'actor_id': 'customer-1'},
        {'action': 'order_accepted', 'actor_id': 'technician-1'},
        {'action': 'service_started', 'actor_id': 'technician-1'},
        {'action': 'order_completed', 'actor_id': 'technician-1'},
      ],
    );

    await bloc.close();
    await database.close();
  });

  test('stores one review and recalculates the technician rating', () async {
    final database = DatabaseService.forTesting(databaseFactoryFfi);
    await database.initialize();
    await database.execute(
      '''INSERT INTO users (id, email, full_name, role, password_hash)
         VALUES (?, ?, ?, ?, ?)''',
      ['customer-1', 'customer@example.com', 'Customer', 'customer', 'hash'],
    );
    await database.execute(
      '''INSERT INTO users (id, email, full_name, role, password_hash)
         VALUES (?, ?, ?, ?, ?)''',
      [
        'technician-1',
        'technician@example.com',
        'Technician',
        'technician',
        'hash'
      ],
    );
    await _insertTechnicianProfile(database, 'technician-1', rating: 4.0);
    await database.execute(
      '''INSERT INTO orders (
           id, customer_id, technician_id, service_type, status,
           customer_lat, customer_lng, created_at
         ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)''',
      [
        'order-1',
        'customer-1',
        'technician-1',
        'tambal_ban',
        'completed',
        -6.21,
        106.81,
        DateTime.now().toIso8601String(),
      ],
    );
    await database.execute(
      '''INSERT INTO orders (
           id, customer_id, technician_id, service_type, status,
           customer_lat, customer_lng, created_at
         ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)''',
      [
        'pending-order',
        'customer-1',
        'technician-1',
        'tambal_ban',
        'ongoing',
        -6.21,
        106.81,
        DateTime.now().toIso8601String(),
      ],
    );
    await _insertUser(database, 'other-customer', UserRole.customer);

    final bloc = OrderBloc(db: database);
    final pendingOrderReview = _dispatchForError(
      bloc,
      const OrderSubmitReview(
        orderId: 'pending-order',
        reviewerId: 'customer-1',
        rating: 5,
      ),
    );
    expect((await pendingOrderReview).message, contains('selesai'));
    final unauthorizedReview = _dispatchForError(
      bloc,
      const OrderSubmitReview(
        orderId: 'order-1',
        reviewerId: 'other-customer',
        rating: 5,
      ),
    );
    expect((await unauthorizedReview).message, contains('selesai'));

    bloc.add(const OrderSubmitReview(
      orderId: 'order-1',
      reviewerId: 'customer-1',
      rating: 5,
      comment: 'Cepat dan rapi',
    ));

    await bloc.stream.firstWhere((state) => state is OrderReviewSubmitted);
    final reviews = await database.query('SELECT rating, comment FROM reviews');
    final profiles = await database.query(
      'SELECT rating_avg FROM technician_profiles WHERE id = ?',
      ['technician-1'],
    );

    expect(reviews, [
      {'rating': 5, 'comment': 'Cepat dan rapi'},
    ]);
    expect(profiles.single['rating_avg'], 5.0);

    final duplicateReview = _dispatchForError(
      bloc,
      const OrderSubmitReview(
        orderId: 'order-1',
        reviewerId: 'customer-1',
        rating: 5,
      ),
    );
    expect((await duplicateReview).message, contains('sudah dikirim'));

    await bloc.close();
    await database.close();
  });

  test(
      'rejects creation when the customer or requested technician is ineligible',
      () async {
    final database = await _databaseWithUsers();
    await _insertUser(database, 'not-customer', UserRole.technician);
    await _insertUser(database, 'offline-tech', UserRole.technician);
    await _insertTechnicianProfile(database, 'offline-tech', online: false);
    await _insertUser(database, 'unsupported-tech', UserRole.technician);
    await _insertTechnicianProfile(
      database,
      'unsupported-tech',
      services: '["ganti_oli"]',
    );
    final bloc = OrderBloc(
        db: database, notifications: NotificationService(db: database));

    final notCustomer = bloc.stream.firstWhere(
        (state) => state is OrderError && state.message.contains('customer'));
    bloc.add(const OrderCreate(
      customerId: 'not-customer',
      technicianId: 'technician-1',
      serviceType: 'tambal_ban',
      customerLat: -6.21,
      customerLng: 106.81,
      paymentMethod: PaymentMethod.cash,
    ));
    await notCustomer;

    final ineligibleTech = bloc.stream.firstWhere((state) =>
        state is OrderError && state.message.contains('tidak tersedia'));
    bloc.add(const OrderCreate(
      customerId: 'customer-1',
      technicianId: 'offline-tech',
      serviceType: 'tambal_ban',
      customerLat: -6.21,
      customerLng: 106.81,
      paymentMethod: PaymentMethod.cash,
    ));
    await ineligibleTech;

    final unsupportedTechnician = bloc.stream.firstWhere((state) =>
        state is OrderError && state.message.contains('tidak tersedia'));
    bloc.add(const OrderCreate(
      customerId: 'customer-1',
      technicianId: 'unsupported-tech',
      serviceType: 'tambal_ban',
      customerLat: -6.21,
      customerLng: 106.81,
      paymentMethod: PaymentMethod.cash,
    ));
    await unsupportedTechnician;
    expect(await database.query('SELECT id FROM orders'), isEmpty);
    await bloc.close();
    await database.close();
  });

  test('guards lifecycle ownership, rejection, cancellation, and completion',
      () async {
    final database = await _databaseWithUsers();
    await _insertUser(database, 'technician-2', UserRole.technician);
    await _insertTechnicianProfile(database, 'technician-2');
    final bloc = OrderBloc(
        db: database, notifications: NotificationService(db: database));
    final orderId = await _createOrder(bloc);
    final cancellableOrderId = await _createOrder(bloc);

    await _dispatchForStatus(
      bloc,
      OrderCancel(orderId: cancellableOrderId, customerId: 'customer-1'),
      OrderStatus.cancelled,
    );
    expect((await _orderRow(database, cancellableOrderId))['customer_id'],
        'customer-1');

    final unauthorizedAccept = _dispatchForError(
      bloc,
      OrderAccept(orderId: orderId, technicianId: 'technician-2'),
    );
    expect(
        (await unauthorizedAccept).message, contains('tidak dapat diterima'));
    var order = await _orderRow(database, orderId);
    expect(order['technician_id'], 'technician-1');
    expect(order['status'], OrderStatus.waiting.name);

    final unauthorizedReject = _dispatchForError(
      bloc,
      OrderReject(orderId: orderId, technicianId: 'technician-2'),
    );
    expect((await unauthorizedReject).message, contains('tidak dapat ditolak'));
    order = await _orderRow(database, orderId);
    expect(order['technician_id'], 'technician-1');
    expect(order['status'], OrderStatus.waiting.name);

    final rejection = _dispatchForStatus(
      bloc,
      OrderReject(orderId: orderId, technicianId: 'technician-1'),
      OrderStatus.waiting,
    );
    await rejection;
    order = await _orderRow(database, orderId);
    expect(order['technician_id'], isNull);
    expect(order['status'], OrderStatus.waiting.name);

    await _dispatchForStatus(
      bloc,
      OrderAccept(orderId: orderId, technicianId: 'technician-2'),
      OrderStatus.accepted,
    );
    // The local implementation only permits cancellation while waiting.
    final acceptedCancellation = _dispatchForError(
      bloc,
      OrderCancel(orderId: orderId, customerId: 'customer-1'),
    );
    expect(
      (await acceptedCancellation).message,
      contains('tidak dapat dibatalkan'),
    );
    final unauthorizedStart = _dispatchForError(
      bloc,
      OrderStartService(orderId: orderId, technicianId: 'technician-1'),
    );
    expect((await unauthorizedStart).message, contains('belum dapat memulai'));
    final unauthorizedCancel = _dispatchForError(
      bloc,
      OrderCancel(orderId: orderId, customerId: 'other-customer'),
    );
    expect(
        (await unauthorizedCancel).message, contains('tidak dapat dibatalkan'));
    expect((await _orderRow(database, orderId))['status'],
        OrderStatus.accepted.name);

    await _dispatchForStatus(
      bloc,
      OrderStartService(orderId: orderId, technicianId: 'technician-2'),
      OrderStatus.ongoing,
    );
    await _dispatchForStatus(
      bloc,
      OrderComplete(
        orderId: orderId,
        technicianId: 'technician-2',
        finalPrice: 50000,
      ),
      OrderStatus.completed,
    );

    final duplicateComplete = _dispatchForError(
      bloc,
      OrderComplete(
        orderId: orderId,
        technicianId: 'technician-2',
        finalPrice: 50000,
      ),
    );
    expect((await duplicateComplete).message,
        contains('belum dapat diselesaikan'));
    final profile = await database.query(
      'SELECT total_orders FROM technician_profiles WHERE id = ?',
      ['technician-2'],
    );
    expect(profile.single['total_orders'], 1);
    await bloc.close();
    await database.close();
  });

  test('rejects oversized or invalid order data before persistence', () async {
    final database = await _databaseWithUsers();
    final bloc = OrderBloc(
      db: database,
      notifications: NotificationService(db: database),
    );

    final invalidLocation = _dispatchForError(
      bloc,
      const OrderCreate(
        customerId: 'customer-1',
        technicianId: 'technician-1',
        serviceType: 'tambal_ban',
        customerLat: 91,
        customerLng: 106.81,
        paymentMethod: PaymentMethod.cash,
      ),
    );
    expect((await invalidLocation).message, 'Lokasi order tidak valid');

    final oversizedDescription = _dispatchForError(
      bloc,
      OrderCreate(
        customerId: 'customer-1',
        technicianId: 'technician-1',
        serviceType: 'tambal_ban',
        description: 'x' * 1001,
        customerLat: -6.21,
        customerLng: 106.81,
        paymentMethod: PaymentMethod.cash,
      ),
    );
    expect((await oversizedDescription).message, contains('maksimal'));
    expect(await database.query('SELECT id FROM orders'), isEmpty);

    await bloc.close();
    await database.close();
  });
}

Future<DatabaseService> _databaseWithUsers() async {
  dotenv.testLoad(fileInput: 'NTFY_BASE_URL=https://invalid.local');
  final database = DatabaseService.forTesting(databaseFactoryFfi);
  await database.initialize();
  await _insertUser(database, 'customer-1', UserRole.customer);
  await _insertUser(database, 'other-customer', UserRole.customer);
  await _insertUser(database, 'technician-1', UserRole.technician);
  await _insertTechnicianProfile(database, 'technician-1');
  return database;
}

Future<void> _insertTechnicianProfile(
  DatabaseService database,
  String id, {
  bool online = true,
  bool verified = true,
  double rating = 0,
  String services = '["tambal_ban"]',
}) {
  return database.execute(
    '''INSERT INTO technician_profiles
       (id, lat, lng, services, is_online, is_verified, rating_avg)
       VALUES (?, ?, ?, ?, ?, ?, ?)''',
    [id, -6.2, 106.8, services, online ? 1 : 0, verified ? 1 : 0, rating],
  );
}

Future<String> _createOrder(OrderBloc bloc) async {
  final created = bloc.stream.firstWhere((state) => state is OrderCreated);
  bloc.add(const OrderCreate(
    customerId: 'customer-1',
    technicianId: 'technician-1',
    serviceType: 'tambal_ban',
    customerLat: -6.21,
    customerLng: 106.81,
    paymentMethod: PaymentMethod.cash,
  ));
  return (await created as OrderCreated).order.id;
}

Future<void> _insertUser(
  DatabaseService database,
  String id,
  UserRole role,
) {
  return database.execute(
    '''INSERT INTO users (id, email, full_name, role, password_hash)
       VALUES (?, ?, ?, ?, ?)''',
    [id, '$id@example.com', id, role.name, 'hash'],
  );
}

Future<Map<String, dynamic>> _orderRow(
  DatabaseService database,
  String orderId,
) async {
  final rows =
      await database.query('SELECT * FROM orders WHERE id = ?', [orderId]);
  return rows.single;
}

Future<void> _expectOrderStatus(OrderBloc bloc, OrderStatus expected) async {
  final state = await bloc.stream.firstWhere(
    (state) => state is OrderDetailLoaded && state.order.status == expected,
  ) as OrderDetailLoaded;
  expect(state.order.status, expected);
}

Future<OrderError> _dispatchForError(OrderBloc bloc, OrderEvent event) async {
  final error = bloc.stream.firstWhere((state) => state is OrderError);
  bloc.add(event);
  return await error as OrderError;
}

Future<void> _dispatchForStatus(
  OrderBloc bloc,
  OrderEvent event,
  OrderStatus status,
) async {
  final result = _expectOrderStatus(bloc, status);
  bloc.add(event);
  await result;
}
