import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../core/icons/app_glyphs.dart';
import '../core/models/schedule_models.dart';
import '../core/state/schedule_controller.dart';
import 'common_widgets.dart';
import 'course_sheets.dart';

/// Dynamic Island-inspired interactive Liquid Glass live course capsule.
///
/// Collapsed: sleek floating refractive pill showing live ongoing course
/// remaining time or upcoming class countdown.
/// Expanded (on tap): fluidly morphs with spring physics to reveal live
/// progress bar, classroom, teacher, and quick detail jump.
class LiveCourseIsland extends StatefulWidget {
  const LiveCourseIsland({
    super.key,
    required this.controller,
  });

  final ScheduleController controller;

  @override
  State<LiveCourseIsland> createState() => _LiveCourseIslandState();
}

class _LiveCourseIslandState extends State<LiveCourseIsland> {
  bool _expanded = false;

  String _formatCountdown(int minutes) {
    if (minutes <= 0) return '即将开始';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '$m分钟后';
    if (m == 0) return '$h小时后';
    return '$h时$m分后';
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final timetable = ctrl.activeTimetable;
    final now = ctrl.now;
    final todayList = coursesForDate(timetable, now, now: now);

    final ongoing = todayList
        .where((c) => c.phase == CourseLivePhase.ongoing)
        .toList();
    final upcoming = todayList
        .where((c) => c.phase == CourseLivePhase.upcoming)
        .toList();

    final occ = ongoing.isNotEmpty
        ? ongoing.first
        : upcoming.isNotEmpty
        ? upcoming.first
        : null;

    if (occ == null) return const SizedBox.shrink();

    final cs = context.colorScheme;
    final dark = cs.brightness == Brightness.dark;
    final glassOn = LiquidGlassScope.of(context);
    final isOngoing = occ.phase == CourseLivePhase.ongoing;
    final accent = occ.course.accentColor;

    final inner = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _expanded = !_expanded);
      },
      child: AnimatedSize(
        duration: const Duration(milliseconds: 340),
        curve: SpringCurve(dropletSpring, seconds: 0.38),
        alignment: Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 13,
            vertical: _expanded ? 12 : 8.5,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: dark ? 0.28 : 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: PulsingDot(
                        color: isOngoing ? cs.success : accent,
                        active: true,
                        size: 7.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Row(
                      children: [
                        Text(
                          isOngoing
                              ? '上课中'
                              : _formatCountdown(occ.minutesUntilStart),
                          style: AppTextStyle.caption1
                              .of(context, emphasized: true)
                              .copyWith(
                                color: isOngoing ? cs.success : accent,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            occ.course.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.footnote
                                .of(context, emphasized: true)
                                .copyWith(color: cs.onSurface),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (occ.course.room.isNotEmpty && !_expanded) ...[
                    const SizedBox(width: 6),
                    PillBadge(
                      label: occ.course.room,
                      backgroundColor: accent.withValues(
                        alpha: dark ? 0.24 : 0.14,
                      ),
                      foregroundColor: dark
                          ? Color.lerp(accent, Colors.white, 0.72)!
                          : Color.lerp(accent, const Color(0xFF0F172A), 0.52)!,
                    ),
                  ],
                  const SizedBox(width: 5),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    child: GlyphIcon(
                      Glyphs.chevronDown,
                      size: 13,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              if (_expanded) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    GlyphIcon(
                      AppGlyphs.clock,
                      size: 13,
                      color: cs.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${occ.startTime}–${occ.endTime} · 第${occ.course.startNode}-${occ.course.endNode}节',
                      style: AppTextStyle.caption1
                          .of(context)
                          .copyWith(
                            color: cs.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                    if (occ.course.room.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      GlyphIcon(AppGlyphs.location, size: 13, color: accent),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          occ.course.room,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.caption1
                              .of(context, emphasized: true)
                              .copyWith(color: cs.onSurface),
                        ),
                      ),
                    ],
                  ],
                ),
                if (isOngoing) ...[
                  const SizedBox(height: 10),
                  LiveCourseProgressBar(
                    progress: occ.progress,
                    color: accent,
                    height: 6,
                  ),
                  const SizedBox(height: 6),
                ] else
                  const SizedBox(height: 10),
                Row(
                  children: [
                    if (isOngoing)
                      Text(
                        '剩 ${occ.minutesRemaining} 分钟',
                        style: AppTextStyle.caption2
                            .of(context, emphasized: true)
                            .copyWith(
                              color: accent,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                      )
                    else if (occ.course.teacher.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GlyphIcon(
                            AppGlyphs.teacher,
                            size: 12,
                            color: cs.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            occ.course.teacher,
                            style: AppTextStyle.caption2
                                .of(context)
                                .copyWith(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    const Spacer(),
                    SmallActionButton(
                      label: '详情',
                      glyph: Glyphs.chevronForward,
                      onPressed: () {
                        final curWeek = ctrl.currentWeek;
                        showCourseDetailSheet(
                          context,
                          controller: ctrl,
                          item: occ.course,
                          viewingWeek: curWeek > 0 ? curWeek : 1,
                        );
                      },
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );

    final radius = AppRadius.all(_expanded ? 22 : 999);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ElasticPress(
        child: glassOn
            ? LiquidGlass(
                style: _expanded
                    ? LiquidGlassStyle.regular(cs)
                    : LiquidGlassStyle.lens(cs),
                borderRadius: radius,
                shadows: menuShadows(cs, _expanded ? 0.55 : 0.4),
                child: inner,
              )
            : DecoratedBox(
                decoration: ShapeDecoration(
                  color: SurfaceLevel.floatingOf(cs).colorOf(cs),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: radius,
                    side: BorderSide(
                      color: accent.withValues(alpha: 0.3),
                      width: 0.85,
                    ),
                  ),
                  shadows: menuShadows(cs, 0.35),
                ),
                child: inner,
              ),
      ),
    );
  }
}
