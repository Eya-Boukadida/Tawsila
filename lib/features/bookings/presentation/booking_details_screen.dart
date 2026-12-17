import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/async_value_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_chip.dart';
import '../../auth/data/auth_repository.dart';
import '../../reports/domain/report.dart';
import '../../reviews/data/review_repository.dart';
import '../data/booking_repository.dart';
import '../domain/booking.dart';
import 'widgets/contact_card.dart';

/// Détail d'une réservation côté passager : état, contact, code de départ,
/// annulation (F-17, F-20, F-21, F-22).
class BookingDetailsScreen extends ConsumerStatefulWidget {
  const BookingDetailsScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<BookingDetailsScreen> createState() =>
      _BookingDetailsScreenState();
}

class _BookingDetailsScreenState extends ConsumerState<BookingDetailsScreen> {
  bool _cancelling = false;

  Future<void> _cancel(Booking b) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'Annuler la réservation ?',
      message: b.status == BookingStatus.accepted
          ? 'Votre place sera libérée pour un autre passager et le conducteur '
                'verra l’annulation. Prévenez-le si possible.'
          : 'Votre demande sera retirée.',
      confirmLabel: 'Annuler la réservation',
      cancelLabel: 'Retour',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _cancelling = true);
    try {
      await ref.read(bookingRepositoryProvider).cancel(b.id);
      if (mounted) AppFeedback.success(context, 'Réservation annulée.');
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(bookingProvider(widget.bookingId));
    final uid = ref.watch(currentUidProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Ma réservation')),
      body: async.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
          error: e,
          onRetry: () => ref.invalidate(bookingProvider(widget.bookingId)),
        ),
        data: (b) {
          if (b == null || b.passengerId != uid) {
            return const EmptyView(
              icon: Icons.search_off_rounded,
              title: 'Réservation introuvable',
              message:
                  'Cette réservation n’existe pas ou ne vous appartient pas.',
            );
          }
          return _content(b, uid!);
        },
      ),
    );
  }

  Widget _content(Booking b, String uid) {
    final canReview =
        b.status == BookingStatus.accepted &&
        b.cancelReason == null &&
        (b.isPast || b.departureStatus == DepartureStatus.confirmed);
    final reviewed = canReview
        ? (ref
                  .watch(
                    reviewExistsProvider(ReviewKey(b.rideId, uid, b.driverId)),
                  )
                  .dataOrNull ??
              false)
        : false;
    final hasContact =
        b.status == BookingStatus.accepted && b.cancelReason == null;
    final codeAvailable =
        hasContact && b.departureStatus != DepartureStatus.confirmed;
    final codeIsPrimary = codeAvailable && !b.isPast;
    final codeIsSecondary = codeAvailable && b.isPast;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        _RouteHeader(booking: b),
        const SizedBox(height: 14),
        _ActionPanel(
          booking: b,
          canReview: canReview,
          reviewed: reviewed,
          showCode: codeIsPrimary,
          onCode: () => context.push(Routes.departureCode(b.id)),
          onReview: () => context.push(
            Routes.review(
              rideId: b.rideId,
              targetId: b.driverId,
              targetName: b.driverName,
            ),
          ),
        ),
        if (hasContact) ...[
          const SizedBox(height: 14),
          ContactCard(bookingId: b.id, roleLabel: 'Conducteur'),
        ],
        const SizedBox(height: 14),
        SectionCard(
          title: 'Détails',
          child: Column(
            children: [
              InfoRow(
                icon: Icons.place_rounded,
                label: 'Point de rencontre',
                value: b.meetingPoint,
              ),
              InfoRow(
                icon: Icons.payments_rounded,
                label: 'Contribution (à régler au conducteur)',
                value: Fmt.tnd(b.priceTnd),
              ),
              InfoRow(
                icon: Icons.person_rounded,
                label: 'Conducteur',
                value: b.driverName,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _MoreActions(
          showCancel: b.canCancel,
          cancelLabel: b.status == BookingStatus.pending
              ? 'Retirer ma demande'
              : 'Annuler ma réservation',
          cancelling: _cancelling,
          onCancel: () => _cancel(b),
          showCode: codeIsSecondary,
          onCode: () => context.push(Routes.departureCode(b.id)),
          onProfile: () => context.push(Routes.driverProfile(b.driverId)),
          onRide: () => context.push(Routes.ride(b.rideId)),
          onReport: () => context.push(
            Routes.report(
              type: ReportTargetType.user,
              id: b.driverId,
              label: b.driverName,
            ),
          ),
        ),
        const SizedBox(height: 16),
        const TrustNotice(compact: true),
      ],
    );
  }
}

/// Rappel compact du trajet et du statut de la réservation.
class _RouteHeader extends StatelessWidget {
  const _RouteHeader({required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    '${b.fromCity} → ${b.toCity}',
                    style: t.titleLarge,
                  ),
                ),
                const SizedBox(width: 10),
                StatusChip.booking(b.status),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.schedule_rounded,
                  size: 16,
                  color: AppColors.mutedOf(context),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${Fmt.dateLong(b.departureAt)} · ${Fmt.time(b.departureAt)}',
                    style: t.bodySmall,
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

/// Zone d'action principale : une seule action mise en avant selon le statut.
class _ActionPanel extends StatelessWidget {
  const _ActionPanel({
    required this.booking,
    required this.canReview,
    required this.reviewed,
    required this.showCode,
    required this.onCode,
    required this.onReview,
  });

  final Booking booking;
  final bool canReview;
  final bool reviewed;
  final bool showCode;
  final VoidCallback onCode;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final style = _styleFor(context, booking);
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: style.tint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(style.icon, color: style.tone, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(style.title, style: t.titleMedium),
                      const SizedBox(height: 3),
                      Text(style.message, style: t.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            if (showCode) ...[
              const SizedBox(height: 14),
              PrimaryButton(
                label: 'Mon code de départ',
                icon: Icons.pin_rounded,
                onPressed: onCode,
              ),
            ],
            if (canReview && !reviewed) ...[
              const SizedBox(height: 14),
              PrimaryButton(
                label: 'Laisser un avis au conducteur',
                icon: Icons.star_outline_rounded,
                onPressed: onReview,
              ),
            ],
            if (canReview && reviewed) ...[
              const SizedBox(height: 12),
              const InlineMessage(
                type: InlineMessageType.success,
                icon: Icons.star_rounded,
                message:
                    'Merci ! Votre avis a déjà été enregistré pour ce trajet.',
              ),
            ],
          ],
        ),
      ),
    );
  }

  _PanelStyle _styleFor(BuildContext context, Booking b) {
    switch (b.status) {
      case BookingStatus.pending:
        return _PanelStyle(
          tone: AppColors.warningTextOf(context),
          tint: AppColors.warningBgOf(context),
          icon: Icons.hourglass_top_rounded,
          title: 'Demande envoyée',
          message:
              'En attente de la réponse du conducteur. Les coordonnées et le '
              'code de départ seront disponibles après acceptation.',
        );
      case BookingStatus.accepted:
        if (b.departureStatus == DepartureStatus.confirmed) {
          return _PanelStyle(
            tone: AppColors.successTextOf(context),
            tint: AppColors.successBgOf(context),
            icon: Icons.verified_rounded,
            title: 'Départ confirmé',
            message: b.departureConfirmedAt == null
                ? 'Le départ a bien été confirmé.'
                : 'Départ confirmé le ${Fmt.dateTime(b.departureConfirmedAt!)}.',
          );
        }
        if (b.isPast) {
          return _PanelStyle(
            tone: AppColors.neutralTextOf(context),
            tint: AppColors.neutralBgOf(context),
            icon: Icons.history_rounded,
            title: 'Trajet passé',
            message: 'Ce trajet est passé.',
          );
        }
        return _PanelStyle(
          tone: AppColors.successTextOf(context),
          tint: AppColors.successBgOf(context),
          icon: Icons.check_circle_rounded,
          title: 'Place confirmée',
          message:
              'Le conducteur a accepté votre demande. Présentez votre code au '
              'départ pour confirmer le trajet.',
        );
      case BookingStatus.rejected:
        return _PanelStyle(
          tone: AppColors.dangerTextOf(context),
          tint: AppColors.dangerBgOf(context),
          icon: Icons.cancel_rounded,
          title: 'Demande refusée',
          message:
              'Le conducteur n’a pas pu accepter votre demande. Cherchez un '
              'autre trajet.',
        );
      case BookingStatus.cancelled:
        return _PanelStyle(
          tone: AppColors.neutralTextOf(context),
          tint: AppColors.neutralBgOf(context),
          icon: Icons.do_not_disturb_on_rounded,
          title: 'Réservation annulée',
          message: b.cancelReason == 'ride_cancelled'
              ? 'Le conducteur a annulé ce trajet.'
              : b.cancelledBy == 'passenger'
              ? 'Vous avez annulé cette réservation.'
              : 'Cette réservation a été annulée.',
        );
    }
  }
}

class _PanelStyle {
  const _PanelStyle({
    required this.tone,
    required this.tint,
    required this.icon,
    required this.title,
    required this.message,
  });

  final Color tone;
  final Color tint;
  final IconData icon;
  final String title;
  final String message;
}

/// Actions secondaires regroupées, dont l'annulation (destructive).
class _MoreActions extends StatelessWidget {
  const _MoreActions({
    required this.showCancel,
    required this.cancelLabel,
    required this.cancelling,
    required this.onCancel,
    required this.showCode,
    required this.onCode,
    required this.onProfile,
    required this.onRide,
    required this.onReport,
  });

  final bool showCancel;
  final String cancelLabel;
  final bool cancelling;
  final VoidCallback onCancel;
  final bool showCode;
  final VoidCallback onCode;
  final VoidCallback onProfile;
  final VoidCallback onRide;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.mutedOf(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text(
              'Plus d’actions',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          _ActionTile(
            icon: Icons.person_outline_rounded,
            label: 'Voir le profil du conducteur',
            onTap: onProfile,
          ),
          const _ActionDivider(),
          _ActionTile(
            icon: Icons.directions_car_rounded,
            label: 'Voir l’annonce du trajet',
            onTap: onRide,
          ),
          const _ActionDivider(),
          _ActionTile(
            icon: Icons.flag_outlined,
            label: 'Signaler le conducteur',
            onTap: onReport,
            color: muted,
          ),
          if (showCode) ...[
            const _ActionDivider(),
            _ActionTile(
              icon: Icons.pin_rounded,
              label: 'Mon code de départ',
              onTap: onCode,
            ),
          ],
          if (showCancel) ...[
            const _ActionDivider(),
            _ActionTile(
              icon: Icons.close_rounded,
              label: cancelLabel,
              onTap: onCancel,
              color: AppColors.dangerTextOf(context),
              loading: cancelling,
            ),
          ],
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.loading = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final foreground = color ?? AppColors.textOf(context);
    final iconColor = color ?? AppColors.primaryInkOf(context);
    return InkWell(
      onTap: loading ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 20, color: iconColor),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: foreground,
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (loading)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: iconColor,
                ),
              )
            else
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AppColors.mutedOf(context),
              ),
          ],
        ),
      ),
    );
  }
}

class _ActionDivider extends StatelessWidget {
  const _ActionDivider();

  @override
  Widget build(BuildContext context) {
    return const Divider(height: 1, indent: 48, endIndent: 16);
  }
}
