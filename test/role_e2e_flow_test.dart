import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goban/core/constants/enums.dart';
import 'package:goban/core/router/app_router.dart';
import 'package:goban/core/router/routes.dart';
import 'package:goban/core/theme/app_theme.dart';
import 'package:goban/core/widgets/bango_mascot.dart';
import 'package:goban/features/auth/bloc/auth_bloc.dart';
import 'package:goban/features/auth/bloc/auth_event.dart';
import 'package:goban/features/auth/bloc/auth_state.dart';
import 'package:goban/features/chat/bloc/chat_bloc.dart';
import 'package:goban/features/chat/bloc/chat_event.dart';
import 'package:goban/features/map/bloc/map_bloc.dart';
import 'package:goban/features/map/bloc/map_event.dart';
import 'package:goban/features/orders/bloc/order_bloc.dart';
import 'package:goban/features/orders/bloc/order_event.dart';
import 'package:goban/features/orders/screens/order_tracking_screen.dart';
import 'package:goban/features/orders/widgets/service_selector.dart';
import 'package:goban/features/technician/screens/verification_pending_screen.dart';
import 'package:goban/models/technician_profile.dart';
import 'package:goban/services/auth_service.dart';
import 'package:goban/services/database_service.dart';
import 'package:goban/services/location_service.dart';
import 'package:goban/services/notification_service.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MemorySessionStorage implements AuthSessionStorage {
  final values = <String, String>{};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write({required String key, required String value}) async =>
      values[key] = value;
}

class _FixedLocationService extends LocationService {
  _FixedLocationService(this.position);
  final LatLng position;

  @override
  Future<LatLng?> getCurrentPosition({bool requestPermission = false}) async =>
      position;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
      'full 3-role lifecycle persists inputs across customer, technician, and admin',
      () async {
    dotenv.testLoad(fileInput: 'NTFY_BASE_URL=https://invalid.local');
    final db = DatabaseService.forTesting(databaseFactoryFfi);
    await db.initialize();
    await db.ensureInternalAdminSeeded();

    final adminSession = _MemorySessionStorage();
    final customerSession = _MemorySessionStorage();
    final techSession = _MemorySessionStorage();

    // 1. Seeded internal admin can log in.
    final adminAuth = AuthService(db: db, sessionStorage: adminSession);
    final adminUser = await adminAuth.login(
      email: 'admin@goban.id',
      password: 'admin123',
    );
    expect(adminUser.role, UserRole.admin);

    // 2. Customer registers and adds a pending UGC location.
    final customerAuth = AuthService(db: db, sessionStorage: customerSession);
    final customer = await customerAuth.register(
      email: 'rina@example.com',
      password: 'password123',
      fullName: 'Rina Pengendara',
      role: UserRole.customer.name,
      phone: '081234567890',
    );
    await db.execute(
      '''INSERT INTO locations (name, lat, lng, category, address, added_by, status, created_at)
         VALUES (?, ?, ?, ?, ?, ?, 'pending', ?)''',
      [
        'Tambal Ban Pak Eko',
        -6.210,
        106.820,
        'tambal_ban',
        'Jl. Sudirman 10',
        customer.id,
        DateTime(2026).toIso8601String(),
      ],
    );

    // 3. Technician registers and submits workshop profile.
    final techAuth = AuthService(db: db, sessionStorage: techSession);
    final techUser = await techAuth.register(
      email: 'budi@example.com',
      password: 'password123',
      fullName: 'Budi Teknisi',
      role: UserRole.technician.name,
      phone: '089876543210',
    );
    await techAuth.submitTechnicianApplication(
      TechnicianProfile(
        id: techUser.id,
        shopName: 'Bengkel Budi Jaya',
        lat: -6.209,
        lng: 106.846,
        address: 'Jl. Merdeka 5',
        services: const ['tambal_ban', 'ganti_oli'],
        priceEstimate: 15000,
        createdAt: DateTime(2026),
      ),
    );
    expect(
      await AppRouter.resolveLandingRoute(
        techUser,
        technicianVerificationLookup: (id) async {
          final r = await db.query(
              'SELECT is_verified FROM technician_profiles WHERE id = ?', [id]);
          return r.isNotEmpty && r.first['is_verified'] == 1;
        },
      ),
      Routes.verificationPending,
    );

    // Map must NOT expose unverified technician or pending UGC location yet.
    final mapBloc = MapBloc(
      db: db,
      locationService: _FixedLocationService(const LatLng(-6.2088, 106.8456)),
    );
    final emptyMapFuture = mapBloc.stream.firstWhere((s) => s is MapLoaded);
    mapBloc.add(const MapLoadMarkers());
    final emptyMap = await emptyMapFuture as MapLoaded;
    expect(emptyMap.markers, isEmpty);

    // 4. Admin approves technician & location, technician goes online.
    await db.execute(
      'UPDATE technician_profiles SET is_verified = 1, is_online = 1 WHERE id = ?',
      [techUser.id],
    );
    await db.execute(
      "UPDATE locations SET status = 'approved' WHERE name = ?",
      ['Tambal Ban Pak Eko'],
    );
    expect(
      await AppRouter.resolveLandingRoute(
        techUser,
        technicianVerificationLookup: (id) async {
          final r = await db.query(
              'SELECT is_verified FROM technician_profiles WHERE id = ?', [id]);
          return r.isNotEmpty && r.first['is_verified'] == 1;
        },
      ),
      Routes.technicianDashboard,
    );

    final loadedMapFuture = mapBloc.stream.firstWhere((s) => s is MapLoaded);
    mapBloc.add(const MapLoadMarkers());
    final loadedMap = await loadedMapFuture as MapLoaded;
    expect(loadedMap.markers.length, 2);

    // 5. Customer creates order, technician accepts/starts/completes, chat + review work.
    final orderBloc = OrderBloc(
      db: db,
      notifications: NotificationService(db: db),
    );
    final createdFuture = orderBloc.stream.firstWhere((s) => s is OrderCreated);
    orderBloc.add(OrderCreate(
      customerId: customer.id,
      technicianId: techUser.id,
      serviceType: 'tambal_ban',
      description: 'Ban belakang bocor',
      customerLat: -6.2095,
      customerLng: 106.8465,
      customerAddress: 'Jl. Melati 12',
      price: 15000,
      paymentMethod: PaymentMethod.cash,
    ));
    final created = (await createdFuture as OrderCreated).order;

    final acceptedFuture = orderBloc.stream.firstWhere((s) =>
        s is OrderDetailLoaded && s.order.status == OrderStatus.accepted);
    orderBloc.add(OrderAccept(orderId: created.id, technicianId: techUser.id));
    await acceptedFuture;

    // Chat between customer and technician persists in SQLite.
    final chatBloc = ChatBloc(db: db)..setCurrentUserId(customer.id);
    final chatLoaded1 = chatBloc.stream.firstWhere((s) => s is ChatLoaded);
    chatBloc.add(ChatSendMessage(
      orderId: created.id,
      senderId: customer.id,
      message: 'Saya tunggu di depan warung.',
    ));
    final messages = (await chatLoaded1 as ChatLoaded).messages;
    expect(messages.single.message, 'Saya tunggu di depan warung.');

    final ongoingFuture = orderBloc.stream.firstWhere(
        (s) => s is OrderDetailLoaded && s.order.status == OrderStatus.ongoing);
    orderBloc
        .add(OrderStartService(orderId: created.id, technicianId: techUser.id));
    await ongoingFuture;

    final completedFuture = orderBloc.stream.firstWhere((s) =>
        s is OrderDetailLoaded && s.order.status == OrderStatus.completed);
    orderBloc.add(OrderComplete(
      orderId: created.id,
      technicianId: techUser.id,
      finalPrice: 20000,
    ));
    await completedFuture;

    final reviewFuture =
        orderBloc.stream.firstWhere((s) => s is OrderReviewSubmitted);
    orderBloc.add(OrderSubmitReview(
      orderId: created.id,
      reviewerId: customer.id,
      rating: 5,
      comment: 'Cepat dan ramah',
    ));
    await reviewFuture;

    final techProfileRow = await db.query(
      'SELECT rating_avg, total_orders FROM technician_profiles WHERE id = ?',
      [techUser.id],
    );
    expect(techProfileRow.single['rating_avg'], 5.0);
    expect(techProfileRow.single['total_orders'], 1);

    await chatBloc.close();
    await orderBloc.close();
    await mapBloc.close();
    await db.close();
  });

  testWidgets('BanGoMascot falls back to PNG when reduced motion is enabled',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(body: BanGoMascot(pose: BanGoPose.wave, width: 120)),
        ),
      ),
    );
    final img = tester.widget<Image>(find.byType(Image));
    expect((img.image as AssetImage).assetName, 'assets/mascot/bango_wave.png');

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const MediaQuery(
          data: MediaQueryData(disableAnimations: false),
          child: Scaffold(body: BanGoMascot(pose: BanGoPose.wave, width: 120)),
        ),
      ),
    );
    final gifImg = tester.widget<Image>(find.byType(Image));
    expect((gifImg.image as AssetImage).assetName,
        'assets/mascot/animated/bango_wave.gif');
  });

  testWidgets('ServiceSelector disables unsupported technician services',
      (WidgetTester tester) async {
    ServiceType? selected;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: ServiceSelector(
            selected: ServiceType.tambalBan,
            supportedServices: const ['tambal_ban'],
            onChanged: (v) => selected = v,
          ),
        ),
      ),
    );

    await tester.tap(find.bySemanticsLabel('Ganti Oli'));
    expect(selected, isNull);
    await tester.tap(find.bySemanticsLabel('Tambal Ban'));
    expect(selected, ServiceType.tambalBan);
  });

  testWidgets(
      'VerificationPendingScreen exposes status check and logout action',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => AuthBloc(),
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const VerificationPendingScreen(),
        ),
      ),
    );

    expect(find.text('Cek Status Verifikasi'), findsOneWidget);
    expect(find.byTooltip('Keluar'), findsOneWidget);
  });

  testWidgets(
      'OrderTrackingScreen completion dialog completes service without assertion and exposes fallback Back',
      (WidgetTester tester) async {
    sqfliteFfiInit();
    dotenv.testLoad(fileInput: 'IMGBB_API_KEY=');
    late DatabaseService db;
    late AuthService techAuth;
    late String techId;
    late String orderId;
    late OrderBloc orderBloc;
    late AuthBloc authBloc;

    await tester.runAsync(() async {
      db = DatabaseService.forTesting(databaseFactoryFfi);
      await db.initialize();
      final custAuth =
          AuthService(db: db, sessionStorage: _MemorySessionStorage());
      final customer = await custAuth.register(
        email: 'cust_dlg@example.com',
        password: 'password123',
        fullName: 'Rina',
        role: UserRole.customer.name,
      );
      techAuth = AuthService(db: db, sessionStorage: _MemorySessionStorage());
      final tech = await techAuth.register(
        email: 'tech_dlg@example.com',
        password: 'password123',
        fullName: 'Surya',
        role: UserRole.technician.name,
      );
      techId = tech.id;
      await techAuth.submitTechnicianApplication(
        TechnicianProfile(
          id: tech.id,
          shopName: 'Surya Motor',
          lat: -6.2,
          lng: 106.8,
          address: 'Jl. Thamrin 8',
          services: const ['tambal_ban'],
          priceEstimate: 15000,
          createdAt: DateTime(2026),
        ),
      );
      await db.execute(
        'UPDATE technician_profiles SET is_verified = 1, is_online = 1 WHERE id = ?',
        [tech.id],
      );

      orderBloc = OrderBloc(
        db: db,
        notifications: NotificationService(db: db),
      );
      final createdFuture =
          orderBloc.stream.firstWhere((s) => s is OrderCreated);
      orderBloc.add(OrderCreate(
        customerId: customer.id,
        technicianId: tech.id,
        serviceType: 'tambal_ban',
        customerLat: -6.2,
        customerLng: 106.8,
        price: 15000,
        paymentMethod: PaymentMethod.cash,
      ));
      final order = (await createdFuture as OrderCreated).order;
      orderId = order.id;
      final accFuture = orderBloc.stream.firstWhere((s) =>
          s is OrderDetailLoaded && s.order.status == OrderStatus.accepted);
      orderBloc.add(OrderAccept(orderId: order.id, technicianId: tech.id));
      await accFuture;
      final ongoingFuture = orderBloc.stream.firstWhere((s) =>
          s is OrderDetailLoaded && s.order.status == OrderStatus.ongoing);
      orderBloc
          .add(OrderStartService(orderId: order.id, technicianId: tech.id));
      await ongoingFuture;

      authBloc = AuthBloc(authService: techAuth);
      final authFuture = authBloc.stream
          .firstWhere((s) => s is AuthAuthenticated && s.user.id == techId);
      authBloc.add(const AuthCheckRequested());
      await authFuture;
    });

    final router = GoRouter(
      initialLocation: Routes.orderTrackingPath(orderId),
      routes: [
        GoRoute(
          path: Routes.technicianDashboard,
          builder: (_, __) => const Scaffold(body: Text('Tech Home')),
        ),
        GoRoute(
          path: Routes.orderTracking,
          builder: (_, state) =>
              OrderTrackingScreen(orderId: state.pathParameters['orderId']!),
        ),
      ],
    );

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: authBloc),
          BlocProvider.value(value: orderBloc),
        ],
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: router,
        ),
      ),
    );
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final finishButton = find.text('Selesaikan servis');
    await tester.tap(finishButton);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Selesaikan'), findsOneWidget);
    await tester.tap(find.text('Selesaikan'));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    expect(find.text('Servis selesai!'), findsOneWidget);

    await tester.tap(find.byTooltip('Kembali'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Tech Home'), findsOneWidget);

    router.dispose();
    await tester.runAsync(() async {
      await authBloc.close();
      await orderBloc.close();
      await db.close();
    });
  });
}
