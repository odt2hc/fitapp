import '../../models/client.dart';
import '../../models/workout_session.dart';

/// Kết quả phân giải hành động khi bấm "Bắt đầu nhanh" (Quick Start) cho học viên.
enum QuickStartActionType {
  resumeActive,
  startTodayScheduled,
  createCurrentWeekSession,
}

/// Thông tin chi tiết buổi tập được chọn hoặc tạo mới bởi Quick Start.
class QuickStartResolution {
  final QuickStartActionType type;
  final WorkoutSession session;
  final bool isNewSession;
  final WorkoutSession? alternativePendingSession;

  const QuickStartResolution({
    required this.type,
    required this.session,
    required this.isNewSession,
    this.alternativePendingSession,
  });
}

/// Bộ công cụ thuần Dart xử lý lịch tập, tuần tập, phiên đang dở và hoàn thành buổi tập.
class WorkoutSessionHelper {
  WorkoutSessionHelper._();

  static const List<String> dayCodes = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

  /// Quy đổi `DateTime.weekday` (1..7) sang mã thứ Việt Nam ('T2'..'CN').
  static String dayCodeForDate(DateTime date) {
    final index = (date.weekday - 1).clamp(0, dayCodes.length - 1);
    return dayCodes[index];
  }

  /// Quy đổi mã thứ ('T2'..'CN') sang độ lệch ngày trong tuần (0..6). Mặc định 0.
  static int dayOffset(String dayCode) {
    final normalized = dayCode.trim().toUpperCase();
    final idx = dayCodes.indexOf(normalized);
    return idx >= 0 ? idx : 0;
  }

  /// Kiểm tra hai mốc thời gian có cùng ngày dương lịch hay không.
  static bool isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  /// Kiểm tra [date] có rơi vào một ngày trước hôm nay (theo lịch địa phương) hay không.
  static bool isStrictlyBeforeToday(DateTime date, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final todayMidnight = DateTime(n.year, n.month, n.day);
    final targetDay = DateTime(date.year, date.month, date.day);
    return targetDay.isBefore(todayMidnight);
  }

  /// Ngày bắt đầu (Thứ Hai / T2) của [weekNumber] (1-indexed) dựa trên tuần chứa `client.startDate`.
  static DateTime getWeekStartDate(Client client, int weekNumber) {
    final d = client.startDate;
    final normalizedStart = DateTime(d.year, d.month, d.day);
    final week1Monday = normalizedStart.subtract(Duration(days: normalizedStart.weekday - 1));
    return week1Monday.add(Duration(days: (weekNumber - 1) * 7));
  }

  /// Ngày kết thúc (Chủ Nhật / CN) của [weekNumber] (1-indexed).
  static DateTime getWeekEndDate(Client client, int weekNumber) {
    return getWeekStartDate(client, weekNumber).add(const Duration(days: 6));
  }

  /// Ngày dự kiến của buổi tập thuộc [weekNumber] và [dayOfWeek].
  static DateTime getScheduledDate(Client client, int weekNumber, String dayOfWeek) {
    return getWeekStartDate(client, weekNumber).add(Duration(days: dayOffset(dayOfWeek)));
  }

  /// Kiểm tra [weekNumber] có phải tuần đã trôi qua hoàn toàn trong quá khứ hay không (Chủ Nhật < hôm nay).
  static bool isPastWeek(Client client, int weekNumber, {DateTime? now}) {
    return isStrictlyBeforeToday(getWeekEndDate(client, weekNumber), now: now);
  }

  /// Kiểm tra toàn bộ buổi tập trong một tuần đã hoàn thành hết hay chưa (trả về `false` nếu tuần chưa có buổi nào).
  static bool isWeekCompleted(
    List<WorkoutSession> weekSessions, {
    Client? client,
    DateTime? now,
  }) {
    if (weekSessions.isEmpty) return false;
    return weekSessions.every((s) {
      if (s.status == SessionStatus.completed) return true;
      if (client != null &&
          s.status == SessionStatus.pending &&
          s.exercises.isNotEmpty) {
        final refDate = s.startTime ?? getScheduledDate(client, s.weekNumber, s.dayOfWeek);
        return isStrictlyBeforeToday(refDate, now: now);
      }
      return false;
    });
  }

  /// Xác định có được phép hiển thị nút "Nhân bản từ tuần trước" cho [selectedWeek] hay không.
  /// Ẩn nếu đang ở tuần 1, tuần quá khứ, tuần đã hoàn thành hết buổi tập, hoặc tuần trước chưa có buổi nào.
  static bool canCloneFromPreviousWeek({
    required Client client,
    required int selectedWeek,
    required List<WorkoutSession> allSessions,
    DateTime? now,
  }) {
    if (selectedWeek < 2) return false;
    if (isPastWeek(client, selectedWeek, now: now)) return false;

    final currentWeekSessions =
        allSessions.where((s) => s.weekNumber == selectedWeek).toList();
    if (isWeekCompleted(currentWeekSessions, client: client, now: now)) {
      return false;
    }

    return allSessions.any((s) => s.weekNumber == selectedWeek - 1);
  }

  /// Tìm buổi tập `inProgress` ưu tiên cao nhất trong danh sách:
  /// - Nhiều set đã hoàn thành nhất (`completedSetsCount`)
  /// - Nếu bằng nhau, ưu tiên `startTime` mới nhất
  /// - Nếu vẫn bằng nhau, ưu tiên `durationSeconds` cao nhất.
  static WorkoutSession? findActiveSession(List<WorkoutSession> sessions) {
    final active = sessions.where((s) => s.status == SessionStatus.inProgress).toList();
    if (active.isEmpty) return null;

    active.sort((a, b) {
      final setsCmp = b.completedSetsCount.compareTo(a.completedSetsCount);
      if (setsCmp != 0) return setsCmp;

      final aStart = a.startTime ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bStart = b.startTime ?? DateTime.fromMillisecondsSinceEpoch(0);
      final timeCmp = bStart.compareTo(aStart);
      if (timeCmp != 0) return timeCmp;

      return b.durationSeconds.compareTo(a.durationSeconds);
    });

    return active.first;
  }

  /// Kiểm tra xem có buổi tập `inProgress` khác với [targetSessionId] đang chạy hay không.
  static WorkoutSession? findConflictingActiveSession(
    List<WorkoutSession> sessions, {
    String? targetSessionId,
  }) {
    final active = findActiveSession(sessions);
    if (active != null && active.id != targetSessionId) {
      return active;
    }
    return null;
  }

  /// Xác định tuần tập hiện tại của học viên theo thứ tự ưu tiên:
  /// 1. Tuần của buổi tập `inProgress` đang chạy (nếu có)
  /// 2. Tuần theo lịch (`calWeek`) nếu có ít nhất 1 buổi trong tuần đó
  /// 3. Tuần nhỏ nhất có buổi `pending`
  /// 4. `calWeek.clamp(1, maxWeek)` nếu có buổi tập, ngược lại trả về 1.
  static int calculateCurrentTrainingWeek(
    Client client,
    List<WorkoutSession> sessions, {
    DateTime? now,
  }) {
    final active = findActiveSession(sessions);
    if (active != null) {
      return active.weekNumber;
    }

    final currentNow = now ?? DateTime.now();
    final normalizedNow = DateTime(currentNow.year, currentNow.month, currentNow.day);
    final todayMonday = normalizedNow.subtract(Duration(days: normalizedNow.weekday - 1));
    final week1Monday = getWeekStartDate(client, 1);
    final diffDays = DateTime.utc(todayMonday.year, todayMonday.month, todayMonday.day)
        .difference(DateTime.utc(week1Monday.year, week1Monday.month, week1Monday.day))
        .inDays;
    final calWeek = diffDays >= 0 ? (diffDays ~/ 7) + 1 : 1;

    if (sessions.any((s) => s.weekNumber == calWeek)) {
      return calWeek;
    }

    final pending = sessions.where((s) => s.status == SessionStatus.pending).toList();
    if (pending.isNotEmpty) {
      int minPendingWeek = pending.first.weekNumber;
      for (final s in pending) {
        if (s.weekNumber < minPendingWeek) {
          minPendingWeek = s.weekNumber;
        }
      }
      return minPendingWeek;
    }

    if (sessions.isNotEmpty) {
      int maxWeek = 1;
      for (final s in sessions) {
        if (s.weekNumber > maxWeek) {
          maxWeek = s.weekNumber;
        }
      }
      return calWeek.clamp(1, maxWeek);
    }

    return 1;
  }

  /// Phân giải buổi tập phù hợp nhất khi PT bấm Quick Start cho học viên.
  static QuickStartResolution resolveQuickStart({
    required Client client,
    required List<WorkoutSession> existingSessions,
    DateTime? now,
    String? customId,
  }) {
    final active = findActiveSession(existingSessions);
    if (active != null) {
      return QuickStartResolution(
        type: QuickStartActionType.resumeActive,
        session: active,
        isNewSession: false,
      );
    }

    final currentNow = now ?? DateTime.now();
    final todayCode = dayCodeForDate(currentNow);
    final targetWeek = existingSessions.isEmpty
        ? 1
        : calculateCurrentTrainingWeek(client, existingSessions, now: currentNow);

    final todayCandidates = existingSessions.where((s) {
      if (s.status != SessionStatus.pending) return false;
      final matchesStartTime = s.startTime != null && isSameDay(s.startTime!, currentNow);
      final matchesScheduledDate = isSameDay(
        getScheduledDate(client, s.weekNumber, s.dayOfWeek),
        currentNow,
      );
      final matchesWeekAndDay = s.weekNumber == targetWeek && s.dayOfWeek == todayCode;
      return matchesStartTime || matchesScheduledDate || matchesWeekAndDay;
    }).toList()
      ..sort((a, b) {
        final weekCmp = a.weekNumber.compareTo(b.weekNumber);
        return weekCmp != 0 ? weekCmp : a.sessionNumber.compareTo(b.sessionNumber);
      });

    if (todayCandidates.isNotEmpty) {
      return QuickStartResolution(
        type: QuickStartActionType.startTodayScheduled,
        session: todayCandidates.first,
        isNewSession: false,
      );
    }

    int maxSessionNumber = 0;
    for (final s in existingSessions) {
      if (s.weekNumber == targetWeek && s.sessionNumber > maxSessionNumber) {
        maxSessionNumber = s.sessionNumber;
      }
    }
    final nextSessionNum = maxSessionNumber + 1;

    final allPending = existingSessions
        .where((s) => s.status == SessionStatus.pending)
        .toList()
      ..sort((a, b) {
        final weekCmp = a.weekNumber.compareTo(b.weekNumber);
        return weekCmp != 0 ? weekCmp : a.sessionNumber.compareTo(b.sessionNumber);
      });
    final targetWeekPending = allPending.where((s) => s.weekNumber == targetWeek);
    final WorkoutSession? altPending = targetWeekPending.isNotEmpty
        ? targetWeekPending.first
        : (allPending.isNotEmpty ? allPending.first : null);

    final newSession = WorkoutSession(
      id: customId ?? 'session_w${targetWeek}_s${nextSessionNum}_${currentNow.millisecondsSinceEpoch}',
      weekNumber: targetWeek,
      sessionNumber: nextSessionNum,
      dayOfWeek: todayCode,
      status: SessionStatus.inProgress,
      startTime: currentNow,
      coachNotes: 'Buổi tập trực tiếp ($todayCode • Tuần $targetWeek)',
      exercises: [],
    );

    return QuickStartResolution(
      type: QuickStartActionType.createCurrentWeekSession,
      session: newSession,
      isNewSession: true,
      alternativePendingSession: altPending,
    );
  }

  /// Hoàn thành buổi tập an toàn: đánh dấu `completed`, gán `endTime`, tính lại volume
  /// và bảo toàn toàn bộ sets/mức tạ đã tập.
  static WorkoutSession completeSessionSafely(WorkoutSession session, {DateTime? now}) {
    session.status = SessionStatus.completed;
    session.endTime = now ?? DateTime.now();
    session.recalculateVolume();
    return session;
  }

  /// Kiểm tra có nên xoá hẳn buổi tập khi huỷ bỏ hay không (xoá nếu chưa có bài tập nào).
  static bool shouldDeleteOnCancel(WorkoutSession session) => session.exercises.isEmpty;

  /// Định dạng thời lượng giây sang `MM:SS` hoặc `HH:MM:SS`.
  static String formatDuration(int seconds) {
    final safeSeconds = seconds < 0 ? 0 : seconds;
    final h = safeSeconds ~/ 3600;
    final m = (safeSeconds % 3600) ~/ 60;
    final s = safeSeconds % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}
