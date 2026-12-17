import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/utils/firestore_parsing.dart';
import '../../../core/utils/formatters.dart';
import '../../auth/data/auth_repository.dart';
import '../../profile/domain/user_profile.dart';
import '../domain/ride.dart';
import '../domain/ride_draft.dart';

/// Critères de recherche (F-11).
class RideSearch {
  const RideSearch({
    required this.fromGovernorate,
    required this.toGovernorate,
    this.fromCity,
    this.toCity,
    this.date,
  });

  final String fromGovernorate;
  final String toGovernorate;
  final String? fromCity;
  final String? toCity;
  final DateTime? date;

  Map<String, String> toQuery() => {
    'from': fromGovernorate,
    'to': toGovernorate,
    'fromCity': ?fromCity,
    'toCity': ?toCity,
    if (date != null) 'date': Fmt.dateKey(date!),
  };

  static RideSearch? fromQuery(Map<String, String> q) {
    final from = q['from'];
    final to = q['to'];
    if (from == null || to == null) return null;
    final date = q['date'] == null ? null : DateTime.tryParse(q['date']!);
    return RideSearch(
      fromGovernorate: from,
      toGovernorate: to,
      fromCity: q['fromCity'],
      toCity: q['toCity'],
      date: date,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RideSearch &&
      other.fromGovernorate == fromGovernorate &&
      other.toGovernorate == toGovernorate &&
      other.fromCity == fromCity &&
      other.toCity == toCity &&
      (other.date == null ? null : Fmt.dateKey(other.date!)) ==
          (date == null ? null : Fmt.dateKey(date!));

  @override
  int get hashCode => Object.hash(
    fromGovernorate,
    toGovernorate,
    fromCity,
    toCity,
    date == null ? null : Fmt.dateKey(date!),
  );
}

/// Dépôt des trajets (100 % Firestore + Transactions pour forfait Spark gratuit).
class RideRepository {
  RideRepository(this._db, this._auth);

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  static const Duration _timeout = Duration(seconds: 25);

  CollectionReference<Map<String, dynamic>> get _rides =>
      _db.collection('rides');

  CollectionReference<Map<String, dynamic>> get _bookings =>
      _db.collection('bookings');

  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw const AppException('Votre session a expiré. Reconnectez-vous.');
    }
    return uid;
  }

  /// Recherche (F-11, F-12) : trajets ouverts, à venir, avec places.
  Stream<List<Ride>> search(RideSearch s) {
    Query<Map<String, dynamic>> q = _rides
        .where('fromGov', isEqualTo: s.fromGovernorate)
        .where('toGov', isEqualTo: s.toGovernorate)
        .where('status', isEqualTo: 'open');
    if (s.date != null) {
      q = q.where('dateKey', isEqualTo: Fmt.dateKey(s.date!));
    } else {
      q = q.where(
        'departureAt',
        isGreaterThanOrEqualTo: Timestamp.fromDate(DateTime.now()),
      );
    }
    return q.orderBy('departureAt').limit(100).snapshots().map((snap) {
      final now = DateTime.now();
      return snap.docs
          .map(Ride.fromDoc)
          .where((r) => r.departureAt.isAfter(now) && r.seatsAvailable > 0)
          .where((r) => s.fromCity == null || r.fromCity == s.fromCity)
          .where((r) => s.toCity == null || r.toCity == s.toCity)
          .toList();
    });
  }

  /// Prochains trajets ouverts (vitrine de l'accueil).
  Stream<List<Ride>> upcoming({int limit = 10}) => _rides
      .where('status', isEqualTo: 'open')
      .where(
        'departureAt',
        isGreaterThanOrEqualTo: Timestamp.fromDate(DateTime.now()),
      )
      .orderBy('departureAt')
      .limit(limit)
      .snapshots()
      .map((s) => s.docs.map(Ride.fromDoc).toList());

  Stream<Ride?> watch(String id) => _rides
      .doc(id)
      .snapshots()
      .map((s) => s.exists ? Ride.fromDoc(s) : null);

  Stream<List<Ride>> watchByDriver(String driverId) => _rides
      .where('driverId', isEqualTo: driverId)
      .orderBy('departureAt', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => s.docs.map(Ride.fromDoc).toList());

  /// Identifiant généré côté client pour rendre la publication idempotente.
  String newRideId() => _rides.doc().id;

  Future<String> _requireActiveMemberUid() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AppException('Votre session a expiré. Reconnectez-vous.');
    }
    final token = await user.getIdTokenResult();
    if (token.claims?['admin'] == true) {
      throw const AppException(
        'Un compte administrateur ne peut pas publier ni modifier de trajet.',
      );
    }
    return user.uid;
  }

  /// Publication d'un trajet (F-06, F-07) directement via transaction Firestore.
  Future<void> create(String rideId, RideDraft draft) async {
    final uid = await _requireActiveMemberUid();
    final errors = draft.validate();
    if (errors.isNotEmpty) throw AppException(errors.first);

    final dep = draft.departureAt!;
    final price = ((draft.priceTnd ?? 0) * 100).round() / 100.0;
    final seats = draft.seats!;
    final rideRef = _rides.doc(rideId);
    final userRef = _db.collection('users').doc(uid);
    final vehicleRef = _db.collection('vehicles').doc(uid);

    try {
      await _db
          .runTransaction((tx) async {
            final userSnap = await tx.get(userRef);
            final vehicleSnap = await tx.get(vehicleRef);
            final existingSnap = await tx.get(rideRef);

            final userData = userSnap.data();
            final firstName = readString(userData?['firstName']);
            final lastName = readString(userData?['lastName']);
            final phone = readString(userData?['phone']);
            final driverPhoto = readString(userData?['photoData']);
            if (userData == null || firstName.isEmpty || phone.isEmpty) {
              throw const AppException(
                'Complétez votre profil (prénom, nom, ville, téléphone) avant '
                'de continuer.',
              );
            }

            if (existingSnap.exists) {
              if (existingSnap.data()?['driverId'] == uid) return;
              throw const AppException('Identifiant de trajet déjà utilisé.');
            }

            final v = vehicleSnap.data();
            final vehicleLabel = v == null
                ? ''
                : '${readString(v['make'])} ${readString(v['model'])}'.trim();
            final vehicleColor = v == null ? '' : readString(v['color']);

            final now = FieldValue.serverTimestamp();
            tx.set(rideRef, {
              'driverId': uid,
              'driverName': UserProfile.publicNameFrom(firstName, lastName),
              'fromGov': draft.fromGovernorate,
              'fromCity': draft.fromCity,
              'toGov': draft.toGovernorate,
              'toCity': draft.toCity,
              'departureAt': Timestamp.fromDate(dep),
              'dateKey': Fmt.dateKey(dep),
              'seatsTotal': seats,
              'seatsAvailable': seats,
              'priceTnd': price,
              'meetingPoint': draft.meetingPoint.trim(),
              'description': draft.description.trim(),
              'status': 'open',
              if (driverPhoto.isNotEmpty) 'driverPhoto': driverPhoto,
              if (vehicleLabel.isNotEmpty) 'vehicleLabel': vehicleLabel,
              if (vehicleColor.isNotEmpty) 'vehicleColor': vehicleColor,
              'createdAt': now,
              'updatedAt': now,
            });
            tx.set(_db.collection('audit_logs').doc(), {
              'action': 'ride.create',
              'actorId': uid,
              'rideId': rideId,
              'at': now,
            });
          })
          .timeout(_timeout);
    } catch (e) {
      throw AppException.from(e);
    }
  }

  /// Modification par le conducteur propriétaire uniquement (F-09).
  Future<void> update(String rideId, RideDraft draft) async {
    final uid = _requireUid();
    final errors = draft.validate();
    if (errors.isNotEmpty) throw AppException(errors.first);

    final dep = draft.departureAt!;
    final price = ((draft.priceTnd ?? 0) * 100).round() / 100.0;
    final seats = draft.seats!;
    final rideRef = _rides.doc(rideId);

    try {
      final bookingQuery = await _bookings
          .where('rideId', isEqualTo: rideId)
          .where('driverId', isEqualTo: uid)
          .get()
          .timeout(_timeout);

      await _db
          .runTransaction((tx) async {
            final rideSnap = await tx.get(rideRef);
            final bookingSnaps = <DocumentSnapshot<Map<String, dynamic>>>[];
            for (final b in bookingQuery.docs) {
              bookingSnaps.add(await tx.get(b.reference));
            }

            final rideData = rideSnap.data();
            if (!rideSnap.exists || rideData == null) {
              throw const AppException('Trajet introuvable.');
            }
            if (rideData['driverId'] != uid) {
              throw const AppException(
                'Seul le conducteur peut modifier ce trajet.',
              );
            }
            if (rideData['status'] == 'cancelled') {
              throw const AppException('Ce trajet est annulé.');
            }
            final currentDep = readDate(rideData['departureAt']);
            if (currentDep != null && !currentDep.isAfter(DateTime.now())) {
              throw const AppException('Ce trajet est déjà passé.');
            }

            final taken =
                readInt(rideData['seatsTotal']) -
                readInt(rideData['seatsAvailable']);
            if (taken > 0) {
              final changed =
                  draft.fromGovernorate != rideData['fromGov'] ||
                  draft.fromCity != rideData['fromCity'] ||
                  draft.toGovernorate != rideData['toGov'] ||
                  draft.toCity != rideData['toCity'] ||
                  dep.millisecondsSinceEpoch !=
                      currentDep?.millisecondsSinceEpoch ||
                  price != readDouble(rideData['priceTnd']);
              if (changed) {
                throw const AppException(
                  'Des passagers sont acceptés : itinéraire, date et '
                  'contribution ne peuvent plus être modifiés.',
                );
              }
            }
            if (seats < taken) {
              throw AppException(
                'Vous avez déjà accepté $taken passager(s) : le nombre de '
                'places ne peut pas être inférieur.',
              );
            }

            final seatsAvailable = seats - taken;
            final now = FieldValue.serverTimestamp();
            tx.update(rideRef, {
              'fromGov': draft.fromGovernorate,
              'fromCity': draft.fromCity,
              'toGov': draft.toGovernorate,
              'toCity': draft.toCity,
              'departureAt': Timestamp.fromDate(dep),
              'dateKey': Fmt.dateKey(dep),
              'seatsTotal': seats,
              'seatsAvailable': seatsAvailable,
              'status': seatsAvailable <= 0 ? 'full' : 'open',
              'priceTnd': price,
              'meetingPoint': draft.meetingPoint.trim(),
              'description': draft.description.trim(),
              'updatedAt': now,
            });

            for (final b in bookingSnaps) {
              final bd = b.data();
              if (bd == null) continue;
              final st = readString(bd['status']);
              if (st == 'pending' || st == 'accepted') {
                tx.update(b.reference, {
                  'fromGov': draft.fromGovernorate,
                  'fromCity': draft.fromCity,
                  'toGov': draft.toGovernorate,
                  'toCity': draft.toCity,
                  'departureAt': Timestamp.fromDate(dep),
                  'priceTnd': price,
                  'meetingPoint': draft.meetingPoint.trim(),
                  'updatedAt': now,
                });
              }
            }

            tx.set(_db.collection('audit_logs').doc(), {
              'action': 'ride.update',
              'actorId': uid,
              'rideId': rideId,
              'at': now,
            });
          })
          .timeout(_timeout);
    } catch (e) {
      throw AppException.from(e);
    }
  }

  /// Annulation par le conducteur (F-10, RG-08, RG-16).
  Future<void> cancel(String rideId) async {
    final uid = _requireUid();
    final rideRef = _rides.doc(rideId);

    try {
      final bookingQuery = await _bookings
          .where('rideId', isEqualTo: rideId)
          .where('driverId', isEqualTo: uid)
          .get()
          .timeout(_timeout);

      await _db
          .runTransaction((tx) async {
            final rideSnap = await tx.get(rideRef);
            final bookingSnaps = <DocumentSnapshot<Map<String, dynamic>>>[];
            final sessionSnaps =
                <String, DocumentSnapshot<Map<String, dynamic>>>{};

            for (final b in bookingQuery.docs) {
              final bSnap = await tx.get(b.reference);
              bookingSnaps.add(bSnap);
              if (bSnap.data()?['status'] == 'accepted') {
                sessionSnaps[b.id] = await tx.get(
                  _db.collection('trip_sessions').doc(b.id),
                );
              }
            }

            final rideData = rideSnap.data();
            if (!rideSnap.exists || rideData == null) {
              throw const AppException('Trajet introuvable.');
            }
            if (rideData['driverId'] != uid) {
              throw const AppException(
                'Seul le conducteur peut annuler ce trajet.',
              );
            }
            if (rideData['status'] == 'cancelled') return;
            final dep = readDate(rideData['departureAt']);
            if (dep != null && !dep.isAfter(DateTime.now())) {
              throw const AppException(
                'Un trajet passé ne peut plus être annulé.',
              );
            }

            final now = FieldValue.serverTimestamp();
            tx.update(rideRef, {
              'status': 'cancelled',
              'cancelledAt': now,
              'updatedAt': now,
            });

            var cancelledCount = 0;
            for (final b in bookingSnaps) {
              final bd = b.data();
              if (bd == null) continue;
              final st = readString(bd['status']);
              if (st == 'pending' || st == 'accepted') {
                cancelledCount++;
                final wasAccepted = st == 'accepted';
                tx.update(b.reference, {
                  'status': 'cancelled',
                  'cancelledBy': 'driver',
                  'cancelReason': 'ride_cancelled',
                  'departureStatus': wasAccepted ? 'cancelled' : 'none',
                  'updatedAt': now,
                });
                final session = sessionSnaps[b.id];
                if (session != null && session.exists) {
                  tx.update(session.reference, {
                    'status': 'cancelled',
                    'updatedAt': now,
                  });
                  tx.delete(b.reference.collection('private').doc('departure'));
                }
              }
            }

            tx.set(_db.collection('audit_logs').doc(), {
              'action': 'ride.cancel',
              'actorId': uid,
              'rideId': rideId,
              'bookings': cancelledCount,
              'at': now,
            });
          })
          .timeout(_timeout);
    } catch (e) {
      throw AppException.from(e);
    }
  }
}

final rideRepositoryProvider = Provider<RideRepository>(
  (ref) => RideRepository(
    ref.watch(firestoreProvider),
    ref.watch(firebaseAuthProvider),
  ),
);

final rideSearchProvider = StreamProvider.autoDispose
    .family<List<Ride>, RideSearch>(
      (ref, s) => ref.watch(rideRepositoryProvider).search(s),
    );

final upcomingRidesProvider = StreamProvider.autoDispose<List<Ride>>(
  (ref) => ref.watch(rideRepositoryProvider).upcoming(),
);

final rideProvider = StreamProvider.autoDispose.family<Ride?, String>(
  (ref, id) => ref.watch(rideRepositoryProvider).watch(id),
);

final myRidesProvider = StreamProvider.autoDispose<List<Ride>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(rideRepositoryProvider).watchByDriver(uid);
});

final driverRidesProvider = StreamProvider.autoDispose.family<List<Ride>, String>(
  (ref, driverId) => ref.watch(rideRepositoryProvider).watchByDriver(driverId),
);
