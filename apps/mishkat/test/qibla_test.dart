import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/qibla/qibla.dart';

class _Fake implements HeadingSource {
  _Fake(this.c);
  final StreamController<double?> c;
  @override
  Stream<double?> get heading => c.stream;
}

void main() {
  test('bearing and distance match well-known values', () {
    // Riyadh -> roughly west-south-west (~244 deg), ~790 km
    expect(qiblaBearing(24.7136, 46.6753), closeTo(244.7, 1.0));
    expect(kaabaDistanceKm(24.7136, 46.6753), closeTo(790, 15));
    // London -> ~119 deg (south-east), ~4800 km
    expect(qiblaBearing(51.5074, -0.1278), closeTo(118.99, 1.0));
    expect(kaabaDistanceKm(51.5074, -0.1278), closeTo(4795, 60));
    // Jakarta -> ~295 deg (north-west)
    expect(qiblaBearing(-6.2088, 106.8456), closeTo(295.1, 1.5));
    // New York -> ~58 deg (north-east)
    expect(qiblaBearing(40.7128, -74.006), closeTo(58.5, 1.5));
    // At the Kaaba the bearing is defined and in range
    final b = qiblaBearing(21.4, 39.8);
    expect(b, inInclusiveRange(0, 360));
  });

  testWidgets('arrow follows the heading; no sensor shows the static bearing', (t) async {
    final c = StreamController<double?>();
    await t.pumpWidget(MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: QiblaPage(lat: 24.7136, lng: 46.6753, placeName: 'الرياض', source: _Fake(c)))));
    await t.pump();
    expect(find.byKey(const ValueKey('qibla-bearing')), findsOneWidget);
    expect((t.widget<Text>(find.byKey(const ValueKey('qibla-bearing'))).data), contains('244'));
    expect(find.textContaining('غير متاح'), findsOneWidget);
    c.add(244.7); // facing the qibla
    await t.pump(const Duration(milliseconds: 10));
    await t.pump(const Duration(milliseconds: 10));
    expect(find.textContaining('أنت متّجه نحو القبلة'), findsOneWidget);
    c.add(0);
    await t.pump(const Duration(milliseconds: 10));
    await t.pump(const Duration(milliseconds: 10));
    final rot = t.widget<Transform>(find.byKey(const ValueKey('qibla-arrow')));
    expect(rot.transform.getRotation().entry(0, 1).abs(), greaterThan(0.5)); // clearly rotated
    await c.close();
  });
}
