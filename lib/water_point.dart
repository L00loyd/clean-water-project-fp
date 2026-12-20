import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';

enum WaterPointType { publicTap, mosque, park, refillStation }

enum WaterStatus { working, needsRepair }

extension WaterPointTypeX on WaterPointType {
  String get label {
    switch (this) {
      case WaterPointType.publicTap:
        return 'Public Tap';
      case WaterPointType.mosque:
        return 'Mosque';
      case WaterPointType.park:
        return 'Park';
      case WaterPointType.refillStation:
        return 'Refill Station';
    }
  }

  IconData get icon {
    switch (this) {
      case WaterPointType.publicTap:
        return Icons.water_drop;
      case WaterPointType.mosque:
        return Icons.mosque;
      case WaterPointType.park:
        return Icons.park;
      case WaterPointType.refillStation:
        return Icons.local_drink;
    }
  }
}

extension WaterStatusX on WaterStatus {
  String get label => this == WaterStatus.working ? 'Working' : 'Needs repair';

  Color get color => this == WaterStatus.working ? Colors.green : Colors.orange;
}

class WaterPoint {
  final String id;
  final String name;
  final WaterPointType type;
  final WaterStatus status;
  final String address;
  final LatLng location;
  final String openingHours;
  final String description;
  final String waterQuality;
  final List<String> facilities;
  final String lastVerified;
  final String? createdBy;

  const WaterPoint({
    required this.id,
    required this.name,
    required this.type,
    required this.status,
    required this.address,
    required this.location,
    required this.openingHours,
    required this.description,
    required this.waterQuality,
    required this.facilities,
    required this.lastVerified,
    this.createdBy,
  });

  // Convert WaterPoint object into a Map for SQLite.
  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'type': type.name,
    'status': status.name,
    'address': address,
    'latitude': location.latitude,
    'longitude': location.longitude,
    'openingHours': openingHours,
    'description': description,
    'waterQuality': waterQuality,
    'facilities': jsonEncode(facilities),
    'lastVerified': lastVerified,
    'createdBy': createdBy,
  };

  // Convert SQLite Map data back into a WaterPoint object.
  factory WaterPoint.fromMap(Map<String, Object?> map) {
    final storedFacilities = map['facilities'];

    final facilities = switch (storedFacilities) {
      List<dynamic> values => values.cast<String>(),
      String value when value.startsWith('[') =>
        (jsonDecode(value) as List<dynamic>).cast<String>(),
      String value => value.isEmpty ? <String>[] : value.split('|'),
      _ => <String>[],
    };

    return WaterPoint(
      id: map['id'] as String,
      name: map['name'] as String,
      type: WaterPointType.values.byName(map['type'] as String),
      status: WaterStatus.values.byName(map['status'] as String),
      address: map['address'] as String,
      location: LatLng(
        (map['latitude'] as num).toDouble(),
        (map['longitude'] as num).toDouble(),
      ),
      openingHours: map['openingHours'] as String,
      description: map['description'] as String,
      waterQuality: map['waterQuality'] as String,
      facilities: facilities,
      lastVerified: map['lastVerified'] as String,
      createdBy: map['createdBy'] as String?,
    );
  }
}

/// Centre of Shah Alam, used as the initial map position.
const LatLng shahAlamCenter = LatLng(3.0738, 101.5183);
