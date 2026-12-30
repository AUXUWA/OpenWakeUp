import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../core/icons/app_glyphs.dart';
import '../core/models/schedule_models.dart';
import '../core/state/schedule_controller.dart';
import '../widgets/common_widgets.dart';

/// Android Home Screen Widget Studio & Class Reminder Notification Center.
class WidgetsNotifyView extends StatefulWidget {
  const WidgetsNotifyView({super.key, required this.controller});

  final ScheduleController controller;

  @override
  State<WidgetsNotifyView> createState() => _WidgetsNotifyViewState();
}

class _WidgetsNotifyViewState extends State<WidgetsNotifyView> {
  int _previewTab = 0; // 0 = today 4x2, 1 = week 4x4

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final cs = context.colorScheme;
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomInset = BottomInsetScope.of(context);
    final reminder = controller.reminder;
    final widgetCfg = controller.widgetSettings;
    final native = controller.nativeStatus;
    final timetable = controller.activeTimetable;
    final now = controller.now;

    final activeWidgetKind = _previewTab == 0 ? 'today' : 'week';
    final pinnedCount = _previewTab == 0
        ? native.todayWidgetCount
        : native.weekWidgetCount;

    return ListView(
      padding: EdgeInsets.fromLTRB(16, topPad + 6, 16, bottomInset + 24),
      children: [
        // 1. Unified Desktop Widget Studio
        AnimatedEntrance(
          child: SectionCard(
            glowColor: cs.primary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(
                  title: '桌面小组件',
                  glyph: AppGlyphs.studioWidgets,
                ),
                const SizedBox(height: 12),
                SegmentedControl<int>(
                  value: _previewTab,
                  segments: const [
                    (0, '今日 4×2'),
                    (1, '本周 4×4'),
                  ],
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    setState(() => _previewTab = v);
                  },
                ),
                const SizedBox(height: 12),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: _previewTab == 0
                      ? _TodayWidgetPreview(
                          key: const ValueKey('today_preview'),
                          timetable: timetable,
                          now: now,
                          widgetCfg: widgetCfg,
                        )
                      : _WeekWidgetPreview(
                          key: const ValueKey('week_preview'),
                          timetable: timetable,
                          currentWeek: controller.currentWeek,
                          showWeekend: widgetCfg.weekWidgetShowWeekend,
                          glassAlpha: widgetCfg.glassAlpha,
                        ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      '不透明度',
                      style: AppTextStyle.footnote
                          .of(context, emphasized: true)
                          .copyWith(color: cs.onSurface),
                    ),
                    const Spacer(),
                    Text(
                      '${(widgetCfg.glassAlpha * 100).round()}%',
                      style: AppTextStyle.footnote
                          .of(context, emphasized: true)
                          .copyWith(
                            color: cs.primary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Slider(
                  value: widgetCfg.glassAlpha,
                  min: 0.35,
                  max: 1.0,
                  onChanged: (v) => controller.updateWidgetSettings(
                    (cur) => cur.copyWith(glassAlpha: v),
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () => controller.requestPinWidget(activeWidgetKind),
                  child: Text(
                    pinnedCount > 0
                        ? '添加到桌面 · 已加 $pinnedCount'
                        : '添加到桌面',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        GroupedSection(
          children: [
            _SwitchRow(
              title: '课后显示明日课表',
              value: widgetCfg.showTomorrowAfterFinish,
              onChanged: (v) => controller.updateWidgetSettings(
                (c) => c.copyWith(showTomorrowAfterFinish: v),
              ),
            ),
            _SwitchRow(
              title: '隐藏已结束课程',
              value: widgetCfg.hideFinishedToday,
              onChanged: (v) => controller.updateWidgetSettings(
                (c) => c.copyWith(hideFinishedToday: v),
              ),
            ),
            _SwitchRow(
              title: '周组件显示周末',
              value: widgetCfg.weekWidgetShowWeekend,
              onChanged: (v) => controller.updateWidgetSettings(
                (c) => c.copyWith(weekWidgetShowWeekend: v),
              ),
            ),
            _SwitchRow(
              title: '显示教室',
              value: widgetCfg.showRoom,
              onChanged: (v) => controller.updateWidgetSettings(
                (c) => c.copyWith(showRoom: v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 2. Notification & Pre-Class Reminder Center
        AnimatedEntrance(
          delay: const Duration(milliseconds: 70),
          child: SectionCard(
            glowColor: cs.secondary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeader(
                  title: '课前提醒',
                  glyph: AppGlyphs.bell,
                  trailing: Switch(
                    value: reminder.enabled,
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      controller.updateReminder((c) => c.copyWith(enabled: v));
                    },
                    semanticLabel: '课前提醒',
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: reminder.enabled
                      ? Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Row(
                            children: [
                              for (final m in [5, 10, 15, 20, 30]) ...[
                                Expanded(
                                  child: ChoiceTile(
                                    label: '$m分',
                                    compact: true,
                                    selected: reminder.leadMinutes == m,
                                    onPressed: () => controller.updateReminder(
                                      (c) => c.copyWith(leadMinutes: m),
                                    ),
                                  ),
                                ),
                                if (m != 30) const SizedBox(width: 6),
                              ],
                            ],
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                const SizedBox(height: 12),
                _ReminderActionGrid(
                  actions: [
                    if (!native.notificationsGranted)
                      SmallActionButton(
                        label: '开启通知权限',
                        glyph: AppGlyphs.bell,
                        primary: true,
                        onPressed: controller.requestNotificationPermission,
                      )
                    else if (!native.reminderChannelEnabled)
                      SmallActionButton(
                        label: '开启提醒通道',
                        glyph: AppGlyphs.bell,
                        primary: true,
                        onPressed: controller.openNotificationSettings,
                      ),
                    if (controller.isAndroidBridgeSupported &&
                        !native.canScheduleExactAlarms)
                      SmallActionButton(
                        label: '精准闹钟',
                        glyph: AppGlyphs.clock,
                        onPressed: controller.openExactAlarmSettings,
                      ),
                    if (controller.isAndroidBridgeSupported &&
                        reminder.enabled &&
                        !native.ignoringBatteryOptimizations)
                      SmallActionButton(
                        label: '后台保活',
                        glyph: AppGlyphs.sparkle,
                        onPressed: controller.requestIgnoreBatteryOptimizations,
                      ),
                    SmallActionButton(
                      label: '测试通知',
                      glyph: AppGlyphs.send,
                      onPressed: controller.sendTestNotification,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        GroupedSection(
          children: [
            _DailyBriefSection(
              reminder: reminder,
              onUpdate: controller.updateReminder,
            ),
            _SwitchRow(
              title: '常驻通知栏',
              value: reminder.ongoingNotificationEnabled,
              onChanged: (v) => controller.updateReminder(
                (c) => c.copyWith(ongoingNotificationEnabled: v),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DailyBriefSection extends StatelessWidget {
  const _DailyBriefSection({
    required this.reminder,
    required this.onUpdate,
  });

  final ReminderSettings reminder;
  final void Function(ReminderSettings Function(ReminderSettings cur)) onUpdate;

  static const int _morningMin = 5 * 60; // 05:00
  static const int _morningMax = 12 * 60; // 12:00
  static const int _eveningMin = 18 * 60; // 18:00
  static const int _eveningMax = 23 * 60 + 45; // 23:45

  void _stepTime(bool isEvening, int deltaMinutes) {
    final curMin = isEvening
        ? reminder.eveningBriefHour * 60 + reminder.eveningBriefMinute
        : reminder.morningBriefHour * 60 + reminder.morningBriefMinute;
    final minBound = isEvening ? _eveningMin : _morningMin;
    final maxBound = isEvening ? _eveningMax : _morningMax;
    final next = (curMin + deltaMinutes).clamp(minBound, maxBound);
    final h = next ~/ 60;
    final m = next % 60;
    onUpdate(
      (c) => isEvening
          ? c.copyWith(eveningBriefHour: h, eveningBriefMinute: m)
          : c.copyWith(morningBriefHour: h, morningBriefMinute: m),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final mode = reminder.dailyBriefMode;
    final isMorning = mode == DailyBriefMode.morning;
    final isEvening = mode == DailyBriefMode.evening;
    final curTotalMin = isEvening
        ? reminder.eveningBriefHour * 60 + reminder.eveningBriefMinute
        : reminder.morningBriefHour * 60 + reminder.morningBriefMinute;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 11, 14, 10),
          child: Row(
            children: [
              Text(
                '每日简报',
                style: AppTextStyle.subheadline
                    .of(context, emphasized: true)
                    .copyWith(color: cs.onSurface),
              ),
              const Spacer(),
              SizedBox(
                width: 150,
                child: _MiniPillSegment<DailyBriefMode>(
                  value: mode,
                  segments: const [
                    (DailyBriefMode.morning, '早'),
                    (DailyBriefMode.evening, '晚'),
                    (DailyBriefMode.off, '关闭'),
                  ],
                  onChanged: (next) =>
                      onUpdate((c) => c.copyWith(dailyBriefMode: next)),
                ),
              ),
            ],
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 230),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: mode == DailyBriefMode.off
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isMorning) ...[
                        _MiniPillSegment<bool>(
                          value: reminder.dailyBriefFollowFirstClass,
                          segments: const [
                            (false, '固定时间'),
                            (true, '随首节课'),
                          ],
                          onChanged: (follow) => onUpdate(
                            (c) => c.copyWith(
                              dailyBriefFollowFirstClass: follow,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (isMorning && reminder.dailyBriefFollowFirstClass)
                        Row(
                          children: [
                            for (final m in [30, 45, 60, 90]) ...[
                              Expanded(
                                child: ChoiceTile(
                                  label: '$m分',
                                  compact: true,
                                  selected:
                                      reminder.dailyBriefBeforeFirstMinutes ==
                                      m,
                                  onPressed: () => onUpdate(
                                    (c) => c.copyWith(
                                      dailyBriefBeforeFirstMinutes: m,
                                    ),
                                  ),
                                ),
                              ),
                              if (m != 90) const SizedBox(width: 6),
                            ],
                          ],
                        )
                      else ...[
                        Row(
                          children: [
                            for (final slot in (isEvening
                                ? const [
                                    (20, 30, '20:30'),
                                    (21, 30, '21:30'),
                                    (22, 0, '22:00'),
                                  ]
                                : const [
                                    (7, 0, '07:00'),
                                    (7, 30, '07:30'),
                                    (8, 0, '08:00'),
                                  ])) ...[
                              Expanded(
                                child: ChoiceTile(
                                  label: slot.$3,
                                  compact: true,
                                  selected:
                                      (isEvening
                                          ? reminder.eveningBriefHour
                                          : reminder.morningBriefHour) ==
                                      slot.$1 &&
                                      (isEvening
                                          ? reminder.eveningBriefMinute
                                          : reminder.morningBriefMinute) ==
                                      slot.$2,
                                  onPressed: () => onUpdate(
                                    (c) => isEvening
                                        ? c.copyWith(
                                            eveningBriefHour: slot.$1,
                                            eveningBriefMinute: slot.$2,
                                          )
                                        : c.copyWith(
                                            morningBriefHour: slot.$1,
                                            morningBriefMinute: slot.$2,
                                          ),
                                  ),
                                ),
                              ),
                              if (slot.$3 != (isEvening ? '22:00' : '08:00'))
                                const SizedBox(width: 6),
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SmallActionButton(
                              glyph: Glyphs.chevronBack,
                              onPressed:
                                  curTotalMin >
                                      (isEvening ? _eveningMin : _morningMin)
                                  ? () => _stepTime(isEvening, -15)
                                  : null,
                            ),
                            SizedBox(
                              width: 84,
                              child: Text(
                                reminder.dailyBriefTimeText,
                                textAlign: TextAlign.center,
                                style: AppTextStyle.subheadline
                                    .of(context, emphasized: true)
                                    .copyWith(
                                      color: cs.onSurface,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ),
                            SmallActionButton(
                              glyph: Glyphs.chevronForward,
                              onPressed:
                                  curTotalMin <
                                      (isEvening ? _eveningMax : _morningMax)
                                  ? () => _stepTime(isEvening, 15)
                                  : null,
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _MiniPillSegment<T> extends StatelessWidget {
  const _MiniPillSegment({
    required this.value,
    required this.segments,
    required this.onChanged,
  });

  final T value;
  final List<(T, String)> segments;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final count = segments.length;
    final index = segments.indexWhere((s) => s.$1 == value);

    return Container(
      height: 32,
      padding: const EdgeInsets.all(2.5),
      decoration: ShapeDecoration(
        color: context.raisedSurfaceLevel.colorOf(cs),
        shape: AppShape.full,
      ),
      child: Stack(
        children: [
          if (index >= 0)
            AnimatedAlign(
              duration: const Duration(milliseconds: 210),
              curve: Curves.easeOutCubic,
              alignment: AlignmentDirectional(
                count == 1 ? 0 : index * 2 / (count - 1) - 1,
                0,
              ),
              child: FractionallySizedBox(
                widthFactor: 1 / count,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: cs.primary,
                    shape: AppShape.full,
                  ),
                ),
              ),
            ),
          Row(
            children: [
              for (final (option, text) in segments)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (option == value) return;
                      HapticFeedback.selectionClick();
                      onChanged(option);
                    },
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 170),
                        style: AppTextStyle.caption1
                            .of(context, emphasized: option == value)
                            .copyWith(
                              color: option == value
                                  ? cs.onPrimary
                                  : cs.onSurfaceVariant,
                            ),
                        child: Text(
                          text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: AppTextStyle.subheadline
                  .of(context, emphasized: true)
                  .copyWith(color: cs.onSurface),
            ),
          ),
          const SizedBox(width: 12),
          Switch(
            value: value,
            onChanged: (v) {
              HapticFeedback.selectionClick();
              onChanged(v);
            },
            semanticLabel: title,
          ),
        ],
      ),
    );
  }
}

class _TodayWidgetPreview extends StatelessWidget {
  const _TodayWidgetPreview({
    super.key,
    required this.timetable,
    required this.now,
    required this.widgetCfg,
  });

  final Timetable timetable;
  final DateTime now;
  final WidgetSettings widgetCfg;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final dark = cs.brightness == Brightness.dark;
    final todayList = coursesForDate(timetable, now, now: now);
    final todayStatus = calcTermStatus(timetable.startDate, timetable.maxWeek, now);
    final nowMin = now.hour * 60 + now.minute;
    final allFinished =
        todayList.isNotEmpty &&
        todayList.every((c) => c.phase == CourseLivePhase.finished);

    var showingTomorrow = false;
    var targetDate = now;
    if (widgetCfg.showTomorrowAfterFinish) {
      if (allFinished) {
        showingTomorrow = true;
        targetDate = now.add(const Duration(days: 1));
      } else if (todayList.isEmpty && nowMin >= 20 * 60) {
        final tomorrow = now.add(const Duration(days: 1));
        final tomorrowStatus =
            calcTermStatus(timetable.startDate, timetable.maxWeek, tomorrow);
        final tomorrowList = coursesForDate(timetable, tomorrow, now: now);
        if (todayStatus.phase == TermPhase.inTerm ||
            todayStatus.phase == TermPhase.unset ||
            tomorrowStatus.phase == TermPhase.inTerm ||
            tomorrowList.isNotEmpty) {
          showingTomorrow = true;
          targetDate = tomorrow;
        }
      }
    }

    final targetStatus =
        calcTermStatus(timetable.startDate, timetable.maxWeek, targetDate);
    final allCourses = showingTomorrow
        ? coursesForDate(timetable, targetDate, now: now)
        : todayList;
    final visibleCourses =
        !showingTomorrow && widgetCfg.hideFinishedToday && allCourses.isNotEmpty
        ? allCourses
            .where((c) => c.phase != CourseLivePhase.finished)
            .toList()
        : allCourses;
    final previewItems = visibleCourses.take(3).toList();

    final dateTitle = showingTomorrow
        ? '明日 · ${targetDate.month}/${targetDate.day} 周${kWeekdayShort[targetDate.weekday - 1]}'
        : '${targetDate.month}/${targetDate.day} 周${kWeekdayShort[targetDate.weekday - 1]}';
    final badgeText = switch (targetStatus.phase) {
      TermPhase.inTerm => '第${targetStatus.week}周',
      TermPhase.beforeTerm => '未开学',
      TermPhase.afterTerm => '已结课',
      TermPhase.unset => timetable.termName,
    };
    final countHint = allCourses.isEmpty
        ? (targetStatus.phase == TermPhase.beforeTerm
              ? '${targetStatus.daysUntilStart}天'
              : targetStatus.phase == TermPhase.afterTerm
              ? '结课'
              : '无课')
        : visibleCourses.isEmpty
        ? '已结束'
        : (!showingTomorrow && visibleCourses.length < allCourses.length
              ? '余 ${visibleCourses.length} 节'
              : '${allCourses.length} 节');
    final emptyText = !showingTomorrow &&
            targetStatus.phase == TermPhase.beforeTerm
        ? '距开学还有 ${targetStatus.daysUntilStart} 天'
        : targetStatus.phase == TermPhase.afterTerm
        ? '本学期已结束'
        : showingTomorrow
        ? '明天暂无课程'
        : allCourses.isNotEmpty && visibleCourses.isEmpty
        ? '今日课程已结束'
        : '今日无课';

    return ClipRSuperellipse(
      borderRadius: AppRadius.all(22),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              cs.primary.withValues(alpha: dark ? 0.50 : 0.34),
              cs.tertiary.withValues(alpha: dark ? 0.42 : 0.26),
              cs.secondary.withValues(alpha: dark ? 0.36 : 0.24),
            ],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: ClipRSuperellipse(
            borderRadius: AppRadius.all(16),
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: (dark ? const Color(0xFF121622) : const Color(0xFFFFFFFF))
                    .withValues(alpha: widgetCfg.glassAlpha),
                shape: RoundedSuperellipseBorder(
                  borderRadius: AppRadius.all(16),
                  side: BorderSide(
                    color: (dark ? Colors.white : Colors.black).withValues(
                      alpha: dark ? 0.16 : 0.08,
                    ),
                    width: 0.8,
                  ),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          dateTitle,
                          style: AppTextStyle.caption1
                              .of(context, emphasized: true)
                              .copyWith(
                                color: cs.onSurface,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                        ),
                        const SizedBox(width: 6),
                        PillBadge(
                          label: badgeText,
                          backgroundColor: cs.primaryContainer,
                          foregroundColor: cs.onPrimaryContainer,
                        ),
                        const Spacer(),
                        Text(
                          countHint,
                          style: AppTextStyle.caption2
                              .of(context, emphasized: true)
                              .copyWith(
                                color: cs.onSurfaceVariant,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    if (previewItems.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          emptyText,
                          textAlign: TextAlign.center,
                          style: AppTextStyle.caption1
                              .of(context)
                              .copyWith(color: cs.onSurfaceVariant),
                        ),
                      )
                    else
                      for (final occ in previewItems)
                        Opacity(
                          opacity:
                              !showingTomorrow &&
                                  occ.phase == CourseLivePhase.finished
                              ? 0.52
                              : 1.0,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                Container(
                                  width: 3.5,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: occ.course.accentColor,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    occ.course.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyle.caption1
                                        .of(context, emphasized: true)
                                        .copyWith(color: cs.onSurface),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  widgetCfg.showRoom &&
                                          occ.course.room.isNotEmpty
                                      ? '${occ.startTime} ${occ.course.room}'
                                      : occ.startTime,
                                  style: AppTextStyle.caption2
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
                        ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WeekWidgetPreview extends StatelessWidget {
  const _WeekWidgetPreview({
    super.key,
    required this.timetable,
    required this.currentWeek,
    required this.showWeekend,
    required this.glassAlpha,
  });

  final Timetable timetable;
  final int currentWeek;
  final bool showWeekend;
  final double glassAlpha;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final dark = cs.brightness == Brightness.dark;
    final week = currentWeek > 0 ? currentWeek : 1;
    final days = showWeekend ? 7 : 5;
    final todayDay = DateTime.now().weekday;

    return ClipRSuperellipse(
      borderRadius: AppRadius.all(22),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              cs.primary.withValues(alpha: dark ? 0.50 : 0.34),
              cs.tertiary.withValues(alpha: dark ? 0.42 : 0.26),
              cs.secondary.withValues(alpha: dark ? 0.36 : 0.24),
            ],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: ClipRSuperellipse(
            borderRadius: AppRadius.all(16),
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: (dark ? const Color(0xFF141926) : const Color(0xFFFFFFFF))
                    .withValues(alpha: glassAlpha),
                shape: RoundedSuperellipseBorder(
                  borderRadius: AppRadius.all(16),
                  side: BorderSide(
                    color: (dark ? Colors.white : Colors.black).withValues(
                      alpha: dark ? 0.16 : 0.08,
                    ),
                    width: 0.8,
                  ),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(11),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var d = 1; d <= days; d++)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(right: d < days ? 4 : 0),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 3.5,
                                  horizontal: 4,
                                ),
                                decoration: ShapeDecoration(
                                  color: d == todayDay
                                      ? cs.primary
                                      : Colors.transparent,
                                  shape: RoundedSuperellipseBorder(
                                    borderRadius: AppRadius.all(8),
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    kWeekdayShort[d - 1],
                                    style: AppTextStyle.caption2
                                        .of(context, emphasized: true)
                                        .copyWith(
                                          fontSize: 9.5,
                                          color: d == todayDay
                                              ? cs.onPrimary
                                              : cs.onSurfaceVariant,
                                        ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 5),
                              for (final item in timetable.items
                                  .where(
                                    (c) =>
                                        c.day == d &&
                                        isCourseActiveInWeek(c, week),
                                  )
                                  .take(3))
                                Container(
                                  width: double.infinity,
                                  margin: const EdgeInsets.only(bottom: 3.5),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 3.5,
                                    vertical: 3.5,
                                  ),
                                  decoration: ShapeDecoration(
                                    color: item.accentColor.withValues(
                                      alpha: dark ? 0.25 : 0.18,
                                    ),
                                    shape: RoundedSuperellipseBorder(
                                      borderRadius: AppRadius.all(6),
                                    ),
                                  ),
                                  child: Text(
                                    item.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyle.caption2
                                        .of(context, emphasized: true)
                                        .copyWith(
                                          fontSize: 8.5,
                                          color: cs.onSurface,
                                        ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReminderActionGrid extends StatelessWidget {
  const _ReminderActionGrid({required this.actions});

  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();
    final rows = <List<Widget>>[];
    for (var i = 0; i < actions.length; i += 2) {
      rows.add(
        actions.sublist(
          i,
          i + 2 > actions.length ? actions.length : i + 2,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var r = 0; r < rows.length; r++) ...[
          Row(
            children: [
              for (var c = 0; c < rows[r].length; c++) ...[
                Expanded(child: rows[r][c]),
                if (c != rows[r].length - 1) const SizedBox(width: 8),
              ],
            ],
          ),
          if (r != rows.length - 1) const SizedBox(height: 8),
        ],
      ],
    );
  }
}
