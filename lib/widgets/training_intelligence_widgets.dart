import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/biomechanical_load_standards.dart';
import '../core/utils/fitness_calculators.dart';
import '../core/utils/training_intelligence_analyzer.dart';
import 'inbody_analysis_widgets.dart';

/// Bảng điều khiển Khoa học Tập luyện (Progressive Overload, Compensation Tracking, Fatigue Management).
class TrainingIntelligenceDashboardView extends StatelessWidget {
  final TrainingIntelligenceReport report;
  final InBodyTrainingSynergy? inBodySynergy;
  final ValueChanged<String>? onInspectExercise1Rm;

  const TrainingIntelligenceDashboardView({
    super.key,
    required this.report,
    this.inBodySynergy,
    this.onInspectExercise1Rm,
  });

  @override
  Widget build(BuildContext context) {
    if (!report.hasTrainingData) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildEmptyCard(),
          if (inBodySynergy != null) ...[
            const SizedBox(height: 14),
            InBodyTrainingSynergyCard(synergy: inBodySynergy!),
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ExecutivePillarOverviewCard(report: report),
        const SizedBox(height: 14),
        _ProgressiveOverloadCard(
          overload: report.overload,
          onInspectExercise1Rm: onInspectExercise1Rm,
        ),
        const SizedBox(height: 14),
        _CompensationTrackingCard(compensation: report.compensation),
        const SizedBox(height: 14),
        _FatigueManagementCard(fatigue: report.fatigue),
        if (inBodySynergy != null) ...[
          const SizedBox(height: 14),
          InBodyTrainingSynergyCard(synergy: inBodySynergy!),
        ],
      ],
    );
  }

  Widget _buildEmptyCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: buildHoloGlassDecoration(
        accentColor: AppColors.accentSecondary,
        borderOpacity: 0.30,
      ),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.accentSecondary.withOpacity(0.14),
              border: Border.all(
                color: AppColors.accentSecondary.withOpacity(0.35),
              ),
            ),
            child: const Icon(
              Icons.psychology_rounded,
              color: AppColors.accentSecondary,
              size: 28,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Chưa có dữ liệu Khoa học Tập luyện',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            report.headlineRecommendation,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.textSecondary,
              height: 1.45,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _ExecutivePillarOverviewCard extends StatelessWidget {
  final TrainingIntelligenceReport report;

  const _ExecutivePillarOverviewCard({required this.report});

  @override
  Widget build(BuildContext context) {
    final overloadColor = report.overload.multiWeekExercisesCount == 0
        ? AppColors.accentSecondary
        : (report.overload.overloadScorePct >= 60
            ? AppColors.accentPrimary
            : (report.overload.overloadScorePct >= 35
                ? AppColors.statusWarning
                : AppColors.statusDanger));

    final compColor = _compensationColor(report.compensation.riskLevel);
    final fatigueColor = _fatigueColor(report.fatigue.status);

    final String overloadValue = report.overload.multiWeekExercisesCount == 0
        ? '${report.overload.trackedExercises.length} bài'
        : '${report.overload.overloadScorePct.toStringAsFixed(0)}%';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: buildHoloGlassDecoration(
        accentColor: AppColors.accentPrimary,
        borderOpacity: 0.28,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_graph_rounded,
                size: 17,
                color: AppColors.accentPrimary,
              ),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'TỔNG QUAN HIỆU SUẤT (3 TRỤ CỘT)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                    color: AppColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${report.activeWeeksCount} tuần',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _PillarKpiTile(
                  icon: Icons.trending_up_rounded,
                  label: 'Overload',
                  value: overloadValue,
                  sublabel: report.overload.multiWeekExercisesCount == 0
                      ? 'Tuần nền'
                      : '${report.overload.progressingCount}/${report.overload.multiWeekExercisesCount} tăng',
                  color: overloadColor,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _PillarKpiTile(
                  icon: Icons.balance_rounded,
                  label: 'Cân bằng',
                  value: '${report.compensation.balanceScore}',
                  sublabel: report.compensation.riskLabelVi,
                  color: compColor,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _PillarKpiTile(
                  icon: Icons.battery_charging_full_rounded,
                  label: 'Sẵn sàng',
                  value: '${report.fatigue.readinessScore}',
                  sublabel: 'ACWR ${report.fatigue.acwr.toStringAsFixed(2)}',
                  color: fatigueColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.04),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white.withOpacity(0.07)),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.tips_and_updates_rounded,
                  size: 15,
                  color: report.fatigue.deloadRecommended
                      ? AppColors.statusWarning
                      : AppColors.accentPrimary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    report.headlineRecommendation,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PillarKpiTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String sublabel;
  final Color color;

  const _PillarKpiTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.sublabel,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: color,
              height: 1.05,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          Text(
            sublabel,
            style: const TextStyle(
              fontSize: 10,
              color: AppColors.textMuted,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _ProgressiveOverloadCard extends StatelessWidget {
  final OverloadReport overload;
  final ValueChanged<String>? onInspectExercise1Rm;

  const _ProgressiveOverloadCard({
    required this.overload,
    this.onInspectExercise1Rm,
  });

  @override
  Widget build(BuildContext context) {
    final visibleExercises = overload.trackedExercises.take(5).toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: buildHoloGlassDecoration(
        accentColor: AppColors.accentPrimary,
        borderOpacity: 0.25,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.trending_up_rounded,
                size: 18,
                color: AppColors.accentPrimary,
              ),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'PROGRESSIVE OVERLOAD',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                    color: AppColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                'Quá tải tăng tiến',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accentPrimary.withOpacity(0.9),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (overload.overloadedRiskCount > 0)
                _MiniStatusChip(
                  icon: Icons.health_and_safety_rounded,
                  label: '${overload.overloadedRiskCount} Vượt trần',
                  color: AppColors.statusDanger,
                ),
              _MiniStatusChip(
                icon: Icons.arrow_upward_rounded,
                label: '${overload.progressingCount} Tăng tiến',
                color: AppColors.accentPrimary,
              ),
              if (overload.optimalCeilingCount > 0)
                _MiniStatusChip(
                  icon: Icons.verified_rounded,
                  label: '${overload.optimalCeilingCount} Ngưỡng tối ưu',
                  color: AppColors.statusSuccess,
                ),
              _MiniStatusChip(
                icon: Icons.pause_circle_outline_rounded,
                label: '${overload.plateauCount} Chững tải',
                color: AppColors.statusWarning,
              ),
              _MiniStatusChip(
                icon: Icons.arrow_downward_rounded,
                label: '${overload.regressingCount} Sụt tải',
                color: AppColors.statusDanger,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            overload.summaryAdvice,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.textSecondary,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          ...visibleExercises.map(
            (item) => _ExerciseOverloadRow(
              item: item,
              onTap: onInspectExercise1Rm != null
                  ? () => onInspectExercise1Rm!(item.exerciseName)
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseOverloadRow extends StatelessWidget {
  final ExerciseOverloadInsight item;
  final VoidCallback? onTap;

  const _ExerciseOverloadRow({required this.item, this.onTap});

  @override
  Widget build(BuildContext context) {
    final statusColor = _overloadStatusColor(item.status);
    final weightLabel = item.latestWeightKg > 0
        ? '${_fmtKgVal(item.latestWeightKg)}kg × ${item.latestReps}'
        : 'BW × ${item.latestReps}';
    final deltaText = item.weeksTracked < 2
        ? 'Tuần đầu'
        : '${item.e1RmDeltaPct >= 0 ? '+' : ''}${item.e1RmDeltaPct.toStringAsFixed(1)}% 1RM';

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.035),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: statusColor.withOpacity(0.24)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.exerciseName,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      item.statusLabelVi,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      item.role.labelVi,
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  if (item.safeCeilingKg > 0)
                    Text(
                      'Trần ${_fmtKgVal(item.safeCeilingKg)}kg',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: item.status == OverloadStatus.overloadedRisk
                            ? AppColors.statusDanger
                            : AppColors.textMuted,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  const Icon(
                    Icons.fitness_center_rounded,
                    size: 12,
                    color: AppColors.textMuted,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'T${item.latestWeek}: $weightLabel (@${item.latestAvgRpe.toStringAsFixed(1)})',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    flex: 0,
                    child: Text(
                      deltaText,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: statusColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(
                    Icons.flag_rounded,
                    size: 12,
                    color: AppColors.accentSecondary,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.accentSecondary.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Mục tiêu: ${item.nextTargetLabel}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.accentSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: AppColors.textMuted,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Text(
                item.nextTargetDetail,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.textMuted,
                  height: 1.3,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompensationTrackingCard extends StatelessWidget {
  final CompensationReport compensation;

  const _CompensationTrackingCard({required this.compensation});

  @override
  Widget build(BuildContext context) {
    final badgeColor = _compensationColor(compensation.riskLevel);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: buildHoloGlassDecoration(
        accentColor: badgeColor,
        borderOpacity: 0.28,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.balance_rounded, size: 18, color: badgeColor),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'COMPENSATION TRACKING',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                    color: AppColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: badgeColor.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${compensation.balanceScore}/100 • ${compensation.riskLabelVi}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: badgeColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            compensation.summaryAdvice,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.textSecondary,
              height: 1.35,
            ),
          ),
          if (compensation.ratios.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...compensation.ratios.map((r) => _RatioSymmetryRow(metric: r)),
          ],
          const SizedBox(height: 6),
          if (compensation.alerts.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.statusSuccess.withOpacity(0.10),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.statusSuccess.withOpacity(0.28),
                ),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.verified_rounded,
                    size: 16,
                    color: AppColors.statusSuccess,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Chưa phát hiện dấu hiệu bù trừ tải (ego-lift) hoặc đau/lệch trong ghi chú.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            ...compensation.alerts.take(4).map(
                  (a) => Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _compensationColor(a.severity).withOpacity(0.10),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _compensationColor(a.severity).withOpacity(0.32),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            a.severity == CompensationRiskLevel.warning
                                ? Icons.warning_amber_rounded
                                : Icons.info_outline_rounded,
                            size: 16,
                            color: _compensationColor(a.severity),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  a.title,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: _compensationColor(a.severity),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  a.detail,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                    height: 1.35,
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
        ],
      ),
    );
  }
}

class _RatioSymmetryRow extends StatelessWidget {
  final CompensationRatioMetric metric;

  const _RatioSymmetryRow({required this.metric});

  @override
  Widget build(BuildContext context) {
    final color = _compensationColor(metric.severity);
    final share = metric.leftShare;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  metric.title,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                metric.statusLabel,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 8,
              color: Colors.white.withOpacity(0.10),
              child: Stack(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: share,
                      child: Container(
                        color: color,
                      ),
                    ),
                  ),
                  const Center(
                    child: SizedBox(
                      width: 1.5,
                      height: 8,
                      child: ColoredBox(color: Colors.white70),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  metric.leftLabel,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                metric.rightLabel,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FatigueManagementCard extends StatelessWidget {
  final FatigueReport fatigue;

  const _FatigueManagementCard({required this.fatigue});

  @override
  Widget build(BuildContext context) {
    final statusColor = _fatigueColor(fatigue.status);
    // Normalize ACWR from [0.5 .. 1.8] into [0.0 .. 1.0] for marker placement.
    final acwrNorm = ((fatigue.acwr - 0.5) / 1.3).clamp(0.0, 1.0);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: buildHoloGlassDecoration(
        accentColor: statusColor,
        borderOpacity: 0.30,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.battery_charging_full_rounded,
                size: 18,
                color: statusColor,
              ),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'FATIGUE MANAGEMENT & DELOAD',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                    color: AppColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  fatigue.statusLabelVi,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: statusColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 82,
                height: 82,
                child: CustomPaint(
                  painter: _ReadinessRingPainter(
                    progress: fatigue.readinessScore / 100.0,
                    color: statusColor,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${fatigue.readinessScore}',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: statusColor,
                            height: 1.0,
                          ),
                        ),
                        const Text(
                          'Sẵn sàng',
                          style: TextStyle(
                            fontSize: 9.5,
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _FatigueStatLine(
                      icon: Icons.speed_rounded,
                      label: 'ACWR Cấp/Mạn',
                      value: fatigue.acwr.toStringAsFixed(2),
                      color: statusColor,
                    ),
                    const SizedBox(height: 6),
                    _FatigueStatLine(
                      icon: Icons.bolt_rounded,
                      label: 'Mật độ RPE >=9',
                      value: '${fatigue.latestHighRpePct.toStringAsFixed(0)}%',
                      color: fatigue.latestHighRpePct >= 40
                          ? AppColors.statusDanger
                          : AppColors.accentSecondary,
                    ),
                    const SizedBox(height: 6),
                    _FatigueStatLine(
                      icon: Icons.calendar_view_week_rounded,
                      label: 'Tuần nặng liên tiếp',
                      value: '${fatigue.consecutiveHardWeeks} tuần',
                      color: fatigue.consecutiveHardWeeks >= 4
                          ? AppColors.statusWarning
                          : AppColors.textPrimary,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Phổ tải ACWR',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  fatigue.acwrZoneLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: statusColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 14,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  height: 7,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFF38BDF8), // <0.75 light
                        Color(0xFF10B981), // 0.8-1.3 sweet spot
                        Color(0xFF10B981),
                        Color(0xFFF59E0B), // 1.3-1.5 caution
                        Color(0xFFEF4444), // >1.5 spike
                      ],
                      stops: [0.0, 0.25, 0.62, 0.78, 1.0],
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment(acwrNorm * 2.0 - 1.0, 0.0),
                  child: Container(
                    width: 13,
                    height: 13,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(color: statusColor, width: 2.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('0.5', style: TextStyle(fontSize: 9.5, color: AppColors.textMuted)),
              Text('0.8–1.3 Tối ưu',
                  style: TextStyle(fontSize: 9.5, color: AppColors.statusSuccess)),
              Text('1.8+', style: TextStyle(fontSize: 9.5, color: AppColors.textMuted)),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: (fatigue.deloadRecommended
                      ? AppColors.statusWarning
                      : AppColors.statusSuccess)
                  .withOpacity(0.11),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: (fatigue.deloadRecommended
                        ? AppColors.statusWarning
                        : AppColors.statusSuccess)
                    .withOpacity(0.32),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  fatigue.deloadRecommended
                      ? Icons.nightlight_round
                      : Icons.auto_awesome_rounded,
                  size: 16,
                  color: fatigue.deloadRecommended
                      ? AppColors.statusWarning
                      : AppColors.statusSuccess,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fatigue.deloadRecommended
                            ? 'Khuyến nghị Deload ngay'
                            : 'Nhịp Siêu bù đắp (Supercompensation)',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: fatigue.deloadRecommended
                              ? AppColors.statusWarning
                              : AppColors.statusSuccess,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        fatigue.recoveryProtocol,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                          height: 1.38,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FatigueStatLine extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _FatigueStatLine({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 13.5, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _MiniStatusChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _MiniStatusChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadinessRingPainter extends CustomPainter {
  final double progress;
  final Color color;

  const _ReadinessRingPainter({
    required this.progress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 5;
    final bgPaint = Paint()
      ..color = Colors.white.withOpacity(0.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;

    final fgPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, bgPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      fgPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ReadinessRingPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}

Color _overloadStatusColor(OverloadStatus status) {
  switch (status) {
    case OverloadStatus.progressing:
      return AppColors.accentPrimary;
    case OverloadStatus.optimalCeiling:
      return AppColors.statusSuccess;
    case OverloadStatus.plateau:
      return AppColors.statusWarning;
    case OverloadStatus.regressing:
    case OverloadStatus.overloadedRisk:
      return AppColors.statusDanger;
    case OverloadStatus.maintaining:
    case OverloadStatus.baseline:
      return AppColors.accentSecondary;
  }
}

Color _compensationColor(CompensationRiskLevel level) {
  switch (level) {
    case CompensationRiskLevel.balanced:
      return AppColors.statusSuccess;
    case CompensationRiskLevel.caution:
      return AppColors.statusWarning;
    case CompensationRiskLevel.warning:
      return AppColors.statusDanger;
  }
}

Color _fatigueColor(FatigueStatus status) {
  switch (status) {
    case FatigueStatus.optimal:
      return AppColors.statusSuccess;
    case FatigueStatus.moderate:
      return AppColors.accentSecondary;
    case FatigueStatus.high:
      return AppColors.statusWarning;
    case FatigueStatus.deloadRecommended:
      return AppColors.statusDanger;
  }
}

String _fmtKgVal(double kg) {
  return kg % 1 == 0 ? kg.toInt().toString() : kg.toStringAsFixed(1);
}

Color _synergyColor(SynergyVerdict verdict) {
  switch (verdict) {
    case SynergyVerdict.cleanHypertrophy:
      return AppColors.accentPrimary;
    case SynergyVerdict.neuralAdaptation:
    case SynergyVerdict.alignedBaseline:
      return AppColors.accentSecondary;
    case SynergyVerdict.caloricExcessLowStimulus:
      return AppColors.statusWarning;
    case SynergyVerdict.catabolicOverload:
      return AppColors.statusDanger;
    case SynergyVerdict.awaitingData:
      return AppColors.textSecondary;
  }
}

/// Thẻ Tương quan Tập luyện × InBody dùng trên cả màn hình InBody và tab Hiệu suất.
class InBodyTrainingSynergyCard extends StatelessWidget {
  final InBodyTrainingSynergy synergy;

  const InBodyTrainingSynergyCard({super.key, required this.synergy});

  @override
  Widget build(BuildContext context) {
    final accent = _synergyColor(synergy.verdict);
    final overloadVal = synergy.hasTrainingData
        ? '${synergy.overloadScorePct.toStringAsFixed(0)}%'
        : '--';
    final readinessVal =
        synergy.hasTrainingData ? '${synergy.readinessScore}' : '--';
    final kcalVal = synergy.recommendedDailyKcal != null
        ? '${synergy.recommendedDailyKcal}'
        : '--';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: buildHoloGlassDecoration(
        accentColor: accent,
        borderOpacity: 0.30,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.hub_rounded, size: 17, color: accent),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'TƯƠNG QUAN TẬP × INBODY',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                flex: 0,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    synergy.badgeLabel,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            synergy.headline,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _PillarKpiTile(
                  icon: Icons.trending_up_rounded,
                  label: 'Overload',
                  value: overloadVal,
                  sublabel: synergy.smmDelta != null
                      ? 'ΔSMM ${synergy.smmDelta! >= 0 ? "+" : ""}${_fmtKgVal(synergy.smmDelta!)}kg'
                      : 'Tải tăng tiến',
                  color: AppColors.accentPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _PillarKpiTile(
                  icon: Icons.battery_charging_full_rounded,
                  label: 'Sẵn sàng',
                  value: readinessVal,
                  sublabel: 'ACWR ${synergy.acwr.toStringAsFixed(2)}',
                  color: accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _PillarKpiTile(
                  icon: Icons.local_fire_department_rounded,
                  label: 'Calo/ngày',
                  value: kcalVal,
                  sublabel: synergy.recommendedKcalLabel,
                  color: AppColors.accentSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _SynergyInsightLine(
            icon: Icons.trending_up_rounded,
            color: AppColors.accentPrimary,
            text: synergy.hypertrophyInsight,
          ),
          const SizedBox(height: 6),
          _SynergyInsightLine(
            icon: Icons.battery_charging_full_rounded,
            color: accent,
            text: synergy.recoveryNutritionInsight,
          ),
          const SizedBox(height: 6),
          _SynergyInsightLine(
            icon: Icons.balance_rounded,
            color: AppColors.accentSecondary,
            text: synergy.compensationMuscleInsight,
          ),
        ],
      ),
    );
  }
}

class _SynergyInsightLine extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _SynergyInsightLine({
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 13.5, color: color),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}

/// Dải liên kết Compensation Tracking trên tab Cơ thể 3D.
class ProgressCompensationBridgeCard extends StatelessWidget {
  final TrainingIntelligenceReport report;
  final VoidCallback? onOpenPerformanceTab;

  const ProgressCompensationBridgeCard({
    super.key,
    required this.report,
    this.onOpenPerformanceTab,
  });

  @override
  Widget build(BuildContext context) {
    final comp = report.compensation;
    final color = _compensationColor(comp.riskLevel);
    final leadRatio = comp.ratios.isNotEmpty ? comp.ratios.first : null;
    final alertSummary = comp.alerts.isNotEmpty
        ? comp.alerts.first.title
        : (leadRatio?.detail ?? comp.summaryAdvice);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: buildHoloGlassDecoration(
        accentColor: color,
        borderOpacity: 0.28,
        radius: 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.balance_rounded, size: 16, color: color),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'BÙ TRỪ CƠ & CÂN BẰNG TẢI',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${comp.balanceScore}/100 • ${comp.riskLabelVi}',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  alertSummary,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    height: 1.35,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (onOpenPerformanceTab != null) ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: onOpenPerformanceTab,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.accentPrimary.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Hiệu suất →',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.accentPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Thẻ liên kết Progressive Overload + Fatigue Guard + InBody cho bài tập trên tab Sức mạnh 1RM.
class OneRmScienceBridgeCard extends StatelessWidget {
  final String exerciseName;
  final TrainingIntelligenceReport report;
  final InBodyTrainingSynergy? inBodySynergy;
  final VoidCallback? onOpenPerformanceTab;

  const OneRmScienceBridgeCard({
    super.key,
    required this.exerciseName,
    required this.report,
    this.inBodySynergy,
    this.onOpenPerformanceTab,
  });

  @override
  Widget build(BuildContext context) {
    final insight = report.overload.trackedExercises.cast<ExerciseOverloadInsight?>().firstWhere(
      (e) =>
          e != null &&
          FitnessCalculators.isExerciseMatch(e.exerciseName, exerciseName),
      orElse: () => null,
    );

    final bool deloadGuard = report.fatigue.deloadRecommended;
    final Color accent = deloadGuard
        ? AppColors.statusDanger
        : (insight != null
            ? _overloadStatusColor(insight.status)
            : AppColors.accentSecondary);

    final String targetBadge = deloadGuard
        ? 'Ưu tiên Deload • Giữ tạ @7'
        : (insight != null
            ? 'Mục tiêu: ${insight.nextTargetLabel}'
            : 'Chờ dữ liệu quá tải');

    final String detailText = deloadGuard
        ? report.fatigue.recoveryProtocol
        : (insight?.nextTargetDetail ?? report.overload.summaryAdvice);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: buildHoloGlassDecoration(
        accentColor: accent,
        borderOpacity: 0.28,
        radius: 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                deloadGuard ? Icons.nightlight_round : Icons.trending_up_rounded,
                size: 16,
                color: accent,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'KHOA HỌC TĂNG TẢI & PHỤC HỒI',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (inBodySynergy != null && inBodySynergy!.hasTrainingData) ...[
                const SizedBox(width: 6),
                Flexible(
                  flex: 0,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color:
                          _synergyColor(inBodySynergy!.verdict).withOpacity(0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      inBodySynergy!.badgeLabel,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: _synergyColor(inBodySynergy!.verdict),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    targetBadge,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                flex: 0,
                child: Text(
                  'ACWR ${report.fatigue.acwr.toStringAsFixed(2)} • Sẵn sàng ${report.fatigue.readinessScore}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  detailText,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    height: 1.35,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (onOpenPerformanceTab != null) ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: onOpenPerformanceTab,
                  borderRadius: BorderRadius.circular(8),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    child: Text(
                      'Chi tiết →',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.accentPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Dải đánh dấu ACWR & RPE cao theo tuần cho tab Mức tạ & Sets.
class WeeklyAcwrLoadStrip extends StatelessWidget {
  final FatigueReport fatigue;
  final VoidCallback? onOpenPerformanceTab;

  const WeeklyAcwrLoadStrip({
    super.key,
    required this.fatigue,
    this.onOpenPerformanceTab,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = _fatigueColor(fatigue.status);
    final recentWeeks = fatigue.weeklyLoads.length > 5
        ? fatigue.weeklyLoads.sublist(fatigue.weeklyLoads.length - 5)
        : fatigue.weeklyLoads;
    final double chronicRef =
        fatigue.chronicVolumeKg > 0 ? fatigue.chronicVolumeKg : 1.0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: buildHoloGlassDecoration(
        accentColor: statusColor,
        borderOpacity: 0.26,
        radius: 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.speed_rounded, size: 16, color: statusColor),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'NHỊP TẢI TUẦN (ACWR & RPE)',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (onOpenPerformanceTab != null)
                InkWell(
                  onTap: onOpenPerformanceTab,
                  borderRadius: BorderRadius.circular(8),
                  child: Text(
                    'ACWR ${fatigue.acwr.toStringAsFixed(2)} →',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: statusColor,
                    ),
                  ),
                ),
            ],
          ),
          if (recentWeeks.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: recentWeeks.map((w) {
                final bool isSpike = fatigue.chronicVolumeKg > 0 &&
                    (w.totalVolumeKg / chronicRef) > 1.30;
                final bool isHighRpe = w.highRpePct >= 40 || w.avgRpe >= 9.0;
                final Color chipColor = (isSpike || isHighRpe)
                    ? AppColors.statusDanger
                    : AppColors.statusSuccess;
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: chipColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: chipColor.withOpacity(0.32)),
                  ),
                  child: Text(
                    'T${w.weekNumber}: ${w.completedSets}s • @${w.avgRpe.toStringAsFixed(1)}${isSpike ? " ▲" : ""}',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: chipColor,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}
