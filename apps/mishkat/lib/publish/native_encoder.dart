import 'dart:typed_data';

import 'package:flutter_quick_video_encoder/flutter_quick_video_encoder.dart';

import 'video_render.dart';

/// On-device H.264/AAC MP4 encoder: MediaCodec on Android, AVFoundation on iOS
/// (package flutter_quick_video_encoder, Unlicense, no FFmpeg).
class NativeVideoEncoder implements VideoEncoder {
  String _path = '';
  @override
  Future<void> begin({required int width, required int height, required int fps, required String path}) {
    _path = path;
    return FlutterQuickVideoEncoder.setup(
        width: width,
        height: height,
        fps: fps,
        videoBitrate: 2500000,
        profileLevel: ProfileLevel.any,
        audioChannels: 1,
        audioBitrate: 64000,
        sampleRate: kSampleRate,
        filepath: path,
      );
  }

  @override
  Future<void> addFrame(Uint8List rgba) => FlutterQuickVideoEncoder.appendVideoFrame(rgba);

  @override
  Future<void> addAudio(Uint8List pcm) => FlutterQuickVideoEncoder.appendAudioFrame(pcm);

  @override
  Future<String> finish() async {
    await FlutterQuickVideoEncoder.finish();
    return _path;
  }
}
