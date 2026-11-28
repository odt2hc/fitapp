import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/workout_session_helper.dart';
import '../models/client.dart';
import '../models/workout_session.dart';
import '../services/firestore_service.dart';
import '../services/smart_reminder_service.dart';
import 'smart_reminders_modal.dart';

/// Bảng màu nhận diện riêng biệt cho từng học viên (Dark Athletic High-Contrast Palette)
class ClientColorPalette {
  static const List<Color> palette = [
    Color(0xFFCCFF00), // Neon Volt
    Color(0xFF38BDF8), // Sky Cyan
    Color(0xFFFF9426), // Cyber Orange
    Color(0xFFA855F7), // Electric Violet
    Color(0xFF10B981), // Emerald Mint
    Color(0xFFF43F5E), // Coral Rose
    Color(0xFFFACC15), // Solar Gold
    Color(0xFF2DD4BF), // Teal Aqua
    Color(0xFFEC4899), // Hot Pink
    Color(0xFF60A5FA), // Cobalt Blue
  ];

  /// Cấp phát màu sắc không trùng lặp cho danh sách học viên để dễ phân biệt trực quan
  static Map<String, Color> buildColorMap(List<Client> clients) {
    final sorted = List<Client>.from(clients)
      ..sort((a, b) => a.id.compareTo(b.id));
    final Map<String, Color> map = {};
    for (var i = 0; i < sorted.length; i++) {
      map[sorted[i].id] = palette[i % palette.length];
    }
    return map;
  }

  static Color colorForClient(Client client, List<Client> allClients) {
    final map = buildColorMap(allClients);
    return map[client.id] ?? palette.first;
  }
}

/// Dữ liệu một ca tập của học viên trên Calendar tuần hiện tại
class ClientScheduleEntry {
  final Client client;
  final Color clientColor;
  final DateTime date;
  final String dayCode; // T2..CN
  final String timeStr; // HH:mm
  final int sortMinutes;
  final WorkoutSession? session;
  final String sessionTitle;
  final String muscleSummary;
  final SessionStatus status;

  const ClientScheduleEntry({
    required this.client,
    required this.clientColor,
    required this.date,
    required this.dayCode,
    required this.timeStr,
    required this.sortMinutes,
    required this.session,
    required this.sessionTitle,
    required this.muscleSummary,
    required this.status,
  });
}

/// Widget Lịch tập Tuần hiện tại (chỉ hiển thị từ T2 -> CN của tuần này)
/// & Thông báo lịch tập phân màu theo từng học viên
class WeeklyClientCalendarCard extends StatefulWidget {
  final List<Client> clients;
  final FirestoreService firestore;
  final void Function(Client client, WorkoutSession? session) onTapScheduleEntry;

  const WeeklyClientCalendarCard({
    super.key,
    required this.clients,
    required this.firestore,
    required this.onTapScheduleEntry,
  });

  @override
  State<WeeklyClientCalendarCard> createState() => _WeeklyClientCalendarCardState();
}

class _WeeklyClientCalendarCardState extends State<WeeklyClientCalendarCard> {
  static const List<String> _dayCodes = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
  static final DateFormat _shortDateFmt = DateFormat('dd/MM');

  late int _selectedDayIndex; // 0 = T2 .. 6 = CN (trong phạm vi tuần hiện tại)
  String? _filteredClientId;
  bool _isExpanded = true;
  StreamSubscription<String>? _sessionsSub;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDayIndex = (now.weekday - 1).clamp(0, 6);
    _sessionsSub = widget.firestore.sessionsChangeStream.listen((_) {
      if (mounted) setState(() {});
    });
    _prefetchAllClientsForCalendar();
  }

  @override
  void didUpdateWidget(covariant WeeklyClientCalendarCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clients.length != widget.clients.length) {
      _prefetchAllClientsForCalendar();
    }
  }

  void _prefetchAllClientsForCalendar() {
    if (FirestoreService.isPrefetching) return;
    final activeClients = widget.clients.where((c) => !c.isFinished).toList();
    if (activeClients.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || FirestoreService.isPrefetching) return;
      widget.firestore.prefetchClients(
        activeClients,
        maxCount: activeClients.length.clamp(1, 16),
      );
    });
  }

  @override
  void dispose() {
    _sessionsSub?.cancel();
    super.dispose();
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static int _dayCodeOffset(String code) {
    final idx = _dayCodes.indexOf(code.trim().toUpperCase());
    return idx >= 0 ? idx : 0;
  }

  static String _dayFullName(String code) {
    switch (code) {
      case 'T2':
        return 'Thứ Hai';
      case 'T3':
        return 'Thứ Ba';
      case 'T4':
        return 'Thứ Tư';
      case 'T5':
        return 'Thứ Năm';
      case 'T6':
        return 'Thứ Sáu';
      case 'T7':
        return 'Thứ Bảy';
      case 'CN':
        return 'Chủ Nhật';
      default:
        return code;
    }
  }

  static String _extractMuscleSummary(WorkoutSession session) {
    final seen = <String>[];
    for (final ex in session.exercises) {
      final m = ex.primaryMuscle.trim();
      if (m.isNotEmpty && m != 'Khác' && !seen.contains(m)) {
        seen.add(m);
      }
      if (seen.length >= 3) break;
    }
    if (seen.isEmpty) {
      return '${session.exercises.length} bài tập';
    }
    return seen.join(' • ');
  }

  /// Tổng hợp lịch tập của toàn bộ học viên đang hoạt động cho 7 ngày của TUẦN HIỆN TẠI (T2 -> CN)
  Map<int, List<ClientScheduleEntry>> _buildCurrentWeekSchedule(
    List<DateTime> weekDates,
    Map<String, Color> colorMap,
  ) {
    final Map<int, List<ClientScheduleEntry>> byDay = {
      for (int i = 0; i < 7; i++) i: <ClientScheduleEntry>[],
    };

    final activeClients = widget.clients.where((c) => !c.isFinished).toList();
    final weekStart = weekDates.first;
    final weekEnd = weekDates.last;
    final Set<String> seenClientDayKeys = {};

    for (final client in activeClients) {
      if (_filteredClientId != null && client.id != _filteredClientId) {
        continue;
      }

      final color = colorMap[client.id] ?? ClientColorPalette.palette.first;
      final sessions = widget.firestore.getActiveProgramCachedSessions(
        client.id,
        'program_strength_phase3',
      );
      final pattern = SmartReminderService.analyzeHabitualPattern(sessions);
      final defaultTimeStr =
          '${pattern.hour.toString().padLeft(2, '0')}:${pattern.minute.toString().padLeft(2, '0')}';
      final defaultMinutes = pattern.hour * 60 + pattern.minute;

      if (sessions.isEmpty) {
        // Học viên mới chưa tạo buổi tập -> hiển thị lịch dự kiến theo khung giờ thói quen
        for (var d = 0; d < 7; d++) {
          final code = _dayCodes[d];
          if (pattern.habitualDays.contains(code) &&
              seenClientDayKeys.add('${client.id}_$d')) {
            byDay[d]!.add(
              ClientScheduleEntry(
                client: client,
                clientColor: color,
                date: weekDates[d],
                dayCode: code,
                timeStr: defaultTimeStr,
                sortMinutes: defaultMinutes,
                session: null,
                sessionTitle: 'Lịch tập dự kiến',
                muscleSummary: client.primaryGoal,
                status: SessionStatus.pending,
              ),
            );
          }
        }
        continue;
      }

      // Pass 1: Các buổi có ngày thực tế (startTime / endTime) nằm trong tuần hiện tại
      final Set<String> placedSessionIds = {};

      for (final s in sessions) {
        final actualDt = s.startTime ?? s.endTime;
        if (actualDt != null) {
          for (var d = 0; d < 7; d++) {
            if (_isSameDay(actualDt, weekDates[d])) {
              if (!seenClientDayKeys.add('${client.id}_$d')) {
                break;
              }
              final h = actualDt.hour;
              final m = actualDt.minute;
              final hasRealClock = !(h == 0 && m == 0);
              final tStr = hasRealClock
                  ? '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}'
                  : defaultTimeStr;
              final sMin = hasRealClock ? (h * 60 + m) : defaultMinutes;

              byDay[d]!.add(
                ClientScheduleEntry(
                  client: client,
                  clientColor: color,
                  date: weekDates[d],
                  dayCode: _dayCodes[d],
                  timeStr: tStr,
                  sortMinutes: sMin,
                  session: s,
                  sessionTitle: 'Buổi ${s.sessionNumber} • Tuần ${s.weekNumber}',
                  muscleSummary: _extractMuscleSummary(s),
                  status: s.status,
                ),
              );
              placedSessionIds.add(s.id);
              break;
            }
          }
        }
      }

      // Pass 2: Xác định tuần giáo án đang hoạt động (ưu tiên tuần có buổi pending sớm nhất, fallback tuần hiện tại)
      int targetWeek;
      final pending = sessions.where((s) => s.status == SessionStatus.pending).toList();
      if (pending.isNotEmpty) {
        pending.sort((a, b) => a.weekNumber.compareTo(b.weekNumber));
        targetWeek = pending.first.weekNumber;
      } else {
        targetWeek = WorkoutSessionHelper.calculateCurrentTrainingWeek(
          client,
          sessions,
        );
      }

      final weekSessions = sessions
          .where((s) => s.weekNumber == targetWeek && !placedSessionIds.contains(s.id))
          .toList();

      for (final s in weekSessions) {
        // Bỏ qua buổi đã hoàn thành nằm ngoài tuần dương lịch hiện tại
        final doneDt = s.endTime ?? s.startTime;
        if (s.status == SessionStatus.completed &&
            (doneDt == null ||
                doneDt.isBefore(weekStart) ||
                doneDt.isAfter(weekEnd.add(const Duration(days: 1))))) {
          continue;
        }

        final dIdx = _dayCodeOffset(s.dayOfWeek);
        if (!seenClientDayKeys.add('${client.id}_$dIdx')) {
          continue;
        }

        byDay[dIdx]!.add(
          ClientScheduleEntry(
            client: client,
            clientColor: color,
            date: weekDates[dIdx],
            dayCode: _dayCodes[dIdx],
            timeStr: defaultTimeStr,
            sortMinutes: defaultMinutes,
            session: s,
            sessionTitle: 'Buổi ${s.sessionNumber} • Tuần ${s.weekNumber}',
            muscleSummary: _extractMuscleSummary(s),
            status: s.status,
          ),
        );
      }
    }

    // Sắp xếp thuần túy theo giờ dự kiến tăng dần, sau đó theo tên học viên
    for (var d = 0; d < 7; d++) {
      byDay[d]!.sort((a, b) {
        final t = a.sortMinutes.compareTo(b.sortMinutes);
        if (t != 0) return t;
        return a.client.fullName.compareTo(b.client.fullName);
      });
    }

    return byDay;
  }

  void _openClientReminderModal(BuildContext context, ClientScheduleEntry entry) {
    final sessions = widget.firestore.getCachedClientSessions(
      entry.client.id,
      'program_strength_phase3',
    );
    final reminder = SmartReminderService.generateSmartReminder(
      client: entry.client,
      sessions: sessions,
    );
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SmartRemindersModal(
        client: entry.client,
        sessions: sessions,
        initialReminder: reminder,
        settings: SmartReminderSettings(clientId: entry.client.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeClients = widget.clients.where((c) => !c.isFinished).toList();
    if (activeClients.isEmpty) {
      return const SizedBox.shrink();
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayIdx = (today.weekday - 1).clamp(0, 6);
    final weekMonday = today.subtract(Duration(days: todayIdx));
    // Giới hạn chặt chẽ: chỉ hiển thị 7 ngày của TUẦN HIỆN TẠI (T2 -> CN)
    final weekDates = List<DateTime>.generate(
      7,
      (i) => weekMonday.add(Duration(days: i)),
    );

    final colorMap = ClientColorPalette.buildColorMap(widget.clients);
    final scheduleByDay = _buildCurrentWeekSchedule(weekDates, colorMap);

    final selectedEntries = scheduleByDay[_selectedDayIndex] ?? const [];
    final selectedDate = weekDates[_selectedDayIndex];
    final selectedCode = _dayCodes[_selectedDayIndex];
    final isViewingToday = _selectedDayIndex == todayIdx;

    // Thu thập các ca tập sắp tới từ ngày mai đến hết Chủ Nhật của tuần hiện tại
    final List<ClientScheduleEntry> upcomingRestOfWeek = [];
    for (int d = todayIdx + 1; d < 7; d++) {
      for (final item in (scheduleByDay[d] ?? const <ClientScheduleEntry>[])) {
        if (item.status != SessionStatus.completed) {
          upcomingRestOfWeek.add(item);
        }
      }
    }

    final int totalThisWeek = scheduleByDay.values.fold(
      0,
      (sum, list) => sum + list.length,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderCard, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.28),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. HEADER: TUẦN HIỆN TẠI (T2 -> CN)
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.accentPrimary.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.calendar_today_rounded,
                  size: 15,
                  color: AppColors.accentPrimary,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Flexible(
                          child: Text(
                            'LỊCH TẬP TUẦN NÀY',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              color: AppColors.textPrimary,
                              letterSpacing: 0.4,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: AppColors.bgInput,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.borderCard),
                          ),
                          child: Text(
                            '${_shortDateFmt.format(weekDates.first)} – ${_shortDateFmt.format(weekDates.last)}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => setState(() => _isExpanded = !_isExpanded),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: AppColors.accentPrimary.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$totalThisWeek lịch',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.accentPrimary,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        _isExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                        size: 15,
                        color: AppColors.accentPrimary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),

          // 2. THANH 7 NGÀY TRONG TUẦN HIỆN TẠI (CHỈ TỪ T2 -> CN)
          Row(
            children: List.generate(7, (idx) {
              final d = weekDates[idx];
              final isToday = idx == todayIdx;
              final isSelected = idx == _selectedDayIndex;
              final dayEntries = scheduleByDay[idx] ?? const [];

              // Thu thập danh sách màu riêng biệt của các học viên tập ngày này (tối đa 4 chấm)
              final List<Color> dotColors = [];
              for (final e in dayEntries) {
                if (!dotColors.contains(e.clientColor)) {
                  dotColors.add(e.clientColor);
                }
                if (dotColors.length >= 4) break;
              }

              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: idx < 6 ? 5 : 0),
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedDayIndex = idx;
                        _isExpanded = true;
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? (isToday
                                ? AppColors.accentPrimary
                                : AppColors.accentSecondary.withOpacity(0.18))
                            : AppColors.bgInput,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: isSelected
                              ? (isToday ? AppColors.accentPrimary : AppColors.accentSecondary)
                              : isToday
                                  ? AppColors.accentPrimary.withOpacity(0.55)
                                  : AppColors.borderCard,
                          width: isSelected || isToday ? 1.3 : 0.9,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _dayCodes[idx],
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: isSelected && isToday
                                  ? Colors.black
                                  : isToday
                                      ? AppColors.accentPrimary
                                      : isSelected
                                          ? AppColors.accentSecondary
                                          : AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${d.day}',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                              color: isSelected && isToday
                                  ? Colors.black
                                  : AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 5),
                          SizedBox(
                            height: 6,
                            child: dotColors.isEmpty
                                ? Center(
                                    child: Container(
                                      width: 3.5,
                                      height: 3.5,
                                      decoration: BoxDecoration(
                                        color: isSelected && isToday
                                            ? Colors.black.withOpacity(0.25)
                                            : AppColors.textMuted.withOpacity(0.25),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      for (var cIdx = 0; cIdx < dotColors.length; cIdx++)
                                        Container(
                                          width: 5.5,
                                          height: 5.5,
                                          margin: EdgeInsets.only(
                                            right: cIdx < dotColors.length - 1 ? 2.2 : 0,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isSelected && isToday
                                                ? Colors.black
                                                : dotColors[cIdx],
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                    ],
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),

          // 3. DẢI NHẬN DIỆN MÀU SẮC TỪNG HỌC VIÊN (CHẠM ĐỂ LỌC NHANH)
          if (activeClients.length > 1) ...[
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: activeClients.map((c) {
                  final cColor = colorMap[c.id] ?? ClientColorPalette.palette.first;
                  final isFiltered = _filteredClientId == c.id;
                  final shortName = _shortenClientName(c.fullName);
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _filteredClientId = isFiltered ? null : c.id;
                          _isExpanded = true;
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: isFiltered
                              ? cColor.withOpacity(0.22)
                              : AppColors.bgInput,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: isFiltered ? cColor : cColor.withOpacity(0.4),
                            width: isFiltered ? 1.2 : 0.85,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: cColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              shortName,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: isFiltered ? FontWeight.w800 : FontWeight.w600,
                                color: isFiltered ? cColor : AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],

          // 4. DANH SÁCH THÔNG BÁO LỊCH TẬP HỌC VIÊN TRONG NGÀY ĐANG CHỌN
          if (_isExpanded) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Divider(color: AppColors.borderCard, height: 1),
            ),
            Row(
              children: [
                Icon(
                  Icons.notifications_active_rounded,
                  size: 14,
                  color: isViewingToday ? AppColors.accentPrimary : AppColors.accentSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    isViewingToday
                        ? 'THÔNG BÁO LỊCH TẬP HÔM NAY ($selectedCode, ${_shortDateFmt.format(selectedDate)})'
                        : 'LỊCH TẬP ${_dayFullName(selectedCode).toUpperCase()} (${_shortDateFmt.format(selectedDate)})',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      color: isViewingToday ? AppColors.accentPrimary : AppColors.accentSecondary,
                      letterSpacing: 0.3,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (!isViewingToday)
                  InkWell(
                    onTap: () => setState(() => _selectedDayIndex = todayIdx),
                    borderRadius: BorderRadius.circular(6),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      child: Text(
                        'Về hôm nay',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.accentPrimary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),

            if (selectedEntries.isEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: AppColors.bgInput,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.borderCard),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.event_available_rounded,
                      size: 16,
                      color: AppColors.textMuted.withOpacity(0.7),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isViewingToday
                            ? 'Hôm nay không có lịch tập nào cần đứng lớp.'
                            : 'Chưa có lịch tập học viên vào ${_dayFullName(selectedCode)}.',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (isViewingToday && upcomingRestOfWeek.isNotEmpty) ...[
                const SizedBox(height: 9),
                const Text(
                  'SẮP TỚI TRONG TUẦN NÀY:',
                  style: TextStyle(
                    fontSize: 9.8,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMuted,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 6),
                ...upcomingRestOfWeek.take(3).map(
                      (entry) => _buildScheduleNotificationRow(
                        context,
                        entry,
                        showDayPrefix: true,
                      ),
                    ),
              ],
            ] else ...[
              ...selectedEntries.map(
                (entry) => _buildScheduleNotificationRow(
                  context,
                  entry,
                  showDayPrefix: false,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildScheduleNotificationRow(
    BuildContext context,
    ClientScheduleEntry entry, {
    required bool showDayPrefix,
  }) {
    final Color cColor = entry.clientColor;
    final String timeLabel = showDayPrefix
        ? '${entry.dayCode} • ${entry.timeStr}'
        : entry.timeStr;
    final String subtitleLabel = entry.session != null
        ? 'Buổi ${entry.session!.sessionNumber} • Tuần ${entry.session!.weekNumber}'
        : 'Lịch tập dự kiến • Giờ quen ${entry.timeStr}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: AppColors.bgInput,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => widget.onTapScheduleEntry(entry.client, entry.session),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: cColor.withOpacity(0.32),
                width: 0.95,
              ),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Thanh màu nhận diện riêng biệt của học viên
                  Container(
                    width: 4.5,
                    color: cColor,
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: Row(
                        children: [
                          // Avatar mini mang màu của học viên
                          Container(
                            width: 30,
                            height: 30,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: cColor.withOpacity(0.18),
                              shape: BoxShape.circle,
                              border: Border.all(color: cColor.withOpacity(0.55), width: 1),
                            ),
                            child: Text(
                              entry.client.fullName.isNotEmpty
                                  ? entry.client.fullName[0].toUpperCase()
                                  : '?',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: cColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        entry.client.fullName,
                                        style: const TextStyle(
                                          fontSize: 12.8,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.textPrimary,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: cColor.withOpacity(0.15),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        timeLabel,
                                        style: TextStyle(
                                          fontSize: 9.8,
                                          fontWeight: FontWeight.w900,
                                          color: cColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2.5),
                                Text(
                                  subtitleLabel,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textMuted,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 4),
                          // Nút gửi thông báo nhắc lịch tập nhanh (Zalo / SMS)
                          IconButton(
                            icon: Icon(
                              Icons.send_rounded,
                              size: 15,
                              color: cColor,
                            ),
                            tooltip: 'Nhắc lịch tập học viên',
                            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _openClientReminderModal(context, entry),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _shortenClientName(String fullName) {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.length <= 2) return fullName.trim();
    return '${parts[parts.length - 2]} ${parts.last}';
  }
}
