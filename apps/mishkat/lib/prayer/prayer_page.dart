import 'dart:async';

import 'package:flutter/material.dart';
import '../ui/glass.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:timezone/timezone.dart' as tz;

import '../quran/quran_ui_helpers.dart';
import 'location_provider.dart';
import 'prayer_controller.dart';
import '../qibla/qibla.dart';
import 'prayer_notifier.dart';
import 'prayer_engine.dart';

String fmtClock(tz.TZDateTime t) {
  final h12 = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final mm = t.minute.toString().padLeft(2, '0');
  return '$h12:$mm ${t.hour < 12 ? 'ص' : 'م'}';
}

String fmtDuration(Duration d) {
  final s = d.inSeconds < 0 ? 0 : d.inSeconds;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(s ~/ 3600)}:${two(s % 3600 ~/ 60)}:${two(s % 60)}';
}

/// Prayer times screen: five prayers, next prayer + countdown, time since the
/// previous prayer, customizable iqama counter, city / method / alerts settings.
class PrayerPage extends StatefulWidget {
  const PrayerPage({
    super.key,
    required this.controller,
    required this.config,
    this.onAlertsChanged,
    this.scheduler,
    this.location,
  });

  /// Device notification scheduler (null → alert switches only store the choice).
  final AlertScheduler? scheduler;

  /// Optional GPS provider; manual city choice always remains available.
  final LocationProvider? location;
  final PrayerController controller;
  final RemoteConfig config;

  /// Called when settings that affect scheduled reminders change.
  final VoidCallback? onAlertsChanged;

  @override
  State<PrayerPage> createState() => _PrayerPageState();
}

class _PrayerPageState extends State<PrayerPage> {
  Timer? _tick;

  void _changed() {
    widget.onAlertsChanged?.call();
    widget.scheduler?.sync();
  }

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const GlassBarBackground(),
        title: const Text('مواقيت الصلاة'),
        actions: <Widget>[
          IconButton(
            key: const ValueKey('open-qibla'),
            tooltip: 'اتجاه القبلة',
            icon: const Icon(Icons.explore_outlined),
            onPressed: () {
              final city = c.settings.city;
              Navigator.of(context).push<void>(MaterialPageRoute<void>(
                  builder: (_) => Directionality(
                      textDirection: TextDirection.rtl, child: QiblaPage(lat: city.lat, lng: city.lng, placeName: city.label))));
            },
          ),
          IconButton(
            key: const ValueKey('open-prayer-settings'),
            tooltip: 'الإعدادات',
            icon: const Icon(Icons.tune),
            onPressed: () => _openSettings(context),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final st = c.status();
          final day = c.today();
          final iq = c.iqamaStatus();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              InkWell(
                key: const ValueKey('pick-city'),
                onTap: () => _pickCity(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
                    const Icon(Icons.location_on_outlined),
                    const SizedBox(width: 6),
                    Text(c.settings.city.label,
                        key: const ValueKey('city-label'), style: Theme.of(context).textTheme.titleMedium),
                    const Icon(Icons.arrow_drop_down),
                  ]),
                ),
              ),
              if (widget.location != null)
                Center(
                  child: TextButton.icon(
                    key: const ValueKey('use-gps'),
                    icon: const Icon(Icons.my_location),
                    label: const Text('استخدام موقعي الحالي'),
                    onPressed: () => _useGps(context),
                  ),
                ),
              _HeroCard(st: st, iq: iq),
              const SizedBox(height: 14),
              for (final p in PrayerId.values) _PrayerRow(id: p, c: c, day: day, isNext: p == st.next),
            ],
          );
        },
      ),
    );
  }

  Future<void> _useGps(BuildContext context) async {
    final r = await widget.location!.current();
    if (!context.mounted) return;
    if (r.outcome == LocationOutcome.ok) {
      await widget.controller.setLocation(r.lat!, r.lng!);
      _changed();
      return;
    }
    const msg = <LocationOutcome, String>{
      LocationOutcome.denied: 'لم يُمنح إذن الموقع. يمكنك اختيار المدينة يدوياً.',
      LocationOutcome.deniedForever: 'إذن الموقع مرفوض نهائياً. فعّله من إعدادات الجهاز أو اختر مدينتك يدوياً.',
      LocationOutcome.serviceOff: 'خدمة الموقع مغلقة. شغّلها أو اختر مدينتك يدوياً.',
      LocationOutcome.failed: 'تعذّر تحديد الموقع. اختر مدينتك يدوياً.',
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg[r.outcome]!, key: const ValueKey('gps-msg'))));
  }

  Future<void> _pickCity(BuildContext context) async {
    final city = await showDialog<City>(
      context: context,
      builder: (_) => _CityDialog(catalog: widget.controller.catalog),
    );
    if (city != null) {
      await widget.controller.setCity(city);
      _changed();
    }
  }

  void _openSettings(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SettingsSheet(
        controller: widget.controller,
        alertsAllowed: widget.config.featureEnabled('prayerNotifications'),
        onAlertsChanged: _changed,
        scheduler: widget.scheduler,
      ),
    );
  }
}

class _CityDialog extends StatefulWidget {
  const _CityDialog({required this.catalog});
  final CityCatalog catalog;
  @override
  State<_CityDialog> createState() => _CityDialogState();
}

class _CityDialogState extends State<_CityDialog> {
  final TextEditingController _q = TextEditingController();
  List<City> _res = const <City>[];

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('اختيار المدينة'),
        content: SizedBox(
          width: 360,
          height: 360,
          child: Column(children: <Widget>[
            TextField(
              key: const ValueKey('city-search'),
              controller: _q,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'ابحث بالعربية أو الإنجليزية'),
              onChanged: (v) => setState(() => _res = widget.catalog.search(v)),
            ),
            Expanded(
              child: ListView(children: <Widget>[
                for (final c in _res)
                  ListTile(
                    key: ValueKey('city-${c.id}'),
                    title: Text(c.label),
                    subtitle: Text('${c.nameEn} — ${c.country}'),
                    onTap: () => Navigator.pop(context, c),
                  ),
              ]),
            ),
          ]),
        ),
      );
}

class _SettingsSheet extends StatelessWidget {
  const _SettingsSheet({required this.controller, required this.alertsAllowed, this.onAlertsChanged, this.scheduler});
  final AlertScheduler? scheduler;
  final PrayerController controller;
  final bool alertsAllowed;
  final VoidCallback? onAlertsChanged;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final s = controller.settings;
          return ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: <Widget>[
              const Text('طريقة الحساب'),
              DropdownButton<CalcMethod>(
                key: const ValueKey('method-dropdown'),
                isExpanded: true,
                value: s.method,
                items: <DropdownMenuItem<CalcMethod>>[
                  for (final m in CalcMethod.values) DropdownMenuItem<CalcMethod>(value: m, child: Text(m.label)),
                ],
                onChanged: (m) {
                  if (m != null) {
                    controller.setMethod(m);
                    onAlertsChanged?.call();
                  }
                },
              ),
              const SizedBox(height: 8),
              const Text('وقت العصر'),
              SegmentedButton<AsrSchool>(
                key: const ValueKey('school'),
                segments: <ButtonSegment<AsrSchool>>[
                  for (final a in AsrSchool.values) ButtonSegment<AsrSchool>(value: a, label: Text(a.label)),
                ],
                selected: <AsrSchool>{s.school},
                onSelectionChanged: (v) {
                  controller.setSchool(v.first);
                  onAlertsChanged?.call();
                },
              ),
              const SizedBox(height: 8),
              const Text('المناطق المرتفعة (الفجر والعشاء)'),
              DropdownButton<HighLatMode>(
                key: const ValueKey('highlat-dropdown'),
                isExpanded: true,
                value: s.highLat,
                items: <DropdownMenuItem<HighLatMode>>[
                  for (final m in HighLatMode.values) DropdownMenuItem<HighLatMode>(value: m, child: Text(m.label)),
                ],
                onChanged: (m) {
                  if (m != null) {
                    controller.setHighLat(m);
                    onAlertsChanged?.call();
                  }
                },
              ),
              const Divider(),
              const Text('الإقامة وتعديل الدقائق (لا قيمة افتراضية)'),
              for (final p in kFivePrayers)
                Row(children: <Widget>[
                  SizedBox(width: 64, child: Text(kPrayerNames[p]!)),
                  const Text('إقامة'),
                  _Stepper(
                    k: 'iqama-${p.name}',
                    value: controller.iqama.of(p) ?? 0,
                    min: 0,
                    max: 120,
                    onChanged: (v) => controller.setIqama(p, v == 0 ? null : v),
                  ),
                  const Text('تعديل'),
                  _Stepper(
                    k: 'adj-${p.name}',
                    value: s.adjustmentsMinutes[p] ?? 0,
                    min: -30,
                    max: 30,
                    onChanged: (v) {
                      controller.setAdjustment(p, v);
                      onAlertsChanged?.call();
                    },
                  ),
                ]),
              if (alertsAllowed) ...<Widget>[
                const Divider(),
                const Text('التنبيهات'),
                for (final p in kFivePrayers)
                  SwitchListTile(
                    key: ValueKey('alert-${p.name}'),
                    dense: true,
                    title: Text('تنبيه صلاة ${kPrayerNames[p]}'),
                    value: controller.alertsOn.contains(p),
                    onChanged: (v) async {
                      if (v && scheduler != null) {
                        final ok = await scheduler!.enable(p);
                        if (!ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('لم يُمنح إذن الإشعارات؛ فعّله من إعدادات الجهاز.')));
                        }
                      } else {
                        await controller.toggleAlert(p, v);
                        onAlertsChanged?.call();
                      }
                    },
                  ),
                Row(children: <Widget>[
                  const Text('تذكير قبل الأذان بـ'),
                  _Stepper(
                    k: 'lead',
                    value: controller.leadMinutes,
                    min: 0,
                    max: 60,
                    onChanged: (v) {
                      controller.setLead(v);
                      onAlertsChanged?.call();
                    },
                  ),
                  const Text('دقيقة'),
                ]),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.k, required this.value, required this.min, required this.max, required this.onChanged});
  final String k;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
        IconButton(
          key: ValueKey('$k-minus'),
          icon: const Icon(Icons.remove_circle_outline, size: 20),
          onPressed: value > min ? () => onChanged(value - 1) : null,
        ),
        Text('$value', key: ValueKey('$k-value')),
        IconButton(
          key: ValueKey('$k-plus'),
          icon: const Icon(Icons.add_circle_outline, size: 20),
          onPressed: value < max ? () => onChanged(value + 1) : null,
        ),
      ]);
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.st, required this.iq});
  final dynamic st;
  final dynamic iq;

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    final on = p.onPrimary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: <Color>[p.primary, p.primaryEnd]),
        boxShadow: <BoxShadow>[BoxShadow(color: p.primary.withValues(alpha: 0.25), blurRadius: 22, offset: const Offset(0, 8))],
      ),
      child: Column(children: <Widget>[
        Text('الصلاة القادمة', style: tt.labelLarge?.copyWith(color: on.withValues(alpha: 0.85))),
        const SizedBox(height: 2),
        Text(kPrayerNames[st.next]!, key: const ValueKey('next-prayer'),
            style: tt.displaySmall?.copyWith(color: on, fontWeight: FontWeight.w700)),
        Text(fmtClock(st.nextTime), key: const ValueKey('next-time'), style: tt.titleLarge?.copyWith(color: on)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(color: on.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(22)),
          child: Text('متبقٍ ${fmtDuration(st.untilNext)}',
              key: const ValueKey('countdown'), style: tt.titleMedium?.copyWith(color: on, fontWeight: FontWeight.w600)),
        ),
        const SizedBox(height: 10),
        Text('مضى على صلاة ${kPrayerNames[st.previous]} ${fmtDuration(st.sincePrevious)}',
            key: const ValueKey('since-previous'), style: tt.bodySmall?.copyWith(color: on.withValues(alpha: 0.85))),
        if (iq != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('الإقامة (${kPrayerNames[iq.prayer]}) بعد ${fmtDuration(iq.remaining)}',
                key: const ValueKey('iqama-countdown'), style: tt.bodyMedium?.copyWith(color: on, fontWeight: FontWeight.bold)),
          ),
      ]),
    );
  }
}

class _PrayerRow extends StatelessWidget {
  const _PrayerRow({required this.id, required this.c, required this.day, required this.isNext});
  final PrayerId id;
  final dynamic c;
  final dynamic day;
  final bool isNext;

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    final iqama = c.iqama.of(id);
    return Container(
      key: ValueKey('row-${id.name}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: isNext ? p.primary.withValues(alpha: 0.10) : p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: isNext ? p.primary : p.outline, width: isNext ? 1.5 : 1),
      ),
      child: Row(children: <Widget>[
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Text(kPrayerNames[id]!,
                style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: isNext ? p.primary : p.textPrimary)),
            if (iqama != null)
              Text('الإقامة بعد ${latinDigits(iqama)} د', style: tt.bodySmall?.copyWith(color: p.textSecondary)),
          ]),
        ),
        Text(fmtClock(day.times[id]!),
            key: ValueKey('time-${id.name}'),
            style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600, color: isNext ? p.primary : p.textPrimary)),
      ]),
    );
  }
}
