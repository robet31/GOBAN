import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_spacing.dart';

/// Shared Material 3 GreenOrange theme with bundled Poppins typography.
class AppTheme {
  AppTheme._();

  static const String _fontFamily = 'Poppins';

  static TextStyle _poppins({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? letterSpacing,
    double? height,
  }) {
    return TextStyle(
      fontFamily: _fontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  static final ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    fontFamily: _fontFamily,
    colorScheme: const ColorScheme.light(
      primary: AppColors.green,
      onPrimary: AppColors.onPrimary,
      primaryContainer: AppColors.greenLight,
      onPrimaryContainer: AppColors.greenDark,
      secondary: AppColors.accentOrange,
      onSecondary: AppColors.onSecondary,
      secondaryContainer: AppColors.accentOrangeLight,
      onSecondaryContainer: AppColors.ink,
      error: AppColors.error,
      onError: AppColors.onError,
      errorContainer: Color(0xFFFFEBEE),
      onErrorContainer: Color(0xFF7F1D1D),
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      surfaceContainerHighest: AppColors.surfaceMuted,
      onSurfaceVariant: AppColors.inkMuted,
      outline: AppColors.outline,
      outlineVariant: AppColors.outlineVariant,
    ),
    scaffoldBackgroundColor: AppColors.canvas,
    canvasColor: AppColors.canvas,
    textTheme: _textTheme,
    appBarTheme: _appBarTheme,
    cardTheme: _cardTheme,
    elevatedButtonTheme: _elevatedButtonTheme,
    filledButtonTheme: _filledButtonTheme,
    outlinedButtonTheme: _outlinedButtonTheme,
    textButtonTheme: _textButtonTheme,
    iconButtonTheme: _iconButtonTheme,
    inputDecorationTheme: _inputDecorationTheme,
    navigationBarTheme: _navigationBarTheme,
    bottomNavigationBarTheme: _bottomNavigationBarTheme,
    chipTheme: _chipTheme,
    floatingActionButtonTheme: _floatingActionButtonTheme,
    bottomSheetTheme: _bottomSheetTheme,
    dialogTheme: _dialogTheme,
    snackBarTheme: _snackBarTheme,
    switchTheme: _switchTheme,
    progressIndicatorTheme: _progressIndicatorTheme,
    checkboxTheme: _checkboxTheme,
    radioTheme: _radioTheme,
    dividerTheme: const DividerThemeData(
      color: AppColors.outlineVariant,
      thickness: 1,
      space: 1,
    ),
  );

  static TextTheme get _textTheme => TextTheme(
        displayLarge: _poppins(
          fontSize: 34,
          fontWeight: FontWeight.w700,
          letterSpacing: -1.0,
          height: 1.15,
          color: AppColors.ink,
        ),
        displayMedium: _poppins(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
          height: 1.2,
          color: AppColors.ink,
        ),
        displaySmall: _poppins(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
          height: 1.25,
          color: AppColors.ink,
        ),
        headlineLarge: _poppins(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
        headlineMedium: _poppins(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
        headlineSmall: _poppins(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
        titleLarge: _poppins(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: AppColors.ink,
        ),
        titleMedium: _poppins(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: AppColors.ink,
        ),
        titleSmall: _poppins(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.ink,
        ),
        bodyLarge: _poppins(fontSize: 15, height: 1.5, color: AppColors.ink),
        bodyMedium: _poppins(fontSize: 14, height: 1.5, color: AppColors.ink),
        bodySmall:
            _poppins(fontSize: 12, color: AppColors.inkMuted, height: 1.4),
        labelLarge: _poppins(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.ink,
        ),
        labelMedium: _poppins(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.ink,
        ),
        labelSmall: _poppins(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppColors.inkMuted,
        ),
      );

  static AppBarTheme get _appBarTheme => AppBarTheme(
        backgroundColor: AppColors.canvas,
        foregroundColor: AppColors.ink,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: _poppins(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
      );

  static CardThemeData get _cardTheme => CardThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLarge),
          side: const BorderSide(color: AppColors.outlineVariant),
        ),
        margin: EdgeInsets.zero,
      );

  static ButtonStyle get _actionButtonStyle => ButtonStyle(
        minimumSize: const WidgetStatePropertyAll<Size>(
          Size.fromHeight(AppSpacing.controlHeight),
        ),
        padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
          EdgeInsets.symmetric(horizontal: AppSpacing.large),
        ),
        shape: WidgetStatePropertyAll<OutlinedBorder>(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        textStyle: WidgetStatePropertyAll<TextStyle>(
          _poppins(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      );

  static ElevatedButtonThemeData get _elevatedButtonTheme =>
      ElevatedButtonThemeData(
        style: _actionButtonStyle.copyWith(
          backgroundColor: WidgetStateProperty.resolveWith<Color>(
            (Set<WidgetState> states) => states.contains(WidgetState.disabled)
                ? AppColors.disabledFill
                : states.contains(WidgetState.pressed)
                    ? AppColors.greenDark
                    : AppColors.green,
          ),
          foregroundColor: WidgetStateProperty.resolveWith<Color>(
            (Set<WidgetState> states) => states.contains(WidgetState.disabled)
                ? AppColors.disabledInk
                : AppColors.onActionPrimary,
          ),
          elevation: const WidgetStatePropertyAll<double>(0),
          shadowColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
        ),
      );

  static FilledButtonThemeData get _filledButtonTheme => FilledButtonThemeData(
        style: _elevatedButtonTheme.style,
      );

  static OutlinedButtonThemeData get _outlinedButtonTheme =>
      OutlinedButtonThemeData(
        style: _actionButtonStyle.copyWith(
          foregroundColor: const WidgetStatePropertyAll<Color>(AppColors.green),
          backgroundColor:
              const WidgetStatePropertyAll<Color>(AppColors.surface),
          side: const WidgetStatePropertyAll<BorderSide>(
            BorderSide(color: AppColors.green),
          ),
        ),
      );

  static TextButtonThemeData get _textButtonTheme => TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: const WidgetStatePropertyAll<Color>(AppColors.green),
          textStyle: WidgetStatePropertyAll<TextStyle>(
            _poppins(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ),
      );

  static IconButtonThemeData get _iconButtonTheme => const IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll<Color>(AppColors.ink),
        ),
      );

  static InputDecorationTheme get _inputDecorationTheme => InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.medium,
          vertical: 15,
        ),
        border: _inputBorder(AppColors.outlineVariant),
        enabledBorder: _inputBorder(AppColors.outlineVariant),
        focusedBorder: _inputBorder(AppColors.green, width: 1.8),
        errorBorder: _inputBorder(AppColors.error),
        focusedErrorBorder: _inputBorder(AppColors.error, width: 1.8),
        hintStyle: _poppins(color: AppColors.inkMuted, fontSize: 14),
        labelStyle: _poppins(color: AppColors.inkMuted, fontSize: 14),
        floatingLabelStyle: _poppins(
          color: AppColors.greenDark,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        errorStyle: _poppins(color: AppColors.error, fontSize: 12),
      );

  static OutlineInputBorder _inputBorder(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radiusMedium),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  static NavigationBarThemeData get _navigationBarTheme =>
      NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 72,
        indicatorColor: AppColors.greenLight,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>(
          (states) => _poppins(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? AppColors.greenDark
                : AppColors.inkMuted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? AppColors.greenDark
                : AppColors.inkMuted,
          ),
        ),
      );

  static BottomNavigationBarThemeData get _bottomNavigationBarTheme =>
      BottomNavigationBarThemeData(
        backgroundColor: AppColors.surface,
        selectedItemColor: AppColors.green,
        unselectedItemColor: AppColors.inkMuted,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: _poppins(fontSize: 12, fontWeight: FontWeight.w700),
        unselectedLabelStyle: _poppins(fontSize: 12),
      );

  static ChipThemeData get _chipTheme => ChipThemeData(
        backgroundColor: AppColors.surfaceMuted,
        disabledColor: AppColors.disabledFill,
        selectedColor: AppColors.greenLight,
        secondarySelectedColor: AppColors.greenLight,
        labelStyle: _poppins(fontSize: 12, fontWeight: FontWeight.w600),
        secondaryLabelStyle:
            _poppins(fontSize: 12, fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.small,
          vertical: AppSpacing.xSmall,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSmall),
          side: const BorderSide(color: AppColors.outlineVariant),
        ),
      );

  static FloatingActionButtonThemeData get _floatingActionButtonTheme =>
      const FloatingActionButtonThemeData(
        backgroundColor: AppColors.accentOrange,
        foregroundColor: AppColors.onSecondary,
        elevation: 2,
        shape: StadiumBorder(),
      );

  static BottomSheetThemeData get _bottomSheetTheme =>
      const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: AppColors.surface,
        modalBarrierColor: Color(0x66000000),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(20),
          ),
        ),
        dragHandleColor: AppColors.outlineVariant,
        showDragHandle: true,
      );

  static DialogThemeData get _dialogTheme => DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLarge),
          side: const BorderSide(color: AppColors.outlineVariant),
        ),
        titleTextStyle: _poppins(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
        contentTextStyle: _poppins(fontSize: 14, color: AppColors.ink),
      );

  static SnackBarThemeData get _snackBarTheme => SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        contentTextStyle: _poppins(color: AppColors.surface, fontSize: 14),
        actionTextColor: AppColors.accentOrange,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMedium),
        ),
      );

  static SwitchThemeData get _switchTheme => SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color>(
          (Set<WidgetState> states) => states.contains(WidgetState.disabled)
              ? AppColors.disabledInk
              : states.contains(WidgetState.selected)
                  ? AppColors.surface
                  : AppColors.inkMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith<Color>(
          (Set<WidgetState> states) => states.contains(WidgetState.disabled)
              ? AppColors.disabledFill
              : states.contains(WidgetState.selected)
                  ? AppColors.green
                  : AppColors.surfaceMuted,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith<Color>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? AppColors.green
              : AppColors.outlineVariant,
        ),
      );

  static ProgressIndicatorThemeData get _progressIndicatorTheme =>
      const ProgressIndicatorThemeData(
        color: AppColors.green,
        linearTrackColor: AppColors.greenLight,
        circularTrackColor: AppColors.greenLight,
      );

  static CheckboxThemeData get _checkboxTheme => CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? AppColors.green
              : AppColors.surface,
        ),
        checkColor: const WidgetStatePropertyAll<Color>(AppColors.surface),
        side: const BorderSide(color: AppColors.outline),
      );

  static RadioThemeData get _radioTheme => RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? AppColors.green
              : AppColors.outline,
        ),
      );
}
