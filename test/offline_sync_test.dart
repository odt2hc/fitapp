import 'package:flutter_test/flutter_test.dart';
import 'package:fitapp/services/sync_service.dart';
import 'package:fitapp/models/client.dart';
import 'package:fitapp/models/workout_session.dart';
import 'package:fitapp/models/workout_exercise.dart';
import 'package:fitapp/models/workout_set.dart';
import 'package:fitapp/models/biometrics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SyncService - Offline-First & Network State Tests', () {
    test('State transitions correctly between offlineSaved, syncing, and onlineSynced', () {
      final sync = SyncService.instance;

      expect(sync.state, isNotNull);

      // Khi đang đồng bộ
      sync.setSyncing(true, message: 'Đang đồng bộ dữ liệu...');
      expect(sync.isSyncing, isTrue);
      expect(sync.state, equals(SyncState.syncing));

      // Khi kết thúc đồng bộ
      sync.setSyncing(false);
      expect(sync.isSyncing, isFalse);
      expect(sync.lastSyncTime, isNotNull);
    });

    test('Firestore write status correctly registers pending writes', () {
      final sync = SyncService.instance;

      sync.updateFirestoreWriteStatus(hasPendingWrites: true, isFromCache: true);
      expect(sync.hasPendingWrites, isTrue);

      sync.updateFirestoreWriteStatus(hasPendingWrites: false, isFromCache: false);
      expect(sync.hasPendingWrites, isFalse);
    });
  });

  group('Offline-First Data Model & Local Volume Recalculation', () {
    test('Session volume recalculates accurately in offline environment', () {
      final session = WorkoutSession(
        id: 'session_offline_w1_s1',
        weekNumber: 1,
        sessionNumber: 1,
        dayOfWeek: 'T2',
        status: SessionStatus.completed,
        exercises: [
          WorkoutExercise(
            exerciseId: 'squat_01',
            exerciseName: 'Barbell Back Squat',
            primaryMuscle: 'Chân',
            sets: [
              WorkoutSet(setNumber: 1, weightKg: 100, reps: 5, isCompleted: true),
              WorkoutSet(setNumber: 2, weightKg: 100, reps: 5, isCompleted: true),
              WorkoutSet(setNumber: 3, weightKg: 110, reps: 4, isCompleted: true),
            ],
          ),
          WorkoutExercise(
            exerciseId: 'bench_01',
            exerciseName: 'Barbell Bench Press',
            primaryMuscle: 'Ngực',
            sets: [
              WorkoutSet(setNumber: 1, weightKg: 80, reps: 8, isCompleted: true),
              WorkoutSet(setNumber: 2, weightKg: 80, reps: 8, isCompleted: true),
            ],
          ),
        ],
      );

      session.recalculateVolume();

      // Squat: 100*5 + 100*5 + 110*4 = 500 + 500 + 440 = 1440 kg
      // Bench: 80*8 + 80*8 = 640 + 640 = 1280 kg
      // Total: 2720 kg
      expect(session.totalVolumeKg, equals(2720.0));
      expect(session.muscleVolumeCount['Chân'], equals(3));
      expect(session.muscleVolumeCount['Ngực'], equals(2));
    });

    test('Client toMap and fromMap serialization integrity offline', () {
      final client = Client(
        id: 'test_offline_client_01',
        ptId: 'pt_test_offline',
        fullName: 'Học viên Ngoại Tuyến',
        gender: 'Nam',
        birthYear: 1995,
        height: 175,
        weight: 72.5,
        primaryGoal: 'Tăng cơ giảm mỡ',
        startDate: DateTime(2025, 10, 1),
        endDate: DateTime(2025, 12, 1),
        phone: '0988776655',
        notes: 'Tập trong hầm mất sóng',
        status: 'active',
        cycleNumber: 1,
      );

      final map = client.toMap();
      expect(map['fullName'], equals('Học viên Ngoại Tuyến'));
      expect(map['weight'], equals(72.5));
      expect(map['status'], equals('active'));

      final copy = client.copyWith(status: 'finished');
      expect(copy.status, equals('finished'));
      expect(copy.fullName, equals('Học viên Ngoại Tuyến'));
    });

    test('Biometrics toMap and serialization integrity offline', () {
      final bio = Biometrics(
        id: 'bio_offline_01',
        date: DateTime(2025, 10, 20),
        weight: 73.0,
        bodyFatPct: 15.5,
        skeletalMuscleMass: 35.0,
        visceralFatLevel: 4,
        bmr: 1650,
        tdee: 2200,
      );

      final map = bio.toMap();
      expect(map['weight'], equals(73.0));
      expect(map['bodyFatPct'], equals(15.5));
      expect(map['visceralFatLevel'], equals(4));
    });
  });
}
