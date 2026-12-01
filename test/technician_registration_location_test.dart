import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goban/core/theme/app_theme.dart';
import 'package:goban/features/auth/bloc/auth_bloc.dart';
import 'package:goban/features/technician/screens/technician_register_screen.dart';
import 'package:goban/services/location_service.dart';
import 'package:latlong2/latlong.dart';

class _FakeLocationService extends LocationService {
  _FakeLocationService(this._responses);

  final List<LocationLookupResult> _responses;
  final List<bool> permissionRequests = [];

  @override
  Future<LocationLookupResult> lookupPosition({
    bool requestPermission = false,
  }) async {
    permissionRequests.add(requestPermission);
    return _responses.removeAt(0);
  }
}

Widget _app(LocationService locationService) {
  return BlocProvider(
    create: (_) => AuthBloc(),
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: TechnicianRegisterScreen(locationService: locationService),
    ),
  );
}

void main() {
  testWidgets('initial unavailable lookup stops loading and exposes recovery',
      (WidgetTester tester) async {
    final result = Completer<LocationLookupResult>();
    final service = _DeferredLocationService(result);

    await tester.pumpWidget(_app(service));

    expect(find.text('Menentukan lokasi toko...'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    result.complete(const LocationLookupResult.unavailable());
    await tester.pump();

    expect(find.text('Lokasi belum tersedia'), findsOneWidget);
    expect(find.text('Gunakan lokasi saat ini'), findsOneWidget);
    expect(find.text('Pilih lokasi manual'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('current-location recovery explicitly retries with permission',
      (WidgetTester tester) async {
    final service = _FakeLocationService([
      const LocationLookupResult.denied(),
      const LocationLookupResult.position(LatLng(-7.7956, 110.3695)),
    ]);

    await tester.pumpWidget(_app(service));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Gunakan lokasi saat ini'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Gunakan lokasi saat ini'));
    await tester.pump();

    expect(service.permissionRequests, [false, true]);
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byIcon(Icons.location_pin), findsOneWidget);
  });

  testWidgets('manual map requires a tap before it selects a location',
      (WidgetTester tester) async {
    final service = _FakeLocationService([
      const LocationLookupResult.disabled(),
    ]);

    await tester.pumpWidget(_app(service));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Pilih lokasi manual'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Pilih lokasi manual'));
    await tester.pump();

    expect(
      find.text('Peta lokasi netral - ketuk peta untuk menetapkan pin toko'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.location_pin), findsNothing);

    await tester.enterText(find.byType(TextFormField).at(0), 'Bengkel Aman');
    await tester.enterText(find.byType(TextFormField).at(1), 'Jalan Contoh 1');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Lanjut'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Lanjut'));
    await tester.pump();

    expect(find.text('Tentukan lokasi toko pada peta'), findsOneWidget);
    expect(find.text('Informasi toko'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byType(FlutterMap),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    tester.widget<FlutterMap>(find.byType(FlutterMap)).options.onTap!(
      const TapPosition(Offset.zero, Offset.zero),
      const LatLng(-6.2, 106.8),
    );
    await tester.pump();
    expect(find.byIcon(Icons.location_pin), findsOneWidget);
  });
}

class _DeferredLocationService extends LocationService {
  _DeferredLocationService(this.result);

  final Completer<LocationLookupResult> result;

  @override
  Future<LocationLookupResult> lookupPosition({
    bool requestPermission = false,
  }) {
    return result.future;
  }
}
