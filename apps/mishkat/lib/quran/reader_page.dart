import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../ui/glass.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import '../ui/mishkat_ui.dart';
import 'page_lines.dart';
import 'quran_modes.dart';
import 'package:mishkat_quran/mishkat_quran.dart';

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

  Future<void> _askPage() async {
    final c = TextEditingController(text: '$_page');
    String? err;
    final n = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('اذهب إلى صفحة'),
            content: TextField(
              key: const ValueKey('goto-field'),
              controller: c,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(hintText: '1 – ${QuranData.pageCount}', errorText: err),
              onSubmitted: (_) {},
            ),
            actions: <Widget>[
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
              FilledButton(
                key: const ValueKey('goto-ok'),
                onPressed: () {
                  final v = int.tryParse(c.text.trim());
                  if (v == null || v < 1 || v > QuranData.pageCount) {
                    setD(() => err = 'أدخل رقماً من 1 إلى ${QuranData.pageCount}');
                    return;
                  }
                  Navigator.pop(ctx, v);
                },
                child: const Text('اذهب'),
              ),
            ],
          ),
        ),
      ),
    );
    if (n != null && mounted) _goTo(n);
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
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const GlassBarBackground(),
        title: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text('${sura.name} — الجزء ${arabicDigits(data.juzOf(first.sura, first.aya))}', maxLines: 1)),
        actions: <Widget>[
          IconButton(
            key: const ValueKey('quran-modes'),
            tooltip: 'أوضاع القرآن',
            icon: const Icon(Icons.school_outlined),
            onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => Directionality(textDirection: TextDirection.rtl, child: QuranModesPage(store: widget.store)))),
          ),
          IconButton(
            key: const ValueKey('goto-page'),
            tooltip: 'اذهب إلى صفحة',
            icon: const Icon(Icons.pin_outlined),
            onPressed: _askPage,
          ),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
            child: GlassSurface(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: glassEdge(context.mishkat.palette))),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(children: <Widget>[
              Text('${_page}', key: const ValueKey('page-indicator'), style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
              Expanded(
                child: Slider(
                  key: const ValueKey('page-slider'),
                  min: 1,
                  max: QuranData.pageCount.toDouble(),
                  divisions: QuranData.pageCount - 1,
                  label: '$_page',
                  value: _page.toDouble(),
                  onChanged: (v) => setState(() => _page = v.round()),
                  onChangeEnd: (v) => _goTo(v.round()),
                ),
              ),
              Text('${QuranData.pageCount}', style: Theme.of(context).textTheme.labelMedium),
            ]),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: GlassSurface(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: glassEdge(context.mishkat.palette))),
              child: RecitationBar(player: widget.player, store: widget.store),
            ),
          ),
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

  static final RegExp _letter = RegExp('[\u0621-\u063a\u0641-\u064a\u0671\u0679-\u06d3]');

  /// Splits a run of Tanzil tokens into printed words: a sign-only token (waqf mark) stays with the word before it.
  static List<String> _words(String run) {
    final out = <String>[];
    for (final t in run.split(' ')) {
      if (t.isEmpty) continue;
      if (out.isNotEmpty && !_letter.hasMatch(t)) {
        out[out.length - 1] = '${out.last} $t';
      } else {
        out.add(t);
      }
    }
    return out;
  }

  Widget _printedPage(BuildContext context, List<MushafLine> lines, ColorScheme cs) {
    final data = widget.store.data;
    // Pre-compute the words of every ayah line (exact Tanzil tokens + ayah-end markers).
    final built = <List<(String, AyahRef, bool)>>[];
    for (final l in lines) {
      final ws = <(String, AyahRef, bool)>[];
      if (l.kind == LineKind.ayah) {
        for (final sgm in l.segments) {
          final ref = AyahRef(sgm.sura, sgm.aya);
          for (final w in _words(PageLayout.segmentText(data, sgm))) {
            ws.add((w, ref, false));
          }
          if (sgm.endMarker) ws.add(('﴿${arabicDigits(sgm.aya)}﴾', ref, true));
        }
      }
      built.add(ws);
    }
    return LayoutBuilder(builder: (context, box) {
      // Wide screens (tablets): keep the printed-page proportions instead of stretching lines.
      final w = math.min(box.maxWidth, 620.0) - 28;
      const ref = 32.0;
      TextStyle st(double fs) => TextStyle(fontFamily: 'KFGQPCHafs', package: 'mishkat_quran', fontSize: fs, height: 1.0, color: cs.onSurface);
      var maxNat = 0.0;
      for (final ws in built) {
        if (ws.isEmpty) continue;
        var total = 0.0;
        for (final x in ws) {
          final one = TextPainter(
            text: TextSpan(text: ' ${x.$1}', style: x.$3 ? TextStyle(fontSize: ref * 0.85, height: 1.0) : st(ref)),
            textDirection: TextDirection.rtl,
          )..layout();
          total += one.width;
        }
        final tp = (width: total);
        if (tp.width > maxNat) maxNat = tp.width;
      }
      final fs = maxNat <= 0 ? ref : (ref * (w / maxNat)).clamp(8.0, ref).toDouble();
      final children = <Widget>[];
      for (var i = 0; i < lines.length; i++) {
        final l = lines[i];
        switch (l.kind) {
          case LineKind.suraHeader:
            children.add(_SuraHeader(info: data.sura(l.sura)));
          case LineKind.basmala:
            children.add(Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(PageLayout.basmalaText(data), key: const ValueKey('basmala-line'), textDirection: TextDirection.rtl, style: st(fs).copyWith(height: 1.9)),
              ),
            ));
          case LineKind.ayah:
            children.add(Padding(
              key: ValueKey('line-${widget.number}-$i'),
              padding: const EdgeInsets.symmetric(vertical: 1),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Row(
                  mainAxisAlignment: l.centered ? MainAxisAlignment.center : MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    for (var k = 0; k < built[i].length; k++)
                      Builder(builder: (context) {
                        final (txt, aref, isMark) = built[i][k];
                        final playing = widget.player.active && widget.player.current == aref;
                        final marked = widget.store.isBookmarked(aref) || widget.store.isFavorite(aref);
                        final hl = playing ? cs.primary.withValues(alpha: 0.25) : widget.selected == aref ? cs.primary.withValues(alpha: 0.15) : null;
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => widget.onTap(aref),
                          child: Container(
                            color: hl,
                            padding: EdgeInsets.only(left: l.centered ? fs * 0.22 : 0),
                            child: Text(isMark && marked ? '$txt•' : txt,
                                style: isMark ? TextStyle(color: cs.primary, fontSize: fs * 0.85, height: 1.9) : st(fs).copyWith(height: 1.9)),
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ));
        }
      }
      // Like the printed page: when the lines are fewer than the screen can hold
      // (pages 1-2, sura openings) they are spread over the full height.
      final minH = (box.maxHeight.isFinite ? box.maxHeight - 32 : 0.0).clamp(0.0, double.infinity).toDouble();
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(14 + math.max(0.0, (box.maxWidth - 620) / 2), 8, 14 + math.max(0.0, (box.maxWidth - 620) / 2), 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minH),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: <Widget>[
              ...children,
              Center(child: Text(arabicDigits(widget.number), key: const ValueKey('page-number'), style: TextStyle(fontSize: 16, color: cs.onSurfaceVariant))),
            ],
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final printed = widget.store.layout?.page(widget.number);
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[widget.store, widget.player]),
      builder: (context, _) {
        if (printed != null) return _printedPage(context, printed, cs);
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
    final spec = context.mishkat;
    final p = spec.palette;
    final shape = spec.isBase ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: p.accent.withValues(alpha: 0.7), width: 1.2)) : mishkatSurfaceShape(spec.button, borderColor: p.accent.withValues(alpha: 0.7), borderWidth: 1.2);
    final clip = spec.isBase ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)) : mishkatSurfaceShape(spec.button);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      child: GlassSurface(
        shape: shape,
        tint: Color.alphaBlend(p.primary.withValues(alpha: 0.08), p.surface),
        sigma: 10,
        child: ClipPath(
        clipper: ShapeBorderClipper(shape: clip),
        child: CustomPaint(
          foregroundPainter: OrnamentPainter(spec.ornament, p.primary.withValues(alpha: 0.10)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
            child: Row(children: <Widget>[
              Icon(Icons.star_border_rounded, size: 18, color: p.accent),
              Expanded(
                child: Text('سورة ${info.name}',
                    key: ValueKey('sura-header-${info.index}'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 25, height: 1.6, color: p.primary, fontWeight: FontWeight.w700)),
              ),
              Icon(Icons.star_border_rounded, size: 18, color: p.accent),
            ]),
          ),
        ),
        ),
      ),
    );
  }
}
