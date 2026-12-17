import 'package:flutter/material.dart';

import '../../../core/data/governorates.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/governorate_image.dart';
import '../../rides/domain/ride.dart';

/// Écran 11 — Récapitulatif détaillé avant envoi d'une demande de réservation.
Future<bool> showBookingReviewSheet(
  BuildContext context, {
  required Ride ride,
}) async {
  final res = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _BookingReviewSheet(ride: ride),
  );
  return res ?? false;
}

class _BookingReviewSheet extends StatelessWidget {
  const _BookingReviewSheet({required this.ride});

  final Ride ride;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Confirmer votre demande',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'Vérifiez les détails du trajet avant d’envoyer au conducteur.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            RouteImages(
              fromGovernorateId: ride.fromGovernorate,
              toGovernorateId: ride.toGovernorate,
              fromCity: ride.fromCity,
              toCity: ride.toCity,
              height: 112,
            ),
            const SizedBox(height: 14),
            SectionCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  _RowItem(
                    label: 'Départ',
                    value:
                        '${ride.fromCity} (${governorateName(ride.fromGovernorate)})',
                  ),
                  const Divider(height: 16),
                  _RowItem(
                    label: 'Arrivée',
                    value:
                        '${ride.toCity} (${governorateName(ride.toGovernorate)})',
                  ),
                  const Divider(height: 16),
                  _RowItem(
                    label: 'Date & heure',
                    value:
                        '${Fmt.dateLong(ride.departureAt)} · ${Fmt.time(ride.departureAt)}',
                  ),
                  const Divider(height: 16),
                  _RowItem(
                    label: 'Point de rencontre',
                    value: ride.meetingPoint,
                  ),
                  const Divider(height: 16),
                  _RowItem(
                    label: 'Participation (1 place)',
                    value: Fmt.tnd(ride.priceTnd),
                    highlight: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primaryTintOf(context),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Paiement en espèces au conducteur au départ. Votre numéro '
                      'n’est partagé qu’après acceptation.',
                      style: TextStyle(fontSize: 12, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Annuler'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.of(context).pop(true),
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: const Text('Envoyer la demande'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RowItem extends StatelessWidget {
  const _RowItem({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 122,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: highlight ? 15.5 : 13.5,
              color: highlight ? AppColors.primary : AppColors.textOf(context),
            ),
          ),
        ),
      ],
    );
  }
}
