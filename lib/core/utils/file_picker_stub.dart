import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';

class AppPickedFile {
  final String name;
  final Uint8List bytes;

  AppPickedFile({required this.name, required this.bytes});
}

Future<AppPickedFile?> pickFileFromDevice({
  List<String> allowedExtensions = const ['xlsx', 'xls'],
}) async {
  try {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: allowedExtensions,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    return AppPickedFile(name: file.name, bytes: bytes);
  } catch (e) {
    print('Pick file stub error: $e');
    return null;
  }
}
