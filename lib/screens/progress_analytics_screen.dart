import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/exercise_classifier.dart';
import '../core/utils/fitness_calculators.dart';
import '../core/utils/muscle_development_analyzer.dart';
import '../core/utils/training_intelligence_analyzer.dart';
import '../models/client.dart';
import '../models/biometrics.dart';
import '../models/workout_session.dart';
import '../services/firestore_service.dart';
import '../widgets/body_3d_viewer.dart';
import '../widgets/training_intelligence_widgets.dart';

class ProgressAnalyticsScreen extends StatefulWidget {
  final Client client;
  final String programId;
  final bool readOnly;
  final List<WorkoutSession>? overrideSessions;
  final List<Biometrics>? overrideBiometrics;

  const ProgressAnalyticsScreen({
    super.key,
    required this.client,
    this.programId = 'program_strength_phase3',
    this.readOnly = false,
    this.overrideSessions,
    this.overrideBiometrics,
  });

  @override
  State<ProgressAnalyticsScreen> createState() => _ProgressAnalyticsScreenState();
}

class _ProgressAnalyticsScreenState extends State<ProgressAnalyticsScreen> {
  // 0 = Cơ thể 3D, 1 = Sức mạnh 1RM, 2 = Khối lượng (Sets), 3 = Hiệu suất (Overload / Bù trừ / Mệt mỏi)
  int _activeTab = 0;

  int? _selectedBodyWeek;

  String _selectedExercise = 'High Bar Deep Squat';
  // 0: Set tạ cao nhất theo tuần, 1: 1RM theo buổi, 2: 1RM theo tuần, 3: InBody
  int _selectedScope = 0;

  // 0 = Theo buổi tập, 1 = Nhóm cơ riêng
  int _volumeViewMode = 0;
  String? _selectedVolumeSessionId;
  String _selectedVolumeMuscle = 'Tất cả';

  Stream<List<WorkoutSession>>? _sessionsStream;
  Stream<List<Biometrics>>? _biometricsStream;
  String? _currentClientId;
  String? _currentProgramId;

  List<WorkoutSession>? _lastSessions;
  List<Biometrics>? _lastBioList;
  String? _lastLatestBioId;
  double? _lastLatestBioWeight;
  double? _lastClientWeight;
  String? _lastExercise;
  int? _lastBodyWeek;
  List<String> _cachedDistinctExercises = [];
  String _cachedActiveExercise = 'High Bar Deep Squat';
  OneRmEvaluation? _cachedEval;
  _TopSetSummary? _cachedExerciseTopSet;
  BodyDevelopmentReport? _cachedBodyReport;
  BodyDevelopmentReport? _cachedOverallBodyReport;
  TrainingIntelligenceReport? _cachedIntelligenceReport;
  InBodyTrainingSynergy? _cachedInBodySynergy;
  RealPrRecord? _cachedSquatPr;
  RealPrRecord? _cachedBenchPr;
  RealPrRecord? _cachedDeadliftPr;

  @override
  void didUpdateWidget(ProgressAnalyticsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client.id != widget.client.id ||
        oldWidget.programId != widget.programId) {
      _lastSessions = null;
      _lastBioList = null;
      _lastLatestBioId = null;
      _lastLatestBioWeight = null;
      _lastClientWeight = null;
      _cachedEval = null;
      _cachedExerciseTopSet = null;
      _cachedBodyReport = null;
      _cachedOverallBodyReport = null;
      _cachedIntelligenceReport = null;
      _cachedInBodySynergy = null;
      _cachedSquatPr = null;
      _cachedBenchPr = null;
      _cachedDeadliftPr = null;
      _cachedDistinctExercises = [];
      _selectedExercise = 'High Bar Deep Squat';
      _lastExercise = null;
      _selectedBodyWeek = null;
      _lastBodyWeek = null;
      _selectedVolumeSessionId = null;
      _currentClientId = widget.client.id;
      _currentProgramId = widget.programId;
      _initStreams();
    } else if (oldWidget.overrideSessions != widget.overrideSessions ||
        oldWidget.overrideBiometrics != widget.overrideBiometrics ||
        oldWidget.readOnly != widget.readOnly) {
      _lastSessions = null;
      _lastBioList = null;
      _initStreams();
    }
  }

  void _initStreams() {
    if (widget.overrideSessions != null) {
      _sessionsStream = Stream.value(widget.overrideSessions!);
    } else {
      final firestore = Provider.of<FirestoreService>(context, listen: false);
      _sessionsStream =
          firestore.getAllClientSessionsStream(widget.client.id, widget.programId);
    }

    if (widget.overrideBiometrics != null) {
      _biometricsStream = Stream.value(widget.overrideBiometrics!);
    } else {
      final firestore = Provider.of<FirestoreService>(context, listen: false);
      _biometricsStream = firestore.getBiometricsStream(widget.client.id);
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
      _initStreams();
    }
  }

  String _fmtKg(double kg) {
    if (kg <= 0) return '--';
    return kg % 1 == 0 ? '${kg.toInt()} kg' : '${kg.toStringAsFixed(1)} kg';
  }

  void _updateAnalyticsCacheIfNeeded({
    required List<WorkoutSession> sessions,
    required List<Biometrics> biometricsList,
    required Biometrics? latestBio,
    required Biometrics? prevBio,
    required double clientWeight,
  }) {
    final bool sessionsChanged =
        !identical(_lastSessions, sessions) || _lastSessions?.length != sessions.length;
    final bool bioChanged = !identical(_lastBioList, biometricsList) ||
        _lastBioList?.length != biometricsList.length ||
        _lastLatestBioId != latestBio?.id ||
        _lastLatestBioWeight != latestBio?.weight ||
        _lastClientWeight != clientWeight;

    if (sessionsChanged || _cachedDistinctExercises.isEmpty) {
      final Map<String, String> distinctByCanonical = {};
      for (final s in sessions) {
        for (final ex in s.exercises) {
          if (ex.exerciseName.trim().isNotEmpty) {
            final cleaned = ExerciseClassifier.cleanExerciseName(ex.exerciseName);
            final canonical = ExerciseClassifier.canonicalExerciseKey(cleaned);
            if (canonical.isNotEmpty && !distinctByCanonical.containsKey(canonical)) {
              distinctByCanonical[canonical] = cleaned;
            }
          }
        }
      }
      _cachedDistinctExercises = distinctByCanonical.isNotEmpty
          ? (distinctByCanonical.values.toList()..sort())
          : [
              'High Bar Deep Squat',
              'Barbell Bench Press',
              'Romanian Deadlift',
              'Lat Pulldown',
            ];

      _cachedSquatPr = _calculateLiftMaxSetPr(sessions, 'squat');
      _cachedBenchPr = _calculateLiftMaxSetPr(sessions, 'bench');
      _cachedDeadliftPr = _calculateLiftMaxSetPr(sessions, 'deadlift');
    }

    final normalizedSelected = ExerciseClassifier.cleanExerciseName(_selectedExercise);
    final activeExercise = _cachedDistinctExercises.contains(_selectedExercise)
        ? _selectedExercise
        : (_cachedDistinctExercises.contains(normalizedSelected)
            ? normalizedSelected
            : _cachedDistinctExercises.first);
    _cachedActiveExercise = activeExercise;

    final bool exerciseChanged = _lastExercise != activeExercise;
    if (sessionsChanged ||
        bioChanged ||
        exerciseChanged ||
        _cachedEval == null ||
        _cachedExerciseTopSet == null) {
      _cachedEval = FitnessCalculators.evaluate1RmProgression(
        exerciseName: activeExercise,
        sessions: sessions,
        latestBiometrics: latestBio,
        previousBiometrics: prevBio,
        biometricsHistory: biometricsList,
        client: widget.client,
        clientWeight: clientWeight,
      );
      _cachedExerciseTopSet = _computeExerciseTopSetSummary(sessions, activeExercise);
    }

    final bool bodyWeekChanged = _lastBodyWeek != _selectedBodyWeek;
    if (sessionsChanged || bodyWeekChanged || _cachedBodyReport == null) {
      _cachedBodyReport = MuscleDevelopmentAnalyzer.evaluate(
        sessions: sessions,
        selectedWeek: _selectedBodyWeek,
      );
    }

    if (sessionsChanged ||
        bioChanged ||
        _cachedOverallBodyReport == null ||
        _cachedIntelligenceReport == null) {
      final overallBodyReport = _selectedBodyWeek == null
          ? _cachedBodyReport!
          : MuscleDevelopmentAnalyzer.evaluate(
              sessions: sessions,
              selectedWeek: null,
            );
      _cachedOverallBodyReport = overallBodyReport;
      _cachedIntelligenceReport = TrainingIntelligenceAnalyzer.evaluate(
        sessions: sessions,
        bodyReport: overallBodyReport,
        client: widget.client,
        latestBiometrics: latestBio,
        biometricsHistory: biometricsList,
      );
    }

    if (sessionsChanged || bioChanged || _cachedInBodySynergy == null) {
      _cachedInBodySynergy = latestBio != null
          ? TrainingIntelligenceAnalyzer.evaluateInBodySynergy(
              training: _cachedIntelligenceReport!,
              latest: latestBio,
              previous: prevBio,
              client: widget.client,
              bodyReport: _cachedOverallBodyReport,
            )
          : null;
    }

    _lastSessions = sessions;
    _lastBioList = biometricsList;
    _lastLatestBioId = latestBio?.id;
    _lastLatestBioWeight = latestBio?.weight;
    _lastClientWeight = clientWeight;
    _lastExercise = activeExercise;
    _lastBodyWeek = _selectedBodyWeek;
  }

  /// Tính chính xác khối lượng tạ của Set đi được cao nhất ở tuần nào cho bài tập đang chọn
  _TopSetSummary _computeExerciseTopSetSummary(
      List<WorkoutSession> sessions, String targetEx) {
    final sorted = List<WorkoutSession>.from(sessions)
      ..sort((a, b) {
        final w = a.weekNumber.compareTo(b.weekNumber);
        return w != 0 ? w : a.sessionNumber.compareTo(b.sessionNumber);
      });

    double maxWeight = 0.0;
    int maxReps = 0;
    int bestWeek = 1;
    double firstWeight = 0.0;
    int firstWeek = 1;
    bool hasAny = false;
    final Map<int, double> weeklyMaxSetMap = {};

    for (final s in sorted) {
      for (final ex in s.exercises) {
        if (FitnessCalculators.isExerciseMatch(ex.exerciseName, targetEx)) {
          for (final st in ex.sets) {
            final isDone = st.isCompleted || s.status == SessionStatus.completed;
            if (isDone &&
                st.weightKg > 0 &&
                st.weightKg <= 400 &&
                st.reps > 0 &&
                st.reps <= 50) {
              if (!hasAny) {
                firstWeight = st.weightKg;
                firstWeek = s.weekNumber;
                hasAny = true;
              }
              if (st.weightKg > maxWeight ||
                  (st.weightKg == maxWeight && st.reps > maxReps)) {
                maxWeight = st.weightKg;
                maxReps = st.reps;
                bestWeek = s.weekNumber;
              }
              final prevW = weeklyMaxSetMap[s.weekNumber] ?? 0.0;
              if (st.weightKg > prevW) {
                weeklyMaxSetMap[s.weekNumber] = st.weightKg;
              }
            }
          }
        }
      }
    }

    final weeks = weeklyMaxSetMap.keys.toList()..sort();
    final weeklySetPoints = [
      for (final w in weeks)
        OneRmHistoryPoint(
          label: 'T$w',
          oneRm: weeklyMaxSetMap[w]!,
          date: DateTime.now(),
        ),
    ];

    return _TopSetSummary(
      hasData: hasAny,
      maxSetWeightKg: maxWeight,
      maxSetReps: maxReps,
      bestWeek: bestWeek,
      firstSetWeightKg: firstWeight,
      firstWeek: firstWeek,
      weeklyMaxSetPoints: weeklySetPoints,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: AppBar(
        title: Text(
          '${widget.client.fullName} • TIẾN ĐỘ',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync_rounded, color: AppColors.accentPrimary),
            tooltip: 'Làm mới dữ liệu',
            onPressed: () async {
              final firestore = Provider.of<FirestoreService>(context, listen: false);
              await firestore.refreshProgramSessions(
                  widget.client.id, widget.programId);
              await firestore.refreshBiometrics(widget.client.id);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('✓ Đã đồng bộ dữ liệu tiến độ mới nhất!'),
                    duration: Duration(seconds: 1),
                    backgroundColor: AppColors.bgCard,
                  ),
                );
              }
            },
          ),
        ],
      ),
      body: StreamBuilder<List<WorkoutSession>>(
        stream: _sessionsStream,
        builder: (context, sessionSnap) {
          return StreamBuilder<List<Biometrics>>(
            stream: _biometricsStream,
            builder: (context, bioSnap) {
              final sessions = sessionSnap.data ?? [];
              final biometricsList = bioSnap.data ?? [];
              final latestBio = biometricsList.isNotEmpty ? biometricsList.first : null;
              final prevBio = biometricsList.length > 1 ? biometricsList[1] : null;
              final clientWeight = (latestBio?.weight != null && latestBio!.weight > 0)
                  ? latestBio.weight
                  : (widget.client.weight ?? 0.0);

              _updateAnalyticsCacheIfNeeded(
                sessions: sessions,
                biometricsList: biometricsList,
                latestBio: latestBio,
                prevBio: prevBio,
                clientWeight: clientWeight,
              );

              final activeExercise = _cachedActiveExercise;
              final eval = _cachedEval!;
              final topSet = _cachedExerciseTopSet!;
              final bodyReport = _cachedBodyReport!;
              final intelligenceReport = _cachedIntelligenceReport!;
              final inBodySynergy = _cachedInBodySynergy;
              final squatPr = _cachedSquatPr!;
              final benchPr = _cachedBenchPr!;
              final deadliftPr = _cachedDeadliftPr!;

              return RefreshIndicator(
                color: AppColors.accentPrimary,
                backgroundColor: AppColors.bgCard,
                onRefresh: () async {
                  final firestore = Provider.of<FirestoreService>(context, listen: false);
                  await firestore.refreshProgramSessions(
                      widget.client.id, widget.programId);
                  await firestore.refreshBiometrics(widget.client.id);
                },
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildTopModeSwitch(),
                      const SizedBox(height: 14),

                      if (_activeTab == 0) ...[
                        Body3DDevelopmentView(
                          report: bodyReport,
                          onWeekChanged: (week) {
                            setState(() => _selectedBodyWeek = week);
                          },
                          onInspectExercise1Rm: (exName) {
                            setState(() {
                              _selectedExercise = exName;
                              _activeTab = 1;
                            });
                          },
                        ),
                        if (intelligenceReport.hasTrainingData) ...[
                          const SizedBox(height: 12),
                          ProgressCompensationBridgeCard(
                            report: intelligenceReport,
                            onOpenPerformanceTab: () =>
                                setState(() => _activeTab = 3),
                          ),
                        ],
                      ] else if (_activeTab == 1)
                        _buildCleanOneRmSection(
                          eval: eval,
                          topSet: topSet,
                          activeExercise: activeExercise,
                          latestBio: latestBio,
                          intelligenceReport: intelligenceReport,
                          inBodySynergy: inBodySynergy,
                          squatPr: squatPr,
                          benchPr: benchPr,
                          deadliftPr: deadliftPr,
                        )
                      else if (_activeTab == 2)
                        _buildVolumeAnalyticsCard(
                          sessions,
                          intelligenceReport: intelligenceReport,
                        )
                      else
                        TrainingIntelligenceDashboardView(
                          report: intelligenceReport,
                          inBodySynergy: inBodySynergy,
                          onInspectExercise1Rm: (exName) {
                            setState(() {
                              _selectedExercise = exName;
                              _activeTab = 1;
                            });
                          },
                        ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildTopModeSwitch() {
    const tabs = [
      (Icons.accessibility_new_rounded, '3D'),
      (Icons.trending_up_rounded, '1RM'),
      (Icons.fitness_center_rounded, 'Sets'),
      (Icons.psychology_rounded, 'Hiệu suất'),
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF141821),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Row(
        children: List.generate(tabs.length, (idx) {
          final isSel = _activeTab == idx;
          return Expanded(
            child: InkWell(
              onTap: () => setState(() => _activeTab = idx),
              borderRadius: BorderRadius.circular(999),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                decoration: BoxDecoration(
                  color: isSel ? AppColors.accentPrimary : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      tabs[idx].$1,
                      size: 14,
                      color: isSel ? Colors.black : AppColors.textMuted,
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        tabs[idx].$2,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isSel ? FontWeight.w900 : FontWeight.w600,
                          color: isSel ? Colors.black : AppColors.textMuted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ===========================================================================
  // TAB 2: SỨC MẠNH & KỶ LỤC SET TẠ CAO NHẤT THEO TUẦN
  // ===========================================================================
  Widget _buildCleanOneRmSection({
    required OneRmEvaluation eval,
    required _TopSetSummary topSet,
    required String activeExercise,
    required Biometrics? latestBio,
    required TrainingIntelligenceReport intelligenceReport,
    required InBodyTrainingSynergy? inBodySynergy,
    required RealPrRecord squatPr,
    required RealPrRecord benchPr,
    required RealPrRecord deadliftPr,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildExerciseSelector(_cachedDistinctExercises, activeExercise),
        const SizedBox(height: 12),
        _buildTopSetAndOneRmKpis(eval, topSet),
        if (intelligenceReport.hasTrainingData) ...[
          const SizedBox(height: 12),
          OneRmScienceBridgeCard(
            exerciseName: activeExercise,
            report: intelligenceReport,
            inBodySynergy: inBodySynergy,
            onOpenPerformanceTab: () => setState(() => _activeTab = 3),
          ),
        ],
        const SizedBox(height: 14),
        _buildCompactScopePills(),
        const SizedBox(height: 12),
        _buildDynamicChartCard(eval, topSet, activeExercise),
        if (_selectedScope == 3 && latestBio != null) ...[
          const SizedBox(height: 12),
          _buildCompactInBodyStrip(eval, latestBio),
        ],
        const SizedBox(height: 18),
        _buildPrHallOfFame(squatPr, benchPr, deadliftPr),
      ],
    );
  }

  Widget _buildExerciseSelector(
      List<String> availableExercises, String activeExercise) {
    final effectiveExercise = availableExercises.contains(activeExercise)
        ? activeExercise
        : (availableExercises.isNotEmpty ? availableExercises.first : '');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF141821),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Row(
        children: [
          const Icon(Icons.fitness_center_rounded,
              color: AppColors.accentPrimary, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: effectiveExercise.isNotEmpty ? effectiveExercise : null,
                isExpanded: true,
                dropdownColor: AppColors.bgCard,
                icon: const Icon(Icons.keyboard_arrow_down_rounded,
                    color: AppColors.accentPrimary),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                ),
                items: availableExercises
                    .map((e) => DropdownMenuItem(
                          value: e,
                          child: Text(e, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ))
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedExercise = val);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 3 KPI thực tế: Mức tạ Set cao nhất + Đạt ở Tuần nào + Mức tăng tạ thực tế
  Widget _buildTopSetAndOneRmKpis(OneRmEvaluation eval, _TopSetSummary topSet) {
    final diffKg = topSet.maxSetWeightKg - topSet.firstSetWeightKg;
    return Row(
      children: [
        _kpiTile(
          label: 'Set tạ cao nhất',
          value: topSet.hasData ? _fmtKg(topSet.maxSetWeightKg) : '--',
          sub: topSet.hasData
              ? '× ${topSet.maxSetReps} reps • Tuần ${topSet.bestWeek}'
              : 'Chờ buổi tập',
          color: AppColors.accentPrimary,
        ),
        const SizedBox(width: 8),
        _kpiTile(
          label: 'Tăng tạ so gốc',
          value: !topSet.hasData
              ? '--'
              : '${diffKg >= 0 ? "+" : ""}${diffKg % 1 == 0 ? diffKg.toInt() : diffKg.toStringAsFixed(1)} kg',
          sub: !topSet.hasData
              ? 'Chưa tích luỹ'
              : 'Gốc ${_fmtKg(topSet.firstSetWeightKg)} (T${topSet.firstWeek})',
          color: const Color(0xFF38BDF8),
        ),
        const SizedBox(width: 8),
        _kpiTile(
          label: '1RM ước tính',
          value: eval.hasRealData ? '${eval.current1Rm.toStringAsFixed(1)} kg' : '--',
          sub: eval.hasRealData
              ? '+${eval.weeklyVelocityKg.toStringAsFixed(1)} kg/tuần'
              : 'Epley • Brzycki',
          color: const Color(0xFF10B981),
        ),
      ],
    );
  }

  Widget _kpiTile({
    required String label,
    required String value,
    required String sub,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        decoration: BoxDecoration(
          color: const Color(0xFF141821),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.28)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              sub,
              style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactScopePills() {
    const labels = ['Tạ Set / tuần', '1RM / buổi', '1RM / tuần', 'InBody'];
    return Row(
      children: List.generate(labels.length, (idx) {
        final isSel = _selectedScope == idx;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: idx < labels.length - 1 ? 6 : 0),
            child: InkWell(
              onTap: () => setState(() => _selectedScope = idx),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isSel
                      ? const Color(0xFF38BDF8).withOpacity(0.18)
                      : const Color(0xFF141821),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSel
                        ? const Color(0xFF38BDF8)
                        : Colors.white.withOpacity(0.07),
                  ),
                ),
                alignment: Alignment.center,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    labels[idx],
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                      color: isSel ? const Color(0xFF7DD3FC) : AppColors.textMuted,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildDynamicChartCard(
      OneRmEvaluation eval, _TopSetSummary topSet, String activeExercise) {
    List<OneRmHistoryPoint> pointsToDisplay;
    Color chartColor;
    String chartTitle;

    if (_selectedScope == 0) {
      pointsToDisplay = topSet.weeklyMaxSetPoints;
      chartColor = AppColors.accentPrimary;
      chartTitle = topSet.hasData
          ? 'Mức tạ Set cao nhất theo tuần (Đỉnh: ${_fmtKg(topSet.maxSetWeightKg)} tại Tuần ${topSet.bestWeek})'
          : 'Mức tạ Set cao nhất theo từng tuần';
    } else if (_selectedScope == 1) {
      pointsToDisplay = eval.sessionHistory;
      chartColor = const Color(0xFF38BDF8);
      chartTitle = 'Ước tính 1RM qua từng buổi';
    } else if (_selectedScope == 2) {
      pointsToDisplay = eval.weeklyHistory;
      chartColor = const Color(0xFF10B981);
      chartTitle = 'Đỉnh 1RM theo từng tuần';
    } else {
      pointsToDisplay = topSet.weeklyMaxSetPoints;
      chartColor = AppColors.accentSecondary;
      chartTitle = 'Đối chiếu mức tạ Set cao nhất & Cơ xương SMM';
    }

    if (pointsToDisplay.isEmpty) {
      return Container(
        height: 190,
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFF141821),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withOpacity(0.07)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.show_chart_rounded, color: AppColors.textMuted, size: 28),
            const SizedBox(height: 8),
            Text(
              'Chưa có hiệp hoàn thành cho $activeExercise',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    final spots = <FlSpot>[
      for (int i = 0; i < pointsToDisplay.length; i++)
        FlSpot(i.toDouble(), pointsToDisplay[i].oneRm),
    ];

    final values = pointsToDisplay.map((p) => p.oneRm).toList();
    final double rawMin = values.reduce((a, b) => a < b ? a : b);
    final double rawMax = values.reduce((a, b) => a > b ? a : b);
    final double rawSpread = rawMax - rawMin;
    final double yInterval = rawSpread <= 25
        ? 10.0
        : (rawSpread <= 60 ? 20.0 : (rawSpread <= 140 ? 25.0 : 50.0));

    double calculatedMinY =
        ((rawMin - (yInterval * 0.45)) / yInterval).floor() * yInterval;
    double calculatedMaxY =
        ((rawMax + (yInterval * 0.45)) / yInterval).ceil() * yInterval;
    if (calculatedMaxY - calculatedMinY < yInterval * 2) {
      calculatedMaxY += yInterval;
    }

    final double minY = calculatedMinY.clamp(0.0, 500.0);
    final double maxY = calculatedMaxY.clamp(minY + (yInterval * 2), 500.0);

    final double minXVal = pointsToDisplay.length == 1 ? -0.7 : 0.0;
    final double maxXVal =
        pointsToDisplay.length == 1 ? 0.7 : (pointsToDisplay.length - 1).toDouble();

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF141821),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            chartTitle,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 205,
            child: LineChart(
              LineChartData(
                minX: minXVal,
                maxX: maxXVal,
                minY: minY,
                maxY: maxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: Colors.white.withOpacity(0.06),
                    strokeWidth: 1,
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles:
                      const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles:
                      const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 36,
                      interval: yInterval,
                      getTitlesWidget: (val, meta) {
                        if (val < minY - 0.01 || val > maxY + 0.01) {
                          return const SizedBox.shrink();
                        }
                        return SideTitleWidget(
                          meta: meta,
                          space: 6,
                          child: Text(
                            val.toInt().toString(),
                            style: const TextStyle(
                                color: AppColors.textMuted, fontSize: 10),
                          ),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      interval: 1,
                      getTitlesWidget: (val, meta) {
                        final idx = val.toInt();
                        final totalPoints = pointsToDisplay.length;
                        if (idx >= 0 &&
                            idx < totalPoints &&
                            (val - idx).abs() < 0.1) {
                          final visibleIndices = <int>{};
                          final int maxTicks = totalPoints <= 6 ? totalPoints : 5;
                          if (totalPoints > 1) {
                            final tickInterval = (totalPoints - 1) / (maxTicks - 1);
                            for (int i = 0; i < maxTicks; i++) {
                              visibleIndices.add(
                                  (i * tickInterval).round().clamp(0, totalPoints - 1));
                            }
                          } else {
                            visibleIndices.add(0);
                          }
                          if (!visibleIndices.contains(idx)) {
                            return const SizedBox.shrink();
                          }
                          final point = pointsToDisplay[idx];
                          return SideTitleWidget(
                            meta: meta,
                            space: 6,
                            child: Text(
                              point.label,
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 9.5,
                              ),
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: spots.length > 1,
                    color: chartColor,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      color: chartColor.withOpacity(0.12),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactInBodyStrip(OneRmEvaluation eval, Biometrics bio) {
    return Row(
      children: [
        _kpiTile(
          label: 'Thể trọng',
          value: '${bio.weight.toStringAsFixed(1)} kg',
          sub: eval.strengthTier,
          color: Colors.white,
        ),
        const SizedBox(width: 8),
        _kpiTile(
          label: 'Cơ xương SMM',
          value: bio.skeletalMuscleMass != null
              ? '${bio.skeletalMuscleMass!.toStringAsFixed(1)} kg'
              : '--',
          sub: 'RSI ${eval.relativeStrengthRatio.toStringAsFixed(2)}x',
          color: const Color(0xFF38BDF8),
        ),
        const SizedBox(width: 8),
        _kpiTile(
          label: 'Hiệu suất NME',
          value: eval.neuromuscularEfficiency > 0
              ? '${eval.neuromuscularEfficiency.toStringAsFixed(2)}x'
              : '--',
          sub: '1RM / SMM',
          color: const Color(0xFF10B981),
        ),
      ],
    );
  }

  /// Kỷ lục cá nhân (PR): Hiển thị chính xác MỨC TẠ CAO NHẤT CỦA SET ĐÃ ĐI ĐƯỢC + SỐ REPS + TUẦN ĐẠT KỶ LỤC
  Widget _buildPrHallOfFame(
    RealPrRecord squatPr,
    RealPrRecord benchPr,
    RealPrRecord deadliftPr,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'KỶ LỤC SET TẠ CAO NHẤT (PR THỰC TẾ)',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w900,
            color: AppColors.textMuted,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _prCardDynamic('SQUAT', squatPr, AppColors.accentPrimary),
            const SizedBox(width: 8),
            _prCardDynamic('BENCH', benchPr, const Color(0xFF38BDF8)),
            const SizedBox(width: 8),
            _prCardDynamic('DEADLIFT', deadliftPr, const Color(0xFF10B981)),
          ],
        ),
      ],
    );
  }

  /// Tính kỷ lục dựa trên Set có khối lượng tạ (weightKg) cao nhất đã thực hiện
  RealPrRecord _calculateLiftMaxSetPr(List<WorkoutSession> sessions, String keyword) {
    final sorted = List<WorkoutSession>.from(sessions)
      ..sort((a, b) => (a.weekNumber * 10 + a.sessionNumber)
          .compareTo(b.weekNumber * 10 + b.sessionNumber));

    double maxWeight = 0.0;
    int bestReps = 0;
    int bestWeek = 1;
    bool hasRecord = false;

    for (final s in sorted) {
      for (final ex in s.exercises) {
        final lower = ex.exerciseName.toLowerCase();
        final matched = lower.contains(keyword.toLowerCase()) ||
            (keyword == 'deadlift' && (lower == 'dl' || lower.startsWith('dl ') || lower.contains('rdl')));
        if (matched) {
          for (final st in ex.sets) {
            final isDone = st.isCompleted || s.status == SessionStatus.completed;
            if (isDone &&
                st.weightKg > 0 &&
                st.weightKg <= 400 &&
                st.reps > 0 &&
                st.reps <= 50) {
              hasRecord = true;
              if (st.weightKg > maxWeight ||
                  (st.weightKg == maxWeight && st.reps > bestReps)) {
                maxWeight = st.weightKg;
                bestReps = st.reps;
                bestWeek = s.weekNumber;
              }
            }
          }
        }
      }
    }

    if (!hasRecord) {
      return const RealPrRecord(
        maxSetWeightKg: 0.0,
        reps: 0,
        weekNumber: 0,
        hasRecord: false,
      );
    }
    return RealPrRecord(
      maxSetWeightKg: maxWeight,
      reps: bestReps,
      weekNumber: bestWeek,
      hasRecord: true,
    );
  }

  Widget _prCardDynamic(String lift, RealPrRecord pr, Color color) {
    final valueStr = pr.hasRecord ? _fmtKg(pr.maxSetWeightKg) : '--';
    final subStr =
        pr.hasRecord ? '× ${pr.reps} reps • Tuần ${pr.weekNumber}' : 'Chưa tập';

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF141821),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.28)),
        ),
        child: Column(
          children: [
            Text(
              lift,
              style: const TextStyle(
                  fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.textMuted),
            ),
            const SizedBox(height: 5),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                valueStr,
                style: TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w900, color: color),
              ),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                subStr,
                style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // TAB 3: MỨC TẠ SET CAO NHẤT & SỐ SETS (THEO BUỔI TẬP HOẶC NHÓM CƠ RIÊNG)
  // Đã thay hoàn toàn con số cộng dồn vĩ mô bằng Mức tạ Set cao nhất & Tuần đạt đỉnh!
  // ===========================================================================
  Widget _buildVolumeAnalyticsCard(
    List<WorkoutSession> sessions, {
    TrainingIntelligenceReport? intelligenceReport,
  }) {
    if (sessions.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF141821),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withOpacity(0.07)),
        ),
        child: const Center(
          child: Text(
            'Chưa có dữ liệu buổi tập nào.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13),
          ),
        ),
      );
    }

    final sortedSessions = List<WorkoutSession>.from(sessions)
      ..sort((a, b) {
        if (a.weekNumber != b.weekNumber) return a.weekNumber.compareTo(b.weekNumber);
        return a.sessionNumber.compareTo(b.sessionNumber);
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (intelligenceReport != null && intelligenceReport.hasTrainingData) ...[
          WeeklyAcwrLoadStrip(
            fatigue: intelligenceReport.fatigue,
            onOpenPerformanceTab: () => setState(() => _activeTab = 3),
          ),
          const SizedBox(height: 12),
        ],
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF141821),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withOpacity(0.07)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: const Color(0xFF0E1118),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildVolumeModeTab(
                    title: 'Theo buổi tập',
                    icon: Icons.fitness_center_rounded,
                    isSelected: _volumeViewMode == 0,
                    onTap: () => setState(() => _volumeViewMode = 0),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _buildVolumeModeTab(
                    title: 'Nhóm cơ riêng',
                    icon: Icons.pie_chart_outline_rounded,
                    isSelected: _volumeViewMode == 1,
                    onTap: () => setState(() => _volumeViewMode = 1),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_volumeViewMode == 0)
            _buildSessionVolumeView(sortedSessions)
          else
            _buildMuscleGroupVolumeView(sortedSessions),
        ],
      ),
    ),
      ],
    );
  }

  Widget _buildVolumeModeTab({
    required String title,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF1C2331) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: isSelected
              ? Border.all(color: const Color(0xFF38BDF8).withOpacity(0.45))
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? const Color(0xFF38BDF8) : AppColors.textMuted,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected ? Colors.white : AppColors.textMuted,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSessionVolumeView(List<WorkoutSession> sortedSessions) {
    final effectiveSession = _resolveSelectedSession(sortedSessions);
    final detail = _computeSessionVolumeDetail(effectiveSession);
    final currentIndex = sortedSessions.indexWhere((s) => s.id == effectiveSession.id);
    final hasPrev = currentIndex > 0;
    final hasNext = currentIndex >= 0 && currentIndex < sortedSessions.length - 1;
    final isDone = effectiveSession.status == SessionStatus.completed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF1B2230),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left, size: 22),
                color: hasPrev
                    ? AppColors.accentPrimary
                    : AppColors.textMuted.withOpacity(0.3),
                onPressed: hasPrev
                    ? () => setState(() =>
                        _selectedVolumeSessionId = sortedSessions[currentIndex - 1].id)
                    : null,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
              ),
              Expanded(
                child: InkWell(
                  onTap: () => _showSessionPickerModal(
                      context, sortedSessions, effectiveSession.id),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (isDone) ...[
                          const Icon(Icons.check_circle,
                              size: 14, color: AppColors.statusSuccess),
                          const SizedBox(width: 5),
                        ],
                        Flexible(
                          child: Text(
                            'Tuần ${effectiveSession.weekNumber} • Buổi ${effectiveSession.sessionNumber} (${effectiveSession.dayOfWeek})',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.arrow_drop_down,
                            color: AppColors.accentPrimary, size: 18),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right, size: 22),
                color: hasNext
                    ? AppColors.accentPrimary
                    : AppColors.textMuted.withOpacity(0.3),
                onPressed: hasNext
                    ? () => setState(() =>
                        _selectedVolumeSessionId = sortedSessions[currentIndex + 1].id)
                    : null,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildVolumeMetricTile(
                label: 'Set tạ cao nhất buổi',
                value: detail.maxSetWeightKg > 0
                    ? '${_fmtKg(detail.maxSetWeightKg)} × ${detail.maxSetReps}'
                    : '--',
                valueColor: AppColors.accentPrimary,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildVolumeMetricTile(
                label: 'Sets hoàn thành',
                value: '${detail.completedSets}/${detail.totalSets}',
                valueColor: const Color(0xFF38BDF8),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildVolumeMetricTile(
                label: 'Số bài tập',
                value: '${detail.exercises.length} bài',
                valueColor: Colors.white,
              ),
            ),
          ],
        ),
        if (detail.exercises.isNotEmpty) ...[
          const SizedBox(height: 14),
          ...detail.exercises.map((ex) {
            final mColor = _getMuscleColor(ex.primaryMuscle);
            final maxLabel = ex.maxWeightKg > 0
                ? '${_fmtKg(ex.maxWeightKg)} × ${ex.maxWeightReps}'
                : '--';
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF1B2230),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Container(
                    width: 4,
                    height: 24,
                    decoration: BoxDecoration(
                      color: mColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ex.exerciseName,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${ex.primaryMuscle} • ${ex.completedSets}/${ex.totalSets} sets',
                          style: const TextStyle(
                              fontSize: 10.5, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text(
                        'Set cao nhất',
                        style: TextStyle(fontSize: 9, color: AppColors.textMuted),
                      ),
                      Text(
                        maxLabel,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: AppColors.accentPrimary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _buildMuscleGroupVolumeView(List<WorkoutSession> sortedSessions) {
    final aggregates = _computeMuscleVolumeAggregates(sortedSessions);
    const muscleList = ['Tất cả', 'Chân', 'Ngực', 'Lưng', 'Vai', 'Tay', 'Bụng'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 32,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: muscleList.map((m) {
              final isSel = _selectedVolumeMuscle == m;
              final mColor =
                  m == 'Tất cả' ? AppColors.accentPrimary : _getMuscleColor(m);
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: InkWell(
                  onTap: () => setState(() => _selectedVolumeMuscle = m),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isSel ? mColor.withOpacity(0.2) : const Color(0xFF1B2230),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: isSel ? mColor : Colors.white.withOpacity(0.06),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      m,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                        color: isSel ? mColor : AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        if (_selectedVolumeMuscle == 'Tất cả')
          _buildAllMusclesOverview(aggregates)
        else
          _buildSingleMuscleDeepDive(aggregates[_selectedVolumeMuscle]),
      ],
    );
  }

  Widget _buildAllMusclesOverview(Map<String, _MuscleVolumeAggregate> aggregates) {
    const maxWeeklySets = 20.0;
    return Column(
      children: ['Chân', 'Ngực', 'Lưng', 'Vai', 'Tay', 'Bụng'].map((m) {
        final agg = aggregates[m];
        final setsPerWeek = agg?.averageSetsPerWeek ?? 0.0;
        final mColor = _getMuscleColor(m);
        final progress = (setsPerWeek / maxWeeklySets).clamp(0.0, 1.0);
        final topText = (agg != null && agg.maxSetWeightKg > 0)
            ? 'Đỉnh ${_fmtKg(agg.maxSetWeightKg)} (Tuần ${agg.maxSetWeek}) • ${setsPerWeek.toStringAsFixed(1)}s/w'
            : '${setsPerWeek.toStringAsFixed(1)} sets/tuần';

        return InkWell(
          onTap: () => setState(() => _selectedVolumeMuscle = m),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration:
                              BoxDecoration(color: mColor, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          m,
                          style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.white),
                        ),
                      ],
                    ),
                    Flexible(
                      child: Text(
                        topText,
                        style: TextStyle(
                          fontSize: 11.2,
                          fontWeight: FontWeight.w700,
                          color: (agg?.maxSetWeightKg ?? 0) > 0
                              ? AppColors.accentPrimary
                              : AppColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: const Color(0xFF1B2230),
                    valueColor: AlwaysStoppedAnimation<Color>(mColor),
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSingleMuscleDeepDive(_MuscleVolumeAggregate? agg) {
    if (agg == null) return const SizedBox.shrink();
    final mColor = _getMuscleColor(agg.muscleName);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _buildVolumeMetricTile(
                label: 'Set tạ cao nhất',
                value: agg.maxSetWeightKg > 0
                    ? '${_fmtKg(agg.maxSetWeightKg)} × ${agg.maxSetReps}'
                    : '--',
                valueColor: AppColors.accentPrimary,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildVolumeMetricTile(
                label: 'Đạt ở tuần',
                value: agg.maxSetWeightKg > 0 ? 'Tuần ${agg.maxSetWeek}' : '--',
                valueColor: mColor,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildVolumeMetricTile(
                label: 'Trung bình / tuần',
                value: '${agg.averageSetsPerWeek.toStringAsFixed(1)} sets',
                valueColor: Colors.white,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...agg.contributingExercises.map((ex) {
          final maxStr = ex.maxWeightKg > 0
              ? '${_fmtKg(ex.maxWeightKg)} × ${ex.maxWeightReps} • Tuần ${ex.maxWeightWeek}'
              : '--';
          return Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF1B2230),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ex.exerciseName,
                        style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.white),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${ex.completedSets} sets đã tập',
                        style: const TextStyle(
                            fontSize: 10.5, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'Set cao nhất',
                      style: TextStyle(fontSize: 9, color: AppColors.textMuted),
                    ),
                    Text(
                      maxStr,
                      style: TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w900, color: mColor),
                    ),
                  ],
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildVolumeMetricTile({
    required String label,
    required String value,
    required Color valueColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1B2230),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 9.5, color: AppColors.textMuted),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w900, color: valueColor),
            ),
          ),
        ],
      ),
    );
  }

  void _showSessionPickerModal(BuildContext context,
      List<WorkoutSession> sortedSessions, String selectedId) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderCard,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: sortedSessions.length,
                  separatorBuilder: (_, __) =>
                      const Divider(height: 1, color: AppColors.borderCard),
                  itemBuilder: (ctx, idx) {
                    final s = sortedSessions[idx];
                    final isSel = s.id == selectedId;
                    final vol = _computeSessionVolumeDetail(s);
                    return ListTile(
                      dense: true,
                      title: Text(
                        'Tuần ${s.weekNumber} • Buổi ${s.sessionNumber} (${s.dayOfWeek})',
                        style: TextStyle(
                          fontWeight: isSel ? FontWeight.w900 : FontWeight.w600,
                          color: isSel ? AppColors.accentPrimary : Colors.white,
                        ),
                      ),
                      trailing: Text(
                        vol.maxSetWeightKg > 0
                            ? 'Đỉnh ${_fmtKg(vol.maxSetWeightKg)}'
                            : '${vol.completedSets} sets',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF38BDF8)),
                      ),
                      onTap: () {
                        setState(() => _selectedVolumeSessionId = s.id);
                        Navigator.pop(ctx);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  WorkoutSession _resolveSelectedSession(List<WorkoutSession> sortedSessions) {
    if (_selectedVolumeSessionId != null) {
      return sortedSessions.firstWhere(
        (s) => s.id == _selectedVolumeSessionId,
        orElse: () => sortedSessions.last,
      );
    }
    final withData = sortedSessions
        .where((s) =>
            s.status == SessionStatus.completed ||
            s.exercises
                .any((ex) => ex.sets.any((st) => st.isCompleted || st.weightKg > 0)))
        .toList();
    return withData.isNotEmpty ? withData.last : sortedSessions.first;
  }

  _SessionVolumeDetail _computeSessionVolumeDetail(WorkoutSession s) {
    double sMaxWeight = 0.0;
    int sMaxReps = 0;
    int sCompletedSets = 0;
    int sTotalSets = 0;
    final List<_ExerciseVolumeDetail> exerciseList = [];

    for (final ex in s.exercises) {
      final muscle = _normalizeMuscle(ex.primaryMuscle, ex.exerciseName);
      int exCompleted = 0;
      double exMaxWeight = 0.0;
      int exMaxReps = 0;

      for (final st in ex.sets) {
        final isDone =
            st.isCompleted || s.status == SessionStatus.completed || st.weightKg > 0;
        if (st.weightKg > 0 && st.weightKg <= 400 && st.reps > 0) {
          if (st.weightKg > exMaxWeight ||
              (st.weightKg == exMaxWeight && st.reps > exMaxReps)) {
            exMaxWeight = st.weightKg;
            exMaxReps = st.reps;
          }
          if (st.weightKg > sMaxWeight ||
              (st.weightKg == sMaxWeight && st.reps > sMaxReps)) {
            sMaxWeight = st.weightKg;
            sMaxReps = st.reps;
          }
        }
        if (isDone) exCompleted++;
      }

      sCompletedSets += exCompleted;
      sTotalSets += ex.sets.length;

      exerciseList.add(_ExerciseVolumeDetail(
        exerciseName: ex.exerciseName,
        primaryMuscle: muscle,
        completedSets: exCompleted,
        totalSets: ex.sets.length,
        maxWeightKg: exMaxWeight,
        maxWeightReps: exMaxReps,
        maxWeightWeek: s.weekNumber,
      ));
    }

    return _SessionVolumeDetail(
      maxSetWeightKg: sMaxWeight,
      maxSetReps: sMaxReps,
      completedSets: sCompletedSets,
      totalSets: sTotalSets,
      exercises: exerciseList,
    );
  }

  Map<String, _MuscleVolumeAggregate> _computeMuscleVolumeAggregates(
      List<WorkoutSession> sessions) {
    const muscleKeys = ['Chân', 'Ngực', 'Lưng', 'Vai', 'Tay', 'Bụng'];
    final Set<int> distinctWeeks = {};
    final Map<String, int> completedSetsMap = {for (final k in muscleKeys) k: 0};
    final Map<String, double> groupMaxW = {for (final k in muscleKeys) k: 0.0};
    final Map<String, int> groupMaxReps = {for (final k in muscleKeys) k: 0};
    final Map<String, int> groupMaxWeek = {for (final k in muscleKeys) k: 1};
    final Map<String, Map<String, _ExerciseVolumeDetail>> exerciseMap = {
      for (final k in muscleKeys) k: {}
    };

    for (final s in sessions) {
      distinctWeeks.add(s.weekNumber);
      for (final ex in s.exercises) {
        final muscle = _normalizeMuscle(ex.primaryMuscle, ex.exerciseName);
        final exName = ex.exerciseName.trim();
        int exCompleted = 0;
        double exMaxWeight = 0.0;
        int exMaxReps = 0;

        for (final st in ex.sets) {
          final isDone = st.isCompleted ||
              s.status == SessionStatus.completed ||
              st.weightKg > 0;
          if (isDone) {
            exCompleted++;
            completedSetsMap[muscle] = (completedSetsMap[muscle] ?? 0) + 1;
          }
          if (st.weightKg > 0 && st.weightKg <= 400 && st.reps > 0) {
            if (st.weightKg > exMaxWeight ||
                (st.weightKg == exMaxWeight && st.reps > exMaxReps)) {
              exMaxWeight = st.weightKg;
              exMaxReps = st.reps;
            }
            final prevG = groupMaxW[muscle] ?? 0.0;
            if (st.weightKg > prevG ||
                (st.weightKg == prevG && st.reps > (groupMaxReps[muscle] ?? 0))) {
              groupMaxW[muscle] = st.weightKg;
              groupMaxReps[muscle] = st.reps;
              groupMaxWeek[muscle] = s.weekNumber;
            }
          }
        }

        if (exName.isNotEmpty) {
          final prev = exerciseMap[muscle]?[exName];
          final prevW = prev?.maxWeightKg ?? 0.0;
          final isNewBest = exMaxWeight > prevW ||
              (exMaxWeight == prevW && exMaxReps > (prev?.maxWeightReps ?? 0));
          exerciseMap[muscle]?[exName] = _ExerciseVolumeDetail(
            exerciseName: exName,
            primaryMuscle: muscle,
            completedSets: (prev?.completedSets ?? 0) + exCompleted,
            totalSets: (prev?.totalSets ?? 0) + ex.sets.length,
            maxWeightKg: isNewBest ? exMaxWeight : prevW,
            maxWeightReps: isNewBest ? exMaxReps : (prev?.maxWeightReps ?? 0),
            maxWeightWeek: isNewBest ? s.weekNumber : (prev?.maxWeightWeek ?? s.weekNumber),
          );
        }
      }
    }

    final weeksCount = distinctWeeks.isNotEmpty ? distinctWeeks.length : 1;
    return {
      for (final m in muscleKeys)
        m: _MuscleVolumeAggregate(
          muscleName: m,
          totalCompletedSets: completedSetsMap[m] ?? 0,
          averageSetsPerWeek: (completedSetsMap[m] ?? 0) / weeksCount,
          maxSetWeightKg: groupMaxW[m] ?? 0.0,
          maxSetReps: groupMaxReps[m] ?? 0,
          maxSetWeek: groupMaxWeek[m] ?? 1,
          contributingExercises: (exerciseMap[m]?.values.toList() ?? [])
            ..sort((a, b) => b.maxWeightKg.compareTo(a.maxWeightKg)),
        ),
    };
  }

  String _normalizeMuscle(String rawMuscle, String exerciseName) {
    final p = rawMuscle.toLowerCase().trim();
    final ex = exerciseName.toLowerCase().trim();
    if (p.contains('chân') ||
        p.contains('đùi') ||
        p.contains('mông') ||
        ex.contains('squat') ||
        ex.contains('leg') ||
        ex.contains('rdl') ||
        ex.contains('thrust') ||
        ex.contains('calf') ||
        ex.contains('bss') ||
        ex.contains('lunge')) {
      return 'Chân';
    }
    if (p.contains('ngực') ||
        ex.contains('bench') ||
        ex.contains('chest') ||
        ex.contains('fly') ||
        ex.contains('dip') ||
        ex.contains('push up')) {
      return 'Ngực';
    }
    if (p.contains('lưng') ||
        p.contains('xô') ||
        ex.contains('pull') ||
        ex.contains('row') ||
        ex.contains('lat') ||
        ex.contains('deadlift') ||
        ex.contains('hyperextension')) {
      return 'Lưng';
    }
    if (p.contains('vai') ||
        ex.contains('press') ||
        ex.contains('delt') ||
        ex.contains('raise') ||
        ex.contains('ohp') ||
        ex.contains('facepull')) {
      return 'Vai';
    }
    if (p.contains('tay') ||
        ex.contains('curl') ||
        ex.contains('tricep') ||
        ex.contains('bicep') ||
        ex.contains('pushdown')) {
      return 'Tay';
    }
    if (p.contains('bụng') ||
        p.contains('core') ||
        ex.contains('plank') ||
        ex.contains('crunch')) {
      return 'Bụng';
    }
    return 'Chân';
  }

  Color _getMuscleColor(String muscle) {
    switch (muscle) {
      case 'Chân':
        return const Color(0xFF00E5FF);
      case 'Ngực':
        return AppColors.accentPrimary;
      case 'Lưng':
        return const Color(0xFF10B981);
      case 'Vai':
        return const Color(0xFFFFB800);
      case 'Tay':
        return const Color(0xFFA855F7);
      case 'Bụng':
        return const Color(0xFFFF7A1A);
      default:
        return AppColors.textMuted;
    }
  }
}

class _TopSetSummary {
  final bool hasData;
  final double maxSetWeightKg;
  final int maxSetReps;
  final int bestWeek;
  final double firstSetWeightKg;
  final int firstWeek;
  final List<OneRmHistoryPoint> weeklyMaxSetPoints;

  const _TopSetSummary({
    required this.hasData,
    required this.maxSetWeightKg,
    required this.maxSetReps,
    required this.bestWeek,
    required this.firstSetWeightKg,
    required this.firstWeek,
    required this.weeklyMaxSetPoints,
  });
}

class _SessionVolumeDetail {
  final double maxSetWeightKg;
  final int maxSetReps;
  final int completedSets;
  final int totalSets;
  final List<_ExerciseVolumeDetail> exercises;

  const _SessionVolumeDetail({
    required this.maxSetWeightKg,
    required this.maxSetReps,
    required this.completedSets,
    required this.totalSets,
    required this.exercises,
  });
}

class _ExerciseVolumeDetail {
  final String exerciseName;
  final String primaryMuscle;
  final int completedSets;
  final int totalSets;
  final double maxWeightKg;
  final int maxWeightReps;
  final int maxWeightWeek;

  const _ExerciseVolumeDetail({
    required this.exerciseName,
    required this.primaryMuscle,
    required this.completedSets,
    required this.totalSets,
    required this.maxWeightKg,
    required this.maxWeightReps,
    required this.maxWeightWeek,
  });
}

class _MuscleVolumeAggregate {
  final String muscleName;
  final int totalCompletedSets;
  final double averageSetsPerWeek;
  final double maxSetWeightKg;
  final int maxSetReps;
  final int maxSetWeek;
  final List<_ExerciseVolumeDetail> contributingExercises;

  const _MuscleVolumeAggregate({
    required this.muscleName,
    required this.totalCompletedSets,
    required this.averageSetsPerWeek,
    required this.maxSetWeightKg,
    required this.maxSetReps,
    required this.maxSetWeek,
    required this.contributingExercises,
  });
}

class RealPrRecord {
  final double maxSetWeightKg;
  final int reps;
  final int weekNumber;
  final bool hasRecord;

  const RealPrRecord({
    required this.maxSetWeightKg,
    required this.reps,
    required this.weekNumber,
    required this.hasRecord,
  });
}
