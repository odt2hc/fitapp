import 'dart:async';

bool get isAndroidPlatform => false;

String get systemTempDirectoryPath => '';

Future<bool> apkFileExistsAndValid(String path) async => false;

Future<String> downloadApkWithProgress({
  required List<String> candidateUrls,
  required String directoryPath,
  required String fileName,
  required void Function(double progress, String statusMessage) onProgress,
  required bool Function() isCancelled,
}) async {
  throw UnsupportedError('Tải trực tiếp gói APK chỉ hỗ trợ trên hệ điều hành Android.');
}

void cancelActiveApkDownload() {}
