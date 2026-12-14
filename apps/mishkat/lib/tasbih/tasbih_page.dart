import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import '../quran/quran_ui_helpers.dart';
import 'tasbih_store.dart';

/// Tasbih screen. Remote switches: button `tasbih.reset` hides the reset button.
class TasbihPage extends StatelessWidget {
  const TasbihPage({super.key, required this.store, required this.config});
  final TasbihStore store;
  final RemoteConfig config;

  Future<void> _tap() async {
    final done = await store.tap();
    if (store.vibrate) {
      await (done || store.dailyGoalReached && store.today == store.dailyGoal
          ? HapticFeedback.heavyImpact()
          : HapticFeedback.selectionClick());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('التسبيح')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final target = store.target;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              if (store.active != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(store.active!,
                      key: const ValueKey('tasbih-active'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall),
                ),
              Center(
                child: GestureDetector(
                  key: const ValueKey('tasbih-tap'),
                  onTap: _tap,
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey('pulse-${store.count}'),
                    tween: Tween<double>(begin: store.count == 0 ? 1 : 1.05, end: 1),
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    builder: (_, v, child) => Transform.scale(scale: v, child: child),
                    child: Container(
                      width: 270,
                      height: 270,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                            colors: <Color>[context.mishkat.palette.primary, context.mishkat.palette.primaryEnd]),
                        boxShadow: <BoxShadow>[
                          BoxShadow(color: context.mishkat.palette.primary.withValues(alpha: 0.30), blurRadius: 28, offset: const Offset(0, 12)),
                        ],
                      ),
                      child: Stack(alignment: Alignment.center, children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: SizedBox.expand(
                            child: CircularProgressIndicator(
                              value: target > 0 ? store.count / target : 0,
                              strokeWidth: 8,
                              strokeCap: StrokeCap.round,
                              color: context.mishkat.palette.onPrimary,
                              backgroundColor: context.mishkat.palette.onPrimary.withValues(alpha: 0.22),
                            ),
                          ),
                        ),
                        Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                          Text(arabicDigits(store.count),
                              key: const ValueKey('tasbih-count'),
                              style: Theme.of(context).textTheme.displayLarge?.copyWith(
                                  fontSize: 84, fontWeight: FontWeight.w700, color: context.mishkat.palette.onPrimary)),
                          Text(target > 0 ? 'من ${arabicDigits(target)}' : 'عدّ حر',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(color: context.mishkat.palette.onPrimary.withValues(alpha: 0.85))),
                        ]),
                      ]),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(alignment: WrapAlignment.center, spacing: 8, children: <Widget>[
                for (final t in const <int>[33, 99, 100, 0])
                  ChoiceChip(
                    key: ValueKey('target-$t'),
                    label: Text(t == 0 ? 'حر' : arabicDigits(t)),
                    selected: target == t,
                    onSelected: (_) => store.setTarget(t),
                  ),
              ]),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
                if (config.buttonVisible('tasbih.reset'))
                  TextButton.icon(
                    key: const ValueKey('tasbih-reset'),
                    icon: const Icon(Icons.restart_alt),
                    label: const Text('تصفير'),
                    onPressed: store.reset,
                  ),
                const SizedBox(width: 12),
                const Text('اهتزاز'),
                Switch(
                  key: const ValueKey('tasbih-vibrate'),
                  value: store.vibrate,
                  onChanged: store.setVibrate,
                ),
              ]),
              const SizedBox(height: 18),
              Text('الإحصاءات', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Row(children: <Widget>[
                Expanded(child: _stat(context, 'اليوم', store.today, key: 'stat-today')),
                const SizedBox(width: 8),
                Expanded(child: _stat(context, 'آخر ٧ أيام', store.week, key: 'stat-week')),
              ]),
              const SizedBox(height: 8),
              Row(children: <Widget>[
                Expanded(child: _stat(context, 'الإجمالي', store.total, key: 'stat-total')),
                const SizedBox(width: 8),
                Expanded(child: _stat(context, 'الدورات المكتملة', store.rounds, key: 'stat-rounds')),
              ]),
              ListTile(
                key: const ValueKey('daily-goal'),
                title: Text(store.dailyGoal == 0
                    ? 'الهدف اليومي: غير محدد'
                    : 'الهدف اليومي: ${arabicDigits(store.dailyGoal)}'
                        '${store.dailyGoalReached ? ' — تحقّق ✓' : ''}'),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _editGoal(context),
              ),
              const Divider(),
              Row(children: <Widget>[
                Expanded(child: Text('الأذكار المحفوظة', style: Theme.of(context).textTheme.titleMedium)),
                IconButton(
                  key: const ValueKey('add-dhikr'),
                  tooltip: 'إضافة ذكر',
                  icon: const Icon(Icons.add),
                  onPressed: () => _addDhikr(context),
                ),
              ]),
              if (store.saved.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('لا أذكار محفوظة. أضف ذكرك الخاص بالزر +، أو سبّح عدّاً حراً.'),
                ),
              for (final d in store.saved)
                RadioListTile<String>(
                  key: ValueKey('dhikr-$d'),
                  value: d,
                  groupValue: store.active,
                  title: Text(d),
                  secondary: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => store.removeDhikr(d),
                  ),
                  onChanged: store.select,
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _stat(BuildContext context, String label, int v, {required String key}) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: p.outline)),
      child: Column(children: <Widget>[
        Text(arabicDigits(v), key: ValueKey(key), style: tt.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: p.primary)),
        const SizedBox(height: 2),
        Text(label, style: tt.bodySmall?.copyWith(color: p.textSecondary)),
      ]),
    );
  }

  Future<void> _addDhikr(BuildContext context) async {
    final text = await showDialog<String>(context: context, builder: (_) => const _TextDialog(title: 'ذكر جديد', hint: 'اكتب الذكر'));
    if (text != null) await store.addDhikr(text);
  }

  Future<void> _editGoal(BuildContext context) async {
    final text = await showDialog<String>(
        context: context,
        builder: (_) => const _TextDialog(title: 'الهدف اليومي', hint: 'عدد (٠ لإلغاء الهدف)', numeric: true));
    final n = int.tryParse(text ?? '');
    if (n != null) await store.setDailyGoal(n);
  }
}

class _TextDialog extends StatefulWidget {
  const _TextDialog({required this.title, required this.hint, this.numeric = false});
  final String title;
  final String hint;
  final bool numeric;
  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  final TextEditingController _c = TextEditingController();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: TextField(
          key: const ValueKey('dialog-field'),
          controller: _c,
          autofocus: true,
          keyboardType: widget.numeric ? TextInputType.number : TextInputType.text,
          decoration: InputDecoration(hintText: widget.hint),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(
            key: const ValueKey('dialog-ok'),
            onPressed: () => Navigator.pop(context, _c.text),
            child: const Text('حفظ'),
          ),
        ],
      );
}
