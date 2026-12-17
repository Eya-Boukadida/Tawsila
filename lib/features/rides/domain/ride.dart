import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/firestore_parsing.dart';

/// Statut stocké (F-08). L'état « passé » est calculé à partir de la date.
enum RideStatus { open, full, cancelled }

/// Statut affiché : ouvert, complet, annulé ou passé (F-08).
enum RideDisplayStatus { open, full, cancelled, past }

class Ride {
  const Ride({
    required this.id,
    required this.driverId,
    required this.driverName,
    required this.fromGovernorate,
    required this.fromCity,
    required this.toGovernorate,
    required this.toCity,
    required this.departureAt,
    required this.seatsTotal,
    required this.seatsAvailable,
    required this.priceTnd,
    required this.meetingPoint,
    required this.description,
    required this.status,
    this.driverPhoto = '',
    this.vehicleLabel = '',
    this.vehicleColor = '',
    this.createdAt,
  });

  final String id;
  final String driverId;
  final String driverName;
  final String fromGovernorate;
  final String fromCity;
  final String toGovernorate;
  final String toCity;
  final DateTime departureAt;
  final int seatsTotal;
  final int seatsAvailable;
  final double priceTnd;
  final String meetingPoint;
  final String description;
  final RideStatus status;
  final String driverPhoto;
  final String vehicleLabel;
  final String vehicleColor;
  final DateTime? createdAt;

  int get seatsTaken => seatsTotal - seatsAvailable;

  bool isPast([DateTime? now]) =>
      departureAt.isBefore(now ?? DateTime.now());

  RideDisplayStatus displayStatus([DateTime? now]) {
    if (status == RideStatus.cancelled) return RideDisplayStatus.cancelled;
    if (isPast(now)) return RideDisplayStatus.past;
    if (status == RideStatus.full || seatsAvailable <= 0) {
      return RideDisplayStatus.full;
    }
    return RideDisplayStatus.open;
  }

  /// Une demande n'est possible que sur un trajet ouvert, à venir et non
  /// complet (F-12, RG-16).
  bool get isBookable => displayStatus() == RideDisplayStatus.open;

  /// Le conducteur ne peut modifier/annuler qu'un trajet à venir non annulé.
  bool get isEditable =>
      status != RideStatus.cancelled && !isPast();

  static RideStatus _status(String s) => switch (s) {
    'full' => RideStatus.full,
    'cancelled' => RideStatus.cancelled,
    _ => RideStatus.open,
  };

  factory Ride.fromMap(String id, Map<String, dynamic> d) => Ride(
    id: id,
    driverId: readString(d['driverId']),
    driverName: readString(d['driverName'], 'Conducteur'),
    fromGovernorate: readString(d['fromGov']),
    fromCity: readString(d['fromCity']),
    toGovernorate: readString(d['toGov']),
    toCity: readString(d['toCity']),
    departureAt:
        readDate(d['departureAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    seatsTotal: readInt(d['seatsTotal']),
    seatsAvailable: readInt(d['seatsAvailable']),
    priceTnd: readDouble(d['priceTnd']),
    meetingPoint: readString(d['meetingPoint']),
    description: readString(d['description']),
    status: _status(readString(d['status'], 'open')),
    driverPhoto: readString(d['driverPhoto']),
    vehicleLabel: readString(d['vehicleLabel']),
    vehicleColor: readString(d['vehicleColor']),
    createdAt: readDate(d['createdAt']),
  );

  factory Ride.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      Ride.fromMap(doc.id, doc.data() ?? const {});
}
