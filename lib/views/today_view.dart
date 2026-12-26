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

/// Signature `recent.design` Asymmetric Bento Today Dashboard.
class TodayView extends StatefulWidget {
  const TodayView({
    super.key,
    required this.controller,
    required this.onOpenTimetable,
  });

  final ScheduleController controller;
  final VoidCallback onOpenTimetable;

  @override
  State<TodayView> createState() => _TodayViewState();
}

class _TodayViewState extends State<TodayView> {
  bool _showTomorrow = false;

  String _formatCountdown(int minutes) {
    if (minutes <= 0) return '即将开始';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '$m 分钟后';
    if (m == 0) return '$h 小时后';
    return '$h 小时 $m 分后';
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final timetable = ctrl.activeTimetable;
    final now = ctrl.now;
    final tomorrow = now.add(const Duration(days: 1));
    final todayList = coursesForDate(timetable, now, now: now);
    final tomorrowList = coursesForDate(timetable, tomorrow, now: now);
    final curWeek = ctrl.currentWeek;
    final effectiveWeek = curWeek > 0 ? curWeek : 1;

    final ongoing = todayList
        .where((c) => c.phase == CourseLivePhase.ongoing)
        .toList();
    final upcoming = todayList
        .where((c) => c.phase == CourseLivePhase.upcoming)
        .toList();
    final finishedCount =
        todayList.where((c) => c.phase == CourseLivePhase.finished).length;
    final weekTotalCount = timetable.items
        .where((it) => isCourseActiveInWeek(it, effectiveWeek))
        .length;

    final amCount = todayList.where((c) => c.course.startNode <= 4).length;
    final pmCount = todayList
        .where((c) => c.course.startNode >= 5 && c.course.startNode <= 8)
        .length;
    final eveCount = todayList.where((c) => c.course.startNode >= 9).length;

    final displayedList = _showTomorrow ? tomorrowList : todayList;
    final displayDate = _showTomorrow ? tomorrow : now;
    final cs = context.colorScheme;
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomInset = BottomInsetScope.of(context);

    final heroCourse = ongoing.isNotEmpty
        ? ongoing.first
        : upcoming.isNotEmpty
        ? upcoming.first
        : null;

    return ListView(
      padding: EdgeInsets.fromLTRB(16, topPad + 6, 16, bottomInset + 24),
      children: [
        // 1. Live Sculptural Hero Card
        AnimatedEntrance(
          child: SectionCard(
            padding: const EdgeInsets.all(18),
            radius: 28,
            glowColor: heroCourse?.course.accentColor ?? cs.primary,
            glowAlignment: Alignment.topRight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (heroCourse != null) ...[
                        PillBadge(
                          label: ongoing.isNotEmpty
                              ? '正在上课'
                              : _formatCountdown(
                                  upcoming.first.minutesUntilStart,
                                ),
                          dotColor: ongoing.isNotEmpty
                              ? cs.success
                              : cs.primary,
                          pulsing: true,
                          backgroundColor: ongoing.isNotEmpty
                              ? cs.success.withValues(alpha: 0.15)
                              : cs.primaryContainer,
                          foregroundColor: ongoing.isNotEmpty
                              ? cs.success
                              : cs.onPrimaryContainer,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          heroCourse.course.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.title2
                              .of(context, emphasized: true)
                              .copyWith(color: cs.onSurface, height: 1.18),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 10,
                          runSpacing: 5,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GlyphIcon(
                                  AppGlyphs.clock,
                                  size: 13,
                                  color: cs.onSurfaceVariant,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${heroCourse.startTime}–${heroCourse.endTime}',
                                  style: AppTextStyle.footnote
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
                            if (heroCourse.course.room.isNotEmpty)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  GlyphIcon(
                                    AppGlyphs.location,
                                    size: 13,
                                    color: heroCourse.course.accentColor,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    heroCourse.course.room,
                                    style: AppTextStyle.footnote
                                        .of(context, emphasized: true)
                                        .copyWith(color: cs.onSurface),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ] else ...[
                        Text(
                          todayList.isEmpty ? '今日无课' : '今日已结束',
                          style: AppTextStyle.title2
                              .of(context, emphasized: true)
                              .copyWith(color: cs.onSurface),
                        ),
                        const SizedBox(height: 6),
                        if (tomorrowList.isNotEmpty)
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _showTomorrow = true);
                            },
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    '明日 ${tomorrowList.first.startTime} · ${tomorrowList.first.course.name}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyle.footnote
                                        .of(context)
                                        .copyWith(
                                          color: cs.onSurfaceVariant,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                GlyphIcon(
                                  Glyphs.chevronForward,
                                  size: 12,
                                  color: cs.onSurfaceVariant,
                                ),
                              ],
                            ),
                          )
                        else
                          Text(
                            '明日无课',
                            style: AppTextStyle.footnote
                                .of(context)
                                .copyWith(color: cs.onSurfaceVariant),
                          ),
                      ],
                    ],
                  ),
                ),
                if (ongoing.isNotEmpty || todayList.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  CourseProgressRing(
                    size: 76,
                    progress: ongoing.isNotEmpty
                        ? ongoing.first.progress
                        : finishedCount / math.max(1, todayList.length),
                    color: heroCourse?.course.accentColor ?? cs.primary,
                    centerLabel: ongoing.isNotEmpty
                        ? '${ongoing.first.minutesRemaining}m'
                        : '$finishedCount/${todayList.length}',
                    centerSublabel: ongoing.isNotEmpty ? '剩余' : null,
                  ),
                ] else ...[
                  const SizedBox(width: 12),
                  SmallActionButton(
                    label: '周课表',
                    glyph: AppGlyphs.timetable,
                    primary: true,
                    onPressed: widget.onOpenTimetable,
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 2. Asymmetric Interactive Bento Row
        AnimatedEntrance(
          delay: const Duration(milliseconds: 55),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 11,
                  child: SectionCard(
                    padding: const EdgeInsets.all(14),
                    radius: 24,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            GlyphIcon(
                              AppGlyphs.today,
                              size: 14,
                              color: cs.primary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '今日进度',
                              style: AppTextStyle.caption1
                                  .of(context, emphasized: true)
                                  .copyWith(color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                        const Spacer(),
                        const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            _DaySlotBar(
                              label: '上午',
                              count: amCount,
                              maxCount: math.max(
                                1,
                                math.max(amCount, math.max(pmCount, eveCount)),
                              ),
                              color: kCoursePalette[0],
                            ),
                            const SizedBox(width: 8),
                            _DaySlotBar(
                              label: '下午',
                              count: pmCount,
                              maxCount: math.max(
                                1,
                                math.max(amCount, math.max(pmCount, eveCount)),
                              ),
                              color: kCoursePalette[3],
                            ),
                            const SizedBox(width: 8),
                            _DaySlotBar(
                              label: '晚间',
                              count: eveCount,
                              maxCount: math.max(
                                1,
                                math.max(amCount, math.max(pmCount, eveCount)),
                              ),
                              color: kCoursePalette[11],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 9,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: ElasticPress(
                          child: GestureDetector(
                            onTap: widget.onOpenTimetable,
                            child: MetricTile(
                              label: '本周',
                              value: '$weekTotalCount 节',
                              glyph: AppGlyphs.timetable,
                              radius: 22,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: ElasticPress(
                          child: GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              ctrl.updateReminder(
                                (c) => c.copyWith(enabled: !c.enabled),
                              );
                            },
                            child: MetricTile(
                              label: '提醒',
                              value: ctrl.reminder.enabled
                                  ? '提前 ${ctrl.reminder.leadMinutes} 分'
                                  : '已关闭',
                              valueColor: ctrl.reminder.enabled
                                  ? cs.primary
                                  : null,
                              glyph: AppGlyphs.bell,
                              radius: 22,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 3. Today / Tomorrow Segmented Control
        SegmentedControl<bool>(
          value: _showTomorrow,
          segments: [
            (false, '今天 · ${todayList.length}'),
            (true, '明天 · ${tomorrowList.length}'),
          ],
          onChanged: (v) {
            HapticFeedback.selectionClick();
            setState(() => _showTomorrow = v);
          },
        ),
        const SizedBox(height: 12),

        // 4. Visual Timeline
        if (displayedList.isEmpty) ...[
          if (_showTomorrow)
            SectionCard(
              padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
              child: Column(
                children: [
                  GlyphIcon(
                    AppGlyphs.sparkle,
                    size: 26,
                    color: cs.primary.withValues(alpha: 0.72),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '明日无课',
                    style: AppTextStyle.subheadline
                        .of(context, emphasized: true)
                        .copyWith(color: cs.onSurface),
                  ),
                ],
              ),
            ),
        ] else
          for (var i = 0; i < displayedList.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AnimatedEntrance(
                delay: Duration(milliseconds: 55 + i * 35),
                child: _TimelineCourseCard(
                  occurrence: displayedList[i],
                  onTap: () => showCourseDetailSheet(
                    context,
                    controller: ctrl,
                    item: displayedList[i].course,
                    viewingWeek: calcCurrentWeek(
                      timetable.startDate,
                      timetable.maxWeek,
                      displayDate,
                    ).clamp(1, timetable.maxWeek),
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

class _DaySlotBar extends StatelessWidget {
  const _DaySlotBar({
    required this.label,
    required this.count,
    required this.maxCount,
    required this.color,
  });

  final String label;
  final int count;
  final int maxCount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final frac = count == 0 ? 0.14 : (count / maxCount).clamp(0.28, 1.0);
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$count',
            style: AppTextStyle.caption2
                .of(context, emphasized: true)
                .copyWith(
                  color: count > 0 ? cs.onSurface : cs.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 46,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: frac),
                duration: const Duration(milliseconds: 460),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) {
                  return Container(
                    width: double.infinity,
                    height: 46 * value,
                    decoration: ShapeDecoration(
                      color: count > 0
                          ? color.withValues(alpha: 0.85)
                          : cs.onSurface.withValues(alpha: 0.08),
                      shape: RoundedSuperellipseBorder(
                        borderRadius: AppRadius.all(8),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: AppTextStyle.caption2
                .of(context)
                .copyWith(fontSize: 10, color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _TimelineCourseCard extends StatelessWidget {
  const _TimelineCourseCard({
    required this.occurrence,
    required this.onTap,
  });

  final ResolvedCourseOccurrence occurrence;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final course = occurrence.course;
    final accent = course.accentColor;
    final isOngoing = occurrence.phase == CourseLivePhase.ongoing;
    final isDone = occurrence.phase == CourseLivePhase.finished;

    return ElasticPress(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Opacity(
          opacity: isDone ? 0.54 : 1.0,
          child: SectionCard(
            padding: const EdgeInsets.all(15),
            radius: 24,
            glowColor: isOngoing ? accent : null,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 50,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        occurrence.startTime,
                        style: AppTextStyle.subheadline
                            .of(context, emphasized: true)
                            .copyWith(
                              color: cs.onSurface,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        occurrence.endTime,
                        style: AppTextStyle.caption2
                            .of(context)
                            .copyWith(
                              color: cs.onSurfaceVariant,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${course.startNode}-${course.endNode}节',
                        style: AppTextStyle.caption2
                            .of(context)
                            .copyWith(
                              color: cs.onSurfaceVariant.withValues(alpha: 0.7),
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 4.5,
                  height: 54,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [accent, accent.withValues(alpha: 0.45)],
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              course.name,
                              style: AppTextStyle.callout
                                  .of(context, emphasized: true)
                                  .copyWith(color: cs.onSurface),
                            ),
                          ),
                          if (isOngoing) ...[
                            const SizedBox(width: 8),
                            PulsingDot(color: cs.success, active: true, size: 7),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        children: [
                          if (course.room.isNotEmpty)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GlyphIcon(
                                  AppGlyphs.location,
                                  size: 13,
                                  color: accent,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  course.room,
                                  style: AppTextStyle.footnote
                                      .of(context, emphasized: true)
                                      .copyWith(color: cs.onSurface),
                                ),
                              ],
                            ),
                          if (course.teacher.isNotEmpty)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GlyphIcon(
                                  AppGlyphs.teacher,
                                  size: 13,
                                  color: cs.onSurfaceVariant,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  course.teacher,
                                  style: AppTextStyle.footnote
                                      .of(context)
                                      .copyWith(color: cs.onSurfaceVariant),
                                ),
                              ],
                            ),
                        ],
                      ),
                      if (isOngoing) ...[
                        const SizedBox(height: 9),
                        LiveCourseProgressBar(
                          progress: occurrence.progress,
                          color: accent,
                          height: 5.5,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
