import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:tawsila/core/theme/app_theme.dart';
import 'package:tawsila/core/widgets/governorate_image.dart';
import 'package:tawsila/core/widgets/state_views.dart';
import 'package:tawsila/features/notifications/presentation/notifications_screen.dart';
import 'package:tawsila/features/profile/data/profile_repository.dart';
import 'package:tawsila/features/profile/domain/user_profile.dart';
import 'package:tawsila/features/rides/data/ride_repository.dart';
import 'package:tawsila/features/rides/domain/ride.dart';
import 'package:tawsila/features/rides/presentation/home_screen.dart';
import 'package:tawsila/features/rides/presentation/widgets/ride_card.dart';

const _profile = UserProfile(
  uid: 'u1',
  firstName: 'Dhikra',
  lastName: 'Ben Ali',
  governorate: 'tunis',
  city: 'Tunis',
  phone: '20000000',
  email: 'dhikra@example.tn',
);

Ride _ride({
  required String id,
  required String toCity,
  required int hour,
  required int minute,
  int seats = 3,
  double price = 12.5,
  String driver = 'Amine B.',
  String car = 'Peugeot 208',
  String status = 'open',
}) {
  final day = DateTime.now().add(const Duration(days: 1));
  return Ride(
    id: id,
    driverId: 'd-$id',
    driverName: driver,
    fromGovernorate: 'tunis',
    fromCity: 'Tunis',
    toGovernorate: toCity.toLowerCase(),
    toCity: toCity,
    departureAt: DateTime(day.year, day.month, day.day, hour, minute),
    seatsTotal: 4,
    seatsAvailable: seats,
    priceTnd: price,
    meetingPoint: 'Bab Saadoun',
    description: 'Trajet calme',
    status: status == 'full' ? RideStatus.full : RideStatus.open,
    vehicleLabel: car,
    vehicleColor: 'Gris',
  );
}

Widget _home({
  required Stream<List<Ride>> rides,
  int unread = 3,
  bool dark = false,
  double textScale = 1,
}) {
  return ProviderScope(
    overrides: [
      currentProfileProvider.overrideWith((ref) => Stream.value(_profile)),
      upcomingRidesProvider.overrideWith((ref) => rides),
      unreadNotificationsCountProvider.overrideWithValue(unread),
    ],
    child: MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(393, 825),
          textScaler: TextScaler.linear(textScale),
        ),
        child: const HomeScreen(),
      ),
    ),
  );
}

void main() {
  setUpAll(() => initializeDateFormatting('fr'));

  testWidgets(
    'accueil : hiérarchie, recherche compacte et trajets avant axes',
    (tester) async {
      await tester.pumpWidget(
        _home(
          rides: Stream.value([
            _ride(id: 'r1', toCity: 'Sousse', hour: 7, minute: 30),
            _ride(
              id: 'r2',
              toCity: 'Sfax',
              hour: 8,
              minute: 0,
              seats: 2,
              price: 18,
              driver: 'Sarra M.',
            ),
          ]),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Où allez-vous ?'), findsOneWidget);
      expect(find.text('Publier'), findsOneWidget);
      expect(find.text('Tunis'), findsWidgets);
      expect(find.text('Choisir une ville'), findsOneWidget);

      // La recherche n'affiche plus de vignettes de gouvernorat.
      expect(find.byType(RouteImages), findsNothing);

      final rideTop = tester.getTopLeft(find.byType(RideCard).first).dy;
      // Le premier trajet reste visible sans défilement important.
      expect(rideTop, lessThan(440));

      // Deux cibles de 48 dp dans le bandeau.
      expect(
        tester.getSize(find.byTooltip('Notifications')).height,
        greaterThanOrEqualTo(48),
      );

      // Les axes populaires viennent après les trajets.
      await tester.scrollUntilVisible(
        find.text('Axes populaires'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Axes populaires'), findsOneWidget);
      expect(find.byType(RouteImages), findsNothing);
    },
  );

  testWidgets('accueil : validation de la recherche conservée', (tester) async {
    await tester.pumpWidget(_home(rides: Stream.value(const [])));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Rechercher un trajet'));
    await tester.pumpAndSettle();

    expect(find.text('Choisissez un départ et une arrivée.'), findsOneWidget);
  });

  testWidgets('accueil : état vide', (tester) async {
    await tester.pumpWidget(_home(rides: Stream.value(const [])));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Aucun trajet publié pour le moment'),
      findsOneWidget,
    );
  });

  testWidgets('accueil : état d’erreur', (tester) async {
    await tester.pumpWidget(
      _home(rides: Stream.error(Exception('réseau indisponible'))),
    );
    await tester.pumpAndSettle();

    expect(find.byType(InlineMessage), findsOneWidget);
  });

  testWidgets('accueil : état de chargement', (tester) async {
    final never = Completer<List<Ride>>();
    await tester.pumpWidget(_home(rides: Stream.fromFuture(never.future)));
    await tester.pump();

    expect(find.byType(RideCardSkeleton), findsWidgets);
  });

  testWidgets('accueil : header et recherche stables à 200 % de texte', (
    tester,
  ) async {
    await tester.pumpWidget(_home(rides: Stream.value(const []), textScale: 2));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Où allez-vous ?'), findsOneWidget);
  });
}
