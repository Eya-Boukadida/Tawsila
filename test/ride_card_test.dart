import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:tawsila/core/theme/app_theme.dart';
import 'package:tawsila/core/widgets/governorate_image.dart';
import 'package:tawsila/core/widgets/status_chip.dart';
import 'package:tawsila/features/profile/data/profile_repository.dart';
import 'package:tawsila/features/profile/data/vehicle_repository.dart';
import 'package:tawsila/features/profile/domain/user_profile.dart';
import 'package:tawsila/features/profile/domain/vehicle.dart';
import 'package:tawsila/features/reviews/data/review_repository.dart';
import 'package:tawsila/features/reviews/domain/review.dart';
import 'package:tawsila/features/rides/domain/ride.dart';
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

final _reviews = [
  const Review(
    id: 'rv1',
    rideId: 'r1',
    authorId: 'a1',
    authorName: 'Sarra',
    targetUserId: _driverId,
    rating: 5,
    comment: '',
  ),
  const Review(
    id: 'rv2',
    rideId: 'r2',
    authorId: 'a2',
    authorName: 'Youssef',
    targetUserId: _driverId,
    rating: 4,
    comment: '',
  ),
];

Ride _ride({
  String id = 'r1',
  int seats = 3,
  double price = 12.5,
  RideStatus status = RideStatus.open,
}) {
  final day = DateTime.now().add(const Duration(days: 1));
  return Ride(
    id: id,
    driverId: _driverId,
    driverName: 'Amine B.',
    fromGovernorate: 'tunis',
    fromCity: 'Tunis',
    toGovernorate: 'sousse',
    toCity: 'Sousse',
    departureAt: DateTime(day.year, day.month, day.day, 7, 30),
    seatsTotal: 4,
    seatsAvailable: seats,
    priceTnd: price,
    meetingPoint: 'Bab Saadoun',
    description: 'Trajet calme',
    status: status,
    vehicleLabel: 'Peugeot 208',
    vehicleColor: 'Gris',
  );
}

Widget _card(
  Ride ride, {
  bool showStatus = false,
  Widget? footer,
  bool dark = false,
  double textScale = 1,
  VoidCallback? onTap,
}) {
  return ProviderScope(
    overrides: [
      publicProfileProvider.overrideWith(
        (ref, arg) => Stream.value(_publicProfile),
      ),
      vehicleProvider.overrideWith((ref, arg) => Stream.value(_vehicle)),
      userReviewsProvider.overrideWith((ref, arg) => Stream.value(_reviews)),
    ],
    child: MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(
            size: const Size(393, 825),
            textScaler: TextScaler.linear(textScale),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: RideCard(
              ride: ride,
              showStatus: showStatus,
              footer: footer,
              onTap: onTap ?? () {},
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() => initializeDateFormatting('fr'));

  testWidgets('carte de trajet : conducteur, véhicule, prix et places', (
    tester,
  ) async {
    await tester.pumpWidget(_card(_ride()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Amine B.'), findsWidgets);
    expect(find.text('Peugeot 208'), findsOneWidget);
    expect(find.text('12,50 TND'), findsOneWidget);
    expect(find.text('3 places'), findsOneWidget);
    expect(find.text('07:30'), findsOneWidget);
    expect(find.textContaining('Tunis'), findsWidgets);
    expect(find.textContaining('Sousse'), findsWidgets);
    expect(find.textContaining('4,5'), findsOneWidget);

    // Carte compacte : environ 150 dp, vignette 82 dp.
    final cardHeight = tester.getSize(find.byType(RideCard)).height;
    expect(cardHeight, inInclusiveRange(140, 200));
    expect(tester.getSize(find.byType(GovernorateImage).first).height, 82);
  });

  testWidgets('carte complète sans gestion affiche « Complet »', (
    tester,
  ) async {
    await tester.pumpWidget(_card(_ride(seats: 0, status: RideStatus.full)));
    await tester.pumpAndSettle();

    expect(find.text('Complet'), findsOneWidget);
    expect(find.byType(StatusChip), findsNothing);
  });

  testWidgets('mode gestion affiche la pastille de statut', (tester) async {
    await tester.pumpWidget(
      _card(_ride(seats: 0, status: RideStatus.full), showStatus: true),
    );
    await tester.pumpAndSettle();

    expect(find.byType(StatusChip), findsOneWidget);
    expect(find.text('Complet'), findsOneWidget);
  });

  testWidgets('carte annulée affiche son statut', (tester) async {
    await tester.pumpWidget(
      _card(_ride(status: RideStatus.cancelled), showStatus: true),
    );
    await tester.pumpAndSettle();

    expect(find.text('Annulé'), findsOneWidget);
  });

  testWidgets('footer conservé', (tester) async {
    await tester.pumpWidget(
      _card(_ride(), footer: const Text('Résumé des demandes')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Résumé des demandes'), findsOneWidget);
  });

  testWidgets('le tap déclenche la navigation', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(_card(_ride(), onTap: () => tapped++));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(RideCard));
    await tester.pumpAndSettle();
    expect(tapped, 1);
  });

  testWidgets('carte stable à 200 % de texte', (tester) async {
    await tester.pumpWidget(
      _card(
        _ride(price: 123.45),
        showStatus: true,
        textScale: 2,
        footer: const Text('Résumé des demandes'),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('123,45 TND'), findsOneWidget);
  });

  testWidgets('carte en mode sombre sans défaut', (tester) async {
    await tester.pumpWidget(_card(_ride(), dark: true));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('12,50 TND'), findsOneWidget);
  });
}
