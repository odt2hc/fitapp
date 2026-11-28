// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

void downloadFileWeb(List<int> bytes, String fileName, String mimeType) {
  final u8List = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  final blob = html.Blob([u8List], mimeType);
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)
    ..setAttribute('download', fileName)
    ..style.display = 'none';

  html.document.body?.children.add(anchor);
  anchor.click();

  // Trì hoãn dọn dẹp URL blob sau 3 giây để đảm bảo tiến trình download của trình duyệt đã nhận dữ liệu
  Timer(const Duration(seconds: 3), () {
    anchor.remove();
    html.Url.revokeObjectUrl(url);
  });
}
