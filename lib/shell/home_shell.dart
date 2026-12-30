import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../core/glass/theme_controller.dart';
import '../core/icons/app_glyphs.dart';
import '../core/models/schedule_models.dart';
import '../core/native/android_bridge.dart';
import '../core/state/schedule_controller.dart';
import '../core/update/ota_controller.dart';
import '../views/settings_view.dart';
import '../views/timetable_view.dart';
import '../views/today_view.dart';
import '../views/widgets_notify_view.dart';
import '../widgets/common_widgets.dart';
import '../widgets/course_sheets.dart';
import '../widgets/update_sheet.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.scheduleController,
    required this.themeController,
    required this.otaController,
  });

  final ScheduleController scheduleController;
  final ThemeController themeController;
  final OtaController otaController;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _tabIndex = 0;
  late int _viewWeek;
  bool _timetableGridMode = true;

  static const List<NavigationDockDestination> _destinations = [
    NavigationDockDestination(glyph: AppGlyphs.timetable, label: '课表'),
    NavigationDockDestination(glyph: AppGlyphs.today, label: '今日'),
    NavigationDockDestination(glyph: AppGlyphs.widgetsNotify, label: '组件提醒'),
    NavigationDockDestination(glyph: AppGlyphs.settings, label: '外观'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final cur = widget.scheduleController.currentWeek;
    _viewWeek = cur > 0 ? cur : 1;
    widget.scheduleController.setAccentColor(
      widget.themeController.seedColor.toARGB32(),
      sync: false,
    );
    widget.themeController.addListener(_onThemeChanged);
    widget.scheduleController.onBanner = _showBanner;
    widget.scheduleController.setLaunchActionHandler(_handleLaunchAction);
    widget.scheduleController.start();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final initial = await widget.scheduleController.getInitialLaunchAction();
      if (initial != null && mounted) {
        _handleLaunchAction(initial);
      }
    });
  }

  void _onThemeChanged() {
    widget.scheduleController.setAccentColor(
      widget.themeController.seedColor.toARGB32(),
    );
  }

  void _handleLaunchAction(NativeLaunchAction action) {
    if (!mounted) return;
    final ctrl = widget.scheduleController;
    if (action.importText != null && action.importText!.trim().isNotEmpty) {
      showImportExportSheet(
        context,
        controller: ctrl,
        initialTab: 'import',
        initialImportText: action.importText!,
      );
      return;
    }
    if (action.openTab != null) {
      final targetTab = action.openTab!.clamp(0, _destinations.length - 1);
      if (_tabIndex != targetTab) {
        setState(() => _tabIndex = targetTab);
      }
    }
    if (action.courseId != null && action.courseId! > 0) {
      CourseItem? found;
      for (final c in ctrl.activeTimetable.items) {
        if (c.id == action.courseId) {
          found = c;
          break;
        }
      }
      if (found != null) {
        final cur = ctrl.currentWeek;
        showCourseDetailSheet(
          context,
          controller: ctrl,
          item: found,
          viewingWeek: cur > 0 ? cur : 1,
        );
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.scheduleController.onAppResumed();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.themeController.removeListener(_onThemeChanged);
    widget.scheduleController.setLaunchActionHandler(null);
    if (widget.scheduleController.onBanner == _showBanner) {
      widget.scheduleController.onBanner = null;
    }
    super.dispose();
  }

  void _showBanner(String msg, BannerLevel level) {
    if (!mounted) return;
    BannerHost.maybeOf(context)?.show(msg, level: level);
  }

  void _switchTab(int index) {
    if (_tabIndex == index) return;
    HapticFeedback.selectionClick();
    setState(() => _tabIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.scheduleController;
    final theme = widget.themeController;
    final dockInset = NavigationDock.insetOf(context);

    return ListenableBuilder(
      listenable: Listenable.merge([ctrl, theme, widget.otaController]),
      builder: (context, _) {
        final cs = context.colorScheme;
        final isDark = cs.brightness == Brightness.dark;
        final glassOn = LiquidGlassScope.of(context);
        final timetable = ctrl.activeTimetable;
        final safeWeek = _viewWeek.clamp(1, timetable.maxWeek);

        return PrismScaffold(
          bar: _OpenWakeUpTopBar(
            tabIndex: _tabIndex,
            controller: ctrl,
            theme: theme,
            isDark: isDark,
            glassOn: glassOn,
            viewWeek: safeWeek,
            gridMode: _timetableGridMode,
            onToggleGridMode: () {
              HapticFeedback.selectionClick();
              setState(() => _timetableGridMode = !_timetableGridMode);
            },
            onReturnCurrentWeek: () {
              final cur = ctrl.currentWeek;
              if (cur > 0) {
                HapticFeedback.selectionClick();
                setState(() => _viewWeek = cur.clamp(1, timetable.maxWeek));
              }
            },
            onOpenTimetables: () =>
                showTimetableManagerSheet(context, controller: ctrl),
            onOpenWeekPicker: () => showWeekPickerSheet(
              context,
              timetable: timetable,
              selectedWeek: safeWeek,
              currentWeek: ctrl.currentWeek,
              onSelectWeek: (w) => setState(() => _viewWeek = w),
            ),
            onAddCourse: () => showCourseEditorSheet(context, controller: ctrl),
            hasUpdate: widget.otaController.hasUpdate,
            onOpenAbout: () => showAboutSheet(
              context,
              ota: widget.otaController,
              onNotify: (msg, level) => ctrl.notify(msg, level: level),
            ),
          ),
          footInset: dockInset,
          foot: NavigationDock(
            destinations: _destinations,
            selectedIndex: _tabIndex,
            onSelected: _switchTab,
          ),
          body: Stack(
            fit: StackFit.expand,
            children: [
              AmbientAuroraBackdrop(
                lightOrbs: theme.auroraPreset.lightOrbs,
                darkOrbs: theme.auroraPreset.darkOrbs,
              ),
              _AnimatedTabDeck(
                index: _tabIndex,
                children: [
                  TimetableView(
                    controller: ctrl,
                    viewWeek: safeWeek,
                    gridMode: _timetableGridMode,
                    onWeekChanged: (w) => setState(() => _viewWeek = w),
                  ),
                  TodayView(
                    controller: ctrl,
                    onOpenTimetable: () => _switchTab(0),
                  ),
                  WidgetsNotifyView(controller: ctrl),
                  SettingsView(controller: ctrl, theme: theme),
                ],
              ),
              // Soft bottom veil under NavigationDock
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: dockInset + 24,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          SurfaceLevel.page.colorOf(cs).withValues(alpha: 0),
                          SurfaceLevel.page
                              .colorOf(cs)
                              .withValues(alpha: isDark ? 0.78 : 0.70),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AnimatedTabDeck extends StatelessWidget {
  const _AnimatedTabDeck({required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < children.length; i++)
          IgnorePointer(
            ignoring: i != index,
            child: AnimatedOpacity(
              opacity: i == index ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              child: AnimatedScale(
                scale: i == index ? 1.0 : 0.982,
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                child: TickerMode(
                  enabled: i == index,
                  child: children[i],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Contextual top bar:
/// - Tab 0 (Timetable): Week selector on the left (opens week picker + instant
///   return-to-current-week pill when browsing another week), grid/list,
///   multi-timetable, and add-course actions on the right.
/// - Tab 1 (Today): Date + weekday on the left, add-course action on the right.
/// - Tab 2 (Widgets/Reminders): Title on the left, native sync on the right.
/// - Tab 3 (Appearance): Title on the left, light/dark toggle on the right.
class _OpenWakeUpTopBar extends StatelessWidget implements PreferredSizeWidget {
  const _OpenWakeUpTopBar({
    required this.tabIndex,
    required this.controller,
    required this.theme,
    required this.isDark,
    required this.glassOn,
    required this.viewWeek,
    required this.gridMode,
    required this.onToggleGridMode,
    required this.onReturnCurrentWeek,
    required this.onOpenTimetables,
    required this.onOpenWeekPicker,
    required this.onAddCourse,
    required this.hasUpdate,
    required this.onOpenAbout,
  });

  final int tabIndex;
  final ScheduleController controller;
  final ThemeController theme;
  final bool isDark;
  final bool glassOn;
  final int viewWeek;
  final bool gridMode;
  final VoidCallback onToggleGridMode;
  final VoidCallback onReturnCurrentWeek;
  final VoidCallback onOpenTimetables;
  final VoidCallback onOpenWeekPicker;
  final VoidCallback onAddCourse;
  final bool hasUpdate;
  final VoidCallback onOpenAbout;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final topPad = MediaQuery.paddingOf(context).top;
    final pageBg = SurfaceLevel.page.colorOf(cs);
    final curWeek = controller.currentWeek;
    final now = controller.now;
    final isCurrentWeek = curWeek > 0 && curWeek == viewWeek;
    final showBackToCurrent = tabIndex == 0 && curWeek > 0 && !isCurrentWeek;

    final Widget leftBrand = switch (tabIndex) {
      0 => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ElasticPress(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                onOpenWeekPicker();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isCurrentWeek) ...[
                      PulsingDot(color: cs.primary, active: true, size: 6),
                      const SizedBox(width: 7),
                    ],
                    AnimatedCounterText(
                      text: '第 $viewWeek 周',
                      style: AppTextStyle.title3
                          .of(context, emphasized: true)
                          .copyWith(
                            color: cs.onSurface,
                            height: 1.12,
                            letterSpacing: -0.3,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                    const SizedBox(width: 4),
                    GlyphIcon(
                      Glyphs.chevronDown,
                      size: 14,
                      color: cs.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (showBackToCurrent) ...[
            const SizedBox(width: 8),
            SmallActionButton(
              label: '回本周',
              primary: true,
              onPressed: onReturnCurrentWeek,
            ),
          ],
        ],
      ),
      1 => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            '${now.month}月${now.day}日',
            style: AppTextStyle.title3
                .of(context, emphasized: true)
                .copyWith(
                  color: cs.onSurface,
                  height: 1.12,
                  letterSpacing: -0.3,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
          const SizedBox(width: 8),
          Text(
            '周${kWeekdayShort[now.weekday - 1]}',
            style: AppTextStyle.subheadline
                .of(context, emphasized: true)
                .copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ),
      2 => Text(
        '组件与提醒',
        style: AppTextStyle.title3
            .of(context, emphasized: true)
            .copyWith(
              color: cs.onSurface,
              height: 1.12,
              letterSpacing: -0.3,
            ),
      ),
      _ => Text(
        '外观',
        style: AppTextStyle.title3
            .of(context, emphasized: true)
            .copyWith(
              color: cs.onSurface,
              height: 1.12,
              letterSpacing: -0.3,
            ),
      ),
    };

    final List<Widget> actionButtons = switch (tabIndex) {
      0 => [
        IconButton(
          tooltip: gridMode ? '列表视图' : '课表视图',
          onPressed: onToggleGridMode,
          icon: GlyphIcon(
            gridMode ? AppGlyphs.list : AppGlyphs.grid,
            size: 18,
            color: cs.onSurface,
          ),
        ),
        IconButton(
          tooltip: '切换课表',
          onPressed: () {
            HapticFeedback.selectionClick();
            onOpenTimetables();
          },
          icon: GlyphIcon(
            AppGlyphs.layers,
            size: 18,
            color: cs.onSurface,
          ),
        ),
        IconButton(
          tooltip: '添加课程',
          onPressed: () {
            HapticFeedback.lightImpact();
            onAddCourse();
          },
          icon: GlyphIcon(
            AppGlyphs.plus,
            size: 19,
            color: cs.onSurface,
          ),
        ),
      ],
      1 => [
        IconButton(
          tooltip: '添加课程',
          onPressed: () {
            HapticFeedback.lightImpact();
            onAddCourse();
          },
          icon: GlyphIcon(
            AppGlyphs.plus,
            size: 19,
            color: cs.onSurface,
          ),
        ),
      ],
      2 => [
        IconButton(
          tooltip: '同步组件与提醒',
          onPressed: () {
            HapticFeedback.selectionClick();
            controller.syncNative(showToast: true);
          },
          icon: GlyphIcon(
            AppGlyphs.refresh,
            size: 18,
            color: cs.onSurface,
          ),
        ),
      ],
      _ => [
        IconButton(
          tooltip: '关于',
          onPressed: () {
            HapticFeedback.selectionClick();
            onOpenAbout();
          },
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              GlyphIcon(
                AppGlyphs.info,
                size: 18,
                color: cs.onSurface,
              ),
              if (hasUpdate)
                Positioned(
                  right: -2,
                  top: -2,
                  child: PulsingDot(color: cs.primary, active: true, size: 6),
                ),
            ],
          ),
        ),
        IconButton(
          tooltip: isDark ? '浅色模式' : '深色模式',
          onPressed: () {
            HapticFeedback.selectionClick();
            theme.toggleLightDark(cs.brightness);
          },
          icon: GlyphIcon(
            isDark ? AppGlyphs.sun : AppGlyphs.moon,
            size: 18,
            color: cs.onSurface,
          ),
        ),
      ],
    };

    final rightControls = GooSurface(
      glass: glassOn ? LiquidGlassStyle.regular(cs) : null,
      color: SurfaceLevel.floatingOf(cs).colorOf(cs),
      shadows: menuShadows(cs, 0.45),
      child: TonalButtonGroup(
        size: TonalButtonSize.bar,
        children: actionButtons,
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            pageBg.withValues(
              alpha: tabIndex == 0
                  ? (isDark ? 0.68 : 0.72)
                  : (isDark ? 0.88 : 0.86),
            ),
            pageBg.withValues(alpha: 0.0),
          ],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(18, topPad + 8, 16, 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: leftBrand),
            const SizedBox(width: 10),
            rightControls,
          ],
        ),
      ),
    );
  }
}
