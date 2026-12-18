import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'file_sink.dart';
import 'publish_page.dart';

/// A shareable image card for non-Quran text (adhkar, poetry). The text is shown exactly as given;
/// the attribution line (source / poet) is always printed on the card.
class TextShareCard extends StatelessWidget {
  const TextShareCard({super.key, required this.lines, required this.attribution, required this.style, this.fontSize = 22});
  final List<String> lines;
  final String attribution;
  final CardStyle style;
  final double fontSize;

  @override
  Widget build(BuildContext context) => Container(
        width: 360,
        padding: const EdgeInsets.all(28),
        color: style.background,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
            for (final l in lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(l, key: const ValueKey('textcard-line'), textAlign: TextAlign.center, style: TextStyle(fontSize: fontSize, height: 1.9, color: style.foreground)),
              ),
            const SizedBox(height: 14),
            Text(attribution,
                key: const ValueKey('textcard-attribution'),
                textAlign: TextAlign.center,
                style: TextStyle(color: style.foreground.withValues(alpha: 0.75), fontSize: 13, height: 1.6)),
            const SizedBox(height: 6),
            Text('مِشكاة', style: TextStyle(color: style.foreground.withValues(alpha: 0.5), fontSize: 12)),
          ]),
        ),
      );
}

/// Bottom sheet: pick a look (and, for poems, which lines), then save or share the card as an image.
Future<void> showTextCardSheet(
  BuildContext context, {
  required List<String> lines,
  required String attribution,
  required String fileName,
  bool selectable = false,
  PublishSink? sink,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: TextCardSheet(lines: lines, attribution: attribution, fileName: fileName, selectable: selectable, sink: sink ?? SystemSink()),
      ),
    );

class TextCardSheet extends StatefulWidget {
  const TextCardSheet({super.key, required this.lines, required this.attribution, required this.fileName, required this.selectable, required this.sink});
  final List<String> lines;
  final String attribution;
  final String fileName;
  final bool selectable;
  final PublishSink sink;

  @override
  State<TextCardSheet> createState() => _TextCardSheetState();
}

class _TextCardSheetState extends State<TextCardSheet> {
  final GlobalKey _boundary = GlobalKey();
  int _style = 1;
  int _start = 0;
  late int _count = widget.selectable ? widget.lines.length.clamp(1, 4) : widget.lines.length;
  String? _msg;
  bool _busy = false;

  List<String> get _shown => widget.selectable ? widget.lines.sublist(_start, _start + _count) : widget.lines;

  Future<void> _run(Future<void> Function(Uint8List png) act) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await act(await capturePng(_boundary));
    } catch (_) {
      if (mounted) setState(() => _msg = 'تعذّر إنشاء الصورة');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _stepper(String label, int value, int min, int max, ValueChanged<int> on, String key) => Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
        Text(label),
        IconButton(key: ValueKey('$key-minus'), onPressed: value > min ? () => on(value - 1) : null, icon: const Icon(Icons.remove_circle_outline)),
        Text('${value + (key == 'tc-start' ? 1 : 0)}', key: ValueKey('$key-val')),
        IconButton(key: ValueKey('$key-plus'), onPressed: value < max ? () => on(value + 1) : null, icon: const Icon(Icons.add_circle_outline)),
      ]);

  @override
  Widget build(BuildContext context) {
    final maxCount = widget.lines.length.clamp(1, 8);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 360),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: RepaintBoundary(
                key: _boundary,
                child: TextShareCard(lines: _shown, attribution: widget.attribution, style: kCardStyles[_style]),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: <Widget>[
            for (var i = 0; i < kCardStyles.length; i++)
              ChoiceChip(key: ValueKey('tc-style-${kCardStyles[i].id}'), label: Text(kCardStyles[i].name), selected: _style == i, onSelected: (_) => setState(() => _style = i)),
          ]),
          if (widget.selectable && widget.lines.length > 1) ...<Widget>[
            Wrap(alignment: WrapAlignment.center, spacing: 12, children: <Widget>[
              _stepper('من بيت', _start, 0, widget.lines.length - _count, (v) => setState(() => _start = v), 'tc-start'),
              _stepper('العدد', _count, 1, maxCount.clamp(1, widget.lines.length - _start), (v) => setState(() => _count = v), 'tc-count'),
            ]),
          ],
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: <Widget>[
            FilledButton(key: const ValueKey('tc-save'), onPressed: _busy ? null : () => _run((png) async {
                  final p = await widget.sink.save(png, widget.fileName);
                  if (mounted) setState(() => _msg = 'تم الحفظ: $p');
                }), child: const Text('حفظ الصورة')),
            FilledButton(key: const ValueKey('tc-share'), onPressed: _busy ? null : () => _run((png) => widget.sink.share(png, widget.fileName, widget.attribution)), child: const Text('مشاركة')),
          ]),
          if (_msg != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_msg!, key: const ValueKey('tc-msg'))),
        ]),
      ),
    );
  }
}
