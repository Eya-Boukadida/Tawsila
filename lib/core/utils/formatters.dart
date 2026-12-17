import 'package:intl/intl.dart';

/// Formatage homogène des montants (TND) et des dates (français).
class Fmt {
  Fmt._();

  static final NumberFormat _tnd = NumberFormat('#,##0.00', 'fr');

  /// Ex. `12,50 TND`, `15,00 TND`, `0,00 TND` (« Gratuit » est volontairement
  /// évité : la contribution est une participation aux frais).
  static String tnd(num value) => '${_tnd.format(value)} TND';

  static String date(DateTime d) => DateFormat('EEE d MMM yyyy', 'fr').format(d);

  static String dateLong(DateTime d) =>
      _capitalize(DateFormat('EEEE d MMMM yyyy', 'fr').format(d));

  static String dateShort(DateTime d) => DateFormat('d MMM', 'fr').format(d);

  static String time(DateTime d) => DateFormat('HH:mm', 'fr').format(d);

  static String dateTime(DateTime d) => '${date(d)} · ${time(d)}';

  /// Clé de date utilisée pour la recherche (`yyyy-MM-dd`).
  static String dateKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  /// Masque un numéro : `+216 22 ••• •56`.
  static String maskedPhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 8) return '•••';
    return '+216 ${digits.substring(digits.length - 8, digits.length - 6)} ••• •${digits.substring(digits.length - 2)}';
  }

  /// `+21622123456` → `+216 22 123 456`.
  static String phone(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 8) return phone;
    final local = digits.substring(digits.length - 8);
    return '+216 ${local.substring(0, 2)} ${local.substring(2, 5)} ${local.substring(5)}';
  }

  static String seats(int n) => n <= 1 ? '$n place' : '$n places';

  static String relativeDay(DateTime d, {DateTime? now}) {
    final today = DayMath.dateOnly(now ?? DateTime.now());
    final day = DayMath.dateOnly(d);
    final diff = day.difference(today).inDays;
    if (diff == 0) return 'Aujourd’hui';
    if (diff == 1) return 'Demain';
    return _capitalize(DateFormat('EEE d MMM', 'fr').format(d));
  }

  static String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

/// Petit utilitaire sans dépendance à Flutter (testable en Dart pur).
class DayMath {
  DayMath._();
  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
}
