import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:share_plus/share_plus.dart';
import '../publish/text_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/mishkat_ui.dart';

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
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: <Widget>[
              FadeSlideIn(
                index: 0,
                child: HeroPanel(
                  padding: const EdgeInsets.all(18),
                  child: Row(children: <Widget>[
                    Icon(Icons.auto_stories_outlined, color: context.mishkat.palette.onPrimary, size: 30),
                    const SizedBox(width: 14),
                    Expanded(child: Text(kPoetryNote, key: const Key('poetry-note'), style: TextStyle(color: context.mishkat.palette.onPrimary, fontSize: 12.5, height: 1.7))),
                  ]),
                ),
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < poems.length; i++)
                FadeSlideIn(
                  index: i + 1,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: PressCard(
                      key: Key('poem-${poems[i].id}'),
                      onTap: () => Navigator.of(context).push<void>(PageRouteBuilder<void>(
                        transitionDuration: const Duration(milliseconds: 320),
                        pageBuilder: (_, __, ___) => Directionality(
                            textDirection: TextDirection.rtl,
                            child: _PoemView(poem: poems[i], config: widget.config, fav: _fav.contains(poems[i].id), onFav: () => _toggleFav(poems[i].id), share: widget.share)),
                        transitionsBuilder: (_, anim, __, child) => FadeTransition(
                            opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
                            child: SlideTransition(position: Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)), child: child)),
                      )),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(children: <Widget>[
                          const IconBadge(Icons.format_quote_rounded),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                              Text(poems[i].title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                              const SizedBox(height: 3),
                              Text('${poems[i].poet} · ${poems[i].poetNote}', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.mishkat.palette.textSecondary)),
                            ]),
                          ),
                          const SizedBox(width: 8),
                          StatusChip('${poems[i].verses.length} بيتاً', tone: ChipTone.neutral),
                          if (_fav.contains(poems[i].id)) Padding(padding: const EdgeInsets.only(right: 6), child: Icon(Icons.favorite, color: context.mishkat.palette.accent, size: 20)),
                        ]),
                      ),
                    ),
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
        if (c.buttonVisible('poetry.share'))
          IconButton(
              key: const Key('poem-card'),
              tooltip: 'بطاقة',
              icon: const Icon(Icons.image_outlined),
              onPressed: () => showTextCardSheet(context,
                  lines: <String>[for (final v in p.verses) '${v[0]}   ◆   ${v[1]}'],
                  attribution: '${p.poet} — ${p.title}\nالمصدر: ${p.source}',
                  fileName: 'poem-${p.id}.png',
                  selectable: true)),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: <Widget>[
        if (_msg != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: StatusChip(_msg!, key: const Key('poem-msg'), icon: Icons.check_circle_outline, tone: ChipTone.good)),
        SectionCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(children: <Widget>[
            for (var i = 0; i < p.verses.length; i++) ...<Widget>[
              if (i > 0) Divider(height: 1, color: context.mishkat.palette.outline.withValues(alpha: 0.6)),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(children: <Widget>[
                  Expanded(child: Text(p.verses[i][0], textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, height: 1.9))),
                  Container(width: 1, height: 30, margin: const EdgeInsets.symmetric(horizontal: 8), color: context.mishkat.palette.outline),
                  Expanded(child: Text(p.verses[i][1], textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, height: 1.9))),
                ]),
              ),
            ],
          ]),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'المصدر والترخيص',
          icon: Icons.source_outlined,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Text('المصدر: ${p.source}', key: const Key('poem-source'), style: const TextStyle(fontSize: 12.5, height: 1.7)),
            Text(p.license, style: const TextStyle(fontSize: 12.5, height: 1.7)),
            const SizedBox(height: 6),
            const Text(kPoetryNote, style: TextStyle(fontSize: 12, height: 1.7)),
          ]),
        ),
      ]),
    );
  }
}
