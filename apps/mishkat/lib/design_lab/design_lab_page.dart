import 'package:flutter/material.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../quran/quran_tab.dart';
import 'buttons_tab.dart';
import 'motion_tab.dart';
import 'themes_tab.dart';

/// Phase 1 screen: lets the developer verify the shared design system
/// (themes, buttons, icons, motion, navigation) on a real device. It is
/// replaced by the real home screen in Phase 4.
class DesignLabPage extends StatefulWidget {
  const DesignLabPage({
    super.key,
    required this.theme,
    required this.motion,
    this.quranPrefs,
    this.config,
  });

  /// Needed to open the Quran reader (settings storage) and its remote switches.
  final SharedPreferences? quranPrefs;
  final RemoteConfig? config;

  final ThemeController theme;
  final MotionSettings motion;

  @override
  State<DesignLabPage> createState() => _DesignLabPageState();
}

class _DesignLabPageState extends State<DesignLabPage> {
  int _tab = 0;

  static const List<LiquidNavItem> _items = <LiquidNavItem>[
    LiquidNavItem(icon: MishkatIconId.themes, label: 'الثيمات'),
    LiquidNavItem(icon: MishkatIconId.favorite, label: 'الأزرار'),
    LiquidNavItem(icon: MishkatIconId.settings, label: 'الحركة'),
    LiquidNavItem(icon: MishkatIconId.quran, label: 'المصحف'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('مِشكاة — مختبر التصميم'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.theme,
          builder: (context, _) => IndexedStack(
            index: _tab,
            children: <Widget>[
              ThemesTab(controller: widget.theme),
              const ButtonsTab(),
              MotionTab(settings: widget.motion),
              _quranEntry(context),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: LiquidNavBar(
            items: _items,
            currentIndex: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
        ),
      ),
    );
  }

  Widget _quranEntry(BuildContext context) {
    final prefs = widget.quranPrefs;
    return Center(
      child: FilledButton.icon(
        key: const ValueKey('open-quran'),
        icon: const Icon(Icons.menu_book_outlined),
        label: const Text('فتح المصحف الشريف'),
        onPressed: prefs == null
            ? null
            : () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => Directionality(
                      textDirection: TextDirection.rtl,
                      child: QuranTab(prefs: prefs, config: widget.config ?? RemoteConfig.defaults()),
                    ),
                  ),
                ),
      ),
    );
  }
}
