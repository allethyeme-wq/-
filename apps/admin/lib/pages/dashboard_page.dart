import 'package:flutter/material.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import '../state/admin_controller.dart';
import 'audit_page.dart';
import 'common.dart';
import 'developer_page.dart';
import 'features_page.dart';
import 'messages_page.dart';
import 'notifications_page.dart';
import 'texts_page.dart';
import 'themes_page.dart';
import 'versions_page.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.controller});
  final AdminController controller;

  static const List<(MishkatIconId, String, String)> later = <(MishkatIconId, String, String)>[
    (MishkatIconId.quran, 'القراء والمصادر الصوتية', 'المرحلة 3'),
    (MishkatIconId.adhkar, 'محتوى الأذكار والتعليم والشعر', 'المرحلة 4–5'),
    (MishkatIconId.mediaLibrary, 'مكتبة الوسائط والتراخيص', 'المرحلة 6'),
  ];

  void _open(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final entries = <(MishkatIconId, String, String, Widget Function())>[
      (MishkatIconId.settings, 'الأقسام والميزات والأزرار', 'إظهار وإخفاء ما يراه المستخدم', () => FeaturesPage(controller: controller)),
      (MishkatIconId.themes, 'الثيمات والحركة', 'الثيمات المتاحة ومدد الحركة', () => ThemesPage(controller: controller)),
      (MishkatIconId.info, 'النصوص', 'عناوين ونصوص التطبيق', () => TextsPage(controller: controller)),
      (MishkatIconId.settings, 'المطوّر والصيانة والتحديث', 'بيانات التواصل، وضع الصيانة، إصدارات التحديث', () => DeveloperPage(controller: controller)),
      (MishkatIconId.info, 'الرسائل والإعلانات', 'إنشاء وجدولة واستهداف الرسائل', () => MessagesPage(controller: controller)),
      (MishkatIconId.info, 'الإشعارات', 'إشعارات الدفع لأجهزة المستخدمين', () => NotificationsPage(controller: controller)),
      (MishkatIconId.info, 'النسخ والاسترجاع', 'سجل التغييرات والرجوع لنسخة سابقة', () => VersionsPage(controller: controller)),
      (MishkatIconId.info, 'سجل العمليات', 'من غيّر ماذا ومتى', () => AuditPage(controller: controller)),
    ];
    return AdminPage(
      controller: controller,
      title: 'لوحة تحكم مِشكاة',
      actions: <Widget>[
        IconButton(
          key: const ValueKey('logout'),
          tooltip: 'تسجيل الخروج',
          icon: const Icon(Icons.logout),
          onPressed: () async {
            if (await confirm(context, 'تسجيل الخروج؟')) await controller.logout();
          },
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Text('مرحبًا ${controller.profile?.username ?? ''} — النسخة المنشورة: ${controller.server?.version ?? '-'}', style: TextStyle(color: p.textSecondary)),
          const SizedBox(height: 12),
          for (final (icon, title, sub, build) in entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: MishkatCard(
                onTap: () => _open(context, build()),
                semanticLabel: title,
                child: Row(
                  children: <Widget>[
                    MishkatIcon(icon, color: p.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(title, style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w600)),
                          Text(sub, style: TextStyle(color: p.textSecondary, fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SectionTitle('قادمة في مراحل لاحقة'),
          for (final (icon, title, phase) in later)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Opacity(
                opacity: 0.6,
                child: MishkatCard(
                  child: Row(children: <Widget>[
                    MishkatIcon(icon, color: p.primary),
                    const SizedBox(width: 12),
                    Expanded(child: Text(title, style: TextStyle(color: p.textPrimary))),
                    Text(phase, style: TextStyle(color: p.textSecondary, fontSize: 12)),
                  ]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
