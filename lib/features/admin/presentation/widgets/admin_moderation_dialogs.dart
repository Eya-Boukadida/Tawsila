import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/feedback.dart';
import '../../../rides/domain/ride.dart';
import '../../data/admin_repository.dart';

const List<String> _kSuspensionReasons = [
  'Signalements répétés des membres',
  'Comportement inapproprié ou irrespectueux',
  'Fausse annonce ou informations trompeuses',
  'Absence répétée au point de rencontre',
];

Future<void> showSuspendUserDialog(
  BuildContext context,
  WidgetRef ref, {
  required String uid,
  required String label,
}) async {
  final controller = TextEditingController();
  String? error;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) => AlertDialog(
        title: Text('Suspendre $label ?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Ce compte sera immédiatement bloqué côté Firestore (publication, '
                'réservation et modification de profil refusées).',
                style: TextStyle(fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final preset in _kSuspensionReasons)
                    ActionChip(
                      label: Text(preset, style: const TextStyle(fontSize: 11.5)),
                      onPressed: () {
                        controller.text = preset;
                        setDlg(() => error = null);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                onChanged: (_) {
                  if (error != null) setDlg(() => error = null);
                },
                decoration: InputDecoration(
                  labelText: 'Motif de suspension',
                  errorText: error,
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () {
              if (controller.text.trim().length < 5) {
                setDlg(
                  () => error = 'Indiquez un motif (5 caractères minimum).',
                );
                return;
              }
              Navigator.of(ctx).pop(true);
            },
            child: const Text('Suspendre'),
          ),
        ],
      ),
    ),
  );

  final reason = controller.text.trim();
  controller.dispose();
  if (confirmed != true || !context.mounted) return;

  try {
    await ref
        .read(adminRepositoryProvider)
        .suspendUser(targetUid: uid, reason: reason);
    if (context.mounted) {
      AppFeedback.success(context, 'Compte de $label suspendu.');
    }
  } catch (e) {
    if (context.mounted) AppFeedback.error(context, e);
  }
}

Future<void> confirmReactivateUser(
  BuildContext context,
  WidgetRef ref, {
  required String uid,
  required String label,
}) async {
  final ok = await AppFeedback.confirm(
    context,
    title: 'Réactiver $label ?',
    message:
        'Ce membre pourra de nouveau se connecter, publier des trajets et '
        'effectuer des réservations.',
    confirmLabel: 'Réactiver',
  );
  if (!ok || !context.mounted) return;

  try {
    await ref.read(adminRepositoryProvider).reactivateUser(targetUid: uid);
    if (context.mounted) {
      AppFeedback.success(context, 'Compte de $label réactivé.');
    }
  } catch (e) {
    if (context.mounted) AppFeedback.error(context, e);
  }
}

Future<void> confirmCancelRideAsAdmin(
  BuildContext context,
  WidgetRef ref, {
  required Ride ride,
}) async {
  final ok = await AppFeedback.confirm(
    context,
    title: 'Annuler ce trajet ?',
    message:
        '${ride.fromCity} → ${ride.toCity} (${ride.driverName})\n\n'
        'Le trajet sera fermé et toutes les demandes actives seront annulées.',
    confirmLabel: 'Annuler le trajet',
    destructive: true,
  );
  if (!ok || !context.mounted) return;

  try {
    await ref.read(adminRepositoryProvider).cancelRideAsAdmin(ride.id);
    if (context.mounted) {
      AppFeedback.success(context, 'Trajet annulé par l’administration.');
    }
  } catch (e) {
    if (context.mounted) AppFeedback.error(context, e);
  }
}
