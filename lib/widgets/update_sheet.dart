import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../core/icons/app_glyphs.dart';
import '../core/native/android_bridge.dart';
import '../core/update/ota_controller.dart';
import 'common_widgets.dart';

/// Optical sheet for reviewing and installing a GitHub Release OTA update.
void showUpdateSheet(
  BuildContext context, {
  required OtaController ota,
  void Function(String msg, BannerLevel level)? onNotify,
}) {
  showSheet<void>(
    context: context,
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
                  barInset + 10,
                  16,
                  MediaQuery.viewInsetsOf(bodyCtx).bottom + 28,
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
