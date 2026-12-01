import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goban/core/constants/enums.dart';
import 'package:goban/core/theme/app_theme.dart';
import 'package:goban/features/chat/screens/chat_screen.dart';
import 'package:goban/features/orders/screens/order_tracking_screen.dart';
import 'package:goban/features/orders/widgets/review_form.dart';
import 'package:goban/features/orders/widgets/service_selector.dart';
import 'package:goban/models/chat_model.dart';
import 'package:goban/models/order_model.dart';
import 'package:intl/date_symbol_data_local.dart';

Widget _app(Widget child, {bool disableAnimations = false}) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(body: child),
      ),
    );

final _order = OrderModel(
  id: 'order-1',
  customerId: 'customer-1',
  serviceType: 'tambal_ban',
  status: OrderStatus.accepted,
  customerLat: -6.2,
  customerLng: 106.8,
  createdAt: DateTime(2026),
  acceptedAt: DateTime(2026, 1, 1, 8),
);

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets('service selector exposes the selected service', (tester) async {
    ServiceType? selected;
    await tester.pumpWidget(_app(ServiceSelector(
      selected: ServiceType.tambalBan,
      onChanged: (value) => selected = value,
    )));

    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Tambal Ban'))
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );
    await tester.tap(find.bySemanticsLabel('Ganti Oli'));
    expect(selected, ServiceType.gantiOli);
  });

  testWidgets('review requires a rating before submission', (tester) async {
    int? submittedRating;
    await tester.pumpWidget(_app(
        ReviewForm(
          onSubmit: (rating, _) => submittedRating = rating,
        ),
        disableAnimations: true));

    expect(tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull);
    await tester.tap(find.bySemanticsLabel('4 dari 5 bintang'));
    await tester.pump();
    await tester.tap(find.text('Kirim Review'));
    expect(submittedRating, 4);
  });

  testWidgets('tracking timeline states the active status and milestones',
      (tester) async {
    await tester.pumpWidget(_app(OrderStatusTimeline(order: _order)));

    expect(find.textContaining('Menunggu'), findsOneWidget);
    expect(find.textContaining('Diterima'), findsOneWidget);
    expect(find.text('Sedang Dikerjakan'), findsOneWidget);
  });

  testWidgets('chat bubbles distinguish sent messages without relying on color',
      (tester) async {
    await tester.pumpWidget(_app(ChatBubble(
      message: ChatModel(
        id: 'message-1',
        orderId: 'order-1',
        senderId: 'customer-1',
        senderName: 'Ayu',
        message: 'Saya sudah di lokasi.',
        createdAt: DateTime(2026),
        isMe: true,
      ),
    )));

    expect(find.text('Saya sudah di lokasi.'), findsOneWidget);
    expect(find.textContaining('00:'), findsOneWidget);
  });
}
