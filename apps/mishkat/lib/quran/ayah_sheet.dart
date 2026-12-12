import 'package:flutter/material.dart';
import 'package:mishkat_quran/mishkat_quran.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import 'audio/audio_downloads.dart';
import 'audio/recitation_controller.dart';
import 'quran_store.dart';
import 'quran_ui_helpers.dart';

/// Actions the sheet can trigger on the reader.
class AyahSheetActions {
  const AyahSheetActions({required this.returnToReadingPosition});
  final VoidCallback returnToReadingPosition;
}

Future<void> showAyahSheet(
  BuildContext context, {
  required QuranStore store,
  required RecitationController player,
  required RemoteConfig config,
  required AyahRef ayah,
  required AyahSheetActions actions,
  AudioDownloads? downloads,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _AyahSheet(
      store: store, player: player, config: config, ayah: ayah, actions: actions, downloads: downloads),
  );
}

class _AyahSheet extends StatelessWidget {
  const _AyahSheet({
    required this.store,
    required this.player,
    required this.config,
    required this.ayah,
    required this.actions,
    this.downloads,
  });

  final QuranStore store;
  final RecitationController player;
  final RemoteConfig config;
  final AyahRef ayah;
  final AyahSheetActions actions;
  final AudioDownloads? downloads;

  bool _show(String button, [String? feature]) =>
      config.buttonVisible(button) && (feature == null || config.featureEnabled(feature));

  @override
  Widget build(BuildContext context) {
    final sura = store.data.sura(ayah.sura);
    return SafeArea(
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final fav = store.isFavorite(ayah);
          final bm = store.isBookmarked(ayah);
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('سورة ${sura.name} — الآية ${arabicDigits(ayah.aya)}',
                    textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    if (_show('quran.tafsir', 'tafsir'))
                      _Action(
                        key: const ValueKey('act-tafsir'),
                        icon: Icons.menu_book_outlined,
                        label: 'التفسير',
                        onTap: () {
                          Navigator.of(context).pop();
                          showTafsirSheet(context, store: store, ayah: ayah);
                        },
                      ),
                    if (_show('quran.play', 'recitation'))
                      _Action(
                        key: const ValueKey('act-listen'),
                        icon: Icons.play_circle_outline,
                        label: 'استماع',
                        onTap: () {
                          Navigator.of(context).pop();
                          showListenDialog(context,
                              store: store, player: player, config: config, ayah: ayah, downloads: downloads);
                        },
                      ),
                    if (_show('quran.favorite', 'favorites'))
                      _Action(
                        key: const ValueKey('act-favorite'),
                        icon: fav ? Icons.favorite : Icons.favorite_border,
                        label: fav ? 'إزالة من المفضلة' : 'المفضلة',
                        onTap: () => store.toggleFavorite(ayah),
                      ),
                    if (_show('quran.bookmark', 'bookmarks'))
                      _Action(
                        key: const ValueKey('act-bookmark'),
                        icon: bm ? Icons.bookmark : Icons.bookmark_border,
                        label: bm ? 'إزالة العلامة' : 'علامة',
                        onTap: () => store.toggleBookmark(ayah),
                      ),
                    if (_show('quran.repeat', 'repeatAyah') && _show('quran.play', 'recitation'))
                      _Action(
                        key: const ValueKey('act-repeat'),
                        icon: Icons.repeat,
                        label: 'تكرار',
                        onTap: () {
                          Navigator.of(context).pop();
                          showListenDialog(context,
                              store: store,
                              player: player,
                              config: config,
                              ayah: ayah,
                              downloads: downloads,
                              focusRepeat: true);
                        },
                      ),
                    _Action(
                      key: const ValueKey('act-return'),
                      icon: Icons.my_location_outlined,
                      label: 'العودة لموضع القراءة',
                      onTap: () {
                        Navigator.of(context).pop();
                        actions.returnToReadingPosition();
                      },
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(avatar: Icon(icon, size: 20), label: Text(label), onPressed: onTap);
  }
}

/// Tafsir Al-Muyassar for one ayah, shown unmodified with its attribution.
Future<void> showTafsirSheet(BuildContext context, {required QuranStore store, required AyahRef ayah}) {
  final entry = store.tafsir.of(ayah.sura, ayah.aya);
  final meta = store.tafsir.meta;
  final sura = store.data.sura(ayah.sura);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.92,
      builder: (ctx, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: <Widget>[
          Text('تفسير سورة ${sura.name} — الآية ${arabicDigits(ayah.aya)}',
              textAlign: TextAlign.center, style: Theme.of(ctx).textTheme.titleMedium),
          const SizedBox(height: 12),
          if (entry == null)
            const Text('لا يتوفر تفسير لهذه الآية.')
          else
            SelectableText(entry.text,
                key: const ValueKey('tafsir-text'),
                style: Theme.of(ctx).textTheme.bodyLarge?.copyWith(height: 1.9)),
          const SizedBox(height: 16),
          const Divider(),
          Text(meta.attribution,
              key: const ValueKey('tafsir-attribution'), style: Theme.of(ctx).textTheme.bodySmall),
          Text('الإصدار: ${meta.versionNote} — تاريخ الجلب: ${meta.retrievedAt.substring(0, 10)}',
              style: Theme.of(ctx).textTheme.bodySmall),
        ],
      ),
    ),
  );
}

/// Reciter + range + repeat chooser. Reciters without audio for the ayah (or
/// disabled from the admin dashboard) are not offered.
Future<void> showListenDialog(
  BuildContext context, {
  required QuranStore store,
  required RecitationController player,
  required RemoteConfig config,
  required AyahRef ayah,
  AudioDownloads? downloads,
  bool focusRepeat = false,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _ListenDialog(
        store: store, player: player, config: config, ayah: ayah, downloads: downloads),
  );
}

class _ListenDialog extends StatefulWidget {
  const _ListenDialog({
    required this.store,
    required this.player,
    required this.config,
    required this.ayah,
    this.downloads,
  });
  final QuranStore store;
  final RecitationController player;
  final RemoteConfig config;
  final AyahRef ayah;
  final AudioDownloads? downloads;

  @override
  State<_ListenDialog> createState() => _ListenDialogState();
}

class _ListenDialogState extends State<_ListenDialog> {
  late List<Reciter> _options;
  late String _reciterId;
  late int _to;
  late int _repeat;
  String? _downloading;

  @override
  void initState() {
    super.initState();
    final disabled = <String>{
      for (final r in allReciters)
        if (!widget.config.featureEnabled(r.featureId)) r.id,
    };
    _options = recitersFor(widget.ayah.sura, widget.ayah.aya, disabledIds: disabled);
    final saved = widget.store.reciterId;
    _reciterId = _options.any((r) => r.id == saved)
        ? saved
        : (_options.isEmpty ? '' : _options.first.id);
    _to = widget.store.data.sura(widget.ayah.sura).ayas;
    _repeat = widget.store.repeat;
  }

  Reciter? get _reciter {
    for (final r in _options) {
      if (r.id == _reciterId) return r;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final sura = widget.store.data.sura(widget.ayah.sura);
    final r = _reciter;
    final whole = r?.source == ReciterSource.nourelquran;
    final canDl = widget.downloads != null && r != null;
    return AlertDialog(
      title: Text('استماع — سورة ${sura.name}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (_options.isEmpty) const Text('لا يتوفر قارئ لهذه الآية.'),
            for (final o in _options)
              RadioListTile<String>(
                key: ValueKey('reciter-${o.id}'),
                title: Text(o.nameAr),
                value: o.id,
                groupValue: _reciterId,
                onChanged: (v) => setState(() => _reciterId = v!),
              ),
            if (r != null && !whole) ...<Widget>[
              Row(children: <Widget>[
                Text('من الآية ${arabicDigits(widget.ayah.aya)} إلى '),
                DropdownButton<int>(
                  key: const ValueKey('to-ayah'),
                  value: _to,
                  items: <DropdownMenuItem<int>>[
                    for (var a = widget.ayah.aya; a <= sura.ayas; a++)
                      DropdownMenuItem<int>(value: a, child: Text(arabicDigits(a))),
                  ],
                  onChanged: (v) => setState(() => _to = v!),
                ),
              ]),
              Row(children: <Widget>[
                const Text('تكرار كل آية: '),
                IconButton(
                  key: const ValueKey('repeat-minus'),
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: _repeat > 1 ? () => setState(() => _repeat--) : null,
                ),
                Text(arabicDigits(_repeat), key: const ValueKey('repeat-value')),
                IconButton(
                  key: const ValueKey('repeat-plus'),
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: _repeat < 20 ? () => setState(() => _repeat++) : null,
                ),
              ]),
            ],
            if (whole)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('يُشغَّل التسجيل المتاح لهذا القارئ كاملاً من بدايته.'),
              ),
            if (canDl)
              TextButton.icon(
                key: const ValueKey('download-sura'),
                icon: const Icon(Icons.download_outlined),
                label: Text(_downloading ?? 'تنزيل السورة للاستماع دون إنترنت'),
                onPressed: _downloading != null ? null : () => _download(r, sura.ayas),
              ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('إلغاء')),
        FilledButton(
          key: const ValueKey('start-play'),
          onPressed: r == null
              ? null
              : () async {
                  await widget.store.setReciter(r.id);
                  await widget.store.setRepeat(_repeat);
                  final nav = Navigator.of(context);
                  nav.pop();
                  await widget.player.playRange(r, widget.ayah.sura, widget.ayah.aya, _to,
                      repeat: whole ? 1 : _repeat);
                },
          child: const Text('تشغيل'),
        ),
      ],
    );
  }

  Future<void> _download(Reciter r, int ayas) async {
    setState(() => _downloading = 'جارٍ التنزيل…');
    try {
      await widget.downloads!.downloadSura(r, widget.ayah.sura, ayas, onProgress: (d, t) {
        if (mounted) setState(() => _downloading = 'تنزيل $d/$t');
      });
      if (mounted) setState(() => _downloading = 'تم التنزيل');
    } catch (_) {
      if (mounted) setState(() => _downloading = 'فشل التنزيل — أعد المحاولة');
    }
  }
}
