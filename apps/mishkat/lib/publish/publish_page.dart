import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:http/http.dart' as http;
import 'package:mishkat_quran/mishkat_quran.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import '../quran/quran_loader.dart';
import '../ui/live_backgrounds.dart';
import '../ui/mishkat_ui.dart';
import 'recitation_audio.dart';
import 'video_render.dart';

/// Where an exported card goes (share sheet / saved file). Replaced in tests.
abstract class PublishSink {
  Future<String> save(Uint8List png, String name);
  Future<void> share(Uint8List png, String name, String text);

  /// A writable path for the video encoder.
  Future<String> videoPath(String name);
  Future<void> shareFile(String path, String mime, String text);
}

/// Maximum verses on one card, so text stays readable.
const int kMaxCardAyahs = 7;

/// Returns an error message when the range is invalid, otherwise null.
String? validateRange(QuranData data, int sura, int from, int to) {
  if (sura < 1 || sura > 114) return 'رقم السورة غير صحيح';
  final count = data.sura(sura).ayas;
  if (from < 1 || to > count || from > to) return 'نطاق الآيات غير صحيح';
  if (to - from + 1 > kMaxCardAyahs) return 'الحد الأقصى $kMaxCardAyahs آيات في البطاقة الواحدة';
  return null;
}

/// Exact Tanzil text of the range joined by a space — never edited.
String rangeText(QuranData data, int sura, int from, int to) =>
    <String>[for (var a = from; a <= to; a++) data.ayah(sura, a)?.text ?? ''].join(' ');

String rangeReference(QuranData data, int sura, int from, int to) =>
    '﴿ سورة ${data.sura(sura).name} : ${from == to ? from : '$from - $to'} ﴾';

class CardStyle {
  const CardStyle(this.id, this.name, this.background, this.foreground);
  final String id;
  final String name;
  final Color background;
  final Color foreground;
}

const List<CardStyle> kCardStyles = <CardStyle>[
  CardStyle('white', 'أبيض', Color(0xFFFFFFFF), Color(0xFF1B1B1B)),
  CardStyle('cream', 'كريمي', Color(0xFFF7F1E3), Color(0xFF3B2F1E)),
  CardStyle('green', 'أخضر', Color(0xFF0F3D2E), Color(0xFFF4F1E8)),
  CardStyle('night', 'ليلي', Color(0xFF101418), Color(0xFFEDEDED)),
];

class VerseCard extends StatelessWidget {
  const VerseCard({super.key, required this.text, required this.reference, required this.style, this.fontSize = 28, this.scene});
  final String text;
  final String reference;
  final CardStyle style;
  final double fontSize;

  /// Optional live scene behind the verse (still frame in the saved PNG; animated in the video).
  final LiveScene? scene;

  @override
  Widget build(BuildContext context) {
    final fg = scene == null ? style.foreground : const Color(0xFFFFFFFF);
    final content = Padding(
      padding: const EdgeInsets.all(28),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          Text(text,
              key: const ValueKey('card-text'),
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'KFGQPCHafs', package: 'mishkat_quran', fontSize: fontSize, height: 2, color: fg)),
          const SizedBox(height: 16),
          Text(reference, key: const ValueKey('card-ref'), style: TextStyle(color: fg.withValues(alpha: 0.75), fontSize: 14)),
          const SizedBox(height: 6),
          Text('مِشكاة', style: TextStyle(color: fg.withValues(alpha: 0.5), fontSize: 12)),
        ]),
      ),
    );
    if (scene == null) return Container(width: 360, color: style.background, child: content);
    // 9:16 — the same ratio as the rendered video, so the preview is what the video shows.
    return SizedBox(
      width: 360,
      height: 640,
      child: Stack(children: <Widget>[
        Positioned.fill(child: LiveBackground(key: ValueKey('card-live-${scene!.name}'), scene: scene!)),
        Positioned.fill(child: Container(color: const Color(0x61000000))),
        Positioned.fill(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: 360, child: content)))),
      ]),
    );
  }
}

/// Renders the boundary to PNG bytes.
Future<Uint8List> capturePng(GlobalKey key, {double pixelRatio = 3}) async {
  final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final ui.Image image = await boundary.toImage(pixelRatio: pixelRatio);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

class PublishPage extends StatefulWidget {
  const PublishPage({super.key, required this.config, required this.sink, this.loader, this.encoderFactory, this.clipDurations, this.audioFetch, this.licensedReciters = const <Reciter>[]});
  final RemoteConfig config;
  final PublishSink sink;
  final Future<(QuranData, Tafsir)> Function()? loader;
  final VideoEncoder Function()? encoderFactory;

  /// Recitation clip durations (per verse) when the clips are downloaded; keeps text in step with the recitation.
  final Future<Map<int, Duration>> Function(int sura, int from, int to)? clipDurations;

  /// Fetches one recitation file (injected in tests; production downloads over HTTP).
  final Future<Uint8List> Function(String url)? audioFetch;
  final List<Reciter> licensedReciters;

  @override
  State<PublishPage> createState() => _PublishPageState();
}

class _PublishPageState extends State<PublishPage> {
  late final Future<(QuranData, Tafsir)> _f = (widget.loader ?? loadQuranAssets)();
  final GlobalKey _boundary = GlobalKey();
  int _sura = 1, _from = 1, _to = 1;
  CardStyle _style = kCardStyles.first;
  LiveScene? _scene;
  double _size = 28;
  String? _msg;
  double? _progress;
  bool _cancel = false;
  Reciter? _reciter;

  /// Per-ayah reciters switched on by the dashboard (all are OFF by default).
  /// plus rights-cleared reciters from assets/data/licensed_reciters.json (empty by default).
  List<Reciter> get _reciters => <Reciter>[
        ...allReciters.where((r) => r.source == ReciterSource.everyayah && widget.config.featureEnabled(r.featureId)),
        ...widget.licensedReciters,
      ];

  static Future<Uint8List> _httpFetch(String url) async {
    final r = await http.get(Uri.parse(url));
    if (r.statusCode != 200 || r.bodyBytes.isEmpty) throw Exception('HTTP ${r.statusCode}');
    return r.bodyBytes;
  }

  Future<void> _makeVideo(QuranData data) async {
    final factory = widget.encoderFactory;
    if (factory == null) {
      setState(() => _msg = 'المشفّر غير متاح');
      return;
    }
    setState(() {
      _progress = 0;
      _cancel = false;
      _msg = null;
    });
    try {
      RecitationAudio? rec;
      final rc = _reciter;
      if (rc != null && _reciters.any((r) => r.id == rc.id)) {
        rec = await buildRecitationAudio(
            reciter: rc,
            sura: _sura,
            from: _from,
            to: _to,
            fetch: widget.audioFetch ?? _httpFetch,
            onProgress: (p) => setState(() => _progress = p * 0.2),
            cancelled: () => _cancel);
      }
      final clips = rec?.durations ?? await widget.clipDurations?.call(_sura, _from, _to);
      final plan = buildPlan(data, _sura, _from, _to, clipDurations: clips);
      final path = await widget.sink.videoPath('ayah-$_sura-$_from-$_to.mp4');
      final out = await renderVideo(
          plan: plan,
          encoder: factory(),
          path: path,
          style: _style,
          scene: _scene,
          audio: rec?.samples,
          onProgress: (p) => setState(() => _progress = rec == null ? p : 0.2 + p * 0.8),
          cancelled: () => _cancel);
      setState(() => _msg = 'تم إنشاء الفيديو: $out');
      if (widget.config.buttonVisible('publish.share')) {
        await widget.sink.shareFile(out, 'video/mp4', plan.reference);
      }
    } catch (e) {
      setState(() => _msg = _cancel ? 'أُلغي إنشاء الفيديو' : 'تعذّر إنشاء الفيديو');
    } finally {
      setState(() => _progress = null);
    }
  }

  Future<void> _run(Future<void> Function(Uint8List png) f) async {
    try {
      final png = await capturePng(_boundary);
      await f(png);
    } catch (e) {
      setState(() => _msg = 'تعذّر التنفيذ');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    return Scaffold(
      appBar: AppBar(title: const Text('نشر الآيات')),
      body: FutureBuilder<(QuranData, Tafsir)>(
        future: _f,
        builder: (context, snap) {
          if (snap.hasError) return const Center(child: Text('تعذّر تحميل البيانات'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final data = snap.data!.$1;
          final err = validateRange(data, _sura, _from, _to);
          final count = data.sura(_sura).ayas;
          final pal = context.mishkat.palette;
          Widget stepper(String label, String valKey, int value, String minusKey, VoidCallback minus, String plusKey, VoidCallback plus) => Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(color: pal.primary.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(16), border: Border.all(color: pal.outline)),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: <Widget>[
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Text(label, style: Theme.of(context).textTheme.labelLarge)),
                    IconButton(key: ValueKey(minusKey), visualDensity: VisualDensity.compact, icon: const Icon(Icons.remove_circle_outline), onPressed: minus),
                    SizedBox(width: 26, child: Text('$value', key: ValueKey(valKey), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                    IconButton(key: ValueKey(plusKey), visualDensity: VisualDensity.compact, icon: const Icon(Icons.add_circle_outline), onPressed: plus),
                  ]),
                ),
              );
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: <Widget>[
            if (err != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: StatusChip(err, key: const ValueKey('pub-error'), icon: Icons.error_outline, tone: ChipTone.warn)),
            if (err == null)
              AnimatedSize(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: _scene == null ? 340 : 440),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: RepaintBoundary(
                        key: _boundary,
                        child: VerseCard(
                            text: rangeText(data, _sura, _from, _to),
                            reference: rangeReference(data, _sura, _from, _to),
                            style: _style,
                            scene: _scene,
                            fontSize: _size),
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 14),
            SectionCard(
              title: 'الآيات',
              icon: Icons.menu_book_outlined,
              child: Column(children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(color: pal.primary.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(16), border: Border.all(color: pal.outline)),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      key: const ValueKey('pub-sura'),
                      isExpanded: true,
                      value: _sura,
                      items: <DropdownMenuItem<int>>[
                        for (var i = 1; i <= 114; i++) DropdownMenuItem<int>(value: i, child: Text('$i. ${data.sura(i).name}')),
                      ],
                      onChanged: (v) => setState(() {
                        _sura = v!;
                        _from = 1;
                        _to = 1;
                      }),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(children: <Widget>[
                  stepper('من', 'from-val', _from, 'from-minus', () => setState(() => _from = (_from - 1).clamp(1, count)), 'from-plus', () => setState(() {
                        _from = (_from + 1).clamp(1, count);
                        if (_to < _from) _to = _from;
                      })),
                  const SizedBox(width: 10),
                  stepper('إلى', 'to-val', _to, 'to-minus', () => setState(() => _to = (_to - 1).clamp(_from, count)), 'to-plus', () => setState(() => _to = (_to + 1).clamp(1, count))),
                ]),
              ]),
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: 'المظهر',
              icon: Icons.palette_outlined,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                Wrap(spacing: 8, runSpacing: 8, children: <Widget>[
                  for (final s in kCardStyles)
                    ChoiceChip(
                      key: ValueKey('style-${s.id}'),
                      avatar: CircleAvatar(backgroundColor: s.background, radius: 9, child: CircleAvatar(backgroundColor: s.foreground, radius: 3)),
                      label: Text(s.name),
                      selected: _style.id == s.id,
                      onSelected: (_) => setState(() => _style = s),
                    ),
                ]),
                const SizedBox(height: 10),
                const Text('خلفية متحركة للفيديو'),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 8, children: <Widget>[
                  ChoiceChip(
                    key: const ValueKey('pub-scene-none'),
                    label: const Text('بدون'),
                    selected: _scene == null,
                    onSelected: (_) => setState(() => _scene = null),
                  ),
                  for (final sc in LiveScene.values)
                    ChoiceChip(
                      key: ValueKey('pub-scene-${sc.name}'),
                      label: Text(kLiveSceneNames[sc] ?? sc.name),
                      selected: _scene == sc,
                      onSelected: (_) => setState(() => _scene = sc),
                    ),
                ]),
                Row(children: <Widget>[
                  const Icon(Icons.text_fields, size: 18),
                  Expanded(child: Slider(key: const ValueKey('pub-size'), min: 20, max: 40, value: _size, onChanged: (v) => setState(() => _size = v))),
                ]),
              ]),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: <Widget>[
              if (cfg.buttonVisible('publish.save'))
                FilledButton(
                  key: const ValueKey('pub-save'),
                  onPressed: err != null
                      ? null
                      : () => _run((png) async {
                            final p = await widget.sink.save(png, 'ayah-$_sura-$_from-$_to.png');
                            setState(() => _msg = 'تم الحفظ: $p');
                          }),
                  child: const Text('حفظ الصورة'),
                ),
              if (cfg.featureEnabled('videoCreation') && cfg.buttonVisible('publish.create'))
                FilledButton(
                  key: const ValueKey('pub-video'),
                  onPressed: err != null || _progress != null ? null : () => _makeVideo(data),
                  child: const Text('إنشاء فيديو'),
                ),
              if (cfg.buttonVisible('publish.share'))
                FilledButton(
                  key: const ValueKey('pub-share'),
                  onPressed: err != null
                      ? null
                      : () => _run((png) => widget.sink.share(png, 'ayah-$_sura-$_from-$_to.png',
                          rangeReference(data, _sura, _from, _to))),
                  child: const Text('مشاركة'),
                ),
            ]),
            if (_msg != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_msg!, key: const ValueKey('pub-msg'))),
            const SizedBox(height: 16),
            if (_progress != null) ...<Widget>[
              LinearProgressIndicator(key: const ValueKey('pub-progress'), value: _progress),
              TextButton(key: const ValueKey('pub-cancel'), onPressed: () => _cancel = true, child: const Text('إلغاء')),
            ],
            if (_reciter?.licenseLine != null)
              Padding(padding: const EdgeInsets.only(top: 4), child: Text('التلاوة: ${_reciter!.licenseLine}', key: const ValueKey('pub-credit'))),
            if (_reciters.isNotEmpty)
              DropdownButton<String?>(
                key: const ValueKey('pub-reciter'),
                value: _reciter?.id,
                hint: const Text('صوت التلاوة'),
                items: <DropdownMenuItem<String?>>[
                  const DropdownMenuItem<String?>(value: null, child: Text('بلا صوت')),
                  for (final r in _reciters) DropdownMenuItem<String?>(value: r.id, child: Text(r.nameAr)),
                ],
                onChanged: (v) => setState(() => _reciter = v == null ? null : _reciters.firstWhere((r) => r.id == v)),
              )
            else
              const Text('الفيديو بلا صوت التلاوة: لا يوجد قارئ مفعّل حالياً (بانتظار الإذن الكتابي للقرّاء).', key: ValueKey('pub-video-note')),
          ]);
        },
      ),
    );
  }
}
