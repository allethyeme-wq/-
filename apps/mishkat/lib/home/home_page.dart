import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../learn/learn_page.dart';
import '../poetry/poetry_page.dart';
import '../prayer/prayer_engine.dart';
import '../prayer/prayer_page.dart';
import '../quran/quran_tab.dart';
import '../settings/settings_page.dart';
import '../sounds/sounds_page.dart';
import '../tasbih/tasbih_page.dart';
import 'app_services.dart';
import '../names/names_page.dart';
import '../adhkar/adhkar_page.dart';
import '../publish/file_sink.dart';
import '../publish/native_encoder.dart';
import '../publish/publish_page.dart';

class _Section {
  const _Section(this.id, this.icon, this.title);
  final String id;
  final MishkatIconId icon;
  final String title;
}

const List<_Section> _sections = <_Section>[
  _Section('quran', MishkatIconId.quran, 'المصحف'),
  _Section('prayer', MishkatIconId.prayer, 'مواقيت الصلاة'),
  _Section('adhkar', MishkatIconId.adhkar, 'الأذكار'),
  _Section('namesOfAllah', MishkatIconId.namesOfAllah, 'أسماء الله الحسنى'),
  _Section('tasbih', MishkatIconId.tasbih, 'التسبيح'),
  _Section('publishQuran', MishkatIconId.publishQuran, 'نشر الآيات'),
  _Section('learn', MishkatIconId.learn, 'التعلّم'),
  _Section('poetry', MishkatIconId.poetry, 'الشعر'),
  _Section('mediaLibrary', MishkatIconId.mediaLibrary, 'الأصوات الطبيعية'),
];

/// The real home screen. Sections appear or disappear with the dashboard's
/// `sections.*` switches; sections whose content is not yet approved stay off
/// by default.
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.theme,
    required this.motion,
    required this.prefs,
    required this.config,
    required this.servicesFuture,
  });

  final ThemeController theme;
  final MotionSettings motion;
  final SharedPreferences prefs;
  final RemoteConfig config;
  final Future<AppServices> servicesFuture;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Timer? _tick;
  AppServices? _services;

  @override
  void initState() {
    super.initState();
    widget.servicesFuture.then((s) {
      if (!mounted) return;
      setState(() => _services = s);
      s.scheduler.sync();
    });
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _services != null && widget.config.sectionEnabled('prayer')) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _open(BuildContext context, String id) {
    final s = _services;
    final cfg = widget.config;
    Widget? page;
    switch (id) {
      case 'quran':
        page = QuranTab(prefs: widget.prefs, config: cfg);
      case 'prayer':
        if (s != null) {
          page = PrayerPage(controller: s.prayer, config: cfg, scheduler: s.scheduler, location: s.location);
        }
      case 'tasbih':
        if (s != null) page = TasbihPage(store: s.tasbih, config: cfg);
      case 'publishQuran':
        page = PublishPage(config: cfg, sink: SystemSink(), encoderFactory: NativeVideoEncoder.new);
      case 'learn':
        page = LearnPage(prefs: widget.prefs, config: cfg);
      case 'poetry':
        page = PoetryPage(prefs: widget.prefs, config: cfg);
      case 'mediaLibrary':
        page = SoundsPage(config: cfg);
      case 'adhkar':
        page = AdhkarPage(prefs: widget.prefs);
      case 'namesOfAllah':
        page = NamesPage(prefs: widget.prefs);
    }
    if (page == null) return;
    Navigator.of(context).push<void>(MaterialPageRoute<void>(
      builder: (_) => Directionality(textDirection: TextDirection.rtl, child: page!),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    final visible = _sections.where((s) => cfg.sectionEnabled(s.id)).toList();
    final s = _services;
    return Scaffold(
      appBar: AppBar(
        title: const Text('مِشكاة'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: <Widget>[
          if (cfg.sectionEnabled('settings'))
            IconButton(
              key: const ValueKey('open-settings'),
              tooltip: 'الإعدادات',
              icon: const MishkatIcon(MishkatIconId.settings),
              onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
                builder: (_) => Directionality(
                  textDirection: TextDirection.rtl,
                  child: SettingsPage(
                    theme: widget.theme,
                    motion: widget.motion,
                    prefs: widget.prefs,
                    config: cfg,
                  ),
                ),
              )),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            if (cfg.sectionEnabled('prayer') && s != null) _NextPrayerCard(services: s, onTap: () => _open(context, 'prayer')),
            const SizedBox(height: 8),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.25,
              children: <Widget>[
                for (final sec in visible)
                  Card(
                    key: ValueKey('section-${sec.id}'),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => _open(context, sec.id),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          MishkatIcon(sec.icon, size: 36, color: Theme.of(context).colorScheme.primary),
                          const SizedBox(height: 8),
                          Text(sec.title, textAlign: TextAlign.center),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NextPrayerCard extends StatelessWidget {
  const _NextPrayerCard({required this.services, required this.onTap});
  final AppServices services;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final st = services.prayer.status();
    final cs = Theme.of(context).colorScheme;
    return Card(
      key: const ValueKey('home-next-prayer'),
      color: cs.primaryContainer,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: <Widget>[
            Text(services.prayer.settings.city.label, style: Theme.of(context).textTheme.labelLarge),
            Text('${kPrayerNames[st.next]} — ${fmtClock(st.nextTime)}',
                key: const ValueKey('home-next-name'), style: Theme.of(context).textTheme.headlineSmall),
            Text('متبقٍ ${fmtDuration(st.untilNext)}', key: const ValueKey('home-countdown')),
          ]),
        ),
      ),
    );
  }
}
