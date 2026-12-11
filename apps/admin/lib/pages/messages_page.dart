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
    // Not during build: the controller notifies synchronously when it starts loading.
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.controller.loadMessages());
  }

  Future<void> _edit({Announcement? existing}) async {
    final fields = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (c) => _MessageDialog(existing: existing),
    );
    if (fields == null) return;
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

/// Owns its controllers so they are disposed together with the dialog route (after its exit animation).
class _MessageDialog extends StatefulWidget {
  const _MessageDialog({required this.existing});
  final Announcement? existing;

  @override
  State<_MessageDialog> createState() => _MessageDialogState();
}

class _MessageDialogState extends State<_MessageDialog> {
  late final TextEditingController _title = TextEditingController(text: widget.existing?.title ?? '');
  late final TextEditingController _body = TextEditingController(text: widget.existing?.body ?? '');
  late String _type = widget.existing?.type ?? 'info';
  late bool _active = widget.existing?.active ?? true;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.existing == null ? 'رسالة جديدة' : 'تعديل الرسالة'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(key: const ValueKey('msg-title'), controller: _title, decoration: const InputDecoration(labelText: 'العنوان')),
              TextField(key: const ValueKey('msg-body'), controller: _body, maxLines: 4, decoration: const InputDecoration(labelText: 'النص')),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                key: const ValueKey('msg-type'),
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'النوع'),
                items: <DropdownMenuItem<String>>[
                  for (final e in kMessageTypeLabels.entries) DropdownMenuItem<String>(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setState(() => _type = v ?? 'info'),
              ),
              SwitchListTile(
                key: const ValueKey('msg-active'),
                contentPadding: EdgeInsets.zero,
                title: const Text('مفعّلة'),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(
            key: const ValueKey('msg-save'),
            onPressed: () => Navigator.pop(context, <String, dynamic>{'title': _title.text.trim(), 'body': _body.text, 'type': _type, 'active': _active}),
            child: const Text('حفظ'),
          ),
        ],
      );
}
