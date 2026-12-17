import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/feedback.dart';
import '../../data/booking_repository.dart';
import '../../domain/booking.dart';

/// Coordonnées révélées à la demande, uniquement pour une réservation
/// acceptée (F-21, RG-09). Le serveur refuse dans tous les autres cas.
class ContactCard extends ConsumerStatefulWidget {
  const ContactCard({
    super.key,
    required this.bookingId,
    required this.roleLabel,
  });

  final String bookingId;
  final String roleLabel;

  @override
  ConsumerState<ContactCard> createState() => _ContactCardState();
}

class _ContactCardState extends ConsumerState<ContactCard> {
  ContactInfo? _contact;
  bool _loading = false;

  Future<void> _reveal() async {
    setState(() => _loading = true);
    try {
      final c = await ref
          .read(bookingRepositoryProvider)
          .contact(widget.bookingId);
      if (mounted) setState(() => _contact = c);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _contact;
    final foreground = AppColors.successTextOf(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.successBgOf(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: foreground.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Icon(Icons.phone_rounded, color: foreground),
          const SizedBox(width: 10),
          Expanded(
            child: c == null
                ? Text(
                    'Coordonnées du ${widget.roleLabel.toLowerCase()} '
                    'disponibles',
                    style: TextStyle(
                      color: foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      SelectableText(
                        Fmt.phone(c.phone),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: foreground,
                        ),
                      ),
                    ],
                  ),
          ),
          if (_loading)
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else if (c == null)
            TextButton(
              style: TextButton.styleFrom(foregroundColor: foreground),
              onPressed: _reveal,
              child: const Text('Afficher'),
            )
          else
            IconButton(
              tooltip: 'Copier le numéro',
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: c.phone));
                if (context.mounted) {
                  AppFeedback.info(context, 'Numéro copié.');
                }
              },
              icon: Icon(Icons.copy_rounded, color: foreground),
            ),
        ],
      ),
    );
  }
}
