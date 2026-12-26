# OpenWakeUp — 液态玻璃课程表（Flutter + Prism UI + Android 原生组件与通知）

参考 **ToDoHelper (`mobile_app`)**、**[FlClash](https://github.com/concord-net/FlClash)** 与 **[RikkaHub](https://github.com/rikkahub/rikkahub)** 的设计语言、光学液态玻璃引擎、弹簧动效与矢量图标风格构建的开源类 WakeUp 课程表软件，完整内置 **Android 原生桌面小组件** 与 **精准课前提醒通知系统**。

## 设计与技术亮点

- **真实 GPU 光学液态玻璃（`prism_ui` / Impeller）**：
  - 顶部悬浮液态玻璃课表切换胶囊（`LiquidGlass`）+ 水滴融合控制组（`GooSurface` + `TonalButtonGroup`）。
  - 底部凸透镜悬浮导航栏（`NavigationDock`），按住与拖动触发弹簧形变与实时光学折射。
  - `OpticalGlassFrameGate` 帧率护栏：自动监测 60 帧滚动窗口 p90/掉帧率，低端 GPU 自动由「极光折射」平滑降档至「标准折射」。
  - FlClash `SurfaceScope` 表面层级 + 4 种色彩风格（鲜明/微醺/柔和/单色）+ 纯黑 OLED + 8 组动态种子色 + RikkaHub Material 3 Expressive 弹性卡片与交错入场动效。
  - 定制几何双色矢量图标库（`AppGlyphs`），无 Material 字体冗余。

## 核心功能

1. **类 WakeUp 完整课表体验**：
   - 左右滑动切换周次（`PageView`）、周次速选面板、格子/列表双视图、5 天/7 天切换、非本周灰显课程、今日当前时刻实时红线。
   - 点击任意空白格子快速在对应星期节次添加课程；点击课程卡片弹出液态底部抽屉查看详情、编辑、复制、删除。
   - **多课表管理**：创建、切换、复制、删除独立课表，自定义开学日期、总周数、作息时间表（内置 3 套高校作息模板）与格子高度。
   - **双向导入导出**：完整支持 WakeUp 5 行 `.wakeup_schedule`、标准日历 `.ics`（含 `VALARM`）与 JSON。
2. **今日看板（Expressive Dashboard）**：
   - 实时显示「正在上课」动态进度条与剩余分钟，或「下一节」倒计时；支持一键预览明日课表。
3. **Android 原生桌面小组件（2 款，自动适配浅/深色）**：
   - **今日课表 4×2**（`TodayScheduleWidgetProvider` + `RemoteViewsService` 可滚动列表）：磨砂玻璃背景可调透明度、显示周次与教室、当前上课高亮、今日课程结束后自动预告明日课表、支持手动刷新与一键「添加到桌面」。
   - **本周课表 4×4**（`WeekScheduleWidgetProvider`）：5 天/7 天桌面周览，高亮今日列。
4. **Android 原生通知与精准课前提醒**：
   - 基于 `AlarmManager`（`setExactAndAllowWhileIdle`）提前 5/10/15/20/30 分钟准时推送课前提醒；支持单门课程静音。
   - 每日课程早报（07:00 / 07:30 / 08:00 / 前晚 21:30）+ 可选「常驻通知栏课表」+ 重启/修改时间后 `BootReceiver` 自动恢复排程。

## 构建与测试

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

## 开源许可说明

本应用依赖 `prism_ui`（GPL-3.0），详情见 [NOTICE-prism-ui.md](NOTICE-prism-ui.md)。
