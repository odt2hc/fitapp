import 'package:fitapp/core/constants/app_theme.dart';
import 'package:fitapp/models/biometrics.dart';
import 'package:fitapp/models/client.dart';
import 'package:fitapp/models/meal_plan.dart';
import 'package:fitapp/models/shared_profile.dart';
import 'package:fitapp/models/workout_exercise.dart';
import 'package:fitapp/models/workout_session.dart';
import 'package:fitapp/models/workout_set.dart';
import 'package:fitapp/screens/biometrics_dashboard_screen.dart';
import 'package:fitapp/screens/client_hub_screen.dart';
import 'package:fitapp/screens/meal_plan_screen.dart';
import 'package:fitapp/screens/weekly_routine_screen.dart';
import 'package:fitapp/services/profile_share_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Client _sampleClient() {
  return Client(
    id: 'client_share_1',
    ptId: 'pt_owner_1',
    fullName: 'Minh Anh PT',
    gender: 'Nữ',
    birthYear: 1997,
    height: 164,
    weight: 56.5,
    primaryGoal: 'Tăng cơ & Sức mạnh',
    startDate: DateTime(2026, 11, 2),
    endDate: DateTime(2027, 1, 2),
    phone: '0909123456',
    notes: 'Tập trung kỹ thuật Hinge',
  );
}

List<WorkoutSession> _sampleSessions() {
  return [
    WorkoutSession(
      id: 'w1_s1',
      weekNumber: 1,
      sessionNumber: 1,
      dayOfWeek: 'T2',
      status: SessionStatus.completed,
      startTime: DateTime(2026, 11, 2, 18, 0),
      endTime: DateTime(2026, 11, 2, 18, 55),
      exercises: [
        WorkoutExercise(
          exerciseId: 'sq',
          exerciseName: 'High Bar Deep Squat',
          primaryMuscle: 'Chân',
          sets: [
            WorkoutSet(setNumber: 1, weightKg: 60, reps: 8, rpe: '@8', isCompleted: true),
          ],
        ),
      ],
    ),
  ];
}

void main() {
  group('Profile Sharing Unit Tests', () {
    test('generateShareCode creates valid FIT-XXXXXX format without ambiguous chars', () {
      final codes = List.generate(30, (_) => ProfileShareService.generateShareCode());
      for (final c in codes) {
        expect(RegExp(r'^FIT-[A-Z2-9]{6}$').hasMatch(c), isTrue);
        final suffix = c.substring(4);
        expect(suffix.contains('O'), isFalse);
        expect(suffix.contains('I'), isFalse);
        expect(suffix.contains('0'), isFalse);
        expect(suffix.contains('1'), isFalse);
      }
      expect(codes.toSet().length, greaterThan(25));
    });

    test('extractShareCode parses bare codes, prefixed codes, Web URLs, and chat messages', () {
      expect(ProfileShareService.extractShareCode('FIT-7K9M2X'), 'FIT-7K9M2X');
      expect(ProfileShareService.extractShareCode('fit-7k9m2x'), 'FIT-7K9M2X');
      expect(ProfileShareService.extractShareCode('7k9m2x'), 'FIT-7K9M2X');
      expect(
        ProfileShareService.extractShareCode('https://fitapp-pt.web.app/?share=FIT-7K9M2X'),
        'FIT-7K9M2X',
      );
      expect(
        ProfileShareService.extractShareCode(
          'FitApp — Chia sẻ hồ sơ\n• Xem web: https://fitapp-pt.web.app/?share=FIT-8P4Q9Z\n• Mã: FIT-8P4Q9Z',
        ),
        'FIT-8P4Q9Z',
      );
      expect(ProfileShareService.extractShareCode(''), isNull);
      expect(ProfileShareService.extractShareCode('abc'), isNull);
      expect(ProfileShareService.extractShareCode('https://fitapp-pt.web.app/'), isNull);
    });

    test('SharedProfileBundle strips phone privacy field, caps sessions at 60, and round-trips cleanly', () {
      final client = _sampleClient();
      final manySessions = List.generate(72, (i) {
        final week = (i ~/ 3) + 1;
        final sess = (i % 3) + 1;
        return WorkoutSession(
          id: 'w${week}_s$sess',
          weekNumber: week,
          sessionNumber: sess,
          dayOfWeek: sess == 1 ? 'T2' : (sess == 2 ? 'T4' : 'T6'),
          exercises: const [],
        );
      });

      final bundle = SharedProfileBundle(
        shareCode: 'FIT-7K9M2X',
        clientId: client.id,
        ownerPtId: client.ptId,
        ownerName: 'Coach Tuấn',
        isActive: true,
        createdAt: DateTime(2026, 12, 2, 10, 0),
        updatedAt: DateTime(2026, 12, 2, 10, 30),
        client: client,
        sessions: manySessions,
        biometrics: [
          Biometrics(
            id: 'b1',
            date: DateTime(2026, 12, 1),
            weight: 56.5,
            bodyFatPct: 21.0,
            skeletalMuscleMass: 24.5,
            bmr: 1320,
            tdee: 2046,
            inBodyScore: 80,
          ),
        ],
        mealPlan: const MealPlan(
          id: 'default_plan',
          targetKcal: 1950,
          carbsG: 210,
          proteinG: 135,
          fatG: 58,
          meals: [
            MealItem(
              name: 'Bữa Sáng',
              menu: 'Yến mạch + Whey Isolate',
              category: 'breakfast',
            ),
          ],
        ),
        totalOriginalSessions: manySessions.length,
      );

      final serialized = bundle.toFirestoreMap();
      expect((serialized['client'] as Map)['phone'], isNull);
      expect((serialized['sessions'] as List).length, 60);
      expect(serialized['totalOriginalSessions'], 72);

      final restored = SharedProfileBundle.fromMap(serialized);
      expect(restored.shareCode, 'FIT-7K9M2X');
      expect(restored.shareUrl, 'https://fitapp-pt.web.app/?share=FIT-7K9M2X');
      expect(restored.client.phone, isNull);
      expect(restored.client.fullName, 'Minh Anh PT');
      expect(restored.sessions.length, 60);
      expect(restored.biometrics.length, 1);
      expect(restored.mealPlan?.targetKcal, 1950);
    });
  });

  group('Read-Only UI Enforcement Widget Tests (360x800)', () {
    testWidgets('MealPlanScreen(readOnly: true) hides all edit/add/delete/import controls without overflow', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final client = _sampleClient();
      const plan = MealPlan(
        id: 'default_plan',
        targetKcal: 2000,
        carbsG: 220,
        proteinG: 140,
        fatG: 62,
        meals: [
          MealItem(
            name: 'Bữa Trưa',
            timeLabel: '12:00',
            category: 'lunch',
            menu: '150g ức gà + 150g cơm gạo lứt',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: MealPlanScreen(
            client: client,
            readOnly: true,
            overrideMealPlan: plan,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
      expect(find.text('Bữa Trưa'), findsOneWidget);
      expect(find.byIcon(Icons.tune), findsNothing);
      expect(find.byIcon(Icons.file_upload_outlined), findsNothing);
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      expect(find.text('+ Thêm bữa'), findsNothing);
    });

    testWidgets('BiometricsDashboardScreen(readOnly: true) hides camera, delete & create controls without overflow', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final client = _sampleClient();
      final emptyBio = <Biometrics>[];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: BiometricsDashboardScreen(
            client: client,
            readOnly: true,
            overrideBiometrics: emptyBio,
            overrideSessions: _sampleSessions(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.camera_alt), findsNothing);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      expect(find.text('TẢI ẢNH PHIẾU INBODY TỪ MÁY'), findsNothing);
      expect(find.text('GHI NHẬN CHỈ SỐ INBODY THỦ CÔNG'), findsNothing);
      expect(find.text('Hồ sơ được chia sẻ hiện chưa có bản ghi InBody nào.'), findsOneWidget);
    });

    testWidgets('WeeklyRoutineScreen(readOnly: true) & ClientHubScreen show CHẾ ĐỘ CHỈ XEM and hide mutating controls', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final client = _sampleClient();
      final sessions = _sampleSessions();
      final bundle = SharedProfileBundle(
        shareCode: 'FIT-7K9M2X',
        clientId: client.id,
        ownerPtId: client.ptId,
        ownerName: 'Coach Tuấn',
        isActive: true,
        createdAt: DateTime(2026, 12, 2),
        updatedAt: DateTime(2026, 12, 2),
        client: client,
        sessions: sessions,
        biometrics: const [],
        mealPlan: null,
        totalOriginalSessions: sessions.length,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: ClientHubScreen(
            client: client,
            readOnly: true,
            sharedProfile: bundle,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
      expect(find.byType(WeeklyRoutineScreen), findsOneWidget);
      expect(find.textContaining('CHẾ ĐỘ CHỈ XEM'), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      expect(find.byIcon(Icons.edit_calendar_outlined), findsNothing);
    });
  });
}
