import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../core/icons/app_glyphs.dart';
import '../core/models/schedule_models.dart';
import '../core/state/schedule_controller.dart';
import 'common_widgets.dart';

/// Displays all overlapping courses in the same time slot so users can inspect
/// or edit any of them.
void showConflictPickerSheet(
  BuildContext context, {
  required ScheduleController controller,
  required List<CourseItem> items,
  required int viewingWeek,
}) {
  final timetable = controller.activeTimetable;
  final dayLabel = items.isNotEmpty
      ? '周${kWeekdayShort[(items.first.day - 1).clamp(0, 6)]}'
      : '';

  showSheet<void>(
    context: context,
    builder: (ctx) {
      final cs = ctx.colorScheme;
      final sorted = List<CourseItem>.from(items)
        ..sort((a, b) {
          final aAct = isCourseActiveInWeek(a, viewingWeek) ? 0 : 1;
          final bAct = isCourseActiveInWeek(b, viewingWeek) ? 0 : 1;
          if (aAct != bAct) return aAct.compareTo(bAct);
          return a.startWeek.compareTo(b.startWeek);
        });

      return PrismScaffold(
        bar: PreferredSize(
          preferredSize: const Size.fromHeight(54),
          child: AppBar(
            title: Text('$dayLabel · ${sorted.length} 门'),
          ),
        ),
        body: Builder(
          builder: (bodyCtx) {
            final barInset = FloatingBarScope.of(bodyCtx) ?? sheetAppBarHeight;
            return ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                barInset + 10,
                16,
                MediaQuery.viewInsetsOf(bodyCtx).bottom + 28,
              ),
              children: [
                GroupedSection(
                  children: [
                    for (final item in sorted)
                      Builder(
                        builder: (rowCtx) {
                          final active = isCourseActiveInWeek(
                            item,
                            viewingWeek,
                          );
                          final range = resolveCourseTimeRange(
                            item,
                            timetable.nodes,
                          );
                          final accent = item.accentColor;
                          return PressSurface(
                            fill: Colors.transparent,
                            shape: const RoundedRectangleBorder(),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 13,
                            ),
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              showCourseDetailSheet(
                                context,
                                controller: controller,
                                item: item,
                                viewingWeek: viewingWeek,
                              );
                            },
                            child: Row(
                              children: [
                                Container(
                                  width: 4.5,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: active
                                        ? accent
                                        : cs.onSurfaceVariant.withValues(
                                            alpha: 0.30,
                                          ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              item.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTextStyle.subheadline
                                                  .of(rowCtx, emphasized: true)
                                                  .copyWith(
                                                    color: active
                                                        ? cs.onSurface
                                                        : cs.onSurfaceVariant,
                                                  ),
                                            ),
                                          ),
                                          if (!active) ...[
                                            const SizedBox(width: 6),
                                            PillBadge(
                                              label:
                                                  '${item.startWeek}-${item.endWeek}周',
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        [
                                          '${item.startNode}-${item.endNode}节',
                                          '${range.start}–${range.end}',
                                          if (item.room.isNotEmpty) item.room,
                                          if (item.teacher.isNotEmpty)
                                            item.teacher,
                                        ].join(' · '),
                                        style: AppTextStyle.caption1
                                            .of(rowCtx)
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
                                const SizedBox(width: 6),
                                GlyphIcon(
                                  Glyphs.chevronForward,
                                  size: 14,
                                  color: cs.onSurfaceVariant,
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
          },
        ),
      );
    },
  );
}

/// Displays course details in a stacked optical `showSheet` drawer with inline
/// reminder toggle and zero duplicate headers.
void showCourseDetailSheet(
  BuildContext context, {
  required ScheduleController controller,
  required CourseItem item,
  required int viewingWeek,
}) {
  final timetable = controller.activeTimetable;
  final range = resolveCourseTimeRange(item, timetable.nodes);
  final dayLabel = '周${kWeekdayShort[(item.day - 1).clamp(0, 6)]}';
  final isActiveThisWeek = isCourseActiveInWeek(item, viewingWeek);
  var reminderOn = item.reminderEnabled;

  showSheet<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final cs = ctx.colorScheme;
        final accent = item.accentColor;

        return PrismScaffold(
          bar: PreferredSize(
            preferredSize: const Size.fromHeight(54),
            child: AppBar(
              title: const SizedBox.shrink(),
              actions: [
                SmallActionButton(
                  glyph: Glyphs.copy,
                  onPressed: () {
                    controller.duplicateCourse(item);
                    Navigator.of(ctx).pop();
                  },
                ),
                const SizedBox(width: 6),
                SmallActionButton(
                  glyph: AppGlyphs.trash,
                  destructive: true,
                  onPressed: () {
                    controller.deleteCourse(item.id);
                    Navigator.of(ctx).pop();
                  },
                ),
                const SizedBox(width: 6),
                SmallActionButton(
                  label: '编辑',
                  primary: true,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    showCourseEditorSheet(
                      context,
                      controller: controller,
                      initial: item.copyWith(reminderEnabled: reminderOn),
                    );
                  },
                ),
                const SizedBox(width: 12),
              ],
            ),
          ),
          body: Builder(
            builder: (bodyCtx) {
              final barInset =
                  FloatingBarScope.of(bodyCtx) ?? sheetAppBarHeight;
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  barInset + 8,
                  16,
                  MediaQuery.viewInsetsOf(bodyCtx).bottom + 28,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionCard(
                      padding: const EdgeInsets.all(16),
                      glowColor: accent,
                      child: Row(
                        children: [
                          Container(
                            width: 5,
                            height: 46,
                            decoration: BoxDecoration(
                              color: accent,
                              borderRadius: BorderRadius.circular(5),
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
                                        item.name,
                                        style: AppTextStyle.title3
                                            .of(bodyCtx, emphasized: true)
                                            .copyWith(color: cs.onSurface),
                                      ),
                                    ),
                                    if (!isActiveThisWeek) ...[
                                      const SizedBox(width: 8),
                                      PillBadge(
                                        label: '非第$viewingWeek周',
                                        backgroundColor: cs.warningContainer,
                                        foregroundColor: cs.onWarningContainer,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '$dayLabel · 第 ${item.startNode}–${item.endNode} 节 · ${range.start}–${range.end}',
                                  style: AppTextStyle.footnote
                                      .of(bodyCtx)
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
                    const SizedBox(height: 12),
                    GroupedSection(
                      children: [
                        if (item.room.isNotEmpty)
                          _detailRow(
                            bodyCtx,
                            glyph: AppGlyphs.location,
                            label: '教室',
                            value: item.room,
                          ),
                        if (item.teacher.isNotEmpty)
                          _detailRow(
                            bodyCtx,
                            glyph: AppGlyphs.teacher,
                            label: '教师',
                            value: item.teacher,
                          ),
                        _detailRow(
                          bodyCtx,
                          glyph: AppGlyphs.repeat,
                          label: '周次',
                          value: item.hasCustomWeeks
                              ? item.weekTypeLabel
                              : '第 ${item.startWeek}–${item.endWeek} 周 · ${item.weekTypeLabel}',
                        ),
                        if (item.note.isNotEmpty)
                          _detailRow(
                            bodyCtx,
                            glyph: AppGlyphs.note,
                            label: '备注',
                            value: item.note,
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 9,
                          ),
                          child: Row(
                            children: [
                              GlyphIcon(
                                AppGlyphs.bell,
                                size: 16,
                                color: cs.onSurfaceVariant,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  '课前提醒',
                                  style: AppTextStyle.subheadline
                                      .of(bodyCtx)
                                      .copyWith(color: cs.onSurfaceVariant),
                                ),
                              ),
                              Switch(
                                value: reminderOn,
                                onChanged: (v) {
                                  HapticFeedback.selectionClick();
                                  setSheetState(() => reminderOn = v);
                                  controller.saveCourse(
                                    item.copyWith(reminderEnabled: v),
                                  );
                                },
                                semanticLabel: '课前提醒',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    ),
  );
}

Widget _detailRow(
  BuildContext context, {
  required Glyph glyph,
  required String label,
  required String value,
}) {
  final cs = context.colorScheme;
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    child: Row(
      children: [
        GlyphIcon(glyph, size: 16, color: cs.onSurfaceVariant),
        const SizedBox(width: 9),
        Text(
          label,
          style: AppTextStyle.subheadline
              .of(context)
              .copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTextStyle.subheadline
                .of(context, emphasized: true)
                .copyWith(
                  color: cs.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
        ),
      ],
    ),
  );
}

/// Full WakeUp-style course creator & editor sheet.
void showCourseEditorSheet(
  BuildContext context, {
  required ScheduleController controller,
  CourseItem? initial,
  int? presetDay,
  int? presetStartNode,
}) {
  final timetable = controller.activeTimetable;
  final nameCtrl = TextEditingController(text: initial?.name ?? '');
  final roomCtrl = TextEditingController(text: initial?.room ?? '');
  final teacherCtrl = TextEditingController(text: initial?.teacher ?? '');
  final noteCtrl = TextEditingController(text: initial?.note ?? '');

  var day = initial?.day ?? presetDay ?? DateTime.now().weekday;
  var startNode = (initial?.startNode ?? presetStartNode ?? 1)
      .clamp(1, timetable.nodeCount);
  var endNode = (startNode + (initial?.step ?? 2) - 1)
      .clamp(startNode, timetable.nodeCount);
  var startWeek = (initial?.startWeek ?? 1).clamp(1, timetable.maxWeek);
  var endWeek = (initial?.endWeek ?? timetable.maxWeek)
      .clamp(startWeek, timetable.maxWeek);
  var customWeeks = Set<int>.from(initial?.customWeeks ?? const <int>[]);
  var weekType = customWeeks.isNotEmpty ? 3 : (initial?.weekType ?? 0);
  var colorIdx =
      initial?.colorIdx ?? (timetable.items.length % kCoursePalette.length);
  var reminderEnabled = initial?.reminderEnabled ?? true;

  Set<int> expandCurrentWeeks() {
    final out = <int>{};
    for (var w = startWeek; w <= endWeek; w++) {
      if (weekType == 1 && w.isEven) continue;
      if (weekType == 2 && w.isOdd) continue;
      out.add(w);
    }
    return out;
  }

  showSheet<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final cs = ctx.colorScheme;
        final isEditing = initial != null;

        return PrismScaffold(
          bar: PreferredSize(
            preferredSize: const Size.fromHeight(54),
            child: AppBar(
              title: Text(isEditing ? '编辑课程' : '添加课程'),
              actions: [
                SmallActionButton(
                  label: '保存',
                  primary: true,
                  onPressed: () {
                    final name = nameCtrl.text.trim();
                    if (name.isEmpty) {
                      controller.notify('请填写课程名称', level: BannerLevel.warning);
                      return;
                    }
                    final isCustom = weekType == 3;
                    final sortedCustom = isCustom
                        ? (customWeeks.toList()..sort())
                        : const <int>[];
                    if (isCustom && sortedCustom.isEmpty) {
                      controller.notify('请至少选择一个上课周次', level: BannerLevel.warning);
                      return;
                    }
                    final item = CourseItem(
                      id: initial?.id ?? 0,
                      name: name,
                      room: roomCtrl.text.trim(),
                      teacher: teacherCtrl.text.trim(),
                      day: day,
                      startNode: startNode,
                      step: (endNode - startNode + 1).clamp(1, kMaxNodes),
                      startWeek: isCustom ? sortedCustom.first : startWeek,
                      endWeek: isCustom ? sortedCustom.last : endWeek,
                      weekType: isCustom ? 0 : weekType,
                      customWeeks: sortedCustom,
                      colorIdx: colorIdx,
                      note: noteCtrl.text.trim(),
                      reminderEnabled: reminderEnabled,
                    );
                    controller.saveCourse(item);
                    controller.notify(
                      isEditing ? '已更新「$name」' : '已添加「$name」',
                      level: BannerLevel.success,
                    );
                    Navigator.of(ctx).pop();
                  },
                ),
                const SizedBox(width: 12),
              ],
            ),
          ),
          body: Builder(
            builder: (bodyCtx) => ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                (FloatingBarScope.of(bodyCtx) ?? sheetAppBarHeight) + 10,
                16,
                MediaQuery.viewInsetsOf(bodyCtx).bottom + 28,
              ),
              children: [
                // Basic fields
                SectionCard(
                  padding: const EdgeInsets.all(14),
                  glowColor: kCoursePalette[colorIdx % kCoursePalette.length],
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(hintText: '课程名称'),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: roomCtrl,
                              decoration: const InputDecoration(hintText: '教室'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: teacherCtrl,
                              decoration: const InputDecoration(hintText: '教师'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: noteCtrl,
                        decoration: const InputDecoration(hintText: '备注'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Weekday & periods
                SectionCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          for (var d = 1; d <= 7; d++)
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(right: d < 7 ? 5 : 0),
                                child: GestureDetector(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setSheetState(() => day = d);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    height: 36,
                                    decoration: ShapeDecoration(
                                      color: day == d
                                          ? cs.primary
                                          : ctx.raisedSurfaceLevel.colorOf(cs),
                                      shape: AppShape.md,
                                    ),
                                    child: Center(
                                      child: Text(
                                        kWeekdayShort[d - 1],
                                        style: AppTextStyle.caption1
                                            .of(ctx, emphasized: true)
                                            .copyWith(
                                              color: day == d
                                                  ? cs.onPrimary
                                                  : cs.onSurface,
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      StepperRow(
                        label: '开始',
                        valueText: '第 $startNode 节',
                        canDecrement: startNode > 1,
                        canIncrement: startNode < timetable.nodeCount,
                        onDecrement: () => setSheetState(() {
                          startNode--;
                        }),
                        onIncrement: () => setSheetState(() {
                          startNode++;
                          if (endNode < startNode) endNode = startNode;
                        }),
                      ),
                      StepperRow(
                        label: '结束',
                        valueText: '第 $endNode 节',
                        canDecrement: endNode > startNode,
                        canIncrement: endNode < timetable.nodeCount,
                        onDecrement: () => setSheetState(() => endNode--),
                        onIncrement: () => setSheetState(() => endNode++),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Weeks & parity (contiguous range or custom non-contiguous set)
                SectionCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SegmentedControl<int>(
                          value: weekType,
                          segments: const [
                            (0, '全周'),
                            (1, '单周'),
                            (2, '双周'),
                            (3, '自选'),
                          ],
                          onChanged: (v) {
                            HapticFeedback.selectionClick();
                            setSheetState(() {
                              if (v == 3 && customWeeks.isEmpty) {
                                customWeeks = expandCurrentWeeks();
                              }
                              weekType = v;
                            });
                          },
                        ),
                      ),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: weekType == 3
                            ? Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (var w = 1; w <= timetable.maxWeek; w++)
                                    GestureDetector(
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        setSheetState(() {
                                          if (!customWeeks.remove(w)) {
                                            customWeeks.add(w);
                                          }
                                        });
                                      },
                                      child: AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 140,
                                        ),
                                        width: 42,
                                        height: 34,
                                        decoration: ShapeDecoration(
                                          color: customWeeks.contains(w)
                                              ? cs.primary
                                              : ctx.raisedSurfaceLevel.colorOf(
                                                  cs,
                                                ),
                                          shape: AppShape.md,
                                        ),
                                        child: Center(
                                          child: Text(
                                            '$w',
                                            style: AppTextStyle.caption1
                                                .of(ctx, emphasized: true)
                                                .copyWith(
                                                  color: customWeeks.contains(w)
                                                      ? cs.onPrimary
                                                      : cs.onSurface,
                                                  fontFeatures: const [
                                                    FontFeature.tabularFigures(),
                                                  ],
                                                ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              )
                            : Column(
                                children: [
                                  StepperRow(
                                    label: '起始周',
                                    valueText: '第 $startWeek 周',
                                    canDecrement: startWeek > 1,
                                    canIncrement: startWeek < timetable.maxWeek,
                                    onDecrement: () =>
                                        setSheetState(() => startWeek--),
                                    onIncrement: () => setSheetState(() {
                                      startWeek++;
                                      if (endWeek < startWeek) {
                                        endWeek = startWeek;
                                      }
                                    }),
                                  ),
                                  StepperRow(
                                    label: '结束周',
                                    valueText: '第 $endWeek 周',
                                    canDecrement: endWeek > startWeek,
                                    canIncrement: endWeek < timetable.maxWeek,
                                    onDecrement: () =>
                                        setSheetState(() => endWeek--),
                                    onIncrement: () =>
                                        setSheetState(() => endWeek++),
                                  ),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Palette & reminder
                SectionCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (var i = 0; i < kCoursePalette.length; i++)
                            ElasticPress(
                              child: GestureDetector(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setSheetState(() => colorIdx = i);
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: kCoursePalette[i],
                                    shape: BoxShape.circle,
                                    border: colorIdx == i
                                        ? Border.all(
                                            color: cs.onSurface,
                                            width: 2.4,
                                          )
                                        : null,
                                    boxShadow: colorIdx == i
                                        ? [
                                            BoxShadow(
                                              color: kCoursePalette[i]
                                                  .withValues(alpha: 0.45),
                                              blurRadius: 10,
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: colorIdx == i
                                      ? const Center(
                                          child: GlyphIcon(
                                            Glyphs.check,
                                            size: 16,
                                            color: Colors.white,
                                          ),
                                        )
                                      : null,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '课前提醒',
                              style: AppTextStyle.subheadline
                                  .of(ctx, emphasized: true)
                                  .copyWith(color: cs.onSurface),
                            ),
                          ),
                          Switch(
                            value: reminderEnabled,
                            onChanged: (v) {
                              HapticFeedback.selectionClick();
                              setSheetState(() => reminderEnabled = v);
                            },
                            semanticLabel: '课前提醒',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  ).whenComplete(() {
    nameCtrl.dispose();
    roomCtrl.dispose();
    teacherCtrl.dispose();
    noteCtrl.dispose();
  });
}

/// Multi-timetable switcher and manager sheet.
void showTimetableManagerSheet(
  BuildContext context, {
  required ScheduleController controller,
}) {
  final newNameCtrl = TextEditingController();
  var withDemo = false;

  showSheet<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final cs = ctx.colorScheme;
        final tables = controller.timetables;
        final activeId = controller.activeTimetable.id;

        return PrismScaffold(
          bar: PreferredSize(
            preferredSize: const Size.fromHeight(54),
            child: AppBar(
              title: const Text('多课表'),
              actions: [
                SmallActionButton(
                  label: '导入导出',
                  glyph: AppGlyphs.importDoc,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    showImportExportSheet(context, controller: controller);
                  },
                ),
                const SizedBox(width: 12),
              ],
            ),
          ),
          body: Builder(
            builder: (bodyCtx) => ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                (FloatingBarScope.of(bodyCtx) ?? sheetAppBarHeight) + 10,
                16,
                MediaQuery.viewInsetsOf(bodyCtx).bottom + 28,
              ),
              children: [
                GroupedSection(
                  children: [
                    for (final tb in tables)
                      PressSurface(
                        fill: Colors.transparent,
                        shape: const RoundedRectangleBorder(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        onPressed: () {
                          controller.selectTimetable(tb.id);
                          Navigator.of(ctx).pop();
                        },
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: tb.id == activeId
                                    ? cs.primary
                                    : cs.onSurfaceVariant.withValues(
                                        alpha: 0.25,
                                      ),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tb.termName,
                                    style: AppTextStyle.subheadline
                                        .of(ctx, emphasized: tb.id == activeId)
                                        .copyWith(color: cs.onSurface),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${tb.items.length} 节 · ${tb.maxWeek} 周',
                                    style: AppTextStyle.caption2
                                        .of(ctx)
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
                            SmallActionButton(
                              glyph: Glyphs.copy,
                              onPressed: () {
                                controller.duplicateTimetable(tb.id);
                                setSheetState(() {});
                              },
                            ),
                            if (tables.length > 1) ...[
                              const SizedBox(width: 6),
                              SmallActionButton(
                                glyph: AppGlyphs.trash,
                                destructive: true,
                                onPressed: () {
                                  controller.deleteTimetable(tb.id);
                                  setSheetState(() {});
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                SectionCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: newNameCtrl,
                        decoration: const InputDecoration(
                          hintText: '新建课表名称',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '填充示例课程',
                              style: AppTextStyle.footnote
                                  .of(ctx, emphasized: true)
                                  .copyWith(color: cs.onSurface),
                            ),
                          ),
                          Switch(
                            value: withDemo,
                            onChanged: (v) => setSheetState(() => withDemo = v),
                            semanticLabel: '填充示例课程',
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      FilledButton(
                        onPressed: () {
                          final name = newNameCtrl.text.trim();
                          controller.createTimetable(
                            termName: name.isEmpty ? '新学期课表' : name,
                            withDemoCourses: withDemo,
                          );
                          Navigator.of(ctx).pop();
                        },
                        child: const Text('创建并切换'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  ).whenComplete(newNameCtrl.dispose);
}

/// Interactive week selector sheet with clean typographic week numerals.
void showWeekPickerSheet(
  BuildContext context, {
  required Timetable timetable,
  required int selectedWeek,
  required int currentWeek,
  required ValueChanged<int> onSelectWeek,
}) {
  showSheet<void>(
    context: context,
    builder: (ctx) {
      final cs = ctx.colorScheme;
      return PrismScaffold(
        bar: PreferredSize(
          preferredSize: const Size.fromHeight(54),
          child: AppBar(
            title: const Text('选择周次'),
            actions: [
              if (currentWeek > 0 && currentWeek != selectedWeek)
                SmallActionButton(
                  label: '回第$currentWeek周',
                  primary: true,
                  onPressed: () {
                    onSelectWeek(currentWeek);
                    Navigator.of(ctx).pop();
                  },
                ),
              const SizedBox(width: 12),
            ],
          ),
        ),
        body: Builder(
          builder: (bodyCtx) => GridView.builder(
            padding: EdgeInsets.fromLTRB(
              16,
              (FloatingBarScope.of(bodyCtx) ?? sheetAppBarHeight) + 10,
              16,
              MediaQuery.viewInsetsOf(bodyCtx).bottom + 28,
            ),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1.25,
            ),
            itemCount: timetable.maxWeek,
            itemBuilder: (ctx, index) {
              final week = index + 1;
              final count = timetable.items
                  .where((c) => isCourseActiveInWeek(c, week))
                  .length;
              final isSel = week == selectedWeek;
              final isCur = week == currentWeek;
              return ElasticPress(
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onSelectWeek(week);
                    Navigator.of(ctx).pop();
                  },
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: isSel
                          ? cs.primary
                          : isCur
                          ? cs.primaryContainer
                          : ctx.raisedSurfaceLevel.colorOf(cs),
                      shape: AppShape.md,
                    ),
                    child: Stack(
                      children: [
                        if (isCur)
                          Positioned(
                            top: 7,
                            right: 7,
                            child: Container(
                              width: 5.5,
                              height: 5.5,
                              decoration: BoxDecoration(
                                color: isSel ? cs.onPrimary : cs.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$week',
                                style: AppTextStyle.headline
                                    .of(ctx, emphasized: true)
                                    .copyWith(
                                      color: isSel
                                          ? cs.onPrimary
                                          : isCur
                                          ? cs.onPrimaryContainer
                                          : cs.onSurface,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                '$count节',
                                style: AppTextStyle.caption2
                                    .of(ctx)
                                    .copyWith(
                                      color: isSel
                                          ? cs.onPrimary.withValues(alpha: 0.82)
                                          : cs.onSurfaceVariant,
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
              );
            },
          ),
        ),
      );
    },
  );
}

/// WakeUp `.wakeup_schedule` / `.ics` / JSON bidirectional Import & Export sheet.
void showImportExportSheet(
  BuildContext context, {
  required ScheduleController controller,
  String initialTab = 'import',
  String? initialImportText,
}) {
  final importCtrl = TextEditingController(text: initialImportText ?? '');
  var mode = initialTab; // import | export
  var importAsNew = true;
  var exportFmt = 'wakeup'; // wakeup | ics | json

  showSheet<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final cs = ctx.colorScheme;
        final exportPreview = mode == 'export'
            ? controller.exportActive(exportFmt)
            : '';

        return PrismScaffold(
          bar: PreferredSize(
            preferredSize: const Size.fromHeight(54),
            child: AppBar(
              title: const Text('导入导出'),
              actions: [
                if (mode == 'import') ...[
                  if (controller.isAndroidBridgeSupported) ...[
                    SmallActionButton(
                      label: '选文件',
                      glyph: AppGlyphs.importDoc,
                      onPressed: () async {
                        final picked = await controller.pickScheduleFile();
                        if (picked != null && picked.content.isNotEmpty) {
                          importCtrl.text = picked.content;
                          setSheetState(() {});
                          controller.notify(
                            '已读取 ${picked.name}',
                            level: BannerLevel.info,
                          );
                        }
                      },
                    ),
                    const SizedBox(width: 6),
                  ],
                  SmallActionButton(
                    label: '粘贴',
                    glyph: Glyphs.paste,
                    onPressed: () async {
                      final data = await Clipboard.getData(
                        Clipboard.kTextPlain,
                      );
                      if (data?.text != null && data!.text!.isNotEmpty) {
                        importCtrl.text = data.text!;
                        setSheetState(() {});
                      }
                    },
                  ),
                ] else
                  SmallActionButton(
                    label: '复制',
                    glyph: Glyphs.copy,
                    primary: true,
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: exportPreview),
                      );
                      controller.notify(
                        '已复制到剪贴板',
                        level: BannerLevel.success,
                      );
                    },
                  ),
                const SizedBox(width: 12),
              ],
            ),
          ),
          body: Builder(
            builder: (bodyCtx) => Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                (FloatingBarScope.of(bodyCtx) ?? sheetAppBarHeight) + 10,
                16,
                MediaQuery.viewInsetsOf(bodyCtx).bottom + 24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedControl<String>(
                    value: mode,
                    segments: const [
                      ('import', '导入'),
                      ('export', '导出'),
                    ],
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      setSheetState(() => mode = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  if (mode == 'import') ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '新建为独立课表',
                            style: AppTextStyle.footnote
                                .of(ctx, emphasized: true)
                                .copyWith(color: cs.onSurface),
                          ),
                        ),
                        Switch(
                          value: importAsNew,
                          onChanged: (v) =>
                              setSheetState(() => importAsNew = v),
                          semanticLabel: '新建为独立课表',
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: TextField(
                        controller: importCtrl,
                        maxLines: null,
                        expands: true,
                        decoration: const InputDecoration(
                          hintText: '粘贴课表内容',
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () {
                        final text = importCtrl.text.trim();
                        if (text.isEmpty) {
                          controller.notify(
                            '请先粘贴课表内容',
                            level: BannerLevel.warning,
                          );
                          return;
                        }
                        try {
                          controller.importFromText(
                            text,
                            asNewTimetable: importAsNew,
                          );
                          Navigator.of(ctx).pop();
                        } catch (e) {
                          controller.notify(
                            e.toString().replaceFirst('FormatException: ', ''),
                            level: BannerLevel.error,
                          );
                        }
                      },
                      child: const Text('导入'),
                    ),
                  ] else ...[
                    Row(
                      children: [
                        for (final fmt in [
                          ('wakeup', 'WakeUp'),
                          ('ics', 'ICS'),
                          ('json', 'JSON'),
                        ]) ...[
                          Expanded(
                            child: ChoiceTile(
                              label: fmt.$2,
                              compact: true,
                              selected: exportFmt == fmt.$1,
                              onPressed: () =>
                                  setSheetState(() => exportFmt = fmt.$1),
                            ),
                          ),
                          if (fmt.$1 != 'json') const SizedBox(width: 6),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: SectionCard(
                        padding: const EdgeInsets.all(12),
                        child: SingleChildScrollView(
                          child: SelectableText(
                            exportPreview,
                            style: AppTextStyle.caption2
                                .of(ctx)
                                .copyWith(
                                  color: cs.onSurfaceVariant,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    ),
  ).whenComplete(importCtrl.dispose);
}

/// Period/Node Time Table editor with one-tap university schedule presets.
void showNodeTimesEditorSheet(
  BuildContext context, {
  required ScheduleController controller,
}) {
  final cur = controller.activeTimetable;
  var nodeCount = cur.nodeCount;
  var nodes = List<ScheduleNode>.generate(
    kMaxNodes,
    (i) => i < cur.nodes.length ? cur.nodes[i] : kDefaultNodes[i],
  );
  final startCtrls = [
    for (final n in nodes) TextEditingController(text: n.start),
  ];
  final endCtrls = [
    for (final n in nodes) TextEditingController(text: n.end),
  ];

  void applyPreset(List<ScheduleNode> preset) {
    for (var i = 0; i < preset.length && i < kMaxNodes; i++) {
      startCtrls[i].text = preset[i].start;
      endCtrls[i].text = preset[i].end;
    }
  }

  showSheet<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final cs = ctx.colorScheme;
        return PrismScaffold(
          bar: PreferredSize(
            preferredSize: const Size.fromHeight(54),
            child: AppBar(
              title: const Text('作息时间'),
              actions: [
                SmallActionButton(
                  label: '保存',
                  primary: true,
                  onPressed: () {
                    final updated = [
                      for (var i = 0; i < nodeCount; i++)
                        ScheduleNode(
                          node: i + 1,
                          start: padHhMm(
                            startCtrls[i].text,
                            kDefaultNodes[i].start,
                          ),
                          end: padHhMm(endCtrls[i].text, kDefaultNodes[i].end),
                        ),
                    ];
                    controller.updateActiveTimetable(
                      (t) => t.copyWith(nodeCount: nodeCount, nodes: updated),
                    );
                    controller.notify('已保存作息时间', level: BannerLevel.success);
                    Navigator.of(ctx).pop();
                  },
                ),
                const SizedBox(width: 12),
              ],
            ),
          ),
          body: Builder(
            builder: (bodyCtx) => ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                (FloatingBarScope.of(bodyCtx) ?? sheetAppBarHeight) + 10,
                16,
                MediaQuery.viewInsetsOf(bodyCtx).bottom + 28,
              ),
              children: [
                SectionCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: ChoiceTile(
                              label: '08:00',
                              compact: true,
                              onPressed: () => setSheetState(
                                () => applyPreset(kDefaultNodes),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: ChoiceTile(
                              label: '08:20',
                              compact: true,
                              onPressed: () => setSheetState(
                                () => applyPreset(kUniversityCompactNodes),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: ChoiceTile(
                              label: '08:30',
                              compact: true,
                              onPressed: () => setSheetState(
                                () => applyPreset(kMorning830Nodes),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      StepperRow(
                        label: '每日节数',
                        valueText: '$nodeCount 节',
                        canDecrement: nodeCount > 6,
                        canIncrement: nodeCount < kMaxNodes,
                        onDecrement: () => setSheetState(() => nodeCount--),
                        onIncrement: () => setSheetState(() => nodeCount++),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                GroupedSection(
                  children: [
                    for (var i = 0; i < nodeCount; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 28,
                              child: Text(
                                '${i + 1}',
                                textAlign: TextAlign.center,
                                style: AppTextStyle.footnote
                                    .of(ctx, emphasized: true)
                                    .copyWith(
                                      color: cs.onSurfaceVariant,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: TextField(
                                controller: startCtrls[i],
                                decoration: const InputDecoration(
                                  hintText: '08:00',
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              child: Text(
                                '–',
                                style: AppTextStyle.footnote
                                    .of(ctx)
                                    .copyWith(color: cs.onSurfaceVariant),
                              ),
                            ),
                            Expanded(
                              child: TextField(
                                controller: endCtrls[i],
                                decoration: const InputDecoration(
                                  hintText: '08:45',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  ).whenComplete(() {
    for (final c in startCtrls) {
      c.dispose();
    }
    for (final c in endCtrls) {
      c.dispose();
    }
  });
}

/// Single-day holiday (off) and make-up day (remap weekday) manager sheet.
void showDateOverridesSheet(
  BuildContext context, {
  required ScheduleController controller,
}) {
  final today = controller.now;
  final tomorrow = today.add(const Duration(days: 1));
  final dateCtrl = TextEditingController(text: formatDateStr(today));
  final labelCtrl = TextEditingController();
  var isHolidayOff = true;
  var remapWeekday = 1;

  showSheet<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final cs = ctx.colorScheme;
        final overrides = controller.activeTimetable.dateOverrides;
        final sortedKeys = overrides.keys.toList()..sort();

        return PrismScaffold(
          bar: const PreferredSize(
            preferredSize: Size.fromHeight(54),
            child: AppBar(title: Text('调休与停课')),
          ),
          body: Builder(
            builder: (bodyCtx) => ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                (FloatingBarScope.of(bodyCtx) ?? sheetAppBarHeight) + 10,
                16,
                MediaQuery.viewInsetsOf(bodyCtx).bottom + 28,
              ),
              children: [
                SectionCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: ChoiceTile(
                              label: '今天',
                              compact: true,
                              selected:
                                  normalizeDateStr(dateCtrl.text) ==
                                  formatDateStr(today),
                              onPressed: () => setSheetState(
                                () => dateCtrl.text = formatDateStr(today),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: ChoiceTile(
                              label: '明天',
                              compact: true,
                              selected:
                                  normalizeDateStr(dateCtrl.text) ==
                                  formatDateStr(tomorrow),
                              onPressed: () => setSheetState(
                                () => dateCtrl.text = formatDateStr(tomorrow),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: dateCtrl,
                              decoration: const InputDecoration(
                                hintText: 'YYYY-MM-DD',
                              ),
                              onChanged: (_) => setSheetState(() {}),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: labelCtrl,
                              decoration: const InputDecoration(hintText: '备注'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SegmentedControl<bool>(
                        value: isHolidayOff,
                        segments: const [
                          (true, '停课放假'),
                          (false, '调休补课'),
                        ],
                        onChanged: (v) {
                          HapticFeedback.selectionClick();
                          setSheetState(() => isHolidayOff = v);
                        },
                      ),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: isHolidayOff
                            ? const SizedBox.shrink()
                            : Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Row(
                                  children: [
                                    for (var d = 1; d <= 7; d++)
                                      Expanded(
                                        child: Padding(
                                          padding: EdgeInsets.only(
                                            right: d < 7 ? 5 : 0,
                                          ),
                                          child: GestureDetector(
                                            onTap: () {
                                              HapticFeedback.selectionClick();
                                              setSheetState(
                                                () => remapWeekday = d,
                                              );
                                            },
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 150,
                                              ),
                                              height: 34,
                                              decoration: ShapeDecoration(
                                                color: remapWeekday == d
                                                    ? cs.primary
                                                    : ctx.raisedSurfaceLevel
                                                        .colorOf(cs),
                                                shape: AppShape.md,
                                              ),
                                              child: Center(
                                                child: Text(
                                                  kWeekdayShort[d - 1],
                                                  style: AppTextStyle.caption1
                                                      .of(ctx, emphasized: true)
                                                      .copyWith(
                                                        color:
                                                            remapWeekday == d
                                                            ? cs.onPrimary
                                                            : cs.onSurface,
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
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () {
                          final norm = normalizeDateStr(dateCtrl.text);
                          if (norm.isEmpty) {
                            controller.notify(
                              '日期格式请使用 YYYY-MM-DD',
                              level: BannerLevel.warning,
                            );
                            return;
                          }
                          controller.setDateOverride(
                            norm,
                            ScheduleDateOverride(
                              isHolidayOff: isHolidayOff,
                              remapToWeekday: isHolidayOff
                                  ? null
                                  : remapWeekday,
                              label: labelCtrl.text.trim(),
                            ),
                          );
                          labelCtrl.clear();
                          setSheetState(() {});
                        },
                        child: const Text('添加'),
                      ),
                    ],
                  ),
                ),
                if (sortedKeys.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  GroupedSection(
                    children: [
                      for (final key in sortedKeys)
                        Builder(
                          builder: (rowCtx) {
                            final ov = overrides[key]!;
                            final summary = ov.isHolidayOff
                                ? '停课'
                                : '上周${kWeekdayShort[((ov.remapToWeekday ?? 1) - 1).clamp(0, 6)]}课';
                            final desc = ov.label.isNotEmpty
                                ? '$summary · ${ov.label}'
                                : summary;
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          key,
                                          style: AppTextStyle.subheadline
                                              .of(rowCtx, emphasized: true)
                                              .copyWith(
                                                color: cs.onSurface,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          desc,
                                          style: AppTextStyle.caption1
                                              .of(rowCtx)
                                              .copyWith(
                                                color: cs.onSurfaceVariant,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SmallActionButton(
                                    glyph: AppGlyphs.trash,
                                    destructive: true,
                                    onPressed: () {
                                      controller.removeDateOverride(key);
                                      setSheetState(() {});
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    ),
  ).whenComplete(() {
    dateCtrl.dispose();
    labelCtrl.dispose();
  });
}
