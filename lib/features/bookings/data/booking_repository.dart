import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/utils/firestore_parsing.dart';
import '../../../core/utils/otp_crypto.dart';
import '../../auth/data/auth_repository.dart';
import '../../profile/domain/user_profile.dart';
import '../domain/booking.dart';

/// Réservations (F-15 à F-21) et code de départ (F-22) — 100 % Firestore
/// transactionnel pour fonctionner sur le forfait Firebase Spark gratuit.
class BookingRepository {
  BookingRepository(this._db, this._auth);

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  static const Duration _timeout = Duration(seconds: 25);

  CollectionReference<Map<String, dynamic>> get _bookings =>
      _db.collection('bookings');

  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw const AppException('Votre session a expiré. Reconnectez-vous.');
    }
    return uid;
  }

  /// Identifiant déterministe : une seule demande par passager et par trajet.
  static String idFor(String rideId, String passengerId) =>
      '${rideId}_$passengerId';

  Stream<Booking?> watch(String id) => _bookings
      .doc(id)
      .snapshots()
      .map((s) => s.exists ? Booking.fromDoc(s) : null);

  Stream<List<Booking>> watchForPassenger(String uid) => _bookings
      .where('passengerId', isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => s.docs.map(Booking.fromDoc).toList());

  Stream<List<Booking>> watchForRide(String rideId, String driverId) =>
      _bookings
          .where('rideId', isEqualTo: rideId)
          .where('driverId', isEqualTo: driverId)
          .orderBy('createdAt')
          .snapshots()
          .map((s) => s.docs.map(Booking.fromDoc).toList());

  Stream<List<Booking>> watchForDriver(String driverId) => _bookings
      .where('driverId', isEqualTo: driverId)
      .limit(60)
      .snapshots()
      .map((s) {
        final items = s.docs.map(Booking.fromDoc).toList();
        items.sort((a, b) {
          final aAt = a.updatedAt ?? a.createdAt ?? a.departureAt;
          final bAt = b.updatedAt ?? b.createdAt ?? b.departureAt;
          return bAt.compareTo(aAt);
        });
        return items;
      });

  Stream<int> watchPendingCountForDriver(String driverId) => _bookings
      .where('driverId', isEqualTo: driverId)
      .where('status', isEqualTo: 'pending')
      .snapshots()
      .map((s) => s.size);

  Stream<DepartureCode?> watchDepartureCode(String bookingId) => _bookings
      .doc(bookingId)
      .collection('private')
      .doc('departure')
      .snapshots()
      .map((s) {
        final d = s.data();
        if (d == null) return null;
        final expires = readDate(d['expiresAt']);
        if (expires == null) return null;
        return DepartureCode(code: readString(d['code']), expiresAt: expires);
      });

  /// Demande d'une place par le passager (idempotente).
  Future<void> request(String rideId) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AppException('Votre session a expiré. Reconnectez-vous.');
    }
    final token = await user.getIdTokenResult();
    if (token.claims?['admin'] == true) {
      throw const AppException(
        'Un compte administrateur ne peut pas réserver de trajet.',
      );
    }
    final uid = user.uid;
    final id = idFor(rideId, uid);
    final rideRef = _db.collection('rides').doc(rideId);
    final userRef = _db.collection('users').doc(uid);
    final bookingRef = _bookings.doc(id);

    try {
      await _db
          .runTransaction((tx) async {
            final rideSnap = await tx.get(rideRef);
            final userSnap = await tx.get(userRef);
            final existingSnap = await tx.get(bookingRef);

            final ride = rideSnap.data();
            if (!rideSnap.exists || ride == null) {
              throw const AppException('Trajet introuvable.');
            }
            final user = userSnap.data();
            final firstName = readString(user?['firstName']);
            final lastName = readString(user?['lastName']);
            final phone = readString(user?['phone']);
            if (user == null || firstName.isEmpty || phone.isEmpty) {
              throw const AppException(
                'Complétez votre profil (prénom, nom, ville, téléphone) avant '
                'de continuer.',
              );
            }

            final driverId = readString(ride['driverId']);
            if (driverId == uid) {
              throw const AppException(
                'Vous ne pouvez pas réserver votre propre trajet.',
              );
            }

            final existing = existingSnap.data();
            if (existing != null) {
              final st = readString(existing['status']);
              if (st == 'pending' || st == 'accepted') return;
              if (st == 'rejected') {
                throw const AppException(
                  'Le conducteur a déjà refusé votre demande pour ce trajet.',
                );
              }
            }

            if (ride['status'] == 'cancelled') {
              throw const AppException('Ce trajet a été annulé.');
            }
            final dep = readDate(ride['departureAt']);
            if (dep == null || !dep.isAfter(DateTime.now())) {
              throw const AppException('Ce trajet est déjà passé.');
            }
            if (readInt(ride['seatsAvailable']) <= 0) {
              throw const AppException('Ce trajet est complet.');
            }

            final now = FieldValue.serverTimestamp();
            tx.set(bookingRef, {
              'rideId': rideId,
              'passengerId': uid,
              'driverId': driverId,
              'passengerName': UserProfile.publicNameFrom(firstName, lastName),
              'driverName': readString(ride['driverName'], 'Conducteur'),
              'status': 'pending',
              'seats': 1,
              'fromGov': readString(ride['fromGov']),
              'fromCity': readString(ride['fromCity']),
              'toGov': readString(ride['toGov']),
              'toCity': readString(ride['toCity']),
              'departureAt': ride['departureAt'],
              'priceTnd': readDouble(ride['priceTnd']),
              'meetingPoint': readString(ride['meetingPoint']),
              'departureStatus': 'none',
              'codeExpiresAt': null,
              'departureConfirmedAt': null,
              'cancelledBy': null,
              'cancelReason': null,
              'createdAt': existing?['createdAt'] ?? now,
              'updatedAt': now,
            });
            tx.set(bookingRef.collection('private').doc('passenger_contact'), {
              'name': '$firstName $lastName'.trim(),
              'phone': phone,
              'passengerId': uid,
              'driverId': driverId,
            });
            // Le code de départ est généré par le passager, jamais par le
            // conducteur : il prouve la présence du passager au départ. Le
            // conducteur ne peut pas lire ce document privé ; la comparaison
            // est faite côté serveur par les règles Firestore.
            final code = OtpCrypto.generateCode();
            tx.set(bookingRef.collection('private').doc('departure'), {
              'code': code,
              'expiresAt': Timestamp.fromDate(
                dep.add(OtpCrypto.validityAfterDeparture),
              ),
              'passengerId': uid,
            });
            tx.set(_db.collection('audit_logs').doc(), {
              'action': 'booking.request',
              'actorId': uid,
              'rideId': rideId,
              'bookingId': id,
              'at': now,
            });
          })
          .timeout(_timeout);
    } catch (e) {
      throw AppException.from(e);
    }
  }

  /// Acceptation ou refus par le conducteur, avec génération atomique du code OTP.
  Future<void> respond(String bookingId, {required bool accept}) async {
    final uid = _requireUid();
    final bookingRef = _bookings.doc(bookingId);

    try {
      await _db
          .runTransaction((tx) async {
            final bookingSnap = await tx.get(bookingRef);
            final booking = bookingSnap.data();
            if (!bookingSnap.exists || booking == null) {
              throw const AppException('Demande introuvable.');
            }
            if (booking['driverId'] != uid) {
              throw const AppException(
                'Seul le conducteur du trajet peut répondre à cette demande.',
              );
            }

            final rideId = readString(booking['rideId']);
            final rideRef = _db.collection('rides').doc(rideId);
            final rideSnap = await tx.get(rideRef);
            final driverSnap = accept
                ? await tx.get(_db.collection('users').doc(uid))
                : null;

            final ride = rideSnap.data();
            if (!rideSnap.exists || ride == null || ride['driverId'] != uid) {
              throw const AppException('Trajet introuvable ou non autorisé.');
            }

            final currentStatus = readString(booking['status']);
            final now = FieldValue.serverTimestamp();

            if (!accept) {
              if (currentStatus == 'rejected') return;
              if (currentStatus != 'pending') {
                throw const AppException(
                  'Cette demande n’est plus en attente.',
                );
              }
              tx.update(bookingRef, {'status': 'rejected', 'updatedAt': now});
              tx.set(_db.collection('audit_logs').doc(), {
                'action': 'booking.reject',
                'actorId': uid,
                'bookingId': bookingId,
                'rideId': rideId,
                'at': now,
              });
              return;
            }

            if (currentStatus == 'accepted') return;
            if (currentStatus != 'pending') {
              throw const AppException('Cette demande n’est plus en attente.');
            }
            if (ride['status'] == 'cancelled') {
              throw const AppException('Ce trajet a été annulé.');
            }
            final dep = readDate(ride['departureAt']);
            if (dep == null || !dep.isAfter(DateTime.now())) {
              throw const AppException('Ce trajet est déjà passé.');
            }
            final available = readInt(ride['seatsAvailable']);
            if (available <= 0) {
              throw const AppException(
                'Plus aucune place disponible : cette demande ne peut pas être '
                'acceptée.',
              );
            }

            final driver = driverSnap?.data() ?? const <String, dynamic>{};
            final driverFullName =
                '${readString(driver['firstName'])} ${readString(driver['lastName'])}'
                    .trim();
            final driverPhone = readString(driver['phone']);
            final passengerId = readString(booking['passengerId']);

            final expiresAt = dep.add(OtpCrypto.validityAfterDeparture);
            final expiresTs = Timestamp.fromDate(expiresAt);
            final left = available - 1;

            tx.update(rideRef, {
              'seatsAvailable': left,
              'status': left <= 0 ? 'full' : 'open',
              'updatedAt': now,
            });
            tx.update(bookingRef, {
              'status': 'accepted',
              'departureStatus': 'active',
              'codeExpiresAt': expiresTs,
              'acceptedAt': now,
              'updatedAt': now,
            });
            tx.set(_db.collection('trip_sessions').doc(bookingId), {
              'bookingId': bookingId,
              'rideId': rideId,
              'driverId': uid,
              'passengerId': passengerId,
              'expiresAt': expiresTs,
              'attempts': 0,
              'maxAttempts': OtpCrypto.maxAttempts,
              'status': 'active',
              'usedAt': null,
              'createdAt': now,
              'updatedAt': now,
            });
            tx.set(bookingRef.collection('private').doc('driver_contact'), {
              'name': driverFullName.isEmpty ? 'Conducteur' : driverFullName,
              'phone': driverPhone,
              'driverId': uid,
              'passengerId': passengerId,
            });
            tx.set(_db.collection('audit_logs').doc(), {
              'action': 'booking.accept',
              'actorId': uid,
              'bookingId': bookingId,
              'rideId': rideId,
              'seatsLeft': left,
              'at': now,
            });
          })
          .timeout(_timeout);
    } catch (e) {
      throw AppException.from(e);
    }
  }

  /// Annulation par le passager (libère 1 place si la demande était acceptée).
  Future<void> cancel(String bookingId) async {
    final uid = _requireUid();
    final bookingRef = _bookings.doc(bookingId);

    try {
      await _db
          .runTransaction((tx) async {
            final bookingSnap = await tx.get(bookingRef);
            final booking = bookingSnap.data();
            if (!bookingSnap.exists || booking == null) {
              throw const AppException('Réservation introuvable.');
            }
            if (booking['passengerId'] != uid) {
              throw const AppException(
                'Seul le passager peut annuler sa réservation.',
              );
            }

            final status = readString(booking['status']);
            if (status == 'cancelled') return;
            if (status == 'rejected') {
              throw const AppException('Cette demande a déjà été refusée.');
            }
            if (booking['departureStatus'] == 'confirmed') {
              throw const AppException(
                'Le départ a déjà été confirmé : la réservation ne peut plus '
                'être annulée.',
              );
            }

            final rideId = readString(booking['rideId']);
            final rideRef = _db.collection('rides').doc(rideId);
            final rideSnap = await tx.get(rideRef);
            final sessionRef = _db.collection('trip_sessions').doc(bookingId);
            final sessionSnap = status == 'accepted'
                ? await tx.get(sessionRef)
                : null;

            final dep = readDate(booking['departureAt']);
            if (dep != null && !dep.isAfter(DateTime.now())) {
              throw const AppException('Ce trajet est déjà passé.');
            }

            final now = FieldValue.serverTimestamp();
            var seatReleased = false;
            final ride = rideSnap.data();
            if (status == 'accepted' &&
                rideSnap.exists &&
                ride != null &&
                ride['status'] != 'cancelled') {
              final total = readInt(ride['seatsTotal']);
              final next = min(total, readInt(ride['seatsAvailable']) + 1);
              tx.update(rideRef, {
                'seatsAvailable': next,
                'status': next <= 0 ? 'full' : 'open',
                'updatedAt': now,
              });
              seatReleased = true;
            }

            tx.update(bookingRef, {
              'status': 'cancelled',
              'cancelledBy': 'passenger',
              'cancelReason': null,
              'departureStatus': status == 'accepted' ? 'cancelled' : 'none',
              'updatedAt': now,
            });
            if (sessionSnap != null && sessionSnap.exists) {
              tx.update(sessionRef, {'status': 'cancelled', 'updatedAt': now});
            }
            // Supprime aussi le code d'une demande encore en attente.
            tx.delete(bookingRef.collection('private').doc('departure'));
            tx.set(_db.collection('audit_logs').doc(), {
              'action': 'booking.cancel',
              'actorId': uid,
              'bookingId': bookingId,
              'rideId': rideId,
              'seatReleased': seatReleased,
              'at': now,
            });
          })
          .timeout(_timeout);
    } catch (e) {
      throw AppException.from(e);
    }
  }

  /// Coordonnées protégées : accessibles uniquement après acceptation (F-21).
  Future<ContactInfo> contact(String bookingId) async {
    final uid = _requireUid();
    try {
      final bookingSnap = await _bookings
          .doc(bookingId)
          .get()
          .timeout(_timeout);
      final booking = bookingSnap.data();
      if (!bookingSnap.exists || booking == null) {
        throw const AppException('Réservation introuvable.');
      }
      final isPassenger = booking['passengerId'] == uid;
      final isDriver = booking['driverId'] == uid;
      if (!isPassenger && !isDriver) {
        throw const AppException('Accès refusé.');
      }
      if (booking['status'] != 'accepted') {
        throw const AppException(
          'Les coordonnées ne sont visibles qu’après acceptation de la '
          'réservation.',
        );
      }

      final rideSnap = await _db
          .collection('rides')
          .doc(readString(booking['rideId']))
          .get()
          .timeout(_timeout);
      final ride = rideSnap.data();
      if (!rideSnap.exists || ride == null || ride['status'] == 'cancelled') {
        throw const AppException('Ce trajet a été annulé.');
      }

      final docName = isPassenger ? 'driver_contact' : 'passenger_contact';
      final contactSnap = await _bookings
          .doc(bookingId)
          .collection('private')
          .doc(docName)
          .get()
          .timeout(_timeout);
      final data = contactSnap.data();
      if (!contactSnap.exists || data == null) {
        throw const AppException('Coordonnées temporairement indisponibles.');
      }
      return ContactInfo(
        name: readString(data['name'], 'Membre Tawsila'),
        phone: readString(data['phone']),
      );
    } catch (e) {
      throw AppException.from(e);
    }
  }

  /// Validation du code de départ saisi par le conducteur (F-22, RG-10).
  /// Le code est généré par le passager et jamais lisible par le conducteur.
  /// La comparaison effective est faite par les règles Firestore : la mise à
  /// jour n'aboutit que si `departureCode` correspond au code privé du passager
  /// et si le code n'a pas expiré. Un client modifié ne peut donc pas confirmer
  /// un départ sans connaître le code.
  Future<void> confirmDeparture(String bookingId, String rawCode) async {
    final uid = _requireUid();
    final code = OtpCrypto.normalize(rawCode);
    if (!RegExp(r'^[A-Z0-9]{6}$').hasMatch(code)) {
      throw const AppException('Le code contient 6 caractères.');
    }

    final bookingRef = _bookings.doc(bookingId);
    final sessionRef = _db.collection('trip_sessions').doc(bookingId);

    try {
      final failureMessage = await _db
          .runTransaction<String?>((tx) async {
            final bookingSnap = await tx.get(bookingRef);
            final booking = bookingSnap.data();
            if (!bookingSnap.exists || booking == null) {
              throw const AppException('Réservation introuvable.');
            }
            if (booking['driverId'] != uid) {
              throw const AppException(
                'Seul le conducteur du trajet peut confirmer le départ.',
              );
            }

            final sessionSnap = await tx.get(sessionRef);
            final session = sessionSnap.data();
            if (booking['status'] != 'accepted' ||
                !sessionSnap.exists ||
                session == null) {
              return 'Cette réservation n’est plus active.';
            }

            final status = readString(session['status']);
            if (status == 'used') {
              return 'Ce code a déjà été utilisé : le départ est déjà confirmé.';
            }
            if (status == 'locked') {
              return 'Trop de tentatives erronées : le code est désormais bloqué.';
            }
            if (status == 'cancelled' || status == 'expired') {
              return 'Cette réservation n’est plus active.';
            }

            final attempts = readInt(session['attempts']);
            final maxAttempts = readInt(
              session['maxAttempts'],
              OtpCrypto.maxAttempts,
            );
            if (attempts >= maxAttempts) {
              return 'Trop de tentatives erronées : le code est désormais '
                  'bloqué.';
            }

            final now = FieldValue.serverTimestamp();
            final expiresAt = readDate(session['expiresAt']);
            if (expiresAt == null || !expiresAt.isAfter(DateTime.now())) {
              tx.update(sessionRef, {'status': 'expired', 'updatedAt': now});
              return 'Ce code a expiré.';
            }

            // Les règles Firestore refusent cette écriture si `departureCode`
            // ne correspond pas au code privé généré par le passager.
            tx.update(sessionRef, {
              'status': 'used',
              'usedAt': now,
              'attempts': attempts + 1,
              'updatedAt': now,
            });
            tx.update(bookingRef, {
              'departureStatus': 'confirmed',
              'departureCode': code,
              'departureConfirmedAt': now,
              'updatedAt': now,
            });
            tx.set(_db.collection('audit_logs').doc(), {
              'action': 'departure.confirm',
              'actorId': uid,
              'bookingId': bookingId,
              'at': now,
            });
            return null;
          })
          .timeout(_timeout);

      if (failureMessage != null) {
        throw AppException(failureMessage);
      }
    } catch (e) {
      if (e is AppException) rethrow;
      final error = AppException.from(e);
      if (error.code == 'permission-denied') {
        await _recordFailedAttempt(bookingRef, sessionRef, bookingId, uid);
        throw const AppException(
          'Code incorrect. Vérifiez le code affiché par le passager.',
        );
      }
      throw error;
    }
  }

  /// Enregistre un essai erroné (au mieux) après un refus des règles Firestore.
  /// La sécurité réelle reste garantie par les règles : sans le bon code, la
  /// confirmation est impossible. Ce compteur ne sert qu'à l'expérience
  /// utilisateur (blocage après [OtpCrypto.maxAttempts] essais).
  Future<void> _recordFailedAttempt(
    DocumentReference<Map<String, dynamic>> bookingRef,
    DocumentReference<Map<String, dynamic>> sessionRef,
    String bookingId,
    String uid,
  ) async {
    try {
      final sessionSnap = await sessionRef.get().timeout(_timeout);
      final session = sessionSnap.data();
      if (!sessionSnap.exists || session == null) return;
      if (readString(session['status']) != 'active') return;

      final attempts = readInt(session['attempts']);
      final maxAttempts = readInt(
        session['maxAttempts'],
        OtpCrypto.maxAttempts,
      );
      final next = attempts + 1;
      final locked = next >= maxAttempts;
      final now = FieldValue.serverTimestamp();

      await sessionRef
          .update({
            'attempts': next,
            'status': locked ? 'locked' : 'active',
            'lastAttemptAt': now,
            'updatedAt': now,
          })
          .timeout(_timeout);
      if (locked) {
        await bookingRef
            .update({'departureStatus': 'locked', 'updatedAt': now})
            .timeout(_timeout);
      }
      await _db
          .collection('audit_logs')
          .add({
            'action': 'departure.fail',
            'actorId': uid,
            'bookingId': bookingId,
            'attempts': next,
            'at': now,
          })
          .timeout(_timeout);
    } catch (_) {
      // Best effort : ne jamais masquer l'erreur « code incorrect ».
    }
  }
}

final bookingRepositoryProvider = Provider<BookingRepository>(
  (ref) => BookingRepository(
    ref.watch(firestoreProvider),
    ref.watch(firebaseAuthProvider),
  ),
);

final myBookingsProvider = StreamProvider.autoDispose<List<Booking>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(bookingRepositoryProvider).watchForPassenger(uid);
});

final driverBookingsProvider = StreamProvider.autoDispose<List<Booking>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(bookingRepositoryProvider).watchForDriver(uid);
});

final bookingProvider = StreamProvider.autoDispose.family<Booking?, String>(
  (ref, id) => ref.watch(bookingRepositoryProvider).watch(id),
);

/// Demande éventuelle de l'utilisateur connecté sur un trajet donné.
final myBookingForRideProvider = StreamProvider.autoDispose
    .family<Booking?, String>((ref, rideId) {
      final uid = ref.watch(currentUidProvider);
      if (uid == null) return Stream.value(null);
      return ref
          .watch(bookingRepositoryProvider)
          .watch(BookingRepository.idFor(rideId, uid));
    });

final rideRequestsProvider = StreamProvider.autoDispose
    .family<List<Booking>, String>((ref, rideId) {
      final uid = ref.watch(currentUidProvider);
      if (uid == null) return Stream.value(const []);
      return ref.watch(bookingRepositoryProvider).watchForRide(rideId, uid);
    });

final pendingRequestsCountProvider = StreamProvider.autoDispose<int>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(0);
  return ref.watch(bookingRepositoryProvider).watchPendingCountForDriver(uid);
});

final departureCodeProvider = StreamProvider.autoDispose
    .family<DepartureCode?, String>(
      (ref, bookingId) =>
          ref.watch(bookingRepositoryProvider).watchDepartureCode(bookingId),
    );
