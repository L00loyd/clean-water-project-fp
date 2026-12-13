import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/water_point.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test('WaterPoint map conversion preserves fields and facilities', () {
    const point = WaterPoint(
      id: 'wp-test',
      name: 'Test refill station',
      type: WaterPointType.refillStation,
      status: WaterStatus.working,
      address: 'Test address',
      location: LatLng(3.1, 101.5),
      openingHours: 'Daily',
      description: 'Test point',
      waterQuality: 'Filtered',
      facilities: ['Free', 'Bottle refill'],
      lastVerified: '13 Dec 2026',
      createdBy: 'user@example.com',
    );

    final restored = WaterPoint.fromMap(point.toMap());

    expect(restored.id, point.id);
    expect(restored.type, point.type);
    expect(restored.status, point.status);
    expect(restored.location.latitude, point.location.latitude);
    expect(restored.location.longitude, point.location.longitude);
    expect(restored.facilities, point.facilities);
    expect(restored.createdBy, point.createdBy);
  });

  test('WaterPoint reads facilities from legacy delimiter format', () {
    final map = WaterPoint(
      id: 'wp-legacy',
      name: 'Legacy point',
      type: WaterPointType.publicTap,
      status: WaterStatus.working,
      address: 'Test address',
      location: const LatLng(3.1, 101.5),
      openingHours: 'Daily',
      description: 'Test point',
      waterQuality: 'Filtered',
      facilities: const [],
      lastVerified: '13 Dec 2026',
    ).toMap()..['facilities'] = 'Free|Covered area';

    expect(WaterPoint.fromMap(map).facilities, ['Free', 'Covered area']);
  });
}
