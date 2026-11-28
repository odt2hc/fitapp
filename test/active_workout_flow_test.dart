import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitapp/core/utils/workout_session_helper.dart';
import 'package:fitapp/models/client.dart';
import 'package:fitapp/models/workout_exercise.dart';
import 'package:fitapp/models/workout_session.dart';
import 'package:fitapp/models/workout_set.dart';
import 'package:fitapp/screens/active_workout_screen.dart';
import 'package:fitapp/services/firestore_service.dart';
import 'package:fitapp/widgets/active_workout_spotlight_card.dart';
import 'package:fitapp/widgets/collapsible_completed_session_card.dart';
import 'package:fitapp/widgets/exercise_card_widget.dart';
import 'package:fitapp/widgets/rest_timer_bar.dart';

Client _makeClient({
  String id = 'client_1',
  String fullName = 'Nguyễn Văn A',
  DateTime? startDate,
}) {
  final start = startDate ?? DateTime(2026, 11, 2); // Monday ('T2')
  return Client(
    id: id,
    ptId: 'pt_test',
    fullName: fullName,
    gender: 'Nam',
    birthYear: 1995,
    height: 175,
    weight: 72,
    primaryGoal: 'Tăng sức mạnh',
    startDate: start,
    endDate: start.add(const Duration(days: 56)),
  );
}

WorkoutSession _makeSession({
  required String id,
  int weekNumber = 1,
  int sessionNumber = 1,
  String dayOfWeek = 'T2',
  SessionStatus status = SessionStatus.pending,
  DateTime? startTime,
  DateTime? endTime,
  int durationSeconds = 0,
  List<WorkoutExercise>? exercises,
}) {
  return WorkoutSession(
    id: id,
    weekNumber: weekNumber,
    sessionNumber: sessionNumber,
    dayOfWeek: dayOfWeek,
    status: status,
    startTime: startTime,
    endTime: endTime,
    durationSeconds: durationSeconds,
    exercises: exercises ??
        [
          WorkoutExercise(
            exerciseId: 'ex_squat',
            exerciseName: 'Barbell Back Squat',
            primaryMuscle: 'Chân',
            sets: [
              WorkoutSet(
                setNumber: 1,
                weightKg: 100,
                reps: 5,
                isCompleted: true,
              ),
              WorkoutSet(
                setNumber: 2,
                weightKg: 105,
                reps: 5,
                isCompleted: false,
              ),
            ],
          ),
        ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WorkoutSessionHelper - calculateCurrentTrainingWeek', () {
    test('returns active inProgress session week even if calendar week differs', () {
      final client = _makeClient(startDate: DateTime(2026, 11, 2)); // Week 1: Nov 2..8
      // now is Week 4 (Nov 25)
      final now = DateTime(2026, 11, 25, 10, 0);
      final sessions = [
        _makeSession(
          id: 's_w1_active',
          weekNumber: 1,
          sessionNumber: 2,
          dayOfWeek: 'T4',
          status: SessionStatus.inProgress,
          startTime: now.subtract(const Duration(minutes: 15)),
        ),
        _makeSession(
          id: 's_w4_pending',
          weekNumber: 4,
          sessionNumber: 1,
          dayOfWeek: 'T4',
          status: SessionStatus.pending,
        ),
      ];

      final week = WorkoutSessionHelper.calculateCurrentTrainingWeek(
        client,
        sessions,
        now: now,
      );

      expect(week, equals(1));
    });

    test('returns calendar week when sessions contain sessions in that calendar week', () {
      final client = _makeClient(startDate: DateTime(2026, 11, 2)); // Nov 2 = W1
      // Nov 16 = start of Week 3
      final now = DateTime(2026, 11, 18, 9, 0);
      final sessions = [
        _makeSession(
          id: 's_w1',
          weekNumber: 1,
          sessionNumber: 1,
          status: SessionStatus.pending,
        ),
        _makeSession(
          id: 's_w3',
          weekNumber: 3,
          sessionNumber: 1,
          dayOfWeek: 'T4',
          status: SessionStatus.pending,
        ),
      ];

      final week = WorkoutSessionHelper.calculateCurrentTrainingWeek(
        client,
        sessions,
        now: now,
      );

      expect(week, equals(3));
    });

    test('falls back to earliest pending session week when calendar week has no sessions', () {
      final client = _makeClient(startDate: DateTime(2026, 11, 2));
      // Calendar week is Week 4, but sessions only exist in W1 (completed), W2 (pending), W3 (pending)
      final now = DateTime(2026, 11, 25, 9, 0);
      final sessions = [
        _makeSession(
          id: 's_w1',
          weekNumber: 1,
          sessionNumber: 1,
          status: SessionStatus.completed,
        ),
        _makeSession(
          id: 's_w3',
          weekNumber: 3,
          sessionNumber: 1,
          status: SessionStatus.pending,
        ),
        _makeSession(
          id: 's_w2',
          weekNumber: 2,
          sessionNumber: 1,
          status: SessionStatus.pending,
        ),
      ];

      final week = WorkoutSessionHelper.calculateCurrentTrainingWeek(
        client,
        sessions,
        now: now,
      );

      expect(week, equals(2));
    });

    test('returns 1 when sessions is empty', () {
      final client = _makeClient(startDate: DateTime(2026, 10, 1));
      final now = DateTime(2026, 11, 25, 9, 0);

      final week = WorkoutSessionHelper.calculateCurrentTrainingWeek(
        client,
        const [],
        now: now,
      );

      expect(week, equals(1));
    });

    test('aligns non-Monday client.startDate to Monday and transitions week on Monday', () {
      final client = _makeClient(startDate: DateTime(2026, 11, 26)); // Thursday ('T5')

      expect(
        WorkoutSessionHelper.getWeekStartDate(client, 1),
        equals(DateTime(2026, 11, 23)), // Monday ('T2')
      );
      expect(
        WorkoutSessionHelper.getScheduledDate(client, 1, 'T5'),
        equals(DateTime(2026, 11, 26)), // Thursday ('T5')
      );

      final thursday = DateTime(2026, 11, 26, 11, 0);
      final sunday = DateTime(2026, 11, 29, 20, 0);
      final nextMonday = DateTime(2026, 11, 30, 8, 0);

      // With empty sessions, rule 4 returns 1 (never jumping to Week 4)
      expect(
        WorkoutSessionHelper.calculateCurrentTrainingWeek(client, const [], now: thursday),
        equals(1),
      );
      expect(
        WorkoutSessionHelper.calculateCurrentTrainingWeek(client, const [], now: sunday),
        equals(1),
      );

      // With Week 1 & Week 2 sessions present, Sunday stays Week 1 and Monday transitions to Week 2
      final weekSessions = [
        _makeSession(id: 'w1_s1', weekNumber: 1, sessionNumber: 1, dayOfWeek: 'T5'),
        _makeSession(id: 'w2_s1', weekNumber: 2, sessionNumber: 1, dayOfWeek: 'T2'),
      ];
      expect(
        WorkoutSessionHelper.calculateCurrentTrainingWeek(client, weekSessions, now: thursday),
        equals(1),
      );
      expect(
        WorkoutSessionHelper.calculateCurrentTrainingWeek(client, weekSessions, now: sunday),
        equals(1),
      );
      expect(
        WorkoutSessionHelper.calculateCurrentTrainingWeek(client, weekSessions, now: nextMonday),
        equals(2),
      );

      final resolution = WorkoutSessionHelper.resolveQuickStart(
        client: client,
        existingSessions: const [],
        now: thursday,
      );
      expect(resolution.session.weekNumber, equals(1));
      expect(resolution.session.sessionNumber, equals(1));
      expect(resolution.session.dayOfWeek, equals('T5'));
    });
  });

  group('WorkoutSessionHelper - isStrictlyBeforeToday', () {
    test('treats any time today as false and yesterday 23:59 as true', () {
      final now = DateTime(2026, 11, 26, 11, 0);

      expect(
        WorkoutSessionHelper.isStrictlyBeforeToday(DateTime(2026, 11, 26, 0, 0), now: now),
        isFalse,
      );
      expect(
        WorkoutSessionHelper.isStrictlyBeforeToday(DateTime(2026, 11, 26, 9, 30), now: now),
        isFalse,
      );
      expect(
        WorkoutSessionHelper.isStrictlyBeforeToday(DateTime(2026, 11, 25, 23, 59), now: now),
        isTrue,
      );
    });
  });

  group('WorkoutSessionHelper - resolveQuickStart', () {
    test('existing inProgress session returns resumeActive with exact session and preserved sets/weights', () {
      final client = _makeClient(startDate: DateTime(2026, 11, 2));
      final now = DateTime(2026, 11, 25, 18, 30); // Wednesday ('T4')
      final activeSession = _makeSession(
        id: 'active_session_w2_s2',
        weekNumber: 2,
        sessionNumber: 2,
        dayOfWeek: 'T4',
        status: SessionStatus.inProgress,
        startTime: now.subtract(const Duration(minutes: 20)),
        durationSeconds: 1200,
        exercises: [
          WorkoutExercise(
            exerciseId: 'bench_01',
            exerciseName: 'Barbell Bench Press',
            primaryMuscle: 'Ngực',
            sets: [
              WorkoutSet(setNumber: 1, weightKg: 82.5, reps: 6, rpe: '@8', isCompleted: true),
              WorkoutSet(setNumber: 2, weightKg: 85.0, reps: 5, rpe: '@9', isCompleted: true),
              WorkoutSet(setNumber: 3, weightKg: 85.0, reps: 5, rpe: '@9', isCompleted: false),
            ],
          ),
        ],
      );
      final todayPending = _makeSession(
        id: 'pending_today',
        weekNumber: 4,
        sessionNumber: 1,
        dayOfWeek: 'T4',
        status: SessionStatus.pending,
      );

      final resolution = WorkoutSessionHelper.resolveQuickStart(
        client: client,
        existingSessions: [todayPending, activeSession],
        now: now,
      );

      expect(resolution.type, equals(QuickStartActionType.resumeActive));
      expect(resolution.isNewSession, isFalse);
      expect(identical(resolution.session, activeSession), isTrue);
      expect(resolution.session.id, equals('active_session_w2_s2'));
      expect(resolution.session.exercises.single.sets[0].weightKg, equals(82.5));
      expect(resolution.session.exercises.single.sets[1].weightKg, equals(85.0));
      expect(resolution.session.completedSetsCount, equals(2));
    });

    test('pending session scheduled for today returns startTodayScheduled with isNewSession false', () {
      final client = _makeClient(startDate: DateTime(2026, 11, 2)); // Monday
      // 2026-11-11 is Wednesday ('T4') in Week 2
      final now = DateTime(2026, 11, 11, 17, 0);
      final todayScheduled = _makeSession(
        id: 'w2_t4_pending',
        weekNumber: 2,
        sessionNumber: 2,
        dayOfWeek: 'T4',
        status: SessionStatus.pending,
      );
      final otherPending = _makeSession(
        id: 'w2_t6_pending',
        weekNumber: 2,
        sessionNumber: 3,
        dayOfWeek: 'T6',
        status: SessionStatus.pending,
      );

      final resolution = WorkoutSessionHelper.resolveQuickStart(
        client: client,
        existingSessions: [otherPending, todayScheduled],
        now: now,
      );

      expect(resolution.type, equals(QuickStartActionType.startTodayScheduled));
      expect(resolution.isNewSession, isFalse);
      expect(resolution.session.id, equals('w2_t4_pending'));
    });

    test('empty sessions creates Week 1 Session 1 with today dayOfWeek and empty exercises', () {
      final client = _makeClient(startDate: DateTime(2026, 10, 1));
      // 2026-11-26 is Thursday ('T5')
      final now = DateTime(2026, 11, 26, 8, 15);
      final expectedDayCode = WorkoutSessionHelper.dayCodeForDate(now);
      expect(expectedDayCode, equals('T5'));

      final resolution = WorkoutSessionHelper.resolveQuickStart(
        client: client,
        existingSessions: const [],
        now: now,
        customId: 'custom_w1_s1',
      );

      expect(resolution.type, equals(QuickStartActionType.createCurrentWeekSession));
      expect(resolution.isNewSession, isTrue);
      expect(resolution.session.id, equals('custom_w1_s1'));
      expect(resolution.session.weekNumber, equals(1));
      expect(resolution.session.sessionNumber, equals(1));
      expect(resolution.session.dayOfWeek, equals(expectedDayCode));
      expect(resolution.session.status, equals(SessionStatus.inProgress));
      expect(resolution.session.exercises, isEmpty);
      expect(resolution.alternativePendingSession, isNull);
    });

    test('existing Week 2 sessions without today session creates Week 2 next session and exposes alternativePendingSession', () {
      // startDate = Nov 2 (Mon) -> Week 2 is Nov 9..15
      final client = _makeClient(startDate: DateTime(2026, 11, 2));
      // Nov 11 is Wednesday ('T4'), Week 2. Only T2 (completed) & T6 (pending) exist.
      final now = DateTime(2026, 11, 11, 18, 0);
      final w2s1 = _makeSession(
        id: 'w2_s1',
        weekNumber: 2,
        sessionNumber: 1,
        dayOfWeek: 'T2',
        status: SessionStatus.completed,
      );
      final w2s2Pending = _makeSession(
        id: 'w2_s2',
        weekNumber: 2,
        sessionNumber: 2,
        dayOfWeek: 'T6',
        status: SessionStatus.pending,
      );

      final resolution = WorkoutSessionHelper.resolveQuickStart(
        client: client,
        existingSessions: [w2s1, w2s2Pending],
        now: now,
      );

      expect(resolution.type, equals(QuickStartActionType.createCurrentWeekSession));
      expect(resolution.isNewSession, isTrue);
      expect(resolution.session.weekNumber, equals(2));
      expect(resolution.session.sessionNumber, equals(3));
      expect(resolution.session.dayOfWeek, equals(WorkoutSessionHelper.dayCodeForDate(now)));
      expect(resolution.session.status, equals(SessionStatus.inProgress));
      expect(resolution.alternativePendingSession, isNotNull);
      expect(resolution.alternativePendingSession!.id, equals('w2_s2'));
    });
  });

  group('WorkoutSessionHelper - findConflictingActiveSession & completeSessionSafely', () {
    test('findConflictingActiveSession returns conflict when targetSessionId differs, null when matching', () {
      final active = _makeSession(
        id: 'session_active_1',
        weekNumber: 2,
        sessionNumber: 1,
        status: SessionStatus.inProgress,
        startTime: DateTime(2026, 11, 26, 9, 0),
      );
      final pending = _makeSession(
        id: 'session_pending_2',
        weekNumber: 2,
        sessionNumber: 2,
        status: SessionStatus.pending,
      );
      final sessions = [active, pending];

      final conflict = WorkoutSessionHelper.findConflictingActiveSession(
        sessions,
        targetSessionId: 'session_pending_2',
      );
      expect(conflict, isNotNull);
      expect(conflict!.id, equals('session_active_1'));

      final conflictWhenNullTarget = WorkoutSessionHelper.findConflictingActiveSession(
        sessions,
      );
      expect(conflictWhenNullTarget, isNotNull);
      expect(conflictWhenNullTarget!.id, equals('session_active_1'));

      final sameSession = WorkoutSessionHelper.findConflictingActiveSession(
        sessions,
        targetSessionId: 'session_active_1',
      );
      expect(sameSession, isNull);
    });

    test('completeSessionSafely marks completed, sets endTime, recalculates totalVolumeKg, and preserves all sets/weights', () {
      final finishTime = DateTime(2026, 11, 26, 11, 30);
      final session = _makeSession(
        id: 'session_to_complete',
        weekNumber: 1,
        sessionNumber: 1,
        status: SessionStatus.inProgress,
        startTime: DateTime(2026, 11, 26, 10, 30),
        durationSeconds: 3600,
        exercises: [
          WorkoutExercise(
            exerciseId: 'squat',
            exerciseName: 'Back Squat',
            primaryMuscle: 'Chân',
            sets: [
              WorkoutSet(setNumber: 1, weightKg: 100, reps: 5, isCompleted: true), // 500
              WorkoutSet(setNumber: 2, weightKg: 120, reps: 3, isCompleted: true), // 360
              WorkoutSet(setNumber: 3, weightKg: 130, reps: 1, isCompleted: false), // 0
            ],
          ),
          WorkoutExercise(
            exerciseId: 'rdl',
            exerciseName: 'Romanian Deadlift',
            primaryMuscle: 'Chân',
            sets: [
              WorkoutSet(setNumber: 1, weightKg: 90, reps: 8, isCompleted: true), // 720
            ],
          ),
        ],
      );

      final result = WorkoutSessionHelper.completeSessionSafely(
        session,
        now: finishTime,
      );

      expect(result.status, equals(SessionStatus.completed));
      expect(result.endTime, equals(finishTime));
      expect(result.totalVolumeKg, equals(1580.0)); // 500 + 360 + 720
      expect(result.muscleVolumeCount['Chân'], equals(3));

      // Verify 100% of sets & weights are preserved
      expect(result.exercises.length, equals(2));
      expect(result.exercises[0].sets.length, equals(3));
      expect(result.exercises[0].sets[0].weightKg, equals(100));
      expect(result.exercises[0].sets[0].reps, equals(5));
      expect(result.exercises[0].sets[0].isCompleted, isTrue);
      expect(result.exercises[0].sets[1].weightKg, equals(120));
      expect(result.exercises[0].sets[1].reps, equals(3));
      expect(result.exercises[0].sets[1].isCompleted, isTrue);
      expect(result.exercises[0].sets[2].weightKg, equals(130));
      expect(result.exercises[0].sets[2].isCompleted, isFalse);
      expect(result.exercises[1].sets[0].weightKg, equals(90));
      expect(result.exercises[1].sets[0].reps, equals(8));
      expect(result.exercises[1].sets[0].isCompleted, isTrue);
    });

    test('shouldDeleteOnCancel returns true when exercises is empty and false when non-empty', () {
      final emptySession = _makeSession(
        id: 'empty_session',
        status: SessionStatus.inProgress,
        exercises: const [],
      );
      final nonEmptySession = _makeSession(
        id: 'non_empty_session',
        status: SessionStatus.inProgress,
      );

      expect(WorkoutSessionHelper.shouldDeleteOnCancel(emptySession), isTrue);
      expect(WorkoutSessionHelper.shouldDeleteOnCancel(nonEmptySession), isFalse);
    });
  });

  group('FirestoreService - multi-client cache isolation', () {
    tearDown(FirestoreService.clearSessionsCacheForTesting);

    test('seeding Client B in same program does not overwrite Client A active session cache', () {
      const programId = 'program_strength_phase3';
      const clientA = 'client_a_id';
      const clientB = 'client_b_id';

      final clientAActive = _makeSession(
        id: 'client_a_active_session',
        weekNumber: 2,
        sessionNumber: 1,
        dayOfWeek: 'T2',
        status: SessionStatus.inProgress,
        startTime: DateTime(2026, 11, 26, 8, 0),
        durationSeconds: 900,
      );
      final clientAPending = _makeSession(
        id: 'client_a_pending_session',
        weekNumber: 2,
        sessionNumber: 2,
        dayOfWeek: 'T4',
        status: SessionStatus.pending,
      );

      final clientBCompleted = _makeSession(
        id: 'client_b_completed_session',
        weekNumber: 1,
        sessionNumber: 1,
        dayOfWeek: 'T2',
        status: SessionStatus.completed,
      );
      final clientBPending = _makeSession(
        id: 'client_b_pending_session',
        weekNumber: 1,
        sessionNumber: 2,
        dayOfWeek: 'T4',
        status: SessionStatus.pending,
      );

      FirestoreService.clearSessionsCacheForTesting();
      FirestoreService.seedClientSessionsCacheForTesting(
        clientA,
        programId,
        [clientAActive, clientAPending],
      );
      FirestoreService.seedClientSessionsCacheForTesting(
        clientB,
        programId,
        [clientBCompleted, clientBPending],
      );

      final foundA = FirestoreService.getActiveSessionFromCacheForTesting(clientA);
      final foundAWithProgram = FirestoreService.getActiveSessionFromCacheForTesting(
        clientA,
        programId,
      );
      final foundB = FirestoreService.getActiveSessionFromCacheForTesting(clientB);
      final foundBWithProgram = FirestoreService.getActiveSessionFromCacheForTesting(
        clientB,
        programId,
      );

      expect(foundA, isNotNull);
      expect(foundA!.id, equals('client_a_active_session'));
      expect(foundAWithProgram, isNotNull);
      expect(foundAWithProgram!.id, equals('client_a_active_session'));
      expect(foundB, isNull);
      expect(foundBWithProgram, isNull);
    });

    test('strict multi-client isolation with identical session IDs (session_w1_s1)', () {
      const programId = 'program_strength_phase3';
      const clientA = 'client_a';
      const clientB = 'client_b';
      const sharedSessionId = 'session_w1_s1';

      final clientASession = _makeSession(
        id: sharedSessionId,
        weekNumber: 1,
        sessionNumber: 1,
        dayOfWeek: 'T2',
        status: SessionStatus.inProgress,
        startTime: DateTime(2026, 11, 26, 9, 0),
        durationSeconds: 300,
        exercises: [
          WorkoutExercise(
            exerciseId: 'squat_a',
            exerciseName: 'Barbell Back Squat',
            primaryMuscle: 'Chân',
            sets: [
              WorkoutSet(setNumber: 1, weightKg: 100, reps: 5, isCompleted: true),
            ],
          ),
        ],
      );

      final clientBSession = _makeSession(
        id: sharedSessionId,
        weekNumber: 1,
        sessionNumber: 1,
        dayOfWeek: 'T2',
        status: SessionStatus.pending,
        exercises: [
          WorkoutExercise(
            exerciseId: 'bench_b',
            exerciseName: 'Barbell Bench Press',
            primaryMuscle: 'Ngực',
            sets: [
              WorkoutSet(setNumber: 1, weightKg: 60, reps: 8, isCompleted: false),
            ],
          ),
        ],
      );

      FirestoreService.clearSessionsCacheForTesting();
      FirestoreService.seedClientSessionsCacheForTesting(
        clientA,
        programId,
        [clientASession],
      );
      FirestoreService.seedClientSessionsCacheForTesting(
        clientB,
        programId,
        [clientBSession],
      );

      final cachedA = FirestoreService.getActiveProgramCachedSessionsForTesting(
        clientA,
        programId,
      );
      final cachedB = FirestoreService.getActiveProgramCachedSessionsForTesting(
        clientB,
        programId,
      );
      final allClientA = FirestoreService.getAllClientSessionsForTesting(
        clientA,
        programId,
      );
      final activeA = FirestoreService.getActiveSessionFromCacheForTesting(
        clientA,
        programId,
      );
      final activeB = FirestoreService.getActiveSessionFromCacheForTesting(
        clientB,
        programId,
      );

      expect(cachedA.length, equals(1));
      expect(cachedA.single.id, equals(sharedSessionId));
      expect(cachedA.single.exercises.single.exerciseName, equals('Barbell Back Squat'));
      expect(cachedA.single.exercises.single.sets.single.weightKg, equals(100));

      expect(cachedB.length, equals(1));
      expect(cachedB.single.id, equals(sharedSessionId));
      expect(cachedB.single.exercises.single.exerciseName, equals('Barbell Bench Press'));
      expect(cachedB.single.exercises.single.sets.single.weightKg, equals(60));

      expect(
        allClientA.any(
          (s) => s.exercises.any((e) => e.exerciseName == 'Barbell Bench Press'),
        ),
        isFalse,
      );

      expect(activeA, isNotNull);
      expect(activeA!.id, equals(sharedSessionId));
      expect(activeA.exercises.single.exerciseName, equals('Barbell Back Squat'));
      expect(activeB, isNull);
    });

    test('cross-client tagged session attribution preserves exact clientId even with identical session IDs', () {
      const programId = 'program_strength_phase3';
      const sharedSessionId = 'session_w1_s1';

      final clientASession = _makeSession(
        id: sharedSessionId,
        weekNumber: 1,
        sessionNumber: 1,
        dayOfWeek: 'T2',
        status: SessionStatus.completed,
        exercises: [
          WorkoutExercise(
            exerciseId: 'squat_a',
            exerciseName: 'Barbell Back Squat',
            primaryMuscle: 'Chân',
            sets: [
              WorkoutSet(setNumber: 1, weightKg: 100, reps: 5, isCompleted: true),
            ],
          ),
        ],
      );

      final clientBSession = _makeSession(
        id: sharedSessionId,
        weekNumber: 1,
        sessionNumber: 1,
        dayOfWeek: 'T2',
        status: SessionStatus.completed,
        exercises: [
          WorkoutExercise(
            exerciseId: 'bench_b',
            exerciseName: 'Barbell Bench Press',
            primaryMuscle: 'Ngực',
            sets: [
              WorkoutSet(setNumber: 1, weightKg: 60, reps: 8, isCompleted: true),
            ],
          ),
        ],
      );

      FirestoreService.clearSessionsCacheForTesting();
      FirestoreService.seedClientSessionsCacheForTesting(
        'client_a',
        programId,
        [clientASession],
      );
      FirestoreService.seedClientSessionsCacheForTesting(
        'client_b',
        programId,
        [clientBSession],
      );

      final tagged = FirestoreService.getAllClientTaggedSessionsForTesting();
      expect(tagged.length, equals(2));

      final entryA = tagged.where((e) => e.clientId == 'client_a').toList();
      final entryB = tagged.where((e) => e.clientId == 'client_b').toList();

      expect(entryA.length, equals(1));
      expect(entryA.single.session.id, equals(sharedSessionId));
      expect(entryA.single.session.exercises.single.exerciseName, equals('Barbell Back Squat'));
      expect(entryA.single.session.exercises.single.sets.single.weightKg, equals(100));

      expect(entryB.length, equals(1));
      expect(entryB.single.session.id, equals(sharedSessionId));
      expect(entryB.single.session.exercises.single.exerciseName, equals('Barbell Bench Press'));
      expect(entryB.single.session.exercises.single.sets.single.weightKg, equals(60));
    });
  });

  group('Active Workout Widgets at 360x800 narrow viewport', () {
    testWidgets(
      'ActiveWorkoutSpotlightCard renders cleanly at 360x800, triggers callbacks, and disposes cleanly',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        bool resumed = false;
        bool jumped = false;

        final session = _makeSession(
          id: 'spotlight_s1',
          weekNumber: 2,
          sessionNumber: 3,
          dayOfWeek: 'T5',
          status: SessionStatus.inProgress,
          durationSeconds: 125, // 02:05
          exercises: [
            WorkoutExercise(
              exerciseId: 'squat',
              exerciseName: 'Barbell Back Squat',
              primaryMuscle: 'Chân',
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 100, reps: 5, isCompleted: true),
                WorkoutSet(setNumber: 2, weightKg: 100, reps: 5, isCompleted: false),
              ],
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ActiveWorkoutSpotlightCard(
                  session: session,
                  clientName: 'Trần Minh Quân (Rất Dài Để Kiểm Tra Tràn Viền)',
                  isDifferentWeek: true,
                  onResume: () => resumed = true,
                  onJumpToWeek: () => jumped = true,
                ),
              ),
            ),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(tester.takeException(), isNull);
        expect(find.textContaining('Trần Minh Quân'), findsOneWidget);
        expect(find.text('1/2 sets • 1 bài'), findsOneWidget);
        expect(find.text('02:05'), findsOneWidget);
        expect(find.text('TIẾP TỤC TẬP NGAY'), findsOneWidget);
        expect(find.text('Tới Tuần 2'), findsOneWidget);

        await tester.tap(find.text('TIẾP TỤC TẬP NGAY'));
        await tester.pump();
        expect(resumed, isTrue);

        await tester.tap(find.text('Tới Tuần 2'));
        await tester.pump();
        expect(jumped, isTrue);

        // Unmount before ending test to cancel Timer.periodic and dispose AnimationControllers
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AnimatedInProgressSessionFrame renders child cleanly at 360x800 with live timer & progress and disposes cleanly',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final session = _makeSession(
          id: 'frame_s1',
          weekNumber: 1,
          sessionNumber: 2,
          dayOfWeek: 'T4',
          status: SessionStatus.inProgress,
          durationSeconds: 125, // 02:05
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: AnimatedInProgressSessionFrame(
                  session: session,
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    color: const Color(0xFF161616),
                    child: const Text(
                      'Tuần 1 • Buổi 2 (T4)',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(tester.takeException(), isNull);
        expect(find.text('ĐANG TẬP'), findsOneWidget);
        expect(find.text('02:05'), findsOneWidget);
        expect(find.text('1/2 sets'), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        expect(find.text('Tuần 1 • Buổi 2 (T4)'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ActiveWorkoutGuardSheet.show opens at 360x800, renders all 4 choices & warning without overflow, and returns each tapped choice',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final activeSession = _makeSession(
          id: 'guard_active',
          weekNumber: 2,
          sessionNumber: 1,
          dayOfWeek: 'T2',
          status: SessionStatus.inProgress,
          durationSeconds: 615,
        );

        Future<ActiveWorkoutGuardChoice?>? sheetResultFuture;

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      sheetResultFuture = ActiveWorkoutGuardSheet.show(
                        context,
                        activeSession: activeSession,
                        clientName: 'Lê Hoàng Nam',
                        requestedLabel: 'Tuần 2 • Buổi 2 (T4)',
                      );
                    },
                    child: const Text('OPEN_GUARD'),
                  ),
                ),
              ),
            ),
          ),
        );

        Future<ActiveWorkoutGuardChoice?> openAndTap(Finder choiceFinder) async {
          await tester.tap(find.text('OPEN_GUARD'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));

          expect(tester.takeException(), isNull);
          expect(find.text('TIẾP TỤC BUỔI ĐANG TẬP'), findsOneWidget);
          expect(find.text('HOÀN THÀNH & LƯU BUỔI CŨ, TẬP MỚI'), findsOneWidget);
          expect(find.text('HỦY BUỔI ĐANG TẬP & TẬP BUỔI MỚI'), findsOneWidget);
          expect(find.text('QUAY LẠI'), findsOneWidget);
          expect(
            find.textContaining('Cảnh báo: Hủy buổi đang tập sẽ làm mất toàn bộ dữ liệu'),
            findsOneWidget,
          );

          await tester.ensureVisible(choiceFinder);
          await tester.pump();
          await tester.tap(choiceFinder);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));

          return sheetResultFuture!;
        }

        final choice1 = await openAndTap(find.text('TIẾP TỤC BUỔI ĐANG TẬP'));
        expect(choice1, equals(ActiveWorkoutGuardChoice.resumeExisting));

        final choice2 = await openAndTap(find.text('HOÀN THÀNH & LƯU BUỔI CŨ, TẬP MỚI'));
        expect(choice2, equals(ActiveWorkoutGuardChoice.completeOldAndStartNew));

        final choice3 = await openAndTap(find.text('HỦY BUỔI ĐANG TẬP & TẬP BUỔI MỚI'));
        expect(choice3, equals(ActiveWorkoutGuardChoice.cancelOldAndStartNew));

        final choice4 = await openAndTap(find.text('QUAY LẠI'));
        expect(choice4, equals(ActiveWorkoutGuardChoice.cancel));

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'CollapsibleCompletedSessionCard toggles cleanly between collapsed and expanded at 360x800 without overflow',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        bool isExpanded = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: StatefulBuilder(
                  builder: (context, setState) {
                    return CollapsibleCompletedSessionCard(
                      dayOfWeek: 'T2',
                      sessionNumber: 1,
                      exerciseCount: 3,
                      totalSets: 9,
                      compactDateLabel: '24/11',
                      isExpanded: isExpanded,
                      onToggleExpand: () => setState(() => isExpanded = !isExpanded),
                      trailingMenu: const Icon(
                        Icons.more_vert,
                        key: Key('completed_trailing_menu'),
                      ),
                      expandedBody: const Text('CHI TIẾT BUỔI TẬP ĐÃ HOÀN THÀNH'),
                    );
                  },
                ),
              ),
            ),
          ),
        );

        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.text('T2'), findsOneWidget);
        expect(find.text('Buổi 1'), findsOneWidget);
        expect(find.text('ĐÃ TẬP'), findsOneWidget);
        expect(find.text('3 bài • 9 sets • 24/11'), findsOneWidget);
        expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);
        expect(find.text('CHI TIẾT BUỔI TẬP ĐÃ HOÀN THÀNH'), findsNothing);
        expect(find.byKey(const Key('completed_trailing_menu')), findsNothing);

        // Tap right-corner arrow to expand
        await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(tester.takeException(), isNull);
        expect(find.text('CHI TIẾT BUỔI TẬP ĐÃ HOÀN THÀNH'), findsOneWidget);
        expect(find.byKey(const Key('completed_trailing_menu')), findsOneWidget);

        // Tap again to collapse
        await tester.tap(find.byIcon(Icons.keyboard_arrow_down_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(tester.takeException(), isNull);
        expect(find.text('CHI TIẾT BUỔI TẬP ĐÃ HOÀN THÀNH'), findsNothing);
        expect(find.byKey(const Key('completed_trailing_menu')), findsNothing);

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('WorkoutSessionHelper - Past Week & Clone Guard', () {
    test('isPastWeek returns true when Sunday < today and false for current or future week', () {
      final client = _makeClient(startDate: DateTime(2026, 11, 2)); // W1: Nov 2..8, W2: Nov 9..15, W3: Nov 16..22

      // On Sunday Nov 8 (end of W1), W1 is still current
      expect(
        WorkoutSessionHelper.isPastWeek(client, 1, now: DateTime(2026, 11, 8, 22, 0)),
        isFalse,
      );
      // On Monday Nov 9, W1 is past while W2 is current and W3 is future
      final monNov9 = DateTime(2026, 11, 9, 8, 0);
      expect(WorkoutSessionHelper.isPastWeek(client, 1, now: monNov9), isTrue);
      expect(WorkoutSessionHelper.isPastWeek(client, 2, now: monNov9), isFalse);
      expect(WorkoutSessionHelper.isPastWeek(client, 3, now: monNov9), isFalse);
    });

    test('isWeekCompleted handles empty, mixed, and fully completed weeks', () {
      final client = _makeClient(startDate: DateTime(2026, 11, 2));
      final now = DateTime(2026, 11, 18);

      expect(WorkoutSessionHelper.isWeekCompleted([], client: client, now: now), isFalse);

      final mixed = [
        _makeSession(id: 's1', weekNumber: 3, sessionNumber: 1, dayOfWeek: 'T2', status: SessionStatus.completed),
        _makeSession(id: 's2', weekNumber: 3, sessionNumber: 2, dayOfWeek: 'T6', status: SessionStatus.pending),
      ];
      expect(WorkoutSessionHelper.isWeekCompleted(mixed, client: client, now: now), isFalse);

      final allDone = [
        _makeSession(id: 's1', weekNumber: 2, sessionNumber: 1, dayOfWeek: 'T2', status: SessionStatus.completed),
        _makeSession(id: 's2', weekNumber: 2, sessionNumber: 2, dayOfWeek: 'T4', status: SessionStatus.completed),
      ];
      expect(WorkoutSessionHelper.isWeekCompleted(allDone, client: client, now: now), isTrue);
    });

    test('canCloneFromPreviousWeek hides banner for week 1, past weeks, completed weeks, or empty previous week', () {
      // W1: Nov 2..8, W2: Nov 9..15, W3: Nov 16..22, W4: Nov 23..29
      final client = _makeClient(startDate: DateTime(2026, 11, 2));
      final nowInWeek3 = DateTime(2026, 11, 18); // Wednesday W3

      final sessions = [
        _makeSession(id: 'w1_s1', weekNumber: 1, sessionNumber: 1, dayOfWeek: 'T2', status: SessionStatus.completed),
        _makeSession(id: 'w2_s1', weekNumber: 2, sessionNumber: 1, dayOfWeek: 'T2', status: SessionStatus.completed),
        _makeSession(id: 'w4_s1', weekNumber: 4, sessionNumber: 1, dayOfWeek: 'T2', status: SessionStatus.completed),
      ];

      // Week 1: cannot clone
      expect(
        WorkoutSessionHelper.canCloneFromPreviousWeek(
          client: client,
          selectedWeek: 1,
          allSessions: sessions,
          now: nowInWeek3,
        ),
        isFalse,
      );

      // Week 2: past week (Nov 9..15 < Nov 18) -> hidden even if W1 has sessions
      expect(
        WorkoutSessionHelper.canCloneFromPreviousWeek(
          client: client,
          selectedWeek: 2,
          allSessions: sessions,
          now: nowInWeek3,
        ),
        isFalse,
      );

      // Week 3: current week (not past), not completed, W2 has sessions -> allowed!
      expect(
        WorkoutSessionHelper.canCloneFromPreviousWeek(
          client: client,
          selectedWeek: 3,
          allSessions: sessions,
          now: nowInWeek3,
        ),
        isTrue,
      );

      // Week 4: future week but already all sessions completed -> hidden!
      expect(
        WorkoutSessionHelper.canCloneFromPreviousWeek(
          client: client,
          selectedWeek: 4,
          allSessions: sessions,
          now: nowInWeek3,
        ),
        isFalse,
      );

      // Week 3 when Week 2 has NO sessions -> hidden
      expect(
        WorkoutSessionHelper.canCloneFromPreviousWeek(
          client: client,
          selectedWeek: 3,
          allSessions: [sessions.first], // only w1_s1
          now: nowInWeek3,
        ),
        isFalse,
      );
    });
  });

  group('Read-Only Past Week Widgets at 360x800', () {
    testWidgets(
      'ExerciseCardWidget(readOnly: true) hides editing controls and ignores taps without overflow',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        int callbackCount = 0;
        final ex = WorkoutExercise(
          exerciseId: 'ex_bench',
          exerciseName: 'Barbell Bench Press',
          primaryMuscle: 'Ngực',
          sets: [
            WorkoutSet(setNumber: 1, weightKg: 80, reps: 8, rpe: '@8', isCompleted: true),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: ExerciseCardWidget(
                  exercise: ex,
                  readOnly: true,
                  onAddSet: () => callbackCount++,
                  onRemoveSet: (_) => callbackCount++,
                  onToggleComplete: (_, __) => callbackCount++,
                  onRemoveExercise: () => callbackCount++,
                  onAdjustWeight: (_, __) => callbackCount++,
                  onAdjustReps: (_, __) => callbackCount++,
                  onSelectRpe: (_, __) => callbackCount++,
                  onSwapExercise: () => callbackCount++,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.byType(PopupMenuButton<String>), findsNothing);
        expect(find.text('+ THÊM SET'), findsNothing);

        // Tapping weight, reps, RPE, and check icon triggers no callbacks or modals
        await tester.tap(find.text('80'));
        await tester.tap(find.text('8'));
        await tester.tap(find.text('@8'));
        await tester.tap(find.byIcon(Icons.check));
        await tester.pump();

        expect(callbackCount, equals(0));
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      },
    );

    testWidgets(
      'ActiveWorkoutScreen(readOnly: true) shows CHỈ XEM, ĐÓNG, hides HOÀN THÀNH, RestTimerBar & add exercise at 360x800',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final client = _makeClient(startDate: DateTime(2026, 10, 5)); // Past month
        final session = _makeSession(
          id: 'past_s1',
          weekNumber: 1,
          sessionNumber: 1,
          dayOfWeek: 'T2',
          status: SessionStatus.completed,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: ActiveWorkoutScreen(
              client: client,
              programId: 'prog_1',
              session: session,
              readOnly: true,
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.text('CHỈ XEM'), findsOneWidget);
        expect(find.text('ĐÓNG'), findsOneWidget);
        expect(find.text('HOÀN THÀNH'), findsNothing);
        expect(find.text('THÊM BÀI TẬP TỪ THƯ VIỆN'), findsNothing);
        expect(find.byType(RestTimerBar), findsNothing);

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  });
}
