import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/firestore_parsing.dart';

/// Informations du véhicule d'un conducteur (`vehicles/{driverId}`).
class Vehicle {
  const Vehicle({
    required this.driverId,
    required this.make,
    required this.model,
    required this.color,
    required this.year,
    required this.seats,
    this.photoData = '',
    this.createdAt,
    this.updatedAt,
  });

  final String driverId;
  final String make;
  final String model;
  final String color;
  final int year;
  final int seats;
  final String photoData;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String get title => '$make $model'.trim();

  String get summary => [
    title,
    if (color.isNotEmpty) color,
    if (year > 0) '$year',
  ].join(' · ');

  factory Vehicle.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return Vehicle(
      driverId: doc.id,
      make: readString(d['make']),
      model: readString(d['model']),
      color: readString(d['color']),
      year: readInt(d['year']),
      seats: readInt(d['seats'], 4),
      photoData: readString(d['photoData']),
      createdAt: readDate(d['createdAt']),
      updatedAt: readDate(d['updatedAt']),
    );
  }
}
