import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/async_value_x.dart';
import '../bookings/data/booking_repository.dart';

/// Barre de navigation principale « Tawsila Clair » : pleine largeur, bordure
/// haute de 1 px, cibles ≥ 48 dp et libellés 12 px. La hauteur s'adapte aux
/// grandes tailles de texte pour ne jamais tronquer les libellés.
class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingRequestsCountProvider).dataOrNull ?? 0;

    final labelScale = MediaQuery.textScalerOf(context).scale(12) / 12;
    final height = 64 + ((labelScale - 1).clamp(0.0, 1.0) * 18);

    return Scaffold(
      body: shell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surfaceOf(context),
          border: Border(top: BorderSide(color: AppColors.borderOf(context))),
        ),
        child: SafeArea(
          top: false,
          child: NavigationBarTheme(
            data: NavigationBarTheme.of(context).copyWith(height: height),
            child: NavigationBar(
              selectedIndex: shell.currentIndex,
              backgroundColor: Colors.transparent,
              onDestinationSelected: (i) =>
                  shell.goBranch(i, initialLocation: i == shell.currentIndex),
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.search_rounded),
                  selectedIcon: Icon(Icons.travel_explore_rounded),
                  label: 'Accueil',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: pending > 0,
                    label: Text('$pending'),
                    child: const Icon(Icons.directions_car_outlined),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: pending > 0,
                    label: Text('$pending'),
                    child: const Icon(Icons.directions_car_rounded),
                  ),
                  label: 'Mes trajets',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.confirmation_number_outlined),
                  selectedIcon: Icon(Icons.confirmation_number_rounded),
                  label: 'Réservations',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: 'Profil',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
