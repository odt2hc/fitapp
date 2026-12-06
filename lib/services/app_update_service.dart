import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_version.dart';
import '../core/utils/web_reloader.dart';
import 'ota_downloader_stub.dart'
    if (dart.library.io) 'ota_downloader_io.dart' as ota_io;

class AppReleaseInfo {
  final String versionName;
  final int buildNumber;
  final String releaseDate;
  final List<String> releaseNotes;
  final String downloadUrl;

  AppReleaseInfo({
    required this.versionName,
    required this.buildNumber,
    required this.releaseDate,
    required this.releaseNotes,
    required this.downloadUrl,
  });

  factory AppReleaseInfo.fromMap(Map<String, dynamic> map) {
    final rawNotes = (map['releaseNotes'] as List<dynamic>?) ?? [];
    final rawUrl = (map['downloadUrl'] as String?)?.trim() ?? '';
    return AppReleaseInfo(
      versionName: map['versionName']?.toString() ?? AppVersion.versionName,
      buildNumber: (map['buildNumber'] as num?)?.toInt() ?? AppVersion.buildNumber,
      releaseDate: map['releaseDate']?.toString() ?? AppVersion.releaseDate,
      releaseNotes: rawNotes.map((e) => e.toString()).toList(),
      downloadUrl: rawUrl.isNotEmpty ? rawUrl : AppVersion.defaultDownloadUrl,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'versionName': versionName,
      'buildNumber': buildNumber,
      'releaseDate': releaseDate,
      'releaseNotes': releaseNotes,
      'downloadUrl': downloadUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}

class AppUpdateService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static bool _hasAutoCheckedThisSession = false;
  static bool _isChecking = false;
  static StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _webReleaseSub;

  static const MethodChannel _installerChannel =
      MethodChannel('com.fitapp.fitapp/installer');

  /// Lắng nghe phiên bản mới theo thời gian thực trên nền tảng Web để tự động cập nhật (zero-click)
  static void startWebAutoUpdateListener() {
    if (!kIsWeb || _webReleaseSub != null) return;
    checkWebVersionNow();
    try {
      _webReleaseSub = _db
          .collection('system_config')
          .doc('app_release')
          .snapshots()
          .listen(
        (snap) {
          if (!snap.exists || snap.data() == null) return;
          final info = AppReleaseInfo.fromMap(snap.data()!);
          if (info.buildNumber > AppVersion.buildNumber) {
            triggerWebAutoReload(
              targetKey: '${info.versionName}+${info.buildNumber}',
              versionLabel: 'v${info.versionName}',
            );
          }
        },
        onError: (e) {
          debugPrint('Web auto-update listener notice: $e');
        },
      );
    } catch (e) {
      debugPrint('Web auto-update listener setup notice: $e');
    }
  }

  /// Lấy root BuildContext an toàn để không bị mất hiệu lực khi đóng PopupMenu / ModalBottomSheet
  static BuildContext _resolveSafeContext(BuildContext context) {
    try {
      if (context.mounted) {
        final rootNav = Navigator.maybeOf(context, rootNavigator: true);
        if (rootNav != null && rootNav.context.mounted) {
          return rootNav.context;
        }
      }
    } catch (_) {}
    return context;
  }

  /// Đồng bộ thông tin phiên bản mới nhất lên Firestore
  static Future<void> syncLatestReleaseToFirestore({String? preserveExistingUrl}) async {
    try {
      final chosenUrl = (preserveExistingUrl != null &&
              preserveExistingUrl.startsWith('http') &&
              preserveExistingUrl.contains(AppVersion.versionName))
          ? preserveExistingUrl
          : AppVersion.defaultDownloadUrl;

      final releaseData = AppReleaseInfo(
        versionName: AppVersion.versionName,
        buildNumber: AppVersion.buildNumber,
        releaseDate: AppVersion.releaseDate,
        releaseNotes: const [
          'Tự động Cập nhật Web 100% không cần chạm: bản Web (fitapp-pt.web.app) tự phát hiện bản mới theo thời gian thực, tự xóa cache cũ & tải lại phiên bản mới nhất mà không cần kiểm tra thủ công.',
          'Chuẩn Cơ sinh học S&C & Nắm bắt Mức Tạ: áp dụng Progressive Overload cho bài đa khớp chủ lực (Squat, RDL, DL...) và Double Progression cho bài cô lập, kèm trần an toàn theo Cân nặng & InBody.',
          'Chia sẻ Hồ sơ (Profile) Chế độ Chỉ Xem: tạo mã FIT-XXXXXX hoặc link Web (fitapp-pt.web.app/?share=...) để xem giáo án, InBody, dinh dưỡng & tiến độ mà không thể chỉnh sửa dữ liệu.',
          'Gợi ý bài tập tiếp theo & Combo Thân trên / Thân dưới thông minh kèm Cloud OTA 24/7 HTTPS.',
        ],
        downloadUrl: chosenUrl,
      );

      await _db
          .collection('system_config')
          .doc('app_release')
          .set(releaseData.toMap(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('Sync release notice: $e');
    }
  }

  /// Kiểm tra xem có phiên bản mới hơn phiên bản hiện tại hay không
  static Future<void> checkForUpdate(
    BuildContext context, {
    bool showNoUpdateMessage = false,
  }) async {
    if (kIsWeb) {
      checkWebVersionNow();
      return;
    }
    if (_isChecking) return;
    if (!showNoUpdateMessage && _hasAutoCheckedThisSession) {
      return;
    }
    _hasAutoCheckedThisSession = true;
    _isChecking = true;

    final safeCtx = _resolveSafeContext(context);

    if (showNoUpdateMessage && safeCtx.mounted) {
      ScaffoldMessenger.maybeOf(safeCtx)?.hideCurrentSnackBar();
      ScaffoldMessenger.maybeOf(safeCtx)?.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          backgroundColor: AppColors.bgCard,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: AppColors.borderCard),
          ),
          content: const Row(
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.accentPrimary,
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Đang kiểm tra bản cập nhật mới nhất...',
                  style: TextStyle(color: AppColors.textPrimary, fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      );
    }

    try {
      DocumentSnapshot<Map<String, dynamic>> doc;
      try {
        doc = await _db
            .collection('system_config')
            .doc('app_release')
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 8));
      } catch (_) {
        doc = await _db
            .collection('system_config')
            .doc('app_release')
            .get(const GetOptions(source: Source.serverAndCache))
            .timeout(const Duration(seconds: 5));
      }

      if (showNoUpdateMessage && safeCtx.mounted) {
        ScaffoldMessenger.maybeOf(safeCtx)?.hideCurrentSnackBar();
      }

      if (!doc.exists || doc.data() == null) {
        await syncLatestReleaseToFirestore();
        if (showNoUpdateMessage && safeCtx.mounted) {
          _showUpToDateSnackBar(safeCtx);
        }
        return;
      }

      final info = AppReleaseInfo.fromMap(doc.data()!);

      if (AppVersion.buildNumber > info.buildNumber) {
        await syncLatestReleaseToFirestore(preserveExistingUrl: info.downloadUrl);
        if (showNoUpdateMessage && safeCtx.mounted) {
          _showUpToDateSnackBar(safeCtx);
        }
        return;
      }

      if (info.buildNumber > AppVersion.buildNumber) {
        if (safeCtx.mounted) {
          _showUpdateModal(safeCtx, info);
        }
      } else {
        if (showNoUpdateMessage && safeCtx.mounted) {
          _showUpToDateSnackBar(safeCtx);
        }
      }
    } catch (e) {
      debugPrint('Check update error: $e');
      if (showNoUpdateMessage && safeCtx.mounted) {
        ScaffoldMessenger.maybeOf(safeCtx)?.hideCurrentSnackBar();
        _showCheckErrorSnackBar(safeCtx);
      }
    } finally {
      _isChecking = false;
    }
  }

  static void _showUpToDateSnackBar(BuildContext context) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: AppColors.bgCard,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFF10B981), width: 1),
        ),
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 20),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Bạn đang dùng phiên bản mới nhất (${AppVersion.formatted})!',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static void _showCheckErrorSnackBar(BuildContext context) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: AppColors.bgCard,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AppColors.statusWarning.withOpacity(0.8), width: 1),
        ),
        content: const Row(
          children: [
            Icon(Icons.wifi_off_rounded, color: AppColors.statusWarning, size: 20),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Không thể kết nối máy chủ cập nhật. Vui lòng kiểm tra Wi-Fi/4G và thử lại.',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 12.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static void _showUpdateModal(BuildContext context, AppReleaseInfo info) {
    final rootCtx = _resolveSafeContext(context);
    if (!rootCtx.mounted) return;

    showModalBottomSheet(
      context: rootCtx,
      isScrollControlled: true,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final maxSheetHeight = MediaQuery.of(sheetCtx).size.height * 0.85;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxSheetHeight),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.borderCard,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.accentPrimary.withOpacity(0.15),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.accentPrimary.withOpacity(0.4)),
                      ),
                      child: const Icon(
                        Icons.rocket_launch_rounded,
                        color: AppColors.accentPrimary,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'CẬP NHẬT PHIÊN BẢN MỚI',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: AppColors.textPrimary,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: AppColors.accentPrimary,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  'v${info.versionName}',
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Build ${info.buildNumber} • ${info.releaseDate}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textMuted,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (info.releaseNotes.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.bgInput,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.borderCard),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'ĐIỂM MỚI NỔI BẬT:',
                          style: TextStyle(
                            color: AppColors.accentSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.4,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...info.releaseNotes.map(
                          (note) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  '• ',
                                  style: TextStyle(
                                    color: AppColors.accentPrimary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    note,
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 12.5,
                                      height: 1.35,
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
                  const SizedBox(height: 20),
                ],
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentPrimary,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.system_update_rounded, color: Colors.black, size: 20),
                  label: const Text(
                    'CẬP NHẬT NGAY TRONG APP',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 0.3),
                  ),
                  onPressed: () {
                    Navigator.pop(sheetCtx);
                    if (rootCtx.mounted) {
                      _startInAppOtaUpdate(rootCtx, info);
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () => Navigator.pop(sheetCtx),
                  child: const Text(
                    'Để sau (Nhắc tôi lần sau)',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Future<bool> canRequestPackageInstalls() async {
    if (kIsWeb || !ota_io.isAndroidPlatform) return true;
    try {
      final res = await _installerChannel.invokeMethod<bool>('canRequestPackageInstalls');
      return res ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> openInstallSettings() async {
    if (kIsWeb || !ota_io.isAndroidPlatform) return;
    try {
      await _installerChannel.invokeMethod('openInstallSettings');
    } catch (e) {
      debugPrint('Open install settings notice: $e');
    }
  }

  static Future<String> getUpdateDirectory() async {
    try {
      final dir = await _installerChannel.invokeMethod<String>('getUpdateDir');
      if (dir != null && dir.isNotEmpty) return dir;
    } catch (_) {}
    try {
      final cache = await _installerChannel.invokeMethod<String>('getCacheDir');
      if (cache != null && cache.isNotEmpty) return cache;
    } catch (_) {}
    return ota_io.systemTempDirectoryPath;
  }

  static Future<void> cleanupOldApks({String? keepFileName}) async {
    if (kIsWeb || !ota_io.isAndroidPlatform) return;
    try {
      await _installerChannel.invokeMethod('cleanupOldApks', {'keepFileName': keepFileName});
    } catch (_) {}
  }

  static Future<String?> installApkFile(String filePath) async {
    if (kIsWeb || !ota_io.isAndroidPlatform) return 'Thiết bị hiện tại không phải Android.';
    try {
      final res = await _installerChannel.invokeMethod<bool>(
        'installApk',
        {'filePath': filePath},
      );
      return (res == true) ? null : 'Không thể mở trình cài đặt gói của hệ thống.';
    } on PlatformException catch (e) {
      debugPrint('InstallApk PlatformException: ${e.code} - ${e.message}');
      return e.message ?? 'Lỗi trình cài đặt (${e.code}).';
    } catch (e) {
      debugPrint('InstallApk error: $e');
      return e.toString();
    }
  }

  static void _startInAppOtaUpdate(BuildContext context, AppReleaseInfo info) {
    if (kIsWeb || !ota_io.isAndroidPlatform) {
      launchExternalUrl(info.downloadUrl);
      return;
    }

    final rootCtx = _resolveSafeContext(context);
    if (!rootCtx.mounted) return;

    showDialog(
      context: rootCtx,
      barrierDismissible: false,
      builder: (dialogCtx) => InAppUpdateProgressDialog(info: info),
    );
  }

  static Future<void> launchExternalUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        await launchUrl(uri);
      }
    } catch (e) {
      debugPrint('Launch update URL notice: $e');
    }
  }
}

class InAppUpdateProgressDialog extends StatefulWidget {
  final AppReleaseInfo info;

  const InAppUpdateProgressDialog({super.key, required this.info});

  @override
  State<InAppUpdateProgressDialog> createState() => _InAppUpdateProgressDialogState();
}

class _InAppUpdateProgressDialogState extends State<InAppUpdateProgressDialog>
    with WidgetsBindingObserver {
  double _progress = 0.0;
  String _statusMessage = 'Đang kết nối máy chủ cập nhật...';
  bool _isDownloading = false;
  bool _isInstalling = false;
  bool _needsPermission = false;
  bool _waitingForSettingsReturn = false;
  bool _cancelled = false;
  String? _errorMessage;
  String? _downloadedApkPath;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermissionAndStart();
  }

  @override
  void dispose() {
    _cancelled = true;
    WidgetsBinding.instance.removeObserver(this);
    ota_io.cancelActiveApkDownload();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _waitingForSettingsReturn && mounted) {
      _waitingForSettingsReturn = false;
      _onReturnedFromPermissionSettings();
    }
  }

  Future<void> _onReturnedFromPermissionSettings() async {
    final canInstall = await AppUpdateService.canRequestPackageInstalls();
    if (!mounted || !canInstall) return;
    setState(() {
      _needsPermission = false;
    });
    if (_downloadedApkPath != null &&
        await ota_io.apkFileExistsAndValid(_downloadedApkPath!)) {
      await _triggerInstall(_downloadedApkPath!);
    } else if (!_isDownloading) {
      await _startDownloadAndInstall();
    }
  }

  Future<void> _checkPermissionAndStart() async {
    final canInstall = await AppUpdateService.canRequestPackageInstalls();
    if (!mounted) return;
    if (!canInstall) {
      setState(() {
        _needsPermission = true;
      });
      return;
    }
    setState(() {
      _needsPermission = false;
    });
    await _startDownloadAndInstall();
  }

  List<String> _buildCandidateUrls() {
    final urls = <String>[];
    final primary = widget.info.downloadUrl.trim();
    if (primary.isNotEmpty) {
      urls.add(primary);
    }
    final versionedGitHubUrl =
        'https://github.com/${AppVersion.githubOwnerRepo}/releases/download/v${widget.info.versionName}/FitApp-v${widget.info.versionName}-release.apk';
    if (!urls.contains(versionedGitHubUrl)) {
      urls.add(versionedGitHubUrl);
    }
    const latestCloudUrl = '${AppVersion.otaServerBaseUrl}/FitApp-latest.apk';
    if (!urls.contains(latestCloudUrl)) {
      urls.add(latestCloudUrl);
    }
    return urls;
  }

  Future<void> _startDownloadAndInstall() async {
    if (_isDownloading) return;

    setState(() {
      _cancelled = false;
      _isDownloading = true;
      _progress = 0.0;
      _statusMessage = 'Đang kết nối tải v${widget.info.versionName}...';
      _isInstalling = false;
      _errorMessage = null;
    });

    try {
      final updateDir = await AppUpdateService.getUpdateDirectory();
      final filename = 'FitApp-v${widget.info.versionName}-b${widget.info.buildNumber}.apk';
      await AppUpdateService.cleanupOldApks(keepFileName: filename);

      final savedPath = await ota_io.downloadApkWithProgress(
        candidateUrls: _buildCandidateUrls(),
        directoryPath: updateDir,
        fileName: filename,
        isCancelled: () => !mounted || _cancelled,
        onProgress: (pct, msg) {
          if (!mounted) return;
          setState(() {
            _progress = pct;
            _statusMessage = msg;
          });
        },
      );

      _downloadedApkPath = savedPath;
      if (!mounted) return;

      setState(() {
        _isDownloading = false;
        _progress = 1.0;
        _isInstalling = true;
        _statusMessage = 'Tải xong 100%! Đang mở trình cài đặt...';
      });

      await _triggerInstall(savedPath);
    } catch (e) {
      if (!mounted || _cancelled) return;
      setState(() {
        _isDownloading = false;
        _isInstalling = false;
        _errorMessage =
            'Không thể hoàn tất tải bản cập nhật:\n${e.toString().replaceFirst("Exception: ", "")}';
      });
    }
  }

  Future<void> _triggerInstall(String filePath) async {
    final canInstall = await AppUpdateService.canRequestPackageInstalls();
    if (!canInstall && mounted) {
      setState(() {
        _isInstalling = false;
        _needsPermission = true;
      });
      return;
    }

    final errorMsg = await AppUpdateService.installApkFile(filePath);
    if (errorMsg != null && mounted) {
      setState(() {
        _isInstalling = false;
        _errorMessage = 'Không thể tự động mở trình cài đặt: $errorMsg\n'
            'Vui lòng bấm "Thử lại" hoặc tải thủ công bên dưới.';
      });
    }
  }

  String get _fallbackBrowserDownloadUrl {
    final primary = widget.info.downloadUrl.trim();
    if (primary.startsWith('http')) return primary;
    return '${AppVersion.otaServerBaseUrl}/FitApp-latest.apk';
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.bgCard,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.borderCard),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: (_needsPermission
                        ? const Color(0xFFFF9800)
                        : _errorMessage != null
                            ? AppColors.statusWarning
                            : _isInstalling
                                ? const Color(0xFF10B981)
                                : AppColors.accentPrimary)
                    .withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _needsPermission
                    ? Icons.security_rounded
                    : _errorMessage != null
                        ? Icons.warning_amber_rounded
                        : _isInstalling
                            ? Icons.check_circle_rounded
                            : Icons.system_update_rounded,
                color: _needsPermission
                    ? const Color(0xFFFF9800)
                    : _errorMessage != null
                        ? AppColors.statusWarning
                        : _isInstalling
                            ? const Color(0xFF10B981)
                            : AppColors.accentPrimary,
                size: 32,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _needsPermission
                  ? 'CẤP QUYỀN CÀI ĐẶT'
                  : _errorMessage != null
                      ? 'LỖI CẬP NHẬT'
                      : _isInstalling
                          ? 'ĐÃ SẴN SÀNG CÀI ĐẶT'
                          : 'ĐANG CẬP NHẬT TRONG APP',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: AppColors.textPrimary,
                letterSpacing: 0.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'FitApp v${widget.info.versionName} (Build ${widget.info.buildNumber})',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            if (_needsPermission) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF9800).withOpacity(0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFF9800).withOpacity(0.3)),
                ),
                child: const Text(
                  'Android yêu cầu cấp quyền "Cho phép từ nguồn này" để FitApp tự động cài đặt bản cập nhật.\n\nBấm nút bên dưới để gạt BẬT quyền cho FitApp, sau đó quay lại ứng dụng.',
                  style: TextStyle(color: AppColors.textPrimary, fontSize: 12, height: 1.45),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF9800),
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.settings_outlined, color: Colors.black, size: 18),
                  label: const Text(
                    'MỞ CÀI ĐẶT BẬT QUYỀN',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                  ),
                  onPressed: () {
                    _waitingForSettingsReturn = true;
                    AppUpdateService.openInstallSettings();
                  },
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textMuted,
                        side: const BorderSide(color: AppColors.borderCard),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Đóng'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accentPrimary,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _checkPermissionAndStart,
                      child: const Text(
                        'Tiếp tục',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ] else if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.bgInput,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.statusWarning.withOpacity(0.3)),
                ),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: AppColors.statusWarning, fontSize: 12, height: 1.4),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textMuted,
                        side: const BorderSide(color: AppColors.borderCard),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Đóng'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accentPrimary,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _startDownloadAndInstall,
                      child: const Text('Thử lại', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () {
                  final url = _fallbackBrowserDownloadUrl;
                  Navigator.pop(context);
                  AppUpdateService.launchExternalUrl(url);
                },
                child: const Text(
                  'Tải file APK qua trình duyệt',
                  style: TextStyle(color: AppColors.accentSecondary, fontSize: 12),
                ),
              ),
            ] else if (_isInstalling) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF10B981).withOpacity(0.4)),
                ),
                child: const Column(
                  children: [
                    Text(
                      'Tải về 100% thành công!',
                      style: TextStyle(
                        color: Color(0xFF10B981),
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Cửa sổ cài đặt hệ thống Android đang xuất hiện. Vui lòng bấm "Cập nhật" trên màn hình để hoàn tất (giữ nguyên 100% dữ liệu).',
                      style: TextStyle(color: AppColors.textPrimary, fontSize: 12, height: 1.4),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentPrimary,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.install_mobile_rounded, color: Colors.black, size: 18),
                  label: const Text(
                    'MỞ LẠI CỬA SỔ CÀI ĐẶT',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                  ),
                  onPressed: () async {
                    if (_downloadedApkPath != null &&
                        await ota_io.apkFileExistsAndValid(_downloadedApkPath!)) {
                      await _triggerInstall(_downloadedApkPath!);
                    } else {
                      await _startDownloadAndInstall();
                    }
                  },
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Đóng', style: TextStyle(color: AppColors.textMuted)),
              ),
            ] else ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: _progress > 0 ? _progress : null,
                  minHeight: 10,
                  backgroundColor: AppColors.bgInput,
                  valueColor: const AlwaysStoppedAnimation<Color>(AppColors.accentPrimary),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _statusMessage,
                      style: const TextStyle(
                        color: AppColors.accentPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${(_progress * 100).toInt()}%',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Bản cập nhật đang được tải trực tiếp vào máy và sẽ tự động mở cài đặt.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 11, height: 1.35),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textMuted,
                    side: const BorderSide(color: AppColors.borderCard),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    _cancelled = true;
                    ota_io.cancelActiveApkDownload();
                    Navigator.pop(context);
                  },
                  child: const Text('Hủy bỏ'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
