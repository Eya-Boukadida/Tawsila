import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/firebase/firebase_providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/async_value_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/state_views.dart';
import '../../bookings/data/booking_repository.dart';
import '../../bookings/domain/booking.dart';

const String _kReadNotificationsKey = 'tawsila_read_notifications_v1';

class ActivityNotification {
  const ActivityNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.at,
    required this.icon,
    required this.color,
    required this.route,
    required this.isUnreadByDefault,
  });

  final String id;
  final String title;
  final String body;
  final DateTime at;
  final IconData icon;
  final Color color;
  final String route;
  final bool isUnreadByDefault;
}

final readNotificationsProvider =
    NotifierProvider<ReadNotificationsController, Set<String>>(
      ReadNotificationsController.new,
    );

class ReadNotificationsController extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final list = prefs.getStringList(_kReadNotificationsKey) ?? const [];
    return list.toSet();
  }

  Future<void> markRead(String id) async {
    if (state.contains(id)) return;
    final next = {...state, id};
    state = next;
    await ref
        .read(sharedPreferencesProvider)
        .setStringList(_kReadNotificationsKey, next.take(120).toList());
  }

  Future<void> markAllRead(Iterable<String> ids) async {
    final next = {...state, ...ids};
    state = next;
    await ref
        .read(sharedPreferencesProvider)
        .setStringList(_kReadNotificationsKey, next.take(120).toList());
  }
}

final activityNotificationsProvider = Provider.autoDispose<List<ActivityNotification>>((
  ref,
) {
  final passengerBookings =
      ref.watch(myBookingsProvider).dataOrNull ?? const <Booking>[];
  final driverBookings =
      ref.watch(driverBookingsProvider).dataOrNull ?? const <Booking>[];

  final items = <ActivityNotification>[];

  for (final b in passengerBookings) {
    final at = b.updatedAt ?? b.createdAt ?? b.departureAt;
    final routeLabel = '${b.fromCity} → ${b.toCity}';
    final statusKey = '${b.id}_${b.status.name}_${b.departureStatus.name}';

    switch (b.status) {
      case BookingStatus.accepted:
        if (b.departureStatus == DepartureStatus.confirmed) {
          items.add(
            ActivityNotification(
              id: statusKey,
              title: 'Départ confirmé · $routeLabel',
              body:
                  'Votre départ avec ${b.driverName} a été validé par code OTP.',
              at: b.departureConfirmedAt ?? at,
              icon: Icons.verified_rounded,
              color: AppColors.success,
              route: Routes.booking(b.id),
              isUnreadByDefault: false,
            ),
          );
        } else {
          items.add(
            ActivityNotification(
              id: statusKey,
              title: 'Place acceptée ! · $routeLabel',
              body:
                  '${b.driverName} a accepté votre demande. Code OTP et numéro '
                  'disponibles.',
              at: at,
              icon: Icons.check_circle_rounded,
              color: AppColors.success,
              route: Routes.booking(b.id),
              isUnreadByDefault: true,
            ),
          );
        }
      case BookingStatus.pending:
        items.add(
          ActivityNotification(
            id: statusKey,
            title: 'Demande en attente · $routeLabel',
            body:
                'Votre demande du ${Fmt.dateShort(b.departureAt)} attend la '
                'réponse de ${b.driverName}.',
            at: at,
            icon: Icons.hourglass_top_rounded,
            color: AppColors.warning,
            route: Routes.booking(b.id),
            isUnreadByDefault: false,
          ),
        );
      case BookingStatus.rejected:
        items.add(
          ActivityNotification(
            id: statusKey,
            title: 'Demande refusée · $routeLabel',
            body: '${b.driverName} n’a pas pu retenir cette réservation.',
            at: at,
            icon: Icons.cancel_rounded,
            color: AppColors.danger,
            route: Routes.booking(b.id),
            isUnreadByDefault: true,
          ),
        );
      case BookingStatus.cancelled:
        items.add(
          ActivityNotification(
            id: statusKey,
            title: 'Réservation annulée · $routeLabel',
            body: b.cancelReason == 'ride_cancelled'
                ? 'Le trajet a été annulé par le conducteur.'
                : 'Réservation annulée.',
            at: at,
            icon: Icons.do_not_disturb_on_rounded,
            color: AppColors.textMuted,
            route: Routes.booking(b.id),
            isUnreadByDefault: b.cancelReason == 'ride_cancelled',
          ),
        );
    }
  }

  for (final b in driverBookings) {
    final at = b.updatedAt ?? b.createdAt ?? b.departureAt;
    final routeLabel = '${b.fromCity} → ${b.toCity}';
    final statusKey = 'drv_${b.id}_${b.status.name}_${b.departureStatus.name}';

    if (b.status == BookingStatus.pending) {
      items.add(
        ActivityNotification(
          id: statusKey,
          title: 'Nouvelle demande de ${b.passengerName}',
          body:
              'Pour $routeLabel (${Fmt.dateShort(b.departureAt)} · '
              '${Fmt.time(b.departureAt)}). Répondez pour confirmer sa place.',
          at: at,
          icon: Icons.person_add_alt_1_rounded,
          color: AppColors.primary,
          route: Routes.manageRide(b.rideId),
          isUnreadByDefault: true,
        ),
      );
    } else if (b.status == BookingStatus.accepted &&
        b.departureStatus == DepartureStatus.confirmed) {
      items.add(
        ActivityNotification(
          id: statusKey,
          title: 'Passager validé · ${b.passengerName}',
          body: 'Code de départ confirmé sur $routeLabel.',
          at: b.departureConfirmedAt ?? at,
          icon: Icons.verified_user_rounded,
          color: AppColors.success,
          route: Routes.manageRide(b.rideId),
          isUnreadByDefault: false,
        ),
      );
    }
  }

  items.sort((a, b) => b.at.compareTo(a.at));
  return items;
});

final unreadNotificationsCountProvider = Provider.autoDispose<int>((ref) {
  final all = ref.watch(activityNotificationsProvider);
  final read = ref.watch(readNotificationsProvider);
  return all.where((n) => n.isUnreadByDefault && !read.contains(n.id)).length;
});

/// Écran 16 — Centre d'activité et notifications.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(activityNotificationsProvider);
    final readIds = ref.watch(readNotificationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (notifications.isNotEmpty)
            TextButton(
              onPressed: () => ref
                  .read(readNotificationsProvider.notifier)
                  .markAllRead(notifications.map((e) => e.id)),
              child: const Text('Tout lire'),
            ),
        ],
      ),
      body: notifications.isEmpty
          ? const EmptyView(
              icon: Icons.notifications_none_rounded,
              title: 'Aucune notification',
              message:
                  'Vos demandes reçues, acceptations et rappels de code de '
                  'départ apparaîtront ici.',
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              itemCount: notifications.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final n = notifications[i];
                final unread = n.isUnreadByDefault && !readIds.contains(n.id);
                return SectionCard(
                  padding: EdgeInsets.zero,
                  onTap: () {
                    ref.read(readNotificationsProvider.notifier).markRead(n.id);
                    context.push(n.route);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: unread
                        ? BoxDecoration(
                            color: AppColors.primaryTintOf(context)
                                .withValues(alpha: 0.45),
                          )
                        : null,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: n.color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(n.icon, color: n.color, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      n.title,
                                      style: TextStyle(
                                        fontWeight: unread
                                            ? FontWeight.w700
                                            : FontWeight.w600,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                  ),
                                  if (unread)
                                    Container(
                                      width: 8,
                                      height: 8,
                                      margin: const EdgeInsets.only(left: 6),
                                      decoration: const BoxDecoration(
                                        color: AppColors.primary,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                n.body,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                Fmt.dateTime(n.at),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.mutedOf(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
