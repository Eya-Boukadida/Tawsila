import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/utils/firestore_parsing.dart';
import '../../auth/data/auth_repository.dart';
import '../../profile/domain/user_profile.dart';
import '../../reports/domain/report.dart';
import '../../rides/domain/ride.dart';

class AuditLogEntry {
  const AuditLogEntry({
    required this.id,
    required this.action,
    required this.actorId,
    this.at,
    this.details = const {},
  });

  final String id;
  final String action;
  final String actorId;
  final DateTime? at;
  final Map<String, String> details;

  factory AuditLogEntry.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    final extras = <String, String>{};
    for (final entry in d.entries) {
      if (entry.key == 'action' ||
          entry.key == 'actorId' ||
          entry.key == 'at') {
        continue;
      }
      if (entry.value != null) {
        extras[entry.key] = entry.value.toString();
      }
    }
    return AuditLogEntry(
      id: doc.id,
      action: readString(d['action'], 'event'),
      actorId: readString(d['actorId']),
      at: readDate(d['at']),
      details: extras,
    );
  }
}

class UserSuspension {
  const UserSuspension({
    required this.uid,
    required this.suspended,
    required this.reason,
    this.suspendedAt,
    this.suspendedBy,
    this.reactivatedAt,
    this.reactivatedBy,
    this.updatedAt,
  });

  final String uid;
  final bool suspended;
  final String reason;
  final DateTime? suspendedAt;
  final String? suspendedBy;
  final DateTime? reactivatedAt;
  final String? reactivatedBy;
  final DateTime? updatedAt;

  factory UserSuspension.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return UserSuspension(
      uid: doc.id,
      suspended: d['suspended'] == true,
      reason: readString(d['reason']),
      suspendedAt: readDate(d['suspendedAt']),
      suspendedBy: d['suspendedBy'] as String?,
      reactivatedAt: readDate(d['reactivatedAt']),
      reactivatedBy: d['reactivatedBy'] as String?,
      updatedAt: readDate(d['updatedAt']),
    );
  }
}

/// Compte les signalements reçus par chaque utilisateur (signalements directs
/// `user` + signalements sur ses `ride`).
Map<String, int> countReportsByUser(List<Report> reports, List<Ride> rides) {
  final rideDriverById = <String, String>{
    for (final r in rides) r.id: r.driverId,
  };
  final counts = <String, int>{};
  for (final rep in reports) {
    if (rep.targetType == ReportTargetType.user) {
      counts[rep.targetId] = (counts[rep.targetId] ?? 0) + 1;
    } else if (rep.targetType == ReportTargetType.ride) {
      final driverId = rideDriverById[rep.targetId];
      if (driverId != null && driverId.isNotEmpty) {
        counts[driverId] = (counts[driverId] ?? 0) + 1;
      }
    }
  }
  return counts;
}

class AdminRepository {
  AdminRepository(this._db, this._auth);

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  static const Duration _timeout = Duration(seconds: 25);

  String _requireAdminUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw const AppException('Votre session a expiré. Reconnectez-vous.');
    }
    return uid;
  }

  Stream<UserSuspension?> watchMySuspension(String uid) => _db
      .collection('user_suspensions')
      .doc(uid)
      .snapshots()
      .map((s) => s.exists ? UserSuspension.fromDoc(s) : null);

  Stream<Map<String, UserSuspension>> watchAllSuspensions() => _db
      .collection('user_suspensions')
      .snapshots()
      .map(
        (s) => {
          for (final doc in s.docs) doc.id: UserSuspension.fromDoc(doc),
        },
      );

  /// Récupère tous les comptes inscrits sans `orderBy` pour ne pas exclure
  /// d'éventuels anciens documents sans `createdAt`, puis trie côté client.
  Stream<List<UserProfile>> watchAllUsers() =>
      _db.collection('users').limit(300).snapshots().map((s) {
        final list = s.docs.map(UserProfile.fromDoc).toList();
        list.sort((a, b) {
          final aAt = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bAt = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bAt.compareTo(aAt);
        });
        return list;
      });

  Stream<List<Ride>> watchAllRides() => _db
      .collection('rides')
      .orderBy('departureAt', descending: true)
      .limit(200)
      .snapshots()
      .map((s) => s.docs.map(Ride.fromDoc).toList());

  Stream<List<AuditLogEntry>> watchAuditLogs() => _db
      .collection('audit_logs')
      .orderBy('at', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => s.docs.map(AuditLogEntry.fromDoc).toList());

  Future<void> suspendUser({
    required String targetUid,
    required String reason,
  }) async {
    final adminUid = _requireAdminUid();
    if (targetUid == adminUid) {
      throw const AppException(
        'Vous ne pouvez pas suspendre votre propre compte administrateur.',
      );
    }
    final cleanReason = reason.trim();
    if (cleanReason.length < 5) {
      throw const AppException(
        'Précisez le motif de suspension (5 caractères minimum).',
      );
    }
    if (cleanReason.length > 500) {
      throw const AppException('Motif trop long (500 caractères maximum).');
    }

    final suspRef = _db.collection('user_suspensions').doc(targetUid);
    final auditRef = _db.collection('audit_logs').doc();
    final now = FieldValue.serverTimestamp();

    try {
      final batch = _db.batch();
      batch.set(suspRef, {
        'suspended': true,
        'reason': cleanReason,
        'suspendedAt': now,
        'suspendedBy': adminUid,
        'updatedAt': now,
      });
      batch.set(auditRef, {
        'action': 'admin.user.suspend',
        'actorId': adminUid,
        'targetUserId': targetUid,
        'reason': cleanReason,
        'at': now,
      });
      await batch.commit().timeout(_timeout);
    } catch (e) {
      throw AppException.from(e);
    }
  }

  Future<void> reactivateUser({required String targetUid}) async {
    final adminUid = _requireAdminUid();
    if (targetUid == adminUid) {
      throw const AppException('Action invalide sur votre propre compte.');
    }
    final suspRef = _db.collection('user_suspensions').doc(targetUid);
    final auditRef = _db.collection('audit_logs').doc();
    final now = FieldValue.serverTimestamp();

    try {
      final batch = _db.batch();
      batch.set(suspRef, {
        'suspended': false,
        'reason': '',
        'reactivatedAt': now,
        'reactivatedBy': adminUid,
        'updatedAt': now,
      }, SetOptions(merge: true));
      batch.set(auditRef, {
        'action': 'admin.user.reactivate',
        'actorId': adminUid,
        'targetUserId': targetUid,
        'at': now,
      });
      await batch.commit().timeout(_timeout);
    } catch (e) {
      throw AppException.from(e);
    }
  }

  Future<void> cancelRideAsAdmin(String rideId) async {
    final adminUid = _requireAdminUid();
    final rideRef = _db.collection('rides').doc(rideId);

    try {
      final bookingQuery = await _db
          .collection('bookings')
          .where('rideId', isEqualTo: rideId)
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
            if (rideData['status'] == 'cancelled') return;

            final now = FieldValue.serverTimestamp();
            tx.update(rideRef, {
              'status': 'cancelled',
              'cancelledAt': now,
              'cancelledBy': 'admin',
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
                  'cancelledBy': 'admin',
                  'cancelReason': 'admin_cancelled',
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
              'action': 'admin.ride.cancel',
              'actorId': adminUid,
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

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(
    ref.watch(firestoreProvider),
    ref.watch(firebaseAuthProvider),
  ),
);

final mySuspensionProvider = StreamProvider<UserSuspension?>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(null);
  return ref.watch(adminRepositoryProvider).watchMySuspension(uid);
});

final allSuspensionsProvider =
    StreamProvider.autoDispose<Map<String, UserSuspension>>(
      (ref) => ref.watch(adminRepositoryProvider).watchAllSuspensions(),
    );

final allUsersAdminProvider = StreamProvider.autoDispose<List<UserProfile>>(
  (ref) => ref.watch(adminRepositoryProvider).watchAllUsers(),
);

final allRidesAdminProvider = StreamProvider.autoDispose<List<Ride>>(
  (ref) => ref.watch(adminRepositoryProvider).watchAllRides(),
);

final auditLogsProvider = StreamProvider.autoDispose<List<AuditLogEntry>>(
  (ref) => ref.watch(adminRepositoryProvider).watchAuditLogs(),
);
