import 'package:flutter/services.dart';
import 'page_lines.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mishkat_quran/mishkat_quran.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'audio/audio_downloads.dart';
import 'audio/audio_engine.dart';
import 'audio/recitation_controller.dart';
import 'quran_loader.dart';
import 'quran_store.dart';
import 'reader_page.dart';

/// Entry point of the Quran section. Honors the remote "quran" section switch.
/// Dependencies are injectable for tests.
class QuranTab extends StatefulWidget {
  const QuranTab({
    super.key,
    required this.prefs,
    required this.config,
    this.engineFactory,
    this.downloadsFactory,
    this.assetLoader,
  });

  final SharedPreferences prefs;
  final RemoteConfig config;
  final AudioEngine Function()? engineFactory;
  final Future<AudioDownloads?> Function()? downloadsFactory;
  final Future<(QuranData, Tafsir)> Function()? assetLoader;

  @override
  State<QuranTab> createState() => _QuranTabState();
}

class _Ready {
  _Ready(this.store, this.player, this.downloads);
  final QuranStore store;
  final RecitationController player;
  final AudioDownloads? downloads;
}

class _QuranTabState extends State<QuranTab> {
  late final Future<_Ready> _ready = _init();
  RecitationController? _player;

  Future<_Ready> _init() async {
    final (data, tafsir) = await (widget.assetLoader ?? loadQuranAssets)();
    final store = QuranStore(data: data, tafsir: tafsir, prefs: widget.prefs);
    try {
      store.layout = PageLayout.parse(await rootBundle.loadString('assets/data/page-lines.json'));
    } catch (_) {
      store.layout = null; // flowing text still works
    }
    AudioDownloads? dl;
    try {
      dl = await (widget.downloadsFactory ?? _defaultDownloads)();
    } catch (_) {
      dl = null; // offline audio unavailable on this platform; streaming still works
    }
    final engine = (widget.engineFactory ?? JustAudioEngine.new)();
    final player = RecitationController(engine: engine, data: data, downloads: dl);
    _player = player;
    return _Ready(store, player, dl);
  }

  static Future<AudioDownloads?> _defaultDownloads() async {
    final base = await getApplicationDocumentsDirectory();
    return AudioDownloads(dir: Directory('${base.path}/quran_audio'));
  }

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.config.sectionEnabled('quran')) {
      return const Center(child: Text('هذا القسم غير متاح حالياً.', key: ValueKey('quran-disabled')));
    }
    return FutureBuilder<_Ready>(
      future: _ready,
      builder: (context, snap) {
        if (snap.hasError) {
          return const Center(child: Text('تعذّر تحميل المصحف.', key: ValueKey('quran-error')));
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final r = snap.data!;
        return ReaderPage(store: r.store, player: r.player, config: widget.config, downloads: r.downloads);
      },
    );
  }
}
