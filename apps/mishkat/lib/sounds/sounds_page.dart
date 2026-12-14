import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

class NatureSound {
  const NatureSound(this.id, this.category, this.title, this.file, this.license, this.author, this.source);
  final String id, category, title, file, license, author, source;
}

List<NatureSound> parseSounds(String json) {
  final m = jsonDecode(json) as Map<String, dynamic>;
  return (m['items'] as List<dynamic>).map((dynamic e) {
    final x = e as Map<String, dynamic>;
    return NatureSound(x['id'] as String, x['category'] as String, x['title'] as String, x['file'] as String,
        x['license'] as String, x['author'] as String, x['source'] as String);
  }).toList();
}

class SoundImage {
  const SoundImage(this.category, this.file, this.license, this.author, this.source);
  final String category, file, license, author, source;
}

Future<Map<String, SoundImage>> loadSoundImages() async {
  try {
    final m = jsonDecode(await rootBundle.loadString('assets/sounds/img/images.json')) as Map<String, dynamic>;
    return <String, SoundImage>{
      for (final e in m['items'] as List<dynamic>)
        (e as Map<String, dynamic>)['category'] as String:
            SoundImage(e['category'] as String, e['file'] as String, e['license'] as String, e['author'] as String, e['source'] as String),
    };
  } catch (_) {
    return <String, SoundImage>{};
  }
}

/// Looping player abstraction (faked in tests).
abstract class SoundPlayer {
  Future<void> play(String assetPath);
  Future<void> stop();
  Future<void> setVolume(double v);
  Future<void> dispose();
}

class JustAudioSoundPlayer implements SoundPlayer {
  final AudioPlayer _p = AudioPlayer();
  @override
  Future<void> play(String assetPath) async {
    await _p.setAsset(assetPath);
    await _p.setLoopMode(LoopMode.one);
    await _p.play();
  }

  @override
  Future<void> stop() => _p.stop();
  @override
  Future<void> setVolume(double v) => _p.setVolume(v);
  @override
  Future<void> dispose() => _p.dispose();
}

Future<List<NatureSound>> loadSounds() async => parseSounds(await rootBundle.loadString('assets/sounds/sounds.json'));

/// Visual identity per category: gradient backdrop + icon (generated, no third-party images).
const Map<String, (IconData, List<Color>)> kSoundLook = <String, (IconData, List<Color>)>{
  'مطر': (Icons.water_drop, <Color>[Color(0xFF5B7C99), Color(0xFF2F4858)]),
  'عواصف': (Icons.thunderstorm, <Color>[Color(0xFF4B4E6D), Color(0xFF1F2033)]),
  'شلالات': (Icons.waterfall_chart, <Color>[Color(0xFF3AA6B9), Color(0xFF1B5E70)]),
  'بحر': (Icons.waves, <Color>[Color(0xFF2E86AB), Color(0xFF0B3C5D)]),
  'أنهار': (Icons.stream, <Color>[Color(0xFF48A9A6), Color(0xFF1D5C63)]),
  'رياح': (Icons.air, <Color>[Color(0xFF8FA3AD), Color(0xFF4E636E)]),
  'ليل': (Icons.nights_stay, <Color>[Color(0xFF30305A), Color(0xFF0E0E24)]),
  'بحيرات': (Icons.pool, <Color>[Color(0xFF6FA8A0), Color(0xFF2F6B66)]),
  'غابات': (Icons.park, <Color>[Color(0xFF4F7942), Color(0xFF1E3B1A)]),
  'طيور': (Icons.flutter_dash, <Color>[Color(0xFFC9A66B), Color(0xFF7A5C2E)]),
  'نار': (Icons.local_fire_department, <Color>[Color(0xFFD9822B), Color(0xFF7A2E0E)]),
  'كهوف': (Icons.terrain, <Color>[Color(0xFF6B5B4E), Color(0xFF2E2620)]),
  'حشرات': (Icons.bug_report, <Color>[Color(0xFF9AA64B), Color(0xFF55601F)]),
};
(IconData, List<Color>) soundLook(String c) =>
    kSoundLook[c] ?? (Icons.graphic_eq, const <Color>[Color(0xFF607D8B), Color(0xFF263238)]);

class SoundsPage extends StatefulWidget {
  const SoundsPage({super.key, required this.config, this.player, this.loader = loadSounds});
  final RemoteConfig config;
  final SoundPlayer? player;
  final Future<List<NatureSound>> Function() loader;
  @override
  State<SoundsPage> createState() => _SoundsPageState();
}

class _SoundsPageState extends State<SoundsPage> {
  late final SoundPlayer _player = widget.player ?? JustAudioSoundPlayer();
  List<NatureSound>? _items;
  Map<String, SoundImage> _images = <String, SoundImage>{};
  NatureSound? _current;
  bool _playing = false;
  double _volume = 0.8;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.loader().then((v) => mounted ? setState(() => _items = v) : null);
    loadSoundImages().then((v) => mounted ? setState(() => _images = v) : null);
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _start(NatureSound s) async {
    try {
      await _player.setVolume(_volume);
      await _player.play('assets/sounds/${s.file.split('/').last}');
      setState(() {
        _current = s;
        _playing = true;
        _error = null;
      });
    } catch (_) {
      setState(() => _error = 'تعذّر تشغيل المقطع');
    }
  }

  Future<void> _toggle(NatureSound s) async {
    if (_playing && _current?.id == s.id) {
      await _player.stop();
      setState(() => _playing = false);
    } else {
      await _start(s);
    }
  }

  Future<void> _step(int d) async {
    final items = _items!;
    final i = items.indexWhere((e) => e.id == _current?.id);
    await _start(items[(i + d + items.length) % items.length]);
  }

  /// Photo backdrop for a category (gradient underneath while it loads or if missing) with a dark scrim for legibility.
  Widget _backdrop(String cat, Widget child, {double? height, BorderRadius? radius}) {
    final look = soundLook(cat);
    final img = _images[cat];
    return ClipRRect(
      borderRadius: radius ?? BorderRadius.circular(18),
      child: Stack(children: <Widget>[
        Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: look.$2)))),
        if (img != null)
          Positioned.fill(
              child: Image.asset(img.file, key: Key('bg-$cat'), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink())),
        Positioned.fill(
            child: DecoratedBox(
                decoration: BoxDecoration(
                    gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[Colors.black.withValues(alpha: 0.10), Colors.black.withValues(alpha: 0.62)])))),
        SizedBox(height: height, child: child),
      ]),
    );
  }

  Widget _bar() {
    final s = _current!;
    return KeyedSubtree(
      key: const Key('sound-bar'),
      child: _backdrop(s.category, radius: const BorderRadius.vertical(top: Radius.circular(24)), Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          Text('${s.category} · ${s.title}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
            IconButton(key: const Key('sound-prev'), color: Colors.white, icon: const Icon(Icons.skip_next), onPressed: () => _step(-1)),
            IconButton(
                key: const Key('sound-toggle'),
                iconSize: 44,
                color: Colors.white,
                icon: Icon(_playing ? Icons.pause_circle_filled : Icons.play_circle_filled),
                onPressed: () => _toggle(s)),
            IconButton(key: const Key('sound-next'), color: Colors.white, icon: const Icon(Icons.skip_previous), onPressed: () => _step(1)),
          ]),
          Row(children: <Widget>[
            const Icon(Icons.volume_down, color: Colors.white),
            Expanded(
              child: Slider(
                key: const Key('sound-volume'),
                value: _volume,
                activeColor: Colors.white,
                onChanged: (v) {
                  setState(() => _volume = v);
                  _player.setVolume(v);
                },
              ),
            ),
            const Icon(Icons.volume_up, color: Colors.white),
          ]),
        ]),
      ),
    )));
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final cats = <String>[];
    for (final s in items ?? const <NatureSound>[]) {
      if (!cats.contains(s.category)) cats.add(s.category);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('الأصوات الطبيعية')),
      bottomNavigationBar: _current == null ? null : _bar(),
      body: !widget.config.featureEnabled('naturalSounds')
          ? const Center(key: Key('sounds-off'), child: Text('هذه الميزة غير متاحة حالياً'))
          : items == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(padding: const EdgeInsets.all(16), children: <Widget>[
                  if (_error != null) Text(_error!, key: const Key('sounds-error')),
                  for (final c in cats) ...<Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 14, bottom: 10),
                      child: _backdrop(
                        c,
                        height: 120,
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Align(
                            alignment: AlignmentDirectional.bottomStart,
                            child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                              Icon(soundLook(c).$1, color: Colors.white),
                              const SizedBox(width: 8),
                              Text(c, key: Key('cat-$c'), style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                            ]),
                          ),
                        ),
                      ),
                    ),
                    for (final s in items.where((e) => e.category == c))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          decoration: BoxDecoration(
                            color: soundLook(c).$2.last.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(18),
                            border: _current?.id == s.id ? Border.all(color: Colors.white, width: 2) : null,
                          ),
                          child: Material(
                            type: MaterialType.transparency,
                            child: ListTile(
                            key: Key('sound-${s.id}'),
                            textColor: Colors.white,
                            iconColor: Colors.white,
                            leading: Icon(_playing && _current?.id == s.id ? Icons.pause_circle : soundLook(c).$1, size: 30),
                            title: Text(s.title),
                            subtitle: Text('${s.author} · ${s.license}',
                                key: Key('credit-${s.id}'), style: const TextStyle(color: Colors.white70, fontSize: 11)),
                            onTap: () => _toggle(s),
                          ),
                          ),
                        ),
                      ),
                  ],
                  if (_images.isNotEmpty)
                    ExpansionTile(
                      key: const Key('photo-credits'),
                      title: const Text('حقوق صور الخلفيات'),
                      children: <Widget>[
                        for (final i in _images.values)
                          ListTile(dense: true, title: Text('${i.category}: ${i.author}'), subtitle: Text('${i.license} · ${i.source}', style: const TextStyle(fontSize: 10))),
                      ],
                    ),
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('المقاطع من ويكيميديا كومنز بتراخيص مفتوحة؛ المؤلف والترخيص ظاهران تحت كل مقطع.',
                        key: Key('sounds-note')),
                  ),
                ]),
    );
  }
}
