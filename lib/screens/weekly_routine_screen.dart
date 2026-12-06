import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/app_colors.dart';
import '../models/client.dart';
import '../models/biometrics.dart';
import '../models/workout_session.dart';
import '../models/workout_exercise.dart';
import '../models/workout_set.dart';
import '../models/exercise.dart';
import '../models/program_template.dart';
import '../core/utils/exercise_weight_advisor.dart';
import '../core/utils/fitness_calculators.dart';
import '../core/utils/workout_recommendation_engine.dart';
import '../core/utils/workout_session_helper.dart';
import '../services/firestore_service.dart';
import 'active_workout_screen.dart';
import 'progress_analytics_screen.dart';
import 'exercise_library_screen.dart';
import '../widgets/active_workout_spotlight_card.dart';
import '../widgets/collapsible_completed_session_card.dart';
import '../widgets/exercise_picker_modal.dart';
import '../widgets/excel_upload_progress_modal.dart';
import '../core/utils/file_picker_helper.dart';
import '../services/excel_export_import_service.dart';
import '../services/sync_service.dart';
import '../widgets/about_app_modal.dart';

class WeeklyRoutineScreen extends StatefulWidget {
  final Client client;
  final String programId;
  final int? initialWeek;
  final bool readOnly;
  final List<WorkoutSession>? overrideSessions;
  final VoidCallback? onShareProfile;

  const WeeklyRoutineScreen({
    super.key,
    required this.client,
    this.programId = 'program_strength_phase3',
    this.initialWeek,
    this.readOnly = false,
    this.overrideSessions,
    this.onShareProfile,
  });

  @override
  State<WeeklyRoutineScreen> createState() => _WeeklyRoutineScreenState();
}

class _WeeklyRoutineScreenState extends State<WeeklyRoutineScreen> {
  late Client _currentClient;
  int _selectedWeek = 1;
  int _totalWeeks = 8;
  String _currentPhaseTitle = 'Phase 3: Hypertrophy & Strength';
  bool _forceEmptyState = false; // Phục vụ thử nghiệm trạng thái học viên mới
  bool _hasAutoHealedPastSessions = false;
  bool _hasAutoSelectedInitialWeek = false;
  final Set<String> _expandedCompletedSessionIds = {};
  final ScrollController _weekScrollController = ScrollController();

  Stream<List<WorkoutSession>>? _sessionsStream;
  String? _currentClientId;
  String? _currentProgramId;

  static final DateFormat _dayMonthFormat = DateFormat('dd/MM');
  static final DateFormat _fullDateFormat = DateFormat('dd/MM/yyyy');
  static final DateFormat _dateTimeFormat = DateFormat('HH:mm • dd/MM/yyyy');

  @override
  void initState() {
    super.initState();
    _currentClient = widget.client;
  }

  @override
  void didUpdateWidget(WeeklyRoutineScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client.id != widget.client.id ||
        oldWidget.programId != widget.programId ||
        oldWidget.overrideSessions != widget.overrideSessions ||
        oldWidget.readOnly != widget.readOnly) {
      _currentClient = widget.client;
      _hasAutoSelectedInitialWeek = false;
      _hasAutoHealedPastSessions = false;
      _expandedCompletedSessionIds.clear();
      _selectedWeek = widget.initialWeek ?? 1;
      _currentClientId = widget.client.id;
      _currentProgramId = widget.programId;
      _sessionsStream = widget.overrideSessions != null
          ? Stream.value(widget.overrideSessions!)
          : Provider.of<FirestoreService>(context, listen: false)
              .getSessionsStream(widget.client.id, widget.programId);
    } else if (oldWidget.client != widget.client) {
      _currentClient = widget.client;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sessionsStream == null ||
        _currentClientId != widget.client.id ||
        _currentProgramId != widget.programId) {
      _currentClientId = widget.client.id;
      _currentProgramId = widget.programId;
      _sessionsStream = widget.overrideSessions != null
          ? Stream.value(widget.overrideSessions!)
          : Provider.of<FirestoreService>(context, listen: false)
              .getSessionsStream(widget.client.id, widget.programId);
    }
  }

  @override
  void dispose() {
    _weekScrollController.dispose();
    super.dispose();
  }

  // ==========================================
  // HELPER: TÍNH TOÁN NGÀY THÁNG NĂM & CHU KỲ TUẦN
  // ==========================================
  DateTime _getWeekStartDate(int week) {
    return WorkoutSessionHelper.getWeekStartDate(_currentClient, week);
  }

  DateTime _getWeekEndDate(int week) {
    return _getWeekStartDate(week).add(const Duration(days: 6));
  }

  String _getDayFullLabel(String dayOfWeek) {
    switch (dayOfWeek) {
      case 'T2': return 'Thứ Hai';
      case 'T3': return 'Thứ Ba';
      case 'T4': return 'Thứ Tư';
      case 'T5': return 'Thứ Năm';
      case 'T6': return 'Thứ Sáu';
      case 'T7': return 'Thứ Bảy';
      case 'CN': return 'Chủ Nhật';
      default: return dayOfWeek;
    }
  }

  DateTime _getScheduledDate(int week, String dayOfWeek) {
    return WorkoutSessionHelper.getScheduledDate(_currentClient, week, dayOfWeek);
  }

  String _formatSessionDateTime(WorkoutSession session) {
    final scheduled = _getScheduledDate(session.weekNumber, session.dayOfWeek);
    final isPast = WorkoutSessionHelper.isStrictlyBeforeToday(session.startTime ?? scheduled);
    final isEffectiveCompleted = session.status == SessionStatus.completed || (isPast && session.exercises.isNotEmpty);

    if (isEffectiveCompleted) {
      if (session.endTime != null) {
        final timeStr = _dateTimeFormat.format(session.endTime!);
        if (session.startTime != null) {
          final mins = session.endTime!.difference(session.startTime!).inMinutes;
          final durStr = mins > 0 ? '$mins phút' : '45 phút';
          return 'Đã tập: $timeStr ($durStr)';
        }
        return 'Đã tập: $timeStr';
      }
      final dateToShow = session.startTime ?? scheduled;
      return 'Đã hoàn thành • ${_fullDateFormat.format(dateToShow)}';
    } else if (session.status == SessionStatus.inProgress) {
      final start = session.startTime ?? DateTime.now();
      return 'Đang tập • Bắt đầu: ${_dateTimeFormat.format(start)}';
    } else {
      // Pending
      return 'Lịch tập: ${_getDayFullLabel(session.dayOfWeek)}, ${_fullDateFormat.format(scheduled)}';
    }
  }

  Color _getMuscleColor(String muscle) {
    switch (muscle) {
      case 'Chân':
        return AppColors.accentSecondary;
      case 'Ngực':
        return AppColors.accentPrimary;
      case 'Lưng':
        return const Color(0xFF00B0FF);
      case 'Vai':
        return const Color(0xFFFF9100);
      case 'Tay':
        return const Color(0xFFE040FB);
      case 'Bụng':
        return AppColors.statusSuccess;
      default:
        return AppColors.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_currentClient.fullName} - GIÁO ÁN TẬP',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '$_currentPhaseTitle ($_totalWeeks Tuần)',
              style: const TextStyle(fontSize: 11, color: AppColors.accentPrimary),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          if (!widget.readOnly)
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: SyncStatusBadge(
                compact: true,
                onManualSync: () {
                  final firestore = Provider.of<FirestoreService>(context, listen: false);
                  firestore.refreshProgramSessions(widget.client.id, widget.programId);
                },
              ),
            ),
          IconButton(
            icon: const Icon(Icons.menu_book_rounded, color: AppColors.accentSecondary),
            tooltip: 'Thư viện bài tập tham khảo',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ExerciseLibraryScreen(filterClient: _currentClient),
                ),
              );
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: AppColors.textMuted),
            color: AppColors.bgCard,
            constraints: const BoxConstraints(minWidth: 240, maxWidth: 320),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: AppColors.borderCard),
            ),
            onSelected: (val) {
              if (val == 'share_profile') {
                widget.onShareProfile?.call();
              } else if (val == 'exercise_library') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ExerciseLibraryScreen(filterClient: _currentClient),
                  ),
                );
              } else if (val == 'edit_client' && !widget.readOnly) {
                _showEditClientDialog(context);
              } else if (val == 'export_excel') {
                _handleExportExcel(context);
              } else if (val == 'import_excel' && !widget.readOnly) {
                _handleImportExcel(context);
              } else if (val == 'sample_template' && !widget.readOnly) {
                _handleDownloadSampleTemplate(context);
              } else if (val == 'sync_sessions' && !widget.readOnly) {
                final firestore = Provider.of<FirestoreService>(context, listen: false);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Đang làm mới & đồng bộ giáo án từ Cloud...'),
                    duration: Duration(milliseconds: 800),
                    backgroundColor: AppColors.bgCard,
                  ),
                );
                firestore.refreshProgramSessions(widget.client.id, widget.programId).then((_) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('✓ Đã đồng bộ giáo án mới nhất thành công!'),
                        duration: Duration(seconds: 2),
                        backgroundColor: AppColors.bgCard,
                      ),
                    );
                  }
                });
              } else if (val == 'progress_1rm') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ProgressAnalyticsScreen(
                      client: _currentClient,
                      readOnly: widget.readOnly,
                      overrideSessions: widget.overrideSessions,
                    ),
                  ),
                );
              } else if (val == 'template' && !widget.readOnly) {
                _showTemplatePicker(context);
              } else if (val == 'reset_empty' && !widget.readOnly) {
                setState(() => _forceEmptyState = !_forceEmptyState);
              } else if (val == 'about_app') {
                AboutAppModal.show(context);
              } else if (val == 'delete_client' && !widget.readOnly) {
                _confirmDeleteCurrentClient(context);
              }
            },
            itemBuilder: (ctx) => [
              if (!widget.readOnly && widget.onShareProfile != null) ...[
                const PopupMenuItem(
                  value: 'share_profile',
                  child: Row(
                    children: [
                      Icon(Icons.share_rounded, color: AppColors.accentPrimary, size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Chia sẻ hồ sơ (Chỉ xem)',
                          style: TextStyle(color: AppColors.accentPrimary, fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
              ],
              if (!widget.readOnly) ...[
                const PopupMenuItem(
                  value: 'sync_sessions',
                  child: Row(
                    children: [
                      Icon(Icons.sync_rounded, color: AppColors.accentPrimary, size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Làm mới & Đồng bộ giáo án',
                          style: TextStyle(color: AppColors.textPrimary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
              ],
              const PopupMenuItem(
                value: 'exercise_library',
                child: Row(
                  children: [
                    Icon(Icons.menu_book_rounded, color: AppColors.accentSecondary, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Thư viện bài tập tham khảo',
                        style: TextStyle(color: AppColors.textPrimary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              if (!widget.readOnly) ...[
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'edit_client',
                  child: Row(
                    children: [
                      Icon(Icons.edit_note, color: AppColors.accentPrimary, size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Chỉnh sửa thông tin học viên',
                          style: TextStyle(color: AppColors.textPrimary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'export_excel',
                  child: Row(
                    children: [
                      Icon(Icons.file_download_outlined, color: Color(0xFF10B981), size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Xuất giáo án Excel (.xlsx)',
                          style: TextStyle(color: AppColors.textPrimary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'import_excel',
                  child: Row(
                    children: [
                      Icon(Icons.file_upload_outlined, color: AppColors.accentPrimary, size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Nhập giáo án từ Excel',
                          style: TextStyle(color: AppColors.textPrimary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'sample_template',
                  child: Row(
                    children: [
                      Icon(Icons.download_for_offline_outlined, color: AppColors.accentSecondary, size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Tải template mẫu (.xlsx)',
                          style: TextStyle(color: AppColors.textPrimary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'progress_1rm',
                child: Row(
                  children: [
                    Icon(Icons.bar_chart_rounded, color: AppColors.accentPrimary, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Tiến độ & Phát triển cơ bắp',
                        style: TextStyle(color: AppColors.textPrimary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              if (!widget.readOnly) ...[
                const PopupMenuItem(
                  value: 'template',
                  child: Row(
                    children: [
                      Icon(Icons.assignment_outlined, color: AppColors.accentPrimary, size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Chọn giáo án mẫu',
                          style: TextStyle(color: AppColors.textPrimary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'reset_empty',
                  child: Row(
                    children: [
                      const Icon(Icons.refresh, color: AppColors.accentSecondary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _forceEmptyState ? 'Tải lại giáo án' : 'Xem Empty State (Mới)',
                          style: const TextStyle(color: AppColors.textPrimary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'about_app',
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded, color: AppColors.accentSecondary, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Giới thiệu ứng dụng (About)',
                        style: TextStyle(color: AppColors.textPrimary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              if (!widget.readOnly) ...[
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'delete_client',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline, color: AppColors.statusWarning, size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Xoá học viên này',
                          style: TextStyle(
                            color: AppColors.statusWarning,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          const OfflineBannerWidget(),
          Expanded(
            child: StreamBuilder<List<WorkoutSession>>(
        stream: _sessionsStream,
        builder: (context, snapshot) {
          final allSessions = snapshot.data ?? [];
          final inProgressSession = WorkoutSessionHelper.findActiveSession(allSessions);
          final maxWeek = allSessions.fold<int>(_totalWeeks, (maxW, s) => s.weekNumber > maxW ? s.weekNumber : maxW);
          final activeWeekNum = inProgressSession?.weekNumber ?? 1;
          final effectiveTotalWeeks = [
            _totalWeeks,
            maxWeek,
            activeWeekNum,
            widget.initialWeek ?? 1,
          ].reduce((a, b) => a > b ? a : b);

          if (allSessions.isNotEmpty && !_hasAutoSelectedInitialWeek) {
            _hasAutoSelectedInitialWeek = true;
            final targetWeek = (widget.initialWeek ??
                    WorkoutSessionHelper.calculateCurrentTrainingWeek(
                      _currentClient,
                      allSessions,
                    ))
                .clamp(1, effectiveTotalWeeks);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              setState(() {
                if (targetWeek > _totalWeeks) {
                  _totalWeeks = targetWeek;
                }
                _selectedWeek = targetWeek;
              });
              if (_weekScrollController.hasClients && targetWeek > 1) {
                final offset = ((targetWeek - 1) * 86.0).clamp(
                  0.0,
                  _weekScrollController.position.maxScrollExtent,
                );
                _weekScrollController.animateTo(
                  offset,
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                );
              }
            });
          }

          // 1. Trạng thái học viên mới (Empty State): Khi chưa có buổi tập nào hoặc kích hoạt thử nghiệm
          if (_forceEmptyState || allSessions.isEmpty) {
            return Column(
              children: [
                if (_currentClient.isFinished) _buildFinishedBanner(context),
                Expanded(child: _buildEmptyState(context)),
              ],
            );
          }

          // Tự động kiểm tra & đồng bộ các buổi tập quá khứ có bài tập sang completed trên Firestore nếu trước đó ở trạng thái pending
          if (!widget.readOnly && !_hasAutoHealedPastSessions && allSessions.isNotEmpty) {
            final pastPendingSessions = allSessions.where((s) {
              final sched = _getScheduledDate(s.weekNumber, s.dayOfWeek);
              final isPast = WorkoutSessionHelper.isStrictlyBeforeToday(s.startTime ?? sched);
              return isPast && s.status == SessionStatus.pending && s.exercises.isNotEmpty;
            }).toList();

            if (pastPendingSessions.isNotEmpty) {
              _hasAutoHealedPastSessions = true;
              WidgetsBinding.instance.addPostFrameCallback((_) async {
                final firestore = Provider.of<FirestoreService>(context, listen: false);
                final updatedList = <WorkoutSession>[];
                for (final s in pastPendingSessions) {
                  final sched = _getScheduledDate(s.weekNumber, s.dayOfWeek);
                  final updatedSets = s.exercises.map((ex) {
                    return WorkoutExercise(
                      exerciseId: ex.exerciseId,
                      exerciseName: ex.exerciseName,
                      primaryMuscle: ex.primaryMuscle,
                      supersetGroup: ex.supersetGroup,
                      orderIndex: ex.orderIndex,
                      sets: ex.sets.map((st) => st.copyWith(isCompleted: true)).toList(),
                    );
                  }).toList();
                  final updated = s.copyWith(
                    status: SessionStatus.completed,
                    startTime: s.startTime ?? sched,
                    endTime: s.endTime ?? sched.add(const Duration(minutes: 45)),
                    exercises: updatedSets,
                  );
                  updated.recalculateVolume();
                  updatedList.add(updated);
                }
                await firestore.saveBatchSessions(widget.client.id, widget.programId, updatedList);
              });
            }
          }

          // Lọc danh sách buổi tập theo tuần hiện tại: ghim buổi Đang tập lên đầu, sau đó theo sessionNumber
          final currentWeekSessions = allSessions.where((s) => s.weekNumber == _selectedWeek).toList()
            ..sort((a, b) {
              final aLive = a.status == SessionStatus.inProgress ? 0 : 1;
              final bLive = b.status == SessionStatus.inProgress ? 0 : 1;
              if (aLive != bLive) return aLive.compareTo(bLive);
              return a.sessionNumber.compareTo(b.sessionNumber);
            });

          final completedSessionsCount = currentWeekSessions.where((s) {
            final sched = _getScheduledDate(s.weekNumber, s.dayOfWeek);
            final isPast = WorkoutSessionHelper.isStrictlyBeforeToday(s.startTime ?? sched);
            return s.status == SessionStatus.completed || (isPast && s.exercises.isNotEmpty);
          }).length;

          final bool isSelectedWeekPast = widget.readOnly ||
              WorkoutSessionHelper.isPastWeek(
                _currentClient,
                _selectedWeek,
              );
          final bool canCloneSelectedWeek = !widget.readOnly &&
              WorkoutSessionHelper.canCloneFromPreviousWeek(
                client: _currentClient,
                selectedWeek: _selectedWeek,
                allSessions: allSessions,
              );

          return Column(
            children: [
              // Banner chúc mừng nếu học viên đã hoàn thành (Finished)
              if (_currentClient.isFinished) _buildFinishedBanner(context),

              // Thanh chọn tuần ngang (Tuần 1 -> Tuần 8 kèm ngày bắt đầu tuần)
              _buildWeekSelector(
                effectiveTotalWeeks,
                allSessions,
                activeWeek: inProgressSession?.weekNumber,
              ),

              // Chỉ hiện Spotlight Banner khi buổi đang tập nằm ở tuần khác tuần đang xem (tránh trùng lặp)
              if (!widget.readOnly &&
                  inProgressSession != null &&
                  inProgressSession.weekNumber != _selectedWeek)
                ActiveWorkoutSpotlightCard(
                  session: inProgressSession,
                  isDifferentWeek: true,
                  onJumpToWeek: () => setState(() => _selectedWeek = inProgressSession.weekNumber),
                  onResume: () => _openWorkoutScreen(context, inProgressSession),
                ),

              // Banner tổng quan tuần: Ngày tháng năm & Tiến độ 1/3, 2/3, 3/3 buổi
              _buildWeeklySummaryBanner(
                context,
                currentWeekSessions.length,
                completedCount: completedSessionsCount,
                isPastWeek: isSelectedWeekPast,
              ),

              // Banner Nhân bản bài tập từ tuần trước: ẩn nếu tuần đã qua hoặc đã hoàn thành hết
              if (canCloneSelectedWeek)
                _buildCloneBanner(context, allSessions),

              // Danh sách các thẻ Buổi 1, 2, 3 + Nút Thêm buổi tập (ẩn với tuần đã qua)
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.accentPrimary,
                  backgroundColor: AppColors.bgCard,
                  onRefresh: () async {
                    if (widget.readOnly) return;
                    final firestore = Provider.of<FirestoreService>(context, listen: false);
                    await firestore.refreshProgramSessions(widget.client.id, widget.programId);
                  },
                  child: currentWeekSessions.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            SizedBox(
                              height: 380,
                              child: _buildWeekEmptySessions(
                                context,
                                allSessions,
                                isPastWeek: isSelectedWeekPast,
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          itemCount: isSelectedWeekPast
                              ? currentWeekSessions.length
                              : currentWeekSessions.length + 1, // +1 cho thẻ thêm buổi
                          itemBuilder: (context, index) {
                            if (index < currentWeekSessions.length) {
                              final session = currentWeekSessions[index];
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 14.0),
                                child: _buildSessionCard(
                                  context,
                                  session,
                                  allSessions,
                                  isReadOnlyWeek: isSelectedWeekPast,
                                ),
                              );
                            } else {
                              // Nút / Thẻ Thêm Buổi tiếp theo để đủ 3 buổi/tuần
                              final nextSessionNumber = currentWeekSessions.length + 1;
                              return _buildAddSessionCard(context, nextSessionNumber, allSessions);
                            }
                          },
                        ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  ],
),
    );
  }

  // ==========================================
  // 1. EMPTY STATE - TRẠNG THÁI HỌC VIÊN MỚI
  // ==========================================
  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Icon Badge with Neon Volt Glow
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: AppColors.accentPrimary.withOpacity(0.12),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.accentPrimary.withOpacity(0.5), width: 2),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.accentPrimary.withOpacity(0.15),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Icon(
                Icons.fitness_center,
                size: 48,
                color: AppColors.accentPrimary,
              ),
            ),
            const SizedBox(height: 20),

            const Text(
              'HỌC VIÊN CHƯA CÓ GIÁO ÁN CỐ ĐỊNH',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: AppColors.textPrimary,
                letterSpacing: 0.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              widget.readOnly
                  ? 'Hồ sơ được chia sẻ hiện chưa có buổi tập nào.'
                  : 'Bắt đầu buổi tập đầu tiên hoặc nạp giáo án có sẵn',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textMuted,
              ),
              textAlign: TextAlign.center,
            ),
            if (!widget.readOnly) ...[
              const SizedBox(height: 24),

            // Lựa chọn 1: [ 🚀 Bắt đầu Buổi tập Ngay ]
            _buildActionChoiceCard(
              icon: Icons.play_arrow,
              title: '🚀 BẮT ĐẦU BUỔI TẬP NGAY',
              subtitle: 'Mở buổi tập và tự do thêm bài trực tiếp tại sàn',
              accentColor: AppColors.accentPrimary,
              btnText: 'VÀO TẬP NGAY (BUỔI 1)',
              isPrimary: true,
              onTap: () => _startInstantWorkout(context),
            ),

            const SizedBox(height: 14),

            // Lựa chọn 2: [ 📋 Chọn từ Giáo án Mẫu (Templates) ]
            _buildActionChoiceCard(
              icon: Icons.list_alt,
              title: '📋 CHỌN GIÁO ÁN MẪU',
              subtitle: 'Áp dụng khung giáo án chuẩn hoá 1 - 12 tháng',
              accentColor: AppColors.accentSecondary,
              btnText: 'CHỌN GIÁO ÁN MẪU',
              isPrimary: false,
              onTap: () => _showTemplatePicker(context),
            ),

            const SizedBox(height: 14),

            // Lựa chọn 3: [ 📊 Nhập từ file Excel (Import Data) ]
            _buildActionChoiceCard(
              icon: Icons.table_chart_outlined,
              title: '📊 NHẬP TỪ FILE EXCEL',
              subtitle: 'Tự động đồng bộ số tuần, buổi tập và mức tạ',
              accentColor: const Color(0xFF10B981),
              btnText: 'CHỌN FILE EXCEL (.XLSX)',
              isPrimary: false,
              onTap: () => _handleImportExcel(context),
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.accentSecondary,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                minimumSize: Size.zero,
              ),
              icon: const Icon(Icons.download_for_offline_outlined, size: 15, color: AppColors.accentSecondary),
              label: const Text(
                'Tải file mẫu Excel (.xlsx)',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.accentSecondary,
                  decoration: TextDecoration.underline,
                ),
              ),
              onPressed: () => _handleDownloadSampleTemplate(context),
            ),
            const SizedBox(height: 16),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.statusWarning,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              icon: const Icon(Icons.delete_outline, color: AppColors.statusWarning, size: 18),
              label: const Text(
                'Xoá học viên này',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: AppColors.statusWarning,
                ),
              ),
              onPressed: () => _confirmDeleteCurrentClient(context),
            ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildActionChoiceCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color accentColor,
    required String btnText,
    required bool isPrimary,
    required VoidCallback onTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPrimary ? accentColor.withOpacity(0.6) : AppColors.borderCard,
          width: isPrimary ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: accentColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: isPrimary ? accentColor : AppColors.textPrimary,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted, height: 1.35),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: isPrimary ? accentColor : AppColors.bgInput,
                foregroundColor: isPrimary ? Colors.black : AppColors.textPrimary,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: isPrimary ? BorderSide.none : const BorderSide(color: AppColors.borderCard),
                ),
              ),
              icon: Icon(
                icon,
                size: 18,
                color: isPrimary ? Colors.black : AppColors.textPrimary,
              ),
              label: Text(
                btnText,
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 0.5),
              ),
              onPressed: onTap,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 2. WEEK SELECTOR KÈM NGÀY BẮT ĐẦU TUẦN & NÚT THÊM TUẦN (+)
  // ==========================================
  Widget _buildWeekSelector(
    int effectiveTotalWeeks,
    List<WorkoutSession> allSessions, {
    int? activeWeek,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      color: AppColors.bgCard,
      child: SizedBox(
        height: 54,
        child: ListView.separated(
          controller: _weekScrollController,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          scrollDirection: Axis.horizontal,
          itemCount: widget.readOnly
              ? effectiveTotalWeeks
              : effectiveTotalWeeks + 2, // +1 cho nút (+), +2 cho nút Hoàn thành / Tập tiếp
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            // Nút dấu cộng (+) Thêm tuần mới sau tuần cuối cùng
            if (index == effectiveTotalWeeks) {
              return Tooltip(
                message: 'Thêm tuần mới vào giáo án',
                child: InkWell(
                  onTap: () => _addNewWeek(effectiveTotalWeeks),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 44,
                    decoration: BoxDecoration(
                      color: AppColors.bgInput,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.accentPrimary.withOpacity(0.6),
                        width: 1.2,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.add,
                      color: AppColors.accentPrimary,
                      size: 22,
                    ),
                  ),
                ),
              );
            }

            // Nút Icon Finished (Hoàn thành khoá tập / Tập tiếp) không cần text, đồng bộ kích thước với nút (+)
            if (index == effectiveTotalWeeks + 1) {
              final isFinished = _currentClient.isFinished;
              final iconColor = isFinished ? AppColors.accentPrimary : const Color(0xFF10B981);
              return Tooltip(
                message: isFinished
                    ? 'Bắt đầu chu kỳ tập luyện mới (Tập tiếp)'
                    : 'Hoàn thành quá trình tập (Finished)',
                child: InkWell(
                  onTap: () => isFinished
                      ? _showContinueTrainingDialog(context)
                      : _showFinishProgramDialog(context),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 44,
                    decoration: BoxDecoration(
                      color: isFinished
                          ? AppColors.accentPrimary.withOpacity(0.15)
                          : const Color(0xFF10B981).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: iconColor.withOpacity(0.7),
                        width: 1.2,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      isFinished ? Icons.replay_rounded : Icons.task_alt_rounded,
                      color: iconColor,
                      size: 22,
                    ),
                  ),
                ),
              );
            }

            final weekNum = index + 1;
            final isSelected = _selectedWeek == weekNum;
            final isActiveWeek = activeWeek == weekNum;
            final isPast = widget.readOnly || WorkoutSessionHelper.isPastWeek(_currentClient, weekNum);
            final weekStart = _getWeekStartDate(weekNum);
            final dateStr = _dayMonthFormat.format(weekStart);

            return Tooltip(
              message: isPast
                  ? 'Tuần $weekNum đã qua (Chỉ xem)'
                  : 'Bấm để xem • Nhấn giữ để xoá Tuần $weekNum',
              child: InkWell(
                onTap: () => setState(() => _selectedWeek = weekNum),
                onLongPress: isPast
                    ? null
                    : () => _confirmDeleteWeek(context, weekNum, allSessions, effectiveTotalWeeks),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.accentPrimary : AppColors.bgInput,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.accentPrimary
                          : (isActiveWeek
                              ? AppColors.accentPrimary.withOpacity(0.7)
                              : AppColors.borderCard),
                      width: isActiveWeek && !isSelected ? 1.3 : 1.0,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isActiveWeek) ...[
                            AnimatedLivePulseDot(
                              size: 6,
                              color: isSelected ? Colors.black : AppColors.accentPrimary,
                            ),
                            const SizedBox(width: 4),
                          ] else if (isPast) ...[
                            Icon(
                              Icons.lock_outline_rounded,
                              size: 10,
                              color: isSelected
                                  ? Colors.black.withOpacity(0.75)
                                  : AppColors.textMuted,
                            ),
                            const SizedBox(width: 3),
                          ],
                          Text(
                            'Tuần $weekNum',
                            style: TextStyle(
                              color: isSelected ? Colors.black : AppColors.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        dateStr,
                        style: TextStyle(
                          color: isSelected ? Colors.black.withOpacity(0.7) : AppColors.textMuted,
                          fontSize: 10,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _addNewWeek(int currentTotal) {
    HapticFeedback.mediumImpact();
    final newWeek = currentTotal + 1;
    setState(() {
      _totalWeeks = newWeek;
      _selectedWeek = newWeek;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_weekScrollController.hasClients) {
        _weekScrollController.animateTo(
          _weekScrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.bgCard,
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: AppColors.accentPrimary),
            const SizedBox(width: 8),
            Text(
              'Đã thêm Tuần $newWeek vào giáo án!',
              style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // ==========================================
  // NHẤN GIỮ ĐỂ XOÁ TUẦN TẬP LUYỆN
  // ==========================================
  void _confirmDeleteWeek(
    BuildContext context,
    int weekNum,
    List<WorkoutSession> allSessions,
    int effectiveTotalWeeks,
  ) {
    HapticFeedback.heavyImpact();

    // Kiểm tra trường hợp giáo án chỉ còn duy nhất 1 tuần và chưa có buổi nào
    final weekSessions = allSessions.where((s) => s.weekNumber == weekNum).toList();
    final hasSessions = weekSessions.isNotEmpty;
    final totalSets = weekSessions.fold(0, (acc, s) => acc + s.exercises.fold(0, (a, e) => a + e.sets.length));

    if (effectiveTotalWeeks <= 1 && !hasSessions) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.bgCard,
          content: Text(
            'Giáo án cần duy trì tối thiểu ít nhất 1 tuần tập luyện.',
            style: TextStyle(color: AppColors.statusWarning, fontWeight: FontWeight.bold),
          ),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.borderCard, width: 1.2),
        ),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppColors.statusWarning, size: 26),
            const SizedBox(width: 8),
            Text(
              'XÁC NHẬN XOÁ TUẦN $weekNum',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RichText(
              text: TextSpan(
                style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4),
                children: [
                  const TextSpan(text: 'Bạn có chắc chắn muốn xoá '),
                  TextSpan(
                    text: 'Tuần $weekNum',
                    style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentPrimary),
                  ),
                  const TextSpan(text: ' khỏi giáo án tập luyện?'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.bgInput,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.statusWarning.withOpacity(0.35)),
              ),
              child: Text(
                hasSessions
                    ? 'Tuần này hiện có ${weekSessions.length} buổi tập ($totalSets hiệp tập). Toàn bộ dữ liệu bài tập trong tuần sẽ bị xoá vĩnh viễn. Các tuần tiếp theo sẽ tự động được dồn lên kế tiếp.'
                    : 'Tuần $weekNum chưa có buổi tập nào. Tuần sẽ được gỡ khỏi giáo án và các tuần phía sau sẽ tự động dồn lên.',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.35),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('HỦY', style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.statusWarning,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: Text('XOÁ TUẦN $weekNum', style: const TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () async {
              Navigator.pop(ctx);
              await _deleteWeek(weekNum, allSessions, effectiveTotalWeeks);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _deleteWeek(
    int weekNum,
    List<WorkoutSession> allSessions,
    int effectiveTotalWeeks,
  ) async {
    final remainingSessions = <WorkoutSession>[];
    for (final s in allSessions) {
      if (s.weekNumber == weekNum) {
        // Bỏ qua các buổi tập thuộc tuần bị xoá
        continue;
      } else if (s.weekNumber > weekNum) {
        // Dồn các tuần phía sau lên 1 tuần để đảm bảo giáo án liên tục
        final newStart = s.startTime?.subtract(const Duration(days: 7));
        final newEnd = s.endTime?.subtract(const Duration(days: 7));
        remainingSessions.add(s.copyWith(
          weekNumber: s.weekNumber - 1,
          startTime: newStart,
          endTime: newEnd,
        ));
      } else {
        remainingSessions.add(s);
      }
    }

    final newTotalWeeks = (effectiveTotalWeeks > 1) ? (effectiveTotalWeeks - 1) : 1;
    int newSelectedWeek = _selectedWeek;
    if (_selectedWeek == weekNum) {
      newSelectedWeek = (weekNum > 1) ? (weekNum - 1) : 1;
    } else if (_selectedWeek > weekNum) {
      newSelectedWeek = _selectedWeek - 1;
    }
    if (newSelectedWeek > newTotalWeeks) {
      newSelectedWeek = newTotalWeeks;
    }

    setState(() {
      _totalWeeks = newTotalWeeks;
      _selectedWeek = newSelectedWeek;
    });

    final firestore = Provider.of<FirestoreService>(context, listen: false);
    await firestore.replaceProgramSessions(
      widget.client.id,
      widget.programId,
      remainingSessions,
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.bgCard,
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: AppColors.accentPrimary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Đã xoá Tuần $weekNum khỏi giáo án tập luyện!',
                  style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  void _openWorkoutScreen(
    BuildContext context,
    WorkoutSession session, {
    bool readOnly = false,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ActiveWorkoutScreen(
          client: _currentClient,
          programId: widget.programId,
          session: session,
          readOnly: readOnly || widget.readOnly,
        ),
      ),
    );
  }

  Future<void> _guardBeforeStartingSession(
    BuildContext context,
    List<WorkoutSession> allSessions, {
    WorkoutSession? targetSession,
    String? requestedLabel,
    required Future<void> Function() onProceed,
  }) async {
    final conflict = WorkoutSessionHelper.findConflictingActiveSession(
      allSessions,
      targetSessionId: targetSession?.id,
    );
    if (conflict == null) {
      await onProceed();
      return;
    }

    final choice = await ActiveWorkoutGuardSheet.show(
      context,
      activeSession: conflict,
      clientName: _currentClient.fullName,
      requestedLabel: requestedLabel,
    );

    if (!mounted) return;
    if (choice == ActiveWorkoutGuardChoice.resumeExisting) {
      _openWorkoutScreen(context, conflict);
    } else if (choice == ActiveWorkoutGuardChoice.completeOldAndStartNew) {
      final firestore = Provider.of<FirestoreService>(context, listen: false);
      final completedOld = WorkoutSessionHelper.completeSessionSafely(conflict);
      await firestore.updateSession(
        widget.client.id,
        widget.programId,
        completedOld,
      );
      if (context.mounted) {
        await onProceed();
      }
    } else if (choice == ActiveWorkoutGuardChoice.cancelOldAndStartNew) {
      final firestore = Provider.of<FirestoreService>(context, listen: false);
      if (WorkoutSessionHelper.shouldDeleteOnCancel(conflict)) {
        await firestore.deleteSession(widget.client.id, widget.programId, conflict.id);
      } else {
        await firestore.resetSession(widget.client.id, widget.programId, conflict);
      }
      if (context.mounted) {
        await onProceed();
      }
    }
  }

  Widget _buildFinishedBanner(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 16, right: 16, top: 10, bottom: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF10B981).withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF10B981).withOpacity(0.6), width: 1.2),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.verified, color: Color(0xFF10B981), size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'QUÁ TRÌNH TẬP ĐÃ HOÀN THÀNH (CHU KỲ ${_currentClient.cycleNumber})',
                  style: const TextStyle(
                    color: Color(0xFF10B981),
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Dữ liệu 1RM và InBody đã được lưu trữ an toàn. Bạn có thể xuất file Excel hoặc bấm "TẬP TIẾP" cho chu kỳ mới.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF10B981),
              side: const BorderSide(color: Color(0xFF10B981), width: 1.2),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              minimumSize: Size.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            icon: const Icon(Icons.file_download_outlined, size: 14, color: Color(0xFF10B981)),
            label: const Text(
              'XUẤT EXCEL',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5),
            ),
            onPressed: () => _handleExportExcel(context),
          ),
          if (!widget.readOnly) ...[
            const SizedBox(width: 6),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accentPrimary,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                minimumSize: Size.zero,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              icon: const Icon(Icons.replay_rounded, size: 14, color: Colors.black),
              label: const Text(
                'TẬP TIẾP',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5),
              ),
              onPressed: () => _showContinueTrainingDialog(context),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWeeklySummaryBanner(
    BuildContext context,
    int totalCount, {
    int completedCount = 0,
    bool isPastWeek = false,
  }) {
    final startOfWeek = _getWeekStartDate(_selectedWeek);
    final endOfWeek = _getWeekEndDate(_selectedWeek);
    final dateRangeStr = '${_dayMonthFormat.format(startOfWeek)} - ${_fullDateFormat.format(endOfWeek)}';

    final displayCompleted = completedCount;
    final displayTarget = totalCount > 0 ? totalCount : 3;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Dùng Wrap chống tràn 100% cho mọi độ phân giải màn hình
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'TUẦN $_selectedWeek',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textMuted,
                            letterSpacing: 0.5,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.bgInput,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: AppColors.borderCard),
                          ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.calendar_month_outlined, size: 11, color: AppColors.accentSecondary),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    dateRangeStr,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.accentSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        totalCount > 0 ? '$displayCompleted / $displayTarget Buổi tập hoàn thành' : 'Chưa có buổi tập nào',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (isPastWeek)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.bgInput,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.borderCard),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_outline_rounded, size: 13, color: AppColors.textMuted),
                      SizedBox(width: 5),
                      Text(
                        'Chỉ xem',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                )
              else
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(80, 36),
                    foregroundColor: AppColors.accentSecondary,
                    side: const BorderSide(color: AppColors.borderCard),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                  icon: const Icon(Icons.assignment_outlined, size: 16, color: AppColors.accentSecondary),
                  label: const Text('Đổi mẫu', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  onPressed: () => _showTemplatePicker(context),
                ),
            ],
          ),
          const SizedBox(height: 8),
          const Divider(color: AppColors.borderCard, height: 1),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  isPastWeek
                      ? (totalCount == 0
                          ? 'Tuần đã qua — không có buổi tập nào.'
                          : 'Tuần đã qua ($displayCompleted / $displayTarget buổi) — chỉ xem lại.')
                      : (displayCompleted >= displayTarget && displayTarget > 0
                          ? 'Đã hoàn thành $displayCompleted / $displayTarget buổi tuần này.'
                          : 'Mục tiêu: $displayTarget buổi/tuần (còn thiếu ${displayTarget - displayCompleted} buổi).'),
                  style: TextStyle(fontSize: 11.5, color: AppColors.textMuted.withOpacity(0.9)),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (!isPastWeek && displayCompleted < displayTarget) ...[
                const SizedBox(width: 6),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.add_circle_outline, size: 14, color: AppColors.accentPrimary),
                  label: const Text(
                    '+ Thêm buổi',
                    style: TextStyle(fontSize: 12, color: AppColors.accentPrimary, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () => _showAddSessionSheet(context, totalCount + 1),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // XUẤT / NHẬP EXCEL (.XLSX) BIDIRECTIONAL
  // ==========================================
  Future<void> _handleExportExcel(BuildContext context, [List<WorkoutSession>? liveSessions]) async {
    final firestore = Provider.of<FirestoreService>(context, listen: false);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppColors.bgCard,
        duration: Duration(seconds: 1),
        content: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accentPrimary),
            ),
            SizedBox(width: 12),
            Text('Đang nạp dữ liệu và xuất file Excel...', style: TextStyle(color: AppColors.textPrimary)),
          ],
        ),
      ),
    );

    final sessions = (liveSessions != null && liveSessions.isNotEmpty)
        ? liveSessions
        : await firestore.getOrFetchSessions(widget.client.id, widget.programId);

    final latestBio = firestore.getLatestBiometrics(widget.client.id);

    final ok = await ExcelExportImportService.exportClientWorkoutExcel(
      client: _currentClient,
      sessions: sessions,
      latestBio: latestBio,
    );

    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.bgCard,
          duration: const Duration(seconds: 3),
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Color(0xFF10B981)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Đã xuất file Excel giáo án & lịch sử tập luyện cho ${_currentClient.fullName}! (${sessions.length} buổi tập)',
                  style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.bgCard,
          content: Text(
            'Không thể xuất file Excel. Vui lòng thử lại.',
            style: TextStyle(color: AppColors.statusWarning),
          ),
        ),
      );
    }
  }

  Future<void> _handleDownloadSampleTemplate(BuildContext context) async {
    final ok = await ExcelExportImportService.exportSampleTemplateExcel();
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.bgCard,
          duration: Duration(seconds: 3),
          content: Row(
            children: [
              Icon(Icons.check_circle, color: Color(0xFF10B981)),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Đã tải về template Excel mẫu chuẩn (Template_Giao_An_Excel_BDWonderland.xlsx)!',
                  style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  Future<void> _handleImportExcel(BuildContext context) async {
    try {
      final picked = await pickFileFromDevice(
        allowedExtensions: ['xlsx', 'xls'],
      );

      if (picked == null) {
        return;
      }

      final bytes = picked.bytes;
      final fileName = picked.name;
      if (bytes.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.bgCard,
            content: Text('Không đọc được nội dung file. Vui lòng chọn lại file Excel (.xlsx).'),
          ),
        );
        return;
      }

      if (!mounted) return;

      // Hiển thị modal quá trình upload kèm thanh tiến độ 4 giai đoạn và tóm tắt dữ liệu
      final importResult = await showDialog<ExcelImportResult>(
        context: context,
        barrierDismissible: false,
        builder: (_) => ExcelUploadProgressModal(
          fileName: fileName,
          bytes: bytes,
          clientName: _currentClient.fullName,
          clientStartDate: _currentClient.startDate,
        ),
      );

      if (importResult == null || !importResult.success || importResult.sessions.isEmpty) {
        return;
      }

      final firestore = Provider.of<FirestoreService>(context, listen: false);

      // Cập nhật ngày bắt đầu của học viên nếu trích xuất được từ Excel (Annual Plan, v.v.)
      if (importResult.clientMetadata != null && importResult.clientMetadata!['startDate'] != null) {
        try {
          final parsedDate = DateTime.parse(importResult.clientMetadata!['startDate']);
          final updated = _currentClient.copyWith(startDate: parsedDate);
          await firestore.updateClient(updated);
          if (mounted) {
            setState(() {
              _currentClient = updated;
            });
          }
        } catch (_) {}
      }

      // Đảm bảo toàn bộ các buổi tập có ngày trong quá khứ được đánh dấu là completed
      for (final s in importResult.sessions) {
        final sessionDate = s.startTime ?? _getScheduledDate(s.weekNumber, s.dayOfWeek);
        if (WorkoutSessionHelper.isStrictlyBeforeToday(sessionDate)) {
          s.status = SessionStatus.completed;
          s.startTime = sessionDate;
          s.endTime ??= sessionDate.add(const Duration(minutes: 45));
          for (final ex in s.exercises) {
            for (final st in ex.sets) {
              st.isCompleted = true;
            }
          }
          s.recalculateVolume();
        }
      }

      await firestore.replaceProgramSessions(
        widget.client.id,
        widget.programId,
        importResult.sessions,
      );

      if (importResult.initialBiometrics != null &&
          firestore.getLatestBiometrics(widget.client.id) == null) {
        await firestore.addBiometrics(widget.client.id, importResult.initialBiometrics!);
      }

      if (importResult.mealPlan != null) {
        await firestore.saveMealPlan(widget.client.id, importResult.mealPlan!);
      }

      if (_currentClient.isFinished) {
        final updated = _currentClient.copyWith(status: 'active');
        await firestore.updateClient(updated);
        setState(() {
          _currentClient = updated;
        });
      }

      if (mounted) {
        setState(() {
          _forceEmptyState = false;
          if (importResult.totalWeeks > _totalWeeks) {
            _totalWeeks = importResult.totalWeeks;
          }
          _selectedWeek = 1;
        });

        final mealSuffix = importResult.mealPlan != null ? ' & thực đơn dinh dưỡng' : '';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.bgCard,
            duration: const Duration(seconds: 4),
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Color(0xFF10B981)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Đã nạp thành công ${importResult.totalSessions} buổi tập$mealSuffix từ Excel! Mức tạ & ghi chú HLV đã được đồng bộ vào app.',
                    style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.bgCard,
            content: Text('Có lỗi khi import file Excel: $e', style: const TextStyle(color: AppColors.statusWarning)),
          ),
        );
      }
    }
  }

  void _showFinishProgramDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF10B981), width: 1.2),
        ),
        title: const Row(
          children: [
            Icon(Icons.emoji_events, color: Color(0xFF10B981), size: 24),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'HOÀN THÀNH QUÁ TRÌNH TẬP',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RichText(
              text: TextSpan(
                style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.4),
                children: [
                  const TextSpan(text: 'Xác nhận hoàn thành quá trình tập luyện cho học viên '),
                  TextSpan(
                    text: _currentClient.fullName,
                    style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentPrimary),
                  ),
                  TextSpan(text: ' (Chu kỳ ${_currentClient.cycleNumber})?'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.bgInput,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF10B981).withOpacity(0.35)),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.check_circle_outline, color: Color(0xFF10B981), size: 16),
                      SizedBox(width: 6),
                      Text(
                        'Hiệu ứng sau khi hoàn thành:',
                        style: TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ],
                  ),
                  SizedBox(height: 6),
                  Text(
                    '• Card học viên ngoài danh bạ chuyển màu xanh lá sang trọng và hiển thị tag "FINISHED".\n• Toàn bộ dữ liệu 1RM, lịch sử nâng tạ và InBody được lưu giữ nguyên vẹn.\n• Kích hoạt sẵn tính năng "Tập luyện tiếp" để bắt đầu chu kỳ kế tiếp bất cứ lúc nào.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 11.5, height: 1.35),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('HỦY', style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final firestore = Provider.of<FirestoreService>(context, listen: false);
              await firestore.finishTrainingProcess(_currentClient.id);
              if (mounted) {
                setState(() {
                  _currentClient = _currentClient.copyWith(status: 'finished', finishedDate: DateTime.now());
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: AppColors.bgCard,
                    duration: const Duration(seconds: 4),
                    content: Row(
                      children: [
                        const Icon(Icons.verified, color: Color(0xFF10B981)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Đã hoàn thành khoá tập cho "${_currentClient.fullName}"!',
                            style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    action: SnackBarAction(
                      label: 'XUẤT EXCEL',
                      textColor: AppColors.accentPrimary,
                      onPressed: () => _handleExportExcel(context),
                    ),
                  ),
                );
              }
            },
            child: const Text('XÁC NHẬN HOÀN THÀNH', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showContinueTrainingDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.accentPrimary, width: 1.2),
        ),
        title: const Row(
          children: [
            Icon(Icons.replay_circle_filled_rounded, color: AppColors.accentPrimary, size: 24),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'TẬP LUYỆN TIẾP (CHU KỲ MỚI)',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RichText(
              text: TextSpan(
                style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.4),
                children: [
                  const TextSpan(text: 'Khởi động chu kỳ tập luyện mới cho '),
                  TextSpan(
                    text: _currentClient.fullName,
                    style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentPrimary),
                  ),
                  TextSpan(text: ' (Chu kỳ ${_currentClient.cycleNumber + 1})?'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.bgInput,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.accentPrimary.withOpacity(0.35)),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.history, color: AppColors.accentPrimary, size: 16),
                      SizedBox(width: 6),
                      Text(
                        'Bảo toàn dữ liệu & Bắt đầu chu kỳ mới:',
                        style: TextStyle(color: AppColors.accentPrimary, fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ],
                  ),
                  SizedBox(height: 6),
                  Text(
                    '• Quá trình thiết lập giáo án sẽ bắt đầu lại từ đầu như ban đầu (Chọn giáo án mẫu 1T/3T/6T/12T hoặc Vào tập ngay từ sàn).\n• Toàn bộ kết quả 1RM, hồ sơ InBody và lịch sử tập luyện của chu kỳ cũ được bảo lưu 100% để tiếp tục so sánh tăng tiến.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 11.5, height: 1.35),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('HỦY', style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentPrimary,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final firestore = Provider.of<FirestoreService>(context, listen: false);
              await firestore.startNextTrainingCycle(_currentClient, widget.programId);
              if (mounted) {
                setState(() {
                  _selectedWeek = 1;
                  _forceEmptyState = false;
                  _currentClient = _currentClient.copyWith(
                    status: 'active',
                    cycleNumber: _currentClient.cycleNumber + 1,
                    finishedDate: null,
                  );
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: AppColors.bgCard,
                    duration: const Duration(seconds: 4),
                    content: Row(
                      children: [
                        const Icon(Icons.rocket_launch, color: AppColors.accentPrimary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Đã khởi động Chu kỳ ${_currentClient.cycleNumber}! Hãy chọn giáo án mẫu hoặc bắt đầu buổi tập mới.',
                            style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
            },
            child: Text(
              'BẮT ĐẦU CHU KỲ ${_currentClient.cycleNumber + 1}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 3. PROGRESSIVE OVERLOAD CLONE BANNER (GHOST TEXT)
  // ==========================================
  Widget _buildCloneBanner(BuildContext context, List<WorkoutSession> allSessions) {
    final prevWeekSessions = allSessions.where((s) => s.weekNumber == _selectedWeek - 1).toList();
    if (prevWeekSessions.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(left: 16, right: 16, bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.accentPrimary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.accentPrimary.withOpacity(0.4)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.accentPrimary.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.bolt, color: AppColors.accentPrimary, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'NHÂN BẢN TỪ TUẦN ${_selectedWeek - 1} (GHOST TEXT)',
                  style: const TextStyle(
                    color: AppColors.accentPrimary,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                    letterSpacing: 0.3,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  'Mức tạ cũ tự động thành Ghost Text để tăng tạ tăng tải.',
                  style: TextStyle(color: AppColors.textMuted.withOpacity(0.9), fontSize: 11),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(80, 36),
              backgroundColor: AppColors.accentPrimary,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => _clonePreviousWeek(context, prevWeekSessions),
            child: const Text(
              'NHÂN BẢN',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _clonePreviousWeek(BuildContext context, List<WorkoutSession> prevSessions) async {
    HapticFeedback.heavyImpact();
    final firestore = Provider.of<FirestoreService>(context, listen: false);

    final List<WorkoutSession> clonedSessions = [];
    for (final s in prevSessions) {
      final newExercises = s.exercises.map((ex) {
        return WorkoutExercise(
          exerciseId: ex.exerciseId,
          exerciseName: ex.exerciseName,
          primaryMuscle: ex.primaryMuscle,
          supersetGroup: ex.supersetGroup,
          orderIndex: ex.orderIndex,
          sets: ex.sets.map((set) {
            return WorkoutSet(
              setNumber: set.setNumber,
              weightKg: set.weightKg,
              reps: set.reps,
              rpe: set.rpe,
              isCompleted: false,
              previousWeight: set.weightKg, // Ghost Text mức tạ cũ!
              previousReps: set.reps,       // Ghost Text số rep cũ!
            );
          }).toList(),
        );
      }).toList();

      final scheduledDate = _getScheduledDate(_selectedWeek, s.dayOfWeek);
      final cloned = WorkoutSession(
        id: 'session_w${_selectedWeek}_s${s.sessionNumber}_${DateTime.now().millisecondsSinceEpoch}',
        weekNumber: _selectedWeek,
        sessionNumber: s.sessionNumber,
        dayOfWeek: s.dayOfWeek,
        status: SessionStatus.pending,
        totalVolumeKg: 0.0,
        muscleVolumeCount: {},
        coachNotes: 'Nhân bản từ Tuần ${_selectedWeek - 1} để tăng tải Progressive Overload.',
        startTime: scheduledDate,
        exercises: newExercises,
      );
      clonedSessions.add(cloned);
    }

    await firestore.saveBatchSessions(widget.client.id, widget.programId, clonedSessions);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.bgCard,
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: AppColors.accentPrimary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Đã nhân bản ${clonedSessions.length} buổi tập từ Tuần ${_selectedWeek - 1} sang Tuần $_selectedWeek (Ghost Text hiển thị sẵn)!',
                  style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  // ==========================================
  // 4. DANH SÁCH THẺ BUỔI TẬP (SESSION CARDS)
  // ==========================================
  Widget _buildWeekEmptySessions(
    BuildContext context,
    List<WorkoutSession> allSessions, {
    bool isPastWeek = false,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isPastWeek ? Icons.lock_clock_outlined : Icons.calendar_today_outlined,
              size: 40,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 12),
            Text(
              isPastWeek
                  ? 'Tuần $_selectedWeek đã qua — không có buổi tập nào.'
                  : 'Tuần $_selectedWeek chưa có buổi tập nào',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 14),
              textAlign: TextAlign.center,
            ),
            if (!isPastWeek) ...[
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(180, 44),
                  backgroundColor: AppColors.accentPrimary,
                  foregroundColor: Colors.black,
                ),
                icon: const Icon(Icons.add, size: 18),
                label: Text('TẠO BUỔI 1 (TUẦN $_selectedWeek)'),
                onPressed: () => _guardBeforeStartingSession(
                  context,
                  allSessions,
                  requestedLabel: 'Tuần $_selectedWeek • Buổi 1 (T2)',
                  onProceed: () => _startNewSession(context, 1, 'T2', immediateStart: true),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSessionCard(
    BuildContext context,
    WorkoutSession session,
    List<WorkoutSession> allSessions, {
    bool isReadOnlyWeek = false,
  }) {
    final scheduledDate = _getScheduledDate(session.weekNumber, session.dayOfWeek);
    final isPast = WorkoutSessionHelper.isStrictlyBeforeToday(session.startTime ?? scheduledDate);
    final isEffectiveCompleted = session.status == SessionStatus.completed ||
        (session.status == SessionStatus.pending && isPast && session.exercises.isNotEmpty);
    final isInProgress = session.status == SessionStatus.inProgress;

    Color statusColor;
    String statusLabel;
    if (isInProgress) {
      statusColor = AppColors.accentPrimary;
      statusLabel = 'ĐANG TẬP';
    } else if (isEffectiveCompleted) {
      statusColor = AppColors.statusSuccess;
      statusLabel = 'ĐÃ HOÀN THÀNH';
    } else {
      statusColor = AppColors.textMuted;
      statusLabel = 'CHƯA TẬP';
    }

    final totalSets = session.exercises.fold(0, (acc, e) => acc + e.sets.length);

    final sessionMenu = PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert, color: AppColors.textMuted, size: 20),
      color: AppColors.bgCard,
      constraints: const BoxConstraints(minWidth: 200, maxWidth: 280),
      padding: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.borderCard),
      ),
      onSelected: (val) {
        if (val == 'reschedule') {
          _showEditSessionDialog(context, session);
        } else if (val == 'edit_exercises') {
          _showEditExercisesModal(context, session);
        } else if (val == 'delete') {
          _confirmDeleteSession(context, session);
        }
      },
      itemBuilder: (ctx) => [
        const PopupMenuItem(
          value: 'reschedule',
          child: Row(
            children: [
              Icon(Icons.calendar_month, color: AppColors.accentSecondary, size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Dời lịch / Chuyển thứ & tuần',
                  style: TextStyle(color: AppColors.textPrimary, fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'edit_exercises',
          child: Row(
            children: [
              Icon(Icons.edit_note, color: AppColors.accentPrimary, size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Chỉnh sửa bài tập',
                  style: TextStyle(color: AppColors.textPrimary, fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(Icons.delete_outline, color: AppColors.statusWarning, size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Xoá buổi tập này',
                  style: TextStyle(color: AppColors.statusWarning, fontWeight: FontWeight.bold, fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final sessionDetailsBody = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Dòng thông tin ngày tháng năm và giờ hoàn thành / lịch tập
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              Icon(
                session.status == SessionStatus.completed ? Icons.check_circle_outline : Icons.access_time_outlined,
                size: 13,
                color: session.status == SessionStatus.completed ? AppColors.statusSuccess : AppColors.textMuted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _formatSessionDateTime(session),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: session.status == SessionStatus.completed ? AppColors.textPrimary : AppColors.textMuted,
                    fontWeight: session.status == SessionStatus.completed ? FontWeight.w600 : FontWeight.normal,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),

        // Ghi chú HLV / Kỹ thuật (được note ngược từ Excel hoặc PT ghi chú)
        if (session.coachNotes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.accentPrimary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.accentPrimary.withOpacity(0.3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.sticky_note_2_outlined, size: 14, color: AppColors.accentPrimary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'HLV Note: ${session.coachNotes}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w500,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

        const SizedBox(height: 8),

        // Exercise preview pills
        if (session.exercises.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Text(
              'Chưa có bài tập (Khảo sát thể lực buổi đầu)',
              style: TextStyle(color: AppColors.textMuted.withOpacity(0.7), fontSize: 12, fontStyle: FontStyle.italic),
            ),
          )
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: session.exercises.map((e) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.bgInput,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.borderCard),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: _getMuscleColor(e.primaryMuscle),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${e.exerciseName} (${e.sets.length}s)',
                      style: const TextStyle(fontSize: 11, color: AppColors.textPrimary, fontWeight: FontWeight.w500),
                    ),
                    if (e.supersetGroup != null) ...[
                      const SizedBox(width: 4),
                      Text(
                        '🔗',
                        style: TextStyle(fontSize: 10, color: AppColors.accentPrimary.withOpacity(0.8)),
                      ),
                    ],
                  ],
                ),
              );
            }).toList(),
          ),

        const SizedBox(height: 14),
        const Divider(color: AppColors.borderCard, height: 1),
        const SizedBox(height: 12),

        // Bottom Stats & Action Button
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'TỔNG BÀI / SETS',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10, color: AppColors.textMuted, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${session.exercises.length} bài • $totalSets sets',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            // Nút icon thao tác nhanh (ẩn ở tuần quá khứ)
            if (!isReadOnlyWeek) ...[
              IconButton(
                icon: const Icon(Icons.edit_calendar_outlined, color: AppColors.accentSecondary, size: 21),
                tooltip: 'Dời lịch tập',
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                onPressed: () => _showEditSessionDialog(context, session),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, color: AppColors.statusWarning, size: 21),
                tooltip: 'Xoá buổi tập',
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                onPressed: () => _confirmDeleteSession(context, session),
              ),
              const SizedBox(width: 4),
            ],
            if (isReadOnlyWeek)
              Tooltip(
                message: 'Xem lại buổi tập (Chỉ xem)',
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(48, 42),
                    padding: EdgeInsets.zero,
                    backgroundColor: AppColors.bgInput,
                    foregroundColor: AppColors.textPrimary,
                    elevation: 0,
                    side: const BorderSide(color: AppColors.borderCard),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => _openWorkoutScreen(context, session, readOnly: true),
                  icon: const Icon(
                    Icons.visibility,
                    size: 22,
                    color: AppColors.textPrimary,
                  ),
                  label: const SizedBox.shrink(),
                ),
              )
            else
              Tooltip(
                message: isInProgress
                    ? 'Tiếp tục buổi tập đang dở'
                    : (isEffectiveCompleted ? 'Xem lại buổi tập' : 'Vào tập ngay'),
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    minimumSize: Size(isInProgress ? 96 : 48, 42),
                    padding: EdgeInsets.symmetric(horizontal: isInProgress ? 10 : 0),
                    backgroundColor: isEffectiveCompleted
                        ? AppColors.bgInput
                        : AppColors.accentPrimary, // Neon Volt!
                    foregroundColor: isEffectiveCompleted
                        ? AppColors.textPrimary
                        : Colors.black, // Chữ đen tương phản trên Neon Volt!
                    elevation: isEffectiveCompleted ? 0 : 3,
                    side: isEffectiveCompleted
                        ? const BorderSide(color: AppColors.borderCard)
                        : null,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    if (isInProgress || isEffectiveCompleted) {
                      _openWorkoutScreen(context, session);
                    } else {
                      _guardBeforeStartingSession(
                        context,
                        allSessions,
                        targetSession: session,
                        requestedLabel:
                            'Tuần ${session.weekNumber} • Buổi ${session.sessionNumber} (${session.dayOfWeek})',
                        onProceed: () async {
                          if (!mounted) return;
                          _openWorkoutScreen(context, session);
                        },
                      );
                    }
                  },
                  icon: Icon(
                    isInProgress
                        ? Icons.play_arrow_rounded
                        : (isEffectiveCompleted ? Icons.visibility : Icons.play_arrow_rounded),
                    size: 22,
                    color: isEffectiveCompleted ? AppColors.textPrimary : Colors.black,
                  ),
                  label: isInProgress
                      ? const Text(
                          'TIẾP TỤC',
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
          ],
        ),
      ],
    );

    if (isEffectiveCompleted && !isInProgress) {
      final isExpanded = _expandedCompletedSessionIds.contains(session.id);
      final compactDateLabel = _dayMonthFormat.format(
        session.endTime ?? session.startTime ?? scheduledDate,
      );
      return CollapsibleCompletedSessionCard(
        dayOfWeek: session.dayOfWeek,
        sessionNumber: session.sessionNumber,
        exerciseCount: session.exercises.length,
        totalSets: totalSets,
        compactDateLabel: compactDateLabel,
        isExpanded: isExpanded,
        onToggleExpand: () {
          setState(() {
            if (isExpanded) {
              _expandedCompletedSessionIds.remove(session.id);
            } else {
              _expandedCompletedSessionIds.add(session.id);
            }
          });
        },
        trailingMenu: isReadOnlyWeek ? null : sessionMenu,
        expandedBody: sessionDetailsBody,
      );
    }

    final cardContent = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: isInProgress ? BorderRadius.zero : BorderRadius.circular(16),
        border: isInProgress
            ? null
            : Border.all(
                color: AppColors.borderCard,
                width: 1.0,
              ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Session # & Day of Week
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    if (isReadOnlyWeek)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.bgInput,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.borderCard),
                        ),
                        child: Text(
                          session.dayOfWeek,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      )
                    else
                      Tooltip(
                        message: 'Bấm để đổi thứ / dời ngày tập',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => _showEditSessionDialog(context, session),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.bgInput,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: AppColors.accentPrimary.withOpacity(0.6)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  session.dayOfWeek,
                                  style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.accentPrimary, fontSize: 13),
                                ),
                                const SizedBox(width: 4),
                                const Icon(Icons.edit_calendar, size: 12, color: AppColors.accentPrimary),
                              ],
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'Buổi ${session.sessionNumber}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: statusColor.withOpacity(0.5)),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(color: statusColor, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (!isReadOnlyWeek) ...[
                    const SizedBox(width: 2),
                    sessionMenu,
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          sessionDetailsBody,
        ],
      ),
    );

    if (isInProgress) {
      return AnimatedInProgressSessionFrame(
        session: session,
        child: cardContent,
      );
    }
    return cardContent;
  }

  // ==========================================
  // 5. THẺ THÊM BUỔI TẬP ĐỂ ĐỦ 3 BUỔI / TUẦN
  // ==========================================
  Widget _buildAddSessionCard(
    BuildContext context,
    int nextSessionNumber,
    List<WorkoutSession> allSessions,
  ) {
    // Tự động gợi ý thứ trong tuần tiếp theo
    final suggestedDay = nextSessionNumber == 2 ? 'T4' : (nextSessionNumber == 3 ? 'T6' : 'T7');
    final scheduledDate = _getScheduledDate(_selectedWeek, suggestedDay);
    final dateStr = DateFormat('dd/MM/yyyy').format(scheduledDate);

    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 24),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.bgCard.withOpacity(0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderCard, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.bgInput,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.borderCard),
                ),
                child: const Icon(Icons.add, color: AppColors.accentPrimary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'THÊM BUỔI $nextSessionNumber (TUẦN $_selectedWeek)',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        color: AppColors.textPrimary,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Gợi ý: $suggestedDay • $dateStr (để đủ 3 buổi/tuần)',
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              // Nút 1: Vào tập ngay (màu Neon Volt)
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(120, 42),
                    backgroundColor: AppColors.accentPrimary,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.play_arrow, size: 18, color: Colors.black),
                  label: Text(
                    'VÀO TẬP BUỔI $nextSessionNumber',
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                  ),
                  onPressed: () => _guardBeforeStartingSession(
                    context,
                    allSessions,
                    requestedLabel: 'Tuần $_selectedWeek • Buổi $nextSessionNumber ($suggestedDay)',
                    onProceed: () => _startNewSession(
                      context,
                      nextSessionNumber,
                      suggestedDay,
                      immediateStart: true,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Nút 2: Tùy chỉnh ngày & lên lịch
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(90, 42),
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.borderCard),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.tune, size: 16, color: AppColors.accentSecondary),
                label: const Text('Tùy chỉnh', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                onPressed: () => _showAddSessionSheet(context, nextSessionNumber, allSessions),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 6. MODAL TÙY CHỈNH THÊM BUỔI TẬP VÀ CHỌN THỨ
  // ==========================================
  void _showAddSessionSheet(
    BuildContext context,
    int nextSessionNumber, [
    List<WorkoutSession>? allSessions,
  ]) {
    final parentContext = context;
    String selectedDay = nextSessionNumber == 2 ? 'T4' : (nextSessionNumber == 3 ? 'T6' : 'T7');
    final titleCtrl = TextEditingController(text: 'Buổi $nextSessionNumber');
    final days = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final scheduled = _getScheduledDate(_selectedWeek, selectedDay);
            final dateStr = DateFormat('dd/MM/yyyy').format(scheduled);

            return Material(
              color: AppColors.bgPrimary,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 16,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 24,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: AppColors.textMuted.withOpacity(0.4),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Text(
                      'THÊM BUỔI $nextSessionNumber - TUẦN $_selectedWeek',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: AppColors.accentPrimary,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Chọn thứ trong tuần và ngày diễn ra buổi tập:',
                      style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 16),

                    // Choice chips chọn thứ trong tuần
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: days.map((day) {
                          final isSel = selectedDay == day;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
                            child: ChoiceChip(
                              label: Text(day),
                              selected: isSel,
                              selectedColor: AppColors.accentPrimary,
                              backgroundColor: AppColors.bgInput,
                              labelStyle: TextStyle(
                                color: isSel ? Colors.black : AppColors.textPrimary,
                                fontWeight: FontWeight.bold,
                              ),
                              side: BorderSide(
                                color: isSel ? AppColors.accentPrimary : AppColors.borderCard,
                              ),
                              onSelected: (_) {
                                setModalState(() => selectedDay = day);
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Ngày tháng năm tương ứng của thứ được chọn
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.bgCard,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.borderCard),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_today, size: 16, color: AppColors.accentSecondary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${_getDayFullLabel(selectedDay)}, ngày $dateStr',
                              style: const TextStyle(color: AppColors.accentSecondary, fontWeight: FontWeight.bold, fontSize: 13),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Tên buổi tập
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Tên buổi tập (VD: Buổi 2: Lưng & Bắp tay)',
                      ),
                    ),
                    const SizedBox(height: 24),

                    // 2 Nút hành động
                    Row(
                      children: [
                        // Nút 1: Lên lịch trước (Lưu danh sách)
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(100, 46),
                              foregroundColor: AppColors.textPrimary,
                              side: const BorderSide(color: AppColors.borderCard),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () async {
                              Navigator.pop(ctx);
                              await _startNewSession(
                                context,
                                nextSessionNumber,
                                selectedDay,
                                immediateStart: false,
                                customNotes: titleCtrl.text.trim(),
                              );
                            },
                            child: const Text('LÊN LỊCH TRƯỚC', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Nút 2: Vào tập ngay (Neon Volt)
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(120, 46),
                              backgroundColor: AppColors.accentPrimary,
                              foregroundColor: Colors.black,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () {
                              final customNotes = titleCtrl.text.trim();
                              Navigator.pop(ctx);
                              final firestore = Provider.of<FirestoreService>(
                                parentContext,
                                listen: false,
                              );
                              final sessions = allSessions ??
                                  firestore.getActiveProgramCachedSessions(
                                    _currentClient.id,
                                    widget.programId,
                                  );
                              _guardBeforeStartingSession(
                                parentContext,
                                sessions,
                                requestedLabel:
                                    'Tuần $_selectedWeek • Buổi $nextSessionNumber ($selectedDay)',
                                onProceed: () => _startNewSession(
                                  parentContext,
                                  nextSessionNumber,
                                  selectedDay,
                                  immediateStart: true,
                                  customNotes: customNotes,
                                ),
                              );
                            },
                            child: const Text('VÀO TẬP NGAY', style: TextStyle(fontWeight: FontWeight.w900)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _startNewSession(
    BuildContext context,
    int sessionNumber,
    String dayOfWeek, {
    required bool immediateStart,
    String? customNotes,
  }) async {
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final scheduledDate = _getScheduledDate(_selectedWeek, dayOfWeek);
    final now = DateTime.now();

    final newSession = WorkoutSession(
      id: 'session_w${_selectedWeek}_s${sessionNumber}_${now.millisecondsSinceEpoch}',
      weekNumber: _selectedWeek,
      sessionNumber: sessionNumber,
      dayOfWeek: dayOfWeek,
      status: immediateStart ? SessionStatus.inProgress : SessionStatus.pending,
      startTime: immediateStart ? now : scheduledDate,
      coachNotes: customNotes ?? 'Buổi $sessionNumber (Tuần $_selectedWeek)',
      exercises: [],
    );

    await firestore.updateSession(widget.client.id, widget.programId, newSession);

    if (immediateStart && mounted) {
      _openWorkoutScreen(context, newSession);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.bgCard,
          content: Text(
            'Đã lên lịch Buổi $sessionNumber ($dayOfWeek • ${DateFormat('dd/MM/yyyy').format(scheduledDate)})!',
            style: const TextStyle(color: AppColors.accentPrimary, fontWeight: FontWeight.bold),
          ),
        ),
      );
    }
  }

  // ==========================================
  // 7. KHỞI TẠO TỨC THÌ (INSTANT WORKOUT)
  // ==========================================
  void _startInstantWorkout(BuildContext context) async {
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final cachedSessions = firestore.getActiveProgramCachedSessions(
      _currentClient.id,
      widget.programId,
    );
    final now = DateTime.now();
    final todayCode = WorkoutSessionHelper.dayCodeForDate(now);

    await _guardBeforeStartingSession(
      context,
      cachedSessions,
      requestedLabel: 'Tuần 1 • Buổi 1 ($todayCode)',
      onProceed: () async {
        if (!mounted) return;
        setState(() => _forceEmptyState = false);

        final currentNow = DateTime.now();
        final currentDayCode = WorkoutSessionHelper.dayCodeForDate(currentNow);
        final newSession = WorkoutSession(
          id: 'session_w1_s1_${currentNow.millisecondsSinceEpoch}',
          weekNumber: 1,
          sessionNumber: 1,
          dayOfWeek: currentDayCode,
          status: SessionStatus.inProgress,
          startTime: currentNow,
          coachNotes: 'Buổi 1: Khảo sát thể lực & form dáng học viên.',
          exercises: [],
        );

        await firestore.updateSession(_currentClient.id, widget.programId, newSession);

        if (mounted) {
          _openWorkoutScreen(context, newSession);
        }
      },
    );
  }

  // ==========================================
  // CHỈNH SỬA THÔNG TIN HỌC VIÊN
  // ==========================================
  void _showEditClientDialog(BuildContext context) {
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final latestBio = firestore.getLatestBiometrics(_currentClient.id);

    final nameCtrl = TextEditingController(text: _currentClient.fullName);
    final currentWeightVal = _currentClient.weight ?? latestBio?.weight ?? 70.0;
    final weightCtrl = TextEditingController(text: currentWeightVal > 0 ? currentWeightVal.toStringAsFixed(1) : '70.0');
    final heightCtrl = TextEditingController(text: _currentClient.height > 0 ? _currentClient.height.toStringAsFixed(0) : '170');
    final birthCtrl = TextEditingController(text: _currentClient.birthYear.toString());
    final phoneCtrl = TextEditingController(text: _currentClient.phone ?? '');
    final notesCtrl = TextEditingController(text: _currentClient.notes ?? '');
    String gender = _currentClient.gender.isNotEmpty ? _currentClient.gender : 'Nam';
    String goal = _currentClient.primaryGoal.isNotEmpty ? _currentClient.primaryGoal : 'Tăng sức mạnh';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final enteredBirthYear = int.tryParse(birthCtrl.text) ?? _currentClient.birthYear;
            final calculatedAge = DateTime.now().year - enteredBirthYear;

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.edit_note, color: AppColors.accentPrimary, size: 24),
                            SizedBox(width: 8),
                            Text(
                              'CHỈNH SỬA THÔNG TIN HỌC VIÊN',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: AppColors.textPrimary,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: AppColors.textMuted, size: 20),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: nameCtrl,
                      style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
                      decoration: InputDecoration(
                        labelText: 'Họ và tên học viên *',
                        labelStyle: const TextStyle(color: AppColors.accentPrimary),
                        prefixIcon: const Icon(Icons.person, color: AppColors.accentPrimary, size: 20),
                        filled: true,
                        fillColor: AppColors.bgInput,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: weightCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: const TextStyle(color: AppColors.textPrimary),
                            decoration: InputDecoration(
                              labelText: 'Cân nặng (kg) *',
                              labelStyle: const TextStyle(color: AppColors.textMuted),
                              prefixIcon: const Icon(Icons.monitor_weight_outlined, color: AppColors.accentSecondary, size: 20),
                              suffixText: 'kg',
                              suffixStyle: const TextStyle(color: AppColors.accentSecondary, fontWeight: FontWeight.bold),
                              filled: true,
                              fillColor: AppColors.bgInput,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: heightCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: const TextStyle(color: AppColors.textPrimary),
                            decoration: InputDecoration(
                              labelText: 'Chiều cao (cm) *',
                              labelStyle: const TextStyle(color: AppColors.textMuted),
                              prefixIcon: const Icon(Icons.height, color: AppColors.accentSecondary, size: 20),
                              suffixText: 'cm',
                              suffixStyle: const TextStyle(color: AppColors.accentSecondary, fontWeight: FontWeight.bold),
                              filled: true,
                              fillColor: AppColors.bgInput,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: gender,
                            dropdownColor: AppColors.bgCard,
                            style: const TextStyle(color: AppColors.textPrimary),
                            decoration: InputDecoration(
                              labelText: 'Giới tính',
                              labelStyle: const TextStyle(color: AppColors.textMuted),
                              prefixIcon: const Icon(Icons.wc, color: AppColors.textMuted, size: 20),
                              filled: true,
                              fillColor: AppColors.bgInput,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                            ),
                            items: const [
                              DropdownMenuItem(value: 'Nam', child: Text('Nam')),
                              DropdownMenuItem(value: 'Nữ', child: Text('Nữ')),
                            ],
                            onChanged: (val) => setModalState(() => gender = val ?? 'Nam'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: birthCtrl,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(color: AppColors.textPrimary),
                            onChanged: (_) => setModalState(() {}),
                            decoration: InputDecoration(
                              labelText: 'Năm sinh ($calculatedAge tuổi)',
                              labelStyle: const TextStyle(color: AppColors.textMuted),
                              prefixIcon: const Icon(Icons.cake_outlined, color: AppColors.textMuted, size: 20),
                              filled: true,
                              fillColor: AppColors.bgInput,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: ['Tăng sức mạnh', 'Giảm mỡ', 'Tăng cân', 'Tăng cơ & Sức mạnh', 'Phục hồi thể lực'].contains(goal)
                          ? goal
                          : 'Tăng sức mạnh',
                      dropdownColor: AppColors.bgCard,
                      style: const TextStyle(color: AppColors.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Mục tiêu huấn luyện',
                        labelStyle: const TextStyle(color: AppColors.textMuted),
                        prefixIcon: const Icon(Icons.track_changes, color: AppColors.accentPrimary, size: 20),
                        filled: true,
                        fillColor: AppColors.bgInput,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Tăng sức mạnh', child: Text('Tăng sức mạnh')),
                        DropdownMenuItem(value: 'Giảm mỡ', child: Text('Giảm mỡ')),
                        DropdownMenuItem(value: 'Tăng cân', child: Text('Tăng cân')),
                        DropdownMenuItem(value: 'Tăng cơ & Sức mạnh', child: Text('Tăng cơ & Sức mạnh')),
                        DropdownMenuItem(value: 'Phục hồi thể lực', child: Text('Phục hồi thể lực')),
                      ],
                      onChanged: (val) => setModalState(() => goal = val ?? 'Tăng sức mạnh'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      style: const TextStyle(color: AppColors.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Số điện thoại liên hệ (Tùy chọn)',
                        labelStyle: const TextStyle(color: AppColors.textMuted),
                        prefixIcon: const Icon(Icons.phone_outlined, color: AppColors.textMuted, size: 20),
                        filled: true,
                        fillColor: AppColors.bgInput,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 2,
                      style: const TextStyle(color: AppColors.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Ghi chú PT (Bệnh lý / Lưu ý form dáng)',
                        labelStyle: const TextStyle(color: AppColors.textMuted),
                        prefixIcon: const Icon(Icons.note_alt_outlined, color: AppColors.textMuted, size: 20),
                        filled: true,
                        fillColor: AppColors.bgInput,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accentPrimary,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.save, size: 18),
                      label: const Text(
                        'LƯU THAY ĐỔI',
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: 0.5),
                      ),
                      onPressed: () async {
                        final trimmedName = nameCtrl.text.trim();
                        if (trimmedName.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              backgroundColor: AppColors.bgCard,
                              content: Text('Họ tên học viên không được để trống!'),
                            ),
                          );
                          return;
                        }

                        final parsedWeight = double.tryParse(weightCtrl.text.replaceAll(',', '.')) ?? currentWeightVal;
                        final parsedHeight = double.tryParse(heightCtrl.text.replaceAll(',', '.')) ?? _currentClient.height;
                        final parsedBirth = int.tryParse(birthCtrl.text) ?? _currentClient.birthYear;

                        final updatedClient = _currentClient.copyWith(
                          fullName: trimmedName,
                          weight: parsedWeight,
                          height: parsedHeight,
                          gender: gender,
                          birthYear: parsedBirth,
                          primaryGoal: goal,
                          phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
                          notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                        );

                        // 1. Cập nhật hồ sơ học viên trên Firestore & Cache
                        await firestore.updateClient(updatedClient);

                        // 2. Lưu mốc cân nặng mới vào lịch sử Biometrics (không ghi đè bản ghi cũ)
                        if (parsedWeight > 0) {
                          var bioHistory = firestore.getCachedBiometricsHistory(_currentClient.id);
                          if (bioHistory.isEmpty) {
                            bioHistory = await firestore.refreshBiometrics(_currentClient.id);
                          }
                          final latestExisting = bioHistory.isNotEmpty ? bioHistory.first : latestBio;
                          final double? prevWeight = latestExisting?.weight ?? _currentClient.weight;
                          final bool weightChanged =
                              prevWeight == null || (parsedWeight - prevWeight).abs() >= 0.05;

                          if (latestExisting == null || weightChanged) {
                            final newBmr = FitnessCalculators.calculateBMR(
                              weightKg: parsedWeight,
                              heightCm: parsedHeight,
                              age: updatedClient.age,
                              isMale: updatedClient.isMale,
                            );
                            final factor = latestExisting?.activityFactor ?? 1.55;
                            final newTdee = FitnessCalculators.calculateTDEE(
                              bmr: newBmr,
                              activityFactor: factor,
                            );
                            final historyNote =
                                (prevWeight != null && (parsedWeight - prevWeight).abs() >= 0.05)
                                    ? 'Cập nhật hồ sơ (${prevWeight.toStringAsFixed(1)} → ${parsedWeight.toStringAsFixed(1)} kg)'
                                    : 'Khởi tạo hồ sơ học viên';
                            final newHistoryEntry = Biometrics(
                              id: const Uuid().v4(),
                              date: Biometrics.normalizeMeasurementTimestamp(
                                DateTime.now(),
                                bioHistory,
                              ),
                              weight: double.parse(parsedWeight.toStringAsFixed(1)),
                              bmr: newBmr,
                              tdee: newTdee,
                              activityFactor: factor,
                              note: historyNote,
                            );
                            await firestore.addBiometrics(_currentClient.id, newHistoryEntry);
                          }
                        }

                        if (mounted) {
                          setState(() {
                            _currentClient = updatedClient;
                          });
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: AppColors.bgCard,
                              content: Row(
                                children: [
                                  const Icon(Icons.check_circle, color: Color(0xFF10B981)),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Đã cập nhật thông tin học viên "${updatedClient.fullName}" (Cân nặng: ${parsedWeight.toStringAsFixed(1)} kg)!',
                                      style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ==========================================
  // XÁC NHẬN XOÁ HỌC VIÊN HIỆN TẠI
  // ==========================================
  void _confirmDeleteCurrentClient(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.borderCard, width: 1.2),
        ),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.statusWarning, size: 26),
            SizedBox(width: 8),
            Text(
              'XÁC NHẬN XOÁ',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RichText(
              text: TextSpan(
                style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4),
                children: [
                  const TextSpan(text: 'Bạn có chắc chắn muốn xoá học viên '),
                  TextSpan(
                    text: _currentClient.fullName,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.accentPrimary,
                    ),
                  ),
                  const TextSpan(text: ' khỏi hệ thống?'),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.bgInput,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.statusWarning.withOpacity(0.35)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, color: AppColors.statusWarning, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Hành động này sẽ xoá toàn bộ lịch sử tập luyện, giáo án và hồ sơ InBody của học viên. Không thể hoàn tác.',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('HỦY', style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.statusWarning,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await Provider.of<FirestoreService>(context, listen: false)
                  .deleteClient(widget.client.id);

              if (context.mounted) {
                // Thoát về màn hình Danh sách học viên
                Navigator.of(context).popUntil((route) => route.isFirst);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Đã xoá học viên "${_currentClient.fullName}" thành công!'),
                    backgroundColor: AppColors.statusWarning,
                    duration: const Duration(seconds: 2),
                  ),
                );
              }
            },
            child: const Text('XOÁ HỌC VIÊN'),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 1. DỜI LỊCH / ĐỔI THỨ & TUẦN BUỔI TẬP (RESCHEDULE)
  // ==========================================
  void _showEditSessionDialog(BuildContext context, WorkoutSession session) {
    int selectedWeek = session.weekNumber;
    int selectedSessionNum = session.sessionNumber;
    String selectedDay = session.dayOfWeek;
    SessionStatus selectedStatus = session.status;
    final notesCtrl = TextEditingController(text: session.coachNotes);

    final daysOfWeek = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final newDate = _getScheduledDate(selectedWeek, selectedDay);
            final dateStr = '${_getDayFullLabel(selectedDay)}, ${DateFormat('dd/MM/yyyy').format(newDate)}';

            return Material(
              color: AppColors.bgCard,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Padding(
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 16,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 24,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Thanh kéo drag handle
                      Center(
                        child: Container(
                          width: 44,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: AppColors.textMuted.withOpacity(0.4),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),

                      // Tiêu đề
                      Row(
                        children: [
                          const Icon(Icons.edit_calendar, color: AppColors.accentSecondary, size: 22),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'ĐỔI LỊCH / CHỈNH SỬA BUỔI ${session.sessionNumber}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppColors.accentSecondary,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: AppColors.textMuted),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Phần 1: Chuyển thứ trong tuần (Dời ngày tập)
                      const Text(
                        '1. ĐỔI THỨ TRONG TUẦN (KHI HỌC VIÊN BẬN):',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textMuted),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: daysOfWeek.map((day) {
                          final isSelected = day == selectedDay;
                          return ChoiceChip(
                            label: Text(
                              day,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isSelected ? Colors.black : AppColors.textPrimary,
                              ),
                            ),
                            selected: isSelected,
                            selectedColor: AppColors.accentPrimary,
                            backgroundColor: AppColors.bgInput,
                            side: BorderSide(
                              color: isSelected ? AppColors.accentPrimary : AppColors.borderCard,
                            ),
                            onSelected: (val) {
                              if (val) setModalState(() => selectedDay = day);
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),

                      // Nhãn thông tin ngày mới
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.bgInput,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.borderCard),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_today, size: 14, color: AppColors.accentSecondary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Lịch tập mới: $dateStr',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.accentSecondary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Phần 2: Chuyển tuần hoặc Đổi số thứ tự buổi
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  '2. CHUYỂN TUẦN:',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textMuted),
                                ),
                                const SizedBox(height: 6),
                                DropdownButtonFormField<int>(
                                  value: selectedWeek,
                                  dropdownColor: AppColors.bgCard,
                                  decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                                  items: List.generate(_totalWeeks, (i) => i + 1).map((w) {
                                    return DropdownMenuItem(value: w, child: Text('Tuần $w'));
                                  }).toList(),
                                  onChanged: (val) => setModalState(() => selectedWeek = val!),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  '3. BUỔI TẬP SỐ:',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textMuted),
                                ),
                                const SizedBox(height: 6),
                                DropdownButtonFormField<int>(
                                  value: selectedSessionNum,
                                  dropdownColor: AppColors.bgCard,
                                  decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                                  items: List.generate(6, (i) => i + 1).map((s) {
                                    return DropdownMenuItem(value: s, child: Text('Buổi $s'));
                                  }).toList(),
                                  onChanged: (val) => setModalState(() => selectedSessionNum = val!),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Phần 3: Trạng thái buổi tập
                      const Text(
                        '4. TRẠNG THÁI BUỔI TẬP:',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textMuted),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<SessionStatus>(
                        value: selectedStatus,
                        dropdownColor: AppColors.bgCard,
                        decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                        items: const [
                          DropdownMenuItem(value: SessionStatus.pending, child: Text('Chưa tập (Pending)')),
                          DropdownMenuItem(value: SessionStatus.inProgress, child: Text('Đang tập (In Progress)')),
                          DropdownMenuItem(value: SessionStatus.completed, child: Text('Đã hoàn thành (Completed)')),
                        ],
                        onChanged: (val) => setModalState(() => selectedStatus = val!),
                      ),
                      const SizedBox(height: 16),

                      // Phần 4: Ghi chú của HLV
                      const Text(
                        '5. GHI CHÚ BUỔI TẬP:',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textMuted),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: notesCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          hintText: 'Nhập ghi chú (VD: Học viên bận T2, chuyển sang T4...)',
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Nút Lưu thay đổi
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 48),
                          backgroundColor: AppColors.accentPrimary,
                          foregroundColor: Colors.black,
                        ),
                        icon: const Icon(Icons.check),
                        label: const Text('LƯU THAY ĐỔI BUỔI TẬP', style: TextStyle(fontWeight: FontWeight.bold)),
                        onPressed: () async {
                          final updatedSession = session.copyWith(
                            weekNumber: selectedWeek,
                            sessionNumber: selectedSessionNum,
                            dayOfWeek: selectedDay,
                            status: selectedStatus,
                            coachNotes: notesCtrl.text.trim(),
                            startTime: newDate,
                          );

                          await Provider.of<FirestoreService>(context, listen: false)
                              .updateSession(widget.client.id, widget.programId, updatedSession);

                          if (selectedWeek != _selectedWeek) {
                            setState(() => _selectedWeek = selectedWeek);
                          }

                          Navigator.pop(ctx);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Đã dời lịch Buổi $selectedSessionNum sang $dateStr thành công!'),
                                backgroundColor: AppColors.statusSuccess,
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ==========================================
  // 2. CHỈNH SỬA BÀI TẬP TRONG BUỔI (EDIT EXERCISES)
  // ==========================================
  void _showEditExercisesModal(BuildContext context, WorkoutSession session) {
    final currentExercises = List<WorkoutExercise>.from(session.exercises);
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final programSessions =
        firestore.getActiveProgramCachedSessions(widget.client.id, widget.programId);
    final allClientHistory =
        firestore.getCachedClientSessions(widget.client.id, widget.programId);
    final latestBio = firestore.getLatestBiometrics(widget.client.id);
    final bioHistory = firestore.getCachedBiometricsHistory(widget.client.id);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final balance = WorkoutRecommendationEngine.analyzeBalance(
              currentExercises: currentExercises,
              currentSession: session,
              recentProgramSessions: programSessions,
            );

            void openPicker({
              int? initialTabIndex,
              ComboCategory initialComboFilter = ComboCategory.all,
            }) {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => ExercisePickerModal(
                  currentSessionExercises: currentExercises,
                  currentSession: session,
                  recentProgramSessions: programSessions,
                  client: _currentClient,
                  latestBiometrics: latestBio,
                  biometricsHistory: bioHistory,
                  initialTabIndex: initialTabIndex,
                  initialComboFilter: initialComboFilter,
                  onExerciseSelected: (exercise) {
                    final profile = ExerciseWeightAdvisor.suggestForExercise(
                      exerciseName: exercise.name,
                      primaryMuscle: exercise.primaryMuscle,
                      equipment: exercise.equipment,
                      category: exercise.category,
                      historySessions: allClientHistory,
                      client: _currentClient,
                      latestBiometrics: latestBio,
                      biometricsHistory: bioHistory,
                      excludeSessionId: session.id,
                    );
                    setModalState(() {
                      currentExercises.add(
                        WorkoutExercise(
                          exerciseId: exercise.id,
                          exerciseName: exercise.name,
                          primaryMuscle: exercise.primaryMuscle,
                          orderIndex: currentExercises.length + 1,
                          sets: ExerciseWeightAdvisor.buildInitialSets(profile: profile),
                        ),
                      );
                    });
                  },
                  onComboSelected: (List<Exercise> exercises, {String? supersetGroup}) {
                    final existingIds = currentExercises
                        .map((e) => e.exerciseId)
                        .where((id) => id.isNotEmpty)
                        .toSet();
                    final existingKeys = currentExercises
                        .map((e) => WorkoutRecommendationEngine.canonicalKey(e.exerciseName))
                        .toSet();
                    int added = 0;
                    setModalState(() {
                      for (final ex in exercises) {
                        final key = WorkoutRecommendationEngine.canonicalKey(ex.name);
                        if ((ex.id.isNotEmpty && existingIds.contains(ex.id)) ||
                            existingKeys.contains(key)) {
                          continue;
                        }
                        existingIds.add(ex.id);
                        existingKeys.add(key);
                        added++;
                        final profile = ExerciseWeightAdvisor.suggestForExercise(
                          exerciseName: ex.name,
                          primaryMuscle: ex.primaryMuscle,
                          equipment: ex.equipment,
                          category: ex.category,
                          historySessions: allClientHistory,
                          client: _currentClient,
                          latestBiometrics: latestBio,
                          biometricsHistory: bioHistory,
                          excludeSessionId: session.id,
                        );
                        currentExercises.add(
                          WorkoutExercise(
                            exerciseId: ex.id,
                            exerciseName: ex.name,
                            primaryMuscle: ex.primaryMuscle,
                            supersetGroup: supersetGroup,
                            orderIndex: currentExercises.length + 1,
                            sets: ExerciseWeightAdvisor.buildInitialSets(profile: profile),
                          ),
                        );
                      }
                    });
                    if (added > 0 && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: AppColors.bgCard,
                          duration: const Duration(seconds: 2),
                          content: Text(
                            supersetGroup != null
                                ? 'Đã thêm chuỗi Superset ($added bài) [$supersetGroup] theo mức tạ gợi ý!'
                                : 'Đã thêm Combo $added bài tập với mức tạ gợi ý!',
                            style: const TextStyle(
                              color: AppColors.accentPrimary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      );
                    }
                  },
                ),
              );
            }

            return Material(
              color: AppColors.bgPrimary,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Container(
                constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: AppColors.textMuted.withOpacity(0.4),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'BÀI TẬP: BUỔI ${session.sessionNumber} (${session.dayOfWeek})',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.accentPrimary,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: AppColors.textMuted),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const Divider(color: AppColors.borderCard),
                    // Live Session Balance & Fatigue Strip
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.bgCard,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.borderCard),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Trên ${balance.upperPct}% / Dưới ${balance.lowerPct}%  •  Trước ${balance.anteriorPct}% / Sau ${balance.posteriorPct}%',
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            balance.coachingSummary,
                            style: TextStyle(
                              color: balance.fatiguedMuscles.isNotEmpty
                                  ? AppColors.statusWarning
                                  : AppColors.textMuted,
                              fontSize: 11,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: currentExercises.isEmpty
                          ? const Center(
                              child: Text(
                                'Chưa có bài tập nào trong buổi này.\nBấm nút bên dưới để thêm bài tập.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.textMuted),
                              ),
                            )
                          : ListView.builder(
                              itemCount: currentExercises.length,
                              itemBuilder: (context, idx) {
                                final ex = currentExercises[idx];
                                return Card(
                                  color: AppColors.bgCard,
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                    leading: CircleAvatar(
                                      radius: 14,
                                      backgroundColor: _getMuscleColor(ex.primaryMuscle).withOpacity(0.2),
                                      child: Text(
                                        '${idx + 1}',
                                        style: TextStyle(
                                          color: _getMuscleColor(ex.primaryMuscle),
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    title: Text(
                                      ex.exerciseName,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                    subtitle: Text(
                                      ex.sets.isNotEmpty
                                          ? '${ex.primaryMuscle} • ${ex.sets.length} sets • ${ExerciseWeightProfile.formatKg(ex.sets.first.weightKg)} × ${ex.sets.first.reps}'
                                          : '${ex.primaryMuscle} • ${ex.sets.length} sets',
                                      style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.remove_circle_outline, size: 20, color: AppColors.textMuted),
                                          onPressed: () {
                                            if (ex.sets.length > 1) {
                                              setModalState(() {
                                                final newSets = List<WorkoutSet>.from(ex.sets)..removeLast();
                                                currentExercises[idx] = WorkoutExercise(
                                                  exerciseId: ex.exerciseId,
                                                  exerciseName: ex.exerciseName,
                                                  primaryMuscle: ex.primaryMuscle,
                                                  supersetGroup: ex.supersetGroup,
                                                  orderIndex: ex.orderIndex,
                                                  sets: newSets,
                                                );
                                              });
                                            }
                                          },
                                        ),
                                        Text('${ex.sets.length}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                        IconButton(
                                          icon: const Icon(Icons.add_circle_outline, size: 20, color: AppColors.accentPrimary),
                                          onPressed: () {
                                            setModalState(() {
                                              final last = ex.sets.isNotEmpty
                                                  ? ex.sets.last
                                                  : WorkoutSet(setNumber: 1, weightKg: 20, reps: 10);
                                              final newSets = List<WorkoutSet>.from(ex.sets)
                                                ..add(WorkoutSet(
                                                  setNumber: ex.sets.length + 1,
                                                  weightKg: last.weightKg,
                                                  reps: last.reps,
                                                  rpe: last.rpe,
                                                ));
                                              currentExercises[idx] = WorkoutExercise(
                                                exerciseId: ex.exerciseId,
                                                exerciseName: ex.exerciseName,
                                                primaryMuscle: ex.primaryMuscle,
                                                supersetGroup: ex.supersetGroup,
                                                orderIndex: ex.orderIndex,
                                                sets: newSets,
                                              );
                                            });
                                          },
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline, color: AppColors.statusWarning, size: 20),
                                          onPressed: () {
                                            setModalState(() {
                                              currentExercises.removeAt(idx);
                                            });
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ActionChip(
                            avatar: const Icon(Icons.auto_awesome, size: 15, color: AppColors.accentPrimary),
                            label: const Text('Gợi ý bài tiếp', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            backgroundColor: AppColors.bgCard,
                            side: BorderSide(color: AppColors.accentPrimary.withOpacity(0.5)),
                            onPressed: () => openPicker(initialTabIndex: 0),
                          ),
                          const SizedBox(width: 8),
                          ActionChip(
                            avatar: const Icon(Icons.layers_outlined, size: 15, color: AppColors.accentSecondary),
                            label: const Text('Combo Thân trên', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            backgroundColor: AppColors.bgCard,
                            side: BorderSide(color: AppColors.accentSecondary.withOpacity(0.5)),
                            onPressed: () => openPicker(
                              initialTabIndex: 1,
                              initialComboFilter: ComboCategory.upper,
                            ),
                          ),
                          const SizedBox(width: 8),
                          ActionChip(
                            avatar: const Icon(Icons.directions_run, size: 15, color: Color(0xFF42A5F5)),
                            label: const Text('Combo Thân dưới', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            backgroundColor: AppColors.bgCard,
                            side: BorderSide(color: const Color(0xFF42A5F5).withOpacity(0.5)),
                            onPressed: () => openPicker(
                              initialTabIndex: 1,
                              initialComboFilter: ComboCategory.lower,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.accentPrimary,
                        side: const BorderSide(color: AppColors.accentPrimary),
                        minimumSize: const Size(double.infinity, 44),
                      ),
                      icon: const Icon(Icons.add),
                      label: const Text('+ THÊM BÀI TẬP VÀO BUỔI', style: TextStyle(fontWeight: FontWeight.bold)),
                      onPressed: () => openPicker(),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                        backgroundColor: AppColors.accentPrimary,
                        foregroundColor: Colors.black,
                      ),
                      onPressed: () async {
                        final updated = session.copyWith(exercises: currentExercises);
                        await Provider.of<FirestoreService>(context, listen: false)
                            .updateSession(widget.client.id, widget.programId, updated);
                        Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Đã cập nhật danh sách bài tập thành công!'),
                              backgroundColor: AppColors.statusSuccess,
                              duration: Duration(seconds: 2),
                            ),
                          );
                        }
                      },
                      child: const Text('LƯU DANH SÁCH BÀI TẬP', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ==========================================
  // 3. XÁC NHẬN XOÁ BUỔI TẬP (DELETE SESSION)
  // ==========================================
  void _confirmDeleteSession(BuildContext context, WorkoutSession session) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.borderCard, width: 1.2),
        ),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.statusWarning, size: 26),
            SizedBox(width: 8),
            Text(
              'XÁC NHẬN XOÁ BUỔI TẬP',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RichText(
              text: TextSpan(
                style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4),
                children: [
                  const TextSpan(text: 'Bạn có chắc chắn muốn xoá '),
                  TextSpan(
                    text: 'Buổi ${session.sessionNumber} (${session.dayOfWeek})',
                    style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentPrimary),
                  ),
                  TextSpan(text: ' của Tuần ${session.weekNumber} khỏi giáo án?'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.bgInput,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.statusWarning.withOpacity(0.35)),
              ),
              child: const Text(
                'Toàn bộ danh sách bài tập và lịch sử các hiệp tạ trong buổi này sẽ bị xoá.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.35),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('HỦY', style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.statusWarning,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await Provider.of<FirestoreService>(context, listen: false)
                  .deleteSession(widget.client.id, widget.programId, session.id);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Đã xoá Buổi ${session.sessionNumber} (${session.dayOfWeek}) thành công!'),
                    backgroundColor: AppColors.statusWarning,
                    duration: const Duration(seconds: 2),
                  ),
                );
              }
            },
            child: const Text('XOÁ BUỔI TẬP'),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 8. CHỌN GIÁO ÁN MẪU (TEMPLATE PICKER MODAL)
  // Hỗ trợ chu kỳ 1 tháng, 3 tháng, 6 tháng và 12 tháng
  // ==========================================
  void _showTemplatePicker(BuildContext context) {
    String selectedFilter = 'all';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final all = ProgramTemplateLibrary.allTemplates;
            final filtered = selectedFilter == 'all'
                ? all
                : all.where((t) => t.durationFilter == selectedFilter).toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.88,
              decoration: const BoxDecoration(
                color: AppColors.bgPrimary,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Drag Handle
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      margin: const EdgeInsets.only(top: 12, bottom: 12),
                      decoration: BoxDecoration(
                        color: AppColors.textMuted.withOpacity(0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),

                  // Header Bar
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: AppColors.accentPrimary.withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(
                                      Icons.collections_bookmark_rounded,
                                      color: AppColors.accentPrimary,
                                      size: 18,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Text(
                                    'KHO GIÁO ÁN MẪU',
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.textPrimary,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Chu kỳ 1 tháng, 3 tháng, 6 tháng & 12 tháng chuẩn hoá',
                                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: AppColors.textMuted),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Filter Tabs: Tất cả, 1 Tháng, 3 Tháng, 6 Tháng, 12 Tháng
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        _filterPill('Tất cả (${all.length})', 'all', selectedFilter, (val) {
                          setModalState(() => selectedFilter = val);
                        }),
                        const SizedBox(width: 8),
                        _filterPill('1 Tháng (4T)', '1m', selectedFilter, (val) {
                          setModalState(() => selectedFilter = val);
                        }),
                        const SizedBox(width: 8),
                        _filterPill('3 Tháng (12T)', '3m', selectedFilter, (val) {
                          setModalState(() => selectedFilter = val);
                        }),
                        const SizedBox(width: 8),
                        _filterPill('6 Tháng (24T)', '6m', selectedFilter, (val) {
                          setModalState(() => selectedFilter = val);
                        }),
                        const SizedBox(width: 8),
                        _filterPill('12 Tháng (48T)', '12m', selectedFilter, (val) {
                          setModalState(() => selectedFilter = val);
                        }),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),
                  const Divider(color: AppColors.borderCard, height: 1),

                  // Scrollable Template Cards List
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 14),
                      itemBuilder: (context, idx) {
                        final template = filtered[idx];
                        return _buildTemplateCard(ctx, template);
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _filterPill(
    String label,
    String value,
    String activeValue,
    ValueChanged<String> onSelect,
  ) {
    final isSelected = activeValue == value;
    return InkWell(
      onTap: () => onSelect(value),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.accentPrimary : AppColors.bgCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.accentPrimary : AppColors.borderCard,
            width: 1.2,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
            color: isSelected ? Colors.black : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _buildTemplateCard(BuildContext ctx, ProgramTemplate template) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: template.color.withOpacity(0.35), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Icon + Title + Badges
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: template.color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(template.icon, color: template.color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      template.title,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: template.color.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: template.color.withOpacity(0.5)),
                          ),
                          child: Text(
                            template.badge,
                            style: TextStyle(
                              color: template.color,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.bgInput,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: AppColors.borderCard),
                          ),
                          child: Text(
                            '${template.sessionsPerWeek} buổi/tuần',
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Lộ trình phân kỳ (Periodization Roadmap)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.bgInput,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.borderCard),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.timeline_rounded, color: AppColors.accentSecondary, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    template.periodizationSummary,
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textPrimary, height: 1.35),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Mô tả lịch tập trong tuần
          Text(
            template.description,
            style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, height: 1.35),
          ),

          const SizedBox(height: 14),

          // Footer: Mục tiêu + Nút áp dụng
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  '🎯 ${template.targetGoal}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: template.color,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  minimumSize: const Size(120, 38),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _applyProgramTemplate(template);
                },
                icon: const Icon(Icons.check_circle_outline, size: 16),
                label: Text(
                  'ÁP DỤNG (${template.totalWeeks}T)',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _applyProgramTemplate(ProgramTemplate template) async {
    HapticFeedback.heavyImpact();
    setState(() {
      _forceEmptyState = false;
      _totalWeeks = template.totalWeeks;
      _currentPhaseTitle = template.title;
      _selectedWeek = 1;
    });

    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final sessions = template.sessionGenerator(_getScheduledDate);

    await firestore.replaceProgramSessions(widget.client.id, widget.programId, sessions);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.bgCard,
          duration: const Duration(seconds: 4),
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: AppColors.accentPrimary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Đã kích hoạt giáo án: ${template.title}',
                      style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    Text(
                      'Chu kỳ ${template.durationLabel} (${template.totalWeeks} Tuần) • ${template.sessionsPerWeek} buổi/tuần',
                      style: const TextStyle(color: AppColors.accentPrimary, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
  }
}
