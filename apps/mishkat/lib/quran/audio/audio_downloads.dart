import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:mishkat_quran/mishkat_quran.dart';

/// Offline audio storage. Files come only from the catalog URLs (everyayah.com
/// and the public nourelquran.com download links) and are kept unmodified.
class AudioDownloads {
  AudioDownloads({required this.dir, http.Client? client}) : _client = client ?? http.Client();

  final Directory dir;
  final http.Client _client;

  String _fileName(String url) {
    final u = Uri.parse(url);
    final id = u.queryParameters['id'];
    if (id != null) return 'nq_$id.mp3';
    final segs = u.pathSegments;
    return '${segs[segs.length - 2]}_${segs.last}';
  }

  File _file(String url) => File('${dir.path}/${_fileName(url)}');

  /// Local path if [url] has been downloaded, else null.
  String? localFor(String url) {
    final f = _file(url);
    return f.existsSync() && f.lengthSync() > 0 ? f.path : null;
  }

  Future<void> downloadUrl(String url) async {
    if (localFor(url) != null) return;
    final res = await _client.get(Uri.parse(url));
    if (res.statusCode != 200 || res.bodyBytes.isEmpty) {
      throw HttpException('HTTP ${res.statusCode}', uri: Uri.parse(url));
    }
    await dir.create(recursive: true);
    final f = _file(url);
    final tmp = File('${f.path}.part');
    await tmp.writeAsBytes(res.bodyBytes, flush: true);
    await tmp.rename(f.path);
  }

  /// URLs needed to listen to a whole sura with [r] (clips for Masad).
  List<String> urlsForSura(Reciter r, int sura, int ayahCount) {
    if (r.source == ReciterSource.nourelquran) {
      return r.clips.where((c) => c.sura == sura).map((c) => c.url).toList();
    }
    return [for (var a = 1; a <= ayahCount; a++) r.ayahUrl(sura, a)!];
  }

  bool isSuraDownloaded(Reciter r, int sura, int ayahCount) {
    final urls = urlsForSura(r, sura, ayahCount);
    return urls.isNotEmpty && urls.every((u) => localFor(u) != null);
  }

  /// Downloads sequentially; [onProgress] gets (done, total).
  Future<void> downloadSura(Reciter r, int sura, int ayahCount,
      {void Function(int done, int total)? onProgress}) async {
    final urls = urlsForSura(r, sura, ayahCount);
    for (var i = 0; i < urls.length; i++) {
      await downloadUrl(urls[i]);
      onProgress?.call(i + 1, urls.length);
    }
  }

  Future<void> deleteSura(Reciter r, int sura, int ayahCount) async {
    for (final u in urlsForSura(r, sura, ayahCount)) {
      final f = _file(u);
      if (f.existsSync()) await f.delete();
    }
  }
}
