import 'dart:typed_data';
import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../core/utils/file_download_helper.dart';
import '../core/utils/fitness_calculators.dart';
import '../models/client.dart';
import '../models/biometrics.dart';
import '../models/meal_plan.dart';
import '../models/workout_session.dart';
import '../models/workout_exercise.dart';
import '../models/workout_set.dart';

class ExcelImportResult {
  final bool success;
  final String message;
  final List<WorkoutSession> sessions;
  final Map<String, dynamic>? clientMetadata;
  final Biometrics? initialBiometrics;
  final List<Biometrics> historicalBiometrics;
  final MealPlan? mealPlan;
  final int totalWeeks;
  final int totalSessions;
  final int totalExercises;
  final int totalSets;

  ExcelImportResult({
    required this.success,
    required this.message,
    this.sessions = const [],
    this.clientMetadata,
    this.initialBiometrics,
    this.historicalBiometrics = const [],
    this.mealPlan,
    this.totalWeeks = 0,
    this.totalSessions = 0,
    this.totalExercises = 0,
    this.totalSets = 0,
  });
}

class ExcelExportImportService {
  // =========================================================================
  // 1. XUẤT TOÀN BỘ GIÁO ÁN VÀ TIẾN ĐỘ RA FILE EXCEL (.XLSX)
  // =========================================================================
  static Future<bool> exportClientWorkoutExcel({
    required Client client,
    required List<WorkoutSession> sessions,
    Biometrics? latestBio,
  }) async {
    try {
      final excel = Excel.createExcel();

      // Xóa sheet mặc định nếu có
      const mainSheetName = 'LICH_SU_TAP_LUYEN';
      final sheet = excel[mainSheetName];
      excel.delete('Sheet1');

      // -----------------------------------------------------------------------
      // SHEET 1: CHI TIẾT TỪNG BUỔI TẬP VÀ MỨC TẠ (LICH_SU_TAP_LUYEN)
      // -----------------------------------------------------------------------
      sheet.appendRow([
        TextCellValue('Tuần'),
        TextCellValue('Buổi'),
        TextCellValue('Thứ'),
        TextCellValue('Ngày tập'),
        TextCellValue('Thời gian tập (phút)'),
        TextCellValue('Tên bài tập'),
        TextCellValue('Nhóm cơ'),
        TextCellValue('Hiệp'),
        TextCellValue('Mức tạ (kg)'),
        TextCellValue('Số Reps'),
        TextCellValue('RPE'),
        TextCellValue('Trạng thái'),
        TextCellValue('Ước tính 1RM (kg)'),
        TextCellValue('Volume hiệp (kg)'),
        TextCellValue('Ghi chú HLV / Kỹ thuật'),
      ]);

      // Sắp xếp buổi tập theo Tuần và Buổi
      final sortedSessions = List<WorkoutSession>.from(sessions)
        ..sort((a, b) {
          final w = a.weekNumber.compareTo(b.weekNumber);
          return w != 0 ? w : a.sessionNumber.compareTo(b.sessionNumber);
        });

      for (final s in sortedSessions) {
        final dateStr = s.startTime != null
            ? DateFormat('dd/MM/yyyy').format(s.startTime!)
            : DateFormat('dd/MM/yyyy').format(_calculateScheduledDate(s.weekNumber, s.dayOfWeek));
        final durMins = (s.endTime != null && s.startTime != null)
            ? s.endTime!.difference(s.startTime!).inMinutes
            : 45;

        for (final ex in s.exercises) {
          for (final st in ex.sets) {
            final e1rm = (st.weightKg > 0 && st.reps > 0)
                ? FitnessCalculators.calculateEstimated1RM(
                    weightKg: st.weightKg,
                    completedReps: st.reps,
                    rpeNumeric: FitnessCalculators.parseRpe(st.rpe),
                  )
                : 0.0;

            final statusStr = st.isCompleted ? 'Hoàn thành' : 'Kế hoạch';

            sheet.appendRow([
              IntCellValue(s.weekNumber),
              IntCellValue(s.sessionNumber),
              TextCellValue(s.dayOfWeek),
              TextCellValue(dateStr),
              IntCellValue(durMins > 0 ? durMins : 45),
              TextCellValue(ex.exerciseName),
              TextCellValue(ex.primaryMuscle),
              IntCellValue(st.setNumber),
              DoubleCellValue(st.weightKg),
              IntCellValue(st.reps),
              TextCellValue(st.rpe),
              TextCellValue(statusStr),
              DoubleCellValue(double.parse(e1rm.toStringAsFixed(1))),
              DoubleCellValue(double.parse(st.volume.toStringAsFixed(1))),
              TextCellValue(s.coachNotes.isNotEmpty ? s.coachNotes : ''),
            ]);
          }
        }
      }

      // Nếu học viên mới chưa có buổi tập, tạo sẵn 1 dòng cấu trúc mẫu để PT dễ điền và nạp lại
      if (sortedSessions.isEmpty) {
        sheet.appendRow([
          const IntCellValue(1),
          const IntCellValue(1),
          TextCellValue('T2'),
          TextCellValue(DateFormat('dd/MM/yyyy').format(DateTime.now())),
          const IntCellValue(60),
          TextCellValue('HB ATG Squat (Mẫu khởi tạo)'),
          TextCellValue('Chân'),
          const IntCellValue(1),
          const DoubleCellValue(60.0),
          const IntCellValue(8),
          TextCellValue('@7'),
          TextCellValue('Kế hoạch'),
          const DoubleCellValue(74.4),
          const DoubleCellValue(480.0),
          TextCellValue('Điền bài tập, mức tạ, thời gian tập và ghi chú vào đây'),
        ]);
      }

      // -----------------------------------------------------------------------
      // SHEET 2: THÔNG TIN HỌC VIÊN & CHU KỲ (THONG_TIN_HOC_VIEN)
      // -----------------------------------------------------------------------
      final clientSheet = excel['THONG_TIN_HOC_VIEN'];
      clientSheet.appendRow([
        TextCellValue('Mục thông tin'),
        TextCellValue('Giá trị'),
      ]);

      clientSheet.appendRow([TextCellValue('Họ và tên'), TextCellValue(client.fullName)]);
      clientSheet.appendRow([TextCellValue('Giới tính'), TextCellValue(client.gender)]);
      clientSheet.appendRow([TextCellValue('Năm sinh'), IntCellValue(client.birthYear)]);
      clientSheet.appendRow([TextCellValue('Tuổi'), IntCellValue(client.age)]);
      clientSheet.appendRow([TextCellValue('Chiều cao (cm)'), DoubleCellValue(client.height)]);
      clientSheet.appendRow([TextCellValue('Mục tiêu'), TextCellValue(client.primaryGoal)]);
      clientSheet.appendRow([TextCellValue('Chu kỳ tập luyện'), IntCellValue(client.cycleNumber)]);
      clientSheet.appendRow([TextCellValue('Trạng thái'), TextCellValue(client.status == 'finished' ? 'FINISHED (Hoàn thành)' : 'Đang tập')]);
      clientSheet.appendRow([TextCellValue('Ngày bắt đầu'), TextCellValue(DateFormat('dd/MM/yyyy').format(client.startDate))]);
      clientSheet.appendRow([TextCellValue('Ngày kết thúc / Dự kiến'), TextCellValue(DateFormat('dd/MM/yyyy').format(client.endDate))]);
      if (latestBio != null) {
        clientSheet.appendRow([TextCellValue('Thể trọng gần nhất (kg)'), DoubleCellValue(latestBio.weight)]);
        if (latestBio.skeletalMuscleMass != null) {
          clientSheet.appendRow([TextCellValue('Khối lượng cơ bắp SMM (kg)'), DoubleCellValue(latestBio.skeletalMuscleMass!)]);
        }
        if (latestBio.bodyFatPct != null) {
          clientSheet.appendRow([TextCellValue('Tỷ lệ mỡ PBF (%)'), DoubleCellValue(latestBio.bodyFatPct!)]);
        }
      }

      // -----------------------------------------------------------------------
      // SHEET 3: BẢNG KỶ LỤC CÁ NHÂN (KY_LUC_PR)
      // -----------------------------------------------------------------------
      final prSheet = excel['KY_LUC_PR'];
      prSheet.appendRow([
        TextCellValue('Bài tập chính'),
        TextCellValue('Kỷ lục 1RM cao nhất (kg)'),
        TextCellValue('Tỷ lệ sức mạnh (x Thể trọng)'),
        TextCellValue('Phân hạng sức mạnh'),
      ]);

      final squatMax = _extractMaxLift1Rm(sessions, 'squat');
      final benchMax = _extractMaxLift1Rm(sessions, 'bench');
      final deadliftMax = _extractMaxLift1Rm(sessions, 'deadlift');
      final bw = latestBio?.weight ?? 0.0;

      prSheet.appendRow([
        TextCellValue('SQUAT (HB ATG / Back Squat)'),
        DoubleCellValue(squatMax),
        TextCellValue(bw > 0 && squatMax > 0 ? '${(squatMax / bw).toStringAsFixed(2)}x BW' : '--'),
        TextCellValue(bw > 0 && squatMax > 0 ? FitnessCalculators.getStrengthTier(liftType: 'squat', ratio: squatMax / bw) : '--'),
      ]);

      prSheet.appendRow([
        TextCellValue('BENCH PRESS (Barbell Bench)'),
        DoubleCellValue(benchMax),
        TextCellValue(bw > 0 && benchMax > 0 ? '${(benchMax / bw).toStringAsFixed(2)}x BW' : '--'),
        TextCellValue(bw > 0 && benchMax > 0 ? FitnessCalculators.getStrengthTier(liftType: 'bench', ratio: benchMax / bw) : '--'),
      ]);

      prSheet.appendRow([
        TextCellValue('DEADLIFT (Conventional / RDL)'),
        DoubleCellValue(deadliftMax),
        TextCellValue(bw > 0 && deadliftMax > 0 ? '${(deadliftMax / bw).toStringAsFixed(2)}x BW' : '--'),
        TextCellValue(bw > 0 && deadliftMax > 0 ? FitnessCalculators.getStrengthTier(liftType: 'deadlift', ratio: deadliftMax / bw) : '--'),
      ]);

      // Xuất file và tải về máy
      final fileBytes = excel.encode();
      if (fileBytes != null) {
        final safeName = client.fullName.replaceAll(RegExp(r'\s+'), '_');
        final fileName = 'GiaoAn_${safeName}_ChuKy${client.cycleNumber}_${DateFormat('yyyyMMdd').format(DateTime.now())}.xlsx';
        downloadFileWeb(
          fileBytes,
          fileName,
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        );
        return true;
      }
      return false;
    } catch (e) {
      print('Lỗi export Excel: $e');
      return false;
    }
  }

  // =========================================================================
  // 2. TẠO FILE EXCEL MẪU CHUẨN (TEMPLATE REFERENCE) ĐỂ PT SOẠN VÀ IMPORT VÀO
  // =========================================================================
  static Future<bool> exportSampleTemplateExcel() async {
    try {
      final excel = Excel.createExcel();
      const sheetName = 'LICH_SU_TAP_LUYEN';
      final sheet = excel[sheetName];
      excel.delete('Sheet1');

      sheet.appendRow([
        TextCellValue('Tuần'),
        TextCellValue('Buổi'),
        TextCellValue('Thứ'),
        TextCellValue('Ngày tập'),
        TextCellValue('Thời gian tập (phút)'),
        TextCellValue('Tên bài tập'),
        TextCellValue('Nhóm cơ'),
        TextCellValue('Hiệp'),
        TextCellValue('Mức tạ (kg)'),
        TextCellValue('Số Reps'),
        TextCellValue('RPE'),
        TextCellValue('Trạng thái'),
        TextCellValue('Ghi chú HLV / Kỹ thuật'),
      ]);

      // Dữ liệu mẫu tham chiếu chuẩn hoá: Tuần 1 (3 buổi) kèm ngày và thời gian tập
      final sampleRows = [
        // Buổi 1 (T2) - 60 phút
        [1, 1, 'T2', '18/11/2026', 60, 'HB ATG Squat', 'Chân', 1, 60.0, 8, '@7', 'Hoàn thành', 'Khởi động chuẩn form ATG, mở gối'],
        [1, 1, 'T2', '18/11/2026', 60, 'HB ATG Squat', 'Chân', 2, 70.0, 6, '@8', 'Hoàn thành', 'Sâu ATG chuẩn'],
        [1, 1, 'T2', '18/11/2026', 60, 'HB ATG Squat', 'Chân', 3, 75.0, 6, '@8.5', 'Hoàn thành', 'Top set, giữ thân người vững'],
        [1, 1, 'T2', '18/11/2026', 60, 'Barbell Bench Press', 'Ngực', 1, 50.0, 8, '@7', 'Hoàn thành', 'Khóa vai chắc, hạ ngực kiểm soát'],
        [1, 1, 'T2', '18/11/2026', 60, 'Barbell Bench Press', 'Ngực', 2, 55.0, 6, '@8', 'Hoàn thành', 'Đẩy đều 2 tay'],
        [1, 1, 'T2', '18/11/2026', 60, 'Romanian Deadlift (RDL)', 'Chân', 1, 50.0, 10, '@7.5', 'Hoàn thành', 'Căng đùi sau, lưng thẳng'],
        [1, 1, 'T2', '18/11/2026', 60, 'Romanian Deadlift (RDL)', 'Chân', 2, 60.0, 8, '@8', 'Hoàn thành', 'Khóa hông tốt'],

        // Buổi 2 (T4) - 55 phút
        [1, 2, 'T4', '20/11/2026', 55, 'Lat Pulldown', 'Lưng', 1, 40.0, 10, '@7', 'Hoàn thành', 'Kéo chạm ngực trên, siết xô'],
        [1, 2, 'T4', '20/11/2026', 55, 'Lat Pulldown', 'Lưng', 2, 45.0, 8, '@8', 'Hoàn thành', 'Kiểm soát nhịp ecc 3s'],
        [1, 2, 'T4', '20/11/2026', 55, 'Barbell Z-Press', 'Vai', 1, 30.0, 8, '@7.5', 'Hoàn thành', 'Gồng core tốt, lưng thẳng sàn'],
        [1, 2, 'T4', '20/11/2026', 55, 'Barbell Z-Press', 'Vai', 2, 35.0, 6, '@8', 'Hoàn thành', 'Khóa cùi chỏ đỉnh'],
        [1, 2, 'T4', '20/11/2026', 55, 'Leg Extension', 'Chân', 1, 35.0, 12, '@8', 'Hoàn thành', 'Căng cơ đùi trước'],
        [1, 2, 'T4', '20/11/2026', 55, 'Leg Extension', 'Chân', 2, 40.0, 10, '@8.5', 'Hoàn thành', 'Giữ đỉnh 1 giây'],

        // Buổi 3 (T6) - 60 phút
        [1, 3, 'T6', '22/11/2026', 60, 'Conventional Deadlift', 'Lưng', 1, 80.0, 6, '@7.5', 'Hoàn thành', 'Gồng lats khóa tạ, kéo dứt khoát'],
        [1, 3, 'T6', '22/11/2026', 60, 'Conventional Deadlift', 'Lưng', 2, 90.0, 5, '@8.5', 'Hoàn thành', 'Khóa hông dứt khoát'],
        [1, 3, 'T6', 'DB Incline Bench Press', 'Ngực', 1, 20.0, 10, '@8', 'Hoàn thành', 'Góc dốc 30 độ'],
        [1, 3, 'T6', 'DB Incline Bench Press', 'Ngực', 2, 22.5, 8, '@8.5', 'Hoàn thành', 'Căng ngực trên'],
        [1, 3, 'T6', 'Hanging Leg Raise', 'Bụng', 1, 0.0, 12, '@8', 'Hoàn thành', 'Cuộn hông chuẩn'],
        [1, 3, 'T6', 'Hanging Leg Raise', 'Bụng', 2, 0.0, 10, '@8.5', 'Hoàn thành', 'Không đung đưa người'],
      ];

      for (final r in sampleRows) {
        sheet.appendRow([
          IntCellValue(r[0] as int),
          IntCellValue(r[1] as int),
          TextCellValue(r[2] as String),
          TextCellValue(r[3] as String),
          IntCellValue(r[4] as int),
          TextCellValue(r[5] as String),
          TextCellValue(r[6] as String),
          IntCellValue(r[7] as int),
          DoubleCellValue((r[8] as num).toDouble()),
          IntCellValue(r[9] as int),
          TextCellValue(r[10] as String),
          TextCellValue(r[11] as String),
          TextCellValue(r[12] as String),
        ]);
      }

      // Sheet thông tin học viên mẫu
      final clientSheet = excel['THONG_TIN_HOC_VIEN'];
      clientSheet.appendRow([TextCellValue('Mục thông tin'), TextCellValue('Giá trị mẫu')]);
      clientSheet.appendRow([TextCellValue('Họ và tên'), TextCellValue('Học viên mẫu BDWonderland')]);
      clientSheet.appendRow([TextCellValue('Giới tính'), TextCellValue('Nam')]);
      clientSheet.appendRow([TextCellValue('Năm sinh'), const IntCellValue(1996)]);
      clientSheet.appendRow([TextCellValue('Chiều cao (cm)'), const DoubleCellValue(175.0)]);
      clientSheet.appendRow([TextCellValue('Mục tiêu'), TextCellValue('Tăng sức mạnh')]);

      final fileBytes = excel.encode();
      if (fileBytes != null) {
        downloadFileWeb(
          fileBytes,
          'Template_Giao_An_Excel_BDWonderland.xlsx',
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        );
        return true;
      }
      return false;
    } catch (e) {
      print('Lỗi export template mẫu: $e');
      return false;
    }
  }

  // =========================================================================
  // BẢO VỆ & SỬA LỖI EXCEL: Chống crash unhandled Null check trong package:excel
  // Khi file có các thẻ <si> trùng lặp trong sharedStrings.xml (Google Sheets / Excel)
  // =========================================================================
  static Uint8List _sanitizeExcelBytes(Uint8List bytes) {
    try {
      final archive = ZipDecoder().decodeBytes(bytes);
      ArchiveFile? sharedStringsFile;
      int sharedIndex = -1;
      for (int i = 0; i < archive.length; i++) {
        if (archive[i].name.toLowerCase() == 'xl/sharedstrings.xml') {
          sharedStringsFile = archive[i];
          sharedIndex = i;
          break;
        }
      }
      if (sharedStringsFile == null) return bytes;

      final contentBytes = sharedStringsFile.content as List<int>;
      final xmlStr = utf8.decode(contentBytes);

      int counter = 0;
      final modifiedXmlStr = xmlStr.replaceAllMapped(
        RegExp(r'<si(\s*|\s+[^>]*)>'),
        (match) => '<si _u="${counter++}"${match.group(1)?.replaceFirst(RegExp(r'^\s*'), ' ') ?? ''}>',
      );

      final newArchive = Archive();
      for (int i = 0; i < archive.length; i++) {
        final f = archive[i];
        if (i == sharedIndex) {
          final newBytes = utf8.encode(modifiedXmlStr);
          newArchive.addFile(ArchiveFile(f.name, newBytes.length, newBytes));
        } else {
          newArchive.addFile(f);
        }
      }

      final encoded = ZipEncoder().encode(newArchive);
      if (encoded != null) {
        return Uint8List.fromList(encoded);
      }
    } catch (e) {
      print('Sanitize error (fallback to raw bytes): $e');
    }
    return bytes;
  }

  // =========================================================================
  // 3. IMPORT TOÀN BỘ GIÁO ÁN VÀ LỊCH SỬ TỪ FILE EXCEL (.XLSX)
  // Hỗ trợ cả 2 định dạng:
  // (A) Bảng phẳng Flat Table (LICH_SU_TAP_LUYEN, WORKOUT, ROUTINE...)
  // (B) File giáo án đa sheet của PT (Mỗi sheet 1 Tuần: Week 1, Week 2, Bulk 1, Deload...)
  // =========================================================================
  static ExcelImportResult parseExcelWorkoutFile(
    Uint8List bytes, {
    String? fileName,
    DateTime? clientStartDate,
  }) {
    try {
      final safeBytes = _sanitizeExcelBytes(bytes);
      final excel = Excel.decodeBytes(safeBytes);
      final formulaMap = _extractFormulaCachedValuesFromBytes(bytes);

      // Ưu tiên 1: Kiểm tra xem có sheet bảng phẳng chuẩn (Flat Table) không
      Sheet? flatSheet;
      for (final tableName in excel.tables.keys) {
        final upper = tableName.toUpperCase();
        if (upper.contains('LICH_SU') || upper.contains('TAP_LUYEN') || upper.contains('WORKOUT') || upper.contains('ROUTINE')) {
          flatSheet = excel.tables[tableName];
          break;
        }
      }
      if (flatSheet != null && _isFlatTableSheet(flatSheet)) {
        return _parseFlatTableSheet(
          excel,
          flatSheet,
          fileName: fileName,
          clientStartDate: clientStartDate,
          formulaMap: formulaMap,
        );
      }

      // Ưu tiên 2: Kiểm tra cấu trúc Giáo án đa Sheet (Multi-Sheet Coaching Routine: Week 1, Week 2, Bulk 1, Deload...)
      final multiSheetResult = _parseMultiSheetCoachingWorkbook(
        excel,
        fileName: fileName,
        clientStartDate: clientStartDate,
        formulaMap: formulaMap,
      );
      if (multiSheetResult.success && multiSheetResult.sessions.isNotEmpty) {
        return multiSheetResult;
      }

      // Ưu tiên 3: Thử kiểm tra sheet đầu tiên xem có phải là bảng phẳng không
      final firstSheet = excel.tables.values.firstOrNull;
      if (firstSheet != null && _isFlatTableSheet(firstSheet)) {
        return _parseFlatTableSheet(
          excel,
          firstSheet,
          fileName: fileName,
          clientStartDate: clientStartDate,
          formulaMap: formulaMap,
        );
      }

      return ExcelImportResult(
        success: false,
        message: 'Không tìm thấy dữ liệu giáo án phù hợp trong các sheet của file Excel.',
      );
    } catch (e) {
      print('Lỗi parse file Excel: $e');
      return ExcelImportResult(
        success: false,
        message: 'Định dạng file Excel không hợp lệ hoặc bị lỗi: $e',
      );
    }
  }

  static bool _isFlatTableSheet(Sheet sheet) {
    if (sheet.rows.isEmpty) return false;
    final firstRow = sheet.rows.first;
    bool hasWeek = false;
    bool hasExercise = false;
    for (final cell in firstRow) {
      final text = _getCellValueString(cell).toLowerCase().trim();
      if (text.contains('tuần') || text.contains('tuan') || text == 'w' || text.contains('week')) {
        hasWeek = true;
      }
      if (text.contains('bài tập') || text.contains('bai tap') || text == 'exercise' || text.contains('tên bài')) {
        hasExercise = true;
      }
    }
    return hasWeek && hasExercise;
  }

  // Phân tích sheet định dạng bảng phẳng (Flat Table)
  static ExcelImportResult _parseFlatTableSheet(
    Excel excel,
    Sheet targetSheet, {
    String? fileName,
    DateTime? clientStartDate,
    Map<String, Map<String, String>>? formulaMap,
  }) {
    // Phân tích hàng tiêu đề để lập bản đồ cột động
    final headerRow = targetSheet.rows.first;
    int colWeek = -1;
    int colSession = -1;
    int colDay = -1;
    int colDate = -1;
    int colDuration = -1;
    int colExercise = -1;
    int colMuscle = -1;
    int colSet = -1;
    int colWeight = -1;
    int colReps = -1;
    int colRpe = -1;
    int colStatus = -1;
    int colNotes = -1;

    for (int i = 0; i < headerRow.length; i++) {
      final text = _getCellValueString(headerRow[i]).toLowerCase().trim();
      if (text.contains('tuần') || text.contains('tuan') || text == 'w' || text.contains('week')) {
        colWeek = i;
      } else if (text.contains('buổi') || text.contains('buoi') || text == 's' || text.contains('session')) {
        colSession = i;
      } else if (text.contains('ngày') || text.contains('ngay') || text.contains('date')) {
        colDate = i;
      } else if (text.contains('thời gian') || text.contains('thoi gian') || text.contains('thời lượng') || text.contains('thoi luong') || text.contains('duration') || text.contains('phút') || text.contains('minutes')) {
        colDuration = i;
      } else if (text.contains('thứ') || text.contains('thu') || text.contains('day')) {
        colDay = i;
      } else if (text.contains('bài tập') || text.contains('bai tap') || text.contains('tên') || text.contains('exercise')) {
        colExercise = i;
      } else if (text.contains('cơ') || text.contains('nhóm') || text.contains('muscle')) {
        colMuscle = i;
      } else if (text.contains('hiệp') || text.contains('hiep') || text.contains('set')) {
        colSet = i;
      } else if (text.contains('tạ') || text.contains('ta') || text.contains('weight') || text.contains('kg')) {
        colWeight = i;
      } else if (text.contains('reps') || text.contains('lần') || text.contains('rep')) {
        colReps = i;
      } else if (text.contains('rpe') || text.contains('cường độ')) {
        colRpe = i;
      } else if (text.contains('trạng thái') || text.contains('trang thai') || text.contains('status')) {
        colStatus = i;
      } else if (text.contains('ghi chú') || text.contains('ghi chu') || text.contains('note') || text.contains('nhận xét') || text.contains('nhan xet') || text.contains('dặn dò') || text.contains('kỹ thuật')) {
        colNotes = i;
      }
    }

    if (colWeek == -1) colWeek = 0;
    if (colSession == -1) colSession = 1;
    if (colDay == -1) colDay = 2;
    if (colExercise == -1) colExercise = 3;
    if (colMuscle == -1) colMuscle = 4;
    if (colSet == -1) colSet = 5;
    if (colWeight == -1) colWeight = 6;
    if (colReps == -1) colReps = 7;
    if (colRpe == -1) colRpe = 8;
    if (colStatus == -1) colStatus = 9;

    final Map<String, _SessionAccumulator> sessionMap = {};
    final Set<int> weeks = {};
    int totalSetsCount = 0;
    int totalExercisesCount = 0;

    for (int r = 1; r < targetSheet.rows.length; r++) {
      final row = targetSheet.rows[r];
      if (row.isEmpty) continue;

      final weekVal = _parseInt(row, colWeek, fallback: 1);
      final sessionVal = _parseInt(row, colSession, fallback: 1);
      final dayVal = _parseString(row, colDay, fallback: sessionVal == 1 ? 'T2' : (sessionVal == 2 ? 'T4' : 'T6'));
      final exName = _parseString(row, colExercise, fallback: '');
      if (exName.trim().isEmpty) continue;

      final muscleVal = _parseString(row, colMuscle, fallback: _inferMuscleGroup(exName));
      final setNum = _parseInt(row, colSet, fallback: 1);
      final weightKg = _parseWeightString(_getCellValueString(colWeight < row.length ? row[colWeight] : null));
      final reps = _parseInt(row, colReps, fallback: 8);
      final rpe = _parseString(row, colRpe, fallback: '@8');
      final statusText = _parseString(row, colStatus, fallback: 'hoàn thành').toLowerCase();
      final isCompleted = statusText.contains('hoàn thành') || statusText.contains('hoan thanh') || statusText.contains('done') || statusText.contains('completed') || statusText.contains('x');
      
      final durationMins = _parseDurationMinutes(row, colDuration, fallback: 45);
      final sessionDate = _parseDate(row, colDate);
      final noteText = colNotes >= 0 ? _parseString(row, colNotes, fallback: '') : '';

      weeks.add(weekVal);
      totalSetsCount++;

      final sessionKey = '$weekVal-$sessionVal';
      final acc = sessionMap.putIfAbsent(sessionKey, () => _SessionAccumulator(
        weekNumber: weekVal,
        sessionNumber: sessionVal,
        dayOfWeek: dayVal,
        durationMinutes: durationMins,
        scheduledDate: sessionDate,
      ));

      if (noteText.isNotEmpty) {
        acc.addNote(exName, noteText);
      }
      if (sessionDate != null && acc.scheduledDate == null) {
        acc.scheduledDate = sessionDate;
      }
      if (durationMins > 0 && acc.durationMinutes <= 45) {
        acc.durationMinutes = durationMins;
      }

      acc.addSet(
        exerciseName: exName,
        primaryMuscle: muscleVal,
        setNumber: setNum,
        weightKg: weightKg,
        reps: reps,
        rpe: rpe,
        isCompleted: isCompleted,
      );
    }

    if (sessionMap.isEmpty) {
      return ExcelImportResult(
        success: false,
        message: 'Không tìm thấy dữ liệu bài tập hợp lệ trong sheet.',
      );
    }

    final List<WorkoutSession> importedSessions = [];
    for (final acc in sessionMap.values) {
      final session = acc.build(baseStartDate: clientStartDate);
      importedSessions.add(session);
      totalExercisesCount += session.exercises.length;
    }

    importedSessions.sort((a, b) {
      final w = a.weekNumber.compareTo(b.weekNumber);
      return w != 0 ? w : a.sessionNumber.compareTo(b.sessionNumber);
    });

    final clientSheet = excel.tables['THONG_TIN_HOC_VIEN'];
    Map<String, dynamic>? clientMeta;
    if (clientSheet != null && clientSheet.rows.length > 1) {
      clientMeta = {};
      for (final row in clientSheet.rows.skip(1)) {
        if (row.length >= 2) {
          final key = _getCellValueString(row[0]).trim();
          final val = _getCellValueString(row[1]).trim();
          if (key.isNotEmpty && val.isNotEmpty) {
            clientMeta[key] = val;
          }
        }
      }
    }

    final bioData = _extractBiometricsFromWorkbook(excel, startDate: clientStartDate);
    final mealPlan = _extractMealPlanFromWorkbook(excel, formulaMap: formulaMap);
    final combinedMeta = <String, dynamic>{
      if (clientMeta != null) ...clientMeta,
      ...bioData.clientMeta,
    };

    return ExcelImportResult(
      success: true,
      message: 'Import thành công ${importedSessions.length} buổi tập qua ${weeks.length} tuần ($totalSetsCount hiệp tập)!',
      sessions: importedSessions,
      clientMetadata: combinedMeta,
      initialBiometrics: bioData.initialBio,
      historicalBiometrics: bioData.historical,
      mealPlan: mealPlan,
      totalWeeks: weeks.length,
      totalSessions: importedSessions.length,
      totalExercises: totalExercisesCount,
      totalSets: totalSetsCount,
    );
  }

  // =========================================================================
  // Phân tích file Excel đa sheet chuẩn HLV (Multi-Sheet Coaching Routine)
  // E.g.: Week 1..8, Bulk 1..8, Deload; Session 1, Session 2, Session 3...
  // =========================================================================
  static ExcelImportResult _parseMultiSheetCoachingWorkbook(
    Excel excel, {
    String? fileName,
    DateTime? clientStartDate,
    Map<String, Map<String, String>>? formulaMap,
  }) {
    // 1. Quét tìm metadata học viên (Tên, Mục tiêu, PT) từ các sheet Annual Plan, Dashboard, Thông tin...
    String? clientFullName;
    String? clientGoal;
    String? ptName;

    final extractedStartDate = _extractWorkbookStartDate(excel);
    final effectiveStartDate = clientStartDate ?? extractedStartDate;

    for (final sheetName in excel.tables.keys) {
      final lowerName = sheetName.toLowerCase();
      if (lowerName.contains('annual') || lowerName.contains('plan') || lowerName.contains('thông tin') ||
          lowerName.contains('thong_tin') || lowerName.contains('dashboard') || lowerName.contains('info')) {
        final s = excel.tables[sheetName]!;
        for (final row in s.rows) {
          for (int c = 0; c < row.length; c++) {
            final val = _getCellValueString(row[c]).trim();
            final lowerVal = val.toLowerCase();
            if (clientFullName == null && (lowerVal.contains('client name') || lowerVal.contains('tên học viên') || lowerVal == 'họ và tên' || lowerVal == 'họ tên')) {
              if (c + 1 < row.length) {
                final nextVal = _getCellValueString(row[c + 1]).trim();
                if (nextVal.isNotEmpty) clientFullName = nextVal;
              }
            }
            if (clientGoal == null && (lowerVal.contains('goal') || lowerVal.contains('mục tiêu'))) {
              if (c + 1 < row.length) {
                final nextVal = _getCellValueString(row[c + 1]).trim();
                if (nextVal.isNotEmpty) clientGoal = nextVal;
              }
            }
            if (ptName == null && (lowerVal == 'pt' || lowerVal.contains('huấn luyện viên') || lowerVal.contains('coach'))) {
              if (c + 1 < row.length) {
                final nextVal = _getCellValueString(row[c + 1]).trim();
                if (nextVal.isNotEmpty) ptName = nextVal;
              }
            }
          }
        }
      }
    }

    // Dự phòng tên học viên từ fileName
    if (clientFullName == null || clientFullName.isEmpty) {
      if (fileName != null && fileName.isNotEmpty) {
        String clean = fileName
            .replaceAll('.xlsx', '')
            .replaceAll('.xls', '')
            .replaceAll(RegExp(r'^[_ -]+'), '')
            .replaceAll(RegExp(r'training\s*', caseSensitive: false), '')
            .replaceAll(RegExp(r'giao_an_', caseSensitive: false), '')
            .replaceAll('_', ' ')
            .trim();
        if (clean.isNotEmpty) {
          clientFullName = clean;
        }
      }
    }
    clientFullName ??= 'Học viên Excel';
    clientGoal ??= 'Tăng sức mạnh & cơ bắp';

    // 2. Tìm và phân tích các Sheet tuần tập luyện (Week 1..8, Bulk 1..8, Deload, v.v.)
    final List<WorkoutSession> allSessions = [];
    final Set<int> allWeeks = {};
    int totalExercises = 0;
    int totalSets = 0;
    int sequentialWeekCounter = 1;

    for (final sheetName in excel.tables.keys) {
      final lower = sheetName.toLowerCase().trim();
      if (lower.contains('bản sao') || lower.contains('dashboard') || lower.contains('theo dõi') ||
          lower.contains('annual') || lower.contains('meal') || lower.contains('thực đơn') ||
          lower.contains('inbody') || lower.contains('welcome') || lower.contains('check-in') ||
          lower.contains('check in') || lower.contains('nutrition') || lower.contains('taper') ||
          lower.contains('rpe guide') || lower.contains('warmup') || lower.contains('warm up') ||
          lower.contains('comp log')) {
        continue;
      }

      final sheet = excel.tables[sheetName]!;
      bool hasWorkoutContent = false;
      for (int r = 0; r < sheet.rows.length && r < 40; r++) {
        for (final cell in sheet.rows[r]) {
          final str = _getCellValueString(cell).toLowerCase();
          if (str.contains('session') || str.contains('buổi') || str.contains('bài tập') ||
              str.contains('exercise') || str.contains('movement') || str.contains('tên bài') ||
              str.contains('squat') || str.contains('bench') || str.contains('deadlift')) {
            hasWorkoutContent = true;
            break;
          }
        }
        if (hasWorkoutContent) break;
      }

      if (!hasWorkoutContent) continue;

      int weekNum = sequentialWeekCounter;
      final cleanSheetName = sheetName.trim();
      final weekMatch = RegExp(r'(?:week|tuần|bulk|hyper|phase)?\s*(\d+)', caseSensitive: false).firstMatch(cleanSheetName);
      if (weekMatch != null && weekMatch.group(1) != null) {
        final parsedNum = int.tryParse(weekMatch.group(1)!);
        if (parsedNum != null) {
          if (lower.contains('bulk')) {
            weekNum = 8 + parsedNum;
          } else {
            weekNum = parsedNum;
          }
        }
      } else if (RegExp(r'^\d+$').hasMatch(cleanSheetName)) {
        weekNum = int.parse(cleanSheetName);
      }

      if (allWeeks.contains(weekNum)) {
        weekNum = sequentialWeekCounter;
      }
      if (weekNum >= sequentialWeekCounter) {
        sequentialWeekCounter = weekNum + 1;
      }

      final sheetSessions = _parseCoachingWeekSheet(weekNum, sheet, baseStartDate: effectiveStartDate);
      if (sheetSessions.isNotEmpty) {
        allWeeks.add(weekNum);
        for (final s in sheetSessions) {
          allSessions.add(s);
          totalExercises += s.exercises.length;
          for (final e in s.exercises) {
            totalSets += e.sets.length;
          }
        }
      }
    }

    if (allSessions.isEmpty) {
      return ExcelImportResult(
        success: false,
        message: 'Không tìm thấy buổi tập nào trong các sheet của file Excel.',
      );
    }

    allSessions.sort((a, b) {
      final w = a.weekNumber.compareTo(b.weekNumber);
      return w != 0 ? w : a.sessionNumber.compareTo(b.sessionNumber);
    });

    final bioData = _extractBiometricsFromWorkbook(excel, startDate: effectiveStartDate);
    final mealPlan = _extractMealPlanFromWorkbook(excel, formulaMap: formulaMap);
    final metadata = <String, dynamic>{
      'Họ và tên': clientFullName,
      'Mục tiêu': clientGoal,
      ...bioData.clientMeta,
    };
    if (effectiveStartDate != null) {
      metadata['startDate'] = effectiveStartDate.toIso8601String();
    }
    if (ptName != null && ptName.isNotEmpty) {
      metadata['PT'] = ptName;
    }

    return ExcelImportResult(
      success: true,
      message: 'Nhập thành công ${allSessions.length} buổi tập qua ${allWeeks.length} tuần ($totalSets hiệp tập)!',
      sessions: allSessions,
      clientMetadata: metadata,
      initialBiometrics: bioData.initialBio,
      historicalBiometrics: bioData.historical,
      mealPlan: mealPlan,
      totalWeeks: allWeeks.length,
      totalSessions: allSessions.length,
      totalExercises: totalExercises,
      totalSets: totalSets,
    );
  }

  // Phân tích chi tiết một sheet Tuần của HLV
  static List<WorkoutSession> _parseCoachingWeekSheet(
    int weekNum,
    Sheet sheet, {
    DateTime? baseStartDate,
  }) {
    final List<WorkoutSession> sessions = [];
    _SessionAccumulator? currentAcc;
    _CoachingExerciseAccumulator? currentEx;
    int declaredSets = 1;

    int colEx = 1;
    int colSets = 2;
    int colReps = 3;
    int colRpe = 4;
    int colWeight = 5;
    int colNotes = 6;

    int emptyRowCount = 0;

    for (int r = 0; r < sheet.rows.length; r++) {
      final row = sheet.rows[r];
      if (row.isEmpty || row.every((c) => c == null || _getCellValueString(c).trim().isEmpty)) {
        emptyRowCount++;
        if (emptyRowCount > 30 && sessions.isNotEmpty) {
          break;
        }
        continue;
      }
      emptyRowCount = 0;

      final rowStrings = row.map(_getCellValueString).toList();
      final firstCell = rowStrings.isNotEmpty ? rowStrings[0].trim() : '';
      final secondCell = rowStrings.length > 1 ? rowStrings[1].trim() : '';
      final combinedStart = '$firstCell $secondCell';

      // 1. Phát hiện bắt đầu buổi tập mới: "Session 1", "Session 2", "Buổi 1", "Day 1"
      final sessionMatch = RegExp(r'(?:session|buổi|day)\s*(\d+)', caseSensitive: false).firstMatch(combinedStart);
      if (sessionMatch != null) {
        if (currentEx != null && currentAcc != null) {
          currentEx.finalize(declaredSets);
          currentAcc.addCoachingExercise(currentEx);
          currentEx = null;
        }
        if (currentAcc != null && currentAcc.exercises.isNotEmpty) {
          sessions.add(currentAcc.build(baseStartDate: baseStartDate));
          currentAcc = null;
        }

        final sNum = int.tryParse(sessionMatch.group(1)!) ?? (sessions.length + 1);
        final day = _inferDayOfWeek(sNum, firstCell);
        currentAcc = _SessionAccumulator(
          weekNumber: weekNum,
          sessionNumber: sNum,
          dayOfWeek: day,
          durationMinutes: 60,
        );
        currentEx = null;
        declaredSets = 1;
        continue;
      }

      // 2. Phát hiện hàng tiêu đề bảng
      bool isHeaderRow = false;
      for (int c = 0; c < rowStrings.length && c < 10; c++) {
        final val = rowStrings[c].toLowerCase().trim();
        if (val.contains('muscle') || val.contains('nhóm cơ')) {
          // Bắt đầu vùng thống kê volume bên phải bảng
          break;
        }
        if (val.contains('bài tập') || val.contains('bai tap') || val.contains('exercise') || val.contains('movement') || val.contains('tên bài')) {
          colEx = c;
          isHeaderRow = true;
        } else if (val.contains('stt') || val == 'no.') {
          isHeaderRow = true;
        } else if (val.contains('set') || val.contains('hiệp')) {
          colSets = c;
          isHeaderRow = true;
        } else if (val.contains('rep') || val.contains('lần')) {
          colReps = c;
          isHeaderRow = true;
        } else if (val.contains('1rm') || val.contains('rpe') || val.contains('cường độ') || val.contains('intensity')) {
          colRpe = c;
          isHeaderRow = true;
        } else if (val.contains('trọng lượng') || val.contains('tạ') || val.contains('kg') || val.contains('weight') || val.contains('load') || val == 'w') {
          colWeight = c;
          isHeaderRow = true;
        } else if (val.contains('ghi chú') || val.contains('note') || val.contains('dặn dò')) {
          colNotes = c;
          isHeaderRow = true;
        }
      }
      if (isHeaderRow) {
        // Nếu một hàng tiêu đề lặp lại sau khi đã có bài tập của buổi trước -> Bắt đầu buổi tiếp theo
        if (currentAcc != null && currentAcc.exercises.isNotEmpty) {
          if (currentEx != null) {
            currentEx.finalize(declaredSets);
            currentAcc.addCoachingExercise(currentEx);
            currentEx = null;
          }
          sessions.add(currentAcc.build(baseStartDate: baseStartDate));
          final nextNum = sessions.length + 1;
          currentAcc = _SessionAccumulator(
            weekNumber: weekNum,
            sessionNumber: nextNum,
            dayOfWeek: _inferDayOfWeek(nextNum, null),
            durationMinutes: 60,
          );
        }
        continue;
      }

      // 3. Phát hiện điểm phân chia Buổi tập theo tên Day/Split (Push, Pull, Leg, SS1, SS2, SS3, PPL...)
      final lowerFirst = firstCell.toLowerCase().trim();
      final isDaySplitMarker = lowerFirst.startsWith('ss') ||
          lowerFirst.contains('push') ||
          lowerFirst.contains('pull') ||
          lowerFirst.contains('leg') ||
          lowerFirst.contains('upper') ||
          lowerFirst.contains('lower') ||
          lowerFirst.contains('ppl') ||
          lowerFirst.contains('full body');

      if (isDaySplitMarker && currentAcc != null && currentAcc.exercises.isNotEmpty) {
        if (currentEx != null) {
          currentEx.finalize(declaredSets);
          currentAcc.addCoachingExercise(currentEx);
          currentEx = null;
        }
        sessions.add(currentAcc.build(baseStartDate: baseStartDate));
        final nextNum = sessions.length + 1;
        currentAcc = _SessionAccumulator(
          weekNumber: weekNum,
          sessionNumber: nextNum,
          dayOfWeek: _inferDayOfWeek(nextNum, firstCell),
          durationMinutes: 60,
        );
      }

      // 4. Đọc dữ liệu dòng bài tập & hiệp tập
      final exName = colEx < rowStrings.length ? rowStrings[colEx].trim() : '';
      final setStr = colSets < rowStrings.length ? rowStrings[colSets].trim() : '';
      final repStr = colReps < rowStrings.length ? rowStrings[colReps].trim() : '';
      final rpeStr = colRpe < rowStrings.length ? rowStrings[colRpe].trim() : '';
      final weightStr = colWeight < rowStrings.length ? rowStrings[colWeight].trim() : '';
      final noteStr = colNotes < rowStrings.length ? rowStrings[colNotes].trim() : '';

      final lowerExName = exName.toLowerCase();
      // Bỏ qua các dòng Cardio, Off day hoặc dòng tiêu đề rác
      if (lowerExName.contains('cardio') || lowerExName.contains('off day') || lowerExName.contains('nghỉ')) {
        if (noteStr.isNotEmpty || repStr.isNotEmpty) {
          currentAcc?.addNote(exName, noteStr.isNotEmpty ? noteStr : repStr);
        }
        continue;
      }

      final weightKg = _parseWeightString(weightStr);
      final reps = _parseRepsString(repStr, fallback: 8);
      final setsVal = int.tryParse(setStr.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1;

      if (exName.isNotEmpty && lowerExName != 'bài tập' && lowerExName != 'exercise') {
        // Tự động khởi tạo buổi 1 nếu trong sheet chưa có header session nào
        if (currentAcc == null) {
          final sNum = sessions.length + 1;
          currentAcc = _SessionAccumulator(
            weekNumber: weekNum,
            sessionNumber: sNum,
            dayOfWeek: _inferDayOfWeek(sNum, firstCell.isNotEmpty ? firstCell : null),
            durationMinutes: 60,
          );
        }

        if (currentEx != null) {
          currentEx.finalize(declaredSets);
          currentAcc.addCoachingExercise(currentEx);
        }

        final muscle = _inferMuscleGroup(exName);
        declaredSets = setsVal;
        currentEx = _CoachingExerciseAccumulator(
          exerciseName: exName,
          primaryMuscle: muscle,
          orderIndex: (currentAcc.exercises.length) + 1,
        );

        if (noteStr.isNotEmpty) {
          currentAcc.addNote(exName, noteStr);
        }

        currentEx.addSet(WorkoutSet(
          setNumber: 1,
          weightKg: weightKg,
          reps: reps,
          rpe: rpeStr.isNotEmpty ? (rpeStr.startsWith('@') ? rpeStr : '@$rpeStr') : '@8',
          isCompleted: (weightKg > 0 || reps > 0 || noteStr.isNotEmpty),
        ));
      } else if (currentEx != null && (setStr.isNotEmpty || repStr.isNotEmpty || weightStr.isNotEmpty)) {
        final prevWeight = currentEx.sets.isNotEmpty ? currentEx.sets.last.weightKg : 0.0;
        final prevReps = currentEx.sets.isNotEmpty ? currentEx.sets.last.reps : 8;
        final prevRpe = currentEx.sets.isNotEmpty ? currentEx.sets.last.rpe : '@8';

        if (noteStr.isNotEmpty) {
          currentAcc?.addNote(currentEx.exerciseName, noteStr);
        }

        currentEx.addSet(WorkoutSet(
          setNumber: currentEx.sets.length + 1,
          weightKg: weightKg > 0 ? weightKg : prevWeight,
          reps: reps > 0 ? reps : prevReps,
          rpe: rpeStr.isNotEmpty ? (rpeStr.startsWith('@') ? rpeStr : '@$rpeStr') : prevRpe,
          isCompleted: (weightKg > 0 || prevWeight > 0 || reps > 0 || noteStr.isNotEmpty),
        ));
      }
    }

    if (currentEx != null && currentAcc != null) {
      currentEx.finalize(declaredSets);
      currentAcc.addCoachingExercise(currentEx);
    }
    if (currentAcc != null && currentAcc.exercises.isNotEmpty) {
      sessions.add(currentAcc.build(baseStartDate: baseStartDate));
    }

    return sessions;
  }

  static String _inferDayOfWeek(int sessionNum, String? hint) {
    if (hint != null && hint.isNotEmpty) {
      final lower = hint.toLowerCase();
      if (lower.contains('t2') || lower.contains('thứ 2') || lower.contains('thu 2') || lower.contains('mon')) return 'T2';
      if (lower.contains('t3') || lower.contains('thứ 3') || lower.contains('thu 3') || lower.contains('tue')) return 'T3';
      if (lower.contains('t4') || lower.contains('thứ 4') || lower.contains('thu 4') || lower.contains('wed')) return 'T4';
      if (lower.contains('t5') || lower.contains('thứ 5') || lower.contains('thu 5') || lower.contains('thu')) return 'T5';
      if (lower.contains('t6') || lower.contains('thứ 6') || lower.contains('thu 6') || lower.contains('fri')) return 'T6';
      if (lower.contains('t7') || lower.contains('thứ 7') || lower.contains('thu 7') || lower.contains('sat')) return 'T7';
      if (lower.contains('cn') || lower.contains('chủ nhật') || lower.contains('sun')) return 'CN';
    }
    switch (sessionNum) {
      case 1: return 'T2';
      case 2: return 'T4';
      case 3: return 'T6';
      case 4: return 'T7';
      case 5: return 'T3';
      default: return 'T5';
    }
  }

  // =========================================================================
  // HELPER PARSERS AN TOÀN CHO CELL VALUE & CÁC TRƯỜNG DỮ LIỆU
  // =========================================================================
  static String _inferMuscleGroup(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('squat') || lower.contains('rdl') || lower.contains('deadlift') ||
        lower.contains(' dl') || lower.startsWith('dl') || lower.contains('lunge') ||
        lower.contains('leg') || lower.contains('bss') || lower.contains('bbs') ||
        lower.contains('hack') || lower.contains('hip thurst') || lower.contains('hip thrust') ||
        lower.contains('abd') || lower.contains('chân') || lower.contains('đùi') || lower.contains('mông')) {
      return 'Chân';
    }
    if (lower.contains('bench') || lower.contains(' bp') || lower.startsWith('bp') ||
        lower.contains('chest') || lower.contains('fly') || lower.contains('push up') ||
        lower.contains('incline') || lower.contains('inc ') || lower.contains('ngực') || lower.contains('dip')) {
      return 'Ngực';
    }
    if (lower.contains('pull') || lower.contains('row') || lower.contains('lat') ||
        lower.contains('chin') || lower.contains('xô') || lower.contains('lưng') ||
        lower.contains('hyperextension')) {
      return 'Lưng';
    }
    if (lower.contains('press') || lower.contains('thurster') || lower.contains('thruster') ||
        lower.contains('overhead') || lower.contains('ohp') || lower.contains('facepull') ||
        lower.contains('lateral') || lower.contains('delt') || lower.contains('vai')) {
      return 'Vai';
    }
    if (lower.contains('curl') || lower.contains('tricep') || lower.contains('bicep') ||
        lower.contains('tay') || lower.contains('cẳng tay')) {
      return 'Tay';
    }
    if (lower.contains('plank') || lower.contains('crunch') || lower.contains('abs') ||
        lower.contains('core') || lower.contains('bụng')) {
      return 'Bụng';
    }
    return 'Toàn thân';
  }

  static double _parseWeightString(String? str) {
    if (str == null || str.isEmpty || str == '-') return 0.0;
    final trimmed = str.trim();

    // Xử lý khi Excel decode thành Date string dạng "2026-5-22" hoặc "2026-05-22" do format d.m
    final dateMatch = RegExp(r'^\d{4}-(\d{1,2})-(\d{1,2})').firstMatch(trimmed);
    if (dateMatch != null) {
      final month = int.tryParse(dateMatch.group(1)!) ?? 0;
      final day = int.tryParse(dateMatch.group(2)!) ?? 0;
      final fraction = month == 5 ? 0.5 : (month == 2 ? 0.5 : month / 10.0);
      return day + fraction;
    }

    final clean = trimmed.replaceAll(RegExp(r'[^0-9.]'), '').trim();
    final val = double.tryParse(clean) ?? 0.0;
    if (val > 30000 && val < 60000) {
      // Xử lý lỗi Excel tự chuyển số thập phân như 22.5 thành ngày tháng (Date serial 46164)
      try {
        final base = DateTime(1899, 12, 30);
        final dt = base.add(Duration(days: val.toInt()));
        final fraction = dt.month == 5 ? 0.5 : (dt.month == 2 ? 0.5 : dt.month / 10.0);
        return dt.day + fraction;
      } catch (_) {
        return 20.0;
      }
    }
    // Nếu PT nhập dạng 825 do dấu thập phân bị loại bỏ trong Excel (82.5 kg)
    if (val >= 400 && val <= 3500) {
      return val / 10.0;
    }
    if (val > 3500) {
      return 0.0;
    }
    return val;
  }

  static int _parseRepsString(String? str, {required int fallback}) {
    if (str == null || str.isEmpty || str == '-') return fallback;
    final clean = str.replaceAll(RegExp(r'[^0-9]'), '').trim();
    final val = int.tryParse(clean);
    return (val != null && val > 0 && val <= 50) ? val : fallback;
  }

  // =========================================================================
  // HELPER PARSERS AN TOÀN CHO CELL VALUE
  // =========================================================================
  static String _getCellValueString(Data? cell) {
    if (cell == null) return '';
    final v = cell.value;
    if (v == null) return '';
    if (v is TextCellValue) return v.value.text ?? '';
    if (v is IntCellValue) return v.value.toString();
    if (v is DoubleCellValue) return v.value.toString();
    if (v is BoolCellValue) return v.value ? 'true' : 'false';
    if (v is DateCellValue) return '${v.year}-${v.month}-${v.day}';
    return v.toString();
  }

  static String _parseString(List<Data?> row, int colIdx, {required String fallback}) {
    if (colIdx < 0 || colIdx >= row.length) return fallback;
    final str = _getCellValueString(row[colIdx]).trim();
    return str.isNotEmpty ? str : fallback;
  }

  static int _parseInt(List<Data?> row, int colIdx, {required int fallback}) {
    if (colIdx < 0 || colIdx >= row.length) return fallback;
    final str = _getCellValueString(row[colIdx]).replaceAll(RegExp(r'[^0-9]'), '').trim();
    return int.tryParse(str) ?? fallback;
  }

  static int _parseDurationMinutes(List<Data?> row, int colIdx, {required int fallback}) {
    if (colIdx < 0 || colIdx >= row.length) return fallback;
    final cell = row[colIdx];
    if (cell == null || cell.value == null) return fallback;
    final v = cell.value;
    if (v is IntCellValue) return v.value;
    if (v is DoubleCellValue) return v.value.round();
    final str = _getCellValueString(cell).trim().toLowerCase();
    if (str.isEmpty) return fallback;
    if (str.contains('h')) {
      final parts = str.split('h');
      final h = int.tryParse(parts[0].replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      int m = 0;
      if (parts.length > 1) {
        m = int.tryParse(parts[1].replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      }
      final total = h * 60 + m;
      if (total > 0) return total;
    }
    final digits = str.replaceAll(RegExp(r'[^0-9]'), '');
    final parsed = int.tryParse(digits);
    if (parsed != null && parsed > 0 && parsed <= 300) {
      return parsed;
    }
    return fallback;
  }

  static DateTime? _parseDate(List<Data?> row, int colIdx) {
    if (colIdx < 0 || colIdx >= row.length) return null;
    final cell = row[colIdx];
    if (cell == null || cell.value == null) return null;
    final v = cell.value;
    if (v is DateCellValue) {
      return DateTime(v.year, v.month, v.day);
    }
    final str = _getCellValueString(cell).trim();
    if (str.isEmpty) return null;
    try {
      if (str.contains('/')) {
        final parts = str.split('/');
        if (parts.length == 3) {
          final p1 = int.parse(parts[0]);
          final p2 = int.parse(parts[1]);
          final p3 = int.parse(parts[2]);
          if (p3 > 1000) {
            return DateTime(p3, p2, p1);
          } else if (p1 > 1000) {
            return DateTime(p1, p2, p3);
          }
        }
      } else if (str.contains('-')) {
        final parts = str.split('-');
        if (parts.length == 3) {
          final p1 = int.parse(parts[0]);
          final p2 = int.parse(parts[1]);
          final p3 = int.parse(parts[2]);
          if (p1 > 1000) {
            return DateTime(p1, p2, p3);
          } else if (p3 > 1000) {
            return DateTime(p3, p2, p1);
          }
        }
      }
      return DateTime.tryParse(str);
    } catch (_) {
      return null;
    }
  }

  static DateTime? _extractWorkbookStartDate(Excel excel) {
    for (final sheetName in excel.tables.keys) {
      final lowerName = sheetName.toLowerCase();
      if (lowerName.contains('annual') || lowerName.contains('plan') || lowerName.contains('thông tin') ||
          lowerName.contains('thong_tin') || lowerName.contains('dashboard') || lowerName.contains('theo dõi') ||
          lowerName.contains('info') || lowerName.contains('client')) {
        final sheet = excel.tables[sheetName]!;
        for (final row in sheet.rows) {
          for (int c = 0; c < row.length; c++) {
            final cellStr = _getCellValueString(row[c]).toLowerCase().trim();
            if (cellStr == 'date' || cellStr.contains('ngày bắt đầu') || cellStr.contains('start date') || cellStr == 'ngày' || cellStr == 'start') {
              for (int k = c + 1; k < row.length && k <= c + 3; k++) {
                final targetCell = row[k];
                if (targetCell == null || targetCell.value == null) continue;
                final val = targetCell.value;
                if (val is DateCellValue) {
                  return DateTime(val.year, val.month, val.day);
                }
                final str = _getCellValueString(targetCell).trim();
                final dt = _parseDateString(str);
                if (dt != null && dt.year >= 2000 && dt.year <= 2100) {
                  return dt;
                }
              }
            }
          }
        }
      }
    }
    return null;
  }

  static DateTime? _parseDateString(String str) {
    if (str.isEmpty) return null;
    try {
      final direct = DateTime.tryParse(str);
      if (direct != null) return direct;
      if (str.contains('/')) {
        final parts = str.split('/');
        if (parts.length == 3) {
          final p1 = int.parse(parts[0]);
          final p2 = int.parse(parts[1]);
          final p3 = int.parse(parts[2]);
          if (p3 > 1000) return DateTime(p3, p2, p1);
          if (p1 > 1000) return DateTime(p1, p2, p3);
        }
      } else if (str.contains('-')) {
        final parts = str.split('-');
        if (parts.length == 3) {
          final p1 = int.parse(parts[0]);
          final p2 = int.parse(parts[1]);
          final p3 = int.parse(parts[2]);
          if (p1 > 1000) return DateTime(p1, p2, p3);
          if (p3 > 1000) return DateTime(p3, p2, p1);
        }
      }
    } catch (_) {}
    return null;
  }

  static double? _parseDouble(String? str) {
    if (str == null || str.trim().isEmpty) return null;
    final clean = str.trim().replaceAll(',', '.');
    final m = RegExp(r'[-+]?\d*\.?\d+').firstMatch(clean);
    if (m != null) {
      return double.tryParse(m.group(0)!);
    }
    return null;
  }

  static _ExtractedBiometricsData _extractBiometricsFromWorkbook(
    Excel excel, {
    DateTime? startDate,
  }) {
    double? weight;
    double? height;
    String? gender;
    int? age;
    double? bmr;
    double? tdee;
    double? activityFactor;
    double? bodyFatPct;
    int? visceralFat;
    double? smm;

    final List<Biometrics> historicalBios = [];
    final clientMeta = <String, dynamic>{};

    for (final sheetName in excel.tables.keys) {
      final lowerName = sheetName.toLowerCase().trim();
      if (!lowerName.contains('meal') &&
          !lowerName.contains('thực đơn') &&
          !lowerName.contains('nutrition') &&
          !lowerName.contains('dinh dưỡng') &&
          !lowerName.contains('inbody') &&
          !lowerName.contains('theo dõi') &&
          !lowerName.contains('weight') &&
          !lowerName.contains('cân') &&
          !lowerName.contains('thông tin') &&
          !lowerName.contains('thong_tin') &&
          !lowerName.contains('dashboard') &&
          !lowerName.contains('info') &&
          !lowerName.contains('annual')) {
        continue;
      }

      final sheet = excel.tables[sheetName]!;
      for (int r = 0; r < sheet.rows.length; r++) {
        final row = sheet.rows[r];
        if (row.isEmpty) continue;

        // 1. Quét tìm hàng tiêu đề dạng bảng ngang (Tuổi | Cân nặng | Giới tính | Chiều cao | BMR...)
        final Map<String, int> headerIndices = {};
        for (int c = 0; c < row.length; c++) {
          final text = _getCellValueString(row[c]).toLowerCase().trim();
          if (text == 'tuổi' || text == 'age') headerIndices['age'] = c;
          if (text == 'cân nặng' || text == 'weight' || text == 'trọng lượng' || text == 'bw') headerIndices['weight'] = c;
          if (text == 'giới tính' || text == 'gender' || text == 'sex') headerIndices['gender'] = c;
          if (text == 'chiều cao' || text == 'height') headerIndices['height'] = c;
          if (text == 'bmr') headerIndices['bmr'] = c;
          if (text.contains('hoạt động') || text.contains('activity')) headerIndices['act'] = c;
          if (text == 'bf' || text.contains('body fat') || text == '% mỡ' || text.contains('mỡ (%)')) headerIndices['bf'] = c;
          if (text.contains('mỡ nội tạng') || text.contains('visceral') || text.contains('v fat')) headerIndices['visceral'] = c;
          if (text == 'tdee') headerIndices['tdee'] = c;
          if (text == 'smm' || text.contains('cơ bắp') || text.contains('khối lượng cơ')) headerIndices['smm'] = c;
        }

        if (headerIndices.length >= 2 && r + 1 < sheet.rows.length) {
          final nextRow = sheet.rows[r + 1];
          if (headerIndices.containsKey('age') && headerIndices['age']! < nextRow.length) {
            final val = _parseDouble(_getCellValueString(nextRow[headerIndices['age']!]));
            if (val != null && val > 10 && val < 100) age = val.toInt();
          }
          if (headerIndices.containsKey('weight') && headerIndices['weight']! < nextRow.length) {
            final val = _parseDouble(_getCellValueString(nextRow[headerIndices['weight']!]));
            if (val != null && val > 30 && val < 250) weight = val;
          }
          if (headerIndices.containsKey('gender') && headerIndices['gender']! < nextRow.length) {
            final str = _getCellValueString(nextRow[headerIndices['gender']!]).trim();
            if (str.toLowerCase().contains('nam') || str.toLowerCase() == 'male') gender = 'Nam';
            if (str.toLowerCase().contains('nữ') || str.toLowerCase() == 'female') gender = 'Nữ';
          }
          if (headerIndices.containsKey('height') && headerIndices['height']! < nextRow.length) {
            final val = _parseDouble(_getCellValueString(nextRow[headerIndices['height']!]));
            if (val != null && val > 100 && val < 250) height = val;
          }
          if (headerIndices.containsKey('bmr') && headerIndices['bmr']! < nextRow.length) {
            final val = _parseDouble(_getCellValueString(nextRow[headerIndices['bmr']!]));
            if (val != null && val > 500 && val < 4000) bmr = val;
          }
          if (headerIndices.containsKey('act') && headerIndices['act']! < nextRow.length) {
            final val = _parseDouble(_getCellValueString(nextRow[headerIndices['act']!]));
            if (val != null && val >= 1.0 && val <= 2.5) activityFactor = val;
          }
          if (headerIndices.containsKey('bf') && headerIndices['bf']! < nextRow.length) {
            final val = _parseDouble(_getCellValueString(nextRow[headerIndices['bf']!]));
            if (val != null && val > 0) {
              bodyFatPct = val <= 1.0 ? val * 100.0 : val;
            }
          }
          if (headerIndices.containsKey('visceral') && headerIndices['visceral']! < nextRow.length) {
            final val = _parseDouble(_getCellValueString(nextRow[headerIndices['visceral']!]));
            if (val != null && val >= 1 && val <= 30) visceralFat = val.toInt();
          }
          if (headerIndices.containsKey('tdee') && headerIndices['tdee']! < nextRow.length) {
            final val = _parseDouble(_getCellValueString(nextRow[headerIndices['tdee']!]));
            if (val != null && val > 800 && val < 6000) tdee = val;
          }
          if (headerIndices.containsKey('smm') && headerIndices['smm']! < nextRow.length) {
            final val = _parseDouble(_getCellValueString(nextRow[headerIndices['smm']!]));
            if (val != null && val > 10 && val < 100) smm = val;
          }
        }

        // 2. Quét tìm nhãn tự do dạng Key: Value (SMM: 26,2; Body Fat: 19,4; V Fat Level: 8...)
        for (int c = 0; c < row.length; c++) {
          final cellText = _getCellValueString(row[c]).trim();
          final lower = cellText.toLowerCase();

          if (smm == null && (lower.contains('smm') || lower.contains('cơ bắp'))) {
            final m = RegExp(r'(?:smm|cơ bắp|khối lượng cơ)[:\s]+([\d.,]+)', caseSensitive: false).firstMatch(cellText);
            if (m != null) {
              smm = _parseDouble(m.group(1));
            } else if (c + 1 < row.length) {
              smm = _parseDouble(_getCellValueString(row[c + 1]));
            }
          }

          if (bodyFatPct == null && (lower.contains('body fat') || lower.contains('mỡ (%)') || lower.contains('fat mass') || lower == 'bf')) {
            final m = RegExp(r'(?:body fat|fat mass|tỷ lệ mỡ|mỡ)[:\s]+([\d.,]+)', caseSensitive: false).firstMatch(cellText);
            if (m != null) {
              final val = _parseDouble(m.group(1));
              if (val != null) bodyFatPct = val <= 1.0 ? val * 100.0 : val;
            } else if (c + 1 < row.length) {
              final val = _parseDouble(_getCellValueString(row[c + 1]));
              if (val != null) bodyFatPct = val <= 1.0 ? val * 100.0 : val;
            }
          }

          if (visceralFat == null && (lower.contains('v fat') || lower.contains('visceral') || lower.contains('mỡ nội tạng'))) {
            final m = RegExp(r'(?:v fat|visceral|mỡ nội tạng|level|lv)[:\s]+([\d.,]+)', caseSensitive: false).firstMatch(cellText);
            if (m != null) {
              final val = _parseDouble(m.group(1));
              if (val != null) visceralFat = val.toInt();
            } else if (c + 1 < row.length) {
              final val = _parseDouble(_getCellValueString(row[c + 1]));
              if (val != null) visceralFat = val.toInt();
            }
          }

          if (weight == null && (lower.startsWith('cân nặng') || lower.startsWith('weight') || lower.startsWith('bw'))) {
            final m = RegExp(r'(?:cân nặng|weight|bw)[:\s]+([\d.,]+)', caseSensitive: false).firstMatch(cellText);
            if (m != null) {
              weight = _parseDouble(m.group(1));
            } else if (c + 1 < row.length) {
              final val = _parseDouble(_getCellValueString(row[c + 1]));
              if (val != null && val > 30 && val < 250) weight = val;
            }
          }
        }
      }
    }

    if (weight != null) clientMeta['Cân nặng'] = weight;
    if (height != null) clientMeta['Chiều cao (cm)'] = height;
    if (gender != null) clientMeta['Giới tính'] = gender;
    if (age != null) {
      clientMeta['Tuổi'] = age;
      clientMeta['Năm sinh'] = DateTime.now().year - age;
    }

    Biometrics? initialBio;
    if (weight != null && weight > 0) {
      final isMale = (gender ?? 'Nam').toLowerCase() == 'nam';
      final effectiveHeight = height ?? 170.0;
      final effectiveAge = age ?? 25;
      final effectiveAct = activityFactor ?? 1.55;

      final calcBmr = (bmr != null && bmr > 0)
          ? bmr
          : FitnessCalculators.calculateBMR(
              weightKg: weight,
              heightCm: effectiveHeight,
              age: effectiveAge,
              isMale: isMale,
            );

      final calcTdee = (tdee != null && tdee > 0)
          ? tdee
          : FitnessCalculators.calculateTDEE(
              bmr: calcBmr,
              activityFactor: effectiveAct,
            );

      final calcSmm = smm ?? (weight * (isMale ? 0.48 : 0.40));

      initialBio = Biometrics(
        id: 'bio_initial_${DateTime.now().millisecondsSinceEpoch}',
        date: startDate ?? DateTime.now(),
        weight: weight,
        bodyFatPct: bodyFatPct,
        visceralFatLevel: visceralFat ?? 5,
        bmr: calcBmr,
        tdee: calcTdee,
        activityFactor: effectiveAct,
        skeletalMuscleMass: calcSmm,
      );
    }

    return _ExtractedBiometricsData(
      initialBio: initialBio,
      historical: historicalBios,
      clientMeta: clientMeta,
    );
  }

  static DateTime _calculateScheduledDate(
    int weekNumber,
    String dayOfWeek, {
    DateTime? baseStartDate,
  }) {
    DateTime baseMonday;
    if (baseStartDate != null) {
      final monday = baseStartDate.subtract(Duration(days: baseStartDate.weekday - 1));
      baseMonday = DateTime(monday.year, monday.month, monday.day);
    } else {
      final now = DateTime.now();
      final mondayThisWeek = now.subtract(Duration(days: now.weekday - 1));
      baseMonday = DateTime(mondayThisWeek.year, mondayThisWeek.month, mondayThisWeek.day);
    }
    final weekOffset = (weekNumber - 1) * 7;
    int dayOffset = 0;
    final lowerDay = dayOfWeek.toLowerCase().trim();
    if (lowerDay.contains('2') || lowerDay.contains('mon')) {
      dayOffset = 0;
    } else if (lowerDay.contains('3') || lowerDay.contains('tue')) {
      dayOffset = 1;
    } else if (lowerDay.contains('4') || lowerDay.contains('wed')) {
      dayOffset = 2;
    } else if (lowerDay.contains('5') || lowerDay.contains('thu')) {
      dayOffset = 3;
    } else if (lowerDay.contains('6') || lowerDay.contains('fri')) {
      dayOffset = 4;
    } else if (lowerDay.contains('7') || lowerDay.contains('sat')) {
      dayOffset = 5;
    } else if (lowerDay.contains('cn') || lowerDay.contains('sun')) {
      dayOffset = 6;
    }
    return baseMonday.add(Duration(days: weekOffset + dayOffset));
  }

  static double _extractMaxLift1Rm(List<WorkoutSession> sessions, String keyword) {
    double max = 0.0;
    for (final s in sessions) {
      for (final ex in s.exercises) {
        if (ex.exerciseName.toLowerCase().contains(keyword.toLowerCase())) {
          for (final st in ex.sets) {
            if (st.weightKg > 0 && st.reps > 0) {
              final e1rm = FitnessCalculators.calculateEstimated1RM(
                weightKg: st.weightKg,
                completedReps: st.reps,
                rpeNumeric: FitnessCalculators.parseRpe(st.rpe),
              );
              if (e1rm > max) max = e1rm;
            }
          }
        }
      }
    }
    return double.parse(max.toStringAsFixed(1));
  }

  // =========================================================================
  // 4. PHÂN TÍCH TAB DINH DƯỠNG (MEAL / MEAT / NUTRITION / THỰC ĐƠN)
  // =========================================================================
  static MealPlan? parseMealPlanFromExcelBytes(Uint8List bytes) {
    try {
      final safeBytes = _sanitizeExcelBytes(bytes);
      final excel = Excel.decodeBytes(safeBytes);
      final formulaMap = _extractFormulaCachedValuesFromBytes(bytes);
      return _extractMealPlanFromWorkbook(excel, formulaMap: formulaMap);
    } catch (e) {
      print('Lỗi parse MealPlan từ Excel: $e');
      return null;
    }
  }

  static bool _isMealSheetName(String sheetName) {
    final lower = sheetName.toLowerCase().trim();
    return lower.contains('meal') ||
        lower.contains('meat') ||
        lower.contains('thực đơn') ||
        lower.contains('thuc don') ||
        lower.contains('dinh dưỡng') ||
        lower.contains('dinh duong') ||
        lower.contains('nutrition') ||
        lower.contains('diet');
  }

  static String _unescapeXmlEntities(String input) {
    return input
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'");
  }

  static String _colIndexToLetters(int col) {
    int n = col;
    final chars = <String>[];
    while (n >= 0) {
      chars.add(String.fromCharCode(65 + (n % 26)));
      n = (n ~/ 26) - 1;
    }
    return chars.reversed.join();
  }

  static String _cellId(int rowIdx0, int colIdx0) =>
      '${_colIndexToLetters(colIdx0)}${rowIdx0 + 1}';

  /// Đọc giá trị cache `<v>` của các ô công thức trực tiếp từ XML trong `.xlsx`
  /// (do `package:excel` chỉ trả về `FormulaCellValue` thay vì kết quả tính sẵn).
  static Map<String, Map<String, String>> _extractFormulaCachedValuesFromBytes(
    Uint8List bytes,
  ) {
    final Map<String, Map<String, String>> result = {};
    try {
      final archive = ZipDecoder().decodeBytes(bytes);
      final Map<String, ArchiveFile> byPath = {
        for (final f in archive) f.name.toLowerCase(): f,
      };

      final wbFile = byPath['xl/workbook.xml'];
      final relsFile = byPath['xl/_rels/workbook.xml.rels'];
      if (wbFile == null || relsFile == null) return result;

      // 1. SharedStrings (cho ô công thức trả về chuỗi t="s")
      final List<String> sharedStrings = [];
      final ssFile = byPath['xl/sharedstrings.xml'];
      if (ssFile != null) {
        final ssXml = utf8.decode(ssFile.content as List<int>);
        final siRegex = RegExp(r'<si\b[^>]*>(.*?)</si>', dotAll: true);
        final tRegex = RegExp(r'<t\b[^>]*>(.*?)</t>', dotAll: true);
        for (final siMatch in siRegex.allMatches(ssXml)) {
          final siBody = siMatch.group(1) ?? '';
          final buf = StringBuffer();
          for (final tMatch in tRegex.allMatches(siBody)) {
            buf.write(_unescapeXmlEntities(tMatch.group(1) ?? ''));
          }
          sharedStrings.add(buf.toString());
        }
      }

      // 2. RelId -> Target path
      final relsXml = utf8.decode(relsFile.content as List<int>);
      final Map<String, String> relTargets = {};
      final relRegex = RegExp(r'<Relationship\b([^>]+)/?>');
      final idAttrRegex = RegExp(r'\bId="([^"]+)"');
      final targetAttrRegex = RegExp(r'\bTarget="([^"]+)"');
      for (final m in relRegex.allMatches(relsXml)) {
        final attrs = m.group(1) ?? '';
        final id = idAttrRegex.firstMatch(attrs)?.group(1);
        final target = targetAttrRegex.firstMatch(attrs)?.group(1);
        if (id != null && target != null) {
          var normalized = target.replaceFirst(RegExp(r'^/+'), '');
          if (!normalized.toLowerCase().startsWith('xl/')) {
            normalized = 'xl/$normalized';
          }
          relTargets[id] = normalized.toLowerCase();
        }
      }

      // 3. Sheet name -> XML path (chỉ trích xuất các sheet Dinh dưỡng / Meal)
      final wbXml = utf8.decode(wbFile.content as List<int>);
      final sheetRegex = RegExp(r'<sheet\b([^>]+)/?>');
      final nameAttrRegex = RegExp(r'\bname="([^"]+)"');
      final ridAttrRegex = RegExp(r'\br:id="([^"]+)"');
      final cellRegex = RegExp(r'<c\b([^>]*)>(.*?)</c>', dotAll: true);
      final refAttrRegex = RegExp(r'\br="([A-Z]+\d+)"');
      final typeAttrRegex = RegExp(r'\bt="([^"]+)"');
      final vRegex = RegExp(r'<v\b[^>]*>(.*?)</v>', dotAll: true);

      for (final sm in sheetRegex.allMatches(wbXml)) {
        final attrs = sm.group(1) ?? '';
        final rawName = nameAttrRegex.firstMatch(attrs)?.group(1);
        final rid = ridAttrRegex.firstMatch(attrs)?.group(1);
        if (rawName == null || rid == null) continue;
        final sheetName = _unescapeXmlEntities(rawName);
        if (!_isMealSheetName(sheetName)) continue;

        final xmlPath = relTargets[rid];
        if (xmlPath == null) continue;
        final sheetFile = byPath[xmlPath];
        if (sheetFile == null) continue;

        final sheetXml = utf8.decode(sheetFile.content as List<int>);
        final Map<String, String> cellMap = {};
        for (final cm in cellRegex.allMatches(sheetXml)) {
          final cAttrs = cm.group(1) ?? '';
          final cBody = cm.group(2) ?? '';
          if (!cBody.contains('<f')) continue;
          final cellRef = refAttrRegex.firstMatch(cAttrs)?.group(1);
          final vRaw = vRegex.firstMatch(cBody)?.group(1);
          if (cellRef == null || vRaw == null) continue;

          final cType = typeAttrRegex.firstMatch(cAttrs)?.group(1);
          if (cType == 's') {
            final idx = int.tryParse(vRaw.trim());
            if (idx != null && idx >= 0 && idx < sharedStrings.length) {
              cellMap[cellRef] = sharedStrings[idx];
            }
          } else {
            cellMap[cellRef] = _unescapeXmlEntities(vRaw);
          }
        }
        if (cellMap.isNotEmpty) {
          result[sheetName] = cellMap;
        }
      }
    } catch (e) {
      print('Extract formula cached values notice: $e');
    }
    return result;
  }

  static String _getMealCellString(
    List<Data?> row,
    int rowIdx,
    int colIdx,
    Map<String, String> formulaValues,
  ) {
    final ref = _cellId(rowIdx, colIdx);
    if (colIdx < 0 || colIdx >= row.length) {
      return formulaValues[ref] ?? '';
    }
    final cell = row[colIdx];
    if (cell == null || cell.value == null) {
      return formulaValues[ref] ?? '';
    }
    if (cell.value is FormulaCellValue) {
      final cached = formulaValues[ref];
      if (cached != null && cached.trim().isNotEmpty) {
        return cached;
      }
    }
    return _getCellValueString(cell);
  }

  static ({String name, String? timeLabel}) _extractMealNameAndTime(
    String rawName,
    int fallbackIndex,
  ) {
    final collapsed = rawName.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (collapsed.isEmpty) {
      return (name: 'Bữa $fallbackIndex', timeLabel: null);
    }

    final timeRegex = RegExp(
      r'\(?\s*(\d{1,2})\s*(?::\s*(\d{2})|[hH]\s*(\d{1,2})?)\s*\)?',
    );
    final match = timeRegex.firstMatch(collapsed);
    String? timeLabel;
    String cleanedName = collapsed;

    if (match != null) {
      final hour = int.tryParse(match.group(1) ?? '');
      final minPart = match.group(2) ?? match.group(3);
      final minute = minPart != null ? int.tryParse(minPart) : 0;
      if (hour != null &&
          hour >= 0 &&
          hour <= 23 &&
          minute != null &&
          minute >= 0 &&
          minute <= 59) {
        timeLabel =
            '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
        cleanedName = collapsed
            .replaceRange(match.start, match.end, ' ')
            .replaceAll(RegExp(r'^[\s\-–•:]+|[\s\-–•:]+$'), '')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
      }
    }

    if (cleanedName.isEmpty) {
      cleanedName = 'Bữa $fallbackIndex';
    }
    return (name: cleanedName, timeLabel: timeLabel);
  }

  static MealPlan? _extractMealPlanFromWorkbook(
    Excel excel, {
    Map<String, Map<String, String>>? formulaMap,
  }) {
    String? matchedSheetName;
    Sheet? mealSheet;
    for (final name in excel.tables.keys) {
      if (_isMealSheetName(name) && !name.toLowerCase().contains('bản sao')) {
        matchedSheetName = name;
        mealSheet = excel.tables[name];
        break;
      }
    }
    if (mealSheet == null) {
      for (final name in excel.tables.keys) {
        if (_isMealSheetName(name)) {
          matchedSheetName = name;
          mealSheet = excel.tables[name];
          break;
        }
      }
    }
    if (mealSheet == null || matchedSheetName == null || mealSheet.rows.isEmpty) {
      return null;
    }

    final sheetFormulas = formulaMap?[matchedSheetName] ?? const <String, String>{};
    final rows = mealSheet.rows;

    String cellText(int r, int c) {
      if (r < 0 || r >= rows.length) return '';
      return _getMealCellString(rows[r], r, c, sheetFormulas);
    }

    double? bmr;
    double? tdee;
    int? targetCarbsG;
    int? targetProteinG;
    int? targetFatG;
    int? targetKcal;
    String? goalNote;

    int? planCarbsG;
    int? planProteinG;
    int? planFatG;
    int? planKcal;
    final List<MealItem> meals = [];

    int section3Row = -1;

    for (int r = 0; r < rows.length; r++) {
      final row = rows[r];
      if (row.isEmpty) continue;

      // Section I: BMR & TDEE
      int bmrCol = -1;
      int tdeeCol = -1;
      // Section II: Macro header row
      int carbsCol = -1;
      int proteinCol = -1;
      int fatCol = -1;
      int kcalCol = -1;

      for (int c = 0; c < row.length; c++) {
        final text = cellText(r, c).toLowerCase().trim();
        if (text.isEmpty) continue;

        if (text == 'bmr') bmrCol = c;
        if (text == 'tdee') tdeeCol = c;

        if (text.contains('tinh bột') ||
            text.contains('tinh bot') ||
            text.contains('carb')) {
          carbsCol = c;
        } else if (text.contains('đạm') ||
            text.contains('dam') ||
            text.contains('prot')) {
          proteinCol = c;
        } else if (text.contains('chất béo') ||
            text.contains('chat beo') ||
            text.contains('fat')) {
          fatCol = c;
        } else if (text.contains('tổng kcal') ||
            text.contains('tong kcal') ||
            text == 'kcal' ||
            text.contains('calorie') ||
            text.contains('calo')) {
          kcalCol = c;
        }

        final compactText = text.replaceAll(RegExp(r'\s+'), ' ');
        if (section3Row == -1 &&
            (compactText.contains('meal plan') ||
                compactText.contains('mealplan') ||
                compactText.contains('thực đơn') ||
                compactText.contains('thuc don'))) {
          section3Row = r;
        }
      }

      if ((bmrCol >= 0 || tdeeCol >= 0) && r + 1 < rows.length) {
        if (bmrCol >= 0) {
          final v = _parseDouble(cellText(r + 1, bmrCol));
          if (v != null && v > 500 && v < 4000) bmr = v;
        }
        if (tdeeCol >= 0) {
          final v = _parseDouble(cellText(r + 1, tdeeCol));
          if (v != null && v > 800 && v < 6000) tdee = v;
        }
      }

      final macroHeaderCount =
          (carbsCol >= 0 ? 1 : 0) +
          (proteinCol >= 0 ? 1 : 0) +
          (fatCol >= 0 ? 1 : 0) +
          (kcalCol >= 0 ? 1 : 0);

      if (macroHeaderCount >= 2 &&
          section3Row == -1 &&
          r + 1 < rows.length &&
          targetKcal == null) {
        if (carbsCol >= 0) {
          final v = _parseDouble(cellText(r + 1, carbsCol));
          if (v != null && v > 0) targetCarbsG = v.round();
        }
        if (proteinCol >= 0) {
          final v = _parseDouble(cellText(r + 1, proteinCol));
          if (v != null && v > 0) targetProteinG = v.round();
        }
        if (fatCol >= 0) {
          final v = _parseDouble(cellText(r + 1, fatCol));
          if (v != null && v > 0) targetFatG = v.round();
        }
        if (kcalCol >= 0) {
          final v = _parseDouble(cellText(r + 1, kcalCol));
          if (v != null && v > 0) targetKcal = v.round();
        }

        final maxMacroCol = [
          carbsCol,
          proteinCol,
          fatCol,
          kcalCol,
        ].reduce((a, b) => a > b ? a : b);
        for (int c = maxMacroCol + 1; c < rows[r + 1].length && c <= maxMacroCol + 2; c++) {
          final rawNote = cellText(r + 1, c);
          final cleanedNote = rawNote.replaceAll(RegExp(r'\s+'), ' ').trim();
          if (cleanedNote.isNotEmpty &&
              RegExp(r'[a-zA-ZÀ-ỹ]').hasMatch(cleanedNote) &&
              double.tryParse(cleanedNote.replaceAll(',', '.')) == null) {
            goalNote = cleanedNote;
            break;
          }
        }
      }
    }

    // Section III: Meal Plan
    if (section3Row != -1 && section3Row + 1 < rows.length) {
      int nameCol = 0;
      int menuCol = 1;

      bool hasColA = false;
      bool hasColBC = false;
      for (int r = section3Row + 1; r < rows.length; r++) {
        final a = cellText(r, 0).trim();
        final b = cellText(r, 1).trim();
        final c = cellText(r, 2).trim();
        final lowerA = a.toLowerCase();
        if (a.isNotEmpty && !lowerA.startsWith('macro')) {
          hasColA = true;
          break;
        }
        if (a.isEmpty && b.isNotEmpty && c.isNotEmpty) {
          hasColBC = true;
        }
      }
      if (!hasColA && hasColBC) {
        nameCol = 1;
        menuCol = 2;
      }

      int? tableCarbCol;
      int? tableProCol;
      int? tableFatCol;
      int? tableKcalCol;

      for (int r = section3Row + 1; r < rows.length; r++) {
        final row = rows[r];
        if (row.isEmpty) continue;

        final rawNameCell = cellText(r, nameCol);
        final rawMenuCell = cellText(r, menuCol);
        final lowerName = rawNameCell.toLowerCase().trim();

        // Kiểm tra dòng tiêu đề cột bảng Meal Plan (VD: Meal | Pro | Carb | Fat | Calories)
        if (lowerName == 'meal' || lowerName == 'bữa' || lowerName == 'bữa ăn' ||
            (rawNameCell.trim().isEmpty &&
                rawMenuCell.toLowerCase().trim() == 'meal')) {
          for (int c = 0; c < row.length; c++) {
            final h = cellText(r, c).toLowerCase().trim();
            if (h.contains('carb') || h.contains('tinh bột') || h.contains('tinh bot')) {
              tableCarbCol = c;
            } else if (h.contains('pro') || h.contains('đạm') || h.contains('dam')) {
              tableProCol = c;
            } else if (h.contains('fat') || h.contains('chất béo') || h.contains('chat beo')) {
              tableFatCol = c;
            } else if (h.contains('cal') || h.contains('kcal')) {
              tableKcalCol = c;
            }
          }
          continue;
        }

        // Dòng tổng kết Macro / Total ở cuối Section III
        if (lowerName.startsWith('macro') ||
            lowerName == 'total' ||
            lowerName == 'tổng') {
          for (int c = 0; c < row.length; c++) {
            final cellStr = cellText(r, c);
            final lowerCell = cellStr.toLowerCase();
            final val = _parseDouble(cellStr);
            if (val == null || val <= 0) continue;

            if (lowerCell.contains('tinh bột') ||
                lowerCell.contains('tinh bot') ||
                lowerCell.contains('carb') ||
                c == tableCarbCol) {
              planCarbsG = val.round();
            } else if (lowerCell.contains('đạm') ||
                lowerCell.contains('dam') ||
                lowerCell.contains('prot') ||
                c == tableProCol) {
              planProteinG = val.round();
            } else if (lowerCell.contains('chất béo') ||
                lowerCell.contains('chat beo') ||
                lowerCell.contains('fat') ||
                c == tableFatCol) {
              planFatG = val.round();
            } else if (lowerCell.contains('kcal') ||
                lowerCell.contains('calo') ||
                c == tableKcalCol) {
              planKcal = val.round();
            }
          }

          if (lowerName.startsWith('macro') && nameCol == 0) {
            planCarbsG ??= _parseDouble(cellText(r, 1))?.round();
            planProteinG ??= _parseDouble(cellText(r, 2))?.round();
            planFatG ??= _parseDouble(cellText(r, 3))?.round();
            planKcal ??= _parseDouble(cellText(r, 4))?.round();
          }
          break;
        }

        final cleanMenu = rawMenuCell
            .split('\n')
            .map((line) => line.trim())
            .where((line) => line.isNotEmpty)
            .join('\n');

        if (cleanMenu.isEmpty) {
          continue;
        }

        String effectiveRawName = rawNameCell.trim();
        if (effectiveRawName.isEmpty) {
          final lowerMenu = cleanMenu.toLowerCase();
          if (lowerMenu.contains('whey sau') ||
              lowerMenu.startsWith('whey') ||
              lowerMenu.contains('sau tập') ||
              lowerMenu.contains('sau tap')) {
            effectiveRawName = 'Buổi sau tập';
          } else if (meals.isNotEmpty &&
              (meals.last.name == 'Buổi sau tập' ||
                  meals.last.name == 'Buổi trước tập')) {
            effectiveRawName = 'Bữa chính sau tập';
          } else {
            effectiveRawName = 'Bữa ${meals.length + 1}';
          }
        }

        final parsedName = _extractMealNameAndTime(
          effectiveRawName,
          meals.length + 1,
        );
        final category = MealItem.inferCategory(parsedName.name, cleanMenu);

        meals.add(
          MealItem(
            name: parsedName.name,
            menu: cleanMenu,
            timeLabel: parsedName.timeLabel,
            category: category,
          ),
        );
      }
    }

    if (meals.isEmpty &&
        targetKcal == null &&
        planKcal == null &&
        targetCarbsG == null &&
        planCarbsG == null) {
      return null;
    }

    return MealPlan(
      id: 'default_plan',
      targetKcal: targetKcal ?? planKcal ?? 2200,
      carbsG: targetCarbsG ?? planCarbsG ?? 260,
      proteinG: targetProteinG ?? planProteinG ?? 150,
      fatG: targetFatG ?? planFatG ?? 60,
      meals: meals,
      goalNote: goalNote,
      planKcal: planKcal,
      planCarbsG: planCarbsG,
      planProteinG: planProteinG,
      planFatG: planFatG,
      bmr: bmr,
      tdee: tdee,
      sourceSheetName: matchedSheetName,
    );
  }
}

class _ExtractedBiometricsData {
  final Biometrics? initialBio;
  final List<Biometrics> historical;
  final Map<String, dynamic> clientMeta;

  _ExtractedBiometricsData({
    this.initialBio,
    this.historical = const [],
    this.clientMeta = const {},
  });
}

// Lớp phụ trợ tích luỹ dữ liệu buổi tập khi phân tích dòng Excel
class _SessionAccumulator {
  final int weekNumber;
  final int sessionNumber;
  final String dayOfWeek;
  int durationMinutes;
  DateTime? scheduledDate;
  final Set<String> _distinctNotes = {};
  final Map<String, _ExerciseAccumulator> exercises = {};

  _SessionAccumulator({
    required this.weekNumber,
    required this.sessionNumber,
    required this.dayOfWeek,
    this.durationMinutes = 45,
    this.scheduledDate,
  });

  void addNote(String exName, String note) {
    final cleanNote = note.trim();
    if (cleanNote.isEmpty) return;
    if (cleanNote.toLowerCase().contains(exName.toLowerCase())) {
      _distinctNotes.add(cleanNote);
    } else {
      _distinctNotes.add('$exName: $cleanNote');
    }
  }

  void addSet({
    required String exerciseName,
    required String primaryMuscle,
    required int setNumber,
    required double weightKg,
    required int reps,
    required String rpe,
    required bool isCompleted,
  }) {
    final exAcc = exercises.putIfAbsent(
      exerciseName,
      () => _ExerciseAccumulator(
        exerciseName: exerciseName,
        primaryMuscle: primaryMuscle,
        orderIndex: exercises.length + 1,
      ),
    );

    exAcc.sets.add(WorkoutSet(
      setNumber: setNumber > 0 ? setNumber : exAcc.sets.length + 1,
      weightKg: weightKg,
      reps: reps > 0 ? reps : 8,
      rpe: rpe.isNotEmpty ? (rpe.startsWith('@') ? rpe : '@$rpe') : '@8',
      isCompleted: isCompleted,
    ));
  }

  void addCoachingExercise(_CoachingExerciseAccumulator coachingEx) {
    final exAcc = exercises.putIfAbsent(
      coachingEx.exerciseName,
      () => _ExerciseAccumulator(
        exerciseName: coachingEx.exerciseName,
        primaryMuscle: coachingEx.primaryMuscle,
        orderIndex: exercises.length + 1,
      ),
    );
    exAcc.sets.addAll(coachingEx.sets);
  }

  WorkoutSession build({DateTime? baseStartDate}) {
    final exList = exercises.values.map((e) => e.build()).toList();

    // Thiết lập thời gian tập thực tế (startTime, endTime) dựa trên scheduledDate và durationMinutes
    final baseDate = scheduledDate ?? ExcelExportImportService._calculateScheduledDate(
      weekNumber,
      dayOfWeek,
      baseStartDate: baseStartDate,
    );
    final startTime = DateTime(baseDate.year, baseDate.month, baseDate.day, 17, 30);
    final endTime = startTime.add(Duration(minutes: durationMinutes > 0 ? durationMinutes : 45));

    final combinedNotes = _distinctNotes.join(' • ');

    final now = DateTime.now();
    // Buổi tập thuộc về quá khứ khi thời điểm bắt đầu trước thời điểm hiện tại
    final isPast = startTime.isBefore(now);

    // YÊU CẦU CỐT LÕI: Đối với các buổi tập trong quá khứ, toàn bộ bài tập và hiệp tập
    // phải có trạng thái ĐÃ HOÀN THÀNH (isCompleted = true)
    if (isPast) {
      for (final ex in exList) {
        for (final s in ex.sets) {
          s.isCompleted = true;
        }
      }
    }

    final session = WorkoutSession(
      id: const Uuid().v4(),
      weekNumber: weekNumber,
      sessionNumber: sessionNumber,
      dayOfWeek: dayOfWeek,
      status: isPast ? SessionStatus.completed : SessionStatus.pending,
      coachNotes: combinedNotes,
      startTime: startTime,
      endTime: isPast ? endTime : null,
      exercises: exList,
    );

    // Với buổi tập chưa qua ngày, nếu tất cả các set đều đã hoàn thành, đánh dấu completed
    if (!isPast) {
      final allSetsCompleted = exList.isNotEmpty && exList.every((e) => e.sets.every((s) => s.isCompleted));
      if (allSetsCompleted) {
        session.status = SessionStatus.completed;
        session.endTime = endTime;
      }
    }

    session.recalculateVolume();
    return session;
  }
}

class _ExerciseAccumulator {
  final String exerciseName;
  final String primaryMuscle;
  final int orderIndex;
  final List<WorkoutSet> sets = [];

  _ExerciseAccumulator({
    required this.exerciseName,
    required this.primaryMuscle,
    required this.orderIndex,
  });

  WorkoutExercise build() {
    return WorkoutExercise(
      exerciseId: exerciseName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_'),
      exerciseName: exerciseName,
      primaryMuscle: primaryMuscle,
      orderIndex: orderIndex,
      sets: sets,
    );
  }
}

class _CoachingExerciseAccumulator {
  final String exerciseName;
  final String primaryMuscle;
  final int orderIndex;
  final List<WorkoutSet> sets = [];

  _CoachingExerciseAccumulator({
    required this.exerciseName,
    required this.primaryMuscle,
    required this.orderIndex,
  });

  void addSet(WorkoutSet s) {
    sets.add(s);
  }

  void finalize(int declaredSets) {
    // Nếu huấn luyện viên ghi Sets = 3 hoặc 4 trên 1 dòng đơn và không có dòng phụ, tự động nhân bản đủ số hiệp
    if (sets.length == 1 && declaredSets > 1 && declaredSets <= 10) {
      final first = sets.first;
      for (int i = 2; i <= declaredSets; i++) {
        sets.add(WorkoutSet(
          setNumber: i,
          weightKg: first.weightKg,
          reps: first.reps,
          rpe: first.rpe,
          isCompleted: first.isCompleted,
        ));
      }
    }
  }
}
