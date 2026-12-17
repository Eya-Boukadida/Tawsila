import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/governorates.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/async_value_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/photo_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../../reports/domain/report.dart';
import '../../reviews/data/review_repository.dart';
import '../../reviews/domain/review.dart';
import '../../reviews/presentation/widgets/rating_widgets.dart';
import '../../rides/data/ride_repository.dart';
import '../../rides/domain/ride.dart';
import '../../rides/presentation/widgets/ride_card.dart';
import '../data/profile_repository.dart';
import '../data/vehicle_repository.dart';

/// Écran 10 — Profil public complet du conducteur : photo personnelle, note
/// moyenne, trajets effectués, informations & photo du véhicule, et avis.
class DriverProfileScreen extends ConsumerWidget {
  const DriverProfileScreen({super.key, required this.driverId});

  final String driverId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(publicProfileProvider(driverId));
    final vehicle = ref.watch(vehicleProvider(driverId)).dataOrNull;
    final reviews =
        ref.watch(userReviewsProvider(driverId)).dataOrNull ?? const <Review>[];
    final rides =
        ref.watch(driverRidesProvider(driverId)).dataOrNull ?? const <Ride>[];
    final summary = RatingSummary.from(reviews);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil conducteur'),
        actions: [
          IconButton(
            tooltip: 'Signaler ce profil',
            onPressed: () => context.push(
              Routes.report(
                type: ReportTargetType.user,
                id: driverId,
                label: profileAsync.dataOrNull?.displayName ?? 'Membre Tawsila',
              ),
            ),
            icon: const Icon(Icons.flag_outlined),
          ),
        ],
      ),
      body: profileAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
          error: e,
          onRetry: () => ref.invalidate(publicProfileProvider(driverId)),
        ),
        data: (profile) {
          if (profile == null) {
            return const EmptyView(
              icon: Icons.person_off_outlined,
              title: 'Profil introuvable',
              message: 'Ce profil public n’est plus disponible.',
            );
          }

          final completedRides = rides
              .where((r) => r.status != RideStatus.cancelled && r.isPast())
              .length;
          final openRides = rides.where((r) => r.isBookable).toList();
          final heroGov = rides.isNotEmpty ? rides.first.fromGovernorate : 'tunis';

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: AppColors.heroGradient,
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Opacity(
                          opacity: 0.16,
                          child: Image.asset(
                            governorateImage(heroGov),
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: InitialsAvatar(
                                name: profile.displayName,
                                photoData: profile.photoData,
                                size: 74,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              profile.displayName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              [
                                if (profile.city.isNotEmpty) profile.city,
                                if (profile.memberSince != null)
                                  'Membre depuis ${Fmt.dateShort(profile.memberSince!)}',
                              ].join(' · '),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                _StatTile(
                                  value: summary.count == 0
                                      ? 'Nouveau'
                                      : '${summary.average.toStringAsFixed(1)} ★',
                                  label: '${summary.count} avis',
                                ),
                                const SizedBox(width: 10),
                                _StatTile(
                                  value: '$completedRides',
                                  label: 'Effectués',
                                ),
                                const SizedBox(width: 10),
                                _StatTile(
                                  value: '${openRides.length}',
                                  label: 'À venir',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SectionCard(
                title: 'Véhicule du conducteur',
                child: vehicle == null
                    ? Row(
                        children: [
                          Icon(
                            Icons.directions_car_outlined,
                            color: AppColors.mutedOf(context),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Ce conducteur n’a pas encore renseigné de '
                              'véhicule.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (vehicle.photoData.isNotEmpty) ...[
                            PhotoImage(
                              source: vehicle.photoData,
                              height: 165,
                              width: double.infinity,
                              radius: 16,
                            ),
                            const SizedBox(height: 12),
                          ],
                          InfoRow(
                            icon: Icons.directions_car_rounded,
                            label: 'Marque & modèle',
                            value: vehicle.title,
                          ),
                          InfoRow(
                            icon: Icons.palette_outlined,
                            label: 'Couleur',
                            value: vehicle.color,
                          ),
                          InfoRow(
                            icon: Icons.calendar_today_rounded,
                            label: 'Année',
                            value: '${vehicle.year}',
                          ),
                          InfoRow(
                            icon: Icons.event_seat_rounded,
                            label: 'Places',
                            value: Fmt.seats(vehicle.seats),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 14),
              SectionCard(
                child: Row(
                  children: [
                    const Icon(
                      Icons.lock_outline_rounded,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Le numéro de téléphone reste privé jusqu’à l’acceptation '
                        'd’une réservation sur un trajet.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              if (openRides.isNotEmpty) ...[
                const SizedBox(height: 16),
                const SectionTitle('Prochains trajets proposés'),
                for (final r in openRides.take(3)) ...[
                  RideCard(
                    ride: r,
                    onTap: () => context.push(Routes.ride(r.id)),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
              const SizedBox(height: 8),
              SectionTitle('Avis reçus (${summary.count})'),
              if (reviews.isEmpty)
                const InlineMessage(
                  type: InlineMessageType.info,
                  message: 'Aucun avis laissé pour ce membre pour le moment.',
                )
              else
                SectionCard(
                  child: Column(
                    children: [
                      for (var i = 0; i < reviews.length; i++) ...[
                        if (i > 0) const Divider(height: 16),
                        ReviewTile(review: reviews[i]),
                      ],
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }
}
