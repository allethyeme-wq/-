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
    final cs = Theme.of(context).colorScheme;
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
                  child: SizedBox(
                    width: 240,
                    height: 240,
                    child: Stack(alignment: Alignment.center, children: <Widget>[
                      SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: target > 0 ? store.count / target : 0,
                          strokeWidth: 10,
                          backgroundColor: cs.surfaceContainerHighest,
                        ),
                      ),
                      Text(arabicDigits(store.count),
                          key: const ValueKey('tasbih-count'),
                          style: Theme.of(context).textTheme.displayLarge),
                    ]),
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
              const Divider(),
              Text('الإحصاءات', style: Theme.of(context).textTheme.titleMedium),
              _stat('اليوم', store.today, key: 'stat-today'),
              _stat('آخر ٧ أيام', store.week, key: 'stat-week'),
              _stat('الإجمالي', store.total, key: 'stat-total'),
              _stat('الدورات المكتملة', store.rounds, key: 'stat-rounds'),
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

  Widget _stat(String label, int v, {required String key}) => ListTile(
        dense: true,
        title: Text(label),
        trailing: Text(arabicDigits(v), key: ValueKey(key)),
      );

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
