import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../core/icons/app_glyphs.dart';
import '../core/native/android_bridge.dart';
import '../core/update/ota_controller.dart';
import 'common_widgets.dart';

/// Optical About drawer triggered from Appearance TopBar's info button:
/// presents app identity, live GitHub Releases OTA check, repository, and license.
void showAboutSheet(
  BuildContext context, {
  required OtaController ota,
  void Function(String msg, BannerLevel level)? onNotify,
}) {
  showSheet<void>(
    context: context,
    props: const SheetProps(detents: [0.43, 0.65]),
    builder: (ctx) => ListenableBuilder(
      listenable: ota,
      builder: (ctx, _) {
        final cs = ctx.colorScheme;
        final ver = ota.currentVersion;
        final hasUpdate = ota.hasUpdate;
        final checking = ota.stage == OtaStage.checking;
        final downloading = ota.stage == OtaStage.downloading;
        final ready = ota.stage == OtaStage.readyToInstall;

        Future<void> handleUpdateTap() async {
          HapticFeedback.selectionClick();
          if (hasUpdate || downloading || ready) {
            Navigator.of(ctx).pop();
            showUpdateSheet(context, ota: ota, onNotify: onNotify);
            return;
          }
          final found = await ota.checkForUpdate(silent: false);
          if (!ctx.mounted) return;
          if (found) {
            Navigator.of(ctx).pop();
            showUpdateSheet(context, ota: ota, onNotify: onNotify);
          } else if (ota.stage == OtaStage.error && ota.errorMessage != null) {
            onNotify?.call(ota.errorMessage!, BannerLevel.warning);
          } else {
            onNotify?.call('已是最新版本', BannerLevel.success);
          }
        }

        return PrismScaffold(
          bar: const PreferredSize(
            preferredSize: Size.fromHeight(54),
            child: AppBar(title: Text('关于')),
          ),
          body: Builder(
            builder: (bodyCtx) {
              final barInset =
                  FloatingBarScope.of(bodyCtx) ?? sheetAppBarHeight;
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  barInset + 6,
                  16,
                  MediaQuery.viewInsetsOf(bodyCtx).bottom + 18,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionCard(
                      padding: const EdgeInsets.all(18),
                      glowColor: cs.primary,
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: ShapeDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  cs.primary.withValues(alpha: 0.24),
                                  cs.secondary.withValues(alpha: 0.14),
                                ],
                              ),
                              shape: RoundedSuperellipseBorder(
                                borderRadius: AppRadius.all(16),
                                side: BorderSide(
                                  color: cs.primary.withValues(alpha: 0.24),
                                  width: 0.8,
                                ),
                              ),
                            ),
                            child: Center(
                              child: GlyphIcon(
                                AppGlyphs.studioGlass,
                                size: 22,
                                color: cs.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      'OpenWakeUp',
                                      style: AppTextStyle.headline
                                          .of(bodyCtx, emphasized: true)
                                          .copyWith(color: cs.onSurface),
                                    ),
                                    PillBadge(
                                      label: 'v${ver.versionName}',
                                      backgroundColor: cs.primaryContainer,
                                      foregroundColor: cs.onPrimaryContainer,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '一款开源课程表',
                                  style: AppTextStyle.footnote
                                      .of(bodyCtx)
                                      .copyWith(color: cs.onSurfaceVariant),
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
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 11,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '检查更新',
                                  style: AppTextStyle.subheadline
                                      .of(bodyCtx, emphasized: true)
                                      .copyWith(color: cs.onSurface),
                                ),
                              ),
                              if (downloading)
                                SmallActionButton(
                                  label:
                                      '${(ota.downloadProgress * 100).round()}%',
                                  primary: true,
                                  onPressed: handleUpdateTap,
                                )
                              else if (ready)
                                SmallActionButton(
                                  label: '安装更新',
                                  primary: true,
                                  onPressed: handleUpdateTap,
                                )
                              else if (hasUpdate)
                                SmallActionButton(
                                  label: 'v${ota.latestRelease!.version}',
                                  glyph: AppGlyphs.sparkle,
                                  primary: true,
                                  onPressed: handleUpdateTap,
                                )
                              else
                                SmallActionButton(
                                  label: checking ? '检查中' : '立即检查',
                                  glyph: AppGlyphs.refresh,
                                  onPressed: checking ? null : handleUpdateTap,
                                ),
                            ],
                          ),
                        ),
                        _AboutLinkRow(
                          label: '开源仓库',
                          value: ota.repo,
                          onTap: ota.openRepository,
                        ),
                        _AboutLinkRow(
                          label: '开源许可',
                          value: 'GPL-3.0',
                          onTap: ota.openLicensePage,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'prism_ui · GPL-3.0',
                      textAlign: TextAlign.center,
                      style: AppTextStyle.caption2
                          .of(bodyCtx)
                          .copyWith(
                            color: cs.onSurfaceVariant.withValues(alpha: 0.65),
                          ),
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

class _AboutLinkRow extends StatelessWidget {
  const _AboutLinkRow({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colorScheme;
    return PressSurface(
      fill: Colors.transparent,
      shape: const RoundedRectangleBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      onPressed: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Row(
        children: [
          Text(
            label,
            style: AppTextStyle.subheadline
                .of(context, emphasized: true)
                .copyWith(color: cs.onSurface),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(
                    color: cs.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
            ),
          ),
          const SizedBox(width: 6),
          GlyphIcon(
            Glyphs.chevronForward,
            size: 13,
            color: cs.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

/// Optical sheet for reviewing and installing a GitHub Release OTA update.
void showUpdateSheet(
  BuildContext context, {
  required OtaController ota,
  void Function(String msg, BannerLevel level)? onNotify,
}) {
  showSheet<void>(
    context: context,
    props: const SheetProps(detents: [0.55, 0.85]),
    builder: (ctx) => ListenableBuilder(
      listenable: ota,
      builder: (ctx, _) {
        final cs = ctx.colorScheme;
        final release = ota.latestRelease;
        final stage = ota.stage;
        final currentVer = ota.currentVersion.versionName;
        final targetVer = release?.version ?? '';
        final sizeText = release != null && release.apkSizeBytes > 0
            ? formatBytesCompact(release.apkSizeBytes)
            : '';

        return PrismScaffold(
          bar: PreferredSize(
            preferredSize: const Size.fromHeight(54),
            child: AppBar(
              title: const Text('软件更新'),
              actions: [
                if (release != null && release.htmlUrl.isNotEmpty)
                  SmallActionButton(
                    label: '浏览器',
                    onPressed: ota.openReleasePage,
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
                  barInset + 6,
                  16,
                  MediaQuery.viewInsetsOf(bodyCtx).bottom + 18,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionCard(
                      padding: const EdgeInsets.all(16),
                      glowColor: cs.primary,
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: ShapeDecoration(
                              color: cs.primary.withValues(alpha: 0.16),
                              shape: RoundedSuperellipseBorder(
                                borderRadius: AppRadius.all(14),
                              ),
                            ),
                            child: Center(
                              child: GlyphIcon(
                                AppGlyphs.sparkle,
                                size: 20,
                                color: cs.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  targetVer.isNotEmpty
                                      ? 'v$currentVer → v$targetVer'
                                      : 'v$currentVer',
                                  style: AppTextStyle.headline
                                      .of(bodyCtx, emphasized: true)
                                      .copyWith(
                                        color: cs.onSurface,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                                if (sizeText.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    sizeText,
                                    style: AppTextStyle.caption1
                                        .of(bodyCtx)
                                        .copyWith(
                                          color: cs.onSurfaceVariant,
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
                    if (release != null && release.body.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      SectionCard(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          release.body,
                          style: AppTextStyle.footnote
                              .of(bodyCtx)
                              .copyWith(color: cs.onSurface, height: 1.55),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    if (stage == OtaStage.downloading) ...[
                      SectionCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Text(
                                  '${(ota.downloadProgress * 100).round()}%',
                                  style: AppTextStyle.subheadline
                                      .of(bodyCtx, emphasized: true)
                                      .copyWith(
                                        color: cs.primary,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                                if (ota.activeNodeLabel.isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  PillBadge(
                                    label: ota.activeNodeLabel,
                                    backgroundColor: cs.primaryContainer,
                                    foregroundColor: cs.onPrimaryContainer,
                                  ),
                                ],
                                const Spacer(),
                                if (ota.totalBytes > 0)
                                  Text(
                                    '${formatBytesCompact(ota.downloadedBytes)} / ${formatBytesCompact(ota.totalBytes)}',
                                    style: AppTextStyle.caption1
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
                            const SizedBox(height: 10),
                            LiveCourseProgressBar(
                              progress: ota.downloadProgress,
                              color: cs.primary,
                              height: 6,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      SmallActionButton(
                        label: '取消',
                        onPressed: ota.cancelDownload,
                      ),
                    ] else if (stage == OtaStage.readyToInstall) ...[
                      FilledButton(
                        onPressed: () async {
                          HapticFeedback.lightImpact();
                          final res = await ota.installDownloaded();
                          if (res == ApkInstallResult.permissionRequired) {
                            onNotify?.call(
                              '请授权安装未知应用后重试',
                              BannerLevel.warning,
                            );
                          }
                        },
                        child: const Text('安装更新'),
                      ),
                    ] else ...[
                      SegmentedControl<OtaDownloadRoute>(
                        value: ota.route,
                        segments: const [
                          (OtaDownloadRoute.mirror, '镜像加速'),
                          (OtaDownloadRoute.direct, 'GitHub 直连'),
                        ],
                        onChanged: (next) {
                          HapticFeedback.selectionClick();
                          ota.setRoute(next);
                        },
                      ),
                      const SizedBox(height: 12),
                      if (stage == OtaStage.error &&
                          ota.errorMessage != null) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            ota.errorMessage!,
                            textAlign: TextAlign.center,
                            style: AppTextStyle.footnote
                                .of(bodyCtx)
                                .copyWith(color: cs.error),
                          ),
                        ),
                      ],
                      FilledButton(
                        onPressed: () async {
                          HapticFeedback.lightImpact();
                          final res = await ota.downloadAndInstall();
                          if (res == ApkInstallResult.permissionRequired) {
                            onNotify?.call(
                              '请授权安装未知应用后点击安装',
                              BannerLevel.warning,
                            );
                          }
                        },
                        child: Text(
                          stage == OtaStage.error ? '重试下载' : '立即更新',
                        ),
                      ),
                    ],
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
