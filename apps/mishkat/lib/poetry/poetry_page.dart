import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Poem {
  const Poem(this.id, this.title, this.poet, this.poetNote, this.verses, this.source, this.license);
  final String id, title, poet, poetNote, source, license;
  final List<List<String>> verses;

  String get plain => '$title — $poet\n\n${verses.map((v) => '${v[0]}   ${v[1]}').join('\n')}';
}

List<Poem> parsePoems(String json) {
  final m = jsonDecode(json) as Map<String, dynamic>;
  return (m['poems'] as List<dynamic>).map((dynamic e) {
    final x = e as Map<String, dynamic>;
    return Poem(
      x['id'] as String,
      x['title'] as String,
      x['poet'] as String,
      x['poetNote'] as String,
      (x['verses'] as List<dynamic>).map((dynamic v) => (v as List<dynamic>).map((dynamic h) => h as String).toList()).toList(),
      x['source'] as String,
      x['license'] as String,
    );
  }).toList();
}

Future<List<Poem>> loadPoems() async => parsePoems(await rootBundle.loadString('assets/data/poems.json'));

const String kPoetryNote = 'النصوص منقولة من ويكي مصدر العربية كما هي ولم تُقابَل بعدُ بطبعة مطبوعة؛ قد تحتوي أخطاء نقل.';

class PoetryPage extends StatefulWidget {
  const PoetryPage({
    super.key,
    required this.prefs,
    required this.config,
    this.loader = loadPoems,
    this.share = _defaultShare,
  });
  final SharedPreferences prefs;
  final RemoteConfig config;
  final Future<List<Poem>> Function() loader;
  final Future<void> Function(String text) share;
  static Future<void> _defaultShare(String t) => Share.share(t);
  @override
  State<PoetryPage> createState() => _PoetryPageState();
}

class _PoetryPageState extends State<PoetryPage> {
  List<Poem>? _poems;
  late Set<String> _fav = (widget.prefs.getStringList('poetry.fav') ?? <String>[]).toSet();

  @override
  void initState() {
    super.initState();
    widget.loader().then((v) => mounted ? setState(() => _poems = v) : null);
  }

  void _toggleFav(String id) {
    setState(() => _fav.contains(id) ? _fav.remove(id) : _fav.add(id));
    widget.prefs.setStringList('poetry.fav', _fav.toList());
  }

  @override
  Widget build(BuildContext context) {
    final poems = _poems;
    return Scaffold(
      appBar: AppBar(title: const Text('الشعر')),
      body: poems == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: <Widget>[
              const Text(kPoetryNote, key: Key('poetry-note')),
              for (final p in poems)
                Card(
                  child: ListTile(
                    key: Key('poem-${p.id}'),
                    title: Text(p.title),
                    subtitle: Text('${p.poet} · ${p.poetNote} · ${p.verses.length} بيتاً'),
                    trailing: _fav.contains(p.id) ? const Icon(Icons.favorite) : null,
                    onTap: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
                      builder: (_) => Directionality(
                          textDirection: TextDirection.rtl,
                          child: _PoemView(poem: p, config: widget.config, fav: _fav.contains(p.id), onFav: () => _toggleFav(p.id), share: widget.share)),
                    )),
                  ),
                ),
            ]),
    );
  }
}

class _PoemView extends StatefulWidget {
  const _PoemView({required this.poem, required this.config, required this.fav, required this.onFav, required this.share});
  final Poem poem;
  final RemoteConfig config;
  final bool fav;
  final VoidCallback onFav;
  final Future<void> Function(String) share;
  @override
  State<_PoemView> createState() => _PoemViewState();
}

class _PoemViewState extends State<_PoemView> {
  late bool _fav = widget.fav;
  String? _msg;

  @override
  Widget build(BuildContext context) {
    final p = widget.poem;
    final c = widget.config;
    return Scaffold(
      appBar: AppBar(title: Text(p.title), actions: <Widget>[
        if (c.buttonVisible('poetry.favorite'))
          IconButton(
              key: const Key('poem-fav'),
              icon: Icon(_fav ? Icons.favorite : Icons.favorite_border),
              onPressed: () {
                widget.onFav();
                setState(() => _fav = !_fav);
              }),
        if (c.buttonVisible('poetry.copy'))
          IconButton(
              key: const Key('poem-copy'),
              icon: const Icon(Icons.copy),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: p.plain));
                setState(() => _msg = 'تم النسخ');
              }),
        if (c.buttonVisible('poetry.share'))
          IconButton(key: const Key('poem-share'), icon: const Icon(Icons.share), onPressed: () => widget.share(p.plain)),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: <Widget>[
        if (_msg != null) Text(_msg!, key: const Key('poem-msg')),
        for (final v in p.verses)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: <Widget>[
              Expanded(child: Text(v[0], textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, height: 1.8))),
              const SizedBox(width: 12),
              Expanded(child: Text(v[1], textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, height: 1.8))),
            ]),
          ),
        const Divider(),
        Text('المصدر: ${p.source}', key: const Key('poem-source'), style: const TextStyle(fontSize: 12)),
        Text(p.license, style: const TextStyle(fontSize: 12)),
        const Text(kPoetryNote, style: TextStyle(fontSize: 12)),
      ]),
    );
  }
}
