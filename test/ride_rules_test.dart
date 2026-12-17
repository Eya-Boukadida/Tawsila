import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:tawsila/core/utils/formatters.dart';
import 'package:tawsila/features/bookings/domain/booking.dart';
import 'package:tawsila/features/rides/domain/ride.dart';
import 'package:tawsila/features/rides/domain/ride_draft.dart';

RideDraft draft({
  String? fromCity = 'Tunis',
  String? toCity = 'Sousse',
  String fromGov = 'tunis',
  String toGov = 'sousse',
  DateTime? at,
  int? seats = 3,
  double? price = 15,
  String meeting = 'Station Tunis Marine',
}) => RideDraft(
  fromGovernorate: fromGov,
  fromCity: fromCity,
  toGovernorate: toGov,
  toCity: toCity,
  departureAt: at ?? DateTime(2030, 1, 1, 8),
  seats: seats,
  priceTnd: price,
  meetingPoint: meeting,
);

void main() {
  final now = DateTime(2029, 12, 20, 10);

  setUpAll(() => initializeDateFormatting('fr'));

  group('Publication (F-07, RG-03, T-02)', () {
    test('trajet valide', () {
      expect(draft().validate(now: now), isEmpty);
    });

    test('date passée refusée', () {
      expect(
        draft(at: DateTime(2029, 12, 19)).validate(now: now),
        contains(contains('futur')),
      );
    });

    test('villes identiques refusées', () {
      expect(
        draft(toGov: 'tunis', toCity: 'Tunis').validate(now: now),
        contains(contains('identiques')),
      );
      // Même gouvernorat, villes différentes : autorisé.
      expect(
        draft(toGov: 'tunis', toCity: 'La Marsa').validate(now: now),
        isEmpty,
      );
    });

    test('zéro place et montant négatif refusés', () {
      expect(draft(seats: 0).validate(now: now), isNotEmpty);
      expect(draft(price: -1).validate(now: now), isNotEmpty);
    });

    test('champs obligatoires vides refusés', () {
      expect(
        draft(fromCity: null, meeting: '').validate(now: now).length,
        greaterThanOrEqualTo(2),
      );
    });

    test('places inférieures aux passagers acceptés refusées', () {
      expect(
        draft(seats: 2).validate(now: now, acceptedSeats: 3),
        isNotEmpty,
      );
    });
  });

  group('États d’un trajet (F-08)', () {
    Ride ride({String status = 'open', int available = 2, DateTime? at}) =>
        Ride.fromMap('r1', {
          'driverId': 'd',
          'fromGov': 'tunis',
          'fromCity': 'Tunis',
          'toGov': 'sousse',
          'toCity': 'Sousse',
          'departureAt': at ?? DateTime(2030),
          'seatsTotal': 3,
          'seatsAvailable': available,
          'priceTnd': 15,
          'status': status,
        });

    test('ouvert / complet / annulé / passé', () {
      expect(ride().displayStatus(now), RideDisplayStatus.open);
      expect(ride(available: 0).displayStatus(now), RideDisplayStatus.full);
      expect(
        ride(status: 'cancelled').displayStatus(now),
        RideDisplayStatus.cancelled,
      );
      expect(
        ride(at: DateTime(2029)).displayStatus(now),
        RideDisplayStatus.past,
      );
      expect(ride().seatsTaken, 1);
    });
  });

  group('Réservation', () {
    test('lecture des états (F-17)', () {
      for (final s in ['pending', 'accepted', 'rejected', 'cancelled']) {
        final b = Booking.fromMap('x', {'status': s});
        expect(b.status.name, s);
      }
      expect(Booking.fromMap('x', {}).status, BookingStatus.pending);
    });
  });

  group('Formatage', () {
    test('montants en TND', () {
      expect(Fmt.tnd(15), '15,00 TND');
      expect(Fmt.tnd(12.5), '12,50 TND');
    });

    test('téléphone', () {
      expect(Fmt.phone('+21622123456'), '+216 22 123 456');
    });

    test('jour relatif', () {
      final today = DateTime(2030, 5, 10, 9);
      expect(Fmt.relativeDay(DateTime(2030, 5, 10, 18), now: today),
          'Aujourd’hui');
      expect(Fmt.relativeDay(DateTime(2030, 5, 11, 7), now: today), 'Demain');
    });
  });
}
