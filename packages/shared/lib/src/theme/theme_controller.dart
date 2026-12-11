import 'package:flutter/material.dart';

import '../generated/theme_tokens.g.dart';
import 'mishkat_theme.dart';
import 'theme_spec.dart';

/// Holds the selected theme and the set of themes the developer has enabled.
///
/// * The white base identity is always available and is the fallback.
/// * [applyRemoteEnabledIds] lets the server (developer dashboard) hide or show
///   themes without an app update.
class ThemeController extends ChangeNotifier {
  ThemeController({
    List<MishkatThemeSpec>? themes,
    String? initialId,
    Iterable<String>? enabledIds,
  })  : _themes = List<MishkatThemeSpec>.unmodifiable(themes ?? kBuiltInThemeSpecs),
        _enabledIds = enabledIds?.toSet() {
    _currentId = _resolveInitial(initialId);
  }

  final List<MishkatThemeSpec> _themes;
  Set<String>? _enabledIds; // null = all enabled
  late String _currentId;
  final Map<String, ThemeData> _cache = <String, ThemeData>{};

  List<MishkatThemeSpec> get allThemes => _themes;

  /// Themes the user may choose from. The base theme is always included.
  List<MishkatThemeSpec> get enabledThemes =>
      _themes.where(_isEnabled).toList(growable: false);

  MishkatThemeSpec get base => _themes.firstWhere((t) => t.isBase, orElse: () => _themes.first);

  MishkatThemeSpec get current => _themes.firstWhere((t) => t.id == _currentId, orElse: () => base);

  ThemeData get themeData => _cache.putIfAbsent(current.id, () => buildMishkatTheme(current));

  bool _isEnabled(MishkatThemeSpec t) => t.isBase || _enabledIds == null || _enabledIds!.contains(t.id);

  String _resolveInitial(String? id) {
    final match = _themes.where((t) => t.id == id && _isEnabled(t));
    return match.isNotEmpty ? match.first.id : base.id;
  }

  /// Selects a theme. Returns false if the id is unknown or disabled.
  bool select(String id) {
    final match = _themes.where((t) => t.id == id && _isEnabled(t));
    if (match.isEmpty) return false;
    if (_currentId == id) return true;
    _currentId = id;
    notifyListeners();
    return true;
  }

  /// Returns to the default white identity.
  void resetToBase() {
    if (_currentId == base.id) return;
    _currentId = base.id;
    notifyListeners();
  }

  /// Applies the list of enabled theme ids received from the server.
  /// `null` means "all themes enabled". If the active theme becomes disabled
  /// the controller falls back to the white identity.
  void applyRemoteEnabledIds(Iterable<String>? ids) {
    _enabledIds = ids?.toSet();
    if (!_isEnabled(current)) _currentId = base.id;
    notifyListeners();
  }
}

/// Convenience constant so apps can start from the generated default id.
const String kInitialThemeId = kDefaultThemeId;
