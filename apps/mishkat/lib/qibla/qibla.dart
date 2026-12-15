import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

/// Coordinates of the Kaaba (Masjid al-Haram), used only to compute direction and distance.
const double kKaabaLat = 21.422487;
const double kKaabaLng = 39.826206;

/// Initial great-circle bearing in degrees (0 = north, clockwise) from a point to the Kaaba.
double qiblaBearing(double lat, double lng) {
  final p1 = lat * math.pi / 180, p2 = kKaabaLat * math.pi / 180;
  final dl = (kKaabaLng - lng) * math.pi / 180;
  final y = math.sin(dl) * math.cos(p2);
  final x = math.cos(p1) * math.sin(p2) - math.sin(p1) * math.cos(p2) * math.cos(dl);
  return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
}

/// Great-circle distance to the Kaaba in kilometres.
double kaabaDistanceKm(double lat, double lng) {
  const r = 6371.0;
  final p1 = lat * math.pi / 180, p2 = kKaabaLat * math.pi / 180;
  final dp = p2 - p1, dl = (kKaabaLng - lng) * math.pi / 180;
  final a = math.pow(math.sin(dp / 2), 2) + math.cos(p1) * math.cos(p2) * math.pow(math.sin(dl / 2), 2);
  return 2 * r * math.asin(math.sqrt(a.toDouble()));
}

/// Device heading source (degrees from magnetic north). Null events mean the sensor is unavailable.
abstract class HeadingSource {
  Stream<double?> get heading;
}

class FlutterCompassSource implements HeadingSource {
  @override
  Stream<double?> get heading => FlutterCompass.events?.map((e) => e.heading) ?? const Stream<double?>.empty();
}

class QiblaPage extends StatelessWidget {
  const QiblaPage({super.key, required this.lat, required this.lng, required this.placeName, HeadingSource? source})
      : _source = source;
  final double lat;
  final double lng;
  final String placeName;
  final HeadingSource? _source;

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    final bearing = qiblaBearing(lat, lng);
    final km = kaabaDistanceKm(lat, lng);
    final src = _source ?? FlutterCompassSource();
    return Scaffold(
      appBar: AppBar(title: const Text('اتجاه القبلة')),
      body: StreamBuilder<double?>(
        stream: src.heading,
        builder: (context, snap) {
          final has = snap.data != null;
          final heading = snap.data ?? 0;
          final angle = (bearing - heading) * math.pi / 180;
          final aligned = has && ((bearing - heading + 540) % 360 - 180).abs() < 3;
          return ListView(padding: const EdgeInsets.all(20), children: <Widget>[
            Text(placeName, textAlign: TextAlign.center, style: tt.titleMedium?.copyWith(color: p.textSecondary)),
            const SizedBox(height: 18),
            Center(
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: aligned ? p.primary.withValues(alpha: 0.14) : p.surface,
                  border: Border.all(color: aligned ? p.primary : p.outline, width: aligned ? 3 : 1.5),
                ),
                child: Stack(alignment: Alignment.center, children: <Widget>[
                  for (final e in <(String, Alignment)>[('ش', Alignment.topCenter), ('ج', Alignment.bottomCenter), ('غ', Alignment.centerLeft), ('ق', Alignment.centerRight)])
                    Align(alignment: e.$2, child: Padding(padding: const EdgeInsets.all(12), child: Text(e.$1, style: tt.titleSmall?.copyWith(color: p.textSecondary)))),
                  Transform.rotate(
                    key: const ValueKey('qibla-arrow'),
                    angle: angle,
                    child: Icon(Icons.navigation, size: 150, color: p.primary),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 22),
            Text('${bearing.round()}° من الشمال', key: const ValueKey('qibla-bearing'), textAlign: TextAlign.center, style: tt.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            Text('المسافة إلى الكعبة: ${km.round()} كم', key: const ValueKey('qibla-distance'), textAlign: TextAlign.center, style: tt.bodyMedium?.copyWith(color: p.textSecondary)),
            const SizedBox(height: 14),
            Text(
              has
                  ? (aligned ? 'أنت متّجه نحو القبلة' : 'أدِر الهاتف حتى يشير السهم إلى الأعلى')
                  : 'مستشعر البوصلة غير متاح الآن. اتجاه القبلة المحسوب ${bearing.round()}° من الشمال؛ استعمل بوصلة خارجية، وابتعد عن المعادن والمغناطيس.',
              key: const ValueKey('qibla-hint'),
              textAlign: TextAlign.center,
              style: tt.bodyMedium,
            ),
            const SizedBox(height: 10),
            Text('الاتجاه محسوب من إحداثيات مدينتك، والبوصلة تقريبية وتتأثر بالمعادن؛ تحقق من اتجاه القبلة في المسجد عند الإمكان.',
                textAlign: TextAlign.center, style: tt.bodySmall?.copyWith(color: p.textSecondary)),
          ]);
        },
      ),
    );
  }
}
