import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goban/core/theme/app_colors.dart';
import 'package:goban/core/theme/app_motion.dart';
import 'package:goban/core/theme/app_spacing.dart';
import 'package:goban/core/theme/app_theme.dart';

void main() {
  test('GreenOrange foundation tokens preserve Goban visual hierarchy', () {
    expect(AppColors.canvas, const Color(0xFFF8FAF8));
    expect(AppColors.ink, const Color(0xFF1B1B1F));
    expect(AppColors.green, const Color(0xFF2E7D32));
    expect(AppColors.accentOrange, const Color(0xFFF57C00));
    expect(AppColors.statusOrange, const Color(0xFFF4A300));
    expect(AppColors.actionPrimary, AppColors.green);
    expect(AppColors.success, const Color(0xFF2E7D32));
    expect(AppSpacing.page, 24);
    expect(AppSpacing.controlHeight, 48);
    expect(AppMotion.quick, const Duration(milliseconds: 160));
    expect(AppMotion.standard, const Duration(milliseconds: 240));
  });

  test('light theme assigns GreenOrange action and structural component tokens',
      () {
    final ThemeData theme = AppTheme.lightTheme;

    expect(theme.brightness, Brightness.light);
    expect(theme.colorScheme.primary, AppColors.green);
    expect(theme.colorScheme.onPrimary, AppColors.onActionPrimary);
    expect(theme.colorScheme.secondary, AppColors.accentOrange);
    expect(theme.scaffoldBackgroundColor, AppColors.canvas);
    expect(theme.appBarTheme.backgroundColor, AppColors.canvas);
    expect(theme.appBarTheme.foregroundColor, AppColors.ink);
    expect(theme.textTheme.displayLarge?.fontFamily, 'Poppins');
    expect(theme.textTheme.displayLarge?.fontWeight, FontWeight.w700);
    expect(theme.cardTheme.elevation, 0);
    expect(theme.bottomSheetTheme.showDragHandle, true);
    expect(theme.dialogTheme.backgroundColor, AppColors.surface);
    expect(theme.progressIndicatorTheme.color, AppColors.green);
  });

  test(
      'primary controls resolve to GreenOrange primary and error state stays semantic',
      () {
    final ThemeData theme = AppTheme.lightTheme;
    final Set<WidgetState> enabled = <WidgetState>{};
    final Set<WidgetState> disabled = <WidgetState>{WidgetState.disabled};

    expect(
      theme.elevatedButtonTheme.style?.backgroundColor?.resolve(enabled),
      AppColors.green,
    );
    expect(
      theme.elevatedButtonTheme.style?.foregroundColor?.resolve(enabled),
      AppColors.onActionPrimary,
    );
    expect(
      theme.elevatedButtonTheme.style?.backgroundColor?.resolve(disabled),
      AppColors.disabledFill,
    );
    expect(theme.inputDecorationTheme.focusedErrorBorder?.borderSide.color,
        AppColors.error);
  });

  testWidgets('motion policy returns zero duration when motion is disabled',
      (WidgetTester tester) async {
    Duration? resolvedDuration;

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Builder(
          builder: (BuildContext context) {
            resolvedDuration =
                AppMotion.durationFor(context, AppMotion.standard);
            return const SizedBox();
          },
        ),
      ),
    );

    expect(resolvedDuration, Duration.zero);
  });

  testWidgets('motion policy preserves the requested duration by default',
      (WidgetTester tester) async {
    Duration? resolvedDuration;

    await tester.pumpWidget(
      Builder(
        builder: (BuildContext context) {
          resolvedDuration = AppMotion.durationFor(context, AppMotion.standard);
          return const SizedBox();
        },
      ),
    );

    expect(resolvedDuration, AppMotion.standard);
  });
}
