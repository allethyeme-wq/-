import 'package:flutter/material.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

/// Phase 1 placeholder: shows what the dashboard will manage and when.
/// It intentionally has no controls yet: sign-in and server connection arrive
/// in Phase 2, and no inactive buttons are shown.
class AdminStatusPage extends StatelessWidget {
  const AdminStatusPage({super.key});

  static const List<(MishkatIconId, String, String)> planned = <(MishkatIconId, String, String)>[
    (MishkatIconId.settings, 'الإعدادات العامة والميزات والأزرار', 'المرحلة 2'),
    (MishkatIconId.themes, 'الثيمات وقوالب الأزرار والحركة', 'المرحلة 2'),
    (MishkatIconId.info, 'الرسائل والإعلانات والإشعارات', 'المرحلة 2'),
    (MishkatIconId.quran, 'القراء والمصادر الصوتية', 'المرحلة 3'),
    (MishkatIconId.adhkar, 'محتوى الأذكار والتعليم والشعر', 'المرحلة 4–5'),
    (MishkatIconId.mediaLibrary, 'مكتبة الوسائط والتراخيص', 'المرحلة 6'),
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    return Scaffold(
      appBar: AppBar(
        title: const Text('لوحة تحكم مِشكاة'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          MishkatCard(
            child: Text(
              'تطبيق مستقل للمطور. تسجيل الدخول والاتصال بالخادم في المرحلة الثانية، '
              'ولا تظهر أي أزرار قبل أن تكون عاملة فعلاً.',
              style: TextStyle(color: p.textPrimary, height: 1.6),
            ),
          ),
          const SizedBox(height: 16),
          Text('ما ستديره هذه اللوحة', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final (icon, title, phase) in planned)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: MishkatCard(
                child: Row(
                  children: <Widget>[
                    MishkatIcon(icon, color: p.primary),
                    const SizedBox(width: 12),
                    Expanded(child: Text(title, style: TextStyle(color: p.textPrimary))),
                    Text(phase, style: TextStyle(color: p.textSecondary, fontSize: 12)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
