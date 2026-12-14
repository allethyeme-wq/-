import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mishkat_app/publish/native_encoder.dart';
import 'package:mishkat_app/publish/publish_page.dart';
import 'package:mishkat_app/publish/recitation_audio.dart';
import 'package:mishkat_app/publish/video_render.dart';
import 'package:mishkat_app/quran/quran_loader.dart';
import 'package:mishkat_quran/mishkat_quran.dart';
import 'package:audio_decode/audio_decode.dart';
import 'package:http/http.dart' as http;
import 'package:mishkat_app/publish/file_sink.dart';
import 'package:path_provider/path_provider.dart';

Uint8List _wav(double seconds, int rate, double hz) {
  final n = (seconds * rate).round();
  final b = BytesBuilder();
  void s(String x) => b.add(x.codeUnits);
  void i32(int v) => b.add((ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List());
  void i16(int v) => b.add((ByteData(2)..setUint16(0, v, Endian.little)).buffer.asUint8List());
  s('RIFF');
  i32(36 + n * 2);
  s('WAVEfmt ');
  i32(16);
  i16(1);
  i16(1);
  i32(rate);
  i32(rate * 2);
  i16(2);
  i16(16);
  s('data');
  i32(n * 2);
  for (var k = 0; k < n; k++) {
    i16((sin(2 * pi * hz * k / rate) * 10000).round() & 0xFFFF);
  }
  return b.toBytes();
}

/// Minimal MP4 box walker: returns {handler: durationSeconds} for each track.
Map<String, double> _tracks(Uint8List f) {
  final bd = ByteData.sublistView(f);
  final out = <String, double>{};
  void walk(int start, int end, List<String> path, Map<String, Object> ctx) {
    var p = start;
    while (p + 8 <= end) {
      var size = bd.getUint32(p);
      final type = String.fromCharCodes(f.sublist(p + 4, p + 8));
      var hdr = 8;
      if (size == 1) {
        size = bd.getUint64(p + 8);
        hdr = 16;
      }
      if (size == 0) size = end - p;
      if (size < hdr) return;
      final body = p + hdr, bodyEnd = min(p + size, end);
      if (type == 'moov' || type == 'trak' || type == 'mdia') {
        walk(body, bodyEnd, [...path, type], ctx);
        if (type == 'trak' && ctx['h'] != null && ctx['d'] != null) {
          out[ctx['h']! as String] = ctx['d']! as double;
          ctx.clear();
        }
      } else if (type == 'hdlr') {
        ctx['h'] = String.fromCharCodes(f.sublist(body + 8, body + 12));
      } else if (type == 'mdhd') {
        final v = f[body];
        final ts = v == 1 ? bd.getUint32(body + 20) : bd.getUint32(body + 12);
        final du = v == 1 ? bd.getUint64(body + 24) : bd.getUint32(body + 16);
        ctx['d'] = du / ts;
      }
      p += size;
    }
  }

  walk(0, f.length, <String>[], <String, Object>{});
  return out;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('REAL native encoder: renders verses + recitation audio into an MP4 with synchronized tracks', (t) async {
    final (data, _) = await loadQuranAssets();
    final rec = await buildRecitationAudio(
        reciter: alafasy, sura: 112, from: 1, to: 4, fetch: (u) async => _wav(1.2, 44100, 330 + (u.hashCode % 5) * 50.0));
    final plan = buildPlan(data, 112, 1, 4, clipDurations: rec.durations);
    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/it_video.mp4';
    if (File(path).existsSync()) File(path).deleteSync();
    final out = await t.runAsync(() => renderVideo(
        plan: plan, encoder: NativeVideoEncoder(), path: path, style: kCardStyles.first, width: 360, height: 640, fps: 15, audio: rec.samples));
    final f = File(out!);
    expect(f.existsSync(), isTrue);
    final bytes = f.readAsBytesSync();
    expect(bytes.length, greaterThan(20000));
    expect(String.fromCharCodes(bytes.sublist(4, 8)), 'ftyp');
    final tr = _tracks(bytes);
    // ignore: avoid_print
    print('TRACKS $tr expected ${plan.total.inMilliseconds / 1000}s size ${bytes.length}');
    expect(tr.keys, containsAll(<String>['vide', 'soun']));
    final expected = plan.total.inMilliseconds / 1000;
    expect(tr['vide']!, closeTo(expected, 0.4));
    expect(tr['soun']!, closeTo(expected, 0.4));
    expect((tr['vide']! - tr['soun']!).abs(), lessThan(0.3));
  });

  testWidgets('REAL recitation (everyayah files, downloaded over the network) -> synced MP4 saved by SystemSink', (t) async {
    final (data, _) = await loadQuranAssets();
    final sizes = <int, int>{};
    final rec = await t.runAsync(() => buildRecitationAudio(
        reciter: alafasy,
        sura: 112,
        from: 1,
        to: 4,
        fetch: (u) async {
          final r = await http.get(Uri.parse(u));
          expect(r.statusCode, 200, reason: u);
          sizes[u.hashCode] = r.bodyBytes.length;
          return r.bodyBytes;
        }));
    expect(sizes.length, 4);
    // Each verse span = decoded clip + fixed gap; clips must be real speech (seconds long, not silent).
    for (var a = 1; a <= 4; a++) {
      final span = rec!.durations[a]!.inMilliseconds / 1000;
      // ignore: avoid_print
      print('AYAH $a span ${span}s');
      expect(span, greaterThan(1.5));
    }
    var offset = 0;
    for (var a = 1; a <= 4; a++) {
      final n = (rec!.durations[a]!.inMicroseconds * kSampleRate / 1e6).round();
      final speech = rec.samples.sublist(offset, offset + n - (kVerseGap.inMicroseconds * kSampleRate / 1e6).round());
      final rms = sqrt(speech.fold<double>(0, (acc, v) => acc + v * v) / speech.length);
      // ignore: avoid_print
      print('AYAH $a rms ${rms.round()}');
      expect(rms, greaterThan(300), reason: 'ayah $a should contain audible recitation');
      // The recitation must be audible right at the start of the verse span (no leading dead air > 0.5 s).
      final head = speech.sublist(0, (0.5 * kSampleRate).round());
      expect(head.any((v) => v.abs() > 500), isTrue, reason: 'ayah $a starts late');
      offset += n;
    }
    final plan = buildPlan(data, 112, 1, 4, clipDurations: rec!.durations);
    final sink = SystemSink();
    final path = await t.runAsync(() => sink.videoPath('it-real-112.mp4'));
    final out = await t.runAsync(() => renderVideo(
        plan: plan, encoder: NativeVideoEncoder(), path: path!, style: kCardStyles.first, width: 360, height: 640, fps: 15, audio: rec.samples));
    final bytes = File(out!).readAsBytesSync();
    final tr = _tracks(bytes);
    // ignore: avoid_print
    print('REAL TRACKS $tr expected ${plan.total.inMilliseconds / 1000}s size ${bytes.length}');
    expect(tr.keys, containsAll(<String>['vide', 'soun']));
    expect((tr['vide']! - tr['soun']!).abs(), lessThan(0.3));
    expect(tr['soun']!, closeTo(plan.total.inMilliseconds / 1000, 0.4));
  });
}
