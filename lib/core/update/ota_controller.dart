import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../native/android_bridge.dart';

const String kDefaultGithubRepo = 'AUXUWA/OpenWakeUp';

/// User-selectable OTA network route preference.
enum OtaDownloadRoute {
  mirror('镜像加速'),
  direct('GitHub 直连');

  const OtaDownloadRoute(this.label);

  final String label;
}

/// Public GitHub Release proxy mirror descriptor (zero self-hosted backend).
@immutable
class OtaMirrorNode {
  const OtaMirrorNode({
    required this.id,
    required this.label,
    required this.prefix,
    this.supportsApi = true,
  });

  final String id;
  final String label;
  final String prefix; // '' for direct GitHub, or 'https://<mirror>/'
  final bool supportsApi;

  bool get isDirect => prefix.isEmpty;

  String rewriteUrl(String originalUrl) =>
      prefix.isEmpty ? originalUrl : '$prefix$originalUrl';
}

const OtaMirrorNode kOtaDirectNode = OtaMirrorNode(
  id: 'direct',
  label: 'GitHub 直连',
  prefix: '',
);

/// Verified public GitHub proxy mirror pool used for automatic failover.
const List<OtaMirrorNode> kOtaMirrorNodes = [
  OtaMirrorNode(
    id: 'edgeone',
    label: 'EdgeOne 镜像',
    prefix: 'https://edgeone.gh-proxy.com/',
  ),
  OtaMirrorNode(
    id: 'cdn',
    label: 'CDN 镜像',
    prefix: 'https://cdn.gh-proxy.com/',
  ),
  OtaMirrorNode(
    id: 'ghproxy',
    label: '主镜像',
    prefix: 'https://gh-proxy.com/',
  ),
  OtaMirrorNode(
    id: 'hk',
    label: '香港节点',
    prefix: 'https://hk.gh-proxy.com/',
  ),
  OtaMirrorNode(
    id: 'ghproxy_org',
    label: '备用节点',
    prefix: 'https://gh-proxy.org/',
  ),
  OtaMirrorNode(
    id: 'ghproxy_net',
    label: '备用镜像',
    prefix: 'https://ghproxy.net/',
    supportsApi: false,
  ),
];

/// Builds ordered candidate nodes for GitHub Releases API checks.
List<OtaMirrorNode> buildApiCandidateNodes({
  required OtaDownloadRoute route,
  String? stickyMirrorId,
}) {
  final apiMirrors = kOtaMirrorNodes.where((n) => n.supportsApi).toList();
  if (stickyMirrorId != null && stickyMirrorId.isNotEmpty) {
    final idx = apiMirrors.indexWhere((n) => n.id == stickyMirrorId);
    if (idx > 0) {
      final hit = apiMirrors.removeAt(idx);
      apiMirrors.insert(0, hit);
    }
  }
  return route == OtaDownloadRoute.direct
      ? [kOtaDirectNode, ...apiMirrors]
      : [...apiMirrors, kOtaDirectNode];
}

/// Builds ordered candidate nodes for APK binary downloads.
List<OtaMirrorNode> buildDownloadCandidateNodes({
  required OtaDownloadRoute route,
  String? stickyMirrorId,
}) {
  final mirrors = List<OtaMirrorNode>.from(kOtaMirrorNodes);
  if (stickyMirrorId != null && stickyMirrorId.isNotEmpty) {
    final idx = mirrors.indexWhere((n) => n.id == stickyMirrorId);
    if (idx > 0) {
      final hit = mirrors.removeAt(idx);
      mirrors.insert(0, hit);
    }
  }
  return route == OtaDownloadRoute.direct
      ? [kOtaDirectNode, ...mirrors]
      : [...mirrors, kOtaDirectNode];
}

/// Parses GitHub asset `digest` (e.g. `sha256:<64 hex>`) into lowercase 64-char hex.
String? parseSha256Digest(Object? raw) {
  if (raw == null) return null;
  var s = raw.toString().trim().toLowerCase();
  if (s.startsWith('sha256:')) {
    s = s.substring(7).trim();
  }
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(s)) return null;
  return s;
}

/// Validates APK / ZIP local file header magic bytes (`PK\x03\x04`).
bool isValidApkMagicHeader(List<int> bytes) =>
    bytes.length >= 4 &&
    bytes[0] == 0x50 &&
    bytes[1] == 0x4B &&
    bytes[2] == 0x03 &&
    bytes[3] == 0x04;

/// Strips leading `v`/`V`, build metadata (`+...`), and splits numeric core
/// plus optional pre-release tag.
({List<int> core, String preRelease}) _parseSemVer(String raw) {
  var s = raw.trim();
  if (s.startsWith('v') || s.startsWith('V')) {
    s = s.substring(1);
  }
  final plusIdx = s.indexOf('+');
  if (plusIdx >= 0) {
    s = s.substring(0, plusIdx);
  }
  var preRelease = '';
  final dashIdx = s.indexOf('-');
  if (dashIdx >= 0) {
    preRelease = s.substring(dashIdx + 1).trim();
    s = s.substring(0, dashIdx);
  }
  final core = s
      .split('.')
      .map((part) => int.tryParse(part.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
      .toList();
  while (core.length < 3) {
    core.add(0);
  }
  return (core: core, preRelease: preRelease);
}

/// Compares two semantic version strings (e.g. `v1.0.3` vs `1.0.2+3`).
/// Returns `> 0` if [a] is newer than [b], `< 0` if older, `0` if equal.
int compareSemVer(String a, String b) {
  final pa = _parseSemVer(a);
  final pb = _parseSemVer(b);
  final len = pa.core.length > pb.core.length ? pa.core.length : pb.core.length;
  for (var i = 0; i < len; i++) {
    final va = i < pa.core.length ? pa.core[i] : 0;
    final vb = i < pb.core.length ? pb.core[i] : 0;
    if (va != vb) return va.compareTo(vb);
  }
  if (pa.preRelease.isEmpty && pb.preRelease.isNotEmpty) return 1;
  if (pa.preRelease.isNotEmpty && pb.preRelease.isEmpty) return -1;
  return pa.preRelease.compareTo(pb.preRelease);
}

/// Selects the best Android APK asset from a GitHub Release `assets` array.
Map<String, dynamic>? selectApkAsset(List<dynamic> assets) {
  final apks = assets
      .whereType<Map>()
      .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
      .where((a) {
        final name = (a['name'] ?? '').toString().toLowerCase();
        final url = (a['browser_download_url'] ?? '').toString();
        return name.endsWith('.apk') && url.isNotEmpty;
      })
      .toList();
  if (apks.isEmpty) return null;

  int score(Map<String, dynamic> a) {
    final name = (a['name'] ?? '').toString().toLowerCase();
    var s = 0;
    if (name.contains('arm64') || name.contains('v8a')) s += 4;
    if (name.contains('openwakeup')) s += 3;
    if (name.contains('release') || name.contains('universal')) s += 2;
    if (name.contains('debug') || name.contains('x86')) s -= 5;
    return s;
  }

  apks.sort((a, b) => score(b).compareTo(score(a)));
  return apks.first;
}

@immutable
class OtaRelease {
  const OtaRelease({
    required this.tagName,
    required this.version,
    required this.name,
    required this.body,
    required this.htmlUrl,
    this.apkName,
    this.apkUrl,
    this.apkSizeBytes = 0,
    this.apkSha256,
    this.publishedAt,
  });

  final String tagName;
  final String version;
  final String name;
  final String body;
  final String htmlUrl;
  final String? apkName;
  final String? apkUrl;
  final int apkSizeBytes;
  final String? apkSha256;
  final DateTime? publishedAt;

  bool get hasApk => apkUrl != null && apkUrl!.isNotEmpty;

  static OtaRelease? fromGitHubJson(Map<String, dynamic> json) {
    final tag = (json['tag_name'] ?? '').toString().trim();
    if (tag.isEmpty) return null;
    final cleanVersion = tag.startsWith('v') || tag.startsWith('V')
        ? tag.substring(1)
        : tag;
    final assets = json['assets'] is List ? json['assets'] as List : const [];
    final apk = selectApkAsset(assets);
    final publishedRaw = (json['published_at'] ?? '').toString();
    return OtaRelease(
      tagName: tag,
      version: cleanVersion,
      name: (json['name'] ?? tag).toString().trim(),
      body: (json['body'] ?? '').toString().trim(),
      htmlUrl: (json['html_url'] ?? '').toString().trim(),
      apkName: apk?['name']?.toString(),
      apkUrl: apk?['browser_download_url']?.toString(),
      apkSizeBytes: (apk?['size'] as num?)?.toInt() ?? 0,
      apkSha256: parseSha256Digest(apk?['digest']),
      publishedAt: publishedRaw.isNotEmpty
          ? DateTime.tryParse(publishedRaw)
          : null,
    );
  }
}

enum OtaStage {
  idle,
  checking,
  upToDate,
  available,
  downloading,
  readyToInstall,
  error,
}

String formatBytesCompact(int bytes) {
  if (bytes <= 0) return '';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// GitHub Releases OTA updater with multi-mirror failover, APK header check,
/// size check, and SHA-256 verification (zero self-hosted backend required).
class OtaController extends ChangeNotifier {
  OtaController({
    SharedPreferences? prefs,
    AndroidBridge? bridge,
    this.repo = kDefaultGithubRepo,
  }) : _prefs = prefs,
       _bridge = bridge ?? AndroidBridge() {
    _loadPrefs();
  }

  static const _kLastCheckMs = 'ow_ota_last_check_ms';
  static const _kRouteKey = 'ow_ota_route_v1';
  static const _kStickyMirrorKey = 'ow_ota_sticky_mirror_v1';
  static const Duration _startupThrottle = Duration(hours: 12);

  final SharedPreferences? _prefs;
  final AndroidBridge _bridge;
  final String repo;

  AppVersionInfo _currentVersion = AppVersionInfo.fallback;
  OtaStage _stage = OtaStage.idle;
  OtaDownloadRoute _route = OtaDownloadRoute.mirror;
  String? _stickyMirrorId;
  String _activeNodeLabel = '';
  OtaRelease? _latestRelease;
  double _downloadProgress = 0.0;
  int _downloadedBytes = 0;
  int _totalBytes = 0;
  String? _downloadedFilePath;
  String? _errorMessage;

  HttpClient? _activeDownloadClient;
  bool _downloadCancelled = false;
  bool _initialized = false;

  AppVersionInfo get currentVersion => _currentVersion;
  OtaStage get stage => _stage;
  OtaDownloadRoute get route => _route;
  String get activeNodeLabel => _activeNodeLabel;
  OtaRelease? get latestRelease => _latestRelease;
  double get downloadProgress => _downloadProgress;
  int get downloadedBytes => _downloadedBytes;
  int get totalBytes => _totalBytes;
  String? get downloadedFilePath => _downloadedFilePath;
  String? get errorMessage => _errorMessage;

  bool get hasUpdate =>
      _latestRelease != null &&
      compareSemVer(_latestRelease!.version, _currentVersion.versionName) > 0;

  bool get isBusy =>
      _stage == OtaStage.checking || _stage == OtaStage.downloading;

  void _loadPrefs() {
    final p = _prefs;
    if (p == null) return;
    final rawRoute = p.getString(_kRouteKey);
    if (rawRoute != null) {
      _route = OtaDownloadRoute.values.firstWhere(
        (r) => r.name == rawRoute,
        orElse: () => OtaDownloadRoute.mirror,
      );
    }
    _stickyMirrorId = p.getString(_kStickyMirrorKey);
  }

  void setRoute(OtaDownloadRoute next) {
    if (_route == next || _stage == OtaStage.downloading) return;
    _route = next;
    _prefs?.setString(_kRouteKey, next.name);
    notifyListeners();
  }

  void _rememberWorkingMirror(OtaMirrorNode node) {
    if (node.isDirect) return;
    if (_stickyMirrorId == node.id) return;
    _stickyMirrorId = node.id;
    _prefs?.setString(_kStickyMirrorKey, node.id);
  }

  /// Loads installed package version and optionally runs a throttled silent check.
  Future<void> initialize({bool checkSilently = true}) async {
    if (_initialized) return;
    _initialized = true;
    _currentVersion = await _bridge.getAppVersion();
    notifyListeners();

    if (!checkSilently || !_bridge.isSupported) return;
    final lastMs = _prefs?.getInt(_kLastCheckMs) ?? 0;
    final elapsed = DateTime.now().millisecondsSinceEpoch - lastMs;
    if (elapsed < _startupThrottle.inMilliseconds) return;

    await checkForUpdate(silent: true);
  }

  /// Queries GitHub Releases `/latest` with automatic multi-mirror failover
  /// (protects against campus-network 403 rate limits and GitHub timeouts).
  Future<bool> checkForUpdate({bool silent = false}) async {
    if (_stage == OtaStage.checking || _stage == OtaStage.downloading) {
      return hasUpdate;
    }

    _stage = OtaStage.checking;
    _errorMessage = null;
    notifyListeners();

    final apiUrl = 'https://api.github.com/repos/$repo/releases/latest';
    final candidates = buildApiCandidateNodes(
      route: _route,
      stickyMirrorId: _stickyMirrorId,
    );

    int? lastStatusCode;
    for (final node in candidates) {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 7)
        ..userAgent = 'OpenWakeUp-OTA/${_currentVersion.versionName}';
      try {
        final targetUrl = node.rewriteUrl(apiUrl);
        final req = await client
            .getUrl(Uri.parse(targetUrl))
            .timeout(const Duration(seconds: 8));
        req.headers.set('Accept', 'application/vnd.github+json');
        final res = await req.close().timeout(const Duration(seconds: 8));
        final body = await res
            .transform(utf8.decoder)
            .join()
            .timeout(const Duration(seconds: 8));

        lastStatusCode = res.statusCode;
        if (res.statusCode == 404) {
          await _prefs?.setInt(
            _kLastCheckMs,
            DateTime.now().millisecondsSinceEpoch,
          );
          _latestRelease = null;
          _stage = OtaStage.upToDate;
          notifyListeners();
          return false;
        }
        if (res.statusCode != 200) {
          // On 403 (rate limit) or 5xx, try next mirror seamlessly.
          continue;
        }

        final decoded = jsonDecode(body);
        if (decoded is! Map<String, dynamic>) continue;
        final release = OtaRelease.fromGitHubJson(decoded);
        if (release == null) continue;

        _rememberWorkingMirror(node);
        await _prefs?.setInt(
          _kLastCheckMs,
          DateTime.now().millisecondsSinceEpoch,
        );

        _latestRelease = release;
        if (compareSemVer(release.version, _currentVersion.versionName) > 0) {
          _stage = OtaStage.available;
          notifyListeners();
          return true;
        } else {
          _stage = OtaStage.upToDate;
          notifyListeners();
          return false;
        }
      } catch (_) {
        // Try next candidate mirror / direct route.
      } finally {
        client.close(force: true);
      }
    }

    if (silent) {
      _stage = OtaStage.idle;
    } else {
      _stage = OtaStage.error;
      _errorMessage = lastStatusCode == 403
          ? '请求过于频繁，请稍后再试'
          : '无法连接更新源，请检查网络';
    }
    notifyListeners();
    return false;
  }

  /// Streams the APK through verified GitHub mirrors (with automatic failover,
  /// stall detection, APK header verification, size check, and SHA-256 check).
  Future<ApkInstallResult?> downloadAndInstall() async {
    final release = _latestRelease;
    if (release == null) return null;

    if (!release.hasApk) {
      if (release.htmlUrl.isNotEmpty) {
        await _bridge.openUrl(release.htmlUrl);
      }
      return null;
    }

    if (!_bridge.isSupported) {
      final firstNode = buildDownloadCandidateNodes(
        route: _route,
        stickyMirrorId: _stickyMirrorId,
      ).first;
      await _bridge.openUrl(firstNode.rewriteUrl(release.apkUrl!));
      return null;
    }

    final cacheDirPath = await _bridge.getOtaCacheDir();
    if (cacheDirPath == null || cacheDirPath.isEmpty) {
      _stage = OtaStage.error;
      _errorMessage = '无法访问缓存目录';
      notifyListeners();
      return ApkInstallResult.failed;
    }

    // Remove stale APK files in ota cache before downloading
    try {
      final dir = Directory(cacheDirPath);
      if (await dir.exists()) {
        await for (final entity in dir.list()) {
          if (entity is File && entity.path.toLowerCase().endsWith('.apk')) {
            await entity.delete();
          }
        }
      }
    } catch (_) {}

    final safeName = (release.apkName ?? 'OpenWakeUp-${release.tagName}.apk')
        .replaceAll(RegExp(r'[^a-zA-Z0-9._+-]'), '_');
    final targetFile = File('$cacheDirPath${Platform.pathSeparator}$safeName');

    _downloadCancelled = false;
    _stage = OtaStage.downloading;
    _downloadProgress = 0.0;
    _downloadedBytes = 0;
    _totalBytes = release.apkSizeBytes;
    _downloadedFilePath = null;
    _errorMessage = null;
    notifyListeners();

    final candidates = buildDownloadCandidateNodes(
      route: _route,
      stickyMirrorId: _stickyMirrorId,
    );

    for (final node in candidates) {
      if (_downloadCancelled) break;

      _activeNodeLabel = node.label;
      _downloadProgress = 0.0;
      _downloadedBytes = 0;
      _totalBytes = release.apkSizeBytes;
      notifyListeners();

      final ok = await _tryDownloadFromNode(
        node: node,
        release: release,
        targetFile: targetFile,
      );
      if (ok) {
        _rememberWorkingMirror(node);
        _downloadProgress = 1.0;
        _downloadedFilePath = targetFile.path;
        _stage = OtaStage.readyToInstall;
        notifyListeners();
        return await installDownloaded();
      }
    }

    if (_downloadCancelled) {
      _stage = OtaStage.available;
      _activeNodeLabel = '';
      _downloadProgress = 0.0;
      _downloadedBytes = 0;
      notifyListeners();
      return null;
    }

    _stage = OtaStage.error;
    _activeNodeLabel = '';
    _errorMessage = '下载失败，请切换线路重试或浏览器打开';
    notifyListeners();
    return ApkInstallResult.failed;
  }

  Future<bool> _tryDownloadFromNode({
    required OtaMirrorNode node,
    required OtaRelease release,
    required File targetFile,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10)
      ..userAgent = 'OpenWakeUp-OTA/${_currentVersion.versionName}';
    _activeDownloadClient = client;

    IOSink? sink;
    try {
      if (await targetFile.exists()) await targetFile.delete();

      final targetUrl = node.rewriteUrl(release.apkUrl!);
      final req = await client
          .getUrl(Uri.parse(targetUrl))
          .timeout(const Duration(seconds: 12));
      req.followRedirects = true;
      req.maxRedirects = 8;
      final res = await req.close().timeout(const Duration(seconds: 15));

      if (res.statusCode != 200) {
        throw HttpException('HTTP ${res.statusCode}');
      }

      final contentLength = res.contentLength;
      if (contentLength > 0) {
        _totalBytes = contentLength;
      }

      sink = targetFile.openWrite();
      var received = 0;
      var lastNotifyMs = 0;
      final magicHeader = <int>[];
      var magicChecked = false;

      await for (final chunk in res.timeout(const Duration(seconds: 15))) {
        if (_downloadCancelled) {
          throw StateError('cancelled');
        }
        if (!magicChecked) {
          for (final b in chunk) {
            magicHeader.add(b);
            if (magicHeader.length == 4) break;
          }
          if (magicHeader.length >= 4) {
            magicChecked = true;
            if (!isValidApkMagicHeader(magicHeader)) {
              throw const FormatException('Not a valid APK archive');
            }
          }
        }
        sink.add(chunk);
        received += chunk.length;
        _downloadedBytes = received;
        if (_totalBytes > 0) {
          _downloadProgress = (received / _totalBytes).clamp(0.0, 1.0);
        }
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        if (nowMs - lastNotifyMs >= 80) {
          lastNotifyMs = nowMs;
          notifyListeners();
        }
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (!magicChecked || received < 1024 * 100) {
        throw const FormatException('Incomplete APK download');
      }

      final expectedSize = contentLength > 0
          ? contentLength
          : release.apkSizeBytes;
      if (expectedSize > 0 && received != expectedSize) {
        throw const FormatException('APK size mismatch');
      }

      if (release.apkSha256 != null) {
        final actualHash = await _bridge.sha256File(targetFile.path);
        if (actualHash != null &&
            actualHash.toLowerCase() != release.apkSha256!.toLowerCase()) {
          throw const FormatException('APK SHA-256 mismatch');
        }
      }

      return true;
    } catch (_) {
      await sink?.close();
      try {
        if (await targetFile.exists()) await targetFile.delete();
      } catch (_) {}
      return false;
    } finally {
      if (_activeDownloadClient == client) {
        _activeDownloadClient = null;
      }
      client.close(force: true);
    }
  }

  void cancelDownload() {
    if (_stage != OtaStage.downloading) return;
    _downloadCancelled = true;
    _activeDownloadClient?.close(force: true);
    _activeDownloadClient = null;
  }

  Future<ApkInstallResult> installDownloaded() async {
    final path = _downloadedFilePath;
    if (path == null || path.isEmpty) return ApkInstallResult.failed;
    final res = await _bridge.installApk(path);
    if (res == ApkInstallResult.failed) {
      _stage = OtaStage.error;
      _errorMessage = '拉起安装器失败';
      notifyListeners();
    }
    return res;
  }

  Future<void> openReleasePage() async {
    final url = _latestRelease?.htmlUrl.isNotEmpty == true
        ? _latestRelease!.htmlUrl
        : 'https://github.com/$repo/releases';
    await _bridge.openUrl(url);
  }

  Future<void> openRepository() async {
    await _bridge.openUrl('https://github.com/$repo');
  }

  Future<void> openLicensePage() async {
    await _bridge.openUrl('https://github.com/$repo/blob/main/LICENSE');
  }

  @override
  void dispose() {
    cancelDownload();
    super.dispose();
  }
}
