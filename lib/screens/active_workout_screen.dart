import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_colors.dart';
import '../core/utils/exercise_weight_advisor.dart';
import '../core/utils/workout_recommendation_engine.dart';
import '../core/utils/workout_session_helper.dart';
import '../models/client.dart';
import '../models/workout_session.dart';
import '../models/workout_exercise.dart';
import '../models/workout_set.dart';
import '../models/exercise.dart';
import '../services/firestore_service.dart';
import '../widgets/rest_timer_bar.dart';
import '../widgets/exercise_card_widget.dart';
import '../widgets/exercise_picker_modal.dart';
import 'progress_analytics_screen.dart';
import '../services/sync_service.dart';

class ActiveWorkoutScreen extends StatefulWidget {
  final Client client;
  final String programId;
  final WorkoutSession session;
  final bool readOnly;

  const ActiveWorkoutScreen({
    super.key,
    required this.client,
    required this.programId,
    required this.session,
    this.readOnly = false,
  });

  @override
  State<ActiveWorkoutScreen> createState() => _ActiveWorkoutScreenState();
}

class _ActiveWorkoutScreenState extends State<ActiveWorkoutScreen> {
  late WorkoutSession _session;
  Timer? _elapsedTimer;
  int _elapsedSeconds = 0;
  bool _isReviewMode = false;
  late final bool _isReadOnly;
  bool _didReset = false;
  final GlobalKey<RestTimerBarState> _restTimerKey = GlobalKey<RestTimerBarState>();

  @override
  void initState() {
    super.initState();
    _session = widget.session;
    final bool alreadyCompleted = _session.status == SessionStatus.completed;
    final bool isPastWeek = WorkoutSessionHelper.isPastWeek(
      widget.client,
      _session.weekNumber,
    );
    _isReadOnly = widget.readOnly || isPastWeek;
    _isReviewMode = alreadyCompleted || _isReadOnly;

    if (_isReviewMode) {
      // Chế độ xem lại (buổi đã hoàn thành hoặc tuần quá khứ): giữ nguyên trạng thái & thời lượng tĩnh
      if (_session.durationSeconds > 0) {
        _elapsedSeconds = _session.durationSeconds;
      } else if (_session.endTime != null && _session.startTime != null) {
        _elapsedSeconds = _session.endTime!
            .difference(_session.startTime!)
            .inSeconds
            .clamp(0, 86400);
      } else {
        _elapsedSeconds = 0;
      }
    } else {
      _session.status = SessionStatus.inProgress;
      _session.startTime ??= DateTime.now();

      // Khôi phục thời gian buổi tập nếu đang tiếp tục buổi tập dở
      if (_session.durationSeconds > 0) {
        _elapsedSeconds = _session.durationSeconds;
      } else if (_session.startTime != null) {
        _elapsedSeconds = DateTime.now().difference(_session.startTime!).inSeconds.clamp(0, 86400);
      } else {
        _elapsedSeconds = 0;
      }

      // Bắt đầu đếm tổng thời gian buổi tập
      _startElapsedTimer();

      // Tự động lưu tức thì vào cache và bộ nhớ máy để bảo toàn trạng thái inProgress
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_didReset && !_isReviewMode && _session.status == SessionStatus.inProgress) {
          _autoSaveSession();
        }
      });
    }
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    // Đảm bảo dữ liệu mới nhất luôn được ghi lại khi rời buổi tập đang diễn ra
    if (!_didReset && !_isReviewMode && _session.status == SessionStatus.inProgress) {
      _autoSaveSession();
    }
    super.dispose();
  }

  void _startElapsedTimer() {
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _elapsedSeconds++;
          _session.durationSeconds = _elapsedSeconds;
        });
      }
    });
  }

  /// Tự động lưu trạng thái buổi tập vào Firestore & SQLite cache
  void _autoSaveSession() {
    _session.durationSeconds = _elapsedSeconds;
    _session.recalculateVolume();
    try {
      final firestore = Provider.of<FirestoreService>(context, listen: false);
      firestore.updateSession(
        widget.client.id,
        widget.programId,
        _session,
      );
    } catch (e) {
      print('Auto-save active workout error: $e');
    }
  }

  /// Xử lý điều hướng khi bấm nút Back (trong AppBar hoặc cử chỉ vuốt/phím Back của máy)
  Future<void> _handleBackNavigation(BuildContext context) async {
    // Nếu ở chế độ chỉ xem hoặc buổi tập đã hoàn thành, cho phép thoát bình thường
    if (_isReadOnly || _session.status == SessionStatus.completed) {
      Navigator.pop(context);
      return;
    }

    // Lưu ngay trạng thái hiện tại
    _autoSaveSession();

    int completedCount = 0;
    int totalCount = 0;
    for (final ex in _session.exercises) {
      totalCount += ex.sets.length;
      completedCount += ex.completedSetsCount;
    }

    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderCard,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.accentPrimary.withOpacity(0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.pause_circle_outline_rounded, color: AppColors.accentPrimary, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'TẠM DỪNG BUỔI TẬP?',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: AppColors.textPrimary,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Tiến độ: $completedCount/$totalCount sets • ${_formatElapsed(_elapsedSeconds)}',
                          style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.bgInput,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.borderCard),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.check_circle_outline, color: Color(0xFF10B981), size: 18),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Toàn bộ mức tạ, số rep và set đã tập đã được tự động lưu an toàn. Bạn có thể tra cứu thông tin khác và quay lại tập tiếp bất kỳ lúc nào.',
                        style: TextStyle(fontSize: 11.5, color: AppColors.textPrimary, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Nút 1: Tạm dừng & Ra ngoài
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentPrimary,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.exit_to_app_rounded, size: 20, color: Colors.black),
                label: const Text(
                  'TẠM DỪNG & RA NGOÀI',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 0.3),
                ),
                onPressed: () => Navigator.pop(ctx, 'pause'),
              ),
              const SizedBox(height: 8),

              // Nút 2: Tiếp tục buổi tập
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.borderCard),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.play_arrow_rounded, size: 20),
                label: const Text(
                  'TIẾP TỤC BUỔI TẬP',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                onPressed: () => Navigator.pop(ctx, 'stay'),
              ),
              const SizedBox(height: 8),

              // Nút 3: Hủy bỏ & Reset buổi tập
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.statusWarning,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                ),
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: const Text(
                  'HỦY BỎ & RESET BUỔI TẬP',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                ),
                onPressed: () => Navigator.pop(ctx, 'reset'),
              ),
            ],
          ),
        ),
      ),
    );

    if (action == 'pause' && context.mounted) {
      _autoSaveSession();
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.bgCard,
          duration: const Duration(seconds: 4),
          content: Row(
            children: [
              const Icon(Icons.flash_on_rounded, color: AppColors.accentPrimary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Đã lưu tạm buổi tập của ${widget.client.fullName} ($completedCount/$totalCount sets).',
                  style: const TextStyle(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      );
    } else if (action == 'reset' && context.mounted) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (dCtx) => AlertDialog(
          backgroundColor: AppColors.bgCard,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Hủy bỏ buổi tập?', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold)),
          content: const Text(
            'Các set và mức tạ đã ghi nhận trong buổi tập này sẽ được đưa về trạng thái Chưa tập.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx, false),
              child: const Text('Không', style: TextStyle(color: AppColors.textMuted)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.statusWarning,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dCtx, true),
              child: const Text('Đồng ý hủy', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );

      if (confirm == true && context.mounted) {
        _didReset = true;
        _elapsedTimer?.cancel();
        final firestore = Provider.of<FirestoreService>(context, listen: false);
        await firestore.resetSession(widget.client.id, widget.programId, _session);
        if (context.mounted) {
          Navigator.pop(context);
        }
      }
    }
  }

  String _formatElapsed(int seconds) {
    return WorkoutSessionHelper.formatDuration(seconds);
  }

  void _toggleSetComplete(int exIdx, int setIdx, bool isCompleted) {
    if (_isReadOnly) return;
    setState(() {
      _session.exercises[exIdx].sets[setIdx].isCompleted = isCompleted;
      _session.recalculateVolume();
    });

    _autoSaveSession();

    // Nếu vừa hoàn thành set, tự động kích hoạt đếm ngược nghỉ ngơi 60s
    if (isCompleted) {
      _restTimerKey.currentState?.startTimer(60);
    }
  }

  void _adjustSetWeight(int exIdx, int setIdx, double deltaKg) {
    if (_isReadOnly) return;
    setState(() {
      final current = _session.exercises[exIdx].sets[setIdx].weightKg;
      _session.exercises[exIdx].sets[setIdx].weightKg = (current + deltaKg).clamp(0.0, 500.0);
      _session.recalculateVolume();
    });
    _autoSaveSession();
  }

  void _adjustSetReps(int exIdx, int setIdx, int deltaReps) {
    if (_isReadOnly) return;
    setState(() {
      final current = _session.exercises[exIdx].sets[setIdx].reps;
      _session.exercises[exIdx].sets[setIdx].reps = (current + deltaReps).clamp(0, 100);
      _session.recalculateVolume();
    });
    _autoSaveSession();
  }

  void _selectRpe(int exIdx, int setIdx, String rpe) {
    if (_isReadOnly) return;
    setState(() {
      _session.exercises[exIdx].sets[setIdx].rpe = rpe;
    });
    _autoSaveSession();
  }

  void _addSet(int exIdx) {
    if (_isReadOnly) return;
    HapticFeedback.lightImpact();
    setState(() {
      final sets = _session.exercises[exIdx].sets;
      final lastSet = sets.isNotEmpty ? sets.last : null;
      sets.add(
        WorkoutSet(
          setNumber: sets.length + 1,
          weightKg: lastSet?.weightKg ?? 20.0,
          reps: lastSet?.reps ?? 10,
          rpe: lastSet?.rpe ?? '@8',
          previousWeight: lastSet?.weightKg,
          previousReps: lastSet?.reps,
        ),
      );
      _session.recalculateVolume();
    });
    _autoSaveSession();
  }

  void _removeSet(int exIdx, int setIdx) {
    if (_isReadOnly) return;
    setState(() {
      _session.exercises[exIdx].sets.removeAt(setIdx);
      // Re-index set numbers
      for (int i = 0; i < _session.exercises[exIdx].sets.length; i++) {
        _session.exercises[exIdx].sets[i] = _session.exercises[exIdx].sets[i].copyWith(setNumber: i + 1);
      }
      _session.recalculateVolume();
    });
    _autoSaveSession();
  }

  void _removeExercise(int exIdx) {
    if (_isReadOnly) return;
    setState(() {
      _session.exercises.removeAt(exIdx);
      _session.recalculateVolume();
    });
    _autoSaveSession();
  }

  void _applySuggestedWeight(int exIdx, double targetWeightKg) {
    if (_isReadOnly) return;
    final ex = _session.exercises[exIdx];
    final hasUncompleted = ex.sets.any((s) => !s.isCompleted);
    setState(() {
      for (int i = 0; i < ex.sets.length; i++) {
        if (!hasUncompleted || !ex.sets[i].isCompleted) {
          ex.sets[i] = ex.sets[i].copyWith(weightKg: targetWeightKg);
        }
      }
      _session.recalculateVolume();
    });
    _autoSaveSession();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.bgCard,
        duration: const Duration(seconds: 2),
        content: Text(
          'Đã áp dụng mức tạ ${ExerciseWeightProfile.formatKg(targetWeightKg)} cho ${ex.exerciseName}',
          style: const TextStyle(color: AppColors.accentPrimary, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  void _swapExercise(int exIdx) {
    if (_isReadOnly) return;
    final currentEx = _session.exercises[exIdx];
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final recentSessions = firestore
        .getActiveProgramCachedSessions(widget.client.id, widget.programId);
    final allHistory = firestore
        .getCachedClientSessions(widget.client.id, widget.programId);
    final latestBio = firestore.getLatestBiometrics(widget.client.id);
    final bioHistory = firestore.getCachedBiometricsHistory(widget.client.id);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ExercisePickerModal(
        currentSessionExercises: _session.exercises,
        currentSession: _session,
        recentProgramSessions: recentSessions,
        client: widget.client,
        latestBiometrics: latestBio,
        biometricsHistory: bioHistory,
        isSwapMode: true,
        onExerciseSelected: (Exercise newEx) {
          final weightProfile = ExerciseWeightAdvisor.suggestForExercise(
            exerciseName: newEx.name,
            primaryMuscle: newEx.primaryMuscle,
            equipment: newEx.equipment,
            category: newEx.category,
            historySessions: allHistory,
            client: widget.client,
            latestBiometrics: latestBio,
            biometricsHistory: bioHistory,
            excludeSessionId: _session.id,
          );
          final updatedSets = currentEx.sets.map((s) {
            if (s.isCompleted) return s;
            return s.copyWith(
              weightKg: weightProfile.suggestedWeightKg,
              reps: weightProfile.suggestedReps,
              previousWeight: weightProfile.lastWeightKg,
              previousReps: weightProfile.lastReps,
            );
          }).toList();
          setState(() {
            _session.exercises[exIdx] = WorkoutExercise(
              exerciseId: newEx.id,
              exerciseName: newEx.name,
              primaryMuscle: newEx.primaryMuscle,
              supersetGroup: currentEx.supersetGroup,
              orderIndex: currentEx.orderIndex,
              sets: updatedSets,
            );
            _session.recalculateVolume();
          });
          _autoSaveSession();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.bgCard,
              duration: const Duration(seconds: 2),
              content: Text(
                'Đã đổi sang: ${newEx.name} (gợi ý ${ExerciseWeightProfile.formatKg(weightProfile.suggestedWeightKg)} × ${weightProfile.suggestedReps})',
                style: const TextStyle(color: AppColors.accentPrimary, fontWeight: FontWeight.bold),
              ),
            ),
          );
        },
      ),
    );
  }

  void _addComboExercises(List<Exercise> selectedList, {String? supersetGroup}) {
    if (_isReadOnly || selectedList.isEmpty) return;
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final allHistory =
        firestore.getCachedClientSessions(widget.client.id, widget.programId);
    final latestBio = firestore.getLatestBiometrics(widget.client.id);
    final bioHistory = firestore.getCachedBiometricsHistory(widget.client.id);
    final existingIds = _session.exercises.map((e) => e.exerciseId).where((id) => id.isNotEmpty).toSet();
    final existingKeys = _session.exercises
        .map((e) => WorkoutRecommendationEngine.canonicalKey(e.exerciseName))
        .toSet();

    int addedCount = 0;
    setState(() {
      for (final ex in selectedList) {
        final key = WorkoutRecommendationEngine.canonicalKey(ex.name);
        if ((ex.id.isNotEmpty && existingIds.contains(ex.id)) || existingKeys.contains(key)) {
          continue;
        }
        existingIds.add(ex.id);
        existingKeys.add(key);
        addedCount++;
        final profile = ExerciseWeightAdvisor.suggestForExercise(
          exerciseName: ex.name,
          primaryMuscle: ex.primaryMuscle,
          equipment: ex.equipment,
          category: ex.category,
          historySessions: allHistory,
          client: widget.client,
          latestBiometrics: latestBio,
          biometricsHistory: bioHistory,
          excludeSessionId: _session.id,
        );
        _session.exercises.add(
          WorkoutExercise(
            exerciseId: ex.id,
            exerciseName: ex.name,
            primaryMuscle: ex.primaryMuscle,
            supersetGroup: supersetGroup,
            orderIndex: _session.exercises.length + 1,
            sets: ExerciseWeightAdvisor.buildInitialSets(
              profile: profile,
              setCountOverride: 1,
            ),
          ),
        );
      }
      _session.recalculateVolume();
    });
    if (addedCount > 0) {
      _autoSaveSession();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.bgCard,
          duration: const Duration(seconds: 2),
          content: Text(
            supersetGroup != null
                ? 'Đã thêm chuỗi Superset ($addedCount bài) [$supersetGroup] với mức tạ gợi ý!'
                : 'Đã thêm Combo $addedCount bài tập với mức tạ gợi ý!',
            style: const TextStyle(color: AppColors.accentPrimary, fontWeight: FontWeight.bold),
          ),
        ),
      );
    }
  }

  void _openExercisePicker({
    int? initialTabIndex,
    ComboCategory initialComboFilter = ComboCategory.all,
  }) {
    if (_isReadOnly) return;
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final recentSessions = firestore
        .getActiveProgramCachedSessions(widget.client.id, widget.programId);
    final allHistory = firestore
        .getCachedClientSessions(widget.client.id, widget.programId);
    final latestBio = firestore.getLatestBiometrics(widget.client.id);
    final bioHistory = firestore.getCachedBiometricsHistory(widget.client.id);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ExercisePickerModal(
        currentSessionExercises: _session.exercises,
        currentSession: _session,
        recentProgramSessions: recentSessions,
        client: widget.client,
        latestBiometrics: latestBio,
        biometricsHistory: bioHistory,
        initialTabIndex: initialTabIndex,
        initialComboFilter: initialComboFilter,
        onComboSelected: _addComboExercises,
        onExerciseSelected: (Exercise selectedEx) {
          final profile = ExerciseWeightAdvisor.suggestForExercise(
            exerciseName: selectedEx.name,
            primaryMuscle: selectedEx.primaryMuscle,
            equipment: selectedEx.equipment,
            category: selectedEx.category,
            historySessions: allHistory,
            client: widget.client,
            latestBiometrics: latestBio,
            biometricsHistory: bioHistory,
            excludeSessionId: _session.id,
          );
          setState(() {
            _session.exercises.add(
              WorkoutExercise(
                exerciseId: selectedEx.id,
                exerciseName: selectedEx.name,
                primaryMuscle: selectedEx.primaryMuscle,
                orderIndex: _session.exercises.length + 1,
                sets: ExerciseWeightAdvisor.buildInitialSets(
                  profile: profile,
                  setCountOverride: 1,
                ),
              ),
            );
            _session.recalculateVolume();
          });
          _autoSaveSession();
        },
      ),
    );
  }

  Widget _buildQuickSmartActions() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        ActionChip(
          avatar: const Icon(Icons.auto_awesome, size: 15, color: AppColors.accentPrimary),
          label: const Text('Gợi ý bài tiếp', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          backgroundColor: AppColors.bgCard,
          side: BorderSide(color: AppColors.accentPrimary.withOpacity(0.5)),
          onPressed: () => _openExercisePicker(initialTabIndex: 0),
        ),
        ActionChip(
          avatar: const Icon(Icons.layers_outlined, size: 15, color: AppColors.accentSecondary),
          label: const Text('Combo Thân trên', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          backgroundColor: AppColors.bgCard,
          side: BorderSide(color: AppColors.accentSecondary.withOpacity(0.5)),
          onPressed: () => _openExercisePicker(
            initialTabIndex: 1,
            initialComboFilter: ComboCategory.upper,
          ),
        ),
        ActionChip(
          avatar: const Icon(Icons.directions_run, size: 15, color: Color(0xFF42A5F5)),
          label: const Text('Combo Thân dưới', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          backgroundColor: AppColors.bgCard,
          side: BorderSide(color: const Color(0xFF42A5F5).withOpacity(0.5)),
          onPressed: () => _openExercisePicker(
            initialTabIndex: 1,
            initialComboFilter: ComboCategory.lower,
          ),
        ),
      ],
    );
  }

  Future<void> _finishWorkout() async {
    if (_isReadOnly) return;
    HapticFeedback.heavyImpact();
    _isReviewMode = false;
    _elapsedTimer?.cancel();
    _session.durationSeconds = _elapsedSeconds;
    WorkoutSessionHelper.completeSessionSafely(_session);

    // Lưu vào Firestore
    try {
      await Provider.of<FirestoreService>(context, listen: false).updateSession(
        widget.client.id,
        widget.programId,
        _session,
      );
    } catch (e) {
      print('Sync session error: $e');
    }

    if (!mounted) return;

    // Hiển thị Dialog tổng kết buổi tập (Screen 10 preview)
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _buildSummarySheet(ctx),
    );
  }

  Widget _buildSummarySheet(BuildContext ctx) {
    int totalCompletedSets = 0;
    int totalReps = 0;

    for (final ex in _session.exercises) {
      for (final s in ex.sets) {
        if (s.isCompleted) {
          totalCompletedSets++;
          totalReps += s.reps;
        }
      }
    }

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.statusSuccess.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.emoji_events, color: AppColors.statusSuccess, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'HOÀN THÀNH BUỔI TẬP!',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textPrimary,
                        letterSpacing: 1,
                      ),
                    ),
                    Text(
                      SyncService.instance.isOnline
                          ? 'Dữ liệu đã được đồng bộ lên Cloud an toàn'
                          : 'Đã lưu an toàn vào máy (Tự đồng bộ khi có 4G/WiFi)',
                      style: TextStyle(
                        color: SyncService.instance.isOnline ? const Color(0xFF10B981) : const Color(0xFFEAB308),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // 3 Thống kê cốt lõi
          Row(
            children: [
              _summaryStatCard('TỔNG VOLUME', '${_session.totalVolumeKg.toInt()} kg', AppColors.accentPrimary),
              const SizedBox(width: 10),
              _summaryStatCard('SETS / REPS', '$totalCompletedSets / $totalReps', AppColors.accentSecondary),
              const SizedBox(width: 10),
              _summaryStatCard('THỜI LƯỢNG', _formatElapsed(_elapsedSeconds), AppColors.textPrimary),
            ],
          ),

          const SizedBox(height: 20),

          // Phân bổ nhóm cơ
          const Text(
            'PHÂN BỔ VOLUME NHÓM CƠ',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textMuted, letterSpacing: 1),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _session.muscleVolumeCount.entries.map((entry) {
              return Chip(
                backgroundColor: AppColors.bgInput,
                side: const BorderSide(color: AppColors.borderCard),
                label: Text(
                  '${entry.key}: ${entry.value} sets',
                  style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 13),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 24),

          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.accentPrimary,
              side: const BorderSide(color: AppColors.accentPrimary, width: 1.5),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProgressAnalyticsScreen(client: widget.client),
                ),
              );
            },
            icon: const Icon(Icons.bar_chart_rounded, color: AppColors.accentPrimary),
            label: const Text(
              'XEM TIẾN ĐỘ & BẢN ĐỒ CƠ BẮP',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 0.5),
            ),
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: const Text('ĐÓNG VÀ QUAY VỀ DANH SÁCH'),
          ),
        ],
      ),
    );
  }

  Widget _summaryStatCard(String title, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.bgInput,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.borderCard),
        ),
        child: Column(
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.textMuted),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    int totalCompleted = 0;
    int totalSets = 0;
    for (var ex in _session.exercises) {
      totalSets += ex.sets.length;
      totalCompleted += ex.completedSetsCount;
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _handleBackNavigation(context);
      },
      child: Scaffold(
        backgroundColor: AppColors.bgPrimary,
        appBar: AppBar(
          backgroundColor: AppColors.bgPrimary,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textPrimary, size: 20),
            tooltip: _isReadOnly ? 'Quay lại' : 'Tạm dừng / Quay lại',
            onPressed: () => _handleBackNavigation(context),
          ),
          title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.client.fullName,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              'Tuần ${_session.weekNumber} • Buổi ${_session.sessionNumber} (${_session.dayOfWeek})',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          if (_isReadOnly)
            Container(
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderCard),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock_outline_rounded, size: 14, color: AppColors.textMuted),
                  SizedBox(width: 5),
                  Text(
                    'CHỈ XEM',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 11.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            )
          else
            // Elapsed workout timer
            Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderCard),
              ),
              child: Row(
                children: [
                  const Icon(Icons.timer_outlined, size: 16, color: AppColors.accentPrimary),
                  const SizedBox(width: 6),
                  Text(
                    _formatElapsed(_elapsedSeconds),
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: AppColors.accentPrimary,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          // Sticky Top: Rest Timer & Muscle Progress
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 6.0),
            child: Column(
              children: [
                if (!_isReadOnly) ...[
                  RestTimerBar(key: _restTimerKey),
                  const SizedBox(height: 8),
                ],

                // Thanh tiến độ nhóm cơ thời gian thực
                if (_session.muscleVolumeCount.isNotEmpty)
                  SizedBox(
                    height: 30,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _session.muscleVolumeCount.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (context, i) {
                        final entry = _session.muscleVolumeCount.entries.elementAt(i);
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.bgInput,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.borderCard),
                          ),
                          child: Text(
                            '${entry.key}: ${entry.value} sets',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textMuted),
                          ),
                        );
                      },
                    ),
                  ),

                // Ghi chú HLV / Dặn dò kỹ thuật được note từ Excel
                if (_session.coachNotes.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.accentPrimary.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.accentPrimary.withOpacity(0.35)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.sticky_note_2_outlined, size: 16, color: AppColors.accentPrimary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'HLV Dặn dò: ${_session.coachNotes}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textPrimary,
                              height: 1.35,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          const Divider(color: AppColors.borderCard, height: 16),

          // Exercise Cards List
          Expanded(
            child: _session.exercises.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.fitness_center, size: 48, color: AppColors.textMuted),
                        const SizedBox(height: 12),
                        const Text(
                          'Buổi tập chưa có bài tập nào',
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                        if (!_isReadOnly) ...[
                          const SizedBox(height: 16),
                          _buildQuickSmartActions(),
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            onPressed: () => _openExercisePicker(),
                            icon: const Icon(Icons.add),
                            label: const Text('THÊM BÀI TẬP ĐẦU TIÊN'),
                          ),
                        ],
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: _isReadOnly ? _session.exercises.length : _session.exercises.length + 1,
                    itemBuilder: (context, exIdx) {
                      if (exIdx == _session.exercises.length) {
                        // Nút thêm bài tập & Gợi ý/Combo ở cuối danh sách
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12.0),
                          child: Column(
                            children: [
                              _buildQuickSmartActions(),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.bgCard,
                                    foregroundColor: AppColors.accentPrimary,
                                    side: const BorderSide(color: AppColors.accentPrimary),
                                  ),
                                  icon: const Icon(Icons.add),
                                  label: const Text('THÊM BÀI TẬP TỪ THƯ VIỆN'),
                                  onPressed: () => _openExercisePicker(),
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      final ex = _session.exercises[exIdx];
                      ExerciseWeightProfile? weightProfile;
                      if (!_isReadOnly) {
                        final firestore =
                            Provider.of<FirestoreService>(context, listen: false);
                        final allHistory = firestore.getCachedClientSessions(
                            widget.client.id, widget.programId);
                        final latestBio =
                            firestore.getLatestBiometrics(widget.client.id);
                        final bioHistory =
                            firestore.getCachedBiometricsHistory(widget.client.id);
                        weightProfile = ExerciseWeightAdvisor.suggestForExercise(
                          exerciseName: ex.exerciseName,
                          primaryMuscle: ex.primaryMuscle,
                          historySessions: allHistory,
                          client: widget.client,
                          latestBiometrics: latestBio,
                          biometricsHistory: bioHistory,
                          excludeSessionId: _session.id,
                        );
                      }
                      return ExerciseCardWidget(
                        exercise: ex,
                        readOnly: _isReadOnly,
                        weightProfile: weightProfile,
                        onApplySuggestedWeight: _isReadOnly
                            ? null
                            : (kg) => _applySuggestedWeight(exIdx, kg),
                        onAddSet: () => _addSet(exIdx),
                        onRemoveSet: (setIdx) => _removeSet(exIdx, setIdx),
                        onToggleComplete: (setIdx, done) => _toggleSetComplete(exIdx, setIdx, done),
                        onRemoveExercise: () => _removeExercise(exIdx),
                        onAdjustWeight: (setIdx, delta) => _adjustSetWeight(exIdx, setIdx, delta),
                        onAdjustReps: (setIdx, delta) => _adjustSetReps(exIdx, setIdx, delta),
                        onSelectRpe: (setIdx, rpe) => _selectRpe(exIdx, setIdx, rpe),
                        onSwapExercise: _isReadOnly ? null : () => _swapExercise(exIdx),
                      );
                    },
                  ),
          ),

          // Sticky Bottom Bar: Summary & Finish Workout / Close in readOnly
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: const BoxDecoration(
              color: AppColors.bgCard,
              border: Border(top: BorderSide(color: AppColors.borderCard, width: 1.5)),
            ),
            child: SafeArea(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'TỔNG VOLUME',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '${_session.totalVolumeKg.toInt()} kg',
                          style: const TextStyle(
                            color: AppColors.accentPrimary,
                            fontWeight: FontWeight.w900,
                            fontSize: 20,
                          ),
                        ),
                        Text(
                          'Tiến độ: $totalCompleted/$totalSets sets',
                          style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  if (_isReadOnly)
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        side: const BorderSide(color: AppColors.borderCard),
                        minimumSize: const Size(120, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'ĐÓNG',
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: 0.5),
                      ),
                    )
                  else
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accentPrimary,
                        foregroundColor: Colors.black,
                        minimumSize: const Size(140, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _finishWorkout,
                      child: const Text(
                        'HOÀN THÀNH',
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: 0.5),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
}
