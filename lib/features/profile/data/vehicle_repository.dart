import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../auth/data/auth_repository.dart';
import '../domain/vehicle.dart';

class VehicleRepository {
  VehicleRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _db.collection('vehicles').doc(uid);

  Stream<Vehicle?> watch(String uid) => _doc(
    uid,
  ).snapshots().map((s) => s.exists ? Vehicle.fromDoc(s) : null);

  Future<void> save({
    required String uid,
    required String make,
    required String model,
    required String color,
    required int year,
    required int seats,
    required String photoData,
    required bool isNew,
  }) async {
    final now = FieldValue.serverTimestamp();
    try {
      await _doc(uid)
          .set({
            'driverId': uid,
            'make': make.trim(),
            'model': model.trim(),
            'color': color.trim(),
            'year': year,
            'seats': seats,
            'photoData': photoData,
            'updatedAt': now,
            if (isNew) 'createdAt': now,
          }, SetOptions(merge: true))
          .timeout(const Duration(seconds: 20));
    } catch (e) {
      throw AppException.from(e);
    }
  }

  Future<void> delete(String uid) async {
    try {
      await _doc(uid).delete().timeout(const Duration(seconds: 20));
    } catch (e) {
      throw AppException.from(e);
    }
  }
}

final vehicleRepositoryProvider = Provider<VehicleRepository>(
  (ref) => VehicleRepository(ref.watch(firestoreProvider)),
);

final myVehicleProvider = StreamProvider.autoDispose<Vehicle?>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(null);
  return ref.watch(vehicleRepositoryProvider).watch(uid);
});

final vehicleProvider = StreamProvider.autoDispose.family<Vehicle?, String>(
  (ref, uid) => ref.watch(vehicleRepositoryProvider).watch(uid),
);
