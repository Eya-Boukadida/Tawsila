import 'package:flutter/material.dart';

import '../../features/bookings/domain/booking.dart';
import '../../features/rides/domain/ride.dart';
import '../theme/app_colors.dart';

/// Pastille de statut : icône + libellé (la couleur ne porte jamais seule
/// l'information). Les paires clair/sombre sont conformes AA (≥ 4,5:1).
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    required this.color,
    required this.background,
    this.icon,
    this.darkColor,
    this.darkBackground,
  });

  final String label;

  /// Couleur du texte et de l'icône en mode clair.
  final Color color;

  /// Fond en mode clair.
  final Color background;

  /// Variantes sombres optionnelles ; à défaut, la couleur claire est
  /// utilisée sur un fond translucide.
  final Color? darkColor;
  final Color? darkBackground;

  final IconData? icon;

  factory StatusChip.ride(RideDisplayStatus s) => switch (s) {
    RideDisplayStatus.open => const StatusChip(
      label: 'Ouvert',
      color: AppColors.successText,
      background: AppColors.successBg,
      darkColor: AppColors.successTextDark,
      darkBackground: AppColors.successDarkBg,
      icon: Icons.event_available_rounded,
    ),
    RideDisplayStatus.full => const StatusChip(
      label: 'Complet',
      color: AppColors.warningText,
      background: AppColors.warningBg,
      darkColor: AppColors.warningTextDark,
      darkBackground: AppColors.warningDarkBg,
      icon: Icons.event_seat_rounded,
    ),
    RideDisplayStatus.cancelled => const StatusChip(
      label: 'Annulé',
      color: AppColors.dangerText,
      background: AppColors.dangerBg,
      darkColor: AppColors.dangerTextDark,
      darkBackground: AppColors.dangerDarkBg,
      icon: Icons.block_rounded,
    ),
    RideDisplayStatus.past => const StatusChip(
      label: 'Passé',
      color: AppColors.neutralText,
      background: AppColors.neutralBg,
      darkColor: AppColors.neutralTextDark,
      darkBackground: AppColors.neutralDarkBg,
      icon: Icons.history_rounded,
    ),
  };

  factory StatusChip.booking(BookingStatus s) => switch (s) {
    BookingStatus.pending => const StatusChip(
      label: 'En attente',
      color: AppColors.warningText,
      background: AppColors.warningBg,
      darkColor: AppColors.warningTextDark,
      darkBackground: AppColors.warningDarkBg,
      icon: Icons.hourglass_top_rounded,
    ),
    BookingStatus.accepted => const StatusChip(
      label: 'Acceptée',
      color: AppColors.successText,
      background: AppColors.successBg,
      darkColor: AppColors.successTextDark,
      darkBackground: AppColors.successDarkBg,
      icon: Icons.check_circle_rounded,
    ),
    BookingStatus.rejected => const StatusChip(
      label: 'Refusée',
      color: AppColors.dangerText,
      background: AppColors.dangerBg,
      darkColor: AppColors.dangerTextDark,
      darkBackground: AppColors.dangerDarkBg,
      icon: Icons.cancel_rounded,
    ),
    BookingStatus.cancelled => const StatusChip(
      label: 'Annulée',
      color: AppColors.neutralText,
      background: AppColors.neutralBg,
      darkColor: AppColors.neutralTextDark,
      darkBackground: AppColors.neutralDarkBg,
      icon: Icons.do_not_disturb_on_rounded,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final foreground = isDark ? (darkColor ?? color) : color;
    final effectiveBg = isDark
        ? (darkBackground ?? color.withValues(alpha: 0.16))
        : background;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: effectiveBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: 12,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
