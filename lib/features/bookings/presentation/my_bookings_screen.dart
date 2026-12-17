import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/governorates.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/governorate_image.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_chip.dart';
import '../data/booking_repository.dart';
import '../domain/booking.dart';

/// Écrans 13 & 14 — Mes réservations (en cours + historique des trajets).
class MyBookingsScreen extends ConsumerWidget {
  const MyBookingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookings = ref.watch(myBookingsProvider);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mes réservations'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'En cours'),
              Tab(text: 'Historique'),
            ],
          ),
        ),
        body: bookings.when(
          loading: () => const RideListSkeleton(message: 'Chargement…'),
          error: (e, _) => ErrorView(
            error: e,
            onRetry: () => ref.invalidate(myBookingsProvider),
          ),
          data: (all) {
            final current =
                all.where((b) => b.isActive && !b.isPast).toList()
                  ..sort((a, b) => a.departureAt.compareTo(b.departureAt));
            final history = all.where((b) => !current.contains(b)).toList();
            return TabBarView(
              children: [
                _List(
                  bookings: current,
                  empty: EmptyView(
                    icon: Icons.confirmation_number_outlined,
                    governorateId: 'sousse',
                    title: 'Aucune réservation en cours',
                    message:
                        'Recherchez un trajet et envoyez une demande au '
                        'conducteur.',
                    actionLabel: 'Rechercher un trajet',
                    onAction: () => context.go(Routes.home),
                  ),
                ),
                _List(
                  bookings: history,
                  empty: const EmptyView(
                    icon: Icons.history_rounded,
                    title: 'Pas encore d’historique',
                    message:
                        'Vos réservations passées, refusées ou annulées '
                        'apparaîtront ici.',
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _List extends StatelessWidget {
  const _List({required this.bookings, required this.empty});

  final List<Booking> bookings;
  final Widget empty;

  @override
  Widget build(BuildContext context) {
    if (bookings.isEmpty) return empty;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
      itemCount: bookings.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) => BookingCard(booking: bookings[i]),
    );
  }
}

class BookingCard extends StatelessWidget {
  const BookingCard({super.key, required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final canShowCode =
        b.status == BookingStatus.accepted &&
        b.departureStatus == DepartureStatus.active &&
        !b.isPast;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(Routes.booking(b.id)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              SizedBox(
                width: 84,
                height: 84,
                child: Stack(
                  children: [
                    GovernorateImage(
                      governorateId: b.fromGovernorate,
                      width: 60,
                      height: 60,
                      radius: 12,
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: AppColors.surfaceOf(context),
                            width: 3,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: GovernorateImage(
                          governorateId: b.toGovernorate,
                          width: 52,
                          height: 52,
                          radius: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${b.fromCity} → ${b.toCity}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15.5,
                      ),
                    ),
                    Text(
                      '${governorateName(b.fromGovernorate)} → '
                      '${governorateName(b.toGovernorate)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${Fmt.relativeDay(b.departureAt)} · '
                      '${Fmt.time(b.departureAt)} · ${Fmt.tnd(b.priceTnd)}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textOf(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusChip.booking(b.status),
                        if (b.departureStatus == DepartureStatus.confirmed)
                          const Icon(
                            Icons.verified_rounded,
                            size: 18,
                            color: AppColors.success,
                          ),
                        if (canShowCode)
                          InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () => context.push(Routes.departureCode(b.id)),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primaryTintOf(context),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.qr_code_2_rounded,
                                    size: 14,
                                    color: AppColors.primary,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Code OTP',
                                    style: TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: AppColors.mutedOf(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
