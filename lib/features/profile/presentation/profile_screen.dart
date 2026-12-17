import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/governorates.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/async_value_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/photo_picker.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/governorate_image.dart';
import '../../../core/widgets/photo_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/data/auth_repository.dart';
import '../../bookings/data/booking_repository.dart';
import '../../bookings/domain/booking.dart';
import '../../notifications/presentation/notifications_screen.dart';
import '../../reviews/data/review_repository.dart';
import '../../reviews/domain/review.dart';
import '../../reviews/presentation/widgets/rating_widgets.dart';
import '../../rides/data/ride_repository.dart';
import '../../rides/domain/ride.dart';
import '../data/profile_repository.dart';
import '../data/vehicle_repository.dart';

/// Écran 18 — Profil utilisateur : photo personnelle, véhicule du conducteur,
/// statistiques réelles, paramètres et administration.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'Se déconnecter ?',
      message: 'Vous devrez saisir à nouveau vos identifiants.',
      confirmLabel: 'Déconnexion',
      destructive: true,
    );
    if (ok) await ref.read(authRepositoryProvider).signOut();
  }

  Future<void> _changePhoto(
    BuildContext context,
    WidgetRef ref,
    String uid,
    bool hasPhoto,
  ) async {
    try {
      final picked = await PhotoPicker.pickWithSheet(
        context,
        hasPhoto: hasPhoto,
        maxSize: 300,
        maxBytes: 55000,
      );
      if (picked == null) return;
      await ref.read(profileRepositoryProvider).updatePhoto(uid, picked);
      if (context.mounted) {
        AppFeedback.success(
          context,
          picked.isEmpty ? 'Photo supprimée.' : 'Photo de profil mise à jour.',
        );
      }
    } catch (e) {
      if (context.mounted) AppFeedback.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentProfileProvider);
    final isAdmin = ref.watch(isAdminProvider).dataOrNull ?? false;
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final vehicle = ref.watch(myVehicleProvider).dataOrNull;
    final myRides = ref.watch(myRidesProvider).dataOrNull ?? const <Ride>[];
    final myBookings =
        ref.watch(myBookingsProvider).dataOrNull ?? const <Booking>[];

    return Scaffold(
      body: profileAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
          error: e,
          onRetry: () => ref.invalidate(currentProfileProvider),
        ),
        data: (p) {
          if (p == null) return const LoadingView();
          final reviews =
              ref.watch(userReviewsProvider(p.uid)).dataOrNull ??
              const <Review>[];
          final summary = RatingSummary.from(reviews);

          final drivenCompleted = myRides
              .where((r) => r.status != RideStatus.cancelled && r.isPast())
              .length;
          final passengerCompleted = myBookings
              .where(
                (b) =>
                    b.status == BookingStatus.accepted &&
                    b.cancelReason == null &&
                    (b.isPast || b.departureStatus == DepartureStatus.confirmed),
              )
              .length;
          final totalTrips = drivenCompleted + passengerCompleted;

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Stack(
                  children: [
                    GovernorateImage(
                      governorateId: p.governorate,
                      height: 214 + MediaQuery.paddingOf(context).top,
                      radius: 0,
                    ),
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.16),
                              AppColors.primaryDeep.withValues(alpha: 0.88),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: MediaQuery.paddingOf(context).top + 8,
                      right: 12,
                      child: Material(
                        color: Colors.black.withValues(alpha: 0.35),
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: 'Paramètres',
                          onPressed: () => context.push(Routes.settings),
                          icon: const Icon(
                            Icons.settings_outlined,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 20,
                      right: 20,
                      bottom: 20,
                      child: Row(
                        children: [
                          InkWell(
                            onTap: () => _changePhoto(
                              context,
                              ref,
                              p.uid,
                              p.photoData.isNotEmpty,
                            ),
                            borderRadius: BorderRadius.circular(40),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                  child: InitialsAvatar(
                                    name: p.fullName,
                                    photoData: p.photoData,
                                    size: 64,
                                  ),
                                ),
                                Positioned(
                                  right: -2,
                                  bottom: -2,
                                  child: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: AppColors.accent,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.camera_alt_outlined,
                                      color: Colors.white,
                                      size: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  '${p.city} · ${governorateName(p.governorate)}',
                                  style: const TextStyle(color: Colors.white70),
                                ),
                                if (isAdmin) ...[
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.accent,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: const Text(
                                      'Administrateur',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 110),
                sliver: SliverList.list(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _Stat(
                            icon: Icons.star_rounded,
                            color: AppColors.warning,
                            value: summary.count == 0
                                ? '—'
                                : summary.average.toStringAsFixed(1),
                            label: summary.count == 0
                                ? 'Aucun avis'
                                : '${summary.count} avis',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _Stat(
                            icon: Icons.route_rounded,
                            color: AppColors.primary,
                            value: '$totalTrips',
                            label: 'Trajets effectués',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _Stat(
                            icon: Icons.calendar_month_rounded,
                            color: AppColors.success,
                            value: p.createdAt == null
                                ? '—'
                                : Fmt.dateShort(p.createdAt!),
                            label: 'Membre depuis',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SectionCard(
                      title: 'Mes informations',
                      trailing: TextButton.icon(
                        onPressed: () => context.push(Routes.editProfile),
                        icon: const Icon(Icons.edit_rounded, size: 18),
                        label: const Text('Modifier'),
                      ),
                      child: Column(
                        children: [
                          InfoRow(
                            icon: Icons.alternate_email_rounded,
                            label: 'E-mail',
                            value: p.email,
                          ),
                          InfoRow(
                            icon: Icons.phone_rounded,
                            label: 'Téléphone (privé)',
                            value: Fmt.phone(p.phone),
                          ),
                          InfoRow(
                            icon: Icons.location_on_rounded,
                            label: 'Ville',
                            value: p.city,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SectionCard(
                      title: 'Mon véhicule',
                      trailing: TextButton.icon(
                        onPressed: () => context.push(Routes.editVehicle),
                        icon: Icon(
                          vehicle == null
                              ? Icons.add_rounded
                              : Icons.edit_rounded,
                          size: 18,
                        ),
                        label: Text(vehicle == null ? 'Ajouter' : 'Modifier'),
                      ),
                      child: vehicle == null
                          ? InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => context.push(Routes.editVehicle),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceSubtleOf(context),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.directions_car_outlined,
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        'Ajoutez votre véhicule (marque, modèle, '
                                        'couleur, année, photo) pour rassurer vos '
                                        'passagers.',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (vehicle.photoData.isNotEmpty) ...[
                                  PhotoImage(
                                    source: vehicle.photoData,
                                    height: 150,
                                    width: double.infinity,
                                    radius: 14,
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
                                  label: 'Couleur & année',
                                  value: '${vehicle.color} · ${vehicle.year}',
                                ),
                                InfoRow(
                                  icon: Icons.event_seat_rounded,
                                  label: 'Places',
                                  value: Fmt.seats(vehicle.seats),
                                ),
                              ],
                            ),
                    ),
                    const SizedBox(height: 16),
                    if (reviews.isNotEmpty) ...[
                      SectionCard(
                        title: 'Avis reçus (${reviews.length})',
                        child: Column(
                          children: [
                            for (final r in reviews.take(5))
                              ReviewTile(review: r),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          _Action(
                            icon: Icons.notifications_outlined,
                            label: 'Notifications et activité',
                            badgeCount: unreadCount,
                            onTap: () => context.push(Routes.notifications),
                          ),
                          const Divider(),
                          _Action(
                            icon: Icons.tune_rounded,
                            label: 'Paramètres et thème sombre',
                            onTap: () => context.push(Routes.settings),
                          ),
                          const Divider(),
                          _Action(
                            icon: Icons.help_outline_rounded,
                            label: 'Centre d’aide et FAQ',
                            onTap: () => context.push(Routes.help),
                          ),
                          const Divider(),
                          _Action(
                            icon: Icons.shield_outlined,
                            label: 'Sécurité, confiance et confidentialité',
                            onTap: () => context.push(Routes.about),
                          ),
                          if (isAdmin) ...[
                            const Divider(),
                            _Action(
                              icon: Icons.dashboard_outlined,
                              label: 'Console Administration',
                              onTap: () => context.push(Routes.adminDashboard),
                            ),
                            const Divider(),
                            _Action(
                              icon: Icons.admin_panel_settings_outlined,
                              label: 'Administration : signalements',
                              onTap: () => context.push(Routes.adminReports),
                            ),
                            const Divider(),
                            _Action(
                              icon: Icons.receipt_long_outlined,
                              label: 'Administration : journal d’audit',
                              onTap: () => context.push(Routes.adminAudit),
                            ),
                          ],
                          const Divider(),
                          _Action(
                            icon: Icons.logout_rounded,
                            label: 'Se déconnecter',
                            color: AppColors.danger,
                            onTap: () => _logout(context, ref),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Center(
                      child: Text(
                        'Tawsila · Médina Moderne 1.0',
                        style: TextStyle(
                          color: AppColors.mutedOf(context),
                          fontSize: 12,
                        ),
                      ),
                    ),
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

class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: color ?? AppColors.primary),
      title: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.w500,
          color: color ?? AppColors.textOf(context),
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (badgeCount > 0)
            Container(
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.accent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                badgeCount > 9 ? '9+' : '$badgeCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
      onTap: onTap,
    );
  }
}
