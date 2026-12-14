import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design_lab/design_lab_page.dart';
import '../design_lab/motion_tab.dart';
import '../design_lab/themes_tab.dart';
import 'licenses_data.dart';

/// Settings: themes, motion, contact, licences and the design lab (kept here
/// for developers). Each entry follows the dashboard's `settings.*` buttons.
class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.theme,
    required this.motion,
    required this.prefs,
    required this.config,
  });

  final ThemeController theme;
  final MotionSettings motion;
  final SharedPreferences prefs;
  final RemoteConfig config;

  void _push(BuildContext c, Widget w) => Navigator.of(c).push<void>(
        MaterialPageRoute<void>(builder: (_) => Directionality(textDirection: TextDirection.rtl, child: w)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: <Widget>[
          const _GroupLabel('التخصيص'),
          if (config.buttonVisible('settings.themes'))
            _SettingTile(
              key: const ValueKey('set-themes'),
              icon: const MishkatIcon(MishkatIconId.themes),
              title: 'المظهر والثيمات',
              subtitle: 'عشرة ثيمات بالهوية البيضاء الأساسية',
              onTap: () => _push(
                context,
                Scaffold(appBar: AppBar(title: const Text('المظهر والثيمات')), body: ThemesTab(controller: theme)),
              ),
            ),
          _SettingTile(
            key: const ValueKey('set-motion'),
            icon: const MishkatIcon(MishkatIconId.settings),
            title: 'الحركة والاهتزاز',
            subtitle: 'الانتقالات والتأثيرات واللمس',
            onTap: () => _push(
              context,
              Scaffold(appBar: AppBar(title: const Text('الحركة والاهتزاز')), body: MotionTab(settings: motion)),
            ),
          ),
          const _GroupLabel('عن التطبيق'),
          if (config.buttonVisible('settings.contactDeveloper'))
            _SettingTile(
              key: const ValueKey('set-contact'),
              icon: const MishkatIcon(MishkatIconId.info),
              title: config.text('developer.title', fallback: 'عن المطور'),
              subtitle: 'التواصل والملاحظات',
              onTap: () => _push(context, _ContactPage(config: config)),
            ),
          if (config.buttonVisible('settings.licenses'))
            _SettingTile(
              key: const ValueKey('set-licenses'),
              icon: const MishkatIcon(MishkatIconId.info),
              title: 'التراخيص والإسناد',
              subtitle: 'مصادر المحتوى وحالة الحقوق',
              onTap: () => _push(context, const _LicensesPage()),
            ),
          const _GroupLabel('للمطورين'),
          _SettingTile(
            key: const ValueKey('open-lab'),
            icon: const Icon(Icons.science_outlined),
            title: 'مختبر التصميم',
            subtitle: 'معاينة الأزرار والحركة والثيمات',
            onTap: () => _push(
              context,
              DesignLabPage(theme: theme, motion: motion, quranPrefs: prefs, config: config),
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Text(text,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(color: context.mishkat.palette.textSecondary, fontWeight: FontWeight.w600)),
      );
}

class _SettingTile extends StatelessWidget {
  const _SettingTile({super.key, required this.icon, required this.title, required this.subtitle, required this.onTap});
  final Widget icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: p.outline)),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(children: <Widget>[
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(14)),
                alignment: Alignment.center,
                child: IconTheme(data: IconThemeData(color: p.primary, size: 24), child: icon),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                  Text(title, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: tt.bodySmall?.copyWith(color: p.textSecondary)),
                ]),
              ),
              Icon(Icons.chevron_left, color: p.textSecondary),
            ]),
          ),
        ),
      ),
    );
  }
}

class _ContactPage extends StatelessWidget {
  const _ContactPage({required this.config});
  final RemoteConfig config;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, String value, String key) => value.trim().isEmpty
        ? const SizedBox.shrink()
        : ListTile(
            title: Text(label),
            subtitle: Text(value, key: ValueKey(key)),
            trailing: IconButton(
              icon: const Icon(Icons.copy),
              tooltip: 'نسخ',
              onPressed: () {
                Clipboard.setData(ClipboardData(text: value));
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم النسخ')));
              },
            ),
          );
    return Scaffold(
      appBar: AppBar(title: Text(config.text('developer.title', fallback: 'عن المطور'))),
      body: ListView(children: <Widget>[
        row('الاسم', config.developerName, 'dev-name'),
        row('نبذة', config.developerBio, 'dev-bio'),
        row('واتساب', config.whatsappNumber, 'dev-whatsapp'),
        row('تيليجرام', config.telegramUsername, 'dev-telegram'),
        if ([config.developerName, config.developerBio, config.whatsappNumber, config.telegramUsername]
            .every((e) => e.trim().isEmpty))
          const Padding(padding: EdgeInsets.all(24), child: Text('لا توجد بيانات تواصل منشورة بعد.')),
      ]),
    );
  }
}

class _LicensesPage extends StatelessWidget {
  const _LicensesPage();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('التراخيص والإسناد')),
        body: ListView(children: <Widget>[
          for (final l in kLicenseItems)
            ListTile(
              key: ValueKey('license-${l.name}'),
              title: Text(l.name),
              subtitle: Text('${l.role}\n${l.license}\nالحالة: ${l.status}\n${l.url}'),
              isThreeLine: true,
            ),
          ListTile(
            key: const ValueKey('license-packages'),
            title: const Text('تراخيص مكتبات البرمجيات'),
            onTap: () => showLicensePage(context: context, applicationName: 'مِشكاة'),
          ),
        ]),
      );
}
