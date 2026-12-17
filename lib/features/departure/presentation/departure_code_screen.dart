import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/governorates.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/async_value_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/data/auth_repository.dart';
import '../../bookings/data/booking_repository.dart';
import '../../bookings/domain/booking.dart';

/// Écran 12 (côté passager) — Carte d'embarquement & code OTP de confirmation.
class DepartureCodeScreen extends ConsumerStatefulWidget {
  const DepartureCodeScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<DepartureCodeScreen> createState() =>
      _DepartureCodeScreenState();
}

class _DepartureCodeScreenState extends ConsumerState<DepartureCodeScreen> {
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  String _remaining(DateTime expires) {
    final d = expires.difference(DateTime.now());
    if (d.isNegative) return 'expiré';
    if (d.inDays >= 1) return 'valable encore ${d.inDays} j ${d.inHours % 24} h';
    if (d.inHours >= 1) {
      return 'valable encore ${d.inHours} h ${d.inMinutes % 60} min';
    }
    return 'valable encore ${d.inMinutes} min';
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(currentUidProvider);
    final bookingAsync = ref.watch(bookingProvider(widget.bookingId));
    return Scaffold(
      appBar: AppBar(title: const Text('Code de départ')),
      body: bookingAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e),
        data: (b) {
          if (b == null || b.passengerId != uid) {
            return const EmptyView(
              icon: Icons.lock_rounded,
              title: 'Accès refusé',
              message: 'Ce code est réservé au passager de la réservation.',
            );
          }
          if (b.status != BookingStatus.accepted) {
            return const EmptyView(
              icon: Icons.hourglass_top_rounded,
              title: 'Aucun code disponible',
              message:
                  'Le code de départ n’est disponible que pour une réservation '
                  'acceptée.',
            );
          }
          return _content(b);
        },
      ),
    );
  }

  Widget _content(Booking b) {
    final codeAsync = ref.watch(departureCodeProvider(b.id));
    final code = codeAsync.dataOrNull;

    Widget status;
    switch (b.departureStatus) {
      case DepartureStatus.confirmed:
        status = const InlineMessage(
          type: InlineMessageType.success,
          icon: Icons.verified_rounded,
          message: 'Départ confirmé par le conducteur. Bon voyage !',
        );
      case DepartureStatus.locked:
        status = const InlineMessage(
          message:
              'Trop de tentatives erronées : ce code est bloqué. Contactez le '
              'conducteur ou signalez un problème.',
        );
      case DepartureStatus.cancelled:
        status = const InlineMessage(
          message: 'La réservation a été annulée : ce code n’est plus valable.',
        );
      case DepartureStatus.active:
      case DepartureStatus.none:
        status = (code?.expired ?? b.codeExpired)
            ? const InlineMessage(
                message: 'Ce code a expiré et ne peut plus être validé.',
              )
            : const InlineMessage(
                type: InlineMessageType.info,
                message:
                    'Au point de rencontre, communiquez ce code au conducteur. '
                    'Il le saisit dans son application pour confirmer votre '
                    'départ. Ne le partagez avec personne d’autre.',
              );
    }

    final usable =
        b.departureStatus == DepartureStatus.active &&
        code != null &&
        !code.expired;
    final digits = (code?.code ?? '').split('');

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Container(
            decoration: BoxDecoration(
              gradient: usable ? AppColors.heroGradient : null,
              color: usable ? null : AppColors.surfaceSubtleOf(context),
              border: usable
                  ? null
                  : Border.all(color: AppColors.borderOf(context)),
            ),
            child: Stack(
              children: [
                if (usable)
                  Positioned.fill(
                    child: Opacity(
                      opacity: 0.14,
                      child: Image.asset(
                        governorateImage(b.toGovernorate),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 28,
                    horizontal: 18,
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: usable
                              ? Colors.white.withValues(alpha: 0.16)
                              : AppColors.borderOf(context),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'CARTE D’EMBARQUEMENT',
                          style: TextStyle(
                            color: usable
                                ? Colors.white
                                : AppColors.mutedOf(context),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '${b.fromCity} → ${b.toCity}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: usable
                              ? Colors.white
                              : AppColors.textOf(context),
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${Fmt.dateLong(b.departureAt)} · ${Fmt.time(b.departureAt)}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: usable
                              ? Colors.white70
                              : AppColors.mutedOf(context),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (codeAsync.isLoading && code == null)
                        const CircularProgressIndicator(color: Colors.white)
                      else if (code == null)
                        Text(
                          codeAsync.hasError
                              ? 'Code indisponible (connexion ?)'
                              : 'Code en cours de génération…',
                          style: TextStyle(color: AppColors.mutedOf(context)),
                        )
                      else
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (final ch in digits)
                              Container(
                                width: 54,
                                height: 66,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: usable
                                      ? Colors.white
                                      : AppColors.surfaceOf(context),
                                  borderRadius: BorderRadius.circular(16),
                                  border: usable
                                      ? null
                                      : Border.all(
                                          color: AppColors.borderOf(context),
                                        ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  ch,
                                  style: TextStyle(
                                    fontSize: 30,
                                    fontWeight: FontWeight.w800,
                                    color: usable
                                        ? AppColors.primaryDeep
                                        : AppColors.mutedOf(context),
                                    decoration: usable
                                        ? null
                                        : TextDecoration.lineThrough,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      if (code != null) ...[
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: usable
                                ? Colors.white.withValues(alpha: 0.16)
                                : AppColors.surfaceOf(context),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            usable
                                ? '${_remaining(code.expiresAt)} · usage unique'
                                : 'Expire le ${Fmt.dateTime(code.expiresAt)}',
                            style: TextStyle(
                              color: usable
                                  ? Colors.white
                                  : AppColors.mutedOf(context),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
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
        ),
        const SizedBox(height: 18),
        status,
        const SizedBox(height: 14),
        const TrustNotice(compact: true),
      ],
    );
  }
}
