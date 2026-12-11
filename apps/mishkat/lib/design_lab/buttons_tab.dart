import 'package:flutter/material.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

class ButtonsTab extends StatefulWidget {
  const ButtonsTab({super.key});

  @override
  State<ButtonsTab> createState() => _ButtonsTabState();
}

class _ButtonsTabState extends State<ButtonsTab> {
  LiquidButtonStatus _status = LiquidButtonStatus.idle;
  bool _saved = false;
  int _confirmedByHold = 0;
  int _confirmedBySlide = 0;
  double _volume = 0.6;
  int _shareTaps = 0;

  Future<void> _runDemo() async {
    setState(() => _status = LiquidButtonStatus.busy);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    setState(() => _status = LiquidButtonStatus.success);
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    setState(() => _status = LiquidButtonStatus.idle);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    Widget section(String title, Widget child) => Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: TextStyle(color: p.textSecondary, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              child,
            ],
          ),
        );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        section(
          'الزر السائل (إجراء رئيسي)',
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LiquidButton(
              label: 'إنشاء فيديو قرآني',
              icon: MishkatIconId.publishQuran,
              status: _status,
              onPressed: _runDemo,
            ),
          ),
        ),
        section(
          'زر الحفظ المغناطيسي',
          Row(
            children: <Widget>[
              MagneticSaveButton(
                saved: _saved,
                icon: MishkatIconId.favorite,
                semanticLabel: 'المفضلة',
                onChanged: (v) => setState(() => _saved = v),
              ),
              const SizedBox(width: 8),
              Text(_saved ? 'محفوظ' : 'غير محفوظ', style: TextStyle(color: p.textPrimary)),
            ],
          ),
        ),
        section(
          'الضغط المطوّل للتأكيد',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              HoldToConfirmButton(
                label: 'اضغط مطولاً لحذف العنصر',
                hint: 'ارفع إصبعك للإلغاء',
                destructive: true,
                onConfirmed: () => setState(() => _confirmedByHold++),
              ),
              const SizedBox(height: 6),
              Text('مرات التأكيد: $_confirmedByHold', style: TextStyle(color: p.textSecondary)),
            ],
          ),
        ),
        section(
          'السحب للتأكيد',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SlideToConfirm(
                label: 'اسحب لإنهاء الإعداد',
                onConfirmed: () => setState(() => _confirmedBySlide++),
              ),
              const SizedBox(height: 6),
              Text('مرات التأكيد: $_confirmedBySlide', style: TextStyle(color: p.textSecondary)),
            ],
          ),
        ),
        section(
          'عنصر تحكم مرن (الصوت)',
          ElasticSlider(
            value: _volume,
            icon: MishkatIconId.sound,
            label: 'مستوى الصوت',
            onChanged: (v) => setState(() => _volume = v),
          ),
        ),
        section(
          'المشاركة',
          Row(
            children: <Widget>[
              ShareBloomButton(semanticLabel: 'مشاركة', onShare: () => setState(() => _shareTaps++)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'عدد الضغطات: $_shareTaps (الربط بنافذة مشاركة النظام يأتي مع ميزة انشر القرآن)',
                  style: TextStyle(color: p.textSecondary, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
