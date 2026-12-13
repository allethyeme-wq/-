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
        children: <Widget>[
          if (config.buttonVisible('settings.themes'))
            ListTile(
              key: const ValueKey('set-themes'),
              leading: const MishkatIcon(MishkatIconId.themes),
              title: const Text('المظهر والثيمات'),
              onTap: () => _push(
                context,
                Scaffold(appBar: AppBar(title: const Text('المظهر والثيمات')), body: ThemesTab(controller: theme)),
              ),
            ),
          ListTile(
            key: const ValueKey('set-motion'),
            leading: const MishkatIcon(MishkatIconId.settings),
            title: const Text('الحركة والاهتزاز'),
            onTap: () => _push(
              context,
              Scaffold(appBar: AppBar(title: const Text('الحركة والاهتزاز')), body: MotionTab(settings: motion)),
            ),
          ),
          if (config.buttonVisible('settings.contactDeveloper'))
            ListTile(
              key: const ValueKey('set-contact'),
              leading: const MishkatIcon(MishkatIconId.info),
              title: Text(config.text('developer.title', fallback: 'عن المطور')),
              onTap: () => _push(context, _ContactPage(config: config)),
            ),
          if (config.buttonVisible('settings.licenses'))
            ListTile(
              key: const ValueKey('set-licenses'),
              leading: const MishkatIcon(MishkatIconId.info),
              title: const Text('التراخيص والإسناد'),
              onTap: () => _push(context, const _LicensesPage()),
            ),
          const Divider(),
          ListTile(
            key: const ValueKey('open-lab'),
            leading: const Icon(Icons.science_outlined),
            title: const Text('مختبر التصميم (للمطورين)'),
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
