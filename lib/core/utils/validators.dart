/// Validations des formulaires (F-02, F-03, F-07). Fonctions pures, testées
/// dans `test/validators_test.dart`.
library;

class Validators {
  Validators._();

  static final RegExp _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Saisissez votre adresse e-mail.';
    if (!_email.hasMatch(v)) return 'Adresse e-mail invalide.';
    return null;
  }

  static String? password(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Saisissez un mot de passe.';
    if (v.length < 8) return 'Au moins 8 caractères.';
    if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) {
      return 'Utilisez au moins une lettre et un chiffre.';
    }
    return null;
  }

  static String? loginPassword(String? value) =>
      (value ?? '').isEmpty ? 'Saisissez votre mot de passe.' : null;

  static String? confirmPassword(String? value, String original) {
    if ((value ?? '').isEmpty) return 'Confirmez le mot de passe.';
    if (value != original) return 'Les mots de passe ne correspondent pas.';
    return null;
  }

  static String? name(String? value, {String label = 'ce champ'}) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Renseignez $label.';
    if (v.length < 2) return 'Trop court.';
    if (v.length > 40) return 'Trop long (40 caractères max).';
    if (!RegExp(r"^[A-Za-zÀ-ÖØ-öø-ÿ' \-]+$").hasMatch(v)) {
      return 'Lettres, espaces, apostrophes et tirets uniquement.';
    }
    return null;
  }

  /// Numéro tunisien : 8 chiffres commençant par 2, 3, 4, 5, 7 ou 9,
  /// éventuellement précédé de +216 / 00216.
  static String? phone(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Renseignez votre numéro de téléphone.';
    if (normalizePhone(v) == null) {
      return 'Numéro tunisien invalide (8 chiffres, ex. 22 123 456).';
    }
    return null;
  }

  /// Retourne le numéro au format `+216XXXXXXXX` ou `null` s'il est invalide.
  static String? normalizePhone(String raw) {
    var digits = raw.replaceAll(RegExp(r'[\s.\-()]'), '');
    if (digits.startsWith('+216')) {
      digits = digits.substring(4);
    } else if (digits.startsWith('00216')) {
      digits = digits.substring(5);
    }
    if (!RegExp(r'^[234579]\d{7}$').hasMatch(digits)) return null;
    return '+216$digits';
  }

  static String? required(String? value, String message) =>
      (value == null || value.trim().isEmpty) ? message : null;

  static String? seats(String? value) {
    final n = int.tryParse(value?.trim() ?? '');
    if (n == null) return 'Indiquez un nombre de places.';
    if (n < 1) return 'Au moins une place.';
    if (n > 8) return '8 places maximum.';
    return null;
  }

  /// Contribution en TND : nombre positif ou nul, 2 décimales max.
  static String? price(String? value) {
    final raw = (value ?? '').trim().replaceAll(',', '.');
    if (raw.isEmpty) return 'Indiquez la contribution en TND.';
    final n = double.tryParse(raw);
    if (n == null) return 'Montant invalide.';
    if (n < 0) return 'Le montant ne peut pas être négatif.';
    if (n > 500) return 'Montant trop élevé (500 TND max).';
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(raw)) {
      return '2 décimales maximum après la virgule (ex. 12,50).';
    }
    return null;
  }

  static double? parsePrice(String value) =>
      double.tryParse(value.trim().replaceAll(',', '.'));

  static String? meetingPoint(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Indiquez un point de rencontre.';
    if (v.length < 3) return 'Soyez un peu plus précis.';
    if (v.length > 120) return '120 caractères maximum.';
    return null;
  }

  static String? description(String? value) {
    if ((value ?? '').trim().length > 500) return '500 caractères maximum.';
    return null;
  }

  static String? departureCode(String? value) {
    final v = (value ?? '').trim().toUpperCase();
    if (v.isEmpty) return 'Saisissez le code donné par le passager.';
    if (!RegExp(r'^[A-Z0-9]{6}$').hasMatch(v)) {
      return 'Le code contient 6 caractères.';
    }
    return null;
  }
}
