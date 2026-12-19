import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:mishkat_quran/mishkat_quran.dart';

import '../ui/live_backgrounds.dart';
import 'publish_page.dart';
import 'recitation_audio.dart';

/// One verse on the video timeline.
class VideoSegment {
  const VideoSegment({required this.sura, required this.aya, required this.text, required this.start, required this.duration});
  final int sura;
  final int aya;
  final String text; // exact Tanzil text
  final Duration start;
  final Duration duration;
  Duration get end => start + duration;
}

class VideoPlan {
  const VideoPlan(this.segments, this.reference);
  final List<VideoSegment> segments;
  final String reference;
  Duration get total => segments.isEmpty ? Duration.zero : segments.last.end;
  int frameCount(int fps) => (total.inMicroseconds * fps / 1e6).round();

  /// The segment shown at [t], or null after the end.
  VideoSegment? at(Duration t) {
    for (final s in segments) {
      if (t >= s.start && t < s.end) return s;
    }
    return null;
  }
}

/// Fallback reading time per verse when no recitation clip duration is known:
/// ~0.55 s per word, never under 3 s.
Duration estimateDuration(String text) {
  final words = text.trim().split(RegExp(r'\s+')).length;
  final ms = (words * 550).clamp(3000, 60000);
  return Duration(milliseconds: ms);
}

/// Builds the timeline: each verse lasts as long as its recitation clip when
/// [clipDurations] knows it (so text and recitation stay in step), otherwise the estimate.
VideoPlan buildPlan(QuranData data, int sura, int from, int to, {Map<int, Duration>? clipDurations}) {
  var cursor = Duration.zero;
  final segs = <VideoSegment>[];
  for (var a = from; a <= to; a++) {
    final text = data.ayah(sura, a)?.text ?? '';
    final d = clipDurations?[a] ?? estimateDuration(text);
    segs.add(VideoSegment(sura: sura, aya: a, text: text, start: cursor, duration: d));
    cursor += d;
  }
  return VideoPlan(segs, rangeReference(data, sura, from, to));
}

abstract class VideoEncoder {
  Future<void> begin({required int width, required int height, required int fps, required String path});
  Future<void> addFrame(Uint8List rgba);

  /// PCM16 mono 44.1 kHz for one frame's duration (silence, or the recitation slice for this frame).
  Future<void> addAudio(Uint8List pcm);
  Future<String> finish();
}

const int kSampleRate = 44100;

/// Fade in/out time at the ends of each verse.
const Duration kFade = Duration(milliseconds: 350);

double _alpha(Duration t, VideoSegment s) {
  final inT = (t - s.start).inMilliseconds, outT = (s.end - t).inMilliseconds, f = kFade.inMilliseconds;
  final a = (inT < f ? inT / f : 1.0).clamp(0.0, 1.0);
  final b = (outT < f ? outT / f : 1.0).clamp(0.0, 1.0);
  return a < b ? a : b;
}

class _SegPainter {
  _SegPainter(this.tp);
  final TextPainter tp;
}

/// Renders every frame (text painted with TextPainter on a canvas, no widget tree)
/// and feeds the encoder. Returns the output path.
Future<String> renderVideo({
  required VideoPlan plan,
  required VideoEncoder encoder,
  required String path,
  required CardStyle style,
  int width = 720,
  int height = 1280,
  int fps = 15,
  void Function(double progress)? onProgress,
  bool Function()? cancelled,
  Int16List? audio,
  LiveScene? scene,
}) async {
  assert(kSampleRate % fps == 0, 'fps must divide the sample rate');
  final total = plan.frameCount(fps);
  // With a live scene the text is white over a dark scrim; the scene is a pure function of frame time,
  // so audio slicing and frame count are untouched.
  final fg = scene == null ? style.foreground : const Color(0xFFFFFFFF);
  final painters = <VideoSegment, _SegPainter>{};
  for (final s in plan.segments) {
    final tp = TextPainter(
      text: TextSpan(
          text: s.text,
          style: TextStyle(fontFamily: 'KFGQPCHafs', package: 'mishkat_quran', fontSize: 44, height: 2, color: fg)),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
    )..layout(maxWidth: width * 0.84);
    painters[s] = _SegPainter(tp);
  }
  final refPainter = TextPainter(
    text: TextSpan(text: plan.reference, style: TextStyle(fontSize: 26, color: fg.withValues(alpha: 0.75))),
    textDirection: TextDirection.rtl,
  )..layout(maxWidth: width * 0.84);
  final audioBytes = Uint8List((kSampleRate ~/ fps) * 2); // zeros = silence
  await encoder.begin(width: width, height: height, fps: fps, path: path);
  for (var i = 0; i < total; i++) {
    if (cancelled?.call() ?? false) throw StateError('cancelled');
    final t = Duration(microseconds: (i * 1e6 / fps).round());
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    c.drawRect(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), Paint()..color = style.background);
    if (scene != null) {
      paintLiveScene(c, Size(width.toDouble(), height.toDouble()), scene, i / fps);
      c.drawRect(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), Paint()..color = const Color(0x61000000));
    }
    final seg = plan.at(t) ?? plan.segments.last;
    final tp = painters[seg]!.tp;
    final a = _alpha(t, seg);
    c.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, a));
    tp.paint(c, Offset((width - tp.width) / 2, (height - tp.height) / 2));
    c.restore();
    refPainter.paint(c, Offset((width - refPainter.width) / 2, height - 160.0));
    final img = await rec.endRecording().toImage(width, height);
    final bd = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    img.dispose();
    await encoder.addFrame(bd!.buffer.asUint8List());
    await encoder.addAudio(audio == null ? audioBytes : audioForFrame(audio, i, fps));
    onProgress?.call((i + 1) / total);
  }
  return encoder.finish();
}
