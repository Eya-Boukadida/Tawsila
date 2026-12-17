import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/photo_picker.dart';

/// Bouton principal avec état de chargement intégré (évite les doubles envois).
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.icon,
    this.color,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        style: color == null
            ? null
            : FilledButton.styleFrom(backgroundColor: color),
        onPressed: loading ? null : onPressed,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: loading
              ? const SizedBox(
                  key: ValueKey('loading'),
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                  ),
                )
              : Row(
                  key: const ValueKey('label'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 20),
                      const SizedBox(width: 8),
                    ],
                    Flexible(child: Text(label, textAlign: TextAlign.center)),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Carte blanche à bord fin, utilisée pour regrouper des informations.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.title,
    this.trailing,
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final String? title;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (title != null) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title!,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    ?trailing,
                  ],
                ),
                const SizedBox(height: 12),
              ],
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// Ligne « icône + libellé + valeur ».
class InfoRow extends StatelessWidget {
  const InfoRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.primaryTintOf(context),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 19, color: AppColors.primaryInkOf(context)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 1),
                Text(
                  value,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: valueColor ?? AppColors.textOf(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Avatar à photo réelle (si renseignée) avec repli sur les initiales.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({
    super.key,
    required this.name,
    this.size = 44,
    this.photoData,
  });

  final String name;
  final double size;
  final String? photoData;

  @override
  Widget build(BuildContext context) {
    final bytes = PhotoPicker.decodeDataUri(photoData);
    final url = (photoData ?? '').trim();
    ImageProvider? provider;
    if (bytes != null) {
      provider = MemoryImage(bytes);
    } else if (url.startsWith('http://') || url.startsWith('https://')) {
      provider = NetworkImage(url);
    }

    if (provider != null) {
      return CircleAvatar(
        radius: size / 2,
        backgroundColor: AppColors.primaryTintOf(context),
        backgroundImage: provider,
      );
    }

    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    final initials = parts.take(2).map((p) => p[0].toUpperCase()).join();
    const palette = [
      Color(0xFF0B5FFF),
      Color(0xFFFF5A36),
      Color(0xFF10B981),
      Color(0xFF8E44AD),
      Color(0xFFF59E0B),
      Color(0xFF063494),
    ];
    final color = palette[name.hashCode.abs() % palette.length];
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        initials.isEmpty ? '?' : initials,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: (size * 0.38).clamp(12, size * 0.5).toDouble(),
        ),
      ),
    );
  }
}

/// Rappel F-26 : les mécanismes réduisent des ambiguïtés sans garantir une
/// sécurité absolue.
class TrustNotice extends StatelessWidget {
  const TrustNotice({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(compact ? 12 : 14),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtleOf(context),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.verified_user_outlined,
            color: AppColors.successTextOf(context),
            size: 18,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              compact
                  ? 'Le code de départ et la protection des contacts réduisent '
                        'certains risques, sans garantir une sécurité absolue.'
                  : 'Tawsila masque les numéros avant acceptation et propose un '
                        'code de départ à usage unique. Ces mécanismes réduisent '
                        'certaines ambiguïtés mais ne garantissent pas une sécurité '
                        'absolue : l’identité des membres n’est pas vérifiée '
                        'officiellement. Restez vigilant et signalez tout '
                        'comportement suspect.',
              style: TextStyle(
                color: AppColors.mutedOf(context),
                fontSize: 12,
                height: 1.45,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Titre de section dans les listes.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.titleMedium),
          ),
          ?action,
        ],
      ),
    );
  }
}
