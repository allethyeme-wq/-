import 'package:flutter/material.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import '../state/admin_controller.dart';

/// Shared page frame: title, error banner, busy bar and (for config editors) the save bar.
class AdminPage extends StatelessWidget {
  const AdminPage({super.key, required this.controller, required this.title, required this.child, this.withSaveBar = true, this.actions, this.fab});

  final AdminController controller;
  final String title;
  final Widget child;
  final bool withSaveBar;
  final List<Widget>? actions;
  final Widget? fab;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: Text(title), actions: actions, backgroundColor: Colors.transparent, scrolledUnderElevation: 0),
        floatingActionButton: fab,
        bottomNavigationBar: withSaveBar ? SaveBar(controller: controller) : null,
        body: Column(
          children: <Widget>[
            if (controller.busy) const LinearProgressIndicator(minHeight: 2),
            if (controller.error != null) ErrorBanner(message: controller.error!),
            // Keep the form width readable on tablets (switches were far from their labels).
            Expanded(child: Align(alignment: Alignment.topCenter, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: child))),
          ],
        ),
      ),
    );
  }
}

class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.error;
    return Container(
      key: const ValueKey('error-banner'),
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.1), border: Border.all(color: c), borderRadius: BorderRadius.circular(12)),
      child: Text(message, style: TextStyle(color: c, height: 1.5)),
    );
  }
}

/// "Unsaved changes" bar with save / discard. Hidden when nothing changed.
class SaveBar extends StatelessWidget {
  const SaveBar({super.key, required this.controller});
  final AdminController controller;

  @override
  Widget build(BuildContext context) {
    if (!controller.dirty) return const SizedBox.shrink();
    final p = context.mishkat.palette;
    final canWrite = controller.can('config:write');
    return Material(
      elevation: 8,
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: <Widget>[
              Expanded(child: Text(canWrite ? 'تغييرات غير محفوظة' : 'لا تملك صلاحية الحفظ', style: TextStyle(color: p.textPrimary))),
              TextButton(key: const ValueKey('discard'), onPressed: controller.busy ? null : controller.discard, child: const Text('تراجع')),
              const SizedBox(width: 8),
              FilledButton(
                key: const ValueKey('save'),
                onPressed: controller.busy || !canWrite ? null : () => controller.save(),
                child: const Text('حفظ ونشر'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<bool> confirm(BuildContext context, String message, {String action = 'تأكيد'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(message),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(action)),
      ],
    ),
  );
  return r ?? false;
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text(text, style: Theme.of(context).textTheme.titleMedium));
}
