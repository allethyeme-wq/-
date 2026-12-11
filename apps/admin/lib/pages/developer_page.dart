import 'package:flutter/material.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import '../state/admin_controller.dart';
import 'common.dart';

class DeveloperPage extends StatelessWidget {
  const DeveloperPage({super.key, required this.controller});
  final AdminController controller;

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      controller: controller,
      title: 'المطوّر والصيانة والتحديث',
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final d = controller.draft;
          if (d == null) return const SizedBox.shrink();
          final ro = !controller.can('config:write');
          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              Text('بيانات المطوّر', style: Theme.of(context).textTheme.titleMedium),
              _Field(fieldKey: 'dev-name', label: 'الاسم', value: d.developerName, readOnly: ro, onChanged: (v) => controller.edit((c) => c.withDeveloper(name: v))),
              _Field(fieldKey: 'dev-bio', label: 'نبذة', value: d.developerBio, lines: 3, readOnly: ro, onChanged: (v) => controller.edit((c) => c.withDeveloper(bio: v))),
              _Field(fieldKey: 'dev-wa', label: 'رقم واتساب (أرقام فقط مع رمز الدولة)', value: d.whatsappNumber, ltr: true, readOnly: ro, onChanged: (v) => controller.edit((c) => c.withDeveloper(whatsappNumber: v))),
              _Field(fieldKey: 'dev-tg', label: 'معرّف تيليجرام (بدون @)', value: d.telegramUsername, ltr: true, readOnly: ro, onChanged: (v) => controller.edit((c) => c.withDeveloper(telegramUsername: v))),
              const Divider(height: 32),
              Text('وضع الصيانة', style: Theme.of(context).textTheme.titleMedium),
              SwitchListTile(
                key: const ValueKey('maintenance-enabled'),
                contentPadding: EdgeInsets.zero,
                title: const Text('تفعيل الصيانة (يُوقف التطبيق للمستخدمين)'),
                value: d.maintenanceEnabled,
                onChanged: ro ? null : (v) => controller.edit((c) => c.withMaintenance(enabled: v, message: c.maintenanceMessage)),
              ),
              _Field(fieldKey: 'maintenance-message', label: 'رسالة الصيانة', value: d.maintenanceMessage, lines: 3, readOnly: ro, onChanged: (v) => controller.edit((c) => c.withMaintenance(enabled: c.maintenanceEnabled, message: v))),
              const Divider(height: 32),
              Text('التحديث', style: Theme.of(context).textTheme.titleMedium),
              _Field(fieldKey: 'update-latest', label: 'أحدث إصدار (مثل 1.2.0)', value: d.latestVersion, ltr: true, readOnly: ro, onChanged: (v) => controller.edit((c) => c.withUpdate(latestVersion: v))),
              _Field(fieldKey: 'update-min', label: 'أدنى إصدار مدعوم (الأقدم يُجبر على التحديث)', value: d.minSupportedVersion, ltr: true, readOnly: ro, onChanged: (v) => controller.edit((c) => c.withUpdate(minSupportedVersion: v))),
              _Field(fieldKey: 'update-url', label: 'رابط التحديث (https)', value: d.updateUrl, ltr: true, readOnly: ro, onChanged: (v) => controller.edit((c) => c.withUpdate(url: v))),
              _Field(fieldKey: 'update-notes', label: 'ملاحظات التحديث', value: d.updateNotes, lines: 3, readOnly: ro, onChanged: (v) => controller.edit((c) => c.withUpdate(notes: v))),
            ],
          );
        },
      ),
    );
  }
}

/// Text field that keeps its own controller so typing is never interrupted by rebuilds.
class _Field extends StatefulWidget {
  const _Field({required this.fieldKey, required this.label, required this.value, required this.onChanged, this.lines = 1, this.ltr = false, this.readOnly = false});

  final String fieldKey;
  final String label;
  final String value;
  final int lines;
  final bool ltr;
  final bool readOnly;
  final ValueChanged<String> onChanged;

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  late final TextEditingController _c = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(covariant _Field old) {
    super.didUpdateWidget(old);
    // External change (discard / reload / rollback): reflect it, but never fight the user's typing.
    if (widget.value != _c.text && widget.value != old.value) _c.text = widget.value;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: TextField(
          key: ValueKey(widget.fieldKey),
          controller: _c,
          readOnly: widget.readOnly,
          minLines: 1,
          maxLines: widget.lines,
          textDirection: widget.ltr ? TextDirection.ltr : null,
          decoration: InputDecoration(labelText: widget.label, border: const OutlineInputBorder()),
          onChanged: widget.onChanged,
        ),
      );
}
