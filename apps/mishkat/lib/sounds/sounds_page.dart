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

/// Looping player abstraction (faked in tests).
abstract class SoundPlayer {
  Future<void> play(String assetPath);
  Future<void> stop();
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
  Future<void> dispose() => _p.dispose();
}

Future<List<NatureSound>> loadSounds() async => parseSounds(await rootBundle.loadString('assets/sounds/sounds.json'));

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
  String? _playing;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.loader().then((v) => mounted ? setState(() => _items = v) : null);
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle(NatureSound s) async {
    try {
      if (_playing == s.id) {
        await _player.stop();
        setState(() => _playing = null);
      } else {
        await _player.play('assets/sounds/${s.file.split('/').last}');
        setState(() {
          _playing = s.id;
          _error = null;
        });
      }
    } catch (_) {
      setState(() => _error = 'تعذّر تشغيل المقطع');
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(title: const Text('الأصوات الطبيعية')),
      body: !widget.config.featureEnabled('naturalSounds')
          ? const Center(key: Key('sounds-off'), child: Text('هذه الميزة غير متاحة حالياً'))
          : items == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(padding: const EdgeInsets.all(16), children: <Widget>[
                  if (_error != null) Text(_error!, key: const Key('sounds-error')),
                  for (final s in items)
                    Card(
                      child: ListTile(
                        key: Key('sound-${s.id}'),
                        leading: Icon(_playing == s.id ? Icons.pause_circle : Icons.play_circle),
                        title: Text(s.category),
                        subtitle: Text('${s.author} · ${s.license}', key: Key('credit-${s.id}')),
                        onTap: () => _toggle(s),
                      ),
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
