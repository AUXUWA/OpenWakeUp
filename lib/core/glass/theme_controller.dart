import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'optical_glass_frame_gate.dart';

enum LiquidGlassMode {
  ultra('极光'),
  standard('标准'),
  off('关闭');

  const LiquidGlassMode(this.label);

  final String label;
}

class AccentPreset {
  const AccentPreset({
    required this.id,
    required this.label,
    required this.color,
  });

  final String id;
  final String label;
  final Color color;
}

class AuroraPreset {
  const AuroraPreset({
    required this.id,
    required this.label,
    required this.lightOrbs,
    required this.darkOrbs,
  });

  final String id;
  final String label;
  final List<Color> lightOrbs;
  final List<Color> darkOrbs;
}

/// Curated 8-swatch FlClash + RikkaHub Material 3 Expressive seed palette.
const List<AccentPreset> kAccentPresets = [
  AccentPreset(id: 'glacier', label: '冰川蓝', color: Color(0xFF0A84FF)),
  AccentPreset(id: 'prism', label: '棱镜紫', color: Color(0xFF8B5CF6)),
  AccentPreset(id: 'cyan', label: '晴空青', color: Color(0xFF06B6D4)),
  AccentPreset(id: 'emerald', label: '翡翠绿', color: Color(0xFF10B981)),
  AccentPreset(id: 'amber', label: '落日琥珀', color: Color(0xFFF59E0B)),
  AccentPreset(id: 'rose', label: '霓虹玫红', color: Color(0xFFF43F5E)),
  AccentPreset(id: 'indigo', label: '深海靛蓝', color: Color(0xFF6366F1)),
  AccentPreset(id: 'mono', label: '极简黑白', color: Color(0xFF71717A)),
];

/// 6 dynamic living aurora ambient wallpapers crafted for optical liquid glass.
const List<AuroraPreset> kAuroraPresets = [
  AuroraPreset(
    id: 'glacier',
    label: '冰川水晶',
    lightOrbs: [Color(0xFF38BDF8), Color(0xFF818CF8), Color(0xFF2DD4BF)],
    darkOrbs: [Color(0xFF0EA5E9), Color(0xFF6366F1), Color(0xFF14B8A6)],
  ),
  AuroraPreset(
    id: 'nebula',
    label: '深空琉璃',
    lightOrbs: [Color(0xFF8B5CF6), Color(0xFFEC4899), Color(0xFF3B82F6)],
    darkOrbs: [Color(0xFF7C3AED), Color(0xFFDB2777), Color(0xFF2563EB)],
  ),
  AuroraPreset(
    id: 'sakura',
    label: '晨曦樱雪',
    lightOrbs: [Color(0xFFF472B6), Color(0xFFFB923C), Color(0xFFA78BFA)],
    darkOrbs: [Color(0xFFE11D48), Color(0xFFF97316), Color(0xFF8B5CF6)],
  ),
  AuroraPreset(
    id: 'emerald',
    label: '极地森光',
    lightOrbs: [Color(0xFF10B981), Color(0xFF06B6D4), Color(0xFF84CC16)],
    darkOrbs: [Color(0xFF059669), Color(0xFF0891B2), Color(0xFF10B981)],
  ),
  AuroraPreset(
    id: 'sunset',
    label: '落日熔金',
    lightOrbs: [Color(0xFFF59E0B), Color(0xFFF43F5E), Color(0xFF8B5CF6)],
    darkOrbs: [Color(0xFFD97706), Color(0xFFE11D48), Color(0xFF7C3AED)],
  ),
  AuroraPreset(
    id: 'minimal',
    label: '极简雾白',
    lightOrbs: [Color(0xFF94A3B8), Color(0xFFCBD5E1), Color(0xFF64748B)],
    darkOrbs: [Color(0xFF475569), Color(0xFF334155), Color(0xFF64748B)],
  ),
];

class ThemeController extends ChangeNotifier {
  ThemeController({SharedPreferences? prefs}) : _prefs = prefs {
    _load();
  }

  static const _kThemeMode = 'ow_theme_mode';
  static const _kPureBlack = 'ow_pure_black';
  static const _kColorStyle = 'ow_color_style';
  static const _kAccentId = 'ow_accent_id';
  static const _kGlassMode = 'ow_glass_mode';
  static const _kAuroraId = 'ow_aurora_id';

  final SharedPreferences? _prefs;
  final OpticalGlassFrameGate _frameGate = OpticalGlassFrameGate(
    frameBudgetMs: 16.67,
    confirmationWindows: 3,
  );

  ThemeMode _themeMode = ThemeMode.system;
  bool _pureBlack = false;
  ColorStyle _colorStyle = ColorStyle.vivid;
  String _accentId = 'glacier';
  String _auroraId = 'glacier';
  LiquidGlassMode _glassMode = LiquidGlassMode.ultra;
  bool _preferStandardFromGate = false;
  bool _timingsAttached = false;

  ThemeMode get themeMode => _themeMode;
  bool get pureBlack => _pureBlack;
  ColorStyle get colorStyle => _colorStyle;
  String get accentId => _accentId;
  String get auroraId => _auroraId;
  LiquidGlassMode get requestedGlassMode => _glassMode;
  bool get frameGateDowngraded => _frameGate.isDowngraded;
  bool get frameGateSteppedStandard => _preferStandardFromGate;
  OpticalGlassGateVerdict? get lastGateVerdict => _frameGate.lastVerdict;

  Color get seedColor => kAccentPresets
      .firstWhere(
        (p) => p.id == _accentId,
        orElse: () => kAccentPresets.first,
      )
      .color;

  AuroraPreset get auroraPreset => kAuroraPresets
      .firstWhere(
        (p) => p.id == _auroraId,
        orElse: () => kAuroraPresets.first,
      );

  LiquidGlassQuality? get effectiveLiquidGlass {
    if (_glassMode == LiquidGlassMode.off) return null;
    if (_frameGate.isDowngraded) return LiquidGlassQuality.standard;
    if (_glassMode == LiquidGlassMode.standard || _preferStandardFromGate) {
      return LiquidGlassQuality.standard;
    }
    return LiquidGlassQuality.ultra;
  }

  ThemeData buildTheme(Brightness brightness) {
    final effectiveStyle =
        _accentId == 'mono' ? ColorStyle.monochrome : _colorStyle;
    final scheme = seededColorScheme(
      seedColor: seedColor,
      brightness: brightness,
      style: effectiveStyle,
    ).toPureBlack(_pureBlack);
    return ThemeData(colorScheme: scheme);
  }

  void attachFrameMetrics() {
    if (_timingsAttached) return;
    _timingsAttached = true;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  void detachFrameMetrics() {
    if (!_timingsAttached) return;
    _timingsAttached = false;
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
  }

  void _onTimings(List<ui.FrameTiming> timings) {
    if (_glassMode != LiquidGlassMode.ultra) return;
    final wasDowngraded = _frameGate.isDowngraded;
    final verdict = _frameGate.onFrameTimings(timings);
    if (!wasDowngraded && _frameGate.isDowngraded) {
      notifyListeners();
    } else if (!_preferStandardFromGate && verdict?.downgraded == true) {
      _preferStandardFromGate = true;
      notifyListeners();
    }
  }

  void resetFrameGate() {
    _frameGate.reset();
    _preferStandardFromGate = false;
    notifyListeners();
  }

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    _prefs?.setString(_kThemeMode, mode.name);
    notifyListeners();
  }

  void toggleLightDark(Brightness currentBrightness) {
    setThemeMode(
      currentBrightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark,
    );
  }

  void setPureBlack(bool value) {
    if (_pureBlack == value) return;
    _pureBlack = value;
    _prefs?.setBool(_kPureBlack, value);
    notifyListeners();
  }

  void setColorStyle(ColorStyle style) {
    if (_colorStyle == style) return;
    _colorStyle = style;
    _prefs?.setString(_kColorStyle, style.name);
    notifyListeners();
  }

  void setAccentId(String id) {
    if (_accentId == id) return;
    _accentId = id;
    _prefs?.setString(_kAccentId, id);
    notifyListeners();
  }

  void setAuroraId(String id) {
    if (_auroraId == id) return;
    _auroraId = id;
    _prefs?.setString(_kAuroraId, id);
    notifyListeners();
  }

  void setGlassMode(LiquidGlassMode mode) {
    if (_glassMode == mode) return;
    _glassMode = mode;
    if (mode == LiquidGlassMode.ultra) {
      _frameGate.reset();
      _preferStandardFromGate = false;
    }
    _prefs?.setString(_kGlassMode, mode.name);
    notifyListeners();
  }

  void _load() {
    final p = _prefs;
    if (p == null) return;
    final modeName = p.getString(_kThemeMode);
    if (modeName != null) {
      _themeMode = ThemeMode.values.firstWhere(
        (m) => m.name == modeName,
        orElse: () => ThemeMode.system,
      );
    }
    _pureBlack = p.getBool(_kPureBlack) ?? false;
    final styleName = p.getString(_kColorStyle);
    if (styleName != null) {
      _colorStyle = ColorStyle.values.firstWhere(
        (s) => s.name == styleName,
        orElse: () => ColorStyle.vivid,
      );
    }
    _accentId = p.getString(_kAccentId) ?? 'glacier';
    _auroraId = p.getString(_kAuroraId) ?? 'glacier';
    final glassName = p.getString(_kGlassMode);
    if (glassName != null) {
      _glassMode = LiquidGlassMode.values.firstWhere(
        (g) => g.name == glassName,
        orElse: () => LiquidGlassMode.ultra,
      );
    }
  }

  @override
  void dispose() {
    detachFrameMetrics();
    super.dispose();
  }
}
