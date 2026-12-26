# OpenWakeUp

**液态玻璃风格开源课程表** —— 基于 Flutter、[`prism_ui`](https://pub.dev/packages/prism_ui) 光学液态玻璃与 Android 原生桌面小组件 / 精准通知构建，支持 WakeUp `.wakeup_schedule`、标准日历 `.ics` 与 JSON 双向导入导出。

> **免责声明**：OpenWakeUp 为独立开发的开源项目，与「WakeUp 课程表」官方无任何隶属、授权或合作关系。文中提及 WakeUp 及 `.wakeup_schedule` 仅用于说明课表数据格式互操作兼容性。

---

## 核心特性

### 1. 光学液态玻璃与无外框极光课表
- **无外框极光画布 + 悬浮液态玻璃星期胶囊**：课表网格直接铺陈在动态多光球极光背景之上，滚动时课程块从悬浮 `LiquidGlass` 星期胶囊与顶栏控制组后方平滑流过，实时产生光学折射与柔和羽化消隐。
- **实时课程胶囊（Live Course Island）**：上课时或课前自动浮现，点击弹性展开查看实时进度、剩余时间、教室与详情。
- **完整课表交互**：
  - 左右视差滑动切换周次、双指捏合实时调节格子行高、等宽数字周次速选面板。
  - 网格 / 列表一键切换、5 天 / 7 天自适应、非本周课程低饱和显示、重叠冲突课程自动折叠（`+N`）与展开查看、今日当前时刻实时红线。
  - 点击空白格快速在该时段建课，长按课程卡片弹出液态玻璃上下文菜单。
- **自适应帧率护栏**：内置 `OpticalGlassFrameGate`，持续监测滚动窗口帧耗时，在低算力 GPU 上自动由「极光折射」平滑降档至「标准折射」。

### 2. 今日看板（Interactive Bento）
- 聚焦展示当前正在上课或下一节倒计时与环形进度；支持一键预览明日课表。
- 可交互 Bento 统计卡片：上午 / 下午 / 晚间课时分布柱图，点击「本周」直达周课表、点击「提醒」一键开关课前提醒。

### 3. 多课表与跨平台格式兼容
- 支持创建、切换、复制、删除多套独立课表，自定义学期名、开学日期、总周数与作息时间表（内置 `08:00` / `08:20` / `08:30` 高校作息模板）。
- 双向导入导出：兼容 WakeUp 5 行 `.wakeup_schedule`、RFC 5545 标准日历 `.ics`（含 `VALARM` 提醒）以及 JSON（支持自动修复聊天软件转发产生的断行格式）。

### 4. Android 原生桌面小组件与精准课前提醒
- **2 款原生桌面小组件**（自动适配浅/深色、支持一键添加到桌面与透明度实时预览）：
  - **今日课表 4×2**：可滚动今日课程列表、显示周次与教室、当前课程高亮、今日课程结束后可自动预告明日课表。
  - **本周课表 4×4**：5 天 / 7 天桌面周览，高亮今日列。
- **原生精准通知系统**：
  - 基于 Android `AlarmManager`（`setExactAndAllowWhileIdle`）支持提前 `5 / 10 / 15 / 20 / 30` 分钟精准推送课前提醒，支持单门课程独立静音。
  - 支持每日早报（`07:00` / `07:30` / `08:00` / `21:30`）、常驻通知栏课表，以及设备重启/时区变更后通过 `BootReceiver` 自动恢复排程。

### 5. 个性化外观工作室与 GitHub OTA 更新
- 实时可拖拽折射测试条、3 档玻璃模式（极光 / 标准 / 关闭）、4 种色彩风格（鲜明 / 微醺 / 柔和 / 单色）、纯黑 OLED 模式、8 组动态主题色与 6 套极光背景。
- 自绘几何矢量图标库（`AppGlyphs`，无 Material 字体冗余）。
- **应用内 GitHub Releases OTA 更新**：直连 GitHub Releases 检测新版本、流式下载 APK 并自动唤起 Android 系统安装器。

---

## 环境要求与构建

- **Flutter**：`>= 3.47.0`（Dart SDK `>= 3.10.0 < 4.0.0`）
- **Android**：JDK 17、Android SDK

```bash
# 安装依赖
flutter pub get

# 静态分析与测试
flutter analyze
flutter test

# 编译 Android Release APK
flutter build apk --release
```

> 发布正式版 APK 前，请在 [android/app/build.gradle.kts](android/app/build.gradle.kts) 中配置你自己的正式签名证书（切勿将 `*.jks` 或 `key.properties` 提交至版本库）。

---

## 致谢与第三方声明

- UI 框架与光学液态玻璃着色器依赖 [prism_ui](https://pub.dev/packages/prism_ui)（由 [chen08209](https://github.com/chen08209/prism_ui) 开源，采用 GPL-3.0 协议），详见 [NOTICE-prism-ui.md](NOTICE-prism-ui.md)。
- 视觉层次与微交互设计参考了开源项目 [FlClash](https://github.com/concord-net/FlClash) 与 [RikkaHub](https://github.com/rikkahub/rikkahub) 的优秀实践。

---

## 开源许可

本项目依据 **GNU General Public License v3.0 (GPL-3.0)** 开源，完整条款见 [LICENSE](LICENSE)。
