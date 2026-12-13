import 'dart:typed_data';

import 'package:audio_decode/audio_decode.dart';
import 'package:mishkat_quran/mishkat_quran.dart';

import 'video_render.dart';

/// Mono PCM16 @ 44.1 kHz of the recitation of a verse range, with the exact length of every verse.
class RecitationAudio {
  const RecitationAudio(this.samples, this.durations);
  final Int16List samples;

  /// Per-verse span (clip + trailing gap) keyed by ayah number; consecutive and gap-free, so
  /// text shown for verse N starts at the exact sample where its recitation starts.
  final Map<int, Duration> durations;
}

/// Gap of silence after each verse (reciters pause between verses).
const Duration kVerseGap = Duration(milliseconds: 400);

/// Linear-interpolation resampler (voice recitation; quality is sufficient for a 64 kbps AAC track).
Int16List resampleLinear(Int16List src, int from, int to) {
  if (from == to || src.isEmpty) return src;
  final n = (src.length * to / from).round();
  final out = Int16List(n);
  final ratio = from / to;
  for (var i = 0; i < n; i++) {
    final p = i * ratio;
    final i0 = p.floor().clamp(0, src.length - 1);
    final i1 = (i0 + 1).clamp(0, src.length - 1);
    final f = p - i0;
    out[i] = (src[i0] * (1 - f) + src[i1] * f).round();
  }
  return out;
}

Duration _dur(int samples) => Duration(microseconds: (samples * 1e6 / kSampleRate).round());

/// Downloads/reads each ayah file of [reciter] through [fetch], decodes MP3 to PCM and concatenates.
/// Only per-ayah reciters (everyayah) are supported: whole-sura clips have no published ayah timestamps.
Future<RecitationAudio> buildRecitationAudio({
  required Reciter reciter,
  required int sura,
  required int from,
  required int to,
  required Future<Uint8List> Function(String url) fetch,
  void Function(double)? onProgress,
  bool Function()? cancelled,
}) async {
  if (reciter.source != ReciterSource.everyayah) {
    throw ArgumentError('reciter has no per-ayah files');
  }
  final gap = (kVerseGap.inMicroseconds * kSampleRate / 1e6).round();
  final parts = <Int16List>[];
  final durs = <int, Duration>{};
  var total = 0;
  for (var a = from; a <= to; a++) {
    if (cancelled?.call() ?? false) throw StateError('cancelled');
    final url = reciter.ayahUrl(sura, a)!;
    final pcm = decodeAudio(await fetch(url)).toMono();
    final s = resampleLinear(pcm.samples, pcm.sampleRate, kSampleRate);
    final withGap = Int16List(s.length + gap)..setRange(0, s.length, s);
    parts.add(withGap);
    durs[a] = _dur(withGap.length);
    total += withGap.length;
    onProgress?.call((a - from + 1) / (to - from + 1));
  }
  final all = Int16List(total);
  var o = 0;
  for (final p in parts) {
    all.setRange(o, o + p.length, p);
    o += p.length;
  }
  return RecitationAudio(all, durs);
}

/// PCM16 little-endian bytes of frame [i] (exactly kSampleRate/fps samples; silence-padded past the end).
Uint8List audioForFrame(Int16List samples, int i, int fps) {
  final per = kSampleRate ~/ fps;
  final out = Int16List(per);
  final start = i * per;
  if (start < samples.length) {
    final end = (start + per).clamp(0, samples.length);
    out.setRange(0, end - start, samples, start);
  }
  return out.buffer.asUint8List();
}
