import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitapp/core/constants/app_theme.dart';
import 'package:fitapp/core/utils/biomechanical_load_standards.dart';
import 'package:fitapp/core/utils/inbody_analyzer.dart';
import 'package:fitapp/models/biometrics.dart';
import 'package:fitapp/models/client.dart';
import 'package:fitapp/models/workout_session.dart';
import 'package:fitapp/screens/biometrics_dashboard_screen.dart';
import 'package:fitapp/services/inbody_ocr_service.dart';
import 'package:fitapp/widgets/body_3d_viewer.dart';
import 'package:fitapp/widgets/inbody_analysis_widgets.dart';

Client _makeClient({
  String gender = 'Nam',
  double height = 170,
  double weight = 65,
  String primaryGoal = 'Tăng sức mạnh',
}) {
  return Client(
    id: 'client_inbody_test',
    ptId: 'pt_test',
    fullName: 'Nguyễn Minh Anh',
    gender: gender,
    birthYear: 1996,
    height: height,
    weight: weight,
    primaryGoal: primaryGoal,
    startDate: DateTime(2026, 10, 1),
    endDate: DateTime(2026, 12, 31),
  );
}

Biometrics _makeBio({
  String id = 'bio_1',
  DateTime? date,
  required double weight,
  double? skeletalMuscleMass,
  double? bodyFatPct,
  int? visceralFatLevel,
  int? inBodyScore,
  double bmr = 1550,
  double tdee = 2400,
}) {
  return Biometrics(
    id: id,
    date: date ?? DateTime(2026, 11, 20),
    weight: weight,
    skeletalMuscleMass: skeletalMuscleMass,
    bodyFatPct: bodyFatPct,
    visceralFatLevel: visceralFatLevel,
    inBodyScore: inBodyScore,
    bmr: bmr,
    tdee: tdee,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('InBodyAnalyzer - evaluateCurrentStatus', () {
    test('computes BMI labels accurately across underweight, balanced, overweight, and obese', () {
      final client = _makeClient(height: 170); // height^2 = 2.89 m^2

      final underweight = InBodyAnalyzer.evaluateCurrentStatus(
        latest: _makeBio(weight: 50, skeletalMuscleMass: 24, bodyFatPct: 14, visceralFatLevel: 3),
        client: client,
      );
      expect(underweight.bmi, equals(17.3));
      expect(underweight.bmiLabel, equals('Thiếu cân'));

      final balanced = InBodyAnalyzer.evaluateCurrentStatus(
        latest: _makeBio(weight: 62, skeletalMuscleMass: 30, bodyFatPct: 15, visceralFatLevel: 4),
        client: client,
      );
      expect(balanced.bmi, equals(21.5));
      expect(balanced.bmiLabel, equals('Cân đối'));

      final overweight = InBodyAnalyzer.evaluateCurrentStatus(
        latest: _makeBio(weight: 70, skeletalMuscleMass: 31, bodyFatPct: 21, visceralFatLevel: 8),
        client: client,
      );
      expect(overweight.bmi, equals(24.2));
      expect(overweight.bmiLabel, equals('Thừa cân'));

      final obese = InBodyAnalyzer.evaluateCurrentStatus(
        latest: _makeBio(weight: 80, skeletalMuscleMass: 32, bodyFatPct: 28, visceralFatLevel: 15),
        client: client,
      );
      expect(obese.bmi, equals(27.7));
      expect(obese.bmiLabel, equals('Béo phì'));
    });

    test('applies gender-aware PBF grades, muscle ratio %, visceral fat grades, and recommendations', () {
      final male = _makeClient(gender: 'Nam', height: 175);
      final female = _makeClient(gender: 'Nữ', height: 162);

      // Same 22.0% body fat is 'Trung bình' for male, 'Chuẩn thể thao' for female
      final bio22 = _makeBio(
        weight: 70,
        skeletalMuscleMass: 34.0, // 48.6% -> 'Rất tốt' for male
        bodyFatPct: 22.0,
        visceralFatLevel: 6,
      );

      final maleEval = InBodyAnalyzer.evaluateCurrentStatus(latest: bio22, client: male);
      final femaleEval = InBodyAnalyzer.evaluateCurrentStatus(latest: bio22, client: female);

      expect(maleEval.muscleRatioPct, equals(48.6));
      expect(maleEval.muscleGrade, equals('Rất tốt'));
      expect(maleEval.bodyFatGrade, equals('Trung bình'));
      expect(maleEval.visceralFatGrade, equals('An toàn'));
      expect(maleEval.recommendations, isNotEmpty);

      expect(femaleEval.bodyFatGrade, equals('Chuẩn thể thao'));
      expect(femaleEval.visceralFatGrade, equals('An toàn'));
      expect(femaleEval.recommendations, isNotEmpty);

      // Visceral fat grades: 'Cảnh báo nhẹ' (10..14) & 'Nguy cơ cao' (>= 15)
      final warnVisceral = InBodyAnalyzer.evaluateCurrentStatus(
        latest: _makeBio(weight: 75, skeletalMuscleMass: 29, bodyFatPct: 25, visceralFatLevel: 12),
        client: male,
      );
      expect(warnVisceral.visceralFatGrade, equals('Cảnh báo nhẹ'));
      expect(warnVisceral.recommendations, isNotEmpty);

      final highVisceral = InBodyAnalyzer.evaluateCurrentStatus(
        latest: _makeBio(weight: 88, skeletalMuscleMass: 30, bodyFatPct: 30, visceralFatLevel: 16),
        client: male,
      );
      expect(highVisceral.visceralFatGrade, equals('Nguy cơ cao'));
      expect(highVisceral.overallHeadline, contains('mỡ nội tạng'));
      expect(highVisceral.recommendations, isNotEmpty);
    });
  });

  group('InBodyAnalyzer - compareProgress', () {
    test('returns null when previous is null', () {
      final client = _makeClient();
      final latest = _makeBio(
        weight: 68.0,
        skeletalMuscleMass: 33.0,
        bodyFatPct: 16.5,
        visceralFatLevel: 4,
        inBodyScore: 78,
      );

      final comparison = InBodyAnalyzer.compareProgress(
        latest: latest,
        previous: null,
        client: client,
      );

      expect(comparison, isNull);
    });

    test('detects recomp trend with exact deltas and daysBetween', () {
      final client = _makeClient(primaryGoal: 'Tăng sức mạnh');
      final prev = _makeBio(
        id: 'prev',
        date: DateTime(2026, 10, 23),
        weight: 70.0,
        skeletalMuscleMass: 32.5,
        bodyFatPct: 18.5,
        visceralFatLevel: 6,
        inBodyScore: 74,
      );
      final latest = _makeBio(
        id: 'latest',
        date: DateTime(2026, 11, 20),
        weight: 69.2,
        skeletalMuscleMass: 33.4,
        bodyFatPct: 16.8,
        visceralFatLevel: 5,
        inBodyScore: 79,
      );

      final comparison = InBodyAnalyzer.compareProgress(
        latest: latest,
        previous: prev,
        client: client,
      );

      expect(comparison, isNotNull);
      expect(comparison!.trend, equals(InBodyProgressTrend.recomp));
      expect(comparison.verdictBadge, equals('BODY RECOMP'));
      expect(comparison.daysBetween, equals(28));
      expect(comparison.weightDelta, equals(-0.8));
      expect(comparison.smmDelta, equals(0.9));
      expect(comparison.bodyFatDelta, equals(-1.7));
      expect(comparison.visceralFatDelta, equals(-1));
      expect(comparison.scoreDelta, equals(5));
    });

    test('detects leanBulk, fatLoss, and needsAdjustment trends accurately', () {
      final client = _makeClient(primaryGoal: 'Tăng sức mạnh');
      final prev = _makeBio(
        id: 'prev',
        date: DateTime(2026, 11, 1),
        weight: 68.0,
        skeletalMuscleMass: 32.0,
        bodyFatPct: 16.0,
        visceralFatLevel: 5,
        inBodyScore: 75,
      );

      // leanBulk: smmDelta >= 0.2 and bodyFatDelta <= 0.3
      final leanBulkLatest = _makeBio(
        id: 'lb',
        date: DateTime(2026, 11, 20),
        weight: 69.0,
        skeletalMuscleMass: 32.6,
        bodyFatPct: 16.2,
        visceralFatLevel: 5,
        inBodyScore: 77,
      );
      final leanBulk = InBodyAnalyzer.compareProgress(
        latest: leanBulkLatest,
        previous: prev,
        client: client,
      );
      expect(leanBulk!.trend, equals(InBodyProgressTrend.leanBulk));
      expect(leanBulk.verdictBadge, equals('LEAN BULK'));

      // fatLoss: bodyFatDelta <= -0.4 and smmDelta >= -0.3 (with smmDelta < 0.2)
      final fatLossLatest = _makeBio(
        id: 'fl',
        date: DateTime(2026, 11, 20),
        weight: 66.5,
        skeletalMuscleMass: 31.9,
        bodyFatPct: 14.8,
        visceralFatLevel: 4,
        inBodyScore: 78,
      );
      final fatLoss = InBodyAnalyzer.compareProgress(
        latest: fatLossLatest,
        previous: prev,
        client: client,
      );
      expect(fatLoss!.trend, equals(InBodyProgressTrend.fatLoss));
      expect(fatLoss.verdictBadge, equals('GIẢM MỠ GIỮ CƠ'));

      // needsAdjustment: smmDelta <= -0.4 or bodyFatDelta >= 0.8 (not weight gain goal)
      final needsAdjLatest = _makeBio(
        id: 'na',
        date: DateTime(2026, 11, 20),
        weight: 69.5,
        skeletalMuscleMass: 31.4,
        bodyFatPct: 17.5,
        visceralFatLevel: 6,
        inBodyScore: 71,
      );
      final needsAdj = InBodyAnalyzer.compareProgress(
        latest: needsAdjLatest,
        previous: prev,
        client: client,
      );
      expect(needsAdj!.trend, equals(InBodyProgressTrend.needsAdjustment));
      expect(needsAdj.verdictBadge, equals('CẦN ĐIỀU CHỈNH'));
    });
  });

  group('InBodyAnalyzer - inferDateFromFileName', () {
    test('parses YYYY-MM-DD, YYYYMMDD, DD-MM-YYYY and returns null when absent', () {
      expect(
        InBodyAnalyzer.inferDateFromFileName('InBody_2026-11-20.jpg'),
        equals(DateTime(2026, 11, 20)),
      );
      expect(
        InBodyAnalyzer.inferDateFromFileName('scan_20261118.png'),
        equals(DateTime(2026, 11, 18)),
      );
      expect(
        InBodyAnalyzer.inferDateFromFileName('25-11-2026_inbody.jpg'),
        equals(DateTime(2026, 11, 25)),
      );
      expect(
        InBodyAnalyzer.inferDateFromFileName('my_photo.jpg'),
        isNull,
      );
    });
  });

  group('InBodyOcrService - analyzeUploadedImageBytes', () {
    test('analyzes non-empty bytes, infers date transiently, and omits image/filename persistence', () async {
      final client = _makeClient(weight: 68.0, primaryGoal: 'Tăng sức mạnh');
      final bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4]);

      final result = await InBodyOcrService.analyzeUploadedImageBytes(
        imageBytes: bytes,
        fileName: 'InBody_2026-11-20.jpg',
        client: client,
      );

      expect(result.isFromUploadedFile, isTrue);
      expect(result.imageUrl, isNull);
      expect(result.sourceFileName, isNull);
      expect(result.measuredAt, equals(DateTime(2026, 11, 20)));

      final bio = InBodyOcrService.convertScanToBiometrics(result, client);
      expect(bio.inBodyImageUrl, isNull);
      expect(bio.toMap().containsKey('inBodyImageUrl'), isFalse);
    });

    test('throws ArgumentError when imageBytes is empty', () async {
      final client = _makeClient();
      await expectLater(
        () => InBodyOcrService.analyzeUploadedImageBytes(
          imageBytes: Uint8List(0),
          fileName: 'empty.jpg',
          client: client,
        ),
        throwsArgumentError,
      );
    });
  });

  group('InBody Analysis Widgets at 360x800 narrow viewport', () {
    testWidgets(
      'InBodyHoloBodyOverviewCard renders hologram silhouette and 4 corner stats cleanly at 360x800 without overflow',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final client = _makeClient(gender: 'Nam', height: 175, weight: 70);
        final prev = _makeBio(
          id: 'prev',
          date: DateTime(2026, 10, 23),
          weight: 70.8,
          skeletalMuscleMass: 33.4,
          bodyFatPct: 17.8,
          visceralFatLevel: 5,
          inBodyScore: 78,
        );
        final latest = _makeBio(
          id: 'latest',
          date: DateTime(2026, 11, 20),
          weight: 70.0,
          skeletalMuscleMass: 34.0,
          bodyFatPct: 16.5,
          visceralFatLevel: 5,
          inBodyScore: 81,
        );
        final assessment = InBodyAnalyzer.evaluateCurrentStatus(
          latest: latest,
          client: client,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(14),
                child: InBodyHoloBodyOverviewCard(
                  client: client,
                  latest: latest,
                  previous: prev,
                  assessment: assessment,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        // Allow async asset mesh load (assets/models/athletic_male_3d.bin) to settle if present
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expect(find.byType(Human3DHologramStage), findsOneWidget);
        expect(find.text('Tổng quan cơ thể'), findsOneWidget);
        expect(find.text('360°'), findsOneWidget);
        expect(find.text('175'), findsOneWidget);
        expect(find.text('70.0'), findsOneWidget);
        expect(find.text('16.5%'), findsOneWidget);
        expect(find.text('34.0'), findsOneWidget);
        expect(find.text('81/100'), findsOneWidget);
        expect(find.text('-0.8kg'), findsOneWidget);

        // Verify horizontal drag rotation runs cleanly without throwing
        await tester.drag(find.byType(Human3DHologramStage), const Offset(60, 0));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'InBodyBmiGaugeCard and InBodyEnergyRingCard render side-by-side cleanly at 360x800 without overflow',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(14),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: InBodyBmiGaugeCard(
                          bmi: 22.9,
                          bmiLabel: 'Cân đối',
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: InBodyEnergyRingCard(
                          bmr: 1580,
                          tdee: 2450,
                          activityFactor: 1.55,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.text('BMI'), findsOneWidget);
        expect(find.text('22.9'), findsOneWidget);
        expect(find.text('Cân đối'), findsOneWidget);
        expect(find.text('Năng lượng'), findsOneWidget);
        expect(find.text('2450'), findsOneWidget);
        expect(find.text('1580'), findsOneWidget);
        expect(find.text('1.55x'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'InBodyCurrentStatusCard renders body composition split, sparkline, and collapsible tips cleanly at 360x800 without overflow',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final client = _makeClient(gender: 'Nam', height: 175, weight: 70);
        final prev = _makeBio(
          id: 'prev',
          date: DateTime(2026, 10, 23),
          weight: 70.8,
          skeletalMuscleMass: 33.4,
          bodyFatPct: 18.2,
          visceralFatLevel: 6,
          inBodyScore: 77,
        );
        final latest = _makeBio(
          id: 'latest',
          date: DateTime(2026, 11, 20),
          weight: 70.0,
          skeletalMuscleMass: 34.0,
          bodyFatPct: 16.5,
          visceralFatLevel: 5,
          inBodyScore: 81,
        );
        final assessment = InBodyAnalyzer.evaluateCurrentStatus(
          latest: latest,
          client: client,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(14),
                child: InBodyCurrentStatusCard(
                  assessment: assessment,
                  latest: latest,
                  historyLogs: [latest, prev],
                ),
              ),
            ),
          ),
        );

        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.text('PHÂN TÍCH CƠ THỂ'), findsOneWidget);
        expect(find.text('81/100'), findsOneWidget);
        expect(find.text('16.5%'), findsOneWidget);
        expect(find.text('Khối nạc'), findsOneWidget);
        expect(find.text('58.5 kg'), findsOneWidget);
        expect(find.text('Khối mỡ'), findsOneWidget);
        expect(find.text('11.6 kg'), findsOneWidget);
        expect(find.text('Nội tạng'), findsOneWidget);
        expect(find.text('Lv.5'), findsOneWidget);
        expect(find.text(assessment.overallHeadline), findsOneWidget);

        expect(find.byIcon(Icons.fitness_center_rounded), findsOneWidget);
        expect(find.byIcon(Icons.water_drop_outlined), findsOneWidget);
        expect(find.byIcon(Icons.shield_outlined), findsOneWidget);

        // Recommendations are collapsed by default to keep the card airy
        for (final rec in assessment.recommendations) {
          expect(find.text(rec), findsNothing);
        }

        // Expanding tips reveals all recommendations without overflow
        await tester.tap(find.byIcon(Icons.lightbulb_outline_rounded));
        await tester.pump();
        expect(tester.takeException(), isNull);
        for (final rec in assessment.recommendations) {
          expect(find.text(rec), findsOneWidget);
        }

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'InBodyProgressComparisonCard renders all delta tiles and verdict cleanly at 360x800 without overflow',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final client = _makeClient(gender: 'Nam', height: 175, weight: 70);
        final prev = _makeBio(
          id: 'prev',
          date: DateTime(2026, 10, 23),
          weight: 70.5,
          skeletalMuscleMass: 32.8,
          bodyFatPct: 18.2,
          visceralFatLevel: 6,
          inBodyScore: 74,
        );
        final latest = _makeBio(
          id: 'latest',
          date: DateTime(2026, 11, 20),
          weight: 69.8,
          skeletalMuscleMass: 33.6,
          bodyFatPct: 16.4,
          visceralFatLevel: 5,
          inBodyScore: 79,
        );
        final comparison = InBodyAnalyzer.compareProgress(
          latest: latest,
          previous: prev,
          client: client,
        )!;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(14),
                child: InBodyProgressComparisonCard(comparison: comparison),
              ),
            ),
          ),
        );

        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.text('TIẾN TRIỂN'), findsOneWidget);
        expect(find.text(comparison.verdictBadge), findsOneWidget);
        expect(find.text('23/10 → 20/11 (28d)'), findsOneWidget);
        expect(find.text('Cân'), findsOneWidget);
        expect(find.text('Cơ'), findsOneWidget);
        expect(find.text('Mỡ'), findsOneWidget);
        expect(find.text('Nội tạng'), findsOneWidget);
        expect(find.text('Điểm'), findsOneWidget);

        expect(find.byIcon(Icons.monitor_weight_outlined), findsOneWidget);
        expect(find.byIcon(Icons.fitness_center_rounded), findsOneWidget);
        expect(find.byIcon(Icons.water_drop_outlined), findsOneWidget);
        expect(find.byIcon(Icons.shield_outlined), findsOneWidget);
        expect(find.byIcon(Icons.stars_rounded), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Weight History & Trajectory-Calibrated Load Tests', () {
    test('Biometrics.compositeFromHistory carries forward SMM/BF & analyzes trajectory velocity', () {
      final scan = _makeBio(
        id: 'scan1',
        date: DateTime(2026, 11, 1),
        weight: 60.0,
        skeletalMuscleMass: 27.0,
        bodyFatPct: 16.0,
        visceralFatLevel: 4,
        inBodyScore: 76,
      );
      final quickWeigh = Biometrics(
        id: 'w2',
        date: DateTime(2026, 11, 22),
        weight: 64.0,
        bmr: 1620,
        tdee: 2510,
        note: 'Cân sáng sau 3 tuần tăng cơ',
      );

      final composite = Biometrics.compositeFromHistory([quickWeigh, scan]);
      expect(composite.weight, 64.0);
      expect(composite.skeletalMuscleMass, isNotNull);
      expect(composite.skeletalMuscleMass!, greaterThan(27.0));
      expect(composite.bodyFatPct, isNotNull);
      expect(composite.inBodyScore, 76);

      final trajectory = BiomechanicalLoadStandards.analyzeWeightTrajectory(
        biometricsHistory: [quickWeigh, scan],
        client: _makeClient(weight: 64.0),
      );
      expect(trajectory.entriesCount, 2);
      expect(trajectory.recentDeltaKg, 4.0);
      expect(trajectory.totalDeltaKg, 4.0);
      expect(trajectory.weeklyVelocityKg, greaterThan(0.5));
    });

    testWidgets('BiometricsDashboardScreen shows weight tracker, history deltas, quick weight sheet & readOnly lock at 360x800', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final client = _makeClient(height: 174, weight: 71.5);
      final oldScan = _makeBio(
        id: 'b1',
        date: DateTime(2026, 11, 1),
        weight: 69.5,
        skeletalMuscleMass: 32.0,
        bodyFatPct: 17.0,
        visceralFatLevel: 5,
        inBodyScore: 75,
      );
      final quickCheckin = Biometrics(
        id: 'b2',
        date: DateTime(2026, 12, 1),
        weight: 71.5,
        bmr: 1680,
        tdee: 2600,
        note: 'Cân sáng nay',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: BiometricsDashboardScreen(
            client: client,
            overrideBiometrics: [quickCheckin, oldScan],
            overrideSessions: const <WorkoutSession>[],
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('THEO DÕI CÂN NẶNG & MỨC TẠ GỢI Ý'), findsOneWidget);
      expect(find.text('NHẬT KÝ THAY ĐỔI ĐÃ LƯU'), findsOneWidget);
      expect(find.text('CẬP NHẬT CÂN NẶNG'), findsOneWidget);
      expect(find.text('+2.0 kg'), findsAtLeastNWidgets(1));
      expect(find.text('69.5 → 71.5 kg'), findsOneWidget);
      expect(find.text('Cân nặng: 69.5 → 71.5 kg'), findsOneWidget);
      expect(find.text('Mốc đầu'), findsOneWidget);
      expect(find.text('Mới nhất'), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      expect(find.byIcon(Icons.delete_outline), findsNWidgets(2));
      expect(find.textContaining('Ghi chú: Cân sáng nay'), findsOneWidget);

      await tester.ensureVisible(find.text('CẬP NHẬT CÂN NẶNG'));
      await tester.tap(find.text('CẬP NHẬT CÂN NẶNG'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('CẬP NHẬT CÂN NẶNG TRONG INBODY'), findsOneWidget);
      expect(find.text('MỨC TẠ GỢI Ý THEO CÂN NẶNG MỚI'), findsOneWidget);

      // Verify readOnly hides all mutation buttons
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: BiometricsDashboardScreen(
            client: client,
            readOnly: true,
            overrideBiometrics: [quickCheckin, oldScan],
            overrideSessions: const <WorkoutSession>[],
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('CẬP NHẬT CÂN NẶNG'), findsNothing);
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
    });

    test('normalizeMeasurementTimestamp & localJson round-trip keep all same-day changes ordered', () {
      final firstMorning = _makeBio(
        id: 'm1',
        date: DateTime(2026, 12, 6, 9, 15, 0),
        weight: 69.5,
      );
      // DatePicker returns midnight DateTime(2026, 12, 6): must normalize after 09:15:00
      final normalizedSecond = Biometrics.normalizeMeasurementTimestamp(
        DateTime(2026, 12, 6),
        [firstMorning],
      );
      expect(normalizedSecond.isAfter(firstMorning.date), isTrue);
      expect(normalizedSecond.year, 2026);
      expect(normalizedSecond.month, 12);
      expect(normalizedSecond.day, 6);

      final secondEntry = Biometrics(
        id: 'm2',
        date: normalizedSecond,
        weight: 71.0,
        bmr: 1650,
        tdee: 2550,
        note: 'Cân chiều',
      );
      final normalizedThird = Biometrics.normalizeMeasurementTimestamp(
        DateTime(2026, 12, 6),
        [secondEntry, firstMorning],
      );
      expect(normalizedThird.isAfter(secondEntry.date), isTrue);

      final jsonMap = secondEntry.toLocalJson();
      final restored = Biometrics.fromLocalJson(jsonMap);
      expect(restored.id, secondEntry.id);
      expect(restored.date.millisecondsSinceEpoch, secondEntry.date.millisecondsSinceEpoch);
      expect(restored.weight, secondEntry.weight);
      expect(restored.note, 'Cân chiều');
    });

    testWidgets('renders 3 chronological history changes (same-day + InBody scan) without overflow at 360x800', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final client = _makeClient(height: 174, weight: 71.5);
      final scan1 = _makeBio(
        id: 'h1',
        date: DateTime(2026, 11, 1, 8, 30),
        weight: 69.5,
        skeletalMuscleMass: 32.0,
        bodyFatPct: 17.5,
        visceralFatLevel: 5,
        inBodyScore: 75,
      );
      final sameDay1 = Biometrics(
        id: 'h2',
        date: DateTime(2026, 12, 6, 9, 15),
        weight: 71.0,
        bmr: 1660,
        tdee: 2573,
        note: 'Cập nhật hồ sơ (69.5 → 71.0 kg)',
      );
      final sameDay2 = Biometrics(
        id: 'h3',
        date: DateTime(2026, 12, 6, 14, 20),
        weight: 71.5,
        bmr: 1680,
        tdee: 2604,
        skeletalMuscleMass: 32.8,
        bodyFatPct: 16.9,
        visceralFatLevel: 5,
        inBodyScore: 78,
        note: 'Quét phiếu InBody AI OCR',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: BiometricsDashboardScreen(
            client: client,
            overrideBiometrics: [sameDay2, sameDay1, scan1],
            overrideSessions: const <WorkoutSession>[],
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('NHẬT KÝ THAY ĐỔI ĐÃ LƯU'), findsOneWidget);
      expect(find.text('69.5 → 71.0 kg'), findsOneWidget);
      expect(find.text('71.0 → 71.5 kg'), findsOneWidget);
      expect(find.text('Cân nặng: 71.0 → 71.5 kg'), findsOneWidget);
      expect(find.text('Cân nặng: 69.5 → 71.0 kg'), findsOneWidget);
      expect(find.text('Cập nhật hồ sơ'), findsOneWidget);
      expect(find.text('Mới nhất'), findsOneWidget);
      expect(find.text('Mốc đầu'), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
    });
  });
}
