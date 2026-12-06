import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/exercise_weight_advisor.dart';
import '../models/workout_exercise.dart';
import '../models/workout_set.dart';

class ExerciseCardWidget extends StatelessWidget {
  final WorkoutExercise exercise;
  final VoidCallback onAddSet;
  final Function(int setIndex) onRemoveSet;
  final Function(int setIndex, bool completed) onToggleComplete;
  final VoidCallback onRemoveExercise;
  final Function(int setIndex, double deltaKg) onAdjustWeight;
  final Function(int setIndex, int deltaReps) onAdjustReps;
  final Function(int setIndex, String rpe) onSelectRpe;
  final VoidCallback? onSwapExercise;
  final ExerciseWeightProfile? weightProfile;
  final Function(double targetWeightKg)? onApplySuggestedWeight;
  final bool readOnly;

  const ExerciseCardWidget({
    super.key,
    required this.exercise,
    required this.onAddSet,
    required this.onRemoveSet,
    required this.onToggleComplete,
    required this.onRemoveExercise,
    required this.onAdjustWeight,
    required this.onAdjustReps,
    required this.onSelectRpe,
    this.onSwapExercise,
    this.weightProfile,
    this.onApplySuggestedWeight,
    this.readOnly = false,
  });

  void _showRpePicker(BuildContext context, int setIndex, String currentRpe) {
    final rpeOptions = ['@6', '@7', '@8', '@9', '@10', 'AMRAP', 'BW'];

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'CHỌN RPE (MỨC ĐỘ GẮNG SỨC) - SET ${setIndex + 1}',
                style: const TextStyle(
                  color: AppColors.accentPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: rpeOptions.map((rpe) {
                  final isSelected = currentRpe == rpe;
                  final isHighRpe = rpe == '@9' || rpe == '@10';
                  return InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onSelectRpe(setIndex, rpe);
                      Navigator.pop(ctx);
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 72,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? (isHighRpe ? AppColors.statusWarning : AppColors.accentPrimary)
                            : AppColors.bgInput,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected ? Colors.transparent : AppColors.borderCard,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        rpe,
                        style: TextStyle(
                          color: isSelected ? Colors.black : AppColors.textPrimary,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  void _showWeightDialog(BuildContext context, int setIndex, double currentWeight) {
    final ctrl = TextEditingController(text: currentWeight.toStringAsFixed(1));
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: AppColors.bgCard,
          title: Text(
            'Chỉnh mức tạ Set ${setIndex + 1} (kg)',
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 16),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ctrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                autofocus: true,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.accentPrimary),
                textAlign: TextAlign.center,
                decoration: const InputDecoration(suffixText: 'kg'),
              ),
              const SizedBox(height: 16),
              // Gợi ý theo lịch sử mức tạ bài tập này (nếu có)
              if (weightProfile != null && weightProfile!.quickPresetsKg.isNotEmpty) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    weightProfile!.hasHistory
                        ? 'Mức tạ quen tập (${ExerciseWeightProfile.formatKg(weightProfile!.habitualWeightKg)}):'
                        : 'Mức tạ ước lượng:',
                    style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5, fontWeight: FontWeight.bold),
                  ),
                ),
                if (weightProfile!.safeMaxWeightKg > 0) ...[
                  const SizedBox(height: 2),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Trần an toàn theo cơ thể: ≤ ${ExerciseWeightProfile.formatKg(weightProfile!.safeMaxWeightKg)}',
                      style: const TextStyle(
                        color: AppColors.statusWarning,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: weightProfile!.quickPresetsKg.map((presetKg) {
                    final isSuggested = (presetKg - weightProfile!.suggestedWeightKg).abs() < 0.01;
                    return ActionChip(
                      label: Text(
                        isSuggested
                            ? '${ExerciseWeightProfile.formatCompactKg(presetKg)} ★'
                            : ExerciseWeightProfile.formatCompactKg(presetKg),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: isSuggested ? Colors.black : AppColors.textPrimary,
                        ),
                      ),
                      backgroundColor: isSuggested ? AppColors.accentPrimary : AppColors.bgInput,
                      side: BorderSide(
                        color: isSuggested ? AppColors.accentPrimary : AppColors.borderCard,
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        ctrl.text = presetKg % 1 == 0
                            ? presetKg.toInt().toString()
                            : presetKg.toStringAsFixed(1);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
              ],
              // Nút tăng giảm nhanh 1 chạm
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _quickWeightBtn('-5', () => _adjustLocalWeight(ctrl, -5)),
                  _quickWeightBtn('-2.5', () => _adjustLocalWeight(ctrl, -2.5)),
                  _quickWeightBtn('+2.5', () => _adjustLocalWeight(ctrl, 2.5)),
                  _quickWeightBtn('+5', () => _adjustLocalWeight(ctrl, 5)),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('HỦY', style: TextStyle(color: AppColors.textMuted)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(80, 40)),
              onPressed: () {
                final newWeight = double.tryParse(ctrl.text) ?? currentWeight;
                onAdjustWeight(setIndex, newWeight - currentWeight);
                Navigator.pop(ctx);
              },
              child: const Text('LƯU'),
            ),
          ],
        );
      },
    );
  }

  void _showRepsDialog(BuildContext context, int setIndex, int currentReps) {
    final ctrl = TextEditingController(text: currentReps.toString());
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: AppColors.bgCard,
          title: Text(
            'Chỉnh số Reps Set ${setIndex + 1}',
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 16),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ctrl,
                keyboardType: TextInputType.number,
                autofocus: true,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.accentSecondary),
                textAlign: TextAlign.center,
                decoration: const InputDecoration(suffixText: 'reps'),
              ),
              const SizedBox(height: 16),
              // Nút tăng giảm nhanh 1 chạm
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _quickWeightBtn('-2', () => _adjustLocalReps(ctrl, -2)),
                  _quickWeightBtn('-1', () => _adjustLocalReps(ctrl, -1)),
                  _quickWeightBtn('+1', () => _adjustLocalReps(ctrl, 1)),
                  _quickWeightBtn('+2', () => _adjustLocalReps(ctrl, 2)),
                ],
              ),
              const SizedBox(height: 12),
              // Quick presets
              Wrap(
                spacing: 6,
                children: [6, 8, 10, 12, 15].map((preset) {
                  return InkWell(
                    onTap: () {
                      ctrl.text = preset.toString();
                    },
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.bgInput,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.borderCard),
                      ),
                      child: Text(
                        '$preset',
                        style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('HỦY', style: TextStyle(color: AppColors.textMuted)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(80, 40)),
              onPressed: () {
                final newReps = int.tryParse(ctrl.text) ?? currentReps;
                onAdjustReps(setIndex, newReps - currentReps);
                Navigator.pop(ctx);
              },
              child: const Text('LƯU'),
            ),
          ],
        );
      },
    );
  }

  void _adjustLocalReps(TextEditingController ctrl, int delta) {
    int current = int.tryParse(ctrl.text) ?? 0;
    current = (current + delta).clamp(1, 100);
    ctrl.text = current.toString();
  }

  Widget _quickWeightBtn(String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.bgInput,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.borderCard),
        ),
        child: Text(
          label,
          style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 13),
        ),
      ),
    );
  }

  void _adjustLocalWeight(TextEditingController ctrl, double delta) {
    double current = double.tryParse(ctrl.text) ?? 0.0;
    current = (current + delta).clamp(0.0, 500.0);
    ctrl.text = current.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Exercise Header
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exercise.exerciseName,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.bgInput,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: AppColors.borderCard),
                            ),
                            child: Text(
                              exercise.primaryMuscle,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppColors.accentSecondary,
                              ),
                            ),
                          ),
                          if (exercise.supersetGroup != null) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.accentPrimary.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: AppColors.accentPrimary.withOpacity(0.6)),
                              ),
                              child: Text(
                                '🔗 ${exercise.supersetGroup}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.accentPrimary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                // Popup menu to swap or remove (hidden in readOnly mode)
                if (!readOnly)
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert, color: AppColors.textMuted),
                    color: AppColors.bgCard,
                    onSelected: (val) {
                      if (val == 'swap') onSwapExercise?.call();
                      if (val == 'delete') onRemoveExercise();
                    },
                    itemBuilder: (ctx) => [
                      if (onSwapExercise != null)
                        const PopupMenuItem(
                          value: 'swap',
                          child: Row(
                            children: [
                              Icon(Icons.swap_horiz, color: AppColors.accentSecondary, size: 20),
                              SizedBox(width: 8),
                              Text('Đổi bài tương đương', style: TextStyle(color: AppColors.textPrimary)),
                            ],
                          ),
                        ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline, color: AppColors.statusWarning, size: 20),
                            SizedBox(width: 8),
                            Text('Xóa bài tập', style: TextStyle(color: AppColors.statusWarning)),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),

            // Smart Weight Memory & Suggestion Strip (hidden in readOnly mode)
            if (!readOnly && weightProfile != null) ...[
              const SizedBox(height: 10),
              _buildWeightSuggestionBar(context, weightProfile!),
            ],

            const SizedBox(height: 12),

            // Table Header: SET | CŨ | KG | REPS | RPE | TICK
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.borderCard, width: 1)),
              ),
              child: const Row(
                children: [
                  SizedBox(width: 24, child: Center(child: Text('SET', style: TextStyle(color: AppColors.textMuted, fontSize: 10, fontWeight: FontWeight.bold)))),
                  SizedBox(width: 4),
                  SizedBox(width: 50, child: Center(child: Text('CŨ', style: TextStyle(color: AppColors.textMuted, fontSize: 10, fontWeight: FontWeight.bold)))),
                  SizedBox(width: 4),
                  Expanded(child: Center(child: Text('KG', style: TextStyle(color: AppColors.textMuted, fontSize: 10, fontWeight: FontWeight.bold)))),
                  SizedBox(width: 4),
                  Expanded(child: Center(child: Text('REPS', style: TextStyle(color: AppColors.textMuted, fontSize: 10, fontWeight: FontWeight.bold)))),
                  SizedBox(width: 4),
                  SizedBox(width: 50, child: Center(child: Text('RPE', style: TextStyle(color: AppColors.textMuted, fontSize: 10, fontWeight: FontWeight.bold)))),
                  SizedBox(width: 4),
                  SizedBox(width: 42, child: Center(child: Text('XONG', style: TextStyle(color: AppColors.textMuted, fontSize: 10, fontWeight: FontWeight.bold)))),
                ],
              ),
            ),

            // Sets List
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: exercise.sets.length,
              itemBuilder: (context, setIdx) {
                final set = exercise.sets[setIdx];
                return _buildSetRow(context, setIdx, set);
              },
            ),

            // Quick add set button (hidden in readOnly mode)
            if (!readOnly) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        side: const BorderSide(color: AppColors.borderCard),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: const Icon(Icons.add, size: 18, color: AppColors.accentPrimary),
                      label: const Text('+ THÊM SET', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      onPressed: onAddSet,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildWeightSuggestionBar(
    BuildContext context,
    ExerciseWeightProfile profile,
  ) {
    final isProg = profile.mode == WeightSuggestionMode.progression;
    final isDeload = profile.mode == WeightSuggestionMode.deload;
    final isInjuryGuard = profile.mode == WeightSuggestionMode.injuryGuard;
    final isOptimalCeiling = profile.mode == WeightSuggestionMode.optimalCeiling;
    final bool hasOverCeilingSet = profile.safeMaxWeightKg > 0 &&
        exercise.sets.any((s) => s.weightKg > profile.safeMaxWeightKg + 0.1);

    final accent = (isInjuryGuard || hasOverCeilingSet)
        ? AppColors.statusDanger
        : (isProg
            ? AppColors.statusSuccess
            : (isOptimalCeiling
                ? AppColors.accentPrimary
                : (isDeload ? AppColors.statusWarning : AppColors.accentSecondary)));

    final summaryText = isInjuryGuard
        ? 'Cảnh báo vượt trần (${ExerciseWeightProfile.formatCompactKg(profile.lastWeightKg ?? 0)}) → Đề xuất: ${ExerciseWeightProfile.formatCompactKg(profile.suggestedWeightKg)}'
        : (profile.hasHistory
            ? 'Quen: ${ExerciseWeightProfile.formatCompactKg(profile.habitualWeightKg)} × ${profile.typicalReps}  •  Gợi ý: ${ExerciseWeightProfile.formatCompactKg(profile.suggestedWeightKg)}'
            : 'Khởi điểm an toàn: ${ExerciseWeightProfile.formatCompactKg(profile.suggestedWeightKg)} × ${profile.suggestedReps}');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: accent.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withOpacity(0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                (isInjuryGuard || hasOverCeilingSet)
                    ? Icons.health_and_safety_rounded
                    : Icons.auto_graph_rounded,
                size: 14,
                color: accent,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  summaryText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: accent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (profile.safeMaxWeightKg > 0) ...[
                const SizedBox(width: 6),
                Flexible(
                  flex: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: (hasOverCeilingSet
                              ? AppColors.statusDanger
                              : AppColors.textMuted)
                          .withOpacity(0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Trần ≤ ${ExerciseWeightProfile.formatCompactKg(profile.safeMaxWeightKg)}',
                      style: TextStyle(
                        color: hasOverCeilingSet
                            ? AppColors.statusDanger
                            : AppColors.textSecondary,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 2),
          Text(
            profile.reasonLabel,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 10.5,
              height: 1.25,
            ),
          ),
          if (hasOverCeilingSet && !isInjuryGuard) ...[
            const SizedBox(height: 5),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.statusDanger.withOpacity(0.14),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.statusDanger.withOpacity(0.35)),
              ),
              child: Text(
                '⚠️ Có set vượt trần an toàn ${ExerciseWeightProfile.formatKg(profile.safeMaxWeightKg)} theo thể trạng — giảm tạ để phòng chấn thương.',
                style: const TextStyle(
                  color: AppColors.statusDanger,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          if (profile.quickPresetsKg.isNotEmpty && onApplySuggestedWeight != null) ...[
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: profile.quickPresetsKg.map((presetKg) {
                  final isSuggested =
                      (presetKg - profile.suggestedWeightKg).abs() < 0.01;
                  final isHabitual = profile.hasHistory &&
                      !isSuggested &&
                      (presetKg - profile.habitualWeightKg).abs() < 0.01;
                  final label = isSuggested
                      ? '${ExerciseWeightProfile.formatCompactKg(presetKg)} ★'
                      : (isHabitual
                          ? '${ExerciseWeightProfile.formatCompactKg(presetKg)} (Quen)'
                          : ExerciseWeightProfile.formatCompactKg(presetKg));

                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(7),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onApplySuggestedWeight!(presetKg);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: isSuggested
                              ? accent.withOpacity(0.22)
                              : AppColors.bgInput,
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(
                            color: isSuggested ? accent : AppColors.borderCard,
                          ),
                        ),
                        child: Text(
                          label,
                          style: TextStyle(
                            color: isSuggested ? accent : AppColors.textPrimary,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSetRow(BuildContext context, int setIdx, WorkoutSet set) {
    final isDone = set.isCompleted;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
      decoration: BoxDecoration(
        color: isDone ? AppColors.statusSuccess.withOpacity(0.08) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDone ? AppColors.statusSuccess.withOpacity(0.3) : Colors.transparent,
        ),
      ),
      child: Row(
        children: [
          // Set #
          SizedBox(
            width: 24,
            child: Center(
              child: Text(
                '${set.setNumber}',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                  color: isDone ? AppColors.statusSuccess : AppColors.textMuted,
                ),
              ),
            ),
          ),

          const SizedBox(width: 4),

          // Previous performance (Ghost Text)
          SizedBox(
            width: 50,
            child: Center(
              child: Text(
                set.previousWeight != null && set.previousReps != null
                    ? '${set.previousWeight!.toStringAsFixed(0)}k×${set.previousReps}'
                    : '--',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textMuted.withOpacity(0.6),
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ),

          const SizedBox(width: 4),

          // Weight (Kg) Button
          Expanded(
            child: InkWell(
              onTap: readOnly ? null : () => _showWeightDialog(context, setIdx, set.weightKg),
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.bgInput,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.borderCard),
                ),
                alignment: Alignment.center,
                child: Text(
                  set.weightKg % 1 == 0 ? set.weightKg.toInt().toString() : set.weightKg.toStringAsFixed(1),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(width: 4),

          // Reps Button (Chạm để mở modal chỉnh reps nhanh)
          Expanded(
            child: InkWell(
              onTap: readOnly ? null : () => _showRepsDialog(context, setIdx, set.reps),
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.bgInput,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.borderCard),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${set.reps}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(width: 4),

          // RPE Selector Pill
          SizedBox(
            width: 50,
            child: InkWell(
              onTap: readOnly ? null : () => _showRpePicker(context, setIdx, set.rpe),
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.bgInput,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: set.rpe == '@9' || set.rpe == '@10'
                        ? AppColors.statusWarning.withOpacity(0.7)
                        : AppColors.borderCard,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  set.rpe,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: set.rpe == '@9' || set.rpe == '@10'
                        ? AppColors.statusWarning
                        : AppColors.accentSecondary,
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(width: 4),

          // Done Tick Button (42x42dp, non-interactive in readOnly mode)
          SizedBox(
            width: 42,
            height: 42,
            child: readOnly
                ? Container(
                    decoration: BoxDecoration(
                      color: isDone ? AppColors.statusSuccess : AppColors.bgInput,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isDone ? AppColors.statusSuccess : AppColors.borderCard,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.check,
                      size: 20,
                      color: isDone ? Colors.black : AppColors.textMuted,
                    ),
                  )
                : IconButton(
                    padding: EdgeInsets.zero,
                    style: IconButton.styleFrom(
                      backgroundColor: isDone ? AppColors.statusSuccess : AppColors.bgInput,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(
                          color: isDone ? AppColors.statusSuccess : AppColors.borderCard,
                        ),
                      ),
                    ),
                    icon: Icon(
                      Icons.check,
                      size: 20,
                      color: isDone ? Colors.black : AppColors.textMuted,
                    ),
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      onToggleComplete(setIdx, !isDone);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
