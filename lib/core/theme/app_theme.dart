import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';

/// Design system « Tawsila Clair ».
///
/// Échelle typographique unique (plancher 12 px), rayons et composants
/// partagés par le mode clair et le mode sombre. Les titres utilisent Poppins,
/// le corps et les chiffres utilisent Inter (chiffres tabulaires).
class AppTheme {
  AppTheme._();

  static const double radiusField = 12.0;
  static const double radiusCard = 16.0;
  static const double radiusSheet = 24.0;

  /// Conservé pour compatibilité : rayon des cartes.
  static const double radius = radiusCard;

  static const String fontFamily = 'Poppins';
  static const String fontFamilyBody = 'Inter';

  /// À appliquer aux heures, prix et compteurs.
  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.background;
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final surfaceSubtle = isDark
        ? AppColors.darkSurfaceSubtle
        : AppColors.surfaceSubtle;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final ink = isDark ? AppColors.darkText : AppColors.text;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.textMuted;
    final primaryTint = isDark
        ? AppColors.primaryDarkTint
        : AppColors.primaryLight;
    final primaryInk = isDark ? AppColors.primaryInkDark : AppColors.primaryInk;
    final dangerInk = isDark ? AppColors.dangerTextDark : AppColors.dangerText;

    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: brightness,
      primary: AppColors.primary,
      onPrimary: Colors.white,
      secondary: AppColors.accent,
      onSecondary: Colors.white,
      error: dangerInk,
      onError: isDark ? const Color(0xFF2A0A0C) : Colors.white,
      surface: surface,
      onSurface: ink,
      outline: border,
      outlineVariant: AppColors.fieldBorder,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: fontFamilyBody,
      scaffoldBackgroundColor: bg,
      visualDensity: VisualDensity.standard,
    );

    final text = base.textTheme
        .apply(bodyColor: ink, displayColor: ink, fontFamily: fontFamilyBody)
        .copyWith(
          displaySmall: _heading(
            32,
            38,
            FontWeight.w700,
            ink,
            letterSpacing: -0.8,
          ),
          displayMedium: _heading(
            28,
            34,
            FontWeight.w700,
            ink,
            letterSpacing: -0.6,
          ),
          headlineMedium: _heading(
            24,
            30,
            FontWeight.w700,
            ink,
            letterSpacing: -0.5,
          ),
          headlineSmall: _heading(
            24,
            30,
            FontWeight.w700,
            ink,
            letterSpacing: -0.4,
          ),
          titleLarge: _heading(
            18,
            24,
            FontWeight.w700,
            ink,
            letterSpacing: -0.2,
          ),
          titleMedium: _heading(16, 22, FontWeight.w600, ink),
          titleSmall: _heading(14, 20, FontWeight.w600, ink),
          bodyLarge: TextStyle(
            fontFamily: fontFamilyBody,
            fontSize: 15,
            height: 1.45,
            fontWeight: FontWeight.w400,
            color: ink,
          ),
          bodyMedium: TextStyle(
            fontFamily: fontFamilyBody,
            fontSize: 14,
            height: 1.45,
            fontWeight: FontWeight.w400,
            color: ink,
          ),
          bodySmall: TextStyle(
            fontFamily: fontFamilyBody,
            fontSize: 12,
            height: 1.35,
            fontWeight: FontWeight.w500,
            color: muted,
          ),
          labelLarge: TextStyle(
            fontFamily: fontFamilyBody,
            fontSize: 14,
            height: 1.3,
            fontWeight: FontWeight.w600,
            color: ink,
          ),
          labelMedium: TextStyle(
            fontFamily: fontFamilyBody,
            fontSize: 12,
            height: 1.3,
            fontWeight: FontWeight.w600,
            color: ink,
          ),
          labelSmall: TextStyle(
            fontFamily: fontFamilyBody,
            fontSize: 12,
            height: 1.3,
            fontWeight: FontWeight.w500,
            color: muted,
          ),
        );

    final roundedShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radiusField),
    );

    return base.copyWith(
      textTheme: text,
      primaryTextTheme: text.apply(
        bodyColor: Colors.white,
        displayColor: Colors.white,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 16,
          height: 1.25,
          fontWeight: FontWeight.w600,
          color: ink,
        ),
        iconTheme: IconThemeData(color: ink, size: 22),
        actionsIconTheme: IconThemeData(color: ink, size: 22),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusCard),
          side: BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        hintStyle: TextStyle(color: muted, fontSize: 14),
        prefixIconColor: muted,
        suffixIconColor: muted,
        errorStyle: TextStyle(color: dangerInk, fontSize: 12),
        helperStyle: TextStyle(color: muted, fontSize: 12),
        border: _border(AppColors.fieldBorder),
        enabledBorder: _border(AppColors.fieldBorder),
        focusedBorder: _border(AppColors.primary, width: 1.6),
        errorBorder: _border(AppColors.danger),
        focusedErrorBorder: _border(AppColors.danger, width: 1.6),
        errorMaxLines: 3,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.38),
          disabledForegroundColor: Colors.white.withValues(alpha: 0.9),
          minimumSize: const Size(64, 50),
          shape: roundedShape,
          textStyle: const TextStyle(
            fontFamily: fontFamilyBody,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: roundedShape,
          side: BorderSide(color: border, width: 1.2),
          foregroundColor: primaryInk,
          textStyle: const TextStyle(
            fontFamily: fontFamilyBody,
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryInk,
          minimumSize: const Size(48, 48),
          textStyle: const TextStyle(
            fontFamily: fontFamilyBody,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: surface,
        selectedColor: primaryTint,
        surfaceTintColor: Colors.transparent,
        side: BorderSide(color: border),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        labelStyle: TextStyle(
          fontFamily: fontFamilyBody,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: ink,
        ),
        secondaryLabelStyle: TextStyle(
          fontFamily: fontFamilyBody,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: primaryInk,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: primaryTint,
        elevation: 0,
        height: 64,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: fontFamilyBody,
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: states.contains(WidgetState.selected) ? primaryInk : muted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 23,
            color: states.contains(WidgetState.selected) ? primaryInk : muted,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSheet),
        ),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: ink,
        ),
        contentTextStyle: TextStyle(
          fontFamily: fontFamilyBody,
          fontSize: 14,
          height: 1.45,
          color: ink,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: border,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(radiusSheet),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? surfaceSubtle : AppColors.text,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusField),
        ),
        contentTextStyle: const TextStyle(
          fontFamily: fontFamilyBody,
          fontSize: 13.5,
          color: Colors.white,
        ),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primary,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.primary,
        selectionColor: AppColors.primary.withValues(alpha: 0.22),
        selectionHandleColor: AppColors.primary,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }

  static TextStyle _heading(
    double size,
    double height,
    FontWeight weight,
    Color color, {
    double letterSpacing = 0,
  }) => TextStyle(
    fontFamily: fontFamily,
    fontSize: size,
    height: height / size,
    fontWeight: weight,
    letterSpacing: letterSpacing,
    color: color,
  );

  static OutlineInputBorder _border(Color color, {double width = 1.2}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(radiusField),
        borderSide: BorderSide(color: color, width: width),
      );
}
