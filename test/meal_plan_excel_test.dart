import 'dart:io';
import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitapp/models/meal_plan.dart';
import 'package:fitapp/services/excel_export_import_service.dart';
import 'package:fitapp/widgets/gym_nutrition_widgets.dart';

Uint8List _buildInMemoryMealWorkbookBytes({
  required String mealSheetName,
  bool includeWorkoutSheet = false,
}) {
  final excel = Excel.createExcel();
  final defaultSheet = excel.getDefaultSheet()!;
  if (defaultSheet != mealSheetName) {
    excel.rename(defaultSheet, mealSheetName);
  }
  final sheet = excel[mealSheetName];

  void setCell(int row, int col, CellValue value) {
    sheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row),
      value,
    );
  }

  // Section I: Biometrics / BMR / TDEE
  setCell(0, 0, TextCellValue('I. THÔNG TIN CHUNG'));
  setCell(1, 0, TextCellValue('Tuổi'));
  setCell(1, 1, TextCellValue('Cân nặng'));
  setCell(1, 2, TextCellValue('Giới tính'));
  setCell(1, 3, TextCellValue('Chiều cao'));
  setCell(1, 4, TextCellValue('BMR'));
  setCell(1, 5, TextCellValue('Hệ số'));
  setCell(1, 6, TextCellValue('TDEE'));
  setCell(2, 0, const IntCellValue(28));
  setCell(2, 1, const DoubleCellValue(65.0));
  setCell(2, 2, TextCellValue('Nam'));
  setCell(2, 3, const DoubleCellValue(172.0));
  setCell(2, 4, const DoubleCellValue(1482.0));
  setCell(2, 5, const DoubleCellValue(1.55));
  setCell(2, 6, const DoubleCellValue(2297.1));

  // Section II: Macro Targets
  setCell(4, 0, TextCellValue('II. MỤC TIÊU MACRO'));
  setCell(5, 0, TextCellValue('Tinh bột (g)'));
  setCell(5, 1, TextCellValue('Đạm (g)'));
  setCell(5, 2, TextCellValue('Chất béo (g)'));
  setCell(5, 3, TextCellValue('Tổng Kcal'));
  setCell(6, 0, const IntCellValue(280));
  setCell(6, 1, const IntCellValue(180));
  setCell(6, 2, const IntCellValue(150));
  setCell(6, 3, const IntCellValue(3250));
  setCell(6, 4, TextCellValue('Tăng 1% trọng lượng mỗi 10 ngày'));

  // Section III: Meal Plan
  setCell(8, 0, TextCellValue('III. THỰC ĐƠN (MEAL PLAN)'));
  setCell(9, 0, TextCellValue('Bữa'));
  setCell(9, 1, TextCellValue('Thực đơn chi tiết'));

  setCell(10, 0, TextCellValue('Buổi sáng (8h)'));
  setCell(10, 1, TextCellValue('2 trứng ốp la: 160 kcal\n150g cơm trắng: 195 kcal'));
  setCell(11, 0, TextCellValue('Snack 1 (10h30)'));
  setCell(11, 1, TextCellValue('1 quả chuối: 100 kcal'));
  setCell(12, 0, TextCellValue('Buổi trưa (12h)'));
  setCell(12, 1, TextCellValue('200g ức gà + 200g cơm'));
  setCell(13, 0, TextCellValue('Buổi trước tập (16h)'));
  setCell(13, 1, TextCellValue('100g khoai lang: 90 kcal'));
  setCell(14, 0, TextCellValue('Buổi sau tập (18h)'));
  setCell(14, 1, TextCellValue('1 muỗng Whey sau tập: 120 kcal'));
  // Blank-Col-A follow-up main meal after post-workout (R17 layout)
  setCell(15, 0, TextCellValue(''));
  setCell(15, 1, TextCellValue('200g thịt bò áp chảo + 200g cơm + rau xanh'));
  setCell(16, 0, TextCellValue('Buổi tối (20h30)'));
  setCell(16, 1, TextCellValue('150g cá hồi + salad dầu oliu'));

  // Macro summary row
  setCell(17, 0, TextCellValue('Macro'));
  setCell(17, 1, const IntCellValue(342));
  setCell(17, 2, const IntCellValue(145));
  setCell(17, 3, const IntCellValue(71));
  setCell(17, 4, const IntCellValue(2900));

  if (includeWorkoutSheet) {
    final weekSheet = excel['Week 1'];
    weekSheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
      TextCellValue('Week 1'),
    );
    weekSheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1),
      TextCellValue('Session 1'),
    );
    weekSheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 2),
      TextCellValue('STT'),
    );
    weekSheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 2),
      TextCellValue('Bài Tập'),
    );
    weekSheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: 2),
      TextCellValue('Sets'),
    );
    weekSheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: 2),
      TextCellValue('Reps'),
    );
    weekSheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: 2),
      TextCellValue('Trọng Lượng (kg)'),
    );
    weekSheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 3),
      const IntCellValue(1),
    );
    weekSheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 3),
      TextCellValue('Barbell Back Squat'),
    );
    weekSheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: 3),
      const IntCellValue(3),
    );
    weekSheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: 3),
      const IntCellValue(5),
    );
    weekSheet.updateCell(
      CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: 3),
      const DoubleCellValue(100.0),
    );
  }

  return Uint8List.fromList(excel.encode()!);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ExcelExportImportService - Meal / Meat sheet parser', () {
    test('parses in-memory Meal sheet including macros, BMR/TDEE, goalNote, and blank-Col-A meal', () {
      final bytes = _buildInMemoryMealWorkbookBytes(mealSheetName: 'Meal');
      final plan = ExcelExportImportService.parseMealPlanFromExcelBytes(bytes);

      expect(plan, isNotNull);
      expect(plan!.targetKcal, equals(3250));
      expect(plan.carbsG, equals(280));
      expect(plan.proteinG, equals(180));
      expect(plan.fatG, equals(150));

      expect(plan.planKcal, equals(2900));
      expect(plan.planCarbsG, equals(342));
      expect(plan.planProteinG, equals(145));
      expect(plan.planFatG, equals(71));

      expect(plan.goalNote, isNotNull);
      expect(plan.goalNote!, contains('1%'));
      expect(plan.goalNote!, contains('10 ngày'));
      expect(plan.bmr, equals(1482.0));
      expect(plan.tdee, closeTo(2297.1, 0.2));
      expect(plan.sourceSheetName, equals('Meal'));

      expect(plan.meals.length, equals(7));
      expect(plan.meals[0].name, equals('Buổi sáng'));
      expect(plan.meals[0].timeLabel, equals('08:00'));

      // Blank-Col-A meal after post-workout is preserved as lunch
      expect(plan.meals[5].menu, startsWith('200g thịt bò'));
      expect(plan.meals[5].category, equals('lunch'));
    });

    test('parses Meat sheet alongside Week 1 workout sheet via parseExcelWorkoutFile', () {
      final bytes = _buildInMemoryMealWorkbookBytes(
        mealSheetName: 'Meat',
        includeWorkoutSheet: true,
      );
      final result = ExcelExportImportService.parseExcelWorkoutFile(
        bytes,
        fileName: 'in_memory_meat_workout.xlsx',
      );

      expect(result.success, isTrue);
      expect(result.mealPlan, isNotNull);
      expect(result.mealPlan!.sourceSheetName, equals('Meat'));
      expect(result.mealPlan!.targetKcal, equals(3250));
      expect(result.mealPlan!.carbsG, equals(280));
      expect(result.mealPlan!.proteinG, equals(180));
      expect(result.mealPlan!.fatG, equals(150));
      expect(result.mealPlan!.planKcal, equals(2900));
      expect(result.mealPlan!.meals.length, equals(7));
      expect(result.mealPlan!.meals[5].menu, startsWith('200g thịt bò'));
      expect(result.mealPlan!.meals[5].category, equals('lunch'));
    });

    test('parses real Akari Excel file (Training Log 1  a Tuấn Akari.xlsx)', () {
      final file = File('/Users/odt2hc/Downloads/Training Log 1  a Tuấn Akari.xlsx');
      if (!file.existsSync()) return;

      final bytes = file.readAsBytesSync();

      final directPlan = ExcelExportImportService.parseMealPlanFromExcelBytes(bytes);
      expect(directPlan, isNotNull);
      expect(directPlan!.targetKcal, equals(3250));
      expect(directPlan.carbsG, equals(280));
      expect(directPlan.proteinG, equals(180));
      expect(directPlan.fatG, equals(150));
      expect(directPlan.planKcal, equals(2900));
      expect(directPlan.planCarbsG, equals(342));
      expect(directPlan.planProteinG, equals(145));
      expect(directPlan.planFatG, equals(71));
      expect(directPlan.bmr, equals(1482.0));
      expect(directPlan.tdee, closeTo(2297.1, 0.2));
      expect(directPlan.goalNote, isNotNull);
      expect(directPlan.goalNote!, contains('1%'));
      expect(directPlan.goalNote!, contains('10 ngày'));
      expect(directPlan.meals.length, equals(7));
      expect(directPlan.meals[0].name, equals('Buổi sáng'));
      expect(directPlan.meals[0].timeLabel, equals('08:00'));
      expect(directPlan.meals[4].menu, startsWith('200g thịt bò'));
      expect(directPlan.meals[4].category, equals('lunch'));
      expect(directPlan.sourceSheetName, equals('Meal'));

      final workoutResult = ExcelExportImportService.parseExcelWorkoutFile(
        bytes,
        fileName: 'Training Log 1  a Tuấn Akari.xlsx',
      );
      expect(workoutResult.mealPlan, isNotNull);
      expect(workoutResult.mealPlan!.targetKcal, equals(3250));
      expect(workoutResult.mealPlan!.carbsG, equals(280));
      expect(workoutResult.mealPlan!.proteinG, equals(180));
      expect(workoutResult.mealPlan!.fatG, equals(150));
      expect(workoutResult.mealPlan!.planKcal, equals(2900));
      expect(workoutResult.mealPlan!.planCarbsG, equals(342));
      expect(workoutResult.mealPlan!.planProteinG, equals(145));
      expect(workoutResult.mealPlan!.planFatG, equals(71));
      expect(workoutResult.mealPlan!.bmr, equals(1482.0));
      expect(workoutResult.mealPlan!.tdee, closeTo(2297.1, 0.2));
      expect(workoutResult.mealPlan!.meals.length, equals(7));
      expect(workoutResult.mealPlan!.sourceSheetName, equals('Meal'));
    });
  });

  group('Gym Nutrition Widgets at 360x800 narrow viewport', () {
    testWidgets(
      'GymMacroRingCard renders cleanly at 360x800 and triggers onEditMacro & onImportExcel',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        bool editedMacro = false;
        bool importedExcel = false;

        const plan = MealPlan(
          id: 'default_plan',
          targetKcal: 3250,
          carbsG: 280,
          proteinG: 180,
          fatG: 150,
          planKcal: 2900,
          planCarbsG: 342,
          planProteinG: 145,
          planFatG: 71,
          bmr: 1482.0,
          tdee: 2297.1,
          goalNote: 'Tăng cân chậm 1% mỗi 10 ngày',
          sourceSheetName: 'Meal',
          meals: [],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(14),
                child: GymMacroRingCard(
                  plan: plan,
                  clientWeightKg: 65.0,
                  onEditMacro: () => editedMacro = true,
                  onImportExcel: () => importedExcel = true,
                ),
              ),
            ),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));

        expect(tester.takeException(), isNull);
        expect(find.text('3250'), findsOneWidget);
        expect(find.textContaining('BULKING'), findsOneWidget);
        expect(find.text('Tăng cân chậm 1% mỗi 10 ngày'), findsOneWidget);
        expect(find.textContaining('Thực đơn hiện tại'), findsOneWidget);
        expect(find.text('280g'), findsOneWidget);
        expect(find.text('180g'), findsOneWidget);
        expect(find.text('150g'), findsOneWidget);

        await tester.tap(find.text('Sửa'));
        await tester.pump();
        expect(editedMacro, isTrue);

        await tester.tap(find.byIcon(Icons.file_upload_outlined));
        await tester.pump();
        expect(importedExcel, isTrue);

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'GymDailyFuelHeader & GymMealTimelineCard render cleanly at 360x800 and trigger callbacks',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        bool addedMeal = false;
        int? toggledIndex;
        int? editedIndex;

        const meal1 = MealItem(
          name: 'Buổi sáng',
          timeLabel: '08:00',
          category: 'breakfast',
          menu: '1 hộp sữa chua Hy Lạp: 50 kcal\n2 lát bánh mì đen: 140 kcal',
          isCompleted: true,
        );
        const meal2 = MealItem(
          name: 'Buổi trưa',
          timeLabel: '12:00',
          category: 'lunch',
          menu: '200g ức gà áp chảo\n200g cơm trắng',
          isCompleted: false,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    GymDailyFuelHeader(
                      completedMeals: 1,
                      totalMeals: 2,
                      onAddMeal: () => addedMeal = true,
                    ),
                    const SizedBox(height: 12),
                    GymMealTimelineCard(
                      meal: meal1,
                      index: 0,
                      isLast: false,
                      onToggleComplete: () => toggledIndex = 0,
                      onEdit: () => editedIndex = 0,
                    ),
                    GymMealTimelineCard(
                      meal: meal2,
                      index: 1,
                      isLast: true,
                      onToggleComplete: () => toggledIndex = 1,
                      onEdit: () => editedIndex = 1,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));

        expect(tester.takeException(), isNull);
        expect(find.text('1/2 bữa đã nạp'), findsOneWidget);
        expect(find.text('1 hộp sữa chua Hy Lạp'), findsOneWidget);
        expect(find.text('50 kcal'), findsOneWidget);
        expect(find.text('2 lát bánh mì đen'), findsOneWidget);
        expect(find.text('ĐÃ NẠP ✓'), findsOneWidget);
        expect(find.text('Đánh dấu đã ăn'), findsOneWidget);

        await tester.tap(find.text('+ Thêm bữa'));
        await tester.pump();
        expect(addedMeal, isTrue);

        await tester.tap(find.text('Đánh dấu đã ăn'));
        await tester.pump();
        expect(toggledIndex, equals(1));

        await tester.tap(find.byIcon(Icons.edit_outlined).first);
        await tester.pump();
        expect(editedIndex, equals(0));

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  });
}
