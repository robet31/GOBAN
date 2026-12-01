import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goban/core/theme/app_theme.dart';

void main() {
  testWidgets('light theme uses bundled Poppins typography',
      (WidgetTester tester) async {
    final lightTheme = AppTheme.lightTheme;

    expect(lightTheme.textTheme.bodyLarge?.fontFamily, 'Poppins');
    expect(lightTheme.appBarTheme.titleTextStyle?.fontFamily, 'Poppins');
    expect(lightTheme.inputDecorationTheme.labelStyle?.fontFamily, 'Poppins');

    await tester.pumpWidget(MaterialApp(
      theme: lightTheme,
      home: Builder(
        builder: (context) => Column(
          children: [
            Text('Light', style: Theme.of(context).textTheme.bodyLarge),
          ],
        ),
      ),
    ));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });
}
