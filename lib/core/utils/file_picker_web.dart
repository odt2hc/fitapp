// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

class AppPickedFile {
  final String name;
  final Uint8List bytes;

  AppPickedFile({required this.name, required this.bytes});
}

/// Mở hộp thoại chọn file trên trình duyệt web sử dụng HTML5 File API
/// Hoạt động 100% không phụ thuộc vào plugin channel hay web_plugin_registrant
Future<AppPickedFile?> pickFileFromDevice({
  List<String> allowedExtensions = const ['xlsx', 'xls'],
}) async {
  final completer = Completer<AppPickedFile?>();

  final input = html.FileUploadInputElement();
  input.accept = allowedExtensions.map((ext) => '.$ext').join(',');

  // Ẩn input và gắn tạm vào DOM để đảm bảo browser không garbage collect
  input.style.display = 'none';
  html.document.body?.children.add(input);

  input.onChange.listen((event) {
    final files = input.files;
    if (files == null || files.isEmpty) {
      input.remove();
      if (!completer.isCompleted) completer.complete(null);
      return;
    }

    final file = files.first;
    final reader = html.FileReader();

    reader.onLoadEnd.listen((e) {
      input.remove();
      final result = reader.result;
      if (result is Uint8List) {
        if (!completer.isCompleted) {
          completer.complete(AppPickedFile(name: file.name, bytes: result));
        }
      } else if (result is ByteBuffer) {
        if (!completer.isCompleted) {
          completer.complete(AppPickedFile(name: file.name, bytes: result.asUint8List()));
        }
      } else if (result is List<int>) {
        if (!completer.isCompleted) {
          completer.complete(AppPickedFile(name: file.name, bytes: Uint8List.fromList(result)));
        }
      } else {
        if (!completer.isCompleted) completer.complete(null);
      }
    });

    reader.onError.listen((e) {
      input.remove();
      if (!completer.isCompleted) completer.complete(null);
    });

    reader.readAsArrayBuffer(file);
  });

  input.click();

  return completer.future;
}
