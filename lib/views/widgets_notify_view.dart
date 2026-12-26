import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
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
    final todayList = coursesForDate(timetable, now, now: now);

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
                  glyph: AppGlyphs.widgetGrid,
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
                          todayList: todayList,
                          currentWeek: controller.currentWeek,
                          glassAlpha: widgetCfg.glassAlpha,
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
                Row(
                  children: [
                    if (!native.notificationsGranted) ...[
                      Expanded(
                        child: SmallActionButton(
                          label: '开启通知权限',
                          glyph: AppGlyphs.bell,
                          primary: true,
                          onPressed: controller.requestNotificationPermission,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (controller.isAndroidBridgeSupported &&
                        !native.canScheduleExactAlarms) ...[
                      Expanded(
                        child: SmallActionButton(
                          label: '精准闹钟',
                          glyph: AppGlyphs.clock,
                          onPressed: controller.openExactAlarmSettings,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: SmallActionButton(
                        label: '测试通知',
                        glyph: AppGlyphs.send,
                        onPressed: controller.sendTestNotification,
                      ),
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
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SwitchRow(
                  title: '每日早报',
                  value: reminder.dailyBriefEnabled,
                  onChanged: (v) => controller.updateReminder(
                    (c) => c.copyWith(dailyBriefEnabled: v),
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: reminder.dailyBriefEnabled
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                          child: Row(
                            children: [
                              for (final slot in [
                                (7, 0, '07:00'),
                                (7, 30, '07:30'),
                                (8, 0, '08:00'),
                                (21, 30, '21:30'),
                              ]) ...[
                                Expanded(
                                  child: ChoiceTile(
                                    label: slot.$3,
                                    compact: true,
                                    selected:
                                        reminder.dailyBriefHour == slot.$1 &&
                                        reminder.dailyBriefMinute == slot.$2,
                                    onPressed: () => controller.updateReminder(
                                      (c) => c.copyWith(
                                        dailyBriefHour: slot.$1,
                                        dailyBriefMinute: slot.$2,
                                      ),
                                    ),
                                  ),
                                ),
                                if (slot.$1 != 21) const SizedBox(width: 6),
                              ],
                            ],
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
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
    required this.todayList,
    required this.currentWeek,
    required this.glassAlpha,
  });

  final Timetable timetable;
  final List<ResolvedCourseOccurrence> todayList;
  final int currentWeek;
  final double glassAlpha;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final dark = cs.brightness == Brightness.dark;
    final now = DateTime.now();
    final previewItems = todayList.take(3).toList();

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
                padding: const EdgeInsets.all(13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${now.month}/${now.day} 周${kWeekdayShort[now.weekday - 1]}',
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
                          label: currentWeek > 0
                              ? '第$currentWeek周'
                              : timetable.termName,
                          backgroundColor: cs.primaryContainer,
                          foregroundColor: cs.onPrimaryContainer,
                        ),
                        const Spacer(),
                        Text(
                          '${todayList.length} 节',
                          style: AppTextStyle.caption2
                              .of(context, emphasized: true)
                              .copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    if (previewItems.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          '今日无课',
                          textAlign: TextAlign.center,
                          style: AppTextStyle.caption1
                              .of(context)
                              .copyWith(color: cs.onSurfaceVariant),
                        ),
                      )
                    else
                      for (final occ in previewItems)
                        Padding(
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
                                '${occ.startTime} ${occ.course.room}',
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
