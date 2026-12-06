import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/exercise_classifier.dart';
import '../core/utils/exercise_weight_advisor.dart';
import '../core/utils/workout_recommendation_engine.dart';
import '../models/biometrics.dart';
import '../models/client.dart';
import '../models/exercise.dart';
import '../models/workout_exercise.dart';
import '../models/workout_session.dart';
import '../services/firestore_service.dart';

class ExercisePickerModal extends StatefulWidget {
  final Function(Exercise) onExerciseSelected;
  final Function(List<Exercise>, {String? supersetGroup})? onComboSelected;
  final List<WorkoutExercise> currentSessionExercises;
  final WorkoutSession? currentSession;
  final List<WorkoutSession> recentProgramSessions;
  final Client? client;
  final Biometrics? latestBiometrics;
  final List<Biometrics> biometricsHistory;
  final int? initialTabIndex;
  final ComboCategory initialComboFilter;
  final bool isSwapMode;

  const ExercisePickerModal({
    super.key,
    required this.onExerciseSelected,
    this.onComboSelected,
    this.currentSessionExercises = const [],
    this.currentSession,
    this.recentProgramSessions = const [],
    this.client,
    this.latestBiometrics,
    this.biometricsHistory = const [],
    this.initialTabIndex,
    this.initialComboFilter = ComboCategory.all,
    this.isSwapMode = false,
  });

  @override
  State<ExercisePickerModal> createState() => _ExercisePickerModalState();
}

class _ExercisePickerModalState extends State<ExercisePickerModal> {
  String _selectedMuscle = 'Tất cả';
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();

  late int _activeTab; // 0 = Gợi ý tiếp, 1 = Combo/Chuỗi, 2 = Thư viện
  RecommendationFocus _recFocus = RecommendationFocus.auto;
  late ComboCategory _comboFilter;

  bool get _hasComboTab => !widget.isSwapMode && widget.onComboSelected != null;

  @override
  void initState() {
    super.initState();
    _comboFilter = widget.initialComboFilter;
    if (widget.initialTabIndex != null) {
      if (widget.initialTabIndex == 1 && !_hasComboTab) {
        _activeTab = 0;
      } else {
        _activeTab = widget.initialTabIndex!.clamp(0, 2);
      }
    } else {
      _activeTab = widget.currentSessionExercises.isNotEmpty ? 0 : 2;
    }
  }

  final List<String> _muscleFilters = [
    'Tất cả',
    'Chân',
    'Ngực',
    'Lưng',
    'Vai',
    'Tay',
    'Bụng',
    'Toàn thân',
  ];

  final List<String> _primaryMuscleOptions = [
    'Chân',
    'Ngực',
    'Lưng',
    'Vai',
    'Tay',
    'Bụng',
    'Toàn thân',
  ];

  final List<String> _equipmentOptions = [
    'Barbell',
    'Dumbbell',
    'Machine',
    'Cable',
    'Bodyweight',
    'Kettlebell',
    'Smith Machine',
    'Barbell / Dumbbell',
    'Machine / Dumbbell',
    'Khác',
  ];

  final List<String> _categoryOptions = [
    'Compound',
    'Isolation',
    'Unilateral',
    'Core',
    'Conditioning',
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final firestore = Provider.of<FirestoreService>(context, listen: false);

    return Material(
      color: AppColors.bgPrimary,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.88,
        child: Column(
          children: [
            // Drag handle
            Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.textMuted.withOpacity(0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Header: Title + Add New Exercise Button + Close Button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'THƯ VIỆN BÀI TẬP',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: AppColors.accentPrimary,
                        letterSpacing: 1,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      backgroundColor: AppColors.accentPrimary.withOpacity(0.15),
                      foregroundColor: AppColors.accentPrimary,
                      side: BorderSide(color: AppColors.accentPrimary.withOpacity(0.5)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    ),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text(
                      'Thêm bài mới',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    onPressed: () => _openExerciseFormModal(context),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: const Icon(Icons.close, color: AppColors.textMuted),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // 3-Tab Switcher: Gợi ý tiếp / Combo-Chuỗi / Thư viện
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
              child: _buildSegmentedTabSwitcher(),
            ),

            // Shared Exercise Library Stream
            Expanded(
              child: StreamBuilder<List<Exercise>>(
                initialData: FirestoreService.cachedExercises.isNotEmpty
                    ? FirestoreService.cachedExercises
                    : null,
                stream: firestore.getExercisesStream(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      (snapshot.data == null || snapshot.data!.isEmpty)) {
                    return const Center(
                      child: CircularProgressIndicator(color: AppColors.accentPrimary),
                    );
                  }

                  final allExercises = ExerciseClassifier.deduplicateExercises(
                    snapshot.data ?? [],
                  );

                  final balanceSnapshot = WorkoutRecommendationEngine.analyzeBalance(
                    currentExercises: widget.currentSessionExercises,
                    currentSession: widget.currentSession,
                    recentProgramSessions: widget.recentProgramSessions,
                  );

                  final weightProfiles = ExerciseWeightAdvisor.buildProfilesMap(
                    historySessions: widget.recentProgramSessions,
                    client: widget.client,
                    latestBiometrics: widget.latestBiometrics,
                    biometricsHistory: widget.biometricsHistory,
                    excludeSessionId: widget.currentSession?.id,
                  );

                  if (_activeTab == 0) {
                    return _buildRecommendationsTab(allExercises, balanceSnapshot, weightProfiles);
                  }
                  if (_activeTab == 1 && _hasComboTab) {
                    return _buildCombosTab(allExercises, balanceSnapshot, weightProfiles);
                  }
                  return _buildLibraryTab(allExercises, balanceSnapshot, weightProfiles);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSegmentedTabSwitcher() {
    final items = <({int index, IconData icon, String label})>[
      (index: 0, icon: Icons.auto_awesome, label: 'Gợi ý tiếp'),
      if (_hasComboTab) (index: 1, icon: Icons.layers_outlined, label: 'Combo / Chuỗi'),
      (index: 2, icon: Icons.fitness_center, label: 'Thư viện'),
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderCard),
      ),
      child: Row(
        children: items.map((item) {
          final isSelected = _activeTab == item.index;
          return Expanded(
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _activeTab = item.index);
              },
              borderRadius: BorderRadius.circular(9),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.accentPrimary : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      item.icon,
                      size: 15,
                      color: isSelected ? Colors.black : AppColors.textMuted,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
                          color: isSelected ? Colors.black : AppColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // =========================================================================
  // TAB 0: GỢI Ý BÀI TẬP TIẾP THEO (CHỐNG TRÙNG CƠ MỎI & CÂN BẰNG 4 CHIỀU)
  // =========================================================================
  Widget _buildRecommendationsTab(
    List<Exercise> allExercises,
    WorkoutBalanceSnapshot balance,
    Map<String, ExerciseWeightProfile> weightProfiles,
  ) {
    final recommendations = WorkoutRecommendationEngine.recommendNextExercises(
      library: allExercises,
      currentExercises: widget.currentSessionExercises,
      currentSession: widget.currentSession,
      recentProgramSessions: widget.recentProgramSessions,
      focus: _recFocus,
      limit: 12,
    );

    const focusOptions = [
      (focus: RecommendationFocus.auto, label: 'Tự động tối ưu'),
      (focus: RecommendationFocus.upper, label: 'Thân trên'),
      (focus: RecommendationFocus.lower, label: 'Thân dưới'),
      (focus: RecommendationFocus.anterior, label: 'Mặt trước'),
      (focus: RecommendationFocus.posterior, label: 'Mặt sau'),
    ];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _buildBalanceStatusCard(balance),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 36,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: focusOptions.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final opt = focusOptions[index];
              final selected = _recFocus == opt.focus;
              return ChoiceChip(
                label: Text(opt.label),
                selected: selected,
                selectedColor: AppColors.accentPrimary,
                backgroundColor: AppColors.bgCard,
                visualDensity: VisualDensity.compact,
                labelStyle: TextStyle(
                  color: selected ? Colors.black : AppColors.textMuted,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                ),
                side: BorderSide(
                  color: selected ? AppColors.accentPrimary : AppColors.borderCard,
                ),
                onSelected: (v) {
                  if (v) setState(() => _recFocus = opt.focus);
                },
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: recommendations.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Tất cả bài tập phù hợp trong bộ lọc này đã có trong buổi tập.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: recommendations.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, idx) =>
                      _buildRecommendationCard(recommendations[idx], weightProfiles),
                ),
        ),
      ],
    );
  }

  Widget _buildBalanceStatusCard(WorkoutBalanceSnapshot balance) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.balance, color: AppColors.accentPrimary, size: 16),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'CÂN BẰNG BUỔI TẬP & THỂ TRẠNG CƠ',
                  style: TextStyle(
                    color: AppColors.accentPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (widget.currentSessionExercises.isNotEmpty)
                Text(
                  '${widget.currentSessionExercises.length} bài trong buổi',
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                ),
            ],
          ),
          const SizedBox(height: 8),
          _buildBalanceRatioBar(
            leftLabel: 'Thân trên ${balance.upperPct}%',
            rightLabel: 'Thân dưới ${balance.lowerPct}%',
            leftRatio: balance.upperPct / 100.0,
            statusLabel: balance.upperLowerStatus,
            leftColor: AppColors.accentSecondary,
            rightColor: const Color(0xFF42A5F5),
          ),
          const SizedBox(height: 6),
          _buildBalanceRatioBar(
            leftLabel: 'Mặt trước ${balance.anteriorPct}%',
            rightLabel: 'Mặt sau ${balance.posteriorPct}%',
            leftRatio: balance.anteriorPct / 100.0,
            statusLabel: balance.anteriorPosteriorStatus,
            leftColor: const Color(0xFFFFB74D),
            rightColor: AppColors.statusSuccess,
          ),
          if (balance.fatiguedMuscles.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: balance.fatiguedMuscles.take(3).map((m) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.statusWarning.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.statusWarning.withOpacity(0.5)),
                  ),
                  child: Text(
                    'Tránh trùng mỏi: ${m.specificMuscle}',
                    style: const TextStyle(
                      color: AppColors.statusWarning,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            balance.coachingSummary,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11.5,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBalanceRatioBar({
    required String leftLabel,
    required String rightLabel,
    required double leftRatio,
    required String statusLabel,
    required Color leftColor,
    required Color rightColor,
  }) {
    final safeLeft = (leftRatio * 100).round().clamp(5, 95);
    final safeRight = (100 - safeLeft).clamp(5, 95);
    final isBalanced = statusLabel == 'Cân bằng';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '$leftLabel  •  $rightLabel',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: (isBalanced ? AppColors.statusSuccess : AppColors.accentPrimary)
                    .withOpacity(0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                statusLabel,
                style: TextStyle(
                  color: isBalanced ? AppColors.statusSuccess : AppColors.accentPrimary,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 6,
            child: Row(
              children: [
                Expanded(flex: safeLeft, child: Container(color: leftColor)),
                Expanded(flex: safeRight, child: Container(color: rightColor)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  ExerciseWeightProfile _resolveWeightProfile(
    Exercise ex,
    Map<String, ExerciseWeightProfile> weightProfiles,
  ) {
    final key = ExerciseWeightAdvisor.canonicalKey(ex.name);
    return weightProfiles[key] ??
        ExerciseWeightAdvisor.suggestForExercise(
          exerciseName: ex.name,
          primaryMuscle: ex.primaryMuscle,
          equipment: ex.equipment,
          category: ex.category,
          historySessions: const [],
          client: widget.client,
          latestBiometrics: widget.latestBiometrics,
          biometricsHistory: widget.biometricsHistory,
        );
  }

  Widget _buildRecommendationCard(
    NextExerciseRecommendation rec,
    Map<String, ExerciseWeightProfile> weightProfiles,
  ) {
    final ex = rec.exercise;
    final bio = rec.biomechanics;
    final weightProf = _resolveWeightProfile(ex, weightProfiles);
    final scoreColor = rec.hasFatigueWarning
        ? AppColors.statusWarning
        : (rec.matchScore >= 75 ? AppColors.statusSuccess : AppColors.accentPrimary);

    return Material(
      color: AppColors.bgCard,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          HapticFeedback.lightImpact();
          widget.onExerciseSelected(ex);
          Navigator.pop(context);
        },
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: rec.isSupersetWithLast
                  ? AppColors.accentPrimary.withOpacity(0.55)
                  : AppColors.borderCard,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Score badge
              Container(
                width: 48,
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(
                  color: scoreColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: scoreColor.withOpacity(0.5)),
                ),
                child: Column(
                  children: [
                    Text(
                      '${rec.matchScore}%',
                      style: TextStyle(
                        color: scoreColor,
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      'HỢP',
                      style: TextStyle(
                        color: scoreColor.withOpacity(0.9),
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ex.name,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    if (ex.vietnameseName != null && ex.vietnameseName!.isNotEmpty)
                      Text(
                        '${ex.vietnameseName} • ${ex.equipment}',
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _buildMiniPill(bio.regionLabel, AppColors.accentSecondary),
                        _buildMiniPill(
                          bio.planeLabel,
                          bio.plane == BodyPlane.posterior
                              ? AppColors.statusSuccess
                              : const Color(0xFFFFB74D),
                        ),
                        if (rec.isSupersetWithLast)
                          _buildMiniPill('Tập chung / Superset', AppColors.accentPrimary),
                        if (weightProf.suggestedWeightKg > 0)
                          _buildMiniPill(
                            weightProf.hasHistory
                                ? 'Quen ${ExerciseWeightProfile.formatCompactKg(weightProf.habitualWeightKg)} → ${ExerciseWeightProfile.formatCompactKg(weightProf.suggestedWeightKg)}'
                                : 'Gợi ý ~${ExerciseWeightProfile.formatCompactKg(weightProf.suggestedWeightKg)}',
                            const Color(0xFF9C27B0),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      rec.primaryReason,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          rec.hasFatigueWarning
                              ? Icons.warning_amber_rounded
                              : Icons.verified_outlined,
                          size: 13,
                          color: rec.hasFatigueWarning
                              ? AppColors.statusWarning
                              : AppColors.statusSuccess,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            rec.fatigueStatusLabel,
                            style: TextStyle(
                              color: rec.hasFatigueWarning
                                  ? AppColors.statusWarning
                                  : AppColors.statusSuccess,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.add_circle, color: AppColors.accentPrimary, size: 24),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================================
  // TAB 1: COMBO THÂN TRÊN / THÂN DƯỚI & CHUỖI BÀI TẬP TẬP CHUNG
  // =========================================================================
  Widget _buildCombosTab(
    List<Exercise> allExercises,
    WorkoutBalanceSnapshot balance,
    Map<String, ExerciseWeightProfile> weightProfiles,
  ) {
    final combos = WorkoutRecommendationEngine.buildSuggestedCombos(
      library: allExercises,
      currentExercises: widget.currentSessionExercises,
      currentSession: widget.currentSession,
      recentProgramSessions: widget.recentProgramSessions,
      filter: _comboFilter,
    );

    const categories = [
      (cat: ComboCategory.all, label: 'Tất cả'),
      (cat: ComboCategory.upper, label: 'Thân trên'),
      (cat: ComboCategory.lower, label: 'Thân dưới'),
      (cat: ComboCategory.superset, label: 'Chuỗi Superset'),
      (cat: ComboCategory.fullBody, label: 'Toàn thân 4 chiều'),
    ];

    return Column(
      children: [
        SizedBox(
          height: 36,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final cat = categories[index];
              final selected = _comboFilter == cat.cat;
              return ChoiceChip(
                label: Text(cat.label),
                selected: selected,
                selectedColor: AppColors.accentPrimary,
                backgroundColor: AppColors.bgCard,
                visualDensity: VisualDensity.compact,
                labelStyle: TextStyle(
                  color: selected ? Colors.black : AppColors.textMuted,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                ),
                side: BorderSide(
                  color: selected ? AppColors.accentPrimary : AppColors.borderCard,
                ),
                onSelected: (v) {
                  if (v) setState(() => _comboFilter = cat.cat);
                },
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: combos.isEmpty
              ? const Center(
                  child: Text(
                    'Không tìm thấy Combo phù hợp trong thư viện hiện tại.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  itemCount: combos.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) => _buildComboCard(combos[idx], weightProfiles),
                ),
        ),
      ],
    );
  }

  String _nextSupersetCode() {
    final existingGroups = widget.currentSessionExercises
        .map((e) => e.supersetGroup)
        .whereType<String>()
        .toSet();
    int idx = 1;
    while (existingGroups.contains('SS$idx')) {
      idx++;
    }
    return 'SS$idx';
  }

  Widget _buildComboCard(
    SuggestedExerciseCombo combo,
    Map<String, ExerciseWeightProfile> weightProfiles,
  ) {
    final alreadySet = combo.alreadyInSessionNames.toSet();
    final hasFatigueWarning = combo.fatiguedWarnings.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: combo.isSuperset
              ? AppColors.accentSecondary.withOpacity(0.55)
              : AppColors.borderCard,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildMiniPill(
                combo.badgeText,
                combo.isSuperset ? AppColors.accentSecondary : AppColors.accentPrimary,
              ),
              const SizedBox(width: 6),
              _buildMiniPill(
                'Phù hợp ${combo.compatibilityScore}%',
                hasFatigueWarning ? AppColors.statusWarning : AppColors.statusSuccess,
              ),
              const Spacer(),
              Text(
                '${combo.exercises.length} bài',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            combo.title,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 14.5,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            combo.subtitle,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.3),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              _buildMiniPill(
                'Trên ${combo.upperPct}% / Dưới ${combo.lowerPct}%',
                const Color(0xFF42A5F5),
              ),
              _buildMiniPill(
                'Trước ${combo.anteriorPct}% / Sau ${combo.posteriorPct}%',
                const Color(0xFFFFB74D),
              ),
              _buildMiniPill(
                hasFatigueWarning
                    ? 'Có cơ mỏi: ${combo.fatiguedWarnings.join(", ")}'
                    : 'Không trùng cơ đang mỏi',
                hasFatigueWarning ? AppColors.statusWarning : AppColors.statusSuccess,
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...List.generate(combo.exercises.length, (i) {
            final ex = combo.exercises[i];
            final bio = combo.itemBiomechanics[i];
            final inSession = alreadySet.contains(ex.name);
            final wp = _resolveWeightProfile(ex, weightProfiles);
            final loadHint = wp.suggestedWeightKg > 0
                ? ' • ${wp.hasHistory ? "Quen" : "~"} ${ExerciseWeightProfile.formatCompactKg(wp.suggestedWeightKg)}'
                : '';
            return Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 10,
                    backgroundColor: AppColors.bgInput,
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        color: AppColors.accentPrimary,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      ex.name,
                      style: TextStyle(
                        color: inSession ? AppColors.textMuted : AppColors.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        decoration: inSession ? TextDecoration.lineThrough : null,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    inSession ? 'Đã có' : '${bio.specificMuscle}$loadHint',
                    style: TextStyle(
                      color: inSession ? AppColors.statusSuccess : AppColors.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    combo.newExercisesCount > 0 ? AppColors.accentPrimary : AppColors.bgInput,
                foregroundColor:
                    combo.newExercisesCount > 0 ? Colors.black : AppColors.textMuted,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              icon: Icon(
                combo.newExercisesCount > 0 ? Icons.playlist_add : Icons.check,
                size: 18,
              ),
              label: Text(
                combo.newExercisesCount > 0
                    ? (combo.isSuperset
                        ? 'THÊM CHUỖI SUPERSET (${combo.newExercisesCount} BÀI)'
                        : 'THÊM COMBO (${combo.newExercisesCount} BÀI)')
                    : 'ĐÃ CÓ ĐỦ CÁC BÀI NÀY TRONG BUỔI',
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
              ),
              onPressed: combo.newExercisesCount == 0
                  ? null
                  : () {
                      HapticFeedback.mediumImpact();
                      final toAdd = combo.exercises
                          .where((e) => !alreadySet.contains(e.name))
                          .toList();
                      final ssCode = combo.isSuperset ? _nextSupersetCode() : null;
                      widget.onComboSelected?.call(toAdd, supersetGroup: ssCode);
                      Navigator.pop(context);
                    },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniPill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.13),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // =========================================================================
  // TAB 2: THƯ VIỆN BÀI TẬP ĐẦY ĐỦ (TÌM KIẾM, BỘ LỌC CƠ, TẠO BÀI MỚI)
  // =========================================================================
  Widget _buildLibraryTab(
    List<Exercise> allExercises,
    WorkoutBalanceSnapshot balance,
    Map<String, ExerciseWeightProfile> weightProfiles,
  ) {
    final existingKeys = widget.currentSessionExercises
        .map((e) => WorkoutRecommendationEngine.canonicalKey(e.exerciseName))
        .toSet();

    var exercises = List<Exercise>.from(allExercises);

    // Filter by muscle
    if (_selectedMuscle != 'Tất cả') {
      exercises = exercises.where((e) => e.primaryMuscle == _selectedMuscle).toList();
    }

    // Filter by search query (hỗ trợ cả tìm bằng viết tắt)
    if (_searchQuery.isNotEmpty) {
      final expandedQuery =
          ExerciseClassifier.cleanExerciseName(_searchQuery).toLowerCase();
      exercises = exercises.where((e) {
        final nameMatch = e.name.toLowerCase().contains(_searchQuery) ||
            (expandedQuery.isNotEmpty && e.name.toLowerCase().contains(expandedQuery));
        final vnMatch = (e.vietnameseName ?? '').toLowerCase().contains(_searchQuery);
        final equipMatch = e.equipment.toLowerCase().contains(_searchQuery);
        final catMatch = e.category.toLowerCase().contains(_searchQuery);
        return nameMatch || vnMatch || equipMatch || catMatch;
      }).toList();
    }

    return Column(
      children: [
        // Search bar
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: TextField(
            controller: _searchCtrl,
            onChanged: (val) => setState(() => _searchQuery = val.toLowerCase().trim()),
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Tìm bài tập (VD: Squat, Bench, RDL...)',
              prefixIcon: const Icon(Icons.search, color: AppColors.textMuted),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, color: AppColors.textMuted),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
            ),
          ),
        ),

        // Quick Create Banner when typing search
        if (_searchQuery.isNotEmpty) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: InkWell(
              onTap: () => _openExerciseFormModal(context, initialName: _searchCtrl.text.trim()),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.bgInput,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.accentPrimary.withOpacity(0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.add_circle_outline, color: AppColors.accentPrimary, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Chưa có bài này? Thêm "$_searchQuery" vào thư viện',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Text(
                      'Tạo ngay',
                      style: TextStyle(
                        color: AppColors.accentPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],

        const SizedBox(height: 10),

        // Muscle Chips Filter
        SizedBox(
          height: 38,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: _muscleFilters.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final muscle = _muscleFilters[index];
              final isSelected = _selectedMuscle == muscle;
              return ChoiceChip(
                label: Text(muscle),
                selected: isSelected,
                selectedColor: AppColors.accentPrimary,
                backgroundColor: AppColors.bgCard,
                visualDensity: VisualDensity.compact,
                labelStyle: TextStyle(
                  color: isSelected ? Colors.black : AppColors.textMuted,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
                side: BorderSide(
                  color: isSelected ? AppColors.accentPrimary : AppColors.borderCard,
                ),
                onSelected: (selected) {
                  if (selected) {
                    setState(() => _selectedMuscle = muscle);
                  }
                },
              );
            },
          ),
        ),

        const SizedBox(height: 8),

        // Filtered list
        Expanded(
          child: exercises.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.fitness_center, size: 48, color: AppColors.textMuted),
                        const SizedBox(height: 12),
                        Text(
                          _searchQuery.isNotEmpty
                              ? 'Không tìm thấy bài tập "$_searchQuery"'
                              : 'Không có bài tập nào cho nhóm cơ "$_selectedMuscle"',
                          style: const TextStyle(color: AppColors.textMuted, fontSize: 14),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accentPrimary,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          icon: const Icon(Icons.add, size: 18),
                          label: Text(
                            _searchCtrl.text.trim().isNotEmpty
                                ? 'THÊM "${_searchCtrl.text.trim()}" VÀO THƯ VIỆN'
                                : 'THÊM BÀI TẬP MỚI VÀO THƯ VIỆN',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          onPressed: () => _openExerciseFormModal(
                            context,
                            initialName: _searchCtrl.text.trim(),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: exercises.length,
                  separatorBuilder: (_, __) => const Divider(color: AppColors.borderCard, height: 1),
                  itemBuilder: (context, index) {
                    final ex = exercises[index];
                    final isAlreadyInSession = existingKeys
                        .contains(WorkoutRecommendationEngine.canonicalKey(ex.name));
                    final bio = WorkoutRecommendationEngine.classify(
                      exerciseName: ex.name,
                      primaryMuscle: ex.primaryMuscle,
                      category: ex.category,
                      equipment: ex.equipment,
                    );
                    final isFatigued =
                        balance.muscleFatigue[bio.specificMuscle]?.level ==
                            MuscleFatigueLevel.fatigued;
                    final learnedProfile =
                        weightProfiles[ExerciseWeightAdvisor.canonicalKey(ex.name)];

                    return Material(
                      color: Colors.transparent,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                ex.name,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isAlreadyInSession) ...[
                              const SizedBox(width: 6),
                              _buildMiniPill('Đã có', AppColors.statusSuccess),
                            ] else if (isFatigued) ...[
                              const SizedBox(width: 6),
                              _buildMiniPill('Đang mỏi', AppColors.statusWarning),
                            ] else if (learnedProfile != null && learnedProfile.hasHistory && learnedProfile.habitualWeightKg > 0) ...[
                              const SizedBox(width: 6),
                              _buildMiniPill(
                                'Quen ${ExerciseWeightProfile.formatCompactKg(learnedProfile.habitualWeightKg)}',
                                AppColors.accentPrimary,
                              ),
                            ],
                          ],
                        ),
                        subtitle: Text(
                          '${ex.vietnameseName != null && ex.vietnameseName!.isNotEmpty ? "${ex.vietnameseName} • " : ""}${ex.equipment} • ${ex.category}',
                          style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.bgInput,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: AppColors.borderCard),
                              ),
                              child: Text(
                                ex.primaryMuscle,
                                style: const TextStyle(
                                  color: AppColors.accentSecondary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.textMuted),
                              tooltip: 'Chỉnh sửa bài tập trong thư viện',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                              onPressed: () => _openExerciseFormModal(context, existingExercise: ex),
                            ),
                          ],
                        ),
                        onTap: () {
                          widget.onExerciseSelected(ex);
                          Navigator.pop(context);
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // ==========================================
  // MODAL: TẠO MỚI / CHỈNH SỬA BÀI TẬP VÀO THƯ VIỆN
  // ==========================================
  void _openExerciseFormModal(BuildContext context, {Exercise? existingExercise, String? initialName}) {
    final isEditing = existingExercise != null;
    final nameCtrl = TextEditingController(text: existingExercise?.name ?? initialName ?? '');
    final vnNameCtrl = TextEditingController(text: existingExercise?.vietnameseName ?? '');
    final secMusclesCtrl = TextEditingController(
      text: existingExercise != null ? existingExercise.secondaryMuscles.join(', ') : '',
    );

    String selectedMuscle = existingExercise?.primaryMuscle ??
        (_selectedMuscle != 'Tất cả' ? _selectedMuscle : 'Chân');
    String selectedEquipment = existingExercise?.equipment ?? 'Barbell';
    String selectedCategory = existingExercise?.category ?? 'Compound';
    bool autoSelectForSession = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (formCtx) {
        return StatefulBuilder(
          builder: (context, setFormState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: Material(
                color: AppColors.bgPrimary,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                clipBehavior: Clip.antiAlias,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Handle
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

                      // Title
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Icon(
                                  isEditing ? Icons.edit_note : Icons.add_circle,
                                  color: AppColors.accentPrimary,
                                  size: 22,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    isEditing ? 'CẬP NHẬT BÀI TẬP' : 'THÊM BÀI TẬP MỚI VÀO THƯ VIỆN',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.textPrimary,
                                      letterSpacing: 0.5,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: AppColors.textMuted),
                            onPressed: () => Navigator.pop(formCtx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isEditing
                            ? 'Chỉnh sửa thông số bài tập để đồng bộ chuẩn hoá thư viện.'
                            : 'Bài tập mới sẽ được lưu vào Thư Viện để dùng chung cho mọi giáo án & học viên.',
                        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                      ),

                      const SizedBox(height: 18),

                      // 1. Tên bài tập tiếng Anh / Quốc tế
                      TextField(
                        controller: nameCtrl,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        decoration: const InputDecoration(
                          labelText: 'Tên bài tập (Tiếng Anh / Quốc tế) *',
                          hintText: 'VD: Incline Dumbbell Curl, Belt Squat...',
                        ),
                      ),

                      const SizedBox(height: 14),

                      // 2. Tên tiếng Việt / Chú thích
                      TextField(
                        controller: vnNameCtrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Tên tiếng Việt / Diễn giải',
                          hintText: 'VD: Cuốn tay trước ghế dốc, Squat đeo tạ...',
                        ),
                      ),

                      const SizedBox(height: 14),

                      // 3. Nhóm cơ chính & Thiết bị
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedMuscle,
                              dropdownColor: AppColors.bgCard,
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              decoration: const InputDecoration(
                                labelText: 'Nhóm cơ chính *',
                              ),
                              items: _primaryMuscleOptions.map((m) {
                                return DropdownMenuItem(value: m, child: Text(m));
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) setFormState(() => selectedMuscle = val);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedEquipment,
                              dropdownColor: AppColors.bgCard,
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              decoration: const InputDecoration(
                                labelText: 'Thiết bị tập *',
                              ),
                              items: _equipmentOptions.map((eq) {
                                return DropdownMenuItem(value: eq, child: Text(eq));
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) setFormState(() => selectedEquipment = val);
                              },
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 14),

                      // 4. Phân loại bài tập & Nhóm cơ phụ
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedCategory,
                              dropdownColor: AppColors.bgCard,
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              decoration: const InputDecoration(
                                labelText: 'Phân loại động tác *',
                              ),
                              items: _categoryOptions.map((c) {
                                return DropdownMenuItem(value: c, child: Text(c));
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) setFormState(() => selectedCategory = val);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: secMusclesCtrl,
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              decoration: const InputDecoration(
                                labelText: 'Cơ phụ trợ',
                                hintText: 'VD: Tay trước, Core',
                              ),
                            ),
                          ),
                        ],
                      ),

                      if (!isEditing) ...[
                        const SizedBox(height: 12),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          activeColor: AppColors.accentPrimary,
                          checkColor: Colors.black,
                          value: autoSelectForSession,
                          onChanged: (val) {
                            setFormState(() => autoSelectForSession = val ?? true);
                          },
                          title: const Text(
                            'Thêm ngay bài tập này vào buổi tập hiện tại',
                            style: TextStyle(color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],

                      const SizedBox(height: 20),

                      // Action Buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.textMuted,
                                side: const BorderSide(color: AppColors.borderCard),
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: () => Navigator.pop(formCtx),
                              child: const Text('HỦY', style: TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.accentPrimary,
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              icon: const Icon(Icons.check, size: 18),
                              label: Text(
                                isEditing ? 'CẬP NHẬT THƯ VIỆN' : 'LƯU VÀO THƯ VIỆN',
                                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                              ),
                              onPressed: () async {
                                final rawName = nameCtrl.text.trim();
                                if (rawName.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Vui lòng nhập tên bài tập!'),
                                      backgroundColor: AppColors.statusWarning,
                                    ),
                                  );
                                  return;
                                }

                                final name = ExerciseClassifier.cleanExerciseName(rawName);
                                HapticFeedback.mediumImpact();

                                final secMuscles = secMusclesCtrl.text
                                    .split(',')
                                    .map((s) => s.trim())
                                    .where((s) => s.isNotEmpty)
                                    .toList();

                                final exerciseId = existingExercise?.id ??
                                    'custom_ex_${DateTime.now().millisecondsSinceEpoch}_${name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_')}';

                                final exercise = Exercise(
                                  id: exerciseId,
                                  name: name,
                                  vietnameseName: vnNameCtrl.text.trim().isNotEmpty
                                      ? vnNameCtrl.text.trim()
                                      : ExerciseClassifier.inferVietnameseName(name),
                                  primaryMuscle: selectedMuscle,
                                  secondaryMuscles: secMuscles,
                                  equipment: selectedEquipment,
                                  category: selectedCategory,
                                );

                                final firestore = Provider.of<FirestoreService>(context, listen: false);

                                if (isEditing) {
                                  await firestore.updateExercise(exercise);
                                } else {
                                  await firestore.addExercise(exercise);
                                }

                                Navigator.pop(formCtx);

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
                                              isEditing
                                                  ? 'Đã cập nhật bài tập "$name" trong thư viện!'
                                                  : 'Đã thêm bài tập "$name" vào thư viện thành công!',
                                              style: const TextStyle(
                                                color: AppColors.textPrimary,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );

                                  if (!isEditing && autoSelectForSession) {
                                    widget.onExerciseSelected(exercise);
                                    Navigator.pop(context);
                                  }
                                }
                              },
                            ),
                          ),
                        ],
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
}
