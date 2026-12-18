import 'package:flutter/material.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import '../state/admin_controller.dart';
import '../state/labels.dart';
import 'common.dart';

/// Reciter switches (server-controlled, OFF by default) next to the honest rights status of every
/// content source. The status text is informational: flipping a switch does not grant any right.
class ContentRightsPage extends StatelessWidget {
  const ContentRightsPage({super.key, required this.controller});
  final AdminController controller;

  static const List<(String, String)> reciters = <(String, String)>[
    ('reciterAlafasy', 'العفاسي — everyayah.com: لا ترخيص صريح، لم يُطلب إذن'),
    ('reciterSudais', 'السديس — everyayah.com: لا ترخيص صريح، لم يُطلب إذن'),
    ('reciterMasad', 'مسعد — nourelquran.com: حقوق محفوظة، لم يُطلب إذن'),
  ];

  static const List<(String, String)> sources = <(String, String)>[
    ('نص المصحف', 'Tanzil — يُحفظ دون تعديل، شرط الإسناد'),
    ('خط المصحف', 'KFGQPC — ترخيصه مذكور في شاشة التراخيص'),
    ('أسطر المصحف (567 من 604 صفحة)', 'KFGQPC عبر QUL — CC BY 4.0 (قيد تأكيد المالك)'),
    ('الأذكار', 'نص آلي قيد المراجعة الشرعية؛ الموثّق بشرياً قلة فقط'),
    ('أسماء الله الحسنى', 'المعاني قيد مراجعة شرعية'),
    ('الشعر', 'ويكي مصدر — تراخيص كل قصيدة في شاشة التراخيص'),
    ('الأصوات الطبيعية', 'تراخيص CC0 / CC BY مذكورة لكل مقطع'),
    ('القراء المرخّصون', 'لا أحد بعد — القائمة فارغة (licensed_reciters.json)'),
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    return AdminPage(
      controller: controller,
      title: 'القراء والمحتوى والتراخيص',
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final d = controller.draft;
          if (d == null) return const SizedBox.shrink();
          final readOnly = !controller.can('config:write');
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: <Widget>[
              const SectionTitle('القراء (مغلقون افتراضياً)'),
              for (final (id, note) in reciters)
                SwitchListTile(
                  key: ValueKey('reciter-$id'),
                  title: Text(labelOf(kFeatureLabels, id)),
                  subtitle: Text(note),
                  value: d.featureEnabled(id),
                  onChanged: readOnly ? null : (v) => controller.edit((c) => c.withFeature(id, v)),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text('التفعيل لا يمنح حقاً. لا تفعّل قارئاً قبل الحصول على إذنه كتابةً.', style: TextStyle(color: p.textSecondary, fontSize: 12)),
              ),
              const SectionTitle('حالة حقوق المحتوى'),
              for (final (name, status) in sources)
                ListTile(
                  title: Text(name),
                  subtitle: Text(status),
                ),
            ],
          );
        },
      ),
    );
  }
}
