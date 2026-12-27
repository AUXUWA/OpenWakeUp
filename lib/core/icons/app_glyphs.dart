import 'package:prism_ui/icons/icons.dart';

/// Bespoke geometric vector glyph catalog crafted for OpenWakeUp.
///
/// Every dock icon is intentionally designed to look crisp in BOTH outlined
/// (`fill = 0`) and solid-morphed (`fill = 1`) states inside `NavigationDock`'s
/// optical liquid-glass lens.
abstract final class AppGlyphs {
  // ---- Navigation Dock (4 signature tabs) ----

  /// Crisp bento timetable grid (clean asymmetric 2x2 rounded cells — reads
  /// unmistakably as a timetable/schedule in both outline & filled states).
  static const timetable = Glyph([
    GlyphBox(3.6, 3.6, 10.6, 13.0, 2.4),
    GlyphBox(13.4, 3.6, 20.4, 9.6, 2.4),
    GlyphBox(3.6, 15.6, 10.6, 20.4, 2.2),
    GlyphBox(13.4, 12.2, 20.4, 20.4, 2.4),
  ]);

  /// Sculptural dial / compass clock for Today live dashboard.
  static const today = Glyph([
    GlyphCircle(12, 12, 8.6),
    GlyphPath('M12 7.4V12.2L15.6 14.4', role: GlyphRole.detail),
  ]);

  /// Expressive bell with sound arc for Widgets & Reminders hub.
  static const widgetsNotify = Glyph([
    GlyphPath(
      'M12 3.8A5.4 5.4 0 0 0 6.6 9.2V13.0L4.8 15.8A1 1 0 0 0 5.6 17.3H18.4A1 1 0 0 0 19.2 15.8L17.4 13.0V9.2A5.4 5.4 0 0 0 12 3.8Z',
    ),
    GlyphPath('M9.4 19.8A2.8 2.8 0 0 0 14.6 19.8', role: GlyphRole.line),
    GlyphPath('M18.6 5.4A7.6 7.6 0 0 1 20.6 9.2', role: GlyphRole.line),
  ]);

  /// Prism crystal / studio sliders for Appearance & Preferences.
  static const settings = Glyph([
    GlyphPath(
      'M12 3.0L19.6 8.2L16.8 18.8H7.2L4.4 8.2Z',
    ),
    GlyphPath('M12 3.0V18.8M4.4 8.2L12 11.4L19.6 8.2', role: GlyphRole.detail),
  ]);

  // ---- Course & Feature Icons ----
  static const calendar = Glyph([
    GlyphBox(3.6, 5.2, 20.4, 20.4, 3.2),
    GlyphPath('M8.2 2.8V5.8M15.8 2.8V5.8M3.8 10H20.2', role: GlyphRole.line),
    GlyphPath('M8 14.5H16', role: GlyphRole.detail),
  ]);

  static const book = Glyph([
    GlyphPath(
      'M4 5.5C6.5 4.2 9.5 4.2 12 6C14.5 4.2 17.5 4.2 20 5.5V19C17.5 17.7 14.5 17.7 12 19.4C9.5 17.7 6.5 17.7 4 19Z',
    ),
    GlyphPath('M12 6V19.2', role: GlyphRole.detail),
  ]);

  static const location = Glyph([
    GlyphPath(
      'M12 20.6C12 20.6 18 14.8 18 10A6 6 0 1 0 6 10C6 14.8 12 20.6 12 20.6Z',
    ),
    GlyphCircle(12, 10, 2.2, role: GlyphRole.detail),
  ]);

  static const teacher = Glyph([
    GlyphCircle(12, 8.2, 3.5),
    GlyphPath(
      'M5.2 19.5C5.6 16.0 8.4 14.2 12 14.2C15.6 14.2 18.4 16.0 18.8 19.5',
      role: GlyphRole.line,
    ),
  ]);

  static const clock = Glyph([
    GlyphCircle(12, 12, 8.4),
    GlyphPath('M12 7.2V12L15.4 14', role: GlyphRole.line),
  ]);

  static const bell = Glyph([
    GlyphPath(
      'M12 3.8A5.6 5.6 0 0 0 6.4 9.4V13.4L4.7 16.0A0.9 0.9 0 0 0 5.5 17.4H18.5A0.9 0.9 0 0 0 19.3 16.0L17.6 13.4V9.4A5.6 5.6 0 0 0 12 3.8Z',
    ),
    GlyphPath('M9.6 19.8A2.6 2.6 0 0 0 14.4 19.8', role: GlyphRole.line),
  ]);

  static const widgetGrid = Glyph([
    GlyphBox(3.6, 3.6, 11.0, 12.6, 2.4),
    GlyphBox(13.4, 3.6, 20.4, 9.6, 2.4),
    GlyphBox(3.6, 15.0, 11.0, 20.4, 2.4),
    GlyphBox(13.4, 12.0, 20.4, 20.4, 2.4),
  ]);

  static const layers = Glyph([
    GlyphPolyline([
      GlyphVertex(12, 4.2, 0.8),
      GlyphVertex(20.2, 8.6, 0.8),
      GlyphVertex(12, 13.0, 0.8),
      GlyphVertex(3.8, 8.6, 0.8),
    ], closed: true),
    GlyphPath('M4.2 13.2L12 17.4L19.8 13.2', role: GlyphRole.line),
    GlyphPath('M4.2 17.0L12 21.0L19.8 17.0', role: GlyphRole.line),
  ]);

  static const sparkle = Glyph([
    GlyphPath(
      'M12 3.0L14.3 9.2L20.6 11.5L14.3 13.8L12 20.2L9.7 13.8L3.4 11.5L9.7 9.2Z',
    ),
    GlyphCircle(18.6, 5.4, 1.3, role: GlyphRole.detail, solid: true),
  ]);

  static const palette = Glyph([
    GlyphCircle(12, 12, 8.6),
    GlyphCircle(9.0, 9.4, 1.25, role: GlyphRole.detail, solid: true),
    GlyphCircle(14.8, 9.2, 1.25, role: GlyphRole.detail, solid: true),
    GlyphCircle(8.8, 14.5, 1.25, role: GlyphRole.detail, solid: true),
  ]);

  static const sun = Glyph([
    GlyphCircle(12, 12, 4.2),
    GlyphPath(
      'M12 2.8V5.2M12 18.8V21.2M2.8 12H5.2M18.8 12H21.2M5.5 5.5L7.2 7.2M16.8 16.8L18.5 18.5M18.5 5.5L16.8 7.2M7.2 16.8L5.5 18.5',
      role: GlyphRole.line,
    ),
  ]);

  static const moon = Glyph([
    GlyphPath(
      'M19.6 14.4A7.6 7.6 0 0 1 9.6 4.4A7.6 7.6 0 1 0 19.6 14.4Z',
    ),
  ]);

  static const plus = Glyph([
    GlyphPath('M12 5V19M5 12H19', role: GlyphRole.line),
  ]);

  static const edit = Glyph([
    GlyphPath('M4.5 19.5L8.2 18.6L18.8 8L16 5.2L5.4 15.8Z'),
  ]);

  static const trash = Glyph([
    GlyphPath('M4.5 7H19.5M9.5 7V4.8H14.5V7', role: GlyphRole.line),
    GlyphPath('M6.8 7L7.6 19.6H16.4L17.2 7', role: GlyphRole.line),
  ]);

  static const importDoc = Glyph([
    GlyphPath('M12 4V14.5', role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(8.2, 10.8),
      GlyphVertex(12, 14.8, 0.4),
      GlyphVertex(15.8, 10.8),
    ], role: GlyphRole.line),
    GlyphPath(
      'M4.5 15.5V18.5A1.5 1.5 0 0 0 6 20H18A1.5 1.5 0 0 0 19.5 18.5V15.5',
      role: GlyphRole.line,
    ),
  ]);

  static const exportDoc = Glyph([
    GlyphPath('M12 14.8V4.2', role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(8.2, 8.0),
      GlyphVertex(12, 4.0, 0.4),
      GlyphVertex(15.8, 8.0),
    ], role: GlyphRole.line),
    GlyphPath(
      'M4.5 15.5V18.5A1.5 1.5 0 0 0 6 20H18A1.5 1.5 0 0 0 19.5 18.5V15.5',
      role: GlyphRole.line,
    ),
  ]);

  static const refresh = Glyph([
    GlyphPath('M19.5 12A7.5 7.5 0 1 1 17.2 6.6', role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(14.5, 6.8),
      GlyphVertex(18.2, 6.8),
      GlyphVertex(18.2, 3.2),
    ], role: GlyphRole.line),
  ]);

  static const grid = Glyph([
    GlyphBox(4, 4, 10.5, 10.5, 2.2),
    GlyphBox(13.5, 4, 20, 10.5, 2.2),
    GlyphBox(4, 13.5, 10.5, 20, 2.2),
    GlyphBox(13.5, 13.5, 20, 20, 2.2),
  ]);

  static const list = Glyph([
    GlyphPath('M9 6.5H20M9 12H20M9 17.5H20', role: GlyphRole.line),
    GlyphCircle(5, 6.5, 1.3, role: GlyphRole.detail, solid: true),
    GlyphCircle(5, 12, 1.3, role: GlyphRole.detail, solid: true),
    GlyphCircle(5, 17.5, 1.3, role: GlyphRole.detail, solid: true),
  ]);

  static const repeat = Glyph([
    GlyphPath('M4.5 10.5A6.5 6.5 0 0 1 16.2 6.8L19.2 9.5', role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(15.8, 9.5),
      GlyphVertex(19.4, 9.5),
      GlyphVertex(19.4, 5.8),
    ], role: GlyphRole.line),
    GlyphPath('M19.5 13.5A6.5 6.5 0 0 1 7.8 17.2L4.8 14.5', role: GlyphRole.line),
    GlyphPolyline([
      GlyphVertex(8.2, 14.5),
      GlyphVertex(4.6, 14.5),
      GlyphVertex(4.6, 18.2),
    ], role: GlyphRole.line),
  ]);

  static const note = Glyph([
    GlyphBox(4.5, 3.8, 19.5, 20.2, 2.6),
    GlyphPath('M8 9H16M8 13H16M8 17H12.5', role: GlyphRole.line),
  ]);

  static const send = Glyph([
    GlyphPolyline([
      GlyphVertex(4, 11.5, 0.8),
      GlyphVertex(20, 4.5, 0.8),
      GlyphVertex(13.5, 20, 0.8),
      GlyphVertex(11.2, 13.2, 0.4),
    ], closed: true),
  ]);

  static const sliders = Glyph([
    GlyphPath('M4 7H20M4 17H20', role: GlyphRole.line),
    GlyphCircle(9, 7, 2.6),
    GlyphCircle(15, 17, 2.6),
  ]);

  /// Studio header icon for Home Widgets (matched weight with `studioGlass`).
  static const studioWidgets = Glyph([
    GlyphBox(3.6, 4.0, 20.4, 20.0, 3.4),
    GlyphPath('M3.8 10.6H20.2M12.0 10.6V19.8', role: GlyphRole.detail),
  ]);

  /// Studio header icon for Optical Liquid Glass (matched weight with `studioWidgets`).
  static const studioGlass = Glyph([
    GlyphBox(3.6, 4.0, 20.4, 20.0, 3.4),
    GlyphPath('M7.8 14.2L14.2 7.8M11.6 16.2L16.2 11.6', role: GlyphRole.detail),
  ]);

  /// Geometric info icon matching `sun`/`moon` stroke weight in the TopBar.
  static const info = Glyph([
    GlyphCircle(12, 12, 8.6),
    GlyphCircle(12, 8.2, 1.05, role: GlyphRole.detail, solid: true),
    GlyphPath('M12 11.2V16.2', role: GlyphRole.line),
  ]);
}
