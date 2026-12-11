import 'package:flutter/material.dart';

import '../state/admin_controller.dart';
import 'common.dart';

class TextsPage extends StatelessWidget {
  const TextsPage({super.key, required this.controller});
  final AdminController controller;

  Future<void> _edit(BuildContext context, {String? key, String value = ''}) async {
    final k = TextEditingController(text: key ?? '');
    final v = TextEditingController(text: value);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(key == null ? 'نص جديد' : 'تعديل النص'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              key: const ValueKey('text-key'),
              controller: k,
              enabled: key == null,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'المفتاح (حروف إنجليزية صغيرة وأرقام ونقاط)'),
            ),
            TextField(key: const ValueKey('text-value'), controller: v, maxLines: 4, decoration: const InputDecoration(labelText: 'النص')),
          ],
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(key: const ValueKey('text-ok'), onPressed: () => Navigator.pop(c, true), child: const Text('موافق')),
        ],
      ),
    );
    final newKey = k.text.trim();
    final newValue = v.text;
    k.dispose();
    v.dispose();
    if (ok == true && newKey.isNotEmpty) controller.edit((c) => c.withText(newKey, newValue));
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
                  title: Text(k, textDirection: TextDirection.ltr, textAlign: TextAlign.start, style: const TextStyle(fontSize: 13)),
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
