import 'dart:async';
import 'dart:io';

HttpClient? _activeHttpClient;

bool get isAndroidPlatform => Platform.isAndroid;

String get systemTempDirectoryPath => Directory.systemTemp.path;

Future<bool> apkFileExistsAndValid(String path) async {
  try {
    final file = File(path);
    if (!await file.exists()) return false;
    final len = await file.length();
    if (len < 1024 * 1024) return false;
    final header = await file.openRead(0, 4).first;
    return header.length >= 4 &&
        header[0] == 0x50 &&
        header[1] == 0x4B &&
        header[2] == 0x03 &&
        header[3] == 0x04;
  } catch (_) {
    return false;
  }
}

void cancelActiveApkDownload() {
  _activeHttpClient?.close(force: true);
  _activeHttpClient = null;
}

Future<String> downloadApkWithProgress({
  required List<String> candidateUrls,
  required String directoryPath,
  required String fileName,
  required void Function(double progress, String statusMessage) onProgress,
  required bool Function() isCancelled,
}) async {
  final dir = Directory(directoryPath);
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }

  final savePath = '${dir.path}/$fileName';
  final tempPath = '$savePath.part';
  final tempFile = File(tempPath);
  final finalFile = File(savePath);

  if (await apkFileExistsAndValid(savePath)) {
    onProgress(1.0, 'Đã sẵn sàng gói cài đặt!');
    return savePath;
  }

  if (await tempFile.exists()) {
    try {
      await tempFile.delete();
    } catch (_) {}
  }

  HttpClientResponse? response;
  Object? lastConnectError;

  for (final urlStr in candidateUrls) {
    try {
      cancelActiveApkDownload();
      _activeHttpClient = HttpClient()
        ..connectionTimeout = const Duration(seconds: 20)
        ..idleTimeout = const Duration(seconds: 45);

      final uri = Uri.parse(urlStr);
      final req = await _activeHttpClient!.getUrl(uri);
      req.headers.set(HttpHeaders.userAgentHeader, 'FitApp-OTA/1.7');
      req.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      req.followRedirects = true;
      req.maxRedirects = 8;
      final res = await req.close().timeout(const Duration(seconds: 30));
      final contentType = res.headers.contentType?.mimeType.toLowerCase() ?? '';

      if (res.statusCode == 200 && !contentType.contains('text/html')) {
        response = res;
        break;
      } else {
        await res.drain<void>();
        lastConnectError = 'Máy chủ trả về mã ${res.statusCode} ($contentType)';
      }
    } catch (err) {
      lastConnectError = err;
    }
  }

  if (response == null) {
    throw Exception(
      'Không thể kết nối tới máy chủ tải bản cập nhật (${lastConnectError ?? "timeout"}).',
    );
  }

  final totalBytes = response.contentLength;
  int receivedBytes = 0;
  int lastUiUpdateMs = 0;
  final IOSink sink = tempFile.openWrite();
  bool sinkClosed = false;

  try {
    await for (final chunk in response) {
      if (isCancelled()) {
        await sink.close();
        sinkClosed = true;
        throw Exception('Đã hủy tải xuống.');
      }
      sink.add(chunk);
      receivedBytes += chunk.length;

      final nowMs = DateTime.now().millisecondsSinceEpoch;
      if (nowMs - lastUiUpdateMs >= 100 || (totalBytes > 0 && receivedBytes >= totalBytes)) {
        lastUiUpdateMs = nowMs;
        final mbReceived = (receivedBytes / (1024 * 1024)).toStringAsFixed(1);
        if (totalBytes > 0) {
          final pct = (receivedBytes / totalBytes).clamp(0.0, 1.0);
          final mbTotal = (totalBytes / (1024 * 1024)).toStringAsFixed(1);
          onProgress(pct, 'Đang tải: $mbReceived / $mbTotal MB');
        } else {
          onProgress(0.0, 'Đang tải: $mbReceived MB...');
        }
      }
    }

    await sink.flush();
    await sink.close();
    sinkClosed = true;
  } finally {
    if (!sinkClosed) {
      try {
        await sink.close();
      } catch (_) {}
    }
  }

  if (totalBytes > 0 && receivedBytes < totalBytes) {
    throw Exception('Kết nối bị ngắt giữa chừng ($receivedBytes / $totalBytes bytes).');
  }

  if (!await apkFileExistsAndValid(tempPath)) {
    try {
      await tempFile.delete();
    } catch (_) {}
    throw Exception('Gói cài đặt tải về không hợp lệ hoặc bị hỏng.');
  }

  if (await finalFile.exists()) {
    try {
      await finalFile.delete();
    } catch (_) {}
  }
  await tempFile.rename(savePath);
  return savePath;
}
