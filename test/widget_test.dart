import 'package:flutter_test/flutter_test.dart';
import 'package:openwakeup/core/glass/optical_glass_frame_gate.dart';
import 'package:openwakeup/core/glass/theme_controller.dart';
import 'package:openwakeup/core/models/schedule_models.dart';
import 'package:openwakeup/core/native/android_bridge.dart';
import 'package:openwakeup/core/parsers/schedule_codec.dart';
import 'package:openwakeup/core/update/ota_controller.dart';
import 'package:openwakeup/main.dart';
import 'package:openwakeup/views/timetable_view.dart';

void main() {
  group('Schedule Codec & Calculations', () {
    test('WakeUp 5-line round-trip export and import preserves courses', () {
      final demo = createDemoTimetable(now: DateTime(2026, 10, 12, 9, 0));
      final exported = exportToWakeupFormat(demo);
      expect(exported.split('\n').length, 5);

      final imported = parseScheduleImport(exported);
      expect(imported.termName, demo.termName);
      expect(imported.maxWeek, demo.maxWeek);
      expect(imported.items.length, demo.items.length);
      expect(imported.items.first.name, demo.items.first.name);
      expect(imported.items.first.room, demo.items.first.room);
    });

    test('iCalendar (.ics) round-trip export and import parses events', () {
      final demo = createDemoTimetable(now: DateTime(2026, 10, 12, 9, 0));
      final ics = exportToIcsFormat(demo, alarmMinutes: 15);
      expect(ics.contains('BEGIN:VCALENDAR'), isTrue);
      expect(ics.contains('TRIGGER:-PT15M'), isTrue);

      final imported = parseScheduleImport(ics);
      expect(imported.items.length, demo.items.length);
      expect(imported.items.first.name, demo.items.first.name);
    });

    test('Parser auto-heals chat-wrapped JSON and headerless ICS', () {
      const wrappedJson =
          '{"term_name":"2026\n 秋季","start_date":"2026-09-07","items":[{"id":1,"name":"数字信号\n 处理","start_nod\n e":3,"step":2,"day":1,"start_week":9,"end_week":16}]}';
      final fromWrapped = parseScheduleImport(wrappedJson);
      expect(fromWrapped.items.length, 1);
      expect(fromWrapped.items.first.startNode, 3);

      const headerlessIcs =
          '=\nUID:WakeUp-1\nSUMMARY:数字信号处理\nDTSTART;TZID=/Asia/Shanghai:20261102T100000\nDTEND;TZID=/Asia/Shanghai:20261102T114000\nDESCRIPTION:第3 - 4节\\n3-318\\n刘晓琼\nEND:VEVENT\nEND:VCALENDAR';
      final fromPartialIcs = parseScheduleImport(headerlessIcs);
      expect(fromPartialIcs.items.length, 1);
      expect(fromPartialIcs.items.first.room, '3-318');
      expect(fromPartialIcs.items.first.teacher, '刘晓琼');
    });

    test('resolveGridCourseClusters folds overlapping active and non-current-week slots', () {
      const items = [
        // Two overlapping non-current-week courses on Mon 7-8 (Week 16)
        CourseItem(
          id: 1,
          name: '数字系统设计与应用',
          day: 1,
          startNode: 7,
          step: 2,
          startWeek: 4,
          endWeek: 9,
        ),
        CourseItem(
          id: 2,
          name: '计算机网络实验',
          day: 1,
          startNode: 7,
          step: 2,
          startWeek: 13,
          endWeek: 15,
        ),
        // Two overlapping active courses on Tue 3-4 (Week 16)
        CourseItem(
          id: 3,
          name: '工程制图',
          day: 2,
          startNode: 3,
          step: 2,
          startWeek: 10,
          endWeek: 17,
        ),
        CourseItem(
          id: 4,
          name: '选修研讨',
          day: 2,
          startNode: 3,
          step: 2,
          startWeek: 12,
          endWeek: 18,
        ),
      ];

      final withGhost = resolveGridCourseClusters(
        items: items,
        week: 16,
        dayCount: 7,
        displayNodes: 12,
        showNonCurrentWeek: true,
      );
      expect(withGhost.length, 2);
      final activeCluster = withGhost.firstWhere((c) => c.isActiveWeek);
      expect(activeCluster.allItems.length, 2);
      expect(activeCluster.extraCount, 1);

      final ghostCluster = withGhost.firstWhere((c) => !c.isActiveWeek);
      expect(ghostCluster.allItems.length, 2);
      expect(ghostCluster.primary.name, '计算机网络实验'); // closer to week 16

      final withoutGhost = resolveGridCourseClusters(
        items: items,
        week: 16,
        dayCount: 7,
        displayNodes: 12,
        showNonCurrentWeek: false,
      );
      expect(withoutGhost.length, 1);
      expect(withoutGhost.first.isActiveWeek, isTrue);
    });

    test('Week calculation and odd/even filtering work accurately', () {
      final start = '2026-09-07'; // Monday
      expect(calcCurrentWeek(start, 20, DateTime(2026, 9, 7)), 1);
      expect(calcCurrentWeek(start, 20, DateTime(2026, 9, 14)), 2);
      expect(calcCurrentWeek(start, 20, DateTime(2026, 9, 6)), 0);

      const oddCourse = CourseItem(
        id: 1,
        name: '实验',
        startWeek: 1,
        endWeek: 10,
        weekType: 1,
      );
      expect(isCourseActiveInWeek(oddCourse, 1), isTrue);
      expect(isCourseActiveInWeek(oddCourse, 2), isFalse);
      expect(isCourseActiveInWeek(oddCourse, 3), isTrue);
      expect(isCourseActiveInWeek(oddCourse, 11), isFalse);
    });

    test('OpticalGlassFrameGate steps down after consecutive slow windows', () {
      final gate = OpticalGlassFrameGate(
        frameBudgetMs: 16.67,
        confirmationWindows: 2,
      );
      for (var i = 0; i < OpticalGlassGatePolicy.warmupFrames; i++) {
        expect(gate.onFrame(30.0), isNull);
      }
      for (var w = 0; w < 2; w++) {
        for (var i = 0; i < OpticalGlassGatePolicy.sampleCount; i++) {
          gate.onFrame(26.0);
        }
      }
      expect(gate.isDowngraded, isTrue);
      gate.reset();
      expect(gate.isDowngraded, isFalse);
    });

    test('OTA semver comparison and APK asset selection work accurately', () {
      expect(compareSemVer('v1.0.3', '1.0.2+3'), greaterThan(0));
      expect(compareSemVer('v1.1.0', '1.0.9'), greaterThan(0));
      expect(compareSemVer('1.0.2', 'v1.0.2'), equals(0));
      expect(compareSemVer('v1.0.2-beta.1', '1.0.2'), lessThan(0));
      expect(compareSemVer('v2.0.0', '1.9.9'), greaterThan(0));

      final parsed = OtaRelease.fromGitHubJson({
        'tag_name': 'v1.1.0',
        'name': 'OpenWakeUp v1.1.0',
        'body': 'Added OTA updates',
        'html_url': 'https://github.com/AUXUWA/OpenWakeUp/releases/tag/v1.1.0',
        'assets': [
          {
            'name': 'checksums.txt',
            'browser_download_url': 'https://example.com/checksums.txt',
            'size': 256,
          },
          {
            'name': 'app-debug.apk',
            'browser_download_url': 'https://example.com/app-debug.apk',
            'size': 1024,
          },
          {
            'name': 'OpenWakeUp-v1.1.0+4.apk',
            'browser_download_url': 'https://example.com/OpenWakeUp-v1.1.0+4.apk',
            'size': 50436369,
          },
        ],
      });

      expect(parsed, isNotNull);
      expect(parsed!.version, '1.1.0');
      expect(parsed.hasApk, isTrue);
      expect(parsed.apkName, 'OpenWakeUp-v1.1.0+4.apk');
      expect(formatBytesCompact(parsed.apkSizeBytes), '48.1 MB');
    });

    test('ReminderSettings supports morning/evening/off and legacy JSON migration', () {
      // Legacy evening payload migrates to evening mode seamlessly
      final legacyEvening = ReminderSettings.fromJson({
        'enabled': true,
        'lead_minutes': 15,
        'daily_brief_enabled': true,
        'daily_brief_hour': 21,
        'daily_brief_minute': 30,
      });
      expect(legacyEvening.dailyBriefMode, DailyBriefMode.evening);
      expect(legacyEvening.dailyBriefTimeText, '21:30');
      expect(legacyEvening.morningBriefTimeText, '07:30');

      // New mode round-trip preserves independent morning/evening times & follow-first
      final custom = legacyEvening.copyWith(
        dailyBriefMode: DailyBriefMode.morning,
        morningBriefHour: 6,
        morningBriefMinute: 45,
        dailyBriefFollowFirstClass: true,
        dailyBriefBeforeFirstMinutes: 60,
      );
      final restored = ReminderSettings.fromJson(custom.toJson());
      expect(restored.dailyBriefMode, DailyBriefMode.morning);
      expect(restored.morningBriefTimeText, '06:45');
      expect(restored.eveningBriefTimeText, '21:30');
      expect(restored.dailyBriefFollowFirstClass, isTrue);
      expect(restored.dailyBriefBeforeFirstMinutes, 60);
    });

    test('Course phase uses exact half-open [start, end) boundary and NativeSyncStatus parses health flags', () {
      const timetable = Timetable(
        id: 't1',
        termName: 'Test',
        startDate: '2026-09-07',
        maxWeek: 18,
        nodes: kDefaultNodes,
        items: [
          CourseItem(
            id: 1,
            name: '高等数学',
            day: 1,
            startNode: 1,
            step: 2, // 08:00 - 09:40
            startWeek: 1,
            endWeek: 16,
          ),
        ],
      );

      final beforeStart = coursesForDate(
        timetable,
        DateTime(2026, 9, 7, 7, 59),
        now: DateTime(2026, 9, 7, 7, 59),
      );
      expect(beforeStart.single.phase, CourseLivePhase.upcoming);

      final atStart = coursesForDate(
        timetable,
        DateTime(2026, 9, 7, 8, 0),
        now: DateTime(2026, 9, 7, 8, 0),
      );
      expect(atStart.single.phase, CourseLivePhase.ongoing);

      final lastOngoingMin = coursesForDate(
        timetable,
        DateTime(2026, 9, 7, 9, 39),
        now: DateTime(2026, 9, 7, 9, 39),
      );
      expect(lastOngoingMin.single.phase, CourseLivePhase.ongoing);

      final atEnd = coursesForDate(
        timetable,
        DateTime(2026, 9, 7, 9, 40),
        now: DateTime(2026, 9, 7, 9, 40),
      );
      expect(atEnd.single.phase, CourseLivePhase.finished);

      final status = NativeSyncStatus.fromMap({
        'notificationsGranted': true,
        'reminderChannelEnabled': false,
        'canScheduleExactAlarms': true,
        'ignoringBatteryOptimizations': false,
        'scheduledCount': 6,
        'todayWidgetCount': 1,
        'weekWidgetCount': 0,
        'pinWidgetSupported': true,
      });
      expect(status.notificationsGranted, isTrue);
      expect(status.reminderChannelEnabled, isFalse);
      expect(status.canScheduleExactAlarms, isTrue);
      expect(status.ignoringBatteryOptimizations, isFalse);
      expect(status.scheduledCount, 6);
    });

    test('Vacation term phase, customWeeks, and dateOverrides work and round-trip cleanly', () {
      const timetable = Timetable(
        id: 't2',
        termName: '2026 秋',
        startDate: '2026-09-07', // Mon of Week 1
        maxWeek: 16,
        nodes: kDefaultNodes,
        items: [
          CourseItem(
            id: 1,
            name: '分段实验',
            day: 1,
            startNode: 1,
            step: 2,
            startWeek: 1,
            endWeek: 10,
            customWeeks: [1, 2, 4, 8, 9, 10],
          ),
          CourseItem(
            id: 2,
            name: '周三研讨',
            day: 3,
            startNode: 5,
            step: 2,
            startWeek: 1,
            endWeek: 16,
          ),
        ],
        dateOverrides: {
          '2026-09-07': ScheduleDateOverride(isHolidayOff: true, label: '开学典礼'),
          '2026-09-12': ScheduleDateOverride(remapToWeekday: 3, label: '周六补周三'),
        },
      );

      // Before term -> vacation returns empty courses & daysUntilStart
      final beforeStatus = calcTermStatus(
        timetable.startDate,
        timetable.maxWeek,
        DateTime(2026, 9, 4),
      );
      expect(beforeStatus.phase, TermPhase.beforeTerm);
      expect(beforeStatus.daysUntilStart, 3);
      expect(coursesForDate(timetable, DateTime(2026, 9, 4)), isEmpty);

      // After term -> vacation returns empty courses
      final afterStatus = calcTermStatus(
        timetable.startDate,
        timetable.maxWeek,
        DateTime(2027, 1, 15),
      );
      expect(afterStatus.phase, TermPhase.afterTerm);
      expect(coursesForDate(timetable, DateTime(2027, 1, 15)), isEmpty);

      // Non-contiguous customWeeks
      expect(isCourseActiveInWeek(timetable.items.first, 2), isTrue);
      expect(isCourseActiveInWeek(timetable.items.first, 3), isFalse);
      expect(isCourseActiveInWeek(timetable.items.first, 8), isTrue);
      expect(formatCustomWeeksCompact([1, 2, 4, 8, 9, 10]), '1-2, 4, 8-10周');

      // Holiday off clears courses on 2026-09-07
      expect(coursesForDate(timetable, DateTime(2026, 9, 7)), isEmpty);

      // Saturday 2026-09-12 remapped to Wednesday's courses
      final satCourses = coursesForDate(timetable, DateTime(2026, 9, 12));
      expect(satCourses.length, 1);
      expect(satCourses.single.course.name, '周三研讨');

      // JSON export/import preserves customWeeks & dateOverrides
      final imported = parseScheduleImport(exportToJsonFormat(timetable));
      expect(imported.items.first.customWeeks, [1, 2, 4, 8, 9, 10]);
      expect(imported.dateOverrides['2026-09-07']?.isHolidayOff, isTrue);
      expect(imported.dateOverrides['2026-09-12']?.remapToWeekday, 3);

      // WidgetSettings & NativeLaunchAction serialization
      final wsJson = const WidgetSettings(hideFinishedToday: false)
          .toJson(accentColorArgb: 0xFF8B5CF6);
      expect(wsJson['hide_finished_today'], isFalse);
      expect(wsJson['accent_color'], 0xFF8B5CF6);
      final action = NativeLaunchAction.fromMap({'openTab': 1, 'courseId': 2});
      expect(action?.openTab, 1);
      expect(action?.courseId, 2);
    });

    test('OTA mirror ordering, sticky failover, SHA-256 digest, and APK header checks work', () {
      final apiMirrors = buildApiCandidateNodes(
        route: OtaDownloadRoute.mirror,
        stickyMirrorId: 'hk',
      );
      expect(apiMirrors.first.id, 'hk');
      expect(apiMirrors.last.isDirect, isTrue);
      expect(apiMirrors.any((n) => !n.supportsApi), isFalse);

      final directFirst = buildDownloadCandidateNodes(
        route: OtaDownloadRoute.direct,
        stickyMirrorId: 'cdn',
      );
      expect(directFirst.first.isDirect, isTrue);
      expect(directFirst[1].id, 'cdn');
      expect(
        directFirst[1].rewriteUrl('https://github.com/a/b.apk'),
        'https://cdn.gh-proxy.com/https://github.com/a/b.apk',
      );

      const sampleHash =
          'faa4b91f6da6a7f0baa6cf4223ffd347957fe2ec9580dedd7d41971c51a79f5f';
      expect(parseSha256Digest('sha256:$sampleHash'), sampleHash);
      expect(parseSha256Digest('invalid'), isNull);

      expect(isValidApkMagicHeader([0x50, 0x4B, 0x03, 0x04]), isTrue);
      expect(isValidApkMagicHeader([0x3C, 0x21, 0x44, 0x4F]), isFalse); // <!DO

      final parsed = OtaRelease.fromGitHubJson({
        'tag_name': 'v1.2.0',
        'name': 'OpenWakeUp v1.2.0',
        'html_url': 'https://github.com/AUXUWA/OpenWakeUp/releases/tag/v1.2.0',
        'assets': [
          {
            'name': 'OpenWakeUp-v1.2.0+8.apk',
            'browser_download_url':
                'https://github.com/AUXUWA/OpenWakeUp/releases/download/v1.2.0/OpenWakeUp-v1.2.0+8.apk',
            'size': 24000000,
            'digest': 'sha256:$sampleHash',
          },
        ],
      });
      expect(parsed?.apkSha256, sampleHash);
    });
  });

  testWidgets('OpenWakeUp renders liquid glass timetable and switches tabs', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(const OpenWakeUpApp());
      await tester.pump(const Duration(milliseconds: 500));

      // Verify default timetable view renders sample courses and bottom dock
      expect(find.text('课表'), findsOneWidget);
      expect(find.text('今日'), findsOneWidget);
      expect(find.text('组件提醒'), findsOneWidget);
      expect(find.text('外观'), findsOneWidget);

      // Switch to Today tab
      await tester.tap(find.text('今日'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('今日进度'), findsOneWidget);

      // Switch to Widgets & Reminders tab
      await tester.tap(find.text('组件提醒'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('桌面小组件'), findsOneWidget);
      await tester.drag(
        find.text('桌面小组件'),
        const Offset(0, -600),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('课前提醒'), findsWidgets);

      // Switch to Appearance & Settings tab
      await tester.tap(find.text('外观'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('液态玻璃'), findsOneWidget);
      // Verify all 8 accent colors and 6 aurora wallpapers remain selectable
      expect(kAccentPresets.length, 8);
      expect(kAuroraPresets.length, 6);
      expect(find.text('冰川蓝'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('棱镜紫'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('棱镜紫'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('深空琉璃'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('深空琉璃'), findsOneWidget);

      // Verify TopBar About button opens About sheet with repo, license, and OTA check
      await tester.tap(find.byTooltip('关于'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('开源仓库'), findsOneWidget);
      expect(find.text('GPL-3.0'), findsOneWidget);
      expect(find.text('检查更新'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });
}
