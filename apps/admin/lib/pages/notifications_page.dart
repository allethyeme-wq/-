import 'package:flutter/material.dart';

import '../state/admin_controller.dart';
import 'common.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, required this.controller});
  final AdminController controller;
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.controller.loadPush());
  }

  Future<void> _create() async {
    final fields = await showDialog<Map<String, dynamic>>(context: context, builder: (c) => const _NotifDialog());
    if (fields != null) await widget.controller.createNotification(fields);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return AdminPage(
      controller: c,
      title: 'الإشعارات',
      withSaveBar: false,
      fab: c.can('notifications:write') ? FloatingActionButton(key: const ValueKey('push-add'), onPressed: _create, child: const Icon(Icons.add)) : null,
      child: ListenableBuilder(
        listenable: c,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.only(bottom: 96),
          children: <Widget>[
            ListTile(
              key: const ValueKey('push-devices'),
              leading: const Icon(Icons.phone_android),
              title: Text('أجهزة مسجّلة: Android ${c.push.android} • iPhone ${c.push.ios}'),
              subtitle: const Text('يصل الإشعار فقط للأجهزة التي سجّلت رمز الإشعارات (يتطلب إعداد Firebase)'),
            ),
            if (c.push.notifications.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('لا توجد إشعارات'))),
            for (final n in c.push.notifications)
              ListTile(
                key: ValueKey('push-${n.id}'),
                title: Text(n.title),
                subtitle: Text(n.status == 'sent' ? 'أُرسل: ${n.sent} • فشل: ${n.failed}' : 'مسودة'),
                trailing: n.status == 'draft' && c.can('notifications:write')
                    ? FilledButton(
                        key: ValueKey('push-send-${n.id}'),
                        onPressed: () async {
                          if (await confirm(context, 'إرسال "${n.title}" لجميع الأجهزة المستهدفة؟ لا يمكن التراجع.', action: 'إرسال')) await c.sendNotification(n.id);
                        },
                        child: const Text('إرسال'),
                      )
                    : null,
              ),
          ],
        ),
      ),
    );
  }
}

class _NotifDialog extends StatefulWidget {
  const _NotifDialog();
  @override
  State<_NotifDialog> createState() => _NotifDialogState();
}

class _NotifDialogState extends State<_NotifDialog> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _body = TextEditingController();
  bool _android = true, _ios = true;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('إشعار جديد'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
            TextField(key: const ValueKey('push-title'), controller: _title, decoration: const InputDecoration(labelText: 'العنوان')),
            TextField(key: const ValueKey('push-body'), controller: _body, maxLength: 240, maxLines: 3, decoration: const InputDecoration(labelText: 'النص')),
            CheckboxListTile(key: const ValueKey('push-android'), contentPadding: EdgeInsets.zero, title: const Text('Android'), value: _android, onChanged: (v) => setState(() => _android = v ?? false)),
            CheckboxListTile(key: const ValueKey('push-ios'), contentPadding: EdgeInsets.zero, title: const Text('iPhone'), value: _ios, onChanged: (v) => setState(() => _ios = v ?? false)),
          ]),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(
            key: const ValueKey('push-save'),
            onPressed: () => Navigator.pop(context, <String, dynamic>{
              'title': _title.text.trim(),
              'body': _body.text,
              if (_android != _ios) 'platforms': <String>[_android ? 'android' : 'ios'],
            }),
            child: const Text('حفظ كمسودة'),
          ),
        ],
      );
}
