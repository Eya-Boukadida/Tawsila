import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:tawsila/core/theme/app_theme.dart';
import 'package:tawsila/core/widgets/state_views.dart';
import 'package:tawsila/features/auth/data/auth_repository.dart';
import 'package:tawsila/features/bookings/data/booking_repository.dart';
import 'package:tawsila/features/bookings/domain/booking.dart';
import 'package:tawsila/features/bookings/presentation/booking_details_screen.dart';
import 'package:tawsila/features/bookings/presentation/widgets/contact_card.dart';
import 'package:tawsila/features/reviews/data/review_repository.dart';

const _uid = 'p1';
const _driverId = 'd1';

final _now = DateTime.now();
final _future = DateTime(
  _now.year,
  _now.month,
  _now.day,
  7,
  30,
).add(const Duration(days: 3));
final _past = DateTime(
  _now.year,
  _now.month,
  _now.day,
  7,
  30,
).subtract(const Duration(days: 3));

Booking _booking({
  BookingStatus status = BookingStatus.pending,
  DateTime? departureAt,
  DepartureStatus departureStatus = DepartureStatus.none,
  DateTime? confirmedAt,
  String? cancelledBy,
  String? cancelReason,
  String passengerId = _uid,
}) {
  return Booking(
    id: 'b1',
    rideId: 'r1',
    passengerId: passengerId,
    driverId: _driverId,
    passengerName: 'Sarra M.',
    driverName: 'Amine B.',
    status: status,
    fromGovernorate: 'tunis',
    fromCity: 'Tunis',
    toGovernorate: 'sousse',
    toCity: 'Sousse',
    departureAt: departureAt ?? _future,
    priceTnd: 25,
    meetingPoint: 'Bab Saadoun',
    departureStatus: departureStatus,
    departureConfirmedAt: confirmedAt,
    cancelledBy: cancelledBy,
    cancelReason: cancelReason,
  );
}

Widget _app({
  required Stream<Booking?> booking,
  bool dark = false,
  double textScale = 1,
  bool reviewed = false,
}) {
  return ProviderScope(
    overrides: [
      currentUidProvider.overrideWithValue(_uid),
      bookingProvider.overrideWith((ref, id) => booking),
      reviewExistsProvider.overrideWith((ref, key) => Stream.value(reviewed)),
    ],
    child: MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(393, 852),
          textScaler: TextScaler.linear(textScale),
        ),
        child: const BookingDetailsScreen(bookingId: 'b1'),
      ),
    ),
  );
}

void _useScreen(WidgetTester tester, {Size size = const Size(393, 852)}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    220,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('fr'));

  testWidgets(
    'en attente : action informative, retrait disponible, pas de code',
    (tester) async {
      _useScreen(tester);
      await tester.pumpWidget(_app(booking: Stream.value(_booking())));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Tunis → Sousse'), findsOneWidget);
      expect(find.text('En attente'), findsOneWidget);
      expect(find.text('Demande envoyée'), findsOneWidget);
      expect(find.textContaining('après acceptation'), findsOneWidget);
      expect(find.text('Retirer ma demande'), findsOneWidget);
      expect(find.text('Mon code de départ'), findsNothing);
      expect(find.text('Laisser un avis au conducteur'), findsNothing);
      expect(find.byType(ContactCard), findsNothing);
      expect(find.text('Plus d’actions'), findsOneWidget);
      expect(find.text('Voir le profil du conducteur'), findsOneWidget);
      expect(find.text('Voir l’annonce du trajet'), findsOneWidget);
      expect(find.text('Signaler le conducteur'), findsOneWidget);
    },
  );

  testWidgets('acceptée à venir : le code devient l’action principale', (
    tester,
  ) async {
    _useScreen(tester);
    await tester.pumpWidget(
      _app(booking: Stream.value(_booking(status: BookingStatus.accepted))),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Acceptée'), findsOneWidget);
    expect(find.text('Place confirmée'), findsOneWidget);
    expect(find.text('Mon code de départ'), findsOneWidget);
    expect(find.text('Annuler ma réservation'), findsOneWidget);
    expect(find.text('Laisser un avis au conducteur'), findsNothing);
    expect(find.byType(ContactCard), findsOneWidget);
    expect(find.text('Point de rencontre'), findsOneWidget);
    expect(find.text('Bab Saadoun'), findsOneWidget);
    expect(find.text('Contribution (à régler au conducteur)'), findsOneWidget);
    expect(find.text('25,00 TND'), findsOneWidget);
    expect(find.text('Conducteur'), findsOneWidget);
  });

  testWidgets('annulation : confirmation demandée avant l’action', (
    tester,
  ) async {
    _useScreen(tester);
    await tester.pumpWidget(_app(booking: Stream.value(_booking())));
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.text('Retirer ma demande'));
    await tester.tap(find.text('Retirer ma demande'));
    await tester.pumpAndSettle();

    expect(find.text('Annuler la réservation ?'), findsOneWidget);
    expect(find.textContaining('Votre demande sera retirée'), findsOneWidget);

    await tester.tap(find.text('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('Annuler la réservation ?'), findsNothing);
  });

  testWidgets('départ confirmé : plus de code ni d’annulation, avis proposé', (
    tester,
  ) async {
    _useScreen(tester);
    await tester.pumpWidget(
      _app(
        booking: Stream.value(
          _booking(
            status: BookingStatus.accepted,
            departureStatus: DepartureStatus.confirmed,
            confirmedAt: _future.subtract(const Duration(hours: 1)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Acceptée'), findsOneWidget);
    expect(find.text('Départ confirmé'), findsOneWidget);
    expect(find.textContaining('Départ confirmé le'), findsOneWidget);
    expect(find.text('Mon code de départ'), findsNothing);
    expect(find.text('Annuler ma réservation'), findsNothing);
    expect(find.text('Laisser un avis au conducteur'), findsOneWidget);
    expect(find.byType(ContactCard), findsOneWidget);
  });

  testWidgets(
    'trajet passé : l’avis est mis en avant, le code reste accessible',
    (tester) async {
      _useScreen(tester);
      await tester.pumpWidget(
        _app(
          booking: Stream.value(
            _booking(status: BookingStatus.accepted, departureAt: _past),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Trajet passé'), findsOneWidget);
      expect(find.text('Laisser un avis au conducteur'), findsOneWidget);
      expect(find.text('Mon code de départ'), findsOneWidget);
      expect(find.text('Annuler ma réservation'), findsNothing);
      expect(find.byType(ContactCard), findsOneWidget);
    },
  );

  testWidgets('avis déjà envoyé : remerciement, aucun doublon', (tester) async {
    _useScreen(tester);
    await tester.pumpWidget(
      _app(
        booking: Stream.value(
          _booking(status: BookingStatus.accepted, departureAt: _past),
        ),
        reviewed: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Laisser un avis au conducteur'), findsNothing);
    expect(
      find.text('Merci ! Votre avis a déjà été enregistré pour ce trajet.'),
      findsOneWidget,
    );
  });

  testWidgets('refusée : aucune action de réservation', (tester) async {
    _useScreen(tester);
    await tester.pumpWidget(
      _app(booking: Stream.value(_booking(status: BookingStatus.rejected))),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Refusée'), findsOneWidget);
    expect(find.text('Demande refusée'), findsOneWidget);
    expect(find.text('Mon code de départ'), findsNothing);
    expect(find.text('Laisser un avis au conducteur'), findsNothing);
    expect(find.text('Retirer ma demande'), findsNothing);
    expect(find.text('Annuler ma réservation'), findsNothing);
    expect(find.byType(ContactCard), findsNothing);
    expect(find.text('Voir le profil du conducteur'), findsOneWidget);
  });

  testWidgets('annulée par le conducteur : motif visible, aucune action', (
    tester,
  ) async {
    _useScreen(tester);
    await tester.pumpWidget(
      _app(
        booking: Stream.value(
          _booking(
            status: BookingStatus.cancelled,
            cancelledBy: 'driver',
            cancelReason: 'ride_cancelled',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Annulée'), findsOneWidget);
    expect(find.text('Réservation annulée'), findsOneWidget);
    expect(find.text('Le conducteur a annulé ce trajet.'), findsOneWidget);
    expect(find.text('Mon code de départ'), findsNothing);
    expect(find.text('Laisser un avis au conducteur'), findsNothing);
    expect(find.text('Retirer ma demande'), findsNothing);
    expect(find.text('Annuler ma réservation'), findsNothing);
  });

  testWidgets('état de chargement', (tester) async {
    _useScreen(tester);
    final pending = Completer<Booking?>();
    await tester.pumpWidget(_app(booking: Stream.fromFuture(pending.future)));
    await tester.pump();

    expect(find.byType(LoadingView), findsOneWidget);
  });

  testWidgets('état d’erreur', (tester) async {
    _useScreen(tester);
    await tester.pumpWidget(_app(booking: Stream.error(Exception('réseau'))));
    await tester.pumpAndSettle();

    expect(find.byType(ErrorView), findsOneWidget);
  });

  testWidgets('réservation absente : état vide', (tester) async {
    _useScreen(tester);
    await tester.pumpWidget(_app(booking: Stream.value(null)));
    await tester.pumpAndSettle();

    expect(find.text('Réservation introuvable'), findsOneWidget);
  });

  testWidgets('réservation d’un autre passager : introuvable', (tester) async {
    _useScreen(tester);
    await tester.pumpWidget(
      _app(booking: Stream.value(_booking(passengerId: 'autre'))),
    );
    await tester.pumpAndSettle();

    expect(find.text('Réservation introuvable'), findsOneWidget);
  });

  testWidgets('200 % de texte : aucun débordement', (tester) async {
    _useScreen(tester);
    await tester.pumpWidget(
      _app(
        booking: Stream.value(_booking(status: BookingStatus.accepted)),
        textScale: 2,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await _scrollTo(tester, find.text('Signaler le conducteur'));
    expect(tester.takeException(), isNull);

    await _scrollTo(tester, find.text('Annuler ma réservation'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('mode sombre : lisible sans défaut', (tester) async {
    _useScreen(tester);
    await tester.pumpWidget(
      _app(
        booking: Stream.value(_booking(status: BookingStatus.accepted)),
        dark: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Place confirmée'), findsOneWidget);
    expect(find.text('Mon code de départ'), findsOneWidget);
    expect(find.byType(ContactCard), findsOneWidget);
  });

  testWidgets('petit écran 320 dp : aucun débordement', (tester) async {
    _useScreen(tester, size: const Size(320, 640));
    await tester.pumpWidget(
      _app(booking: Stream.value(_booking(status: BookingStatus.accepted))),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await _scrollTo(tester, find.text('Signaler le conducteur'));
    expect(tester.takeException(), isNull);
  });
}
