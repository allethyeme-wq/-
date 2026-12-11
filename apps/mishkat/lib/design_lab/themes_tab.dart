import 'package:flutter/material.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

class ThemesTab extends StatelessWidget {
  const ThemesTab({super.key, required this.controller});

  final ThemeController controller;

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final themes = controller.enabledThemes;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text('اختر الثيم', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        for (final t in themes)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _ThemeTile(
              spec: t,
              selected: t.id == controller.current.id,
              onTap: () => controller.select(t.id),
            ),
          ),
        const SizedBox(height: 8),
        if (!controller.current.isBase)
          LiquidButton(
            label: 'العودة إلى الهوية البيضاء',
            icon: MishkatIconId.themes,
            onPressed: controller.resetToBase,
          ),
        const SizedBox(height: 16),
        MishkatCard(
          child: Text(
            'هذه بطاقة معاينة: تتغير الألوان وقوالب الأزرار والأيقونات مع الثيم المختار.',
            style: TextStyle(color: p.textPrimary, height: 1.6),
          ),
        ),
      ],
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({required this.spec, required this.selected, required this.onTap});

  final MishkatThemeSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = spec.palette;
    return Semantics(
      button: true,
      selected: selected,
      label: spec.nameAr,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: p.background,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? p.primary : p.outline, width: selected ? 2.5 : 1),
          ),
          child: Row(
            children: <Widget>[
              for (final c in <Color>[p.primary, p.accent, p.surfaceAlt])
                Container(
                  width: 22,
                  height: 22,
                  margin: const EdgeInsetsDirectional.only(end: 6),
                  decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: p.outline)),
                ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  spec.nameAr,
                  style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w700, fontSize: 16),
                ),
              ),
              if (selected) MishkatIcon(MishkatIconId.check, color: p.primary),
            ],
          ),
        ),
      ),
    );
  }
}
