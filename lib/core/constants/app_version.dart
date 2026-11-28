/// Thông số phiên bản ứng dụng chuẩn hoá cho FitApp
/// Được cập nhật đồng bộ với pubspec.yaml (version: 1.6.0+20)
class AppVersion {
  static const String versionName = '1.6.0';
  static const int buildNumber = 20;
  static const String releaseDate = '26/11/2026';

  /// Địa chỉ máy chủ OTA nội bộ mặc định (có thể ghi đè linh hoạt qua trường downloadUrl trên Firestore)
  static const String otaServerBaseUrl = 'http://192.168.88.228:8089';
  static const String defaultDownloadUrl =
      '$otaServerBaseUrl/FitApp-v$versionName-release.apk';

  /// Dòng hiển thị phiên bản chuẩn
  static const String formatted = 'v$versionName (Build $buildNumber)';

  /// Dòng hiển thị đầy đủ
  static const String full = 'FitApp v$versionName+$buildNumber ($releaseDate)';
}
