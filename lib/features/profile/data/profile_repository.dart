import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/utils/async_value_x.dart';
import '../../auth/data/auth_repository.dart';
import '../domain/user_profile.dart';

/// Profil privé (`users`) + profil public sans coordonnées
/// (`public_profiles`) — F-03, F-04, NFR-04.
class ProfileRepository {
  ProfileRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _db.collection('users').doc(uid);

  DocumentReference<Map<String, dynamic>> _public(String uid) =>
      _db.collection('public_profiles').doc(uid);

  Stream<UserProfile?> watchProfile(String uid) => _user(
    uid,
  ).snapshots().map((s) => s.exists ? UserProfile.fromDoc(s) : null);

  Stream<PublicProfile?> watchPublicProfile(String uid) => _public(
    uid,
  ).snapshots().map((s) => s.exists ? PublicProfile.fromDoc(s) : null);

  /// Écrit les deux documents de manière atomique (y compris la photo de profil).
  Future<void> saveProfile({
    required String uid,
    required String email,
    required String firstName,
    required String lastName,
    required String governorate,
    required String city,
    required String phone,
    required bool isNew,
    String? photoData,
  }) async {
    final batch = _db.batch();
    final now = FieldValue.serverTimestamp();
    batch.set(_user(uid), {
      'firstName': firstName.trim(),
      'lastName': lastName.trim(),
      'governorate': governorate,
      'city': city,
      'phone': phone,
      'email': email,
      'photoData': ?photoData,
      'updatedAt': now,
      if (isNew) 'createdAt': now,
    }, SetOptions(merge: true));
    batch.set(_public(uid), {
      'displayName': UserProfile.publicNameFrom(
        firstName.trim(),
        lastName.trim(),
      ),
      'city': city,
      'photoData': ?photoData,
      'updatedAt': now,
      if (isNew) 'createdAt': now,
    }, SetOptions(merge: true));
    try {
      await batch.commit().timeout(const Duration(seconds: 20));
    } catch (e) {
      throw AppException.from(e);
    }
  }

  /// Met à jour ou supprime (`photoData = ''`) uniquement la photo de profil.
  Future<void> updatePhoto(String uid, String photoData) async {
    final batch = _db.batch();
    final now = FieldValue.serverTimestamp();
    batch.set(
      _user(uid),
      {'photoData': photoData, 'updatedAt': now},
      SetOptions(merge: true),
    );
    batch.set(
      _public(uid),
      {'photoData': photoData, 'updatedAt': now},
      SetOptions(merge: true),
    );
    try {
      await batch.commit().timeout(const Duration(seconds: 20));
    } catch (e) {
      throw AppException.from(e);
    }
  }
}

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(ref.watch(firestoreProvider)),
);

/// Profil de l'utilisateur connecté (`null` s'il n'est pas encore créé).
final currentProfileProvider = StreamProvider<UserProfile?>((ref) {
  final user = ref.watch(authStateProvider).dataOrNull;
  if (user == null) return Stream.value(null);
  return ref.watch(profileRepositoryProvider).watchProfile(user.uid);
});

final publicProfileProvider = StreamProvider.autoDispose
    .family<PublicProfile?, String>(
      (ref, uid) =>
          ref.watch(profileRepositoryProvider).watchPublicProfile(uid),
    );
