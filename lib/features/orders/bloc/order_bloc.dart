import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import '../../../core/constants/enums.dart';
import '../../../core/utils/haversine.dart';
import '../../../core/utils/validators.dart';
import '../../../models/order_model.dart';
import '../../../services/database_service.dart';
import '../../../services/notification_service.dart';
import 'order_event.dart';

/// Order BLoC — manages order lifecycle
class OrderBloc extends Bloc<OrderEvent, OrderState> {
  final DatabaseService _db;
  final NotificationService _notifications;

  OrderBloc({
    DatabaseService? db,
    NotificationService? notifications,
  })  : _db = db ?? DatabaseService.instance,
        _notifications = notifications ?? NotificationService(),
        super(const OrderInitial()) {
    on<OrderCreate>(_onCreate);
    on<OrderLoadHistory>(_onLoadHistory);
    on<OrderLoadDetail>(_onLoadDetail);
    on<OrderAccept>(_onAccept);
    on<OrderReject>(_onReject);
    on<OrderStartService>(_onStartService);
    on<OrderComplete>(_onComplete);
    on<OrderCancel>(_onCancel);
    on<OrderLoadIncoming>(_onLoadIncoming);
    on<OrderSubmitReview>(_onSubmitReview);
  }

  Future<void> _onCreate(OrderCreate event, Emitter<OrderState> emit) async {
    emit(const OrderLoading());
    final validationError = _validateOrderCreate(event);
    if (validationError != null) {
      emit(OrderError(validationError));
      return;
    }
    try {
      final customer = await _db.query(
        "SELECT id FROM users WHERE id = ? AND role = 'customer'",
        [event.customerId],
      );
      if (customer.isEmpty) {
        emit(const OrderError('Pembuat order harus merupakan customer'));
        return;
      }

      final technician = await _eligibleTechnician(
        event.technicianId,
        event.serviceType,
      );
      if (technician == null) {
        emit(const OrderError(
          'Teknisi tidak tersedia atau tidak mendukung layanan ini',
        ));
        return;
      }

      final orderId = const Uuid().v4();
      final now = DateTime.now();

      final distanceKm = Haversine.distance(
        event.customerLat,
        event.customerLng,
        (technician['lat'] as num).toDouble(),
        (technician['lng'] as num).toDouble(),
      );

      await _db.execute(
        '''INSERT INTO orders (id, customer_id, technician_id, service_type, 
           description, status, customer_lat, customer_lng, customer_address, 
           price, payment_method, distance_km, created_at)
           VALUES (?, ?,
           ?, ?, ?, 'waiting', ?, ?, ?, ?, ?, ?, ?)''',
        [
          orderId,
          event.customerId,
          event.technicianId,
          event.serviceType,
          event.description,
          event.customerLat,
          event.customerLng,
          event.customerAddress,
          event.price,
          event.paymentMethod.name,
          distanceKm,
          now.toIso8601String(),
        ],
      );

      // Notify technician
      await _notifications.notifyNewOrder(
        technicianId: event.technicianId,
        serviceType: event.serviceType,
        distanceKm: distanceKm,
      );

      await _db.recordActivity(
        actorId: event.customerId,
        orderId: orderId,
        action: 'order_created',
        detail: event.serviceType,
      );

      await _db.sync();

      final order = OrderModel(
        id: orderId,
        customerId: event.customerId,
        technicianId: event.technicianId,
        serviceType: event.serviceType,
        description: event.description,
        customerLat: event.customerLat,
        customerLng: event.customerLng,
        customerAddress: event.customerAddress,
        price: event.price,
        paymentMethod: event.paymentMethod,
        distanceKm: distanceKm,
        createdAt: now,
      );

      emit(OrderCreated(order));
    } catch (_) {
      emit(const OrderError('Order belum dapat dibuat. Silakan coba lagi.'));
    }
  }

  Future<void> _onLoadHistory(
      OrderLoadHistory event, Emitter<OrderState> emit) async {
    emit(const OrderLoading());
    try {
      final String whereClause;
      if (event.role == UserRole.admin) {
        whereClause = '1=1';
      } else if (event.role == UserRole.technician) {
        whereClause = 'o.technician_id = ?';
      } else {
        whereClause = 'o.customer_id = ?';
      }

      final results = await _db.query(
        '''SELECT o.*, 
           c.full_name as customer_name,
           t.full_name as technician_name
           FROM orders o 
           LEFT JOIN users c ON o.customer_id = c.id
           LEFT JOIN users t ON o.technician_id = t.id
           WHERE $whereClause
           ORDER BY o.created_at DESC
           LIMIT 50''',
        event.role == UserRole.admin ? null : [event.userId],
      );

      final orders = results.map((m) => OrderModel.fromMap(m)).toList();
      emit(OrderHistoryLoaded(orders));
    } catch (_) {
      emit(const OrderError('Riwayat order belum dapat dimuat.'));
    }
  }

  Future<void> _onLoadDetail(
      OrderLoadDetail event, Emitter<OrderState> emit) async {
    emit(const OrderLoading());
    try {
      final results = await _db.query(
        '''SELECT o.*, 
           c.full_name as customer_name,
           t.full_name as technician_name,
           t.phone as technician_phone,
           t.avatar_url as technician_avatar,
           tp.rating_avg as technician_rating
           FROM orders o 
           LEFT JOIN users c ON o.customer_id = c.id
           LEFT JOIN users t ON o.technician_id = t.id
           LEFT JOIN technician_profiles tp ON o.technician_id = tp.id
           WHERE o.id = ?''',
        [event.orderId],
      );

      if (results.isEmpty) {
        emit(const OrderError('Order tidak ditemukan'));
        return;
      }

      emit(OrderDetailLoaded(OrderModel.fromMap(results.first)));
    } catch (_) {
      emit(const OrderError('Detail order belum dapat dimuat.'));
    }
  }

  Future<void> _onAccept(OrderAccept event, Emitter<OrderState> emit) async {
    try {
      final order = await _order(event.orderId);
      if (order == null) {
        emit(const OrderError('Order tidak ditemukan'));
        return;
      }
      if (order['status'] != OrderStatus.waiting.name ||
          (order['technician_id'] != null &&
              order['technician_id'] != event.technicianId)) {
        emit(const OrderError('Order tidak dapat diterima oleh teknisi ini'));
        return;
      }
      if (await _eligibleTechnician(
              event.technicianId, order['service_type'] as String) ==
          null) {
        emit(const OrderError(
          'Teknisi tidak tersedia atau tidak mendukung layanan ini',
        ));
        return;
      }
      final now = DateTime.now().toIso8601String();
      await _db.execute(
        '''UPDATE orders SET status = 'accepted', technician_id = ?, accepted_at = ?
           WHERE id = ? AND status = 'waiting'
           AND (technician_id IS NULL OR technician_id = ?)''',
        [event.technicianId, now, event.orderId, event.technicianId],
      );
      if (!await _didChange()) {
        emit(const OrderError('Order tidak dapat diterima oleh teknisi ini'));
        return;
      }
      await _db.recordActivity(
        actorId: event.technicianId,
        orderId: event.orderId,
        action: 'order_accepted',
      );
      await _db.sync();
      add(OrderLoadDetail(event.orderId));
    } catch (_) {
      emit(const OrderError('Order belum dapat diterima. Silakan coba lagi.'));
    }
  }

  Future<void> _onReject(OrderReject event, Emitter<OrderState> emit) async {
    try {
      if (!await _isTechnician(event.technicianId)) {
        emit(const OrderError('Penolakan hanya dapat dilakukan oleh teknisi'));
        return;
      }
      await _db.execute(
        '''UPDATE orders SET technician_id = NULL
           WHERE id = ? AND technician_id = ? AND status = 'waiting' ''',
        [event.orderId, event.technicianId],
      );
      if (!await _didChange()) {
        emit(const OrderError('Order tidak dapat ditolak oleh teknisi ini'));
        return;
      }
      await _db.recordActivity(
        actorId: event.technicianId,
        orderId: event.orderId,
        action: 'order_rejected',
      );
      await _db.sync();
      add(OrderLoadDetail(event.orderId));
    } catch (_) {
      emit(const OrderError('Order belum dapat ditolak. Silakan coba lagi.'));
    }
  }

  Future<void> _onStartService(
      OrderStartService event, Emitter<OrderState> emit) async {
    try {
      if (!await _isTechnician(event.technicianId)) {
        emit(const OrderError('Servis hanya dapat dimulai oleh teknisi'));
        return;
      }
      await _db.execute(
        '''UPDATE orders SET status = 'ongoing'
           WHERE id = ? AND technician_id = ? AND status = 'accepted' ''',
        [event.orderId, event.technicianId],
      );
      if (!await _didChange()) {
        emit(const OrderError('Order belum dapat memulai servis'));
        return;
      }
      await _db.recordActivity(
        actorId: event.technicianId,
        orderId: event.orderId,
        action: 'service_started',
      );
      await _db.sync();
      add(OrderLoadDetail(event.orderId));
    } catch (_) {
      emit(const OrderError('Servis belum dapat dimulai. Silakan coba lagi.'));
    }
  }

  Future<void> _onComplete(
      OrderComplete event, Emitter<OrderState> emit) async {
    try {
      if (event.finalPrice < 0 || event.finalPrice > Validators.maxPrice) {
        emit(const OrderError('Harga akhir tidak valid'));
        return;
      }
      if (!await _isTechnician(event.technicianId)) {
        emit(const OrderError('Servis hanya dapat diselesaikan oleh teknisi'));
        return;
      }
      final now = DateTime.now().toIso8601String();
      await _db.execute(
        '''UPDATE orders SET status = 'completed', price = ?, completed_at = ?
           WHERE id = ? AND technician_id = ? AND status = 'ongoing' ''',
        [event.finalPrice, now, event.orderId, event.technicianId],
      );
      if (!await _didChange()) {
        emit(const OrderError('Order belum dapat diselesaikan'));
        return;
      }

      await _db.execute(
        'UPDATE technician_profiles SET total_orders = total_orders + 1 WHERE id = ?',
        [event.technicianId],
      );

      await _db.recordActivity(
        actorId: event.technicianId,
        orderId: event.orderId,
        action: 'order_completed',
        detail: 'final_price:${event.finalPrice}',
      );

      await _db.sync();
      add(OrderLoadDetail(event.orderId));
    } catch (_) {
      emit(const OrderError(
          'Order belum dapat diselesaikan. Silakan coba lagi.'));
    }
  }

  Future<void> _onCancel(OrderCancel event, Emitter<OrderState> emit) async {
    try {
      final customer = await _db.query(
        "SELECT id FROM users WHERE id = ? AND role = 'customer'",
        [event.customerId],
      );
      if (customer.isEmpty) {
        emit(
            const OrderError('Pembatalan hanya dapat dilakukan oleh customer'));
        return;
      }
      await _db.execute(
        '''UPDATE orders SET status = 'cancelled'
           WHERE id = ? AND customer_id = ? AND status = 'waiting' ''',
        [event.orderId, event.customerId],
      );
      if (!await _didChange()) {
        emit(const OrderError('Order tidak dapat dibatalkan'));
        return;
      }
      await _db.recordActivity(
        actorId: event.customerId,
        orderId: event.orderId,
        action: 'order_cancelled',
      );
      await _db.sync();
      add(OrderLoadDetail(event.orderId));
    } catch (_) {
      emit(
          const OrderError('Order belum dapat dibatalkan. Silakan coba lagi.'));
    }
  }

  Future<void> _onLoadIncoming(
      OrderLoadIncoming event, Emitter<OrderState> emit) async {
    emit(const OrderLoading());
    try {
      final results = await _db.query(
        '''SELECT o.*, c.full_name as customer_name
           FROM orders o
           LEFT JOIN users c ON o.customer_id = c.id
           WHERE (o.technician_id = ? OR o.technician_id IS NULL)
           AND o.status = 'waiting'
           ORDER BY o.created_at DESC''',
        [event.technicianId],
      );
      final orders = results.map((m) => OrderModel.fromMap(m)).toList();
      emit(OrderIncomingLoaded(orders));
    } catch (_) {
      emit(const OrderError('Order masuk belum dapat dimuat.'));
    }
  }

  Future<void> _onSubmitReview(
      OrderSubmitReview event, Emitter<OrderState> emit) async {
    emit(const OrderLoading());
    try {
      final orders = await _db.query(
        '''SELECT o.technician_id, o.status
           FROM orders o
           INNER JOIN users u ON u.id = o.customer_id
           WHERE o.id = ? AND o.customer_id = ? AND u.role = 'customer' ''',
        [event.orderId, event.reviewerId],
      );
      if (orders.isEmpty ||
          orders.first['status'] != OrderStatus.completed.name) {
        emit(const OrderError(
            'Review hanya dapat dikirim untuk order yang selesai'));
        return;
      }

      final technicianId = orders.first['technician_id'] as String?;
      if (technicianId == null) {
        emit(const OrderError('Teknisi pada order tidak ditemukan'));
        return;
      }

      if (event.rating < 1 || event.rating > 5) {
        emit(const OrderError('Rating harus antara 1 dan 5'));
        return;
      }
      final commentError = Validators.optionalText(
        event.comment,
        maxLength: Validators.maxOrderDescriptionLength,
        fieldName: 'Komentar',
      );
      if (commentError != null) {
        emit(OrderError(commentError));
        return;
      }
      final existingReview = await _db.query(
        'SELECT id FROM reviews WHERE order_id = ?',
        [event.orderId],
      );
      if (existingReview.isNotEmpty) {
        emit(const OrderError('Review untuk order ini sudah dikirim'));
        return;
      }

      await _db.execute(
        '''INSERT INTO reviews (order_id, reviewer_id, rating, comment, created_at)
           VALUES (?, ?, ?, ?, ?)''',
        [
          event.orderId,
          event.reviewerId,
          event.rating,
          event.comment,
          DateTime.now().toIso8601String(),
        ],
      );
      await _db.execute(
        '''UPDATE technician_profiles
           SET rating_avg = COALESCE((
             SELECT AVG(r.rating)
             FROM reviews r
             INNER JOIN orders o ON o.id = r.order_id
             WHERE o.technician_id = technician_profiles.id
           ), 0)
           WHERE id = ?''',
        [technicianId],
      );
      await _db.recordActivity(
        actorId: event.reviewerId,
        orderId: event.orderId,
        action: 'review_submitted',
        detail: 'rating:${event.rating}',
      );
      await _db.sync();
      emit(const OrderReviewSubmitted());
    } catch (_) {
      emit(const OrderError('Review belum dapat dikirim. Silakan coba lagi.'));
    }
  }

  Future<Map<String, dynamic>?> _order(String orderId) async {
    final orders = await _db.query(
      'SELECT id, technician_id, service_type, status FROM orders WHERE id = ?',
      [orderId],
    );
    return orders.isEmpty ? null : orders.first;
  }

  Future<bool> _isTechnician(String userId) async {
    final users = await _db.query(
      "SELECT id FROM users WHERE id = ? AND role = 'technician'",
      [userId],
    );
    return users.isNotEmpty;
  }

  Future<Map<String, dynamic>?> _eligibleTechnician(
    String technicianId,
    String serviceType,
  ) async {
    final profiles = await _db.query(
      '''SELECT tp.lat, tp.lng, tp.services
         FROM technician_profiles tp
         INNER JOIN users u ON u.id = tp.id
         WHERE tp.id = ? AND u.role = 'technician'
         AND tp.is_online = 1 AND tp.is_verified = 1''',
      [technicianId],
    );
    if (profiles.isEmpty) return null;

    final services = profiles.first['services'];
    if (services is! String) return null;
    try {
      final decoded = jsonDecode(services);
      if (decoded is! List || !decoded.contains(serviceType)) return null;
    } on FormatException {
      return null;
    }
    return profiles.first;
  }

  Future<bool> _didChange() async {
    final result = await _db.query('SELECT changes() AS count');
    return (result.single['count'] as num) == 1;
  }

  String? _validateOrderCreate(OrderCreate event) {
    if (event.customerId.trim().isEmpty || event.technicianId.trim().isEmpty) {
      return 'Data order tidak valid';
    }
    if (!ServiceType.values
        .map((service) => service.dbValue)
        .contains(event.serviceType)) {
      return 'Jenis layanan tidak valid';
    }
    if (!event.customerLat.isFinite ||
        !event.customerLng.isFinite ||
        event.customerLat < -90 ||
        event.customerLat > 90 ||
        event.customerLng < -180 ||
        event.customerLng > 180) {
      return 'Lokasi order tidak valid';
    }
    if (event.price != null &&
        (event.price! < 0 || event.price! > Validators.maxPrice)) {
      return 'Harga order tidak valid';
    }
    return Validators.optionalText(
          event.description,
          maxLength: Validators.maxOrderDescriptionLength,
          fieldName: 'Detail kerusakan',
        ) ??
        Validators.optionalText(
          event.customerAddress,
          maxLength: Validators.maxAddressLength,
          fieldName: 'Alamat',
        );
  }
}
