import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goban/core/theme/app_theme.dart';
import 'package:goban/features/map/bloc/map_event.dart';
import 'package:goban/features/map/widgets/map_ui.dart';
import 'package:goban/features/map/widgets/pulsing_dot.dart';
import 'package:latlong2/latlong.dart';

Widget _app(Widget child, {bool disableAnimations = false}) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(body: child),
      ),
    );

void main() {
  const technician = MarkerData(
    id: 'tech_1',
    type: MarkerType.technician,
    position: LatLng(-6.2, 106.8),
    name: 'Budi Ban Keliling',
    rating: 4.8,
    reviewCount: 42,
    distanceKm: 1.2,
    priceEstimate: 15000,
    services: ['Tambal ban', 'Ganti oli'],
    isOnline: true,
  );

  testWidgets('outlined map control is semantic and invokes its action',
      (WidgetTester tester) async {
    var pressed = false;
    await tester.pumpWidget(_app(MapOverlayControl(
      label: 'Filter peta',
      icon: Icons.tune,
      onPressed: () => pressed = true,
    )));

    final semantics = tester.getSemantics(find.byType(MapOverlayControl));
    expect(semantics.flagsCollection.isButton, isTrue);
    expect(semantics.label, contains('Filter peta'));
    await tester.tap(find.byType(MapOverlayControl));
    expect(pressed, isTrue);
  });

  testWidgets('provider panel exposes one warm order action for a technician',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(ProviderDetailPanel(
      marker: technician,
      onClose: () {},
      onOrder: () {},
    )));

    expect(
      tester.getSemantics(find.byType(ProviderDetailPanel)).label,
      contains('Detail Budi Ban Keliling'),
    );
    expect(find.text('Pesan teknisi ini'), findsOneWidget);
    expect(find.byType(ElevatedButton), findsOneWidget);
    expect(find.text('Tambal ban  |  Ganti oli'), findsOneWidget);
  });

  testWidgets('location marker is labeled distinctly from a live technician',
      (WidgetTester tester) async {
    const location = MarkerData(
      id: 'loc_1',
      type: MarkerType.crowdsourced,
      position: LatLng(-6.21, 106.81),
      name: 'Tambal Ban Pak Joko',
    );
    await tester.pumpWidget(_app(const MapProviderMarker(marker: location)));

    expect(
      find.bySemanticsLabel('Tambal Ban Pak Joko, lokasi kontribusi komunitas'),
      findsOneWidget,
    );
  });

  testWidgets('availability pulse becomes static when animations are disabled',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _app(const PulsingDot(size: 36, color: Colors.blue),
          disableAnimations: true),
    );

    expect(
      find.descendant(
        of: find.byType(PulsingDot),
        matching: find.byType(AnimatedBuilder),
      ),
      findsNothing,
    );
  });
}
