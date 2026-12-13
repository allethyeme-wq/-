import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'publish_page.dart';

/// Saves into the app's documents folder and shares via the system sheet.
class SystemSink implements PublishSink {
  Future<File> _write(Uint8List png, String name) async {
    final dir = await getApplicationDocumentsDirectory();
    final out = Directory('${dir.path}/verse_cards')..createSync(recursive: true);
    return File('${out.path}/$name')..writeAsBytesSync(png);
  }

  @override
  Future<String> save(Uint8List png, String name) async => (await _write(png, name)).path;

  @override
  Future<void> share(Uint8List png, String name, String text) async {
    final f = await _write(png, name);
    await Share.shareXFiles(<XFile>[XFile(f.path, mimeType: 'image/png')], text: text);
  }

  @override
  Future<String> videoPath(String name) async {
    final dir = await getApplicationDocumentsDirectory();
    final out = Directory('${dir.path}/verse_videos')..createSync(recursive: true);
    return '${out.path}/$name';
  }

  @override
  Future<void> shareFile(String path, String mime, String text) =>
      Share.shareXFiles(<XFile>[XFile(path, mimeType: mime)], text: text);
}
