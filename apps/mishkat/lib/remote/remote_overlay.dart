import 'package:flutter/material.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import 'remote_controller.dart';

/// Wraps the app: blocks on maintenance / required update, and shows
/// dismissible announcements and the optional-update notice on top.
class RemoteOverlay extends StatelessWidget {
  const RemoteOverlay({super.key, required this.controller, required this.child});

  final RemoteController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final cfg = controller.config;
        if (controller.maintenance) {
          return _BlockingScreen(
            key: const ValueKey('maintenance'),
            title: cfg.text('maintenance.title', fallback: 'التطبيق تحت الصيانة'),
            message: cfg.maintenanceMessage,
          );
        }
        if (controller.updateRequired) {
          return _BlockingScreen(
            key: const ValueKey('update-required'),
            title: cfg.text('update.title', fallback: 'يلزم تحديث التطبيق'),
            message: cfg.updateNotes,
            link: cfg.updateUrl,
          );
        }
        final banners = <Widget>[
          if (controller.updateAvailable)
            _Banner(
              key: const ValueKey('update-available'),
              type: 'info',
              title: cfg.text('update.title', fallback: 'يتوفر إصدار جديد'),
              body: cfg.updateNotes,
            ),
          for (final m in controller.visibleMessages)
            _Banner(
              key: ValueKey('msg-${m.id}'),
              type: m.type,
              title: m.title,
              body: m.body,
              onDismiss: () => controller.dismiss(m.id),
            ),
        ];
        if (banners.isEmpty) return child;
        return Column(
          children: <Widget>[
            Material(
              color: Colors.transparent,
              child: SafeArea(bottom: false, child: Column(children: banners)),
            ),
            Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: child)),
          ],
        );
      },
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({super.key, required this.type, required this.title, required this.body, this.onDismiss});

  final String type;
  final String title;
  final String body;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = context.mishkat.palette;
    final accent = switch (type) {
      'urgent' => scheme.error,
      'warning' => const Color(0xFFB7791F),
      'success' => const Color(0xFF2F855A),
      _ => p.primary,
    };
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.10),
        border: Border.all(color: accent.withValues(alpha: 0.6)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w700)),
                if (body.isNotEmpty) Text(body, style: TextStyle(color: p.textPrimary, height: 1.5)),
              ],
            ),
          ),
          if (onDismiss != null)
            // Plain tap target (no Tooltip): this widget lives above the Navigator, so there is no Overlay.
            Semantics(
              button: true,
              label: 'إغلاق',
              child: GestureDetector(
                key: const ValueKey('dismiss'),
                behavior: HitTestBehavior.opaque,
                onTap: onDismiss,
                child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.close, size: 18)),
              ),
            ),
        ],
      ),
    );
  }
}

class _BlockingScreen extends StatelessWidget {
  const _BlockingScreen({super.key, required this.title, required this.message, this.link});

  final String title;
  final String message;
  final String? link;

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
                if (message.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(message, textAlign: TextAlign.center, style: TextStyle(color: p.textPrimary, height: 1.6)),
                ],
                if (link != null && link!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 16),
                  SelectableText(link!, textDirection: TextDirection.ltr, style: TextStyle(color: p.primary)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
