import 'dart:convert';
import 'dart:math' as math;

import 'dart:async';

import 'package:flutter/material.dart';
import '../ui/live_backgrounds.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import '../ui/mishkat_ui.dart';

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
/// Which moving scene goes with each sound category.
const Map<String, LiveScene> kSoundScene = <String, LiveScene>{
  'بحر': LiveScene.waves,
  'بحيرات': LiveScene.waves,
  'أنهار': LiveScene.waves,
  'شلالات': LiveScene.waves,
  'مطر': LiveScene.rain,
  'عواصف': LiveScene.rain,
  'رياح': LiveScene.wind,
  'غابات': LiveScene.wind,
  'طيور': LiveScene.birds,
  'ليل': LiveScene.stars,
  'حشرات': LiveScene.stars,
  'كهوف': LiveScene.clouds,
  'نار': LiveScene.sunset,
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
  Timer? _sleep;
  int? _sleepMinutes;
  String _filter = '';

  @override
  void initState() {
    super.initState();
    widget.loader().then((v) => mounted ? setState(() => _items = v) : null);
    loadSoundImages().then((v) => mounted ? setState(() => _images = v) : null);
  }

  @override
  void dispose() {
    _sleep?.cancel();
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

  void _setSleep(int? minutes) {
    _sleep?.cancel();
    _sleepMinutes = minutes;
    if (minutes != null) {
      _sleep = Timer(Duration(minutes: minutes), () async {
        await _player.stop();
        if (mounted) setState(() {
          _playing = false;
          _sleepMinutes = null;
        });
      });
    }
    setState(() {});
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
        // Moving scene when allowed; the licensed still photo (with its credit) when the user turned motion off.
        Positioned.fill(
          child: ValueListenableBuilder<bool>(
            valueListenable: LiveBackgrounds.enabled,
            builder: (context, live, _) => (live && kSoundScene[cat] != null)
                ? LiveBackground(key: Key('live-$cat'), scene: kSoundScene[cat]!)
                : (img == null
                    ? const SizedBox.shrink()
                    : Image.asset(img.file, key: Key('bg-$cat'), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink())),
          ),
        ),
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
    final tt = Theme.of(context).textTheme;
    return KeyedSubtree(
      key: const Key('sound-bar'),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: _backdrop(
            s.category,
            radius: BorderRadius.circular(28),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
              child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                Row(children: <Widget>[
                  _Equalizer(active: _playing, color: Colors.white),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                      Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.titleSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                      Text(s.category, style: tt.bodySmall?.copyWith(color: Colors.white70)),
                    ]),
                  ),
                  PopupMenuButton<int>(
                    key: const Key('sound-timer'),
                    tooltip: 'مؤقت النوم',
                    icon: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                      const Icon(Icons.bedtime_outlined, color: Colors.white, size: 22),
                      if (_sleepMinutes != null) Padding(padding: const EdgeInsets.only(left: 4), child: Text('$_sleepMinutes د', key: const Key('sleep-label'), style: const TextStyle(color: Colors.white, fontSize: 12))),
                    ]),
                    onSelected: (v) => _setSleep(v == 0 ? null : v),
                    itemBuilder: (_) => <PopupMenuEntry<int>>[
                      const PopupMenuItem<int>(value: 15, child: Text('إيقاف بعد 15 دقيقة')),
                      const PopupMenuItem<int>(value: 30, child: Text('إيقاف بعد 30 دقيقة')),
                      const PopupMenuItem<int>(value: 60, child: Text('إيقاف بعد ساعة')),
                      if (_sleepMinutes != null) const PopupMenuItem<int>(value: 0, child: Text('إلغاء المؤقت')),
                    ],
                  ),
                ]),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
                  IconButton(key: const Key('sound-prev'), color: Colors.white, iconSize: 30, icon: const Icon(Icons.skip_next_rounded), onPressed: () => _step(-1)),
                  const SizedBox(width: 6),
                  Container(
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: IconButton(
                        key: const Key('sound-toggle'),
                        iconSize: 36,
                        color: Colors.black87,
                        icon: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                        onPressed: () => _toggle(s)),
                  ),
                  const SizedBox(width: 6),
                  IconButton(key: const Key('sound-next'), color: Colors.white, iconSize: 30, icon: const Icon(Icons.skip_previous_rounded), onPressed: () => _step(1)),
                ]),
                Row(children: <Widget>[
                  const Icon(Icons.volume_down, color: Colors.white, size: 20),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(trackHeight: 3, activeTrackColor: Colors.white, inactiveTrackColor: Colors.white30, thumbColor: Colors.white),
                      child: Slider(
                        key: const Key('sound-volume'),
                        value: _volume,
                        onChanged: (v) {
                          setState(() => _volume = v);
                          _player.setVolume(v);
                        },
                      ),
                    ),
                  ),
                  const Icon(Icons.volume_up, color: Colors.white, size: 20),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tile(NatureSound s, String c) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    final look = soundLook(c);
    final img = _images[c];
    final playing = _playing && _current?.id == s.id;
    final spec = context.mishkat;
    final shape = spec.isBase
        ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: playing ? p.primary : p.outline, width: playing ? 1.8 : 1))
        : mishkatSurfaceShape(spec.button, borderColor: playing ? p.primary : p.outline, borderWidth: playing ? 1.8 : 1);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        decoration: ShapeDecoration(
          shape: shape,
          color: playing ? Color.alphaBlend(p.primary.withValues(alpha: 0.07), p.surface) : p.surface,
          shadows: playing ? <BoxShadow>[BoxShadow(color: p.primary.withValues(alpha: 0.22), blurRadius: 18, offset: const Offset(0, 6))] : const <BoxShadow>[],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: Key('sound-${s.id}'),
            customBorder: shape,
            onTap: () => _toggle(s),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    width: 58,
                    height: 58,
                    child: Stack(fit: StackFit.expand, children: <Widget>[
                      DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: look.$2))),
                      if (img != null) Image.asset(img.file, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                      Container(color: Colors.black.withValues(alpha: 0.28)),
                      Center(child: playing ? _Equalizer(active: true, color: Colors.white, bars: 4) : Icon(look.$1, color: Colors.white, size: 26)),
                    ]),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                    Text(s.title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: p.textPrimary)),
                    const SizedBox(height: 2),
                    Text('${s.author} · ${s.license}', key: Key('credit-${s.id}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodySmall?.copyWith(color: p.textSecondary, fontSize: 11)),
                  ]),
                ),
                IconBadge(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 40, filled: playing),
              ]),
            ),
          ),
        ),
      ),
    );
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
              : ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 28), children: <Widget>[
                  if (_error != null) Text(_error!, key: const Key('sounds-error')),
                  SizedBox(
                    height: 44,
                    child: ListView(scrollDirection: Axis.horizontal, children: <Widget>[
                      for (final c in <String>['', ...cats])
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ChoiceChip(
                            key: Key('filter-${c.isEmpty ? 'all' : c}'),
                            avatar: c.isEmpty ? const Icon(Icons.apps, size: 18) : Icon(soundLook(c).$1, size: 18),
                            label: Text(c.isEmpty ? 'الكل' : c),
                            selected: _filter == c,
                            onSelected: (_) => setState(() => _filter = c),
                          ),
                        ),
                    ]),
                  ),
                  for (final c in cats.where((c) => _filter.isEmpty || _filter == c)) ...<Widget>[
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
                    for (final s in items.where((e) => e.category == c)) _tile(s, c),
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

/// Animated level bars (static under reduced motion or when idle).
class _Equalizer extends StatefulWidget {
  const _Equalizer({required this.active, required this.color, this.bars = 3});
  final bool active;
  final Color color;
  final int bars;

  @override
  State<_Equalizer> createState() => _EqualizerState();
}

class _EqualizerState extends State<_Equalizer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Equalizer old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final animate = widget.active && !MishkatMotion.of(context).reduced;
    if (animate && !_c.isAnimating) {
      _c.repeat();
    } else if (!animate && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 8.0 * widget.bars + 3.0 * (widget.bars - 1),
      height: 26,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: <Widget>[
          for (var i = 0; i < widget.bars; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: 3),
            Container(
              width: 8,
              height: 6 + 20 * (widget.active ? (0.5 + 0.5 * _wave(_c.value + i * 0.23)) : 0.3),
              decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(3)),
            ),
          ],
        ]),
      ),
    );
  }

  double _wave(double t) => (1 + math.sin(t * 2 * math.pi)) / 2;
}
