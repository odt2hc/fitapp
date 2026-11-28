import 'package:flutter_test/flutter_test.dart';
import 'package:fitapp/models/client.dart';
import 'package:fitapp/models/workout_session.dart';
import 'package:fitapp/models/workout_exercise.dart';
import 'package:fitapp/models/workout_set.dart';
import 'package:fitapp/services/smart_reminder_service.dart';

void main() {
  group('SmartReminderService - Habit & Recovery Engine Tests', () {
    final client = Client(
      id: 'client_smart_01',
      ptId: 'pt_demo_01',
      fullName: 'Nguyễn Văn Tuấn',
      gender: 'Nam',
      birthYear: 1995,
      height: 175,
      weight: 72,
      primaryGoal: 'Tăng sức mạnh',
      startDate: DateTime(2025, 10, 1),
      endDate: DateTime(2026, 1, 1),
      phone: '0901234567',
    );

    test('Phát hiện chính xác khung giờ tập quen thuộc từ lịch sử buổi tập', () {
      final sessions = [
        WorkoutSession(
          id: 's1',
          weekNumber: 1,
          sessionNumber: 1,
          dayOfWeek: 'T2',
          startTime: DateTime(2025, 10, 20, 17, 30),
          endTime: DateTime(2025, 10, 20, 18, 30),
          status: SessionStatus.completed,
          exercises: [],
        ),
        WorkoutSession(
          id: 's2',
          weekNumber: 1,
          sessionNumber: 2,
          dayOfWeek: 'T4',
          startTime: DateTime(2025, 10, 22, 17, 30),
          endTime: DateTime(2025, 10, 22, 18, 30),
          status: SessionStatus.completed,
          exercises: [],
        ),
        WorkoutSession(
          id: 's3',
          weekNumber: 1,
          sessionNumber: 3,
          dayOfWeek: 'T6',
          startTime: DateTime(2025, 10, 24, 17, 45),
          endTime: DateTime(2025, 10, 24, 18, 45),
          status: SessionStatus.completed,
          exercises: [],
        ),
      ];

      final pattern = SmartReminderService.analyzeHabitualPattern(sessions);

      expect(pattern.hour, 17);
      expect(pattern.habitualDays.contains('T2'), isTrue);
      expect(pattern.habitualDays.contains('T4'), isTrue);
      expect(pattern.habitualDays.contains('T6'), isTrue);
      expect(pattern.displayString, contains('17:'));
    });

    test('Gợi ý Ngày nghỉ phục hồi (Rest Day) thay vì spam nhắc tập khi hôm nay không phải ngày tập', () {
      // Giả sử học viên tập T2, T4, T6. Hôm nay là Thứ Ba (T3 - 2025-10-21)
      final currentTime = DateTime(2025, 10, 21, 14, 0); // Thứ Ba

      final sessions = [
        WorkoutSession(
          id: 's1',
          weekNumber: 1,
          sessionNumber: 1,
          dayOfWeek: 'T2',
          startTime: DateTime(2025, 10, 20, 17, 30),
          endTime: DateTime(2025, 10, 20, 18, 30),
          status: SessionStatus.completed,
          totalVolumeKg: 7500,
          exercises: [
            WorkoutExercise(
              exerciseId: 'ex1',
              exerciseName: 'HB ATG Squat',
              primaryMuscle: 'Chân',
              orderIndex: 0,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 80, reps: 5, isCompleted: true),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 's2',
          weekNumber: 1,
          sessionNumber: 2,
          dayOfWeek: 'T4',
          status: SessionStatus.pending,
          exercises: [],
        ),
      ];

      final reminder = SmartReminderService.generateSmartReminder(
        client: client,
        sessions: sessions,
        currentTime: currentTime,
      );

      expect(reminder.type, SmartReminderType.activeRecovery);
      expect(reminder.isRestDay, isTrue);
      expect(reminder.title, contains('Ngày nghỉ phục hồi'));
      expect(reminder.suggestedCoachMessage, contains('NGÀY NGHỈ PHỤC HỒI'));
    });

    test('Nhắc nhở đúng khung giờ quen thuộc khi hôm nay là ngày tập theo lịch', () {
      // Giả sử hôm nay là Thứ Hai (T2 - 2025-10-27 lúc 16:30)
      final currentTime = DateTime(2025, 10, 27, 16, 30); // Thứ Hai, trước giờ tập 1 tiếng

      final sessions = [
        WorkoutSession(
          id: 's1',
          weekNumber: 1,
          sessionNumber: 3,
          dayOfWeek: 'T6',
          startTime: DateTime(2025, 10, 24, 17, 30),
          endTime: DateTime(2025, 10, 24, 18, 30),
          status: SessionStatus.completed,
          exercises: [],
        ),
        WorkoutSession(
          id: 's2',
          weekNumber: 2,
          sessionNumber: 1,
          dayOfWeek: 'T2',
          status: SessionStatus.pending,
          exercises: [
            WorkoutExercise(
              exerciseId: 'ex1',
              exerciseName: 'Barbell Bench Press',
              primaryMuscle: 'Ngực',
              orderIndex: 0,
              sets: [],
            ),
          ],
        ),
      ];

      final reminder = SmartReminderService.generateSmartReminder(
        client: client,
        sessions: sessions,
        currentTime: currentTime,
      );

      expect(reminder.type, SmartReminderType.workoutHabit);
      expect(reminder.isRestDay, isFalse);
      expect(reminder.readinessScore, greaterThanOrEqualTo(90));
      expect(reminder.title, contains('Khung giờ tập quen thuộc'));
      expect(reminder.suggestedCoachMessage, contains('17:'));
    });

    test('Bảo vệ chuỗi thói quen khi học viên nghỉ quá 3 ngày', () {
      // Lần tập cuối là 2025-10-20. Hiện tại là 2025-10-25 (5 ngày sau)
      final currentTime = DateTime(2025, 10, 25, 10, 0);

      final sessions = [
        WorkoutSession(
          id: 's1',
          weekNumber: 1,
          sessionNumber: 1,
          dayOfWeek: 'T2',
          startTime: DateTime(2025, 10, 20, 17, 30),
          endTime: DateTime(2025, 10, 20, 18, 30),
          status: SessionStatus.completed,
          exercises: [],
        ),
      ];

      final reminder = SmartReminderService.generateSmartReminder(
        client: client,
        sessions: sessions,
        currentTime: currentTime,
      );

      expect(reminder.type, SmartReminderType.habitStreakProtection);
      expect(reminder.title, contains('chuỗi thói quen'));
      expect(reminder.message, contains('ngày'));
    });
  });
}
