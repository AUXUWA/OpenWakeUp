import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../core/icons/app_glyphs.dart';
import '../core/models/schedule_models.dart';
import '../core/state/schedule_controller.dart';
import '../widgets/common_widgets.dart';
import '../widgets/course_sheets.dart';
import '../widgets/live_course_island.dart';

/// Resolved non-overlapping display cluster on the timetable grid.
/// When multiple courses overlap in the same day/period range (either active
/// conflicts or stacked non-current-week courses), they fold cleanly into one
/// tile with a `+N` badge instead of painting garbled text on top of each other.
class GridCourseCluster {
  const GridCourseCluster({
    required this.primary,
    required this.allItems,
    required this.isActiveWeek,
  });

  final CourseItem primary;
  final List<CourseItem> allItems;
  final bool isActiveWeek;

  int get extraCount => allItems.length - 1;
}

/// Groups overlapping courses into non-colliding display clusters.
List<GridCourseCluster> resolveGridCourseClusters({
  required List<CourseItem> items,
  required int week,
  required int dayCount,
  required int displayNodes,
  required bool showNonCurrentWeek,
}) {
  bool inBounds(CourseItem c) =>
      c.day >= 1 &&
      c.day <= dayCount &&
      c.startNode >= 1 &&
      c.startNode <= displayNodes;

  bool overlaps(CourseItem a, CourseItem b) =>
      a.day == b.day && a.startNode <= b.endNode && b.startNode <= a.endNode;

  int weekDistance(CourseItem c) {
    if (week < c.startWeek) return c.startWeek - week;
    if (week > c.endWeek) return week - c.endWeek;
    return 1; // inside range but wrong odd/even parity
  }

  List<List<CourseItem>> clusterSameDay(List<CourseItem> source) {
    final sorted = List<CourseItem>.from(source)
      ..sort((a, b) {
        final dc = a.day.compareTo(b.day);
        if (dc != 0) return dc;
        final sc = a.startNode.compareTo(b.startNode);
        if (sc != 0) return sc;
        return b.step.compareTo(a.step);
      });
    final clusters = <List<CourseItem>>[];
    for (final c in sorted) {
      List<CourseItem>? target;
      for (final group in clusters) {
        if (group.any((g) => overlaps(g, c))) {
          target = group;
          break;
        }
      }
      if (target != null) {
        target.add(c);
      } else {
        clusters.add([c]);
      }
    }
    return clusters;
  }

  final bounded = items.where(inBounds).toList();
  final activeList = bounded
      .where((c) => isCourseActiveInWeek(c, week))
      .toList();

  final result = <GridCourseCluster>[];

  // 1. Cluster active courses (true schedule conflicts fold cleanly)
  for (final group in clusterSameDay(activeList)) {
    result.add(
      GridCourseCluster(
        primary: group.first,
        allItems: group,
        isActiveWeek: true,
      ),
    );
  }

  // 2. Cluster non-current-week courses that do NOT collide with active slots
  if (showNonCurrentWeek) {
    final inactiveList = bounded
        .where((c) => !isCourseActiveInWeek(c, week))
        .where((ghost) => !activeList.any((act) => overlaps(act, ghost)))
        .toList();

    for (final group in clusterSameDay(inactiveList)) {
      // Pick the nearest upcoming/closest-week course as representative
      group.sort((a, b) {
        final aFuture = a.startWeek >= week ? 0 : 1;
        final bFuture = b.startWeek >= week ? 0 : 1;
        if (aFuture != bFuture) return aFuture.compareTo(bFuture);
        final dist = weekDistance(a).compareTo(weekDistance(b));
        if (dist != 0) return dist;
        return a.startWeek.compareTo(b.startWeek);
      });
      result.add(
        GridCourseCluster(
          primary: group.first,
          allItems: group,
          isActiveWeek: false,
        ),
      );
    }
  }

  return result;
}

class TimetableView extends StatefulWidget {
  const TimetableView({
    super.key,
    required this.controller,
    required this.viewWeek,
    required this.gridMode,
    required this.onWeekChanged,
  });

  final ScheduleController controller;
  final int viewWeek;
  final bool gridMode;
  final ValueChanged<int> onWeekChanged;

  @override
  State<TimetableView> createState() => _TimetableViewState();
}

class _TimetableViewState extends State<TimetableView> {
  late PageController _pageController;
  int _selectedDayFilter = 0;

  // Two-finger pinch-to-zoom state
  double? _pinchBaseHeight;
  double? _pinchLiveHeight;
  int _lastHapticStep = -1;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(
      initialPage: (widget.viewWeek - 1).clamp(0, kMaxWeeks - 1),
    );
  }

  @override
  void didUpdateWidget(covariant TimetableView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final targetPage = (widget.viewWeek - 1)
        .clamp(0, widget.controller.activeTimetable.maxWeek - 1);
    if (_pageController.hasClients) {
      final currentPage = _pageController.page?.round() ?? targetPage;
      if (currentPage != targetPage) {
        _pageController.animateToPage(
          targetPage,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onScaleStart(ScaleStartDetails details) {
    if (details.pointerCount < 2) return;
    _pinchBaseHeight = widget.controller.activeTimetable.slotHeight;
    _pinchLiveHeight = _pinchBaseHeight;
    _lastHapticStep = (_pinchBaseHeight! / 4).round();
    setState(() {});
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (_pinchBaseHeight == null || details.pointerCount < 2) return;
    final next = (_pinchBaseHeight! * details.verticalScale).clamp(44.0, 74.0);
    final step = (next / 4).round();
    if (step != _lastHapticStep) {
      _lastHapticStep = step;
      HapticFeedback.selectionClick();
    }
    setState(() => _pinchLiveHeight = next);
  }

  void _onScaleEnd(ScaleEndDetails details) {
    final finalH = _pinchLiveHeight;
    if (finalH == null) return;
    widget.controller.updateActiveTimetable(
      (t) => t.copyWith(slotHeight: finalH),
    );
    setState(() {
      _pinchBaseHeight = null;
      _pinchLiveHeight = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final timetable = ctrl.activeTimetable;
    final curWeek = ctrl.currentWeek;
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomInset = BottomInsetScope.of(context);
    final effectiveSlotHeight = _pinchLiveHeight ?? timetable.slotHeight;
    final gridMode = widget.gridMode;

    return Stack(
      children: [
        Column(
          children: [
            // Dynamic Island Live Course Capsule (collapses to 0 when idle)
            Padding(
              padding: EdgeInsets.fromLTRB(12, topPad + 4, 12, 2),
              child: LiveCourseIsland(controller: ctrl),
            ),
            // Parallax Horizontal Week Pager + Pinch-to-Zoom Gesture
            Expanded(
              child: GestureDetector(
                onScaleStart: gridMode ? _onScaleStart : null,
                onScaleUpdate: gridMode ? _onScaleUpdate : null,
                onScaleEnd: gridMode ? _onScaleEnd : null,
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: timetable.maxWeek,
                  onPageChanged: (index) {
                    HapticFeedback.selectionClick();
                    widget.onWeekChanged(index + 1);
                  },
                  itemBuilder: (context, index) {
                    final week = index + 1;
                    return AnimatedBuilder(
                      animation: _pageController,
                      builder: (context, child) {
                        var delta = 0.0;
                        if (_pageController.hasClients &&
                            _pageController.position.haveDimensions) {
                          delta = ((_pageController.page ?? index.toDouble()) -
                                  index)
                              .clamp(-1.0, 1.0);
                        }
                        final absDelta = delta.abs();
                        final scale = 1.0 - 0.045 * absDelta;
                        final opacity = (1.0 - 0.28 * absDelta).clamp(0.65, 1.0);
                        return Opacity(
                          opacity: opacity,
                          child: Transform.translate(
                            offset: Offset(-delta * 16.0, 0),
                            child: Transform.scale(scale: scale, child: child),
                          ),
                        );
                      },
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          10,
                          2,
                          10,
                          bottomInset + 22,
                        ),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 280),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          child: gridMode
                              ? _WeekGridCard(
                                  key: ValueKey('grid_$week'),
                                  controller: ctrl,
                                  timetable: timetable,
                                  week: week,
                                  currentWeek: curWeek,
                                  slotHeight: effectiveSlotHeight,
                                )
                              : _WeekListView(
                                  key: ValueKey('list_$week'),
                                  controller: ctrl,
                                  timetable: timetable,
                                  week: week,
                                  selectedDay: _selectedDayFilter,
                                  onSelectDay: (d) =>
                                      setState(() => _selectedDayFilter = d),
                                ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
        // Live Pinch-to-Zoom Glass HUD Pill
        if (_pinchLiveHeight != null)
          Positioned(
            top: topPad + 76,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: LiquidGlass(
                  style: LiquidGlassStyle.lens(context.colorScheme),
                  borderRadius: AppRadius.full,
                  shadows: menuShadows(context.colorScheme, 0.55),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    child: Text(
                      '${_pinchLiveHeight!.round()} dp',
                      style: AppTextStyle.caption1
                          .of(context, emphasized: true)
                          .copyWith(
                            color: context.colorScheme.onSurface,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _WeekGridCard extends StatelessWidget {
  const _WeekGridCard({
    super.key,
    required this.controller,
    required this.timetable,
    required this.week,
    required this.currentWeek,
    required this.slotHeight,
  });

  final ScheduleController controller;
  final Timetable timetable;
  final int week;
  final int currentWeek;
  final double slotHeight;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final dark = cs.brightness == Brightness.dark;
    const double axisWidth = 36.0;

    final activeItems = timetable.items
        .where((it) => isCourseActiveInWeek(it, week))
        .toList();

    final showWeekend =
        timetable.showWeekend || activeItems.any((it) => it.day > 5);
    final dayCount = showWeekend ? 7 : 5;
    final displayNodes = timetable.nodeCount.clamp(6, kMaxNodes);
    final nodes = List<ScheduleNode>.generate(displayNodes, (i) {
      if (i < timetable.nodes.length) return timetable.nodes[i];
      return kDefaultNodes[i];
    });

    final weekMonday = weekMondayFor(timetable, week);
    final now = controller.now;
    final todayWeekday = now.weekday;
    final nowMin = now.hour * 60 + now.minute;
    final highlightToday = currentWeek > 0 && week == currentWeek;

    final hairLineColor = cs.onSurface.withValues(alpha: dark ? 0.075 : 0.055);
    final breakLineColor = cs.primary.withValues(alpha: dark ? 0.25 : 0.18);
    final breakBandColor = cs.primary.withValues(alpha: dark ? 0.05 : 0.03);
    final totalHeight = displayNodes * slotHeight;

    final double? currentTimeY = highlightToday
        ? _computeCurrentTimeY(now, nodes, slotHeight)
        : null;

    final clusters = resolveGridCourseClusters(
      items: timetable.items,
      week: week,
      dayCount: dayCount,
      displayNodes: displayNodes,
      showNonCurrentWeek: timetable.showNonCurrentWeek,
    );

    return SectionCard(
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
      radius: 18,
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: axisWidth,
                child: Text(
                  weekMonday != null ? '${weekMonday.month}月' : '节',
                  textAlign: TextAlign.center,
                  style: AppTextStyle.caption2
                      .of(context, emphasized: true)
                      .copyWith(
                        color: cs.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ),
              Expanded(
                child: Row(
                  children: [
                    for (var d = 0; d < dayCount; d++)
                      Expanded(
                        child: Builder(
                          builder: (context) {
                            final dayNum = d + 1;
                            final isToday =
                                highlightToday && dayNum == todayWeekday;
                            final colDate = weekMonday?.add(Duration(days: d));
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              margin: const EdgeInsets.symmetric(
                                horizontal: 2.5,
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              decoration: ShapeDecoration(
                                gradient: isToday
                                    ? LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          cs.primary,
                                          Color.lerp(
                                            cs.primary,
                                            cs.secondary,
                                            0.35,
                                          )!,
                                        ],
                                      )
                                    : null,
                                shape: RoundedSuperellipseBorder(
                                  borderRadius: AppRadius.all(10),
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    kWeekdayShort[d],
                                    maxLines: 1,
                                    style: AppTextStyle.caption2
                                        .of(context, emphasized: true)
                                        .copyWith(
                                          color: isToday
                                              ? cs.onPrimary
                                              : cs.onSurfaceVariant,
                                        ),
                                  ),
                                  if (colDate != null)
                                    Text(
                                      colDate.day == 1
                                          ? '${colDate.month}月'
                                          : '${colDate.day}',
                                      maxLines: 1,
                                      style: AppTextStyle.caption2
                                          .of(context, emphasized: isToday)
                                          .copyWith(
                                            fontSize: 10.0,
                                            height: 1.2,
                                            color: isToday
                                                ? cs.onPrimary.withValues(
                                                    alpha: 0.92,
                                                  )
                                                : cs.onSurfaceVariant
                                                      .withValues(alpha: 0.65),
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(height: 0.6, child: ColoredBox(color: hairLineColor)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: axisWidth,
                height: totalHeight,
                child: Column(
                  children: [
                    for (var i = 0; i < displayNodes; i++)
                      SizedBox(
                        height: slotHeight,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${nodes[i].node}',
                              style: AppTextStyle.caption2
                                  .of(context, emphasized: true)
                                  .copyWith(
                                    color: cs.onSurface,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                            ),
                            if (timetable.showTimeOnGrid) ...[
                              Text(
                                nodes[i].start,
                                style: AppTextStyle.caption2
                                    .of(context)
                                    .copyWith(
                                      fontSize: 8.5,
                                      height: 1.15,
                                      color: cs.onSurfaceVariant.withValues(
                                        alpha: 0.72,
                                      ),
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                              Text(
                                nodes[i].end,
                                style: AppTextStyle.caption2
                                    .of(context)
                                    .copyWith(
                                      fontSize: 8.0,
                                      height: 1.1,
                                      color: cs.onSurfaceVariant.withValues(
                                        alpha: 0.46,
                                      ),
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final gridWidth = constraints.maxWidth;
                    final colWidth = gridWidth / dayCount;
                    return GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTapUp: (details) {
                        final col = (details.localPosition.dx / colWidth)
                            .floor()
                            .clamp(0, dayCount - 1);
                        final row = (details.localPosition.dy / slotHeight)
                            .floor()
                            .clamp(0, displayNodes - 1);
                        HapticFeedback.selectionClick();
                        showCourseEditorSheet(
                          context,
                          controller: controller,
                          presetDay: col + 1,
                          presetStartNode: row + 1,
                        );
                      },
                      child: SizedBox(
                        height: totalHeight,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            if (highlightToday && todayWeekday <= dayCount)
                              Positioned(
                                left: (todayWeekday - 1) * colWidth,
                                top: 0,
                                width: colWidth,
                                height: totalHeight,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        cs.primary.withValues(
                                          alpha: dark ? 0.08 : 0.055,
                                        ),
                                        cs.primary.withValues(
                                          alpha: dark ? 0.02 : 0.015,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            for (var c = 1; c < dayCount; c++)
                              Positioned(
                                left: c * colWidth,
                                top: 0,
                                bottom: 0,
                                width: 0.6,
                                child: ColoredBox(color: hairLineColor),
                              ),
                            for (var r = 1; r < displayNodes; r++)
                              if (r == 4 || r == 8)
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  top: r * slotHeight - 1.5,
                                  height: 3,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: breakBandColor,
                                      border: Border(
                                        bottom: BorderSide(
                                          color: breakLineColor,
                                          width: 0.85,
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                              else
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  top: r * slotHeight,
                                  height: 0.6,
                                  child: ColoredBox(color: hairLineColor),
                                ),
                            // Live current-time indicator line rendered BEHIND course cards
                            // so it never strikes through course titles
                            if (currentTimeY != null &&
                                todayWeekday <= dayCount)
                              Positioned(
                                left: (todayWeekday - 1) * colWidth - 3,
                                top: currentTimeY - 4,
                                width: colWidth + 3,
                                height: 8,
                                child: IgnorePointer(
                                  child: Row(
                                    children: [
                                      PulsingDot(
                                        color: cs.error,
                                        active: true,
                                        size: 6.5,
                                      ),
                                      Expanded(
                                        child: Container(
                                          height: 1.8,
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [
                                                cs.error.withValues(alpha: 0.85),
                                                cs.error.withValues(alpha: 0.25),
                                              ],
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              2,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            for (final cluster in clusters)
                              () {
                                final item = cluster.primary;
                                final range = resolveCourseTimeRange(
                                  item,
                                  nodes,
                                );
                                final sM = parseHhMmToMin(range.start);
                                final eM = parseHhMmToMin(range.end);
                                final isLive =
                                    cluster.isActiveWeek &&
                                    highlightToday &&
                                    item.day == todayWeekday &&
                                    sM >= 0 &&
                                    eM > sM &&
                                    nowMin >= sM &&
                                    nowMin <= eM;
                                return _CrystalCourseTile(
                                  controller: controller,
                                  cluster: cluster,
                                  viewingWeek: week,
                                  isLiveNow: isLive,
                                  colWidth: colWidth,
                                  slotHeight: slotHeight,
                                  displayNodes: displayNodes,
                                );
                              }(),
                            if (clusters.isEmpty)
                              const Center(
                                child: PillBadge(
                                  label: '本周无课',
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  double? _computeCurrentTimeY(
    DateTime now,
    List<ScheduleNode> nodes,
    double slotHeight,
  ) {
    if (nodes.isEmpty) return null;
    final nowMin = now.hour * 60 + now.minute;
    for (var i = 0; i < nodes.length; i++) {
      final s = parseHhMmToMin(nodes[i].start);
      final e = parseHhMmToMin(nodes[i].end);
      if (s < 0 || e <= s) continue;
      if (nowMin >= s && nowMin <= e) {
        final frac = (nowMin - s) / (e - s);
        return (i + frac) * slotHeight;
      }
      if (i + 1 < nodes.length) {
        final nextS = parseHhMmToMin(nodes[i + 1].start);
        if (nextS > e && nowMin > e && nowMin < nextS) {
          return (i + 1) * slotHeight;
        }
      }
    }
    return null;
  }
}

/// Crystal Capsule Course Tile:
/// - Concentric superellipse corners + top specular highlight + refractive tint
/// - Breathing luminous border when currently in session
/// - Shared-element `OpenContainer(transition: zoom)` on tap
/// - Native `ContextMenuRegion` liquid-glass popup menu on long press!
class _CrystalCourseTile extends StatefulWidget {
  const _CrystalCourseTile({
    required this.controller,
    required this.cluster,
    required this.viewingWeek,
    required this.isLiveNow,
    required this.colWidth,
    required this.slotHeight,
    required this.displayNodes,
  });

  final ScheduleController controller;
  final GridCourseCluster cluster;
  final int viewingWeek;
  final bool isLiveNow;
  final double colWidth;
  final double slotHeight;
  final int displayNodes;

  @override
  State<_CrystalCourseTile> createState() => _CrystalCourseTileState();
}

class _CrystalCourseTileState extends State<_CrystalCourseTile>
    with SingleTickerProviderStateMixin {
  AnimationController? _glowCtrl;

  @override
  void initState() {
    super.initState();
    _syncGlow();
  }

  @override
  void didUpdateWidget(covariant _CrystalCourseTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isLiveNow != widget.isLiveNow) {
      _syncGlow();
    }
  }

  void _syncGlow() {
    if (widget.isLiveNow) {
      _glowCtrl ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 2200),
      )..repeat(reverse: true);
    } else {
      _glowCtrl?.dispose();
      _glowCtrl = null;
    }
  }

  @override
  void dispose() {
    _glowCtrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cluster = widget.cluster;
    final item = cluster.primary;
    final isActiveWeek = cluster.isActiveWeek;
    final hasConflict = cluster.extraCount > 0;
    final cs = context.colorScheme;
    final dark = cs.brightness == Brightness.dark;
    final accent = item.accentColor;
    final effectiveStep = math.min(
      item.step,
      widget.displayNodes - item.startNode + 1,
    );
    final left = (item.day - 1) * widget.colWidth + 2.0;
    final top = (item.startNode - 1) * widget.slotHeight + 2.0;
    final width = math.max(0.0, widget.colWidth - 4.0);
    final height = math.max(0.0, effectiveStep * widget.slotHeight - 4.0);

    final topFill = isActiveWeek
        ? (dark
            ? accent.withValues(alpha: 0.30)
            : Color.alphaBlend(accent.withValues(alpha: 0.22), cs.surface))
        : cs.onSurface.withValues(alpha: dark ? 0.06 : 0.04);

    final bottomFill = isActiveWeek
        ? (dark
            ? accent.withValues(alpha: 0.14)
            : Color.alphaBlend(accent.withValues(alpha: 0.11), cs.surface))
        : cs.onSurface.withValues(alpha: dark ? 0.035 : 0.025);

    final titleColor = isActiveWeek
        ? (dark
            ? Color.lerp(accent, Colors.white, 0.84)!
            : Color.lerp(accent, const Color(0xFF0F172A), 0.68)!)
        : cs.onSurfaceVariant.withValues(alpha: 0.56);

    final roomColor = isActiveWeek
        ? (dark
            ? Color.lerp(accent, Colors.white, 0.62)!
            : Color.lerp(accent, const Color(0xFF334155), 0.52)!)
        : cs.onSurfaceVariant.withValues(alpha: 0.44);

    final hasRoom = item.room.isNotEmpty;
    final nameMaxLines = effectiveStep <= 1
        ? (hasRoom ? 1 : 2)
        : (effectiveStep == 2 ? (hasRoom ? 3 : 4) : (hasRoom ? 5 : 6));

    const double tileRadius = 8.5;

    Widget buildCardVisual(double pulse) {
      final borderColor = widget.isLiveNow
          ? Color.lerp(accent, Colors.white, 0.32 * pulse)!
          : isActiveWeek
          ? accent.withValues(alpha: dark ? 0.52 : 0.46)
          : cs.onSurface.withValues(alpha: dark ? 0.14 : 0.11);

      return ClipRSuperellipse(
        borderRadius: AppRadius.all(tileRadius),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [topFill, bottomFill],
            ),
            shape: RoundedSuperellipseBorder(
              borderRadius: AppRadius.all(tileRadius),
              side: BorderSide(
                color: borderColor,
                width: widget.isLiveNow ? (1.3 + 0.5 * pulse) : 0.85,
              ),
            ),
            shadows: widget.isLiveNow
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.22 + 0.16 * pulse),
                      blurRadius: 8 + 5 * pulse,
                      spreadRadius: 0.5,
                    ),
                  ]
                : null,
          ),
          child: Stack(
            children: [
              if (isActiveWeek)
                Positioned(
                  left: 6,
                  right: 6,
                  top: 0.5,
                  height: 0.9,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.white.withValues(alpha: 0.0),
                          Colors.white.withValues(alpha: dark ? 0.24 : 0.70),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              // Live indicator dot or stacked conflict count (+N) at top-right
              if (hasConflict)
                Positioned(
                  right: 3,
                  top: 3,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: isActiveWeek
                          ? accent.withValues(alpha: dark ? 0.85 : 0.9)
                          : cs.onSurfaceVariant.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      '+${cluster.extraCount}',
                      style: AppTextStyle.caption2
                          .of(context, emphasized: true)
                          .copyWith(
                            fontSize: 8.0,
                            height: 1.1,
                            color: isActiveWeek ? Colors.white : titleColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                  ),
                )
              else if (widget.isLiveNow)
                Positioned(
                  right: 4,
                  top: 4,
                  child: PulsingDot(color: accent, active: true, size: 5.5),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  5.5,
                  5,
                  hasConflict ? 14 : (widget.isLiveNow ? 11 : 5),
                  4.5,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Flexible(
                      child: Text(
                        item.name,
                        maxLines: nameMaxLines,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.caption2
                            .of(context, emphasized: true)
                            .copyWith(
                              fontSize: 10.6,
                              height: 1.2,
                              color: titleColor,
                            ),
                      ),
                    ),
                    if (hasRoom) ...[
                      const Spacer(),
                      Text(
                        item.room,
                        maxLines: effectiveStep >= 2 ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.caption2
                            .of(context, emphasized: true)
                            .copyWith(
                              fontSize: 9.0,
                              height: 1.15,
                              color: roomColor,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final card = _glowCtrl != null
        ? AnimatedBuilder(
            animation: _glowCtrl!,
            builder: (_, _) => buildCardVisual(
              Curves.easeInOutSine.transform(_glowCtrl!.value),
            ),
          )
        : buildCardVisual(0.0);

    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height,
      child: ContextMenuRegion(
        menuItems: [
          if (hasConflict)
            PopupMenuItem(
              label: '查看全部 ${cluster.allItems.length} 门',
              glyph: AppGlyphs.layers,
              onPressed: () => showConflictPickerSheet(
                context,
                controller: widget.controller,
                items: cluster.allItems,
                viewingWeek: widget.viewingWeek,
              ),
            ),
          PopupMenuItem(
            label: '编辑课程',
            glyph: AppGlyphs.edit,
            onPressed: () => showCourseEditorSheet(
              context,
              controller: widget.controller,
              initial: item,
            ),
          ),
          PopupMenuItem(
            label: '复制到次日',
            glyph: Glyphs.copy,
            onPressed: () => widget.controller.duplicateCourse(item),
          ),
          PopupMenuItem(
            label: item.reminderEnabled ? '静音课前提醒' : '开启课前提醒',
            glyph: AppGlyphs.bell,
            checked: item.reminderEnabled,
            onPressed: () {
              widget.controller.saveCourse(
                item.copyWith(reminderEnabled: !item.reminderEnabled),
              );
              widget.controller.notify(
                item.reminderEnabled
                    ? '已静音「${item.name}」提醒'
                    : '已开启「${item.name}」提醒',
                level: BannerLevel.success,
              );
            },
          ),
          PopupMenuItem(
            label: '删除课程',
            glyph: AppGlyphs.trash,
            danger: true,
            onPressed: () => widget.controller.deleteCourse(item.id),
          ),
        ],
        child: ElasticPress(
          child: GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              if (hasConflict) {
                showConflictPickerSheet(
                  context,
                  controller: widget.controller,
                  items: cluster.allItems,
                  viewingWeek: widget.viewingWeek,
                );
              } else {
                showCourseDetailSheet(
                  context,
                  controller: widget.controller,
                  item: item,
                  viewingWeek: widget.viewingWeek,
                );
              }
            },
            child: card,
          ),
        ),
      ),
    );
  }
}

class _WeekListView extends StatelessWidget {
  const _WeekListView({
    super.key,
    required this.controller,
    required this.timetable,
    required this.week,
    required this.selectedDay,
    required this.onSelectDay,
  });

  final ScheduleController controller;
  final Timetable timetable;
  final int week;
  final int selectedDay;
  final ValueChanged<int> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final active = timetable.items
        .where((it) => isCourseActiveInWeek(it, week))
        .where((it) => selectedDay == 0 || it.day == selectedDay)
        .toList()
      ..sort((a, b) {
        final dc = a.day.compareTo(b.day);
        return dc != 0 ? dc : a.startNode.compareTo(b.startNode);
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          padding: const EdgeInsets.all(10),
          radius: 20,
          child: Row(
            children: [
              for (var d = 0; d <= 7; d++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: d < 7 ? 4 : 0),
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onSelectDay(d);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        height: 32,
                        decoration: ShapeDecoration(
                          color: selectedDay == d
                              ? cs.primary
                              : context.raisedSurfaceLevel.colorOf(cs),
                          shape: AppShape.full,
                        ),
                        child: Center(
                          child: Text(
                            d == 0 ? '全' : kWeekdayShort[d - 1],
                            style: AppTextStyle.caption1
                                .of(context, emphasized: true)
                                .copyWith(
                                  color: selectedDay == d
                                      ? cs.onPrimary
                                      : cs.onSurfaceVariant,
                                ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (active.isEmpty)
          SectionCard(
            padding: const EdgeInsets.symmetric(vertical: 34),
            child: Center(
              child: Text(
                '暂无课程',
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: cs.onSurfaceVariant),
              ),
            ),
          )
        else
          GroupedSection(
            children: [
              for (final item in active)
                Builder(
                  builder: (context) {
                    final range = resolveCourseTimeRange(item, timetable.nodes);
                    final accent = item.accentColor;
                    return PressSurface(
                      fill: Colors.transparent,
                      shape: const RoundedRectangleBorder(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        showCourseDetailSheet(
                          context,
                          controller: controller,
                          item: item,
                          viewingWeek: week,
                        );
                      },
                      child: Row(
                        children: [
                          Container(
                            width: 4.5,
                            height: 40,
                            decoration: BoxDecoration(
                              color: accent,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.name,
                                  style: AppTextStyle.subheadline
                                      .of(context, emphasized: true)
                                      .copyWith(color: cs.onSurface),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  [
                                    '周${kWeekdayShort[(item.day - 1).clamp(0, 6)]}',
                                    '${range.start}–${range.end}',
                                    if (item.room.isNotEmpty) item.room,
                                    if (item.teacher.isNotEmpty) item.teacher,
                                  ].join(' · '),
                                  style: AppTextStyle.caption1
                                      .of(context)
                                      .copyWith(
                                        color: cs.onSurfaceVariant,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                              ],
                            ),
                          ),
                          PillBadge(
                            label: '${item.startNode}-${item.endNode}节',
                          ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
      ],
    );
  }
}
