import 'dart:async';

import 'package:just_audio/just_audio.dart';

/// Thin abstraction over the audio player so playback logic is testable.
abstract class AudioEngine {
  /// Loads [source] (http(s) URL or local file path) and starts playing.
  Future<void> start(String source);
  Future<void> pause();
  Future<void> resume();
  Future<void> stop();

  /// Emits once each time the current source finishes playing.
  Stream<void> get completed;

  /// Emits when the engine reports an error for the current source.
  Stream<Object> get errors;

  Future<void> dispose();
}

class JustAudioEngine implements AudioEngine {
  JustAudioEngine() {
    _sub = _player.processingStateStream.listen((s) {
      if (s == ProcessingState.completed) _completed.add(null);
    });
  }

  final AudioPlayer _player = AudioPlayer();
  final StreamController<void> _completed = StreamController<void>.broadcast();
  final StreamController<Object> _errors = StreamController<Object>.broadcast();
  late final StreamSubscription<ProcessingState> _sub;

  @override
  Stream<void> get completed => _completed.stream;

  @override
  Stream<Object> get errors => _errors.stream;

  @override
  Future<void> start(String source) async {
    try {
      if (source.startsWith('http')) {
        await _player.setUrl(source);
      } else {
        await _player.setFilePath(source);
      }
      unawaited(_player.play());
    } catch (e) {
      _errors.add(e);
    }
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> resume() async {
    unawaited(_player.play());
  }

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() async {
    await _sub.cancel();
    await _completed.close();
    await _errors.close();
    await _player.dispose();
  }
}
