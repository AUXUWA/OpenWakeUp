import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../core/glass/theme_controller.dart';
import '../core/icons/app_glyphs.dart';
import '../core/models/schedule_models.dart';
import '../core/state/schedule_controller.dart';
import '../core/update/ota_controller.dart';
import '../widgets/common_widgets.dart';
import '../widgets/course_sheets.dart';
import '../widgets/update_sheet.dart';

/// Bespoke OpenWakeUp Optical Liquid Glass Studio & Timetable Preferences.
class SettingsView extends StatefulWidget {
  const SettingsView({
    super.key,
    required this.controller,
    required this.theme,
    required this.ota,
  });

  final ScheduleController controller;
  final ThemeController theme;
  final OtaController ota;

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  final _startDateCtrl = TextEditingController();
  final _termNameCtrl = TextEditingController();
  String _boundTableId = '';

  @override
  void initState() {
    super.initState();
    _termNameCtrl.addListener(_onFieldChanged);
    _startDateCtrl.addListener(_onFieldChanged);
  }

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  void _syncFields(Timetable t) {
    if (_boundTableId == t.id) return;
    _boundTableId = t.id;
    _termNameCtrl.text = t.termName;
    _startDateCtrl.text = t.startDate;
  }

  @override
  void dispose() {
    _termNameCtrl.removeListener(_onFieldChanged);
    _startDateCtrl.removeListener(_onFieldChanged);
    _startDateCtrl.dispose();
    _termNameCtrl.dispose();
    super.dispose();
  }

  void _saveTermInfo(ScheduleController ctrl, Timetable timetable) {
    final norm = normalizeDateStr(_startDateCtrl.text);
    if (_startDateCtrl.text.trim().isNotEmpty && norm.isEmpty) {
      ctrl.notify('日期格式请使用 YYYY-MM-DD', level: BannerLevel.warning);
      return;
    }
    if (norm.isNotEmpty) _startDateCtrl.text = norm;
    ctrl.updateActiveTimetable(
      (t) => t.copyWith(
        termName: _termNameCtrl.text.trim().isEmpty
            ? t.termName
            : _termNameCtrl.text.trim(),
        startDate: norm.isNotEmpty ? norm : t.startDate,
      ),
    );
    ctrl.notify('已保存', level: BannerLevel.success);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final theme = widget.theme;
    final timetable = ctrl.activeTimetable;
    _syncFields(timetable);

    final cs = context.colorScheme;
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomInset = BottomInsetScope.of(context);

    final activeAccent = kAccentPresets.firstWhere(
      (p) => p.id == theme.accentId,
      orElse: () => kAccentPresets.first,
    );

    final isTermDirty =
        _termNameCtrl.text.trim() != timetable.termName ||
        _startDateCtrl.text.trim() != timetable.startDate;

    return ListView(
      padding: EdgeInsets.fromLTRB(16, topPad + 6, 16, bottomInset + 24),
      children: [
        // 1. Optical Liquid Glass Studio
        AnimatedEntrance(
          child: SectionCard(
            padding: const EdgeInsets.all(16),
            glowColor: cs.primary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeader(
                  title: '液态玻璃',
                  glyph: AppGlyphs.settings,
                  trailing:
                      (theme.frameGateDowngraded ||
                          theme.frameGateSteppedStandard)
                      ? SmallActionButton(
                          label: '重试极光',
                          onPressed: theme.resetFrameGate,
                        )
                      : null,
                ),
                const SizedBox(height: 12),
                const GlassPreviewStrip(),
                const SizedBox(height: 12),
                _CompactSegmentedBar<LiquidGlassMode>(
                  value: theme.requestedGlassMode,
                  segments: const [
                    (LiquidGlassMode.ultra, '极光'),
                    (LiquidGlassMode.standard, '标准'),
                    (LiquidGlassMode.off, '关闭'),
                  ],
                  onChanged: theme.setGlassMode,
                ),
                const SizedBox(height: 8),
                _CompactSegmentedBar<ThemeMode>(
                  value: theme.themeMode,
                  segments: const [
                    (ThemeMode.system, '自动'),
                    (ThemeMode.dark, '深色'),
                    (ThemeMode.light, '浅色'),
                  ],
                  onChanged: theme.setThemeMode,
                ),
                const SizedBox(height: 8),
                _CompactSegmentedBar<ColorStyle>(
                  value: theme.colorStyle,
                  segments: const [
                    (ColorStyle.vivid, '鲜明'),
                    (ColorStyle.tinted, '微醺'),
                    (ColorStyle.soft, '柔和'),
                    (ColorStyle.monochrome, '单色'),
                  ],
                  onChanged: theme.setColorStyle,
                ),
                const SizedBox(height: 14),
                Text(
                  activeAccent.label,
                  style: AppTextStyle.caption1
                      .of(context, emphasized: true)
                      .copyWith(color: cs.primary),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (final preset in kAccentPresets)
                      Expanded(
                        child: _AccentDot(
                          preset: preset,
                          selected: theme.accentId == preset.id,
                          onTap: () => theme.setAccentId(preset.id),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  theme.auroraPreset.label,
                  style: AppTextStyle.caption1
                      .of(context, emphasized: true)
                      .copyWith(color: cs.primary),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (var i = 0; i < kAuroraPresets.length; i++) ...[
                      Expanded(
                        child: _AuroraChip(
                          preset: kAuroraPresets[i],
                          selected: theme.auroraId == kAuroraPresets[i].id,
                          onTap: () => theme.setAuroraId(kAuroraPresets[i].id),
                        ),
                      ),
                      if (i < kAuroraPresets.length - 1)
                        const SizedBox(width: 6),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 2. OLED & Grid Visual Toggles
        GroupedSection(
          children: [
            _SettingToggle(
              title: '纯黑 OLED',
              value: theme.pureBlack,
              onChanged: theme.setPureBlack,
            ),
            _SettingToggle(
              title: '显示非本周课程',
              value: timetable.showNonCurrentWeek,
              onChanged: (v) => ctrl.updateActiveTimetable(
                (t) => t.copyWith(showNonCurrentWeek: v),
              ),
            ),
            _SettingToggle(
              title: '节次轴显示时间',
              value: timetable.showTimeOnGrid,
              onChanged: (v) => ctrl.updateActiveTimetable(
                (t) => t.copyWith(showTimeOnGrid: v),
              ),
            ),
            _SettingToggle(
              title: '显示周末',
              value: timetable.showWeekend,
              onChanged: (v) => ctrl.updateActiveTimetable(
                (t) => t.copyWith(showWeekend: v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 3. Term & Schedule Parameters
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(
                title: '课表',
                glyph: AppGlyphs.timetable,
                trailing: SmallActionButton(
                  label: '作息时间',
                  glyph: AppGlyphs.clock,
                  onPressed: () =>
                      showNodeTimesEditorSheet(context, controller: ctrl),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _termNameCtrl,
                      decoration: const InputDecoration(hintText: '学期名称'),
                      onSubmitted: (_) => _saveTermInfo(ctrl, timetable),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _startDateCtrl,
                      decoration: const InputDecoration(hintText: 'YYYY-MM-DD'),
                      onSubmitted: (_) => _saveTermInfo(ctrl, timetable),
                    ),
                  ),
                ],
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: isTermDirty
                    ? Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: FilledButton(
                          onPressed: () => _saveTermInfo(ctrl, timetable),
                          child: const Text('保存更改'),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(height: 6),
              StepperRow(
                label: '总周数',
                valueText: '${timetable.maxWeek} 周',
                canDecrement: timetable.maxWeek > 1,
                canIncrement: timetable.maxWeek < kMaxWeeks,
                onDecrement: () => ctrl.updateActiveTimetable(
                  (t) => t.copyWith(maxWeek: t.maxWeek - 1),
                ),
                onIncrement: () => ctrl.updateActiveTimetable(
                  (t) => t.copyWith(maxWeek: t.maxWeek + 1),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Text(
                    '格子高度',
                    style: AppTextStyle.footnote
                        .of(context, emphasized: true)
                        .copyWith(color: cs.onSurface),
                  ),
                  const Spacer(),
                  Text(
                    '${timetable.slotHeight.round()} dp',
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
                value: timetable.slotHeight,
                min: 44,
                max: 74,
                onChanged: (v) => ctrl.updateActiveTimetable(
                  (t) => t.copyWith(slotHeight: v),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ActionCardButton(
                      title: '导入导出',
                      glyph: AppGlyphs.importDoc,
                      primary: true,
                      onPressed: () => showImportExportSheet(
                        context,
                        controller: ctrl,
                        initialTab: 'import',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ActionCardButton(
                      title: '多课表',
                      glyph: AppGlyphs.layers,
                      onPressed: () => showTimetableManagerSheet(
                        context,
                        controller: ctrl,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 4. Version & GitHub Releases OTA
        _VersionUpdateCard(
          ota: widget.ota,
          onNotify: (msg, level) => ctrl.notify(msg, level: level),
        ),
      ],
    );
  }
}

class _VersionUpdateCard extends StatelessWidget {
  const _VersionUpdateCard({
    required this.ota,
    required this.onNotify,
  });

  final OtaController ota;
  final void Function(String msg, BannerLevel level) onNotify;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final version = ota.currentVersion.versionName;
    final hasUpdate = ota.hasUpdate;
    final checking = ota.stage == OtaStage.checking;
    final downloading = ota.stage == OtaStage.downloading;

    Future<void> handleAction() async {
      HapticFeedback.selectionClick();
      if (hasUpdate || downloading || ota.stage == OtaStage.readyToInstall) {
        showUpdateSheet(context, ota: ota, onNotify: onNotify);
        return;
      }
      final found = await ota.checkForUpdate(silent: false);
      if (!context.mounted) return;
      if (found) {
        showUpdateSheet(context, ota: ota, onNotify: onNotify);
      } else if (ota.stage == OtaStage.error && ota.errorMessage != null) {
        onNotify(ota.errorMessage!, BannerLevel.warning);
      } else {
        onNotify('已是最新版本', BannerLevel.success);
      }
    }

    return GroupedSection(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          child: Row(
            children: [
              Text(
                'OpenWakeUp',
                style: AppTextStyle.subheadline
                    .of(context, emphasized: true)
                    .copyWith(color: cs.onSurface),
              ),
              const SizedBox(width: 8),
              Text(
                'v$version',
                style: AppTextStyle.caption1
                    .of(context)
                    .copyWith(
                      color: cs.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
              const Spacer(),
              if (downloading)
                SmallActionButton(
                  label: '${(ota.downloadProgress * 100).round()}%',
                  primary: true,
                  onPressed: handleAction,
                )
              else if (hasUpdate)
                SmallActionButton(
                  label: 'v${ota.latestRelease!.version}',
                  glyph: AppGlyphs.sparkle,
                  primary: true,
                  onPressed: handleAction,
                )
              else
                SmallActionButton(
                  label: checking ? '检查中' : '检查更新',
                  glyph: AppGlyphs.refresh,
                  onPressed: checking ? null : handleAction,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CompactSegmentedBar<T> extends StatelessWidget {
  const _CompactSegmentedBar({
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
      height: 34,
      padding: const EdgeInsets.all(3),
      decoration: ShapeDecoration(
        color: context.raisedSurfaceLevel.colorOf(cs),
        shape: AppShape.full,
      ),
      child: Stack(
        children: [
          if (index >= 0)
            AnimatedAlign(
              duration: const Duration(milliseconds: 220),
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
                        duration: const Duration(milliseconds: 180),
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

class _AccentDot extends StatelessWidget {
  const _AccentDot({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final AccentPreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final dark = cs.brightness == Brightness.dark;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: preset.label,
      child: ElasticPress(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: SizedBox(
            height: 36,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: selected ? 30 : 24,
                height: selected ? 30 : 24,
                padding: EdgeInsets.all(selected ? 2.2 : 0),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected
                        ? preset.color
                        : (dark ? Colors.white : Colors.black).withValues(
                            alpha: dark ? 0.14 : 0.10,
                          ),
                    width: selected ? 1.8 : 0.75,
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: preset.color,
                    shape: BoxShape.circle,
                    boxShadow: selected
                        ? [
                            BoxShadow(
                              color: preset.color.withValues(alpha: 0.45),
                              blurRadius: 8,
                            ),
                          ]
                        : null,
                  ),
                  child: selected
                      ? const Center(
                          child: GlyphIcon(
                            Glyphs.check,
                            size: 11,
                            color: Colors.white,
                          ),
                        )
                      : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AuroraChip extends StatelessWidget {
  const _AuroraChip({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final AuroraPreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    final dark = cs.brightness == Brightness.dark;
    final colors = dark ? preset.darkOrbs : preset.lightOrbs;

    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: preset.label,
      child: ElasticPress(
        child: GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: ClipRSuperellipse(
            borderRadius: AppRadius.all(11),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 34,
              decoration: ShapeDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: colors,
                ),
                shape: RoundedSuperellipseBorder(
                  borderRadius: AppRadius.all(11),
                  side: BorderSide(
                    color: selected
                        ? cs.onSurface
                        : Colors.white.withValues(alpha: 0.24),
                    width: selected ? 2.0 : 0.75,
                  ),
                ),
              ),
              child: selected
                  ? Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.28),
                          shape: BoxShape.circle,
                        ),
                        child: const Padding(
                          padding: EdgeInsets.all(3),
                          child: GlyphIcon(
                            Glyphs.check,
                            size: 11,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingToggle extends StatelessWidget {
  const _SettingToggle({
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
