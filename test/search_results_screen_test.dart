import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:tawsila/core/theme/app_theme.dart';
import 'package:tawsila/core/widgets/governorate_image.dart';
import 'package:tawsila/core/widgets/state_views.dart';
import 'package:tawsila/features/profile/data/profile_repository.dart';
import 'package:tawsila/features/profile/data/vehicle_repository.dart';
import 'package:tawsila/features/profile/domain/user_profile.dart';
import 'package:tawsila/features/profile/domain/vehicle.dart';
import 'package:tawsila/features/reviews/data/review_repository.dart';
import 'package:tawsila/features/reviews/domain/review.dart';
import 'package:tawsila/features/rides/data/ride_repository.dart';
import 'package:tawsila/features/rides/domain/ride.dart';
import 'package:tawsila/features/rides/presentation/search_results_screen.dart';
import 'package:tawsila/features/rides/presentation/widgets/ride_card.dart';

const _driverId = 'd1';

const _publicProfile = PublicProfile(
  uid: _driverId,
  displayName: 'Amine B.',
  city: 'Tunis',
);

const _vehicle = Vehicle(
  driverId: _driverId,
  make: 'Peugeot',
  model: '208',
  color: 'Gris',
  year: 2021,
  seats: 4,
);

const _review = Review(
  id: 'rv1',
  rideId: 'r1',
  authorId: 'a1',
  authorName: 'Sarra',
  targetUserId: _driverId,
  rating: 5,
  comment: '',
);

final _search = RideSearch(
  fromGovernorate: 'tunis',
  toGovernorate: 'sousse',
  fromCity: 'Tunis',
  toCity: 'Sousse',
  date: DateTime(2026, 12, 13),
);

Ride _ride({
  required String id,
  required int hour,
  required int minute,
  required double price,
  int seats = 3,
}) {
  return Ride(
    id: id,
    driverId: _driverId,
    driverName: 'Amine B.',
    fromGovernorate: 'tunis',
    fromCity: 'Tunis',
    toGovernorate: 'sousse',
    toCity: 'Sousse',
    departureAt: DateTime(2026, 12, 13, hour, minute),
    seatsTotal: 4,
    seatsAvailable: seats,
    priceTnd: price,
    meetingPoint: 'Bab Saadoun',
    description: 'Trajet calme',
    status: RideStatus.open,
  );
}

List<Ride> _rides() => [
  _ride(id: 'r1', hour: 7, minute: 30, price: 25, seats: 3),
  _ride(id: 'r2', hour: 14, minute: 0, price: 12, seats: 2),
  _ride(id: 'r3', hour: 20, minute: 15, price: 18, seats: 1),
];

Widget _app({
  required Stream<List<Ride>> rides,
  bool dark = false,
  double textScale = 1,
  Size size = const Size(393, 825),
}) {
  return ProviderScope(
    overrides: [
      rideSearchProvider.overrideWith((ref, s) => rides),
      publicProfileProvider.overrideWith(
        (ref, arg) => Stream.value(_publicProfile),
      ),
      vehicleProvider.overrideWith((ref, arg) => Stream.value(_vehicle)),
      userReviewsProvider.overrideWith(
        (ref, arg) => Stream.value(const [_review]),
      ),
    ],
    child: MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(textScale),
        ),
        child: SearchResultsScreen(search: _search),
      ),
    ),
  );
}

Future<void> _openFilters(WidgetTester tester) async {
  await tester.tap(find.text('Filtres & tri'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('fr'));

  testWidgets('résultats : en-tête, compteur et accès unique aux filtres', (
    tester,
  ) async {
    await tester.pumpWidget(_app(rides: Stream.value(_rides())));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Tunis → Sousse'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('13 décembre 2026'), findsOneWidget);
    expect(find.text('3 trajets'), findsOneWidget);
    expect(find.text('Filtres & tri'), findsOneWidget);
    expect(find.byType(RideCard), findsNWidgets(3));

    // Bandeau de photos et chips de tri redondants supprimés.
    expect(find.byType(RouteImages), findsNothing);
    expect(find.byType(ChoiceChip), findsNothing);
  });

  testWidgets('résultats : le tri par prix reste disponible via la feuille', (
    tester,
  ) async {
    await tester.pumpWidget(_app(rides: Stream.value(_rides())));
    await tester.pumpAndSettle();

    // Ordre initial : départ le plus tôt (07:30, 14:00, 20:15).
    expect(
      tester.getTopLeft(find.text('25,00 TND')).dy,
      lessThan(tester.getTopLeft(find.text('12,00 TND')).dy),
    );

    await _openFilters(tester);
    expect(find.text('Filtrer et trier'), findsOneWidget);
    await tester.tap(find.text('Prix croissant'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appliquer les filtres'));
    await tester.pumpAndSettle();

    expect(find.text('Filtres (1)'), findsOneWidget);
    // Prix croissant : 12,00 puis 18,00 puis 25,00.
    final cheap = tester.getTopLeft(find.text('12,00 TND')).dy;
    final mid = tester.getTopLeft(find.text('18,00 TND')).dy;
    final high = tester.getTopLeft(find.text('25,00 TND')).dy;
    expect(cheap, lessThan(mid));
    expect(mid, lessThan(high));
  });

  testWidgets('résultats : filtre horaire et compteur « sur total »', (
    tester,
  ) async {
    await tester.pumpWidget(_app(rides: Stream.value(_rides())));
    await tester.pumpAndSettle();

    await _openFilters(tester);
    await tester.tap(find.text('Matin (05h-12h)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appliquer les filtres'));
    await tester.pumpAndSettle();

    expect(find.text('1 trajet sur 3'), findsOneWidget);
    expect(find.byType(RideCard), findsOneWidget);
  });

  testWidgets('résultats : filtres sans résultat puis réinitialisation', (
    tester,
  ) async {
    await tester.pumpWidget(_app(rides: Stream.value(_rides())));
    await tester.pumpAndSettle();

    await _openFilters(tester);
    await tester.tap(find.text('4+'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appliquer les filtres'));
    await tester.pumpAndSettle();

    expect(find.text('Aucun trajet'), findsOneWidget);
    expect(find.text('Aucun trajet trouvé'), findsOneWidget);
    expect(find.textContaining('filtres actifs'), findsOneWidget);

    await tester.tap(find.text('Réinitialiser les filtres'));
    await tester.pumpAndSettle();

    expect(find.byType(RideCard), findsNWidgets(3));
    expect(find.text('3 trajets'), findsOneWidget);
  });

  testWidgets('résultats : état de chargement', (tester) async {
    final pending = Completer<List<Ride>>();
    await tester.pumpWidget(_app(rides: Stream.fromFuture(pending.future)));
    await tester.pump();
    expect(find.byType(RideCardSkeleton), findsWidgets);
    expect(find.text('Recherche…'), findsOneWidget);
  });

  testWidgets('résultats : état d’erreur', (tester) async {
    await tester.pumpWidget(_app(rides: Stream.error(Exception('réseau'))));
    await tester.pumpAndSettle();
    expect(find.byType(ErrorView), findsOneWidget);
  });

  testWidgets('résultats : état vide sans date', (tester) async {
    await tester.pumpWidget(_app(rides: Stream.value(const [])));
    await tester.pumpAndSettle();
    expect(find.text('Aucun trajet trouvé'), findsOneWidget);
    expect(find.text('Voir toutes les dates'), findsOneWidget);
  });

  testWidgets('résultats : feuille de filtres stable à 200 % de texte', (
    tester,
  ) async {
    await tester.pumpWidget(_app(rides: Stream.value(_rides()), textScale: 2));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await _openFilters(tester);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Appliquer les filtres'));
    await tester.tap(find.text('Appliquer les filtres'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('résultats : mode sombre sans défaut', (tester) async {
    await tester.pumpWidget(_app(rides: Stream.value(_rides()), dark: true));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(RideCard), findsNWidgets(3));

    await _openFilters(tester);
    expect(find.text('Filtrer et trier'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('résultats : petit écran 320 dp', (tester) async {
    await tester.pumpWidget(
      _app(rides: Stream.value(_rides()), size: const Size(320, 640)),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(RideCard), findsWidgets);
  });
}
