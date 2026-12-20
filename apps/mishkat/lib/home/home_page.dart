import 'dart:async';
import 'dart:math' as math;

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:mishkat_quran/mishkat_quran.dart' show Reciter, parseLicensedReciters;
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../hifz/hifz_page.dart';
import '../ui/glass.dart';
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
  _Section('hifz', MishkatIconId.hifz, 'الحفظ'),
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

  Widget? _pageFor(String id) {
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
        page = FutureBuilder<List<Reciter>>(
          future: _loadLicensedReciters(),
          builder: (context, snap) => PublishPage(
            key: ValueKey('publish-${snap.data?.length ?? 0}'),
            config: cfg,
            sink: SystemSink(),
            encoderFactory: NativeVideoEncoder.new,
            licensedReciters: snap.data ?? const <Reciter>[],
          ),
        );
      case 'learn':
        page = LearnPage(prefs: widget.prefs, config: cfg);
      case 'hifz':
        page = HifzPage(prefs: widget.prefs, config: cfg);
      case 'poetry':
        page = PoetryPage(prefs: widget.prefs, config: cfg);
      case 'mediaLibrary':
        page = SoundsPage(config: cfg);
      case 'adhkar':
        page = AdhkarPage(prefs: widget.prefs, includeAuto: cfg.featureEnabled('adhkarShowAutoMatched'), config: cfg);
      case 'namesOfAllah':
        page = NamesPage(prefs: widget.prefs);
    }
    return page;
  }

  /// Main pages carry the glass tab bar; full-space screens (the Mushaf reader, tools) do not.
  static const Set<String> _withNav = <String>{'adhkar', 'prayer', 'settings'};

  Widget _settingsPage() => SettingsPage(theme: widget.theme, motion: widget.motion, prefs: widget.prefs, config: widget.config);

  void _open(BuildContext context, String id, {bool replace = false}) {
    final page = id == 'settings' ? _settingsPage() : _pageFor(id);
    if (page == null) return;
    final wrapped = _withNav.contains(id) ? MainNavShell(items: _navItems(id), child: page) : page;
    final route = MaterialPageRoute<void>(builder: (_) => Directionality(textDirection: TextDirection.rtl, child: wrapped));
    final nav = Navigator.of(context);
    replace ? nav.pushReplacement<void, void>(route) : nav.push<void>(route);
  }

  /// Tab bar items. [current] is 'home' on the home screen; on a main page it is that page's id.
  List<GlassNavItem> _navItems(String current) {
    final cfg = widget.config;
    final home = current == 'home';
    void go(String id) {
      if (id == current) return;
      if (id == 'home') {
        Navigator.of(context).popUntil((r) => r.isFirst);
      } else {
        _open(context, id, replace: !home);
      }
    }

    GlassNavItem item(String id, String label, Widget icon) =>
        GlassNavItem(key: ValueKey('nav-$id'), icon: icon, label: label, selected: id == current, onTap: () => go(id));
    return <GlassNavItem>[
      item('home', 'الرئيسية', const Icon(Icons.grid_view_rounded)),
      if (cfg.sectionEnabled('quran')) item('quran', 'المصحف', const MishkatIcon(MishkatIconId.quran)),
      if (cfg.sectionEnabled('adhkar')) item('adhkar', 'الأذكار', const MishkatIcon(MishkatIconId.adhkar)),
      if (cfg.sectionEnabled('prayer')) item('prayer', 'المواقيت', const MishkatIcon(MishkatIconId.prayer)),
      if (cfg.sectionEnabled('settings')) item('settings', 'الإعدادات', const MishkatIcon(MishkatIconId.settings)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    final visible = _sections.where((s) => cfg.sectionEnabled(s.id)).toList();
    final s = _services;
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final motion = MishkatMotion.of(context);
    final featured = visible.where((e) => e.id == 'quran').toList();
    final rest = visible.where((e) => e.id != 'quran').toList();

    Widget animated(int i, Widget child) {
      if (motion.reduced) return child;
      return TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: Duration(milliseconds: 380 + 55 * (i > 8 ? 8 : i)),
        curve: Curves.easeOutCubic,
        builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 18 * (1 - v)), child: c)),
        child: child,
      );
    }

    final navItems = _navItems('home');
    return Scaffold(
      extendBody: true,
      bottomNavigationBar: GlassNavBar(items: navItems),
      body: SafeArea(
        child: LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth >= 600;
          final cols = wide ? 3 : 2;
          return ListView(
            padding: EdgeInsets.fromLTRB(wide ? 32 : 18, 8, wide ? 32 : 18, 96),
            children: <Widget>[
              Row(children: <Widget>[
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                    Text('السلام عليكم', style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                    Text('مِشكاة', style: tt.headlineMedium?.copyWith(fontWeight: FontWeight.w700, color: cs.primary)),
                  ]),
                ),
                if (cfg.sectionEnabled('settings'))
                  IconButton.filledTonal(
                    key: const ValueKey('open-settings'),
                    tooltip: 'الإعدادات',
                    icon: const MishkatIcon(MishkatIconId.settings),
                    onPressed: () => _open(context, 'settings'),
                  ),
              ]),
              const SizedBox(height: 14),
              if (cfg.sectionEnabled('prayer') && s != null)
                animated(0, _NextPrayerCard(services: s, onTap: () => _open(context, 'prayer'))),
              const SizedBox(height: 14),
              for (final sec in featured)
                animated(1, _SectionTile(sec: sec, wide: true, onTap: () => _open(context, sec.id))),
              if (featured.isNotEmpty) const SizedBox(height: 12),
              _TileGrid(
                cols: cols,
                children: <Widget>[
                  for (var i = 0; i < rest.length; i++)
                    animated(i + 2, _SectionTile(sec: rest[i], onTap: () => _open(context, rest[i].id))),
                ],
              ),
            ],
          );
        }),
      ),
    );
  }
}

/// Lays tiles out in equal-height rows; a last odd tile stretches across the row.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.cols, required this.children});
  final int cols;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += cols) {
      final chunk = children.sublist(i, i + cols > children.length ? children.length : i + cols);
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
            for (var k = 0; k < chunk.length; k++) ...<Widget>[
              if (k > 0) const SizedBox(width: 12),
              Expanded(child: chunk[k]),
            ],
          ]),
        ),
      ));
    }
    return Column(children: rows);
  }
}

// Each section gets its own silhouette and tint so the grid reads as a set of distinct places,
// not one repeated button. Tints are mixed from the active theme, so all ten themes keep working.
BorderRadius _shapeFor(String id) {
  switch (id) {
    case 'quran':
      return const BorderRadius.only(
          topLeft: Radius.circular(26), topRight: Radius.circular(26), bottomLeft: Radius.circular(26), bottomRight: Radius.circular(26));
    case 'prayer':
      return const BorderRadius.only(
          topLeft: Radius.circular(40), topRight: Radius.circular(40), bottomLeft: Radius.circular(14), bottomRight: Radius.circular(14));
    case 'adhkar':
      return const BorderRadius.only(
          topLeft: Radius.circular(30), bottomRight: Radius.circular(30), topRight: Radius.circular(10), bottomLeft: Radius.circular(10));
    case 'namesOfAllah':
      return BorderRadius.circular(34);
    case 'tasbih':
      return const BorderRadius.only(
          topRight: Radius.circular(30), bottomLeft: Radius.circular(30), topLeft: Radius.circular(10), bottomRight: Radius.circular(10));
    case 'publishQuran':
      return BorderRadius.circular(14);
    case 'learn':
      return const BorderRadius.only(
          topLeft: Radius.circular(40), topRight: Radius.circular(12), bottomLeft: Radius.circular(12), bottomRight: Radius.circular(40));
    case 'poetry':
      return const BorderRadius.only(
          topLeft: Radius.circular(12), topRight: Radius.circular(40), bottomLeft: Radius.circular(40), bottomRight: Radius.circular(12));
    default:
      return BorderRadius.circular(26);
  }
}

const Map<String, String> _blurb = <String, String>{
  'quran': 'اقرأ واستمع وتدبّر',
  'prayer': 'الأوقات والتنبيهات',
  'adhkar': 'أذكار اليوم والليلة',
  'namesOfAllah': 'تسعة وتسعون اسماً',
  'tasbih': 'عدّاد وأهداف يومية',
  'publishQuran': 'فيديو وصورة للآيات',
  'learn': 'اختبارات وبطاقات',
  'hifz': 'تدرّب وراجع بجدولة ذكية',
  'poetry': 'من عيون الشعر العربي',
  'mediaLibrary': 'أصوات الطبيعة للسكينة',
};

class _SectionTile extends StatefulWidget {
  const _SectionTile({required this.sec, required this.onTap, this.wide = false});
  final _Section sec;
  final VoidCallback onTap;
  final bool wide;

  @override
  State<_SectionTile> createState() => _SectionTileState();
}

class _SectionTileState extends State<_SectionTile> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final spec = context.mishkat;
    final p = spec.palette;
    final tt = Theme.of(context).textTheme;
    final sec = widget.sec;
    final feat = widget.wide;
    final fg = feat ? p.onPrimary : p.textPrimary;
    // White identity keeps its per-section silhouettes; occasion themes carry their own button template
    // (pill / bevel / arch / continuous / outlined / tonal ...) onto the tiles, icon badges and press feel.
    final outlined = !spec.isBase && spec.button.fill == ButtonFill.outlined;
    final tint = outlined ? Colors.transparent : Color.lerp(p.surface, p.primary, 0.045)!;
    final borderColor = outlined ? p.primary : p.outline;
    final ShapeBorder shape = spec.isBase
        ? RoundedRectangleBorder(borderRadius: _shapeFor(sec.id), side: BorderSide(color: feat ? Colors.transparent : p.outline))
        : mishkatSurfaceShape(spec.button,
            borderColor: feat ? Colors.transparent : borderColor, borderWidth: outlined ? 1.5 : 1);
    final feel = mishkatPressFeel(spec.button);
    final badgeShape = spec.isBase ? const CircleBorder() : mishkatIconBadgeShape(spec.button);
    final glassShape = spec.isBase
        ? RoundedRectangleBorder(borderRadius: _shapeFor(sec.id), side: BorderSide(color: glassEdge(p)))
        : mishkatSurfaceShape(spec.button, borderColor: outlined ? p.primary.withValues(alpha: 0.7) : glassEdge(p), borderWidth: outlined ? 1.4 : 1);
    return AnimatedScale(
      scale: _down ? feel.scale : 1,
      duration: feel.duration,
      curve: feel.curve,
      child: GlassSurface(
        enabled: !feat,
        shape: glassShape,
        tint: outlined ? Colors.transparent : tint,
        child: Material(
        key: ValueKey('section-${sec.id}'),
        color: Colors.transparent,
        child: Ink(
          decoration: ShapeDecoration(
            shape: shape,
            gradient: feat
                ? LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: <Color>[p.primary, p.primaryEnd])
                : null,
            shadows: !feat ? const <BoxShadow>[] : <BoxShadow>[
              BoxShadow(
                  color: p.primary.withValues(alpha: feat ? 0.22 : (outlined ? 0 : 0.07)),
                  blurRadius: feat ? 22 : 12,
                  offset: const Offset(0, 6)),
              if (!spec.isBase && spec.button.glow > 0 && MishkatMotion.of(context).decorative)
                BoxShadow(color: p.primary.withValues(alpha: spec.button.glow * 0.25), blurRadius: 18),
            ],
          ),
          child: InkWell(
            customBorder: shape,
            onTap: widget.onTap,
            onHighlightChanged: (v) => setState(() => _down = v),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: feat ? 22 : 18),
              child: feat
                  ? Row(children: <Widget>[
                      _IconBadge(icon: sec.icon, color: p.onPrimary, bg: p.onPrimary.withValues(alpha: 0.18), size: 30, shape: badgeShape),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                          Text(sec.title, style: tt.titleLarge?.copyWith(color: fg, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(_blurb[sec.id] ?? '', style: tt.bodyMedium?.copyWith(color: fg.withValues(alpha: 0.85))),
                        ]),
                      ),
                      Icon(Icons.chevron_left, color: fg),
                    ])
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                      _IconBadge(icon: sec.icon, color: p.primary, bg: p.primary.withValues(alpha: 0.10), size: 26, shape: badgeShape),
                      const SizedBox(height: 14),
                      Text(sec.title, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: fg)),
                      const SizedBox(height: 2),
                      Text(_blurb[sec.id] ?? '', style: tt.bodySmall?.copyWith(color: p.textSecondary)),
                    ]),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon, required this.color, required this.bg, required this.size, required this.shape});
  final ShapeBorder shape;
  final MishkatIconId icon;
  final Color color;
  final Color bg;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size + 22,
        height: size + 22,
        decoration: ShapeDecoration(color: bg, shape: shape),
        alignment: Alignment.center,
        child: MishkatIcon(icon, size: size, color: color),
      );
}

/// Subtle eight-point star lattice drawn behind the prayer card.
class _StarPainter extends CustomPainter {
  _StarPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    const step = 46.0;
    for (double y = 0; y < size.height + step; y += step) {
      for (double x = 0; x < size.width + step; x += step) {
        final c = Offset(x + (y / step).floor() % 2 * step / 2, y);
        final path = Path();
        for (var i = 0; i < 8; i++) {
          final r = i.isEven ? 16.0 : 8.0;
          final a = i * 3.14159265 / 4 - 3.14159265 / 8;
          final pt = c + Offset(r * _cos(a), r * _sin(a));
          i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
        }
        path.close();
        canvas.drawPath(path, paint);
      }
    }
  }

  static double _cos(double a) => math.cos(a);
  static double _sin(double a) => math.sin(a);

  @override
  bool shouldRepaint(_StarPainter old) => old.color != color;
}

class _NextPrayerCard extends StatelessWidget {
  const _NextPrayerCard({required this.services, required this.onTap});
  final AppServices services;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final st = services.prayer.status();
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    final decorative = MishkatMotion.of(context).decorative;
    return Material(
      key: const ValueKey('home-next-prayer'),
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: <Color>[p.primary, p.primaryEnd]),
          boxShadow: <BoxShadow>[BoxShadow(color: p.primary.withValues(alpha: 0.28), blurRadius: 24, offset: const Offset(0, 10))],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: onTap,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Stack(children: <Widget>[
              if (decorative)
                Positioned.fill(child: CustomPaint(painter: _StarPainter(p.onPrimary.withValues(alpha: 0.07)))),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                  Row(children: <Widget>[
                    Icon(Icons.place_outlined, size: 16, color: p.onPrimary.withValues(alpha: 0.85)),
                    const SizedBox(width: 4),
                    Text(services.prayer.settings.city.label,
                        style: tt.labelLarge?.copyWith(color: p.onPrimary.withValues(alpha: 0.9))),
                  ]),
                  const SizedBox(height: 10),
                  Text('الصلاة القادمة', style: tt.bodySmall?.copyWith(color: p.onPrimary.withValues(alpha: 0.8))),
                  Text('${kPrayerNames[st.next]} — ${fmtClock(st.nextTime)}',
                      key: const ValueKey('home-next-name'),
                      style: tt.headlineMedium?.copyWith(color: p.onPrimary, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: p.onPrimary.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(20)),
                    child: Text('متبقٍ ${fmtDuration(st.untilNext)}',
                        key: const ValueKey('home-countdown'), style: tt.bodyMedium?.copyWith(color: p.onPrimary)),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

Future<List<Reciter>> _loadLicensedReciters() async {
  try {
    return parseLicensedReciters(jsonDecode(await rootBundle.loadString('assets/data/licensed_reciters.json')));
  } catch (_) {
    return const <Reciter>[];
  }
}
