import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/governorates.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/async_value_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/governorate_image.dart';
import '../../../core/widgets/photo_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_chip.dart';
import '../../admin/presentation/widgets/admin_moderation_dialogs.dart';
import '../../auth/data/auth_repository.dart';
import '../../bookings/data/booking_repository.dart';
import '../../bookings/domain/booking.dart';
import '../../bookings/presentation/booking_review_sheet.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/data/vehicle_repository.dart';
import '../../reports/domain/report.dart';
import '../../reviews/data/review_repository.dart';
import '../../reviews/domain/review.dart';
import '../../reviews/presentation/widgets/rating_widgets.dart';
import '../data/ride_repository.dart';
import '../domain/ride.dart';

/// Écran 5 — Détail du trajet : informations complètes, conducteur et
/// bouton de demande (F-13, F-04, F-15, F-19).
class RideDetailsScreen extends ConsumerStatefulWidget {
  const RideDetailsScreen({super.key, required this.rideId});

  final String rideId;

  @override
  ConsumerState<RideDetailsScreen> createState() => _RideDetailsScreenState();
}

class _RideDetailsScreenState extends ConsumerState<RideDetailsScreen> {
  bool _sending = false;

  Future<void> _request(Ride ride) async {
    final ok = await showBookingReviewSheet(context, ride: ride);
    if (!ok || !mounted) return;
    setState(() => _sending = true);
    try {
      await ref.read(bookingRepositoryProvider).request(ride.id);
      if (mounted) {
        AppFeedback.success(
          context,
          'Demande envoyée. Vous serez fixé dès la réponse du conducteur.',
        );
      }
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rideAsync = ref.watch(rideProvider(widget.rideId));
    return rideAsync.when(
      loading: () => const Scaffold(body: LoadingView()),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: ErrorView(
          error: e,
          onRetry: () => ref.invalidate(rideProvider(widget.rideId)),
        ),
      ),
      data: (ride) => ride == null
          ? Scaffold(
              appBar: AppBar(),
              body: const EmptyView(
                icon: Icons.search_off_rounded,
                title: 'Trajet introuvable',
                message: 'Ce trajet n’existe plus.',
              ),
            )
          : _content(ride),
    );
  }

  Widget _content(Ride ride) {
    final uid = ref.watch(currentUidProvider);
    final isAdmin = ref.watch(isAdminProvider).dataOrNull ?? false;
    final isOwner = uid == ride.driverId;
    final myBooking = (isOwner || isAdmin)
        ? null
        : ref.watch(myBookingForRideProvider(ride.id)).dataOrNull;
    final status = ride.displayStatus();

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 250,
            pinned: true,
            backgroundColor: AppColors.primaryDark,
            foregroundColor: Colors.white,
            title: Text('${ride.fromCity} → ${ride.toCity}'),
            actions: [
              if (!isOwner)
                PopupMenuButton<String>(
                  tooltip: 'Plus d’options',
                  onSelected: (v) => context.push(
                    v == 'ride'
                        ? Routes.report(
                            type: ReportTargetType.ride,
                            id: ride.id,
                            label: '${ride.fromCity} → ${ride.toCity}',
                          )
                        : Routes.report(
                            type: ReportTargetType.user,
                            id: ride.driverId,
                            label: ride.driverName,
                          ),
                  ),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'ride',
                      child: Text('Signaler ce trajet'),
                    ),
                    PopupMenuItem(
                      value: 'driver',
                      child: Text('Signaler le conducteur'),
                    ),
                  ],
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: GovernorateImage(
                          governorateId: ride.fromGovernorate,
                          radius: 0,
                        ),
                      ),
                      Expanded(
                        child: GovernorateImage(
                          governorateId: ride.toGovernorate,
                          radius: 0,
                        ),
                      ),
                    ],
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.45),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.55),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 16,
                    child: Row(
                      children: [
                        Expanded(
                          child: _HeroPlace(
                            city: ride.fromCity,
                            gov: governorateName(ride.fromGovernorate),
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          color: Colors.white,
                        ),
                        Expanded(
                          child: _HeroPlace(
                            city: ride.toCity,
                            gov: governorateName(ride.toGovernorate),
                            alignEnd: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            sliver: SliverList.list(
              children: [
                Row(
                  children: [
                    StatusChip.ride(status),
                    const Spacer(),
                    Text(
                      Fmt.tnd(ride.priceTnd),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'par passager',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                  ),
                ),
                const SizedBox(height: 10),
                SectionCard(
                  title: 'Le trajet',
                  child: Column(
                    children: [
                      InfoRow(
                        icon: Icons.calendar_today_rounded,
                        label: 'Date',
                        value: Fmt.dateLong(ride.departureAt),
                      ),
                      InfoRow(
                        icon: Icons.schedule_rounded,
                        label: 'Heure de départ',
                        value: Fmt.time(ride.departureAt),
                      ),
                      InfoRow(
                        icon: Icons.place_rounded,
                        label: 'Point de rencontre',
                        value: ride.meetingPoint,
                      ),
                      InfoRow(
                        icon: Icons.event_seat_rounded,
                        label: 'Places restantes',
                        value:
                            '${ride.seatsAvailable} sur ${ride.seatsTotal}',
                        valueColor: ride.seatsAvailable > 0
                            ? AppColors.success
                            : AppColors.danger,
                      ),
                    ],
                  ),
                ),
                if (ride.description.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  SectionCard(
                    title: 'Message du conducteur',
                    child: Text(ride.description),
                  ),
                ],
                const SizedBox(height: 14),
                _DriverCard(ride: ride),
                const SizedBox(height: 14),
                const TrustNotice(compact: true),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: _BottomAction(
        ride: ride,
        isOwner: isOwner,
        isAdmin: isAdmin,
        booking: myBooking,
        sending: _sending,
        onRequest: () => _request(ride),
      ),
    );
  }
}

class _HeroPlace extends StatelessWidget {
  const _HeroPlace({required this.city, required this.gov, this.alignEnd = false});

  final String city;
  final String gov;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          city,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          gov,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white70, fontSize: 12.5),
        ),
      ],
    );
  }
}

class _DriverCard extends ConsumerWidget {
  const _DriverCard({required this.ride});

  final Ride ride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(publicProfileProvider(ride.driverId)).dataOrNull;
    final vehicle = ref.watch(vehicleProvider(ride.driverId)).dataOrNull;
    final reviews =
        ref.watch(userReviewsProvider(ride.driverId)).dataOrNull ??
        const <Review>[];
    final summary = RatingSummary.from(reviews);
    final driverPhoto = (profile?.photoData.isNotEmpty ?? false)
        ? profile!.photoData
        : ride.driverPhoto;
    final vehicleText = (vehicle != null && vehicle.title.isNotEmpty)
        ? vehicle.summary
        : [
            if (ride.vehicleLabel.isNotEmpty) ride.vehicleLabel,
            if (ride.vehicleColor.isNotEmpty) ride.vehicleColor,
          ].join(' · ');

    return SectionCard(
      title: 'Conducteur & véhicule',
      trailing: TextButton(
        onPressed: () => context.push(Routes.driverProfile(ride.driverId)),
        child: const Text('Voir le profil'),
      ),
      onTap: () => context.push(Routes.driverProfile(ride.driverId)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InitialsAvatar(
                name: profile?.displayName ?? ride.driverName,
                photoData: driverPhoto,
                size: 54,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile?.displayName ?? ride.driverName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    if (profile != null)
                      Text(
                        [
                          if (profile.city.isNotEmpty) profile.city,
                          if (profile.memberSince != null)
                            'membre depuis ${Fmt.dateShort(profile.memberSince!)}',
                        ].join(' · '),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    const SizedBox(height: 4),
                    summary.count == 0
                        ? Text(
                            'Pas encore d’avis',
                            style: Theme.of(context).textTheme.bodySmall,
                          )
                        : Row(
                            children: [
                              StarRow(rating: summary.average),
                              const SizedBox(width: 6),
                              Text(
                                '${summary.average.toStringAsFixed(1)} '
                                '(${summary.count})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                  ],
                ),
              ),
            ],
          ),
          if (vehicleText.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primaryTintOf(context),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  if (vehicle != null && vehicle.photoData.isNotEmpty) ...[
                    PhotoImage(
                      source: vehicle.photoData,
                      width: 56,
                      height: 44,
                      radius: 10,
                    ),
                    const SizedBox(width: 10),
                  ] else ...[
                    const Icon(
                      Icons.directions_car_rounded,
                      color: AppColors.primary,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Véhicule',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                        Text(
                          vehicleText,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceSubtleOf(context),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 18,
                  color: AppColors.mutedOf(context),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Le numéro du conducteur sera visible après acceptation '
                    'de votre demande.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          if (reviews.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final r in reviews.take(3)) ReviewTile(review: r),
          ],
        ],
      ),
    );
  }
}

class _BottomAction extends ConsumerWidget {
  const _BottomAction({
    required this.ride,
    required this.isOwner,
    required this.isAdmin,
    required this.booking,
    required this.sending,
    required this.onRequest,
  });

  final Ride ride;
  final bool isOwner;
  final bool isAdmin;
  final Booking? booking;
  final bool sending;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget child;
    if (isAdmin) {
      child = ride.status == RideStatus.cancelled
          ? const InlineMessage(
              type: InlineMessageType.info,
              message:
                  'Mode supervision administrateur · Ce trajet est déjà annulé.',
            )
          : Row(
              children: [
                const Expanded(
                  child: Text(
                    'Supervision admin (réservation désactivée)',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton.tonalIcon(
                  onPressed: () =>
                      confirmCancelRideAsAdmin(context, ref, ride: ride),
                  icon: const Icon(
                    Icons.cancel_outlined,
                    size: 18,
                    color: AppColors.danger,
                  ),
                  label: const Text(
                    'Annuler trajet',
                    style: TextStyle(color: AppColors.danger),
                  ),
                ),
              ],
            );
    } else if (isOwner) {
      child = PrimaryButton(
        label: 'Gérer mon trajet',
        icon: Icons.tune_rounded,
        onPressed: () => context.push(Routes.manageRide(ride.id)),
      );
    } else if (booking != null && booking!.isActive) {
      child = Row(
        children: [
          StatusChip.booking(booking!.status),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton(
              onPressed: () => context.push(Routes.booking(booking!.id)),
              child: const Text('Voir ma réservation'),
            ),
          ),
        ],
      );
    } else if (booking?.status == BookingStatus.rejected) {
      child = const InlineMessage(
        type: InlineMessageType.warning,
        message: 'Le conducteur a refusé votre demande pour ce trajet.',
      );
    } else if (!ride.isBookable) {
      final reason = switch (ride.displayStatus()) {
        RideDisplayStatus.cancelled => 'Ce trajet a été annulé.',
        RideDisplayStatus.past => 'Ce trajet est déjà passé.',
        RideDisplayStatus.full => 'Ce trajet est complet.',
        RideDisplayStatus.open => '',
      };
      child = InlineMessage(type: InlineMessageType.warning, message: reason);
    } else {
      child = PrimaryButton(
        label: 'Demander une place',
        icon: Icons.event_seat_rounded,
        loading: sending,
        onPressed: onRequest,
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        border: Border(top: BorderSide(color: AppColors.borderOf(context))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        12 + MediaQuery.paddingOf(context).bottom,
      ),
      child: child,
    );
  }
}
