import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitapp/services/excel_export_import_service.dart';

void main() {
  test('Test parse real-world PT coaching Excel: Miên Ngụy.xlsx', () {
    final file = File('/Users/odt2hc/Downloads/Miên Ngụy.xlsx');
    expect(file.existsSync(), isTrue);

    final rawBytes = file.readAsBytesSync();
    final result = ExcelExportImportService.parseExcelWorkoutFile(
      rawBytes,
      fileName: 'Miên Ngụy.xlsx',
    );

    print('=== MIÊN NGỤY RESULT ===');
    print('Success: ${result.success}');
    print('Message: ${result.message}');
    print('Total Weeks: ${result.totalWeeks}');
    print('Total Sessions: ${result.totalSessions}');
    print('Total Exercises: ${result.totalExercises}');
    print('Total Sets: ${result.totalSets}');

    expect(result.success, isTrue);
    expect(result.sessions.isNotEmpty, isTrue);
    expect(result.totalSessions > 0, isTrue);
    expect(result.totalExercises > 0, isTrue);
  });

  test('Test parse real-world PT coaching Excel: Thắng\'s Training log.xlsx', () {
    final file = File('/Users/odt2hc/Downloads/Thắng\'s Training log.xlsx');
    expect(file.existsSync(), isTrue);

    final rawBytes = file.readAsBytesSync();
    final result = ExcelExportImportService.parseExcelWorkoutFile(
      rawBytes,
      fileName: 'Thắng\'s Training log.xlsx',
    );

    print('=== THẮNG TRAINING LOG RESULT ===');
    print('Success: ${result.success}');
    print('Message: ${result.message}');
    print('Total Weeks: ${result.totalWeeks}');
    print('Total Sessions: ${result.totalSessions}');
    print('Total Exercises: ${result.totalExercises}');
    print('Total Sets: ${result.totalSets}');

    expect(result.success, isTrue);
    expect(result.sessions.isNotEmpty, isTrue);
    expect(result.totalSessions > 0, isTrue);
    expect(result.totalExercises > 0, isTrue);
  });
}
