import 'package:flutter/material.dart';
import '../ui/glass.dart';
import 'package:flutter/services.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design_lab/design_lab_page.dart';
import '../design_lab/motion_tab.dart';
import '../ui/live_backgrounds.dart';
import '../design_lab/themes_tab.dart';
import '../ui/mishkat_ui.dart';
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
      appBar: AppBar(title: const Text('الإعدادات'), backgroundColor: Colors.transparent, scrolledUnderElevation: 0, flexibleSpace: const GlassBarBackground()),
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
          ValueListenableBuilder<bool>(
            valueListenable: LiveBackgrounds.enabled,
            builder: (context, on, _) {
              final p = context.mishkat.palette;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: p.surface,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: p.outline)),
                  clipBehavior: Clip.antiAlias,
                  child: SwitchListTile(
                    key: const ValueKey('set-live'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    secondary: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(14)),
                      alignment: Alignment.center,
                      child: Icon(Icons.water_outlined, color: p.primary, size: 24),
                    ),
                    title: const Text('الخلفيات المتحركة', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('أمواج، مطر، غيوم، نجوم… أوقفها لتوفير البطارية'),
                    value: on,
                    onChanged: (v) => LiveBackgrounds.save(prefs, v),
                  ),
                ),
              );
            },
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
    Widget row(String label, String value, String key, IconData icon) => value.trim().isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SectionCard(
              title: label,
              icon: icon,
              child: Row(children: <Widget>[
                Expanded(child: SelectableText(value, key: ValueKey(key), style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.8))),
                IconButton(
                  icon: const Icon(Icons.copy),
                  tooltip: 'نسخ',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: value));
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم النسخ')));
                  },
                ),
              ]),
            ),
          );
    return Scaffold(
      appBar: AppBar(title: Text(config.text('developer.title', fallback: 'عن المطور'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: <Widget>[
        row('الاسم', config.developerName, 'dev-name', Icons.person_outline),
        row('نبذة', config.developerBio, 'dev-bio', Icons.notes),
        row('واتساب', config.whatsappNumber, 'dev-whatsapp', Icons.chat_outlined),
        row('تيليجرام', config.telegramUsername, 'dev-telegram', Icons.send_outlined),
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
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('التراخيص والإسناد')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: <Widget>[
        for (var i = 0; i < kLicenseItems.length; i++)
          FadeSlideIn(
            index: i,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SectionCard(
                key: ValueKey('license-${kLicenseItems[i].name}'),
                title: kLicenseItems[i].name,
                icon: Icons.verified_user_outlined,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                  Text(kLicenseItems[i].role, style: tt.bodyMedium?.copyWith(height: 1.7)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 6, children: <Widget>[
                    StatusChip(kLicenseItems[i].license, icon: Icons.gavel, tone: ChipTone.neutral),
                    StatusChip(kLicenseItems[i].status, tone: kLicenseItems[i].status.contains('موثّق') ? ChipTone.good : ChipTone.warn),
                  ]),
                  const SizedBox(height: 8),
                  Directionality(textDirection: TextDirection.ltr, child: Text(kLicenseItems[i].url, style: tt.bodySmall?.copyWith(color: p.textSecondary))),
                ]),
              ),
            ),
          ),
        PressCard(
          key: const ValueKey('license-packages'),
          onTap: () => showLicensePage(context: context, applicationName: 'مِشكاة'),
          child: const Padding(
            padding: EdgeInsets.all(16),
            child: Row(children: <Widget>[IconBadge(Icons.code), SizedBox(width: 14), Expanded(child: Text('تراخيص مكتبات البرمجيات')), Icon(Icons.chevron_left)]),
          ),
        ),
      ]),
    );
  }
}
