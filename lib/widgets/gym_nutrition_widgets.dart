import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../models/meal_plan.dart';

const Color _kMacroFatOrange = Color(0xFFFF9426);
const Color _kMealBreakfastGold = Color(0xFFFACC15);
const Color _kMealDinnerViolet = Color(0xFFA855F7);

/// Thẻ tổng quan Dinh dưỡng & Macro theo phong cách Dark Athletic Minimalism
/// với vòng tròn 3 phân đoạn (Carbs / Protein / Fat), chỉ số BMR/TDEE, và 3 thẻ Fuel.
class GymMacroRingCard extends StatelessWidget {
  final MealPlan plan;
  final double? clientWeightKg;
  final double? fallbackBmr;
  final double? fallbackTdee;
  final VoidCallback? onEditMacro;
  final VoidCallback? onImportExcel;

  const GymMacroRingCard({
    super.key,
    required this.plan,
    this.clientWeightKg,
    this.fallbackBmr,
    this.fallbackTdee,
    this.onEditMacro,
    this.onImportExcel,
  });

  @override
  Widget build(BuildContext context) {
    final double effectiveBmr =
        (plan.bmr != null && plan.bmr! > 0) ? plan.bmr! : (fallbackBmr ?? 0);
    final double effectiveTdee = (plan.tdee != null && plan.tdee! > 0)
        ? plan.tdee!
        : (fallbackTdee ?? 0);

    final double carbsKcal = plan.carbsG * 4.0;
    final double proteinKcal = plan.proteinG * 4.0;
    final double fatKcal = plan.fatG * 9.0;
    final double totalMacroKcal = carbsKcal + proteinKcal + fatKcal;

    final double carbsFraction =
        totalMacroKcal > 0 ? carbsKcal / totalMacroKcal : 0.34;
    final double proteinFraction =
        totalMacroKcal > 0 ? proteinKcal / totalMacroKcal : 0.33;
    final double fatFraction =
        totalMacroKcal > 0 ? fatKcal / totalMacroKcal : 0.33;

    final hasSourceSheet =
        plan.sourceSheetName != null && plan.sourceSheetName!.trim().isNotEmpty;
    final hasGoalNote =
        plan.goalNote != null && plan.goalNote!.trim().isNotEmpty;
    final hasPlanComparison =
        plan.planKcal != null && plan.planKcal != plan.targetKcal;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.bgCard,
            Color(0xFF14191F),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.accentPrimary.withOpacity(0.28),
          width: 1.2,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top header row (360px-safe)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text(
                      'DINH DƯỠNG & MACRO HÔM NAY',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.accentPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.55,
                      ),
                    ),
                    if (hasSourceSheet)
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 165),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accentSecondary.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppColors.accentSecondary.withOpacity(0.4),
                              width: 0.9,
                            ),
                          ),
                          child: Text(
                            'EXCEL: ${plan.sourceSheetName!.trim()}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.accentSecondary,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onImportExcel != null) ...[
                    Tooltip(
                      message: 'Nhập thực đơn từ Excel',
                      child: Material(
                        color: AppColors.bgInput,
                        borderRadius: BorderRadius.circular(9),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: onImportExcel,
                          child: Container(
                            width: 32,
                            height: 32,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color:
                                    AppColors.accentSecondary.withOpacity(0.4),
                                width: 1,
                              ),
                            ),
                            child: const Icon(
                              Icons.file_upload_outlined,
                              size: 16,
                              color: AppColors.accentSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  if (onEditMacro != null)
                    Material(
                      color: AppColors.accentPrimary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(9),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: onEditMacro,
                        child: Container(
                          height: 32,
                          padding: const EdgeInsets.symmetric(horizontal: 9),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: AppColors.accentPrimary.withOpacity(0.45),
                              width: 1,
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.tune_rounded,
                                size: 14,
                                color: AppColors.accentPrimary,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Sửa',
                                style: TextStyle(
                                  color: AppColors.accentPrimary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Hero section: Animated Radial Ring + Right Info Column
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 124,
                height: 124,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 650),
                  curve: Curves.easeOutCubic,
                  builder: (context, animValue, child) {
                    return CustomPaint(
                      painter: _MacroRingPainter(
                        carbsFraction: carbsFraction,
                        proteinFraction: proteinFraction,
                        fatFraction: fatFraction,
                        progress: animValue,
                      ),
                      child: child,
                    );
                  },
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${plan.targetKcal}',
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.4,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        const Text(
                          'KCAL',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.9,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (effectiveTdee > 0) ...[
                      _buildMetabolicBadge(effectiveTdee),
                      const SizedBox(height: 8),
                    ],
                    if (effectiveBmr > 0 || effectiveTdee > 0)
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (effectiveBmr > 0)
                            _buildMetaChip(
                              label: 'BMR',
                              value: '${effectiveBmr.round()}',
                              color: AppColors.textSecondary,
                            ),
                          if (effectiveTdee > 0)
                            _buildMetaChip(
                              label: 'TDEE',
                              value: '${effectiveTdee.round()}',
                              color: AppColors.accentSecondary,
                            ),
                        ],
                      ),
                    if (hasGoalNote) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _kMacroFatOrange.withOpacity(0.11),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: _kMacroFatOrange.withOpacity(0.35),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.local_fire_department_rounded,
                              size: 14,
                              color: _kMacroFatOrange,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                plan.goalNote!.trim(),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 3 Macro Fuel Cards
          Row(
            children: [
              Expanded(
                child: _buildMacroFuelCard(
                  label: 'CARBS',
                  grams: plan.carbsG,
                  fraction: carbsFraction,
                  color: AppColors.accentSecondary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMacroFuelCard(
                  label: 'PROTEIN',
                  grams: plan.proteinG,
                  fraction: proteinFraction,
                  color: AppColors.accentPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMacroFuelCard(
                  label: 'FAT',
                  grams: plan.fatG,
                  fraction: fatFraction,
                  color: _kMacroFatOrange,
                ),
              ),
            ],
          ),

          // Actual Menu Comparison strip
          if (hasPlanComparison) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.bgInput.withOpacity(0.75),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.borderCard, width: 1),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.restaurant_menu_rounded,
                    size: 14,
                    color: AppColors.accentSecondary,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Thực đơn hiện tại: ${plan.planKcal} kcal • ${plan.planCarbsG ?? 0}C / ${plan.planProteinG ?? 0}P / ${plan.planFatG ?? 0}F',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMetabolicBadge(double effectiveTdee) {
    final int diff = plan.targetKcal - effectiveTdee.round();
    final Color badgeColor;
    final String badgeText;

    if (diff >= 150) {
      badgeColor = AppColors.accentPrimary;
      badgeText = 'BULKING +$diff kcal';
    } else if (diff <= -150) {
      badgeColor = _kMacroFatOrange;
      badgeText = 'CUTTING $diff kcal';
    } else {
      badgeColor = AppColors.accentSecondary;
      badgeText = 'MAINTAIN';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: badgeColor.withOpacity(0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: badgeColor.withOpacity(0.5), width: 1),
      ),
      child: Text(
        badgeText,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: badgeColor,
          fontSize: 10.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  Widget _buildMetaChip({
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.bgInput,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderCard, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label ',
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMacroFuelCard({
    required String label,
    required int grams,
    required double fraction,
    required Color color,
  }) {
    final int pct = (fraction * 100).round();
    final bool hasWeight = clientWeightKg != null && clientWeightKg! > 0;
    final String perKg =
        hasWeight ? '${(grams / clientWeightKg!).toStringAsFixed(1)} g/kg' : '';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.bgPrimary.withOpacity(0.75),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.28), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.35,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Text(
                '$pct%',
                style: TextStyle(
                  color: color.withOpacity(0.9),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            '${grams}g',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w900,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: fraction.clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 550),
              curve: Curves.easeOutCubic,
              builder: (context, val, _) {
                return LinearProgressIndicator(
                  value: val,
                  minHeight: 5,
                  backgroundColor: AppColors.bgInput,
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                );
              },
            ),
          ),
          if (hasWeight) ...[
            const SizedBox(height: 5),
            Text(
              perKg,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MacroRingPainter extends CustomPainter {
  final double carbsFraction;
  final double proteinFraction;
  final double fatFraction;
  final double progress;

  const _MacroRingPainter({
    required this.carbsFraction,
    required this.proteinFraction,
    required this.fatFraction,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    const double strokeWidth = 11.0;
    final double radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final Rect rect = Rect.fromCircle(center: center, radius: radius);

    // Subtle dark track
    final Paint trackPaint = Paint()
      ..color = AppColors.bgInput
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    final List<_RingSegment> segments = [
      _RingSegment(fraction: carbsFraction, color: AppColors.accentSecondary),
      _RingSegment(fraction: proteinFraction, color: AppColors.accentPrimary),
      _RingSegment(fraction: fatFraction, color: _kMacroFatOrange),
    ].where((s) => s.fraction > 0.005).toList();

    if (segments.isEmpty || progress <= 0) return;

    final double gapAngle = segments.length > 1 ? 0.14 : 0.0;
    final double totalAvailableAngle =
        (math.pi * 2) - (gapAngle * segments.length);

    double startAngle = -math.pi / 2;
    for (final seg in segments) {
      final double fullSweep = totalAvailableAngle * seg.fraction;
      final double animatedSweep = (fullSweep * progress).clamp(0.0, math.pi * 2);
      if (animatedSweep > 0.01) {
        final Paint arcPaint = Paint()
          ..color = seg.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round;
        canvas.drawArc(rect, startAngle, animatedSweep, false, arcPaint);
      }
      startAngle += fullSweep + gapAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _MacroRingPainter oldDelegate) {
    return oldDelegate.carbsFraction != carbsFraction ||
        oldDelegate.proteinFraction != proteinFraction ||
        oldDelegate.fatFraction != fatFraction ||
        oldDelegate.progress != progress;
  }
}

class _RingSegment {
  final double fraction;
  final Color color;

  const _RingSegment({required this.fraction, required this.color});
}

/// Thanh tiến độ nạp dinh dưỡng trong ngày kèm nút thêm bữa ăn mới.
class GymDailyFuelHeader extends StatelessWidget {
  final int completedMeals;
  final int totalMeals;
  final VoidCallback? onAddMeal;

  const GymDailyFuelHeader({
    super.key,
    required this.completedMeals,
    required this.totalMeals,
    this.onAddMeal,
  });

  @override
  Widget build(BuildContext context) {
    final double progress = totalMeals > 0
        ? (completedMeals / totalMeals).clamp(0.0, 1.0)
        : 0.0;
    final bool allDone = totalMeals > 0 && completedMeals >= totalMeals;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: allDone
              ? AppColors.statusSuccess.withOpacity(0.45)
              : AppColors.borderCard,
          width: 1.0,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'TIẾN ĐỘ NẠP DINH DƯỠNG',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 2.5),
                    Text(
                      '$completedMeals/$totalMeals bữa đã nạp',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: allDone
                            ? AppColors.statusSuccess
                            : AppColors.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (onAddMeal != null) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: onAddMeal,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.accentPrimary,
                    backgroundColor: AppColors.accentPrimary.withOpacity(0.08),
                    side: BorderSide(
                      color: AppColors.accentPrimary.withOpacity(0.45),
                      width: 1.0,
                    ),
                    minimumSize: const Size(0, 34),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                  child: const Text(
                    '+ Thêm bữa',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 7,
              color: AppColors.bgInput,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: progress),
                    duration: const Duration(milliseconds: 380),
                    curve: Curves.easeOutCubic,
                    builder: (context, val, _) {
                      return Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          width: constraints.maxWidth * val,
                          height: 7,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            gradient: LinearGradient(
                              colors: allDone
                                  ? const [
                                      AppColors.statusSuccess,
                                      AppColors.accentPrimary,
                                    ]
                                  : const [
                                      AppColors.accentSecondary,
                                      AppColors.accentPrimary,
                                    ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Thẻ bữa ăn theo dòng thời gian (Timeline) với màu sắc theo vai trò tập luyện,
/// nút đánh dấu hoàn thành 1 chạm và phân tách từng dòng món ăn + badge kcal.
class GymMealTimelineCard extends StatelessWidget {
  final MealItem meal;
  final int index;
  final bool isLast;
  final VoidCallback? onToggleComplete;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  static final RegExp _trailingKcalRegex = RegExp(
    r'[:\-–]?\s*(\d+\s*kcal)\s*$',
    caseSensitive: false,
  );

  const GymMealTimelineCard({
    super.key,
    required this.meal,
    required this.index,
    required this.isLast,
    this.onToggleComplete,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final String resolvedCategory =
        meal.category ?? MealItem.inferCategory(meal.name, meal.menu);
    final _MealRoleStyle role = _roleStyleFor(resolvedCategory);
    final bool hasTimeLabel =
        meal.timeLabel != null && meal.timeLabel!.trim().isNotEmpty;

    final List<String> menuLines = meal.menu
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Left vertical timeline rail
          SizedBox(
            width: 26,
            child: Column(
              children: [
                const SizedBox(height: 15),
                Container(
                  width: 18,
                  height: 18,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: meal.isCompleted
                        ? AppColors.statusSuccess.withOpacity(0.22)
                        : role.color.withOpacity(0.2),
                    border: Border.all(
                      color: meal.isCompleted
                          ? AppColors.statusSuccess
                          : role.color,
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (meal.isCompleted
                                ? AppColors.statusSuccess
                                : role.color)
                            .withOpacity(0.35),
                        blurRadius: 8,
                        spreadRadius: 0.5,
                      ),
                    ],
                  ),
                  child: meal.isCompleted
                      ? const Icon(
                          Icons.check_rounded,
                          size: 11,
                          color: AppColors.statusSuccess,
                        )
                      : Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: role.color,
                          ),
                        ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            role.color.withOpacity(0.55),
                            AppColors.borderCard,
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Right Meal Card
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
                decoration: BoxDecoration(
                  color: meal.isCompleted
                      ? const Color(0xFF131D1A)
                      : AppColors.bgCard,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: meal.isCompleted
                        ? AppColors.statusSuccess.withOpacity(0.5)
                        : role.color.withOpacity(0.28),
                    width: 1.1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top header row (360px-safe)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(role.icon, size: 17, color: role.color),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            meal.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              decoration: meal.isCompleted
                                  ? TextDecoration.lineThrough
                                  : null,
                              decorationColor: AppColors.textMuted,
                            ),
                          ),
                        ),
                        if (hasTimeLabel) ...[
                          const SizedBox(width: 6),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 96),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.bgInput,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: AppColors.borderCard,
                                  width: 0.9,
                                ),
                              ),
                              child: Text(
                                meal.timeLabel!.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (onEdit != null) ...[
                          const SizedBox(width: 2),
                          IconButton(
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 16,
                              color: AppColors.textMuted,
                            ),
                            tooltip: 'Chỉnh sửa bữa ăn',
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                            onPressed: onEdit,
                          ),
                        ],
                        if (onDelete != null)
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 16,
                              color: AppColors.statusWarning,
                            ),
                            tooltip: 'Xoá bữa ăn',
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                            onPressed: onDelete,
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    // Second compact row: Role badge + 1-tap completion pill
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: role.color.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: role.color.withOpacity(0.45),
                              width: 0.9,
                            ),
                          ),
                          child: Text(
                            role.label,
                            style: TextStyle(
                              color: role.color,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.35,
                            ),
                          ),
                        ),
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: onToggleComplete,
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: meal.isCompleted
                                    ? AppColors.statusSuccess.withOpacity(0.16)
                                    : AppColors.bgInput,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: meal.isCompleted
                                      ? AppColors.statusSuccess
                                          .withOpacity(0.55)
                                      : AppColors.borderCard,
                                  width: 0.9,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (!meal.isCompleted) ...[
                                    const Icon(
                                      Icons.radio_button_unchecked_rounded,
                                      size: 11,
                                      color: AppColors.textMuted,
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                  Text(
                                    meal.isCompleted
                                        ? 'ĐÃ NẠP ✓'
                                        : 'Đánh dấu đã ăn',
                                    style: TextStyle(
                                      color: meal.isCompleted
                                          ? AppColors.statusSuccess
                                          : AppColors.textSecondary,
                                      fontSize: 10.5,
                                      fontWeight: meal.isCompleted
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Structured food bullet rows
                    if (menuLines.isEmpty)
                      const Text(
                        'Chưa có thực đơn chi tiết',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                        ),
                      )
                    else
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: List.generate(menuLines.length, (i) {
                          return Padding(
                            padding: EdgeInsets.only(
                              bottom: i < menuLines.length - 1 ? 6 : 0,
                            ),
                            child: _buildFoodLineRow(menuLines[i], role.color),
                          );
                        }),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFoodLineRow(String rawLine, Color roleColor) {
    final RegExpMatch? match = _trailingKcalRegex.firstMatch(rawLine);
    String foodText = rawLine;
    String? kcalText;

    if (match != null) {
      final String stripped = rawLine.substring(0, match.start).trim();
      if (stripped.isNotEmpty) {
        foodText = stripped;
        kcalText = match.group(1)?.trim();
      }
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: meal.isCompleted
                  ? AppColors.statusSuccess
                  : roleColor.withOpacity(0.9),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            foodText,
            style: TextStyle(
              color: meal.isCompleted
                  ? AppColors.textSecondary.withOpacity(0.85)
                  : AppColors.textSecondary,
              fontSize: 12.5,
              height: 1.38,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        if (kcalText != null && kcalText.isNotEmpty) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.bgInput,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.borderCard, width: 0.8),
            ),
            child: Text(
              kcalText,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ],
    );
  }

  static _MealRoleStyle _roleStyleFor(String category) {
    switch (category) {
      case 'breakfast':
        return const _MealRoleStyle(
          color: _kMealBreakfastGold,
          icon: Icons.wb_sunny_rounded,
          label: 'SÁNG',
        );
      case 'pre_workout':
        return const _MealRoleStyle(
          color: _kMacroFatOrange,
          icon: Icons.bolt_rounded,
          label: 'PRE-WORKOUT',
        );
      case 'post_workout':
        return const _MealRoleStyle(
          color: AppColors.accentPrimary,
          icon: Icons.fitness_center_rounded,
          label: 'POST-WORKOUT',
        );
      case 'lunch':
        return const _MealRoleStyle(
          color: AppColors.accentSecondary,
          icon: Icons.restaurant_rounded,
          label: 'BỮA CHÍNH',
        );
      case 'dinner':
        return const _MealRoleStyle(
          color: _kMealDinnerViolet,
          icon: Icons.nights_stay_rounded,
          label: 'TỐI',
        );
      case 'snack':
      default:
        return const _MealRoleStyle(
          color: AppColors.statusSuccess,
          icon: Icons.apple_rounded,
          label: 'SNACK',
        );
    }
  }
}

class _MealRoleStyle {
  final Color color;
  final IconData icon;
  final String label;

  const _MealRoleStyle({
    required this.color,
    required this.icon,
    required this.label,
  });
}
