import 'package:flutter/material.dart';

/// Palette « Tawsila Clair » : cobalt méditerranéen, corail chaleureux et sable
/// tunisien. Les valeurs de surface, de texte et de bordure sont communes aux
/// deux thèmes via les accesseurs `...Of(context)`.
///
/// Règle de contraste : les couleurs sémantiques `successText`, `warningText`
/// et `dangerText` sont les seules autorisées pour du texte sur leur fond clair
/// (toutes ≥ 4,5:1). Les constantes `success`, `warning` et `danger` restent
/// réservées aux aplats décoratifs et aux icônes.
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF0B5FFF);
  static const Color primaryDark = Color(0xFF063494);
  static const Color primaryDeep = Color(0xFF041D52);
  static const Color primaryLight = Color(0xFFEAF1FF);
  static const Color primaryDarkTint = Color(0xFF132752);

  /// Cobalt lisible sur fond sombre (7,45:1 sur #111827).
  static const Color primaryInk = Color(0xFF0B5FFF);
  static const Color primaryInkDark = Color(0xFF7BA7FF);

  /// Corail de signature : décoratif uniquement (3,10:1 avec du blanc).
  static const Color accent = Color(0xFFFF5A36);
  static const Color accentLight = Color(0xFFFFF1EC);
  static const Color accentDarkTint = Color(0xFF3D1E18);

  /// Corail profond : textes, badges et CTA (5,18:1 avec du blanc).
  static const Color accentText = Color(0xFFC2410C);
  static const Color accentTextDark = Color(0xFFFF8A66);

  static const Color sand = Color(0xFFFAF3E8);
  static const Color sandDark = Color(0xFF2B2218);

  // Surfaces et encre claires
  static const Color background = Color(0xFFF7F8FB);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF1F4F9);
  static const Color border = Color(0xFFE4E9F1);

  /// Bordure de champ : 3,50:1 sur blanc (exigence WCAG 1.4.11).
  static const Color fieldBorder = Color(0xFF7C8AA0);
  static const Color text = Color(0xFF0F172A);

  /// Texte atténué : 5,67:1 sur le fond clair.
  static const Color textMuted = Color(0xFF55647A);

  // Surfaces et encre sombres
  static const Color darkBackground = Color(0xFF0B1120);
  static const Color darkSurface = Color(0xFF111827);
  static const Color darkSurfaceSubtle = Color(0xFF172033);
  static const Color darkBorder = Color(0xFF263349);
  static const Color darkText = Color(0xFFE8EDF5);
  static const Color darkTextMuted = Color(0xFF9AA8BD);

  // Statuts — valeurs décoratives (icônes, aplats)
  static const Color success = Color(0xFF10B981);
  static const Color successLight = Color(0xFFD1FAE5);
  static const Color successDarkBg = Color(0xFF0B3529);
  static const Color warning = Color(0xFFF59E0B);
  static const Color warningLight = Color(0xFFFEF3C7);
  static const Color warningDarkBg = Color(0xFF3A280A);
  static const Color danger = Color(0xFFEF4444);
  static const Color dangerLight = Color(0xFFFEE2E2);
  static const Color dangerDarkBg = Color(0xFF3D1418);
  static const Color neutralLight = Color(0xFFEEF2F7);
  static const Color neutralDarkBg = Color(0xFF1E293B);

  // Statuts — paires texte/fond conformes AA (clair)
  static const Color successText = Color(0xFF047857);
  static const Color successBg = Color(0xFFECFDF5);
  static const Color warningText = Color(0xFF92400E);
  static const Color warningBg = Color(0xFFFFFBEB);
  static const Color dangerText = Color(0xFFB91C1C);
  static const Color dangerBg = Color(0xFFFEF2F2);
  static const Color neutralText = Color(0xFF55647A);
  static const Color neutralBg = Color(0xFFEEF2F7);

  // Statuts — paires texte/fond conformes AA (sombre)
  static const Color successTextDark = Color(0xFF34D399);
  static const Color warningTextDark = Color(0xFFFBBF24);
  static const Color dangerTextDark = Color(0xFFF87171);
  static const Color neutralTextDark = Color(0xFF9AA8BD);

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, primaryDark, primaryDeep],
  );

  /// Variante sombre du bandeau d'accueil (bleu nuit).
  static const LinearGradient heroGradientDark = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF122A5C), Color(0xFF0B1B3A), darkBackground],
  );

  static LinearGradient heroOf(BuildContext context) =>
      isDark(context) ? heroGradientDark : heroGradient;

  static const LinearGradient accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF6E4A), accent],
  );

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color bgOf(BuildContext context) =>
      isDark(context) ? darkBackground : background;

  static Color surfaceOf(BuildContext context) =>
      isDark(context) ? darkSurface : surface;

  static Color surfaceSubtleOf(BuildContext context) =>
      isDark(context) ? darkSurfaceSubtle : surfaceSubtle;

  static Color borderOf(BuildContext context) =>
      isDark(context) ? darkBorder : border;

  static Color fieldBorderOf(BuildContext context) => fieldBorder;

  static Color textOf(BuildContext context) =>
      isDark(context) ? darkText : text;

  static Color mutedOf(BuildContext context) =>
      isDark(context) ? darkTextMuted : textMuted;

  static Color primaryTintOf(BuildContext context) =>
      isDark(context) ? primaryDarkTint : primaryLight;

  static Color primaryInkOf(BuildContext context) =>
      isDark(context) ? primaryInkDark : primaryInk;

  static Color sandOf(BuildContext context) =>
      isDark(context) ? sandDark : sand;

  static Color accentTextOf(BuildContext context) =>
      isDark(context) ? accentTextDark : accentText;

  // --- Paires sémantiques résolues selon le thème ---------------------------

  static Color successTextOf(BuildContext context) =>
      isDark(context) ? successTextDark : successText;

  static Color successBgOf(BuildContext context) =>
      isDark(context) ? successDarkBg : successBg;

  static Color warningTextOf(BuildContext context) =>
      isDark(context) ? warningTextDark : warningText;

  static Color warningBgOf(BuildContext context) =>
      isDark(context) ? warningDarkBg : warningBg;

  static Color dangerTextOf(BuildContext context) =>
      isDark(context) ? dangerTextDark : dangerText;

  static Color dangerBgOf(BuildContext context) =>
      isDark(context) ? dangerDarkBg : dangerBg;

  static Color neutralTextOf(BuildContext context) =>
      isDark(context) ? neutralTextDark : neutralText;

  static Color neutralBgOf(BuildContext context) =>
      isDark(context) ? neutralDarkBg : neutralBg;
}
