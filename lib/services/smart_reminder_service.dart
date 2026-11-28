import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/client.dart';
import '../models/workout_session.dart';
import '../core/constants/app_colors.dart';

/// Các loại nhắc nhở thông minh dựa trên ngữ cảnh sinh học & thói quen
enum SmartReminderType {
  workoutHabit, // Nhắc giờ tập quen thuộc
  activeRecovery, // Gợi ý ngày nghỉ phục hồi / Foam rolling / Giãn cơ
  postWorkoutNutrition, // Phục hồi dinh dưỡng sau buổi tập
  habitStreakProtection, // Cảnh báo nguy cơ đứt chuỗi thói quen
  deloadWeek, // Tuần xả tải phục hồi khớp & thần kinh
}

/// Mô hình Dữ liệu Nhắc nhở Thông minh đã được cá nhân hoá
class SmartReminder {
  final String id;
  final String clientId;
  final String clientName;
  final SmartReminderType type;
  final String title;
  final String message;
  final String coachTip;
  final String habitualTimeStr;
  final List<String> habitualDays;
  final TimeOfDay targetTime;
  final bool isRestDay;
  final int readinessScore; // 0..100
  final String readinessLabel;
  final Color statusColor;
  final String suggestedCoachMessage;
  final DateTime generatedAt;
  final bool isScheduled;

  SmartReminder({
    required this.id,
    required this.clientId,
    required this.clientName,
    required this.type,
    required this.title,
    required this.message,
    required this.coachTip,
    required this.habitualTimeStr,
    required this.habitualDays,
    required this.targetTime,
    required this.isRestDay,
    required this.readinessScore,
    required this.readinessLabel,
    required this.statusColor,
    required this.suggestedCoachMessage,
    required this.generatedAt,
    this.isScheduled = false,
  });

  IconData get icon {
    switch (type) {
      case SmartReminderType.workoutHabit:
        return Icons.access_time_filled_rounded;
      case SmartReminderType.activeRecovery:
        return Icons.spa_rounded;
      case SmartReminderType.postWorkoutNutrition:
        return Icons.restaurant_rounded;
      case SmartReminderType.habitStreakProtection:
        return Icons.battery_alert_rounded;
      case SmartReminderType.deloadWeek:
        return Icons.healing_rounded;
    }
  }

  /// Hint ngắn gọn xuất hiện ngoài Main Board
  String get hintText {
    switch (type) {
      case SmartReminderType.workoutHabit:
        return '$habitualTimeStr • Khung giờ tập quen thuộc';
      case SmartReminderType.activeRecovery:
        return 'Hôm nay: Ngày nghỉ phục hồi (Active Recovery)';
      case SmartReminderType.postWorkoutNutrition:
        return 'Đã hoàn thành hôm nay • Nạp phục hồi';
      case SmartReminderType.habitStreakProtection:
        return 'Nghỉ > 3 ngày • Nhắc duy trì thói quen';
      case SmartReminderType.deloadWeek:
        return 'Tuần Deload • Xả tải khớp & CNS';
    }
  }
}

/// Cấu hình cài đặt Nhắc nhở Thông minh của học viên
class SmartReminderSettings {
  final String clientId;
  final bool isEnabled;
  final bool autoDetectHabit;
  final int? customHour;
  final int? customMinute;
  final int leadTimeMinutes; // Nhắc trước bao nhiêu phút (15, 30, 45, 60)
  final bool enableRestDayTips;
  final bool enableStreakAlerts;

  SmartReminderSettings({
    required this.clientId,
    this.isEnabled = true,
    this.autoDetectHabit = true,
    this.customHour,
    this.customMinute,
    this.leadTimeMinutes = 45,
    this.enableRestDayTips = true,
    this.enableStreakAlerts = true,
  });

  Map<String, dynamic> toMap() {
    return {
      'isEnabled': isEnabled,
      'autoDetectHabit': autoDetectHabit,
      'customHour': customHour,
      'customMinute': customMinute,
      'leadTimeMinutes': leadTimeMinutes,
      'enableRestDayTips': enableRestDayTips,
      'enableStreakAlerts': enableStreakAlerts,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  factory SmartReminderSettings.fromMap(String clientId, Map<String, dynamic>? map) {
    if (map == null) return SmartReminderSettings(clientId: clientId);
    return SmartReminderSettings(
      clientId: clientId,
      isEnabled: map['isEnabled'] ?? true,
      autoDetectHabit: map['autoDetectHabit'] ?? true,
      customHour: map['customHour'] as int?,
      customMinute: map['customMinute'] as int?,
      leadTimeMinutes: map['leadTimeMinutes'] ?? 45,
      enableRestDayTips: map['enableRestDayTips'] ?? true,
      enableStreakAlerts: map['enableStreakAlerts'] ?? true,
    );
  }
}

/// Động cơ Phân tích Hành vi & Nhắc nhở Thông minh (Smart Reminders Engine)
class SmartReminderService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final Map<String, SmartReminderSettings> _settingsCache = {};

  /// 1. PHÂN TÍCH HÀNH VI TẬP LUYỆN & TÌM KHUNG GIỜ THÓI QUEN
  static HabitualPattern analyzeHabitualPattern(
    List<WorkoutSession> sessions, {
    SmartReminderSettings? settings,
  }) {
    final Map<int, int> hourCounts = {};
    final Map<int, int> minuteCounts = {};
    final Map<String, int> dayCounts = {'T2': 0, 'T3': 0, 'T4': 0, 'T5': 0, 'T6': 0, 'T7': 0, 'CN': 0};

    for (final s in sessions) {
      if (s.dayOfWeek.isNotEmpty && dayCounts.containsKey(s.dayOfWeek)) {
        dayCounts[s.dayOfWeek] = (dayCounts[s.dayOfWeek] ?? 0) + 1;
      }

      if (s.startTime != null) {
        final h = s.startTime!.hour;
        final m = s.startTime!.minute;
        hourCounts[h] = (hourCounts[h] ?? 0) + 1;
        minuteCounts[m] = (minuteCounts[m] ?? 0) + 1;
      }
    }

    // Xác định khung giờ tập quen thuộc nhất (Mode of hour)
    int bestHour = 17; // Mặc định 17:30 nếu chưa đủ dữ liệu
    int bestMinute = 30;

    if (settings != null && !settings.autoDetectHabit && settings.customHour != null) {
      bestHour = settings.customHour!;
      bestMinute = settings.customMinute ?? 0;
    } else if (hourCounts.isNotEmpty) {
      var maxCount = -1;
      hourCounts.forEach((h, freq) {
        if (freq > maxCount) {
          maxCount = freq;
          bestHour = h;
        }
      });
      // Làm tròn phút về 00 hoặc 30 cho chuyên nghiệp
      bestMinute = (bestMinute >= 15 && bestMinute < 45) ? 30 : 0;
    }

    // Xác định các ngày tập quen thuộc (lấy top 3 ngày có nhiều buổi tập nhất)
    final sortedDays = dayCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final List<String> topDays = sortedDays
        .where((e) => e.value > 0)
        .take(3)
        .map((e) => e.key)
        .toList();

    if (topDays.isEmpty) {
      topDays.addAll(['T2', 'T4', 'T6']);
    }

    final formattedHour = bestHour.toString().padLeft(2, '0');
    final formattedMin = bestMinute.toString().padLeft(2, '0');
    final timeStr = '$formattedHour:$formattedMin (${topDays.join(', ')})';

    return HabitualPattern(
      hour: bestHour,
      minute: bestMinute,
      habitualDays: topDays,
      displayString: timeStr,
      analyzedSessionsCount: sessions.length,
    );
  }

  /// 2. PHÂN TÍCH NGỮ CẢNH HÔM NAY VÀ TẠO NHẮC NHỞ THÔNG MINH
  static SmartReminder generateSmartReminder({
    required Client client,
    required List<WorkoutSession> sessions,
    SmartReminderSettings? settings,
    DateTime? currentTime,
  }) {
    final now = currentTime ?? DateTime.now();
    final pattern = analyzeHabitualPattern(sessions, settings: settings);

    // Tìm buổi tập gần nhất đã hoàn thành
    final completedSessions = sessions.where((s) => s.status == SessionStatus.completed).toList()
      ..sort((a, b) {
        final dateA = a.endTime ?? a.startTime ?? DateTime(2020);
        final dateB = b.endTime ?? b.startTime ?? DateTime(2020);
        return dateB.compareTo(dateA);
      });

    final lastCompleted = completedSessions.isNotEmpty ? completedSessions.first : null;
    final lastCompletedDate = lastCompleted?.endTime ?? lastCompleted?.startTime;

    // Tính số ngày kể từ buổi tập gần nhất
    final int daysSinceLast = lastCompletedDate != null
        ? now.difference(lastCompletedDate).inDays
        : 999;

    // Kiểm tra xem hôm nay học viên đã tập xong chưa
    final bool hasCompletedToday = lastCompletedDate != null &&
        lastCompletedDate.year == now.year &&
        lastCompletedDate.month == now.month &&
        lastCompletedDate.day == now.day;

    // Chuyển weekday hiện tại sang mã T2, T3...
    final currentDayCode = _weekdayToDayCode(now.weekday);
    final bool isHabitualDay = pattern.habitualDays.contains(currentDayCode);

    // Tìm buổi tập hôm nay hoặc buổi tập tiếp theo chưa tập
    final pendingSessions = sessions.where((s) => s.status != SessionStatus.completed).toList()
      ..sort((a, b) => (a.weekNumber * 10 + a.sessionNumber).compareTo(b.weekNumber * 10 + b.sessionNumber));

    final nextSession = pendingSessions.isNotEmpty ? pendingSessions.first : null;

    final targetTime = TimeOfDay(hour: pattern.hour, minute: pattern.minute);
    final String clientShortName = client.fullName.trim().split(' ').last;

    // =========================================================================
    // KỊCH BẢN 1: Học viên đã hoàn thành buổi tập hôm nay -> Gợi ý nạp dinh dưỡng & phục hồi
    // =========================================================================
    if (hasCompletedToday) {
      return SmartReminder(
        id: 'rem_post_${client.id}_${DateFormat('yyyyMMdd').format(now)}',
        clientId: client.id,
        clientName: client.fullName,
        type: SmartReminderType.postWorkoutNutrition,
        title: '🥑 Cửa sổ Phục hồi & Dinh dưỡng sau tập',
        message: 'Học viên $clientShortName đã hoàn thành xuất sắc buổi tập hôm nay. Đây là giai đoạn vàng để phục hồi sợi cơ và bù đắp năng lượng tiêu hao.',
        coachTip: 'Khuyên học viên nạp 25-30g protein chất lượng cao (thịt nạc, trứng, whey) và bổ sung 2L nước trước khi ngủ.',
        habitualTimeStr: pattern.displayString,
        habitualDays: pattern.habitualDays,
        targetTime: targetTime,
        isRestDay: true,
        readinessScore: 82,
        readinessLabel: 'Đang bù đắp năng lượng',
        statusColor: AppColors.accentPrimary,
        suggestedCoachMessage: 'Chào $clientShortName, hôm nay tập rất tốt nhé! Về nhà bạn nhớ uống nhiều nước, ăn đủ đạm và ngủ sớm trước 23:00 để cơ bắp phục hồi và phát triển tối đa nha! 💪✨',
        generatedAt: now,
      );
    }

    // =========================================================================
    // KỊCH BẢN 2: Hôm nay là NGÀY TẬP THEO THÓI QUEN (hoặc theo giáo án) và chưa tập
    // =========================================================================
    if (isHabitualDay && daysSinceLast < 5) {
      final String sessionDesc = nextSession != null
          ? 'Buổi ${nextSession.sessionNumber} (Tuần ${nextSession.weekNumber})'
          : 'Buổi tập theo lịch';

      return SmartReminder(
        id: 'rem_workout_${client.id}_${DateFormat('yyyyMMdd').format(now)}',
        clientId: client.id,
        clientName: client.fullName,
        type: SmartReminderType.workoutHabit,
        title: '🎯 Khung giờ tập quen thuộc: ${pattern.hour.toString().padLeft(2, '0')}:${pattern.minute.toString().padLeft(2, '0')}',
        message: 'Đến khung giờ tập quen thuộc của $clientShortName (~${pattern.hour.toString().padLeft(2, '0')}:${pattern.minute.toString().padLeft(2, '0')}). Giáo án $sessionDesc đã sẵn sàng trên sàn.',
        coachTip: 'Gửi lời nhắc trước 45 phút giúp học viên sắp xếp công việc và chuẩn bị tinh thần tập luyện tốt nhất.',
        habitualTimeStr: pattern.displayString,
        habitualDays: pattern.habitualDays,
        targetTime: targetTime,
        isRestDay: false,
        readinessScore: 95,
        readinessLabel: 'Sẵn sàng bùng nổ',
        statusColor: AppColors.accentPrimary,
        suggestedCoachMessage: 'Chào $clientShortName, sắp đến giờ tập quen thuộc (~${pattern.hour.toString().padLeft(2, '0')}:${pattern.minute.toString().padLeft(2, '0')}) rồi nè! Hôm nay chúng mình có lịch $sessionDesc, bạn nhớ nạp nhẹ carbs và uống đủ nước trước khi qua nhé. Hẹn gặp bạn trên sàn tập! 💪🔥',
        generatedAt: now,
      );
    }

    // =========================================================================
    // KỊCH BẢN 3: Nghỉ quá lâu (>= 4 ngày) -> Nhắc nhở bảo vệ chuỗi thói quen
    // =========================================================================
    if (daysSinceLast >= 4 && daysSinceLast < 60) {
      return SmartReminder(
        id: 'rem_streak_${client.id}_${DateFormat('yyyyMMdd').format(now)}',
        clientId: client.id,
        clientName: client.fullName,
        type: SmartReminderType.habitStreakProtection,
        title: '⚡ Nhắc nhở bảo vệ chuỗi thói quen (Streak Protection)',
        message: 'Đã $daysSinceLast ngày $clientShortName chưa có buổi tập nào trên sàn. Quá 72h nghỉ liên tiếp sẽ làm giảm độ nhạy thần kinh cơ và giảm động lực thích nghi.',
        coachTip: 'Gửi tin nhắn hỏi thăm nhẹ nhàng và đề xuất một buổi tập khởi động 35-40 phút để lấy lại cảm giác tạ.',
        habitualTimeStr: pattern.displayString,
        habitualDays: pattern.habitualDays,
        targetTime: targetTime,
        isRestDay: false,
        readinessScore: 70,
        readinessLabel: 'Cần tái kích hoạt',
        statusColor: const Color(0xFFFF9800),
        suggestedCoachMessage: 'Chào $clientShortName ơi, mấy hôm nay công việc bận rộn không? Sắp xếp thời gian ghé phòng tập một buổi nhẹ nhàng cùng mình để duy trì phong độ và lấy lại năng lượng nhé! Mình luôn sẵn sàng hỗ trợ bạn. 🔥',
        generatedAt: now,
      );
    }

    // =========================================================================
    // KỊCH BẢN 4: Vừa tập nặng hôm qua HOẶC hôm nay không phải ngày tập theo thói quen -> GỢI Ý NGÀY NGHỈ PHỤC HỒI
    // =========================================================================
    final bool trainedYesterday = daysSinceLast == 1;
    final bool isHeavyYesterday = trainedYesterday && (lastCompleted?.totalVolumeKg ?? 0) > 6000;

    final String reason = isHeavyYesterday
        ? 'Học viên vừa hoàn thành buổi tập nặng hôm qua (${lastCompleted?.exercises.firstOrNull?.exerciseName ?? 'Chân/Lưng'}). Cơ bắp cần 48h để siêu bù trừ.'
        : 'Hôm nay là ngày nghỉ theo chu kỳ tập luyện (${pattern.habitualDays.join(', ')}). Không hối thúc tập nặng để tránh mệt mỏi hệ thần kinh.';

    return SmartReminder(
      id: 'rem_rest_${client.id}_${DateFormat('yyyyMMdd').format(now)}',
      clientId: client.id,
      clientName: client.fullName,
      type: SmartReminderType.activeRecovery,
      title: '💤 Gợi ý Ngày nghỉ phục hồi (Rest & Active Recovery)',
      message: reason,
      coachTip: 'Khuyên học viên đi bộ nhẹ 20 phút, giãn cơ toàn thân hoặc foam rolling. Cơ bắp phát triển khi nghỉ ngơi, không phải lúc tập.',
      habitualTimeStr: pattern.displayString,
      habitualDays: pattern.habitualDays,
      targetTime: targetTime,
      isRestDay: true,
      readinessScore: isHeavyYesterday ? 55 : 68,
      readinessLabel: 'Nghỉ ngơi tái tạo cơ',
      statusColor: const Color(0xFF00E5FF),
      suggestedCoachMessage: 'Chào $clientShortName, hôm nay là NGÀY NGHỈ PHỤC HỒI theo giáo án nhé! Bạn cứ thoải mái nghỉ ngơi, đi bộ nhẹ nhàng hoặc giãn cơ thư giãn. Không cần tập nặng hôm nay đâu, cơ bắp phát triển trong lúc nghỉ ngơi nha! 🥑💤',
      generatedAt: now,
    );
  }

  /// 3. LƯU VÀ ĐỌC CẤU HÌNH NHẮC NHỞ TỪ FIRESTORE
  static Future<SmartReminderSettings> getSettings(String clientId) async {
    if (_settingsCache.containsKey(clientId)) {
      return _settingsCache[clientId]!;
    }
    try {
      DocumentSnapshot<Map<String, dynamic>> doc;
      try {
        doc = await _db
            .collection('clients')
            .doc(clientId)
            .collection('smart_reminders')
            .doc('settings')
            .get(const GetOptions(source: Source.serverAndCache))
            .timeout(const Duration(seconds: 2));
      } catch (_) {
        doc = await _db
            .collection('clients')
            .doc(clientId)
            .collection('smart_reminders')
            .doc('settings')
            .get(const GetOptions(source: Source.cache));
      }
      final settings = SmartReminderSettings.fromMap(clientId, doc.data());
      _settingsCache[clientId] = settings;
      return settings;
    } catch (_) {
      final def = SmartReminderSettings(clientId: clientId);
      _settingsCache[clientId] = def;
      return def;
    }
  }

  static Future<void> saveSettings(SmartReminderSettings settings) async {
    _settingsCache[settings.clientId] = settings;
    try {
      await _db
          .collection('clients')
          .doc(settings.clientId)
          .collection('smart_reminders')
          .doc('settings')
          .set(settings.toMap(), SetOptions(merge: true));
    } catch (e) {
      print('Save smart reminder settings notice: $e');
    }
  }

  /// 4. HÀNH ĐỘNG GỬI TIN NHẮN TẬN NƠI (ZALO, SMS)
  static Future<void> launchMessageApp({
    required String? phoneNumber,
    required String messageText,
  }) async {
    final cleanPhone = phoneNumber?.replaceAll(RegExp(r'[^0-9+]'), '') ?? '';
    final encodedMessage = Uri.encodeComponent(messageText);

    // Thử gửi qua SMS
    final smsUri = Uri.parse('sms:$cleanPhone?body=$encodedMessage');
    try {
      if (await canLaunchUrl(smsUri)) {
        await launchUrl(smsUri);
        return;
      }
    } catch (_) {}

    // Fallback: Mở ứng dụng Zalo chat nếu có số điện thoại
    if (cleanPhone.isNotEmpty) {
      final zaloUri = Uri.parse('https://zalo.me/$cleanPhone');
      try {
        if (await canLaunchUrl(zaloUri)) {
          await launchUrl(zaloUri, mode: LaunchMode.externalApplication);
          return;
        }
      } catch (_) {}
    }
  }

  static String _weekdayToDayCode(int weekday) {
    switch (weekday) {
      case DateTime.monday:
        return 'T2';
      case DateTime.tuesday:
        return 'T3';
      case DateTime.wednesday:
        return 'T4';
      case DateTime.thursday:
        return 'T5';
      case DateTime.friday:
        return 'T6';
      case DateTime.saturday:
        return 'T7';
      case DateTime.sunday:
        return 'CN';
      default:
        return 'T2';
    }
  }
}

/// Mô hình Thói quen tập luyện đã phân tích
class HabitualPattern {
  final int hour;
  final int minute;
  final List<String> habitualDays;
  final String displayString;
  final int analyzedSessionsCount;

  HabitualPattern({
    required this.hour,
    required this.minute,
    required this.habitualDays,
    required this.displayString,
    required this.analyzedSessionsCount,
  });
}
