import 'package:flutter/material.dart';

import '../state/admin_controller.dart';
import '../state/labels.dart';
import 'common.dart';

class TextsPage extends StatelessWidget {
  const TextsPage({super.key, required this.controller});
  final AdminController controller;

  Future<void> _edit(BuildContext context, {String? key, String value = ''}) async {
    final r = await showDialog<(String, String)>(
      context: context,
      builder: (c) => _TextDialog(existingKey: key, value: value),
    );
    if (r != null && r.$1.isNotEmpty) controller.edit((c) => c.withText(r.$1, r.$2));
  }

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      controller: controller,
      title: 'النصوص',
      fab: controller.can('config:write')
          ? FloatingActionButton(key: const ValueKey('text-add'), onPressed: () => _edit(context), child: const Icon(Icons.add))
          : null,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final texts = controller.draft?.texts ?? const <String, String>{};
          final keys = texts.keys.toList()..sort();
          final readOnly = !controller.can('config:write');
          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: <Widget>[
              for (final k in keys)
                ListTile(
                  key: ValueKey('text-$k'),
                  title: Text(labelOf(kTextLabels, k), style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(texts[k]!, maxLines: 3, overflow: TextOverflow.ellipsis),
                  onTap: readOnly ? null : () => _edit(context, key: k, value: texts[k]!),
                  trailing: readOnly
                      ? null
                      : IconButton(
                          key: ValueKey('text-del-$k'),
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => controller.edit((c) => c.withText(k, null)),
                        ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Owns its controllers so they are disposed together with the dialog route (after its exit animation).
class _TextDialog extends StatefulWidget {
  const _TextDialog({required this.existingKey, required this.value});
  final String? existingKey;
  final String value;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final TextEditingController _k = TextEditingController(text: widget.existingKey ?? '');
  late final TextEditingController _v = TextEditingController(text: widget.value);

  @override
  void dispose() {
    _k.dispose();
    _v.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.existingKey == null ? 'نص جديد' : 'تعديل النص'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              key: const ValueKey('text-key'),
              controller: _k,
              enabled: widget.existingKey == null,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'المفتاح (حروف إنجليزية صغيرة وأرقام ونقاط)'),
            ),
            TextField(key: const ValueKey('text-value'), controller: _v, maxLines: 4, decoration: const InputDecoration(labelText: 'النص')),
          ],
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(key: const ValueKey('text-ok'), onPressed: () => Navigator.pop(context, (_k.text.trim(), _v.text)), child: const Text('موافق')),
        ],
      );
}
