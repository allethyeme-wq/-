import 'package:flutter/material.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

class MotionTab extends StatelessWidget {
  const MotionTab({super.key, required this.settings});

  final MotionSettings settings;

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          SwitchListTile(
            title: const Text('تقليل الحركة'),
            subtitle: const Text('تصبح الانتقالات فورية، وتبقى كل الوظائف تعمل'),
            value: settings.level == MotionLevel.reduced,
            onChanged: (v) => settings.level = v ? MotionLevel.reduced : MotionLevel.normal,
          ),
          SwitchListTile(
            title: const Text('المؤثرات الزخرفية'),
            subtitle: const Text('التوهج والضبابية الزجاجية'),
            value: settings.decorativeEffects,
            onChanged: (v) => settings.decorativeEffects = v,
          ),
          SwitchListTile(
            title: const Text('الاهتزاز اللمسي'),
            value: settings.haptics,
            onChanged: (v) => settings.haptics = v,
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('مكتبة الأيقونات', style: Theme.of(context).textTheme.titleMedium),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final id in MishkatIconId.values)
                SizedBox(
                  width: 84,
                  child: Column(
                    children: <Widget>[
                      MishkatIcon(id, size: 28, color: p.primary),
                      const SizedBox(height: 4),
                      Text(
                        id.name,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.textSecondary, fontSize: 11),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
