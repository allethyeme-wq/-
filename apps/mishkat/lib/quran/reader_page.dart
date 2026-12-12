import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:mishkat_quran/mishkat_quran.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import 'audio/audio_downloads.dart';
import 'audio/recitation_controller.dart';
import 'ayah_sheet.dart';
import 'index_page.dart';
import 'quran_store.dart';
import 'quran_ui_helpers.dart';
import 'recitation_bar.dart';

/// Mushaf reader: 604 pages (Madinah mushaf page boundaries), swipe to turn,
/// last position saved on every page turn. Text is the unmodified Tanzil
/// Uthmani text rendered with the KFGQPC Hafs font.
class ReaderPage extends StatefulWidget {
  const ReaderPage({
    super.key,
    required this.store,
    required this.player,
    required this.config,
    this.downloads,
    this.startPage,
  });

  final QuranStore store;
  final RecitationController player;
  final RemoteConfig config;
  final AudioDownloads? downloads;
  final int? startPage;

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  late final PageController _pages;
  late int _page;
  AyahRef? _selected;

  @override
  void initState() {
    super.initState();
    _page = widget.startPage ?? widget.store.lastPage;
    _pages = PageController(initialPage: _page - 1);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    _pages.jumpToPage(page - 1);
  }

  Future<void> _openIndex() async {
    final page = await Navigator.of(context).push<int>(
      MaterialPageRoute<int>(builder: (_) => IndexPage(store: widget.store)),
    );
    if (page != null && mounted) _goTo(page);
  }

  void _onAyahTap(AyahRef a) {
    setState(() => _selected = a);
    showAyahSheet(
      context,
      store: widget.store,
      player: widget.player,
      config: widget.config,
      ayah: a,
      downloads: widget.downloads,
      actions: AyahSheetActions(returnToReadingPosition: () => _goTo(widget.store.lastPage)),
    ).whenComplete(() {
      if (mounted) setState(() => _selected = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.store.data;
    final first = data.ayatOfPage(_page).first;
    final sura = data.sura(first.sura);
    return Scaffold(
      appBar: AppBar(
        title: Text('${sura.name} — الجزء ${arabicDigits(data.juzOf(first.sura, first.aya))}'),
        actions: <Widget>[
          IconButton(
            key: const ValueKey('open-index'),
            tooltip: 'الفهرس',
            icon: const Icon(Icons.list_alt_outlined),
            onPressed: _openIndex,
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: PageView.builder(
              key: const ValueKey('mushaf-pages'),
              controller: _pages,
              itemCount: QuranData.pageCount,
              onPageChanged: (i) {
                setState(() => _page = i + 1);
                widget.store.saveLastPage(i + 1);
              },
              itemBuilder: (context, i) => _MushafPage(
                key: ValueKey('page-${i + 1}'),
                number: i + 1,
                store: widget.store,
                player: widget.player,
                selected: _selected,
                onTap: _onAyahTap,
              ),
            ),
          ),
          RecitationBar(player: widget.player, store: widget.store),
        ],
      ),
    );
  }
}

class _MushafPage extends StatefulWidget {
  const _MushafPage({
    super.key,
    required this.number,
    required this.store,
    required this.player,
    required this.selected,
    required this.onTap,
  });

  final int number;
  final QuranStore store;
  final RecitationController player;
  final AyahRef? selected;
  final void Function(AyahRef) onTap;

  @override
  State<_MushafPage> createState() => _MushafPageState();
}

class _MushafPageState extends State<_MushafPage> {
  late final List<Ayah> _ayat;
  late final List<TapGestureRecognizer> _taps;

  @override
  void initState() {
    super.initState();
    _ayat = widget.store.data.ayatOfPage(widget.number);
    _taps = <TapGestureRecognizer>[
      for (final a in _ayat)
        TapGestureRecognizer()..onTap = () => widget.onTap(AyahRef(a.sura, a.aya)),
    ];
  }

  @override
  void dispose() {
    for (final t in _taps) {
      t.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[widget.store, widget.player]),
      builder: (context, _) {
        final spans = <InlineSpan>[];
        final children = <Widget>[];
        void flush() {
          if (spans.isEmpty) return;
          children.add(Text.rich(
            TextSpan(children: List<InlineSpan>.of(spans)),
            textAlign: TextAlign.justify,
            textDirection: TextDirection.rtl,
          ));
          spans.clear();
        }

        for (var i = 0; i < _ayat.length; i++) {
          final a = _ayat[i];
          final ref = AyahRef(a.sura, a.aya);
          if (a.aya == 1) {
            flush();
            children.add(_SuraHeader(info: widget.store.data.sura(a.sura)));
          }
          final playing = widget.player.active && widget.player.current == ref;
          final marked = widget.store.isBookmarked(ref) || widget.store.isFavorite(ref);
          final highlight = playing
              ? cs.primary.withValues(alpha: 0.25)
              : widget.selected == ref
                  ? cs.primary.withValues(alpha: 0.15)
                  : null;
          spans.add(TextSpan(
            text: a.text,
            recognizer: _taps[i],
            style: TextStyle(backgroundColor: highlight),
          ));
          spans.add(TextSpan(
            text: ' ﴿${arabicDigits(a.aya)}﴾${marked ? '•' : ''} ',
            style: TextStyle(color: cs.primary, fontFamily: null),
          ));
        }
        flush();

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: DefaultTextStyle.merge(
            style: TextStyle(
              fontFamily: 'KFGQPCHafs',
              package: 'mishkat_quran',
              fontSize: 26,
              height: 2.1,
              color: cs.onSurface,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                ...children,
                const SizedBox(height: 12),
                Center(
                  child: Text(arabicDigits(widget.number),
                      key: const ValueKey('page-number'),
                      style: TextStyle(fontSize: 16, color: cs.onSurfaceVariant, fontFamily: null)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SuraHeader extends StatelessWidget {
  const _SuraHeader({required this.info});
  final SuraInfo info;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(vertical: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border.all(color: cs.outline),
        borderRadius: BorderRadius.circular(12),
        color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
      ),
      child: Text('سورة ${info.name}',
          key: ValueKey('sura-header-${info.index}'),
          style: const TextStyle(fontSize: 24, height: 1.6)),
    );
  }
}
