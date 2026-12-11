import 'package:flutter/material.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import '../state/admin_controller.dart';
import '../state/labels.dart';
import 'common.dart';

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key, required this.controller});
  final AdminController controller;

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  @override
  void initState() {
    super.initState();
    widget.controller.loadMessages();
  }

  Future<void> _edit({Announcement? existing}) async {
    final title = TextEditingController(text: existing?.title ?? '');
    final body = TextEditingController(text: existing?.body ?? '');
    var type = existing?.type ?? 'info';
    var active = existing?.active ?? true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setS) => AlertDialog(
          title: Text(existing == null ? 'رسالة جديدة' : 'تعديل الرسالة'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(key: const ValueKey('msg-title'), controller: title, decoration: const InputDecoration(labelText: 'العنوان')),
                TextField(key: const ValueKey('msg-body'), controller: body, maxLines: 4, decoration: const InputDecoration(labelText: 'النص')),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  key: const ValueKey('msg-type'),
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'النوع'),
                  items: <DropdownMenuItem<String>>[
                    for (final e in kMessageTypeLabels.entries) DropdownMenuItem<String>(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => setS(() => type = v ?? 'info'),
                ),
                SwitchListTile(
                  key: const ValueKey('msg-active'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('مفعّلة'),
                  value: active,
                  onChanged: (v) => setS(() => active = v),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
            FilledButton(key: const ValueKey('msg-save'), onPressed: () => Navigator.pop(c, true), child: const Text('حفظ')),
          ],
        ),
      ),
    );
    final fields = <String, dynamic>{'title': title.text.trim(), 'body': body.text, 'type': type, 'active': active};
    title.dispose();
    body.dispose();
    if (ok != true) return;
    if (existing == null) {
      await widget.controller.createMessage(fields);
    } else {
      await widget.controller.updateMessage(existing.id, fields);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return AdminPage(
      controller: c,
      title: 'الرسائل والإعلانات',
      withSaveBar: false,
      fab: c.can('messages:write') ? FloatingActionButton(key: const ValueKey('msg-add'), onPressed: () => _edit(), child: const Icon(Icons.add)) : null,
      child: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          if (c.messages.isEmpty) {
            return const Center(child: Text('لا توجد رسائل'));
          }
          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: <Widget>[
              for (final m in c.messages)
                ListTile(
                  key: ValueKey('message-${m.id}'),
                  title: Text(m.title),
                  subtitle: Text('${labelOf(kMessageTypeLabels, m.type)} • ${labelOf(kStatusLabels, m.status)}'),
                  onTap: c.can('messages:write') ? () => _edit(existing: m) : null,
                  trailing: c.can('messages:write')
                      ? IconButton(
                          key: ValueKey('message-del-${m.id}'),
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            if (await confirm(context, 'حذف الرسالة "${m.title}"؟', action: 'حذف')) await c.deleteMessage(m.id);
                          },
                        )
                      : null,
                ),
            ],
          );
        },
      ),
    );
  }
}
