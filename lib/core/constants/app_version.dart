/// Thông số phiên bản ứng dụng chuẩn hoá cho FitApp
/// Được cập nhật đồng bộ với pubspec.yaml (version: 1.7.7+28)
class AppVersion {
  static const String versionName = '1.7.7';
  static const int buildNumber = 28;
  static const String releaseDate = '06/12/2026';

  /// Kho lưu trữ GitHub phát hành OTA Cloud 24/7 (miễn phí, HTTPS CDN toàn cầu)
  static const String githubOwnerRepo = 'odt2hc/fitapp';

  /// Địa chỉ máy chủ OTA Cloud 24/7 (GitHub Releases - hoạt động kể cả khi tắt máy local)
  static const String otaServerBaseUrl =
      'https://github.com/$githubOwnerRepo/releases/latest/download';
  static const String defaultDownloadUrl =
      'https://github.com/$githubOwnerRepo/releases/download/v$versionName/FitApp-v$versionName-release.apk';

  /// Dòng hiển thị phiên bản chuẩn
  static const String formatted = 'v$versionName (Build $buildNumber)';

  /// Dòng hiển thị đầy đủ
  static const String full = 'FitApp v$versionName+$buildNumber ($releaseDate)';
}
