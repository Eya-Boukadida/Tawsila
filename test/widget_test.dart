// Ce fichier existe aussi pour empêcher `flutter create` de générer le test
// « compteur » par défaut (qui ne compilerait pas avec Tawsila).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tawsila/core/theme/app_theme.dart';
import 'package:tawsila/core/utils/formatters.dart';
import 'package:tawsila/core/utils/photo_picker.dart';
import 'package:tawsila/core/widgets/common.dart';
import 'package:tawsila/core/widgets/location_picker.dart';
import 'package:tawsila/core/widgets/state_views.dart';
import 'package:tawsila/core/widgets/status_chip.dart';
import 'package:tawsila/features/admin/data/admin_repository.dart';
import 'package:tawsila/features/bookings/domain/booking.dart';
import 'package:tawsila/features/profile/domain/vehicle.dart';
import 'package:tawsila/features/reports/domain/report.dart';
import 'package:tawsila/features/reviews/domain/review.dart';
import 'package:tawsila/features/rides/domain/ride.dart';
import 'package:tawsila/features/rides/presentation/search_filters_sheet.dart';

Widget wrap(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('états de chargement, vide et erreur', (tester) async {
    await tester.pumpWidget(wrap(const LoadingView(message: 'Chargement')));
    expect(find.text('Chargement'), findsOneWidget);

    var retried = false;
    await tester.pumpWidget(
      wrap(
        EmptyView(
          icon: Icons.search_off_rounded,
          title: 'Aucun trajet trouvé',
          message: 'Essayez une autre date.',
          actionLabel: 'Réessayer',
          onAction: () => retried = true,
        ),
      ),
    );
    await tester.tap(find.text('Réessayer'));
    expect(retried, isTrue);

    await tester.pumpWidget(wrap(ErrorView(error: Exception('x'))));
    expect(find.textContaining('erreur inattendue'), findsOneWidget);
  });

  testWidgets('libellés des statuts en français (F-08, F-17)', (tester) async {
    for (final (s, label) in [
      (RideDisplayStatus.open, 'Ouvert'),
      (RideDisplayStatus.full, 'Complet'),
      (RideDisplayStatus.cancelled, 'Annulé'),
      (RideDisplayStatus.past, 'Passé'),
    ]) {
      await tester.pumpWidget(wrap(StatusChip.ride(s)));
      expect(find.text(label), findsOneWidget);
    }
    for (final (s, label) in [
      (BookingStatus.pending, 'En attente'),
      (BookingStatus.accepted, 'Acceptée'),
      (BookingStatus.rejected, 'Refusée'),
      (BookingStatus.cancelled, 'Annulée'),
    ]) {
      await tester.pumpWidget(wrap(StatusChip.booking(s)));
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('bouton principal : pas de double envoi pendant le chargement', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      wrap(PrimaryButton(label: 'Envoyer', loading: true, onPressed: () => taps++)),
    );
    await tester.tap(find.byType(FilledButton));
    expect(taps, 0);
  });

  testWidgets('sélection d’un lieu : gouvernorat puis ville', (tester) async {
    PlaceSelection? selected;
    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (context, setState) => PlaceField(
            label: 'Départ',
            icon: Icons.trip_origin_rounded,
            value: selected,
            onChanged: (p) => setState(() => selected = p),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Choisir une ville'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'sfax');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sfax').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sakiet Ezzit'));
    await tester.pumpAndSettle();
    expect(
      selected,
      const PlaceSelection(governorateId: 'sfax', city: 'Sakiet Ezzit'),
    );
    expect(find.text('Sakiet Ezzit'), findsOneWidget);
  });

  testWidgets('thème sombre et squelette de chargement', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: const Scaffold(
          body: LoadingView(message: 'Chargement', useSkeleton: true),
        ),
      ),
    );
    expect(find.byType(RideListSkeleton), findsOneWidget);
    expect(find.text('Chargement'), findsOneWidget);
  });

  test('masquage sécurisé de téléphone et filtres de recherche', () {
    expect(Fmt.maskedPhone('1234'), '•••');
    expect(Fmt.maskedPhone('+21622123456'), '+216 22 ••• •56');

    final rides = [
      Ride(
        id: '1',
        driverId: 'd1',
        driverName: 'Ali B.',
        fromGovernorate: 'tunis',
        fromCity: 'Tunis',
        toGovernorate: 'sousse',
        toCity: 'Sousse',
        departureAt: DateTime(2026, 6, 1, 8),
        seatsTotal: 3,
        seatsAvailable: 1,
        priceTnd: 20,
        meetingPoint: 'Bab Alioua',
        description: '',
        status: RideStatus.open,
      ),
      Ride(
        id: '2',
        driverId: 'd2',
        driverName: 'Sami M.',
        fromGovernorate: 'tunis',
        fromCity: 'Tunis',
        toGovernorate: 'sousse',
        toCity: 'Sousse',
        departureAt: DateTime(2026, 6, 1, 14),
        seatsTotal: 4,
        seatsAvailable: 3,
        priceTnd: 15,
        meetingPoint: 'Station Nord',
        description: '',
        status: RideStatus.open,
      ),
    ];

    const cheapestMorning = RideSearchFilter(
      sort: RideSortOption.cheapest,
      timeSlot: RideTimeSlot.morning,
    );
    expect(cheapestMorning.apply(rides).map((r) => r.id).toList(), ['1']);

    const under18 = RideSearchFilter(maxPriceTnd: 18, minSeats: 2);
    expect(under18.apply(rides).map((r) => r.id).toList(), ['2']);
  });

  test('comptage des signalements par utilisateur (directs + trajets)', () {
    final rides = [
      Ride(
        id: 'r1',
        driverId: 'driver_a',
        driverName: 'Ali B.',
        fromGovernorate: 'tunis',
        fromCity: 'Tunis',
        toGovernorate: 'sousse',
        toCity: 'Sousse',
        departureAt: DateTime(2026, 6, 1, 8),
        seatsTotal: 3,
        seatsAvailable: 2,
        priceTnd: 15,
        meetingPoint: 'Bab Alioua',
        description: '',
        status: RideStatus.open,
      ),
    ];
    final reports = [
      const Report(
        id: 'rep1',
        reporterId: 'p1',
        targetType: ReportTargetType.user,
        targetId: 'driver_a',
        targetLabel: 'Ali B.',
        category: 'behavior',
        description: 'Comportement signalé par le passager.',
        status: ReportStatus.open,
      ),
      const Report(
        id: 'rep2',
        reporterId: 'p2',
        targetType: ReportTargetType.ride,
        targetId: 'r1',
        targetLabel: 'Tunis → Sousse',
        category: 'safety',
        description: 'Conduite signalée sur ce trajet.',
        status: ReportStatus.open,
      ),
    ];

    final counts = countReportsByUser(reports, rides);
    expect(counts['driver_a'], 2);
  });

  test('véhicule, décodage photo base64 et résumé des avis', () {
    const vehicle = Vehicle(
      driverId: 'u1',
      make: 'Peugeot',
      model: '208',
      color: 'Blanc',
      year: 2022,
      seats: 4,
    );
    expect(vehicle.title, 'Peugeot 208');
    expect(vehicle.summary, 'Peugeot 208 · Blanc · 2022');

    expect(PhotoPicker.decodeDataUri(''), isNull);
    expect(PhotoPicker.decodeDataUri('https://example.com/a.jpg'), isNull);
    expect(
      PhotoPicker.decodeDataUri('data:image/jpeg;base64,/9j/'),
      isNotNull,
    );

    final summary = RatingSummary.from([
      const Review(
        id: '1',
        rideId: 'r1',
        authorId: 'a1',
        authorName: 'Sami T.',
        targetUserId: 'd1',
        rating: 5,
        comment: 'Ponctuel',
      ),
      const Review(
        id: '2',
        rideId: 'r2',
        authorId: 'a2',
        authorName: 'Meriem K.',
        targetUserId: 'd1',
        rating: 4,
        comment: 'Très bien',
      ),
    ]);
    expect(summary.count, 2);
    expect(summary.average, 4.5);
  });
}
