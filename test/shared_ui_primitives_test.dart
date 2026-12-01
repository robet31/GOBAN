import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goban/core/constants/enums.dart';
import 'package:goban/core/theme/app_theme.dart';
import 'package:goban/core/widgets/app_bottom_nav.dart';
import 'package:goban/core/widgets/error_screen.dart';
import 'package:goban/core/widgets/loading_overlay.dart';
import 'package:goban/core/widgets/metric_tile.dart';
import 'package:goban/core/widgets/outlined_surface.dart';
import 'package:goban/core/widgets/page_header.dart';
import 'package:goban/core/widgets/selection_tile.dart';
import 'package:goban/core/widgets/shimmer_loading.dart';
import 'package:goban/core/widgets/state_panel.dart';
import 'package:goban/core/widgets/status_badge.dart';
import 'package:goban/core/widgets/upload_tile.dart';
import 'package:goban/features/orders/widgets/service_selector.dart';

Widget _app(Widget child, {bool disableAnimations = false}) {
  return MaterialApp(
    theme: AppTheme.lightTheme,
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets('outlined surface and page header retain long content',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _app(
        const Column(
          children: [
            PageHeader(
              title: 'Judul yang cukup panjang untuk menguji pembungkusan',
              subtitle: 'Keterangan yang juga tetap terbaca pada layar sempit.',
            ),
            OutlinedSurface(
              child: Text('Isi permukaan'),
            ),
          ],
        ),
      ),
    );

    expect(find.textContaining('Judul yang cukup panjang'), findsOneWidget);
    expect(find.text('Isi permukaan'), findsOneWidget);
  });

  testWidgets('selection tile is operable by touch and keyboard',
      (WidgetTester tester) async {
    var selected = false;
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      _app(
        SelectionTile(
          label: 'Tambal Ban',
          supportingText: 'Estimasi Rp 15.000',
          focusNode: focusNode,
          onTap: () => selected = true,
        ),
      ),
    );

    final semantics = tester.getSemantics(find.bySemanticsLabel('Tambal Ban'));
    expect(semantics.flagsCollection.isButton, isTrue);
    expect(semantics.flagsCollection.isEnabled, Tristate.isTrue);

    await tester.tap(find.text('Tambal Ban'));
    expect(selected, isTrue);

    selected = false;
    focusNode.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(selected, isTrue);
  });

  testWidgets(
      'selection and upload tiles communicate selected disabled loading and error states',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _app(
        const Column(
          children: [
            SelectionTile(label: 'Dipilih', selected: true),
            SelectionTile(label: 'Tidak aktif', enabled: false),
            UploadTile(
              label: 'Foto KTP',
              isLoading: true,
              errorText: 'Unggahan gagal',
            ),
          ],
        ),
      ),
    );

    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Dipilih'))
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Tidak aktif'))
          .flagsCollection
          .isEnabled,
      Tristate.isFalse,
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Unggahan gagal'), findsOneWidget);
  });

  testWidgets('state and metric primitives expose their content semantically',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _app(
        const Column(
          children: [
            MetricTile(label: 'Order selesai', value: '24'),
            StatePanel(
              title: 'Tidak ada order',
              message: 'Order baru akan muncul di sini.',
              icon: Icons.inbox_outlined,
            ),
          ],
        ),
      ),
    );

    expect(find.bySemanticsLabel('Order selesai: 24'), findsOneWidget);
    expect(find.bySemanticsLabel('Tidak ada order'), findsOneWidget);
  });

  testWidgets('service selector selects a service through its accessible tile',
      (WidgetTester tester) async {
    ServiceType? selected;

    await tester.pumpWidget(
      _app(ServiceSelector(onChanged: (ServiceType value) => selected = value)),
    );

    await tester.tap(find.bySemanticsLabel('Tambal Ban'));
    expect(selected, ServiceType.tambalBan);
  });

  testWidgets(
      'shared feedback widgets preserve messages and reduced-motion shimmer is static',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(const Column(
      children: [
        StatusBadge(status: OrderStatus.ongoing),
        ErrorScreen(message: 'Tidak dapat memuat data'),
        LoadingOverlay(message: 'Memuat data'),
      ],
    )));

    expect(find.text('Sedang Dikerjakan'), findsOneWidget);
    expect(find.text('Tidak dapat memuat data'), findsOneWidget);
    expect(find.text('Memuat data'), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: const ShimmerLoading(height: 16),
          ),
        ),
      ),
    );
    expect(
      find.descendant(
        of: find.byType(ShimmerLoading),
        matching: find.byType(AnimatedBuilder),
      ),
      findsNothing,
    );
  });

  testWidgets('bottom navigation exposes selected destinations',
      (WidgetTester tester) async {
    int? selected;
    await tester.pumpWidget(
      _app(AppBottomNav(
          currentIndex: 1, onTap: (int value) => selected = value)),
    );

    expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1);
    await tester.tap(find.text('Peta'));
    expect(selected, 0);
  });
}
