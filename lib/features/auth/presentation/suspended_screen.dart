import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/async_value_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../admin/data/admin_repository.dart';
import '../data/auth_repository.dart';

/// Écran affiché lorsqu'un compte est suspendu par un administrateur.
/// La protection réelle est appliquée côté serveur via `firestore.rules`.
class SuspendedScreen extends ConsumerWidget {
  const SuspendedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suspension = ref.watch(mySuspensionProvider).dataOrNull;
    final reason = (suspension?.reason ?? '').trim();

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Compte suspendu'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.isDark(context)
                    ? AppColors.dangerDarkBg
                    : AppColors.dangerLight,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: AppColors.danger.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.gpp_bad_outlined,
                      size: 38,
                      color: AppColors.danger,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Votre accès Tawsila est temporairement suspendu',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Suite à une décision de modération, vous ne pouvez plus '
                    'publier de trajets, envoyer de réservations ni modifier '
                    'votre profil.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.mutedOf(context),
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SectionCard(
              title: 'Détails de la mesure',
              child: Column(
                children: [
                  InfoRow(
                    icon: Icons.report_problem_outlined,
                    label: 'Motif indiqué',
                    value: reason.isEmpty
                        ? 'Non précisé par l’administration'
                        : reason,
                    valueColor: AppColors.danger,
                  ),
                  if (suspension?.suspendedAt != null)
                    InfoRow(
                      icon: Icons.calendar_today_rounded,
                      label: 'Date d’effet',
                      value: Fmt.dateTime(suspension!.suspendedAt!),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SectionCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                leading: const Icon(
                  Icons.shield_outlined,
                  color: AppColors.primary,
                ),
                title: const Text('Conditions et confidentialité'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push(Routes.about),
              ),
            ),
            const SizedBox(height: 22),
            PrimaryButton(
              label: 'Se déconnecter',
              icon: Icons.logout_rounded,
              color: AppColors.danger,
              onPressed: () => ref.read(authRepositoryProvider).signOut(),
            ),
          ],
        ),
      ),
    );
  }
}
