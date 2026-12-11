import 'package:flutter/material.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import '../state/admin_controller.dart';
import '../state/labels.dart';
import 'common.dart';

const Map<String, MotionRange> _ranges = <String, MotionRange>{
  'micro': kDurationMicro,
  'button': kDurationButton,
  'page': kDurationPage,
  'overlay': kDurationOverlay,
  'celebrate': kDurationCelebrate,
};

class ThemesPage extends StatelessWidget {
  const ThemesPage({super.key, required this.controller});
  final AdminController controller;

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      controller: controller,
      title: 'الثيمات والحركة',
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final d = controller.draft;
          if (d == null) return const SizedBox.shrink();
          final readOnly = !controller.can('config:write');
          final enabled = d.enabledThemeIds;
          final all = enabled == null;
          return ListView(
            children: <Widget>[
              const SectionTitle('الثيمات المتاحة للمستخدم'),
              SwitchListTile(
                key: const ValueKey('themes-all'),
                title: const Text('كل الثيمات متاحة'),
                value: all,
                onChanged: readOnly
                    ? null
                    : (v) => controller.edit((c) => c.withThemes(v ? null : <String>[for (final t in kBuiltInThemeSpecs) t.id])),
              ),
              for (final t in kBuiltInThemeSpecs)
                SwitchListTile(
                  key: ValueKey('theme-${t.id}'),
                  title: Text(t.nameAr),
                  subtitle: t.isBase ? const Text('الهوية الأساسية، لا يمكن إخفاؤها') : null,
                  value: t.isBase || all || enabled.contains(t.id),
                  onChanged: readOnly || all || t.isBase
                      ? null
                      : (v) => controller.edit((c) {
                            final cur = <String>[...(c.enabledThemeIds ?? <String>[])];
                            v ? cur.add(t.id) : cur.remove(t.id);
                            return c.withThemes(cur);
                          }),
                ),
              const SectionTitle('مدد الحركة (ضمن الحدود الآمنة)'),
              for (final e in _ranges.entries)
                _MotionTile(
                  id: e.key,
                  range: e.value,
                  value: d.motionOverrides[e.key],
                  readOnly: readOnly,
                  onChanged: (ms) => controller.edit((c) => c.withMotionOverride(e.key, ms)),
                ),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }
}

class _MotionTile extends StatelessWidget {
  const _MotionTile({required this.id, required this.range, required this.value, required this.readOnly, required this.onChanged});

  final String id;
  final MotionRange range;
  final int? value;
  final bool readOnly;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final current = value ?? range.defaultMs;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text('${labelOf(kMotionLabels, id)}: $current ms${value == null ? ' (افتراضي)' : ''}')),
              if (value != null)
                TextButton(key: ValueKey('motion-reset-$id'), onPressed: readOnly ? null : () => onChanged(null), child: const Text('افتراضي')),
            ],
          ),
          Slider(
            key: ValueKey('motion-$id'),
            min: range.minMs.toDouble(),
            max: range.maxMs.toDouble(),
            divisions: range.maxMs - range.minMs,
            value: current.clamp(range.minMs, range.maxMs).toDouble(),
            onChanged: readOnly ? null : (v) => onChanged(v.round()),
          ),
        ],
      ),
    );
  }
}
