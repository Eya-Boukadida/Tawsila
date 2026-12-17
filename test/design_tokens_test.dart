import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tawsila/core/theme/app_colors.dart';
import 'package:tawsila/core/theme/app_theme.dart';

/// Ratios de contraste WCAG 2.1.
double _contrast(Color fg, Color bg) {
  final a = fg.computeLuminance();
  final b = bg.computeLuminance();
  final light = a > b ? a : b;
  final dark = a > b ? b : a;
  return (light + 0.05) / (dark + 0.05);
}

void main() {
  group('Tokens « Tawsila Clair »', () {
    test('plancher typographique de 12 px dans les deux thèmes', () {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        final styles = <String, TextStyle?>{
          'displaySmall': theme.textTheme.displaySmall,
          'displayMedium': theme.textTheme.displayMedium,
          'headlineMedium': theme.textTheme.headlineMedium,
          'headlineSmall': theme.textTheme.headlineSmall,
          'titleLarge': theme.textTheme.titleLarge,
          'titleMedium': theme.textTheme.titleMedium,
          'titleSmall': theme.textTheme.titleSmall,
          'bodyLarge': theme.textTheme.bodyLarge,
          'bodyMedium': theme.textTheme.bodyMedium,
          'bodySmall': theme.textTheme.bodySmall,
          'labelLarge': theme.textTheme.labelLarge,
          'labelMedium': theme.textTheme.labelMedium,
          'labelSmall': theme.textTheme.labelSmall,
        };
        styles.forEach((name, style) {
          expect(
            style?.fontSize,
            greaterThanOrEqualTo(12),
            reason: '$name doit rester lisible (≥ 12 px)',
          );
        });
      }
    });

    test('Poppins pour les titres, Inter pour le corps et les libellés', () {
      final theme = AppTheme.light();
      expect(theme.textTheme.headlineSmall?.fontFamily, AppTheme.fontFamily);
      expect(theme.textTheme.titleMedium?.fontFamily, AppTheme.fontFamily);
      expect(theme.textTheme.bodyMedium?.fontFamily, AppTheme.fontFamilyBody);
      expect(theme.textTheme.labelLarge?.fontFamily, AppTheme.fontFamilyBody);
    });

    test('paires de statut conformes AA en clair', () {
      final pairs = <String, (Color, Color)>{
        'succès': (AppColors.successText, AppColors.successBg),
        'attention': (AppColors.warningText, AppColors.warningBg),
        'danger': (AppColors.dangerText, AppColors.dangerBg),
        'neutre': (AppColors.neutralText, AppColors.neutralBg),
      };
      pairs.forEach((name, pair) {
        expect(
          _contrast(pair.$1, pair.$2),
          greaterThanOrEqualTo(4.5),
          reason: 'Statut $name insuffisant en clair',
        );
      });
    });

    test('paires de statut conformes AA en sombre', () {
      final pairs = <String, (Color, Color)>{
        'succès': (AppColors.successTextDark, AppColors.successDarkBg),
        'attention': (AppColors.warningTextDark, AppColors.warningDarkBg),
        'danger': (AppColors.dangerTextDark, AppColors.dangerDarkBg),
        'neutre': (AppColors.neutralTextDark, AppColors.neutralDarkBg),
      };
      pairs.forEach((name, pair) {
        expect(
          _contrast(pair.$1, pair.$2),
          greaterThanOrEqualTo(4.5),
          reason: 'Statut $name insuffisant en sombre',
        );
      });
    });

    test('texte et surfaces conformes AA dans les deux thèmes', () {
      expect(
        _contrast(AppColors.text, AppColors.background),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(AppColors.textMuted, AppColors.background),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(AppColors.darkText, AppColors.darkBackground),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(AppColors.darkTextMuted, AppColors.darkSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(AppColors.primaryInkDark, AppColors.darkSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(AppColors.accentText, AppColors.surface),
        greaterThanOrEqualTo(4.5),
      );
      // Bordure de champ : exigence non-textuelle de 3:1.
      expect(
        _contrast(AppColors.fieldBorder, AppColors.surface),
        greaterThanOrEqualTo(3),
      );
    });

    test('les rayons et cibles des composants restent cohérents', () {
      final theme = AppTheme.light();
      expect(
        theme.filledButtonTheme.style?.minimumSize?.resolve({})?.height,
        50,
      );
      expect(
        theme.inputDecorationTheme.enabledBorder?.borderSide.color,
        AppColors.fieldBorder,
      );
      expect(theme.cardTheme.shape, isA<RoundedRectangleBorder>());
      final cardShape = theme.cardTheme.shape as RoundedRectangleBorder;
      expect(
        cardShape.borderRadius,
        BorderRadius.circular(AppTheme.radiusCard),
      );
    });
  });
}
