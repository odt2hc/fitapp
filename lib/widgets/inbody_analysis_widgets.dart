import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/inbody_analyzer.dart';
import '../models/biometrics.dart';
import '../models/client.dart';
import 'body_3d_viewer.dart';

/// Shared futuristic dark-glass decoration for all InBody AI dashboard cards.
BoxDecoration buildHoloGlassDecoration({
  Color accentColor = AppColors.accentSecondary,
  double borderOpacity = 0.32,
  double radius = 18,
}) {
  return BoxDecoration(
    gradient: const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF0C1624),
        Color(0xFF101F30),
        Color(0xFF09121C),
      ],
    ),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(
      color: accentColor.withOpacity(borderOpacity),
      width: 1.1,
    ),
    boxShadow: [
      BoxShadow(
        color: accentColor.withOpacity(0.10),
        blurRadius: 16,
        offset: const Offset(0, 6),
      ),
    ],
  );
}

Color _gradeColor(String grade, {bool isPositiveHigh = false}) {
  final lower = grade.toLowerCase();
  if (lower.contains('--') || lower.contains('chưa')) {
    return AppColors.textMuted;
  }
  if (lower.contains('rất cao') ||
      lower.contains('béo phì') ||
      lower.contains('nguy cơ') ||
      lower.contains('dư thừa')) {
    return AppColors.statusDanger;
  }
  if (lower.contains('cảnh báo') ||
      lower.contains('thừa') ||
      lower.contains('thiếu') ||
      lower.contains('hơi cao') ||
      lower.contains('hơi thấp') ||
      lower.contains('nhẹ cân') ||
      lower.contains('gầy')) {
    return AppColors.statusWarning;
  }
  if (isPositiveHigh && lower.contains('thấp')) {
    return AppColors.statusWarning;
  }
  if (!isPositiveHigh && lower.contains('cao')) {
    return AppColors.statusWarning;
  }
  if (lower.contains('vượt chuẩn') ||
      lower.contains('lý tưởng') ||
      lower.contains('vận động viên') ||
      lower.contains('rất tốt') ||
      lower.contains('xuất sắc')) {
    return AppColors.accentPrimary;
  }
  if (lower.contains('tốt') ||
      lower.contains('chuẩn') ||
      lower.contains('an toàn') ||
      lower.contains('cân đối') ||
      lower.contains('bình thường') ||
      lower.contains('săn chắc') ||
      (isPositiveHigh && lower.contains('cao'))) {
    return AppColors.statusSuccess;
  }
  return AppColors.accentSecondary;
}

/// Thẻ Tổng quan Cơ thể Holographic (Hologram Silhouette + 4 chỉ số cốt lõi).
class InBodyHoloBodyOverviewCard extends StatelessWidget {
  final Client client;
  final Biometrics latest;
  final Biometrics? previous;
  final InBodyStatusAssessment assessment;
  final VoidCallback? onTapWeight;

  const InBodyHoloBodyOverviewCard({
    super.key,
    required this.client,
    required this.latest,
    this.previous,
    required this.assessment,
    this.onTapWeight,
  });

  @override
  Widget build(BuildContext context) {
    final String dateStr = DateFormat('dd/MM/yy').format(latest.date);

    String? weightDeltaText;
    Color weightDeltaColor = AppColors.textMuted;
    if (previous != null) {
      final double diff = latest.weight - previous!.weight;
      final String formatted = diff.toStringAsFixed(1);
      weightDeltaText = diff > 0 ? '+${formatted}kg' : '${formatted}kg';
      if (diff.abs() >= 0.05) {
        if (diff > 0) {
          weightDeltaColor = client.primaryGoal == 'Tăng cân'
              ? AppColors.statusSuccess
              : AppColors.statusWarning;
        } else {
          weightDeltaColor = client.primaryGoal == 'Giảm mỡ'
              ? AppColors.statusSuccess
              : AppColors.accentSecondary;
        }
      }
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: buildHoloGlassDecoration(
        accentColor: AppColors.accentSecondary,
        borderOpacity: 0.34,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Row (360px-safe)
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: AppColors.accentSecondary,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.accentSecondary.withOpacity(0.75),
                      blurRadius: 6,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Tổng quan cơ thể',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF07101A).withOpacity(0.75),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: AppColors.accentSecondary.withOpacity(0.22),
                    width: 0.9,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 10.5,
                      color: Color(0xFF7DD3FC),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      dateStr,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (latest.inBodyScore != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.accentPrimary.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: AppColors.accentPrimary.withOpacity(0.45),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.stars_rounded,
                        size: 12,
                        color: AppColors.accentPrimary,
                      ),
                      const SizedBox(width: 3.5),
                      Text(
                        '${latest.inBodyScore}/100',
                        style: const TextStyle(
                          color: AppColors.accentPrimary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),

          // Interactive 3D Hologram Model Stage + 4 Floating Corner Metrics
          SizedBox(
            height: 262,
            child: Stack(
              children: [
                const Positioned.fill(
                  child: Human3DHologramStage(
                    initialYaw: 0.0,
                    interactive: true,
                    showHologramWire: true,
                    showPedestal: true,
                  ),
                ),
                Positioned(
                  top: 16,
                  left: 0,
                  child: IgnorePointer(
                    child: SizedBox(
                      width: 96,
                      child: _buildCornerMetric(
                        align: CrossAxisAlignment.start,
                        value: '${client.height.toInt()}',
                        valueColor: AppColors.textPrimary,
                        label: 'Chiều cao',
                        unit: 'cm',
                        unitColor: const Color(0xFF7DD3FC),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 24,
                  left: 0,
                  child: IgnorePointer(
                    child: SizedBox(
                      width: 96,
                      child: _buildCornerMetric(
                        align: CrossAxisAlignment.start,
                        value: latest.bodyFatPct != null
                            ? '${latest.bodyFatPct!.toStringAsFixed(1)}%'
                            : '--',
                        valueColor: const Color(0xFF38BDF8),
                        label: 'Tỷ lệ mỡ',
                        unit: assessment.bodyFatGrade,
                        unitColor: _gradeColor(assessment.bodyFatGrade),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 16,
                  right: 0,
                  child: onTapWeight != null
                      ? InkWell(
                          onTap: onTapWeight,
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: 102,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 4, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.accentPrimary.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color:
                                    AppColors.accentPrimary.withOpacity(0.30),
                              ),
                            ),
                            child: _buildCornerMetric(
                              align: CrossAxisAlignment.end,
                              value: latest.weight.toStringAsFixed(1),
                              valueColor: AppColors.textPrimary,
                              label: 'Cân nặng ✎',
                              badgeText: weightDeltaText,
                              badgeColor: weightDeltaColor,
                            ),
                          ),
                        )
                      : IgnorePointer(
                          child: SizedBox(
                            width: 98,
                            child: _buildCornerMetric(
                              align: CrossAxisAlignment.end,
                              value: latest.weight.toStringAsFixed(1),
                              valueColor: AppColors.textPrimary,
                              label: 'Cân nặng (kg)',
                              badgeText: weightDeltaText,
                              badgeColor: weightDeltaColor,
                            ),
                          ),
                        ),
                ),
                Positioned(
                  bottom: 24,
                  right: 0,
                  child: IgnorePointer(
                    child: SizedBox(
                      width: 98,
                      child: _buildCornerMetric(
                        align: CrossAxisAlignment.end,
                        value: latest.skeletalMuscleMass != null
                            ? latest.skeletalMuscleMass!.toStringAsFixed(1)
                            : '--',
                        valueColor: const Color(0xFF34D399),
                        label: 'Cơ xương (kg)',
                        unit: assessment.muscleGrade,
                        unitColor: _gradeColor(
                          assessment.muscleGrade,
                          isPositiveHigh: true,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 4,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF07101A).withOpacity(0.75),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.accentSecondary.withOpacity(0.25),
                            width: 0.8,
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.threesixty_rounded,
                              size: 11,
                              color: Color(0xFF7DD3FC),
                            ),
                            SizedBox(width: 4),
                            Text(
                              '360°',
                              style: TextStyle(
                                color: Color(0xFF7DD3FC),
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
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

  Widget _buildCornerMetric({
    required CrossAxisAlignment align,
    required String value,
    required Color valueColor,
    required String label,
    String? unit,
    Color? unitColor,
    String? badgeText,
    Color? badgeColor,
  }) {
    final bool isRight = align == CrossAxisAlignment.end;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: align,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: isRight ? Alignment.centerRight : Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: TextStyle(
              color: valueColor,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              height: 1.05,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: isRight ? TextAlign.right : TextAlign.left,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (badgeText != null) ...[
          const SizedBox(height: 3),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
            decoration: BoxDecoration(
              color: (badgeColor ?? AppColors.accentSecondary).withOpacity(0.14),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: (badgeColor ?? AppColors.accentSecondary).withOpacity(0.38),
                width: 0.8,
              ),
            ),
            child: Text(
              badgeText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: badgeColor ?? AppColors.accentSecondary,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ] else if (unit != null) ...[
          const SizedBox(height: 1.5),
          Text(
            unit,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: isRight ? TextAlign.right : TextAlign.left,
            style: TextStyle(
              color: unitColor ?? const Color(0xFF7DD3FC),
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
    );
  }
}

/// Thẻ đồng hồ đo BMI phát sáng (Arc Gauge + Spectrum Bar) - 360px-safe.
class InBodyBmiGaugeCard extends StatelessWidget {
  final double bmi;
  final String bmiLabel;

  const InBodyBmiGaugeCard({
    super.key,
    required this.bmi,
    required this.bmiLabel,
  });

  @override
  Widget build(BuildContext context) {
    final Color gradeColor = _gradeColor(bmiLabel);
    final double barFraction = ((bmi - 14.0) / 20.0).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: buildHoloGlassDecoration(
        accentColor: gradeColor,
        borderOpacity: 0.30,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.accessibility_new_rounded,
                size: 14,
                color: gradeColor,
              ),
              const SizedBox(width: 5),
              const Expanded(
                child: Text(
                  'BMI',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Arc Gauge
          Center(
            child: SizedBox(
              width: 112,
              height: 102,
              child: CustomPaint(
                painter: _BmiArcGaugePainter(
                  bmi: bmi,
                  accentColor: gradeColor,
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            bmi.toStringAsFixed(1),
                            maxLines: 1,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                              height: 1.0,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          bmiLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: gradeColor,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),

          // Spectrum bar with live indicator dot (IntrinsicHeight-safe)
          SizedBox(
            height: 11,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  height: 5,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFF38BDF8),
                        Color(0xFF10B981),
                        Color(0xFFF59E0B),
                        Color(0xFFEF4444),
                      ],
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment(barFraction * 2.0 - 1.0, 0.0),
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: gradeColor, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: gradeColor.withOpacity(0.75),
                          blurRadius: 6,
                        ),
                      ],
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
              Text(
                '18.5',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 9.5,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                '25.0',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 9.5,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BmiArcGaugePainter extends CustomPainter {
  final double bmi;
  final Color accentColor;

  const _BmiArcGaugePainter({
    required this.bmi,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height * 0.52);
    final double radius = math.min(size.width, size.height) * 0.44;
    final Rect arcRect = Rect.fromCircle(center: center, radius: radius);

    const double startAngle = (145.0 * math.pi) / 180.0;
    const double totalSweep = (250.0 * math.pi) / 180.0;
    final double fraction = ((bmi - 14.0) / 20.0).clamp(0.05, 1.0);
    final double activeSweep = totalSweep * fraction;

    // Background track
    final Paint trackPaint = Paint()
      ..color = Colors.white.withOpacity(0.09)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arcRect, startAngle, totalSweep, false, trackPaint);

    // Neon gradient arc
    const SweepGradient sweepShader = SweepGradient(
      center: Alignment.center,
      startAngle: startAngle,
      endAngle: startAngle + totalSweep,
      colors: [
        Color(0xFF38BDF8),
        Color(0xFF10B981),
        Color(0xFFCCFF00),
        Color(0xFFF59E0B),
        Color(0xFFEF4444),
      ],
      transform: GradientRotation(0),
    );

    final Paint glowPaint = Paint()
      ..color = accentColor.withOpacity(0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arcRect, startAngle, activeSweep, false, glowPaint);

    final Paint activePaint = Paint()
      ..shader = sweepShader.createShader(arcRect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arcRect, startAngle, activeSweep, false, activePaint);

    // Indicator tip dot
    final double tipAngle = startAngle + activeSweep;
    final Offset tip = Offset(
      center.dx + radius * math.cos(tipAngle),
      center.dy + radius * math.sin(tipAngle),
    );
    canvas.drawCircle(
      tip,
      5.2,
      Paint()..color = accentColor.withOpacity(0.55),
    );
    canvas.drawCircle(tip, 3.0, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _BmiArcGaugePainter oldDelegate) =>
      oldDelegate.bmi != bmi || oldDelegate.accentColor != accentColor;
}

/// Thẻ Vòng tròn Năng lượng (TDEE Ring + BMR / Vận động) - 360px-safe.
class InBodyEnergyRingCard extends StatelessWidget {
  final double bmr;
  final double tdee;
  final double activityFactor;

  const InBodyEnergyRingCard({
    super.key,
    required this.bmr,
    required this.tdee,
    required this.activityFactor,
  });

  @override
  Widget build(BuildContext context) {
    final double bmrRatio = tdee > 0 ? (bmr / tdee).clamp(0.25, 0.90) : 0.65;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: buildHoloGlassDecoration(
        accentColor: const Color(0xFF34D399),
        borderOpacity: 0.28,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(
                Icons.local_fire_department_rounded,
                size: 14,
                color: Color(0xFF34D399),
              ),
              SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Năng lượng',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Donut Ring
          Center(
            child: SizedBox(
              width: 112,
              height: 102,
              child: CustomPaint(
                painter: _EnergyDonutPainter(bmrRatio: bmrRatio),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.bolt_rounded,
                        size: 14,
                        color: Color(0xFF38BDF8),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${tdee.toInt()}',
                          maxLines: 1,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            height: 1.05,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const Text(
                        'kcal',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),

          // 2-line compact dot legend
          _buildLegendRow(
            dotColor: const Color(0xFF38BDF8),
            label: 'BMR',
            value: '${bmr.toInt()}',
            valueColor: AppColors.textPrimary,
          ),
          const SizedBox(height: 4),
          _buildLegendRow(
            dotColor: const Color(0xFF34D399),
            label: 'Vận động',
            value: '${activityFactor}x',
            valueColor: const Color(0xFF34D399),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendRow({
    required Color dotColor,
    required String label,
    required String value,
    required Color valueColor,
  }) {
    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _EnergyDonutPainter extends CustomPainter {
  final double bmrRatio;

  const _EnergyDonutPainter({required this.bmrRatio});

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = math.min(size.width, size.height) * 0.43;
    final Rect rect = Rect.fromCircle(center: center, radius: radius);

    // Subtle track
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white.withOpacity(0.08)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8.5,
    );

    const double gap = 0.14;
    const double start = -math.pi / 2 + gap / 2;
    const double usable = 2 * math.pi - 2 * gap;
    final double bmrSweep = usable * bmrRatio;
    final double activeSweep = usable * (1.0 - bmrRatio);

    // Segment 1: BMR (Cyan/Blue)
    canvas.drawArc(
      rect,
      start,
      bmrSweep,
      false,
      Paint()
        ..color = const Color(0x2E38BDF8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 13
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      rect,
      start,
      bmrSweep,
      false,
      Paint()
        ..color = const Color(0xFF38BDF8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8.5
        ..strokeCap = StrokeCap.round,
    );

    // Segment 2: Active Burn (Emerald)
    final double seg2Start = start + bmrSweep + gap;
    canvas.drawArc(
      rect,
      seg2Start,
      activeSweep,
      false,
      Paint()
        ..color = const Color(0x2E34D399)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 13
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      rect,
      seg2Start,
      activeSweep,
      false,
      Paint()
        ..color = const Color(0xFF34D399)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _EnergyDonutPainter oldDelegate) =>
      oldDelegate.bmrRatio != bmrRatio;
}

/// Thẻ Phân tích Cơ thể kiểu "Body Fat Analyzer": PBF % + Neon Sparkline + Khối nạc / Khối mỡ / Nội tạng + Tips thu gọn.
class InBodyCurrentStatusCard extends StatefulWidget {
  final InBodyStatusAssessment assessment;
  final Biometrics latest;
  final List<Biometrics> historyLogs;

  const InBodyCurrentStatusCard({
    super.key,
    required this.assessment,
    required this.latest,
    this.historyLogs = const [],
  });

  @override
  State<InBodyCurrentStatusCard> createState() =>
      _InBodyCurrentStatusCardState();
}

class _InBodyCurrentStatusCardState extends State<InBodyCurrentStatusCard> {
  bool _showTips = false;

  @override
  Widget build(BuildContext context) {
    final assessment = widget.assessment;
    final latest = widget.latest;
    final String dateStr = DateFormat('dd/MM/yy').format(latest.date);

    final Color fatColor = _gradeColor(assessment.bodyFatGrade);
    final Color muscleColor = _gradeColor(
      assessment.muscleGrade,
      isPositiveHigh: true,
    );
    final Color visceralColor = _gradeColor(assessment.visceralFatGrade);

    final double? fatMassKg = latest.bodyFatPct != null
        ? latest.weight * latest.bodyFatPct! / 100.0
        : null;
    final double? leanMassKg =
        fatMassKg != null ? (latest.weight - fatMassKg) : null;

    // Extract chronological PBF values for sparkline
    final List<double> fatSeries = [];
    if (widget.historyLogs.isNotEmpty) {
      final sorted = List<Biometrics>.from(widget.historyLogs)
        ..sort((a, b) => a.date.compareTo(b.date));
      for (final log in sorted) {
        if (log.bodyFatPct != null) {
          fatSeries.add(log.bodyFatPct!);
        }
      }
    }
    if (fatSeries.isEmpty && latest.bodyFatPct != null) {
      fatSeries.add(latest.bodyFatPct!);
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: buildHoloGlassDecoration(
        accentColor: AppColors.accentSecondary,
        borderOpacity: 0.28,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Single-row compact header (360px-safe)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Icon(
                Icons.analytics_outlined,
                color: AppColors.accentSecondary,
                size: 16,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'PHÂN TÍCH CƠ THỂ',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.accentSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.55,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF07101A).withOpacity(0.75),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: AppColors.accentSecondary.withOpacity(0.22),
                    width: 0.9,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 10.5,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      dateStr,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (latest.inBodyScore != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.accentPrimary.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: AppColors.accentPrimary.withOpacity(0.45),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.stars_rounded,
                        size: 12,
                        color: AppColors.accentPrimary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${latest.inBodyScore}/100',
                        style: const TextStyle(
                          color: AppColors.accentPrimary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),

          // Top split: Body Fat % + Neon Trend Sparkline
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Tỷ lệ mỡ (PBF)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        latest.bodyFatPct != null
                            ? '${latest.bodyFatPct!.toStringAsFixed(1)}%'
                            : '--',
                        maxLines: 1,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 25,
                          fontWeight: FontWeight.w900,
                          height: 1.0,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      assessment.bodyFatGrade,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fatColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 5,
                child: SizedBox(
                  height: 58,
                  child: CustomPaint(
                    painter: _NeonSparklinePainter(
                      values: fatSeries,
                      lineColor: const Color(0xFF34D399),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Middle 3-column Body Composition Split (Khối nạc | Khối mỡ | Nội tạng)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF07101A).withOpacity(0.68),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: AppColors.accentSecondary.withOpacity(0.16),
              ),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: _buildCompColumn(
                      icon: Icons.fitness_center_rounded,
                      iconColor: const Color(0xFF34D399),
                      label: 'Khối nạc',
                      value: leanMassKg != null
                          ? '${leanMassKg.toStringAsFixed(1)} kg'
                          : (assessment.muscleRatioPct != null
                              ? '${assessment.muscleRatioPct!.toStringAsFixed(1)}%'
                              : '--'),
                      subText: assessment.muscleGrade,
                      subColor: muscleColor,
                    ),
                  ),
                  Container(
                    width: 1,
                    color: AppColors.borderCard,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  Expanded(
                    child: _buildCompColumn(
                      icon: Icons.water_drop_outlined,
                      iconColor: const Color(0xFF38BDF8),
                      label: 'Khối mỡ',
                      value: fatMassKg != null
                          ? '${fatMassKg.toStringAsFixed(1)} kg'
                          : '--',
                      subText: latest.skeletalMuscleMass != null
                          ? 'SMM ${assessment.muscleRatioPct?.toStringAsFixed(0) ?? '--'}%'
                          : assessment.bmiLabel,
                      subColor: const Color(0xFF7DD3FC),
                    ),
                  ),
                  Container(
                    width: 1,
                    color: AppColors.borderCard,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  Expanded(
                    child: _buildCompColumn(
                      icon: Icons.shield_outlined,
                      iconColor: visceralColor,
                      label: 'Nội tạng',
                      value: latest.visceralFatLevel != null
                          ? 'Lv.${latest.visceralFatLevel}'
                          : '--',
                      subText: assessment.visceralFatGrade,
                      subColor: visceralColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Concise 1-line AI insight summary + collapsible tips toggle
          Material(
            color: const Color(0xFF07101A).withOpacity(0.60),
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: assessment.recommendations.isEmpty
                  ? null
                  : () => setState(() => _showTips = !_showTips),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.accentSecondary.withOpacity(0.18),
                    width: 0.9,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.auto_awesome_rounded,
                      size: 14,
                      color: AppColors.accentSecondary,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        assessment.overallHeadline,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                        ),
                      ),
                    ),
                    if (assessment.recommendations.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accentPrimary.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.lightbulb_outline_rounded,
                              size: 13,
                              color: AppColors.accentPrimary,
                            ),
                            Icon(
                              _showTips
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              size: 16,
                              color: AppColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          if (_showTips && assessment.recommendations.isNotEmpty) ...[
            const SizedBox(height: 9),
            ...assessment.recommendations.map(
              (rec) => Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1.5),
                      child: Icon(
                        Icons.bolt_rounded,
                        size: 13,
                        color: AppColors.accentPrimary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        rec,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.5,
                          height: 1.35,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCompColumn({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
    required String subText,
    required Color subColor,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 12.5, color: iconColor),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w900,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subText,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: subColor,
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _NeonSparklinePainter extends CustomPainter {
  final List<double> values;
  final Color lineColor;

  const _NeonSparklinePainter({
    required this.values,
    required this.lineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final List<double> pts =
        values.isEmpty ? [18.0, 18.0] : (values.length == 1 ? [values.first, values.first] : values);

    double minV = pts.reduce(math.min);
    double maxV = pts.reduce(math.max);
    if ((maxV - minV).abs() < 0.01) {
      minV -= 1.0;
      maxV += 1.0;
    }

    const double padX = 5;
    const double padY = 8;
    final double usableW = math.max(1.0, size.width - padX * 2);
    final double usableH = math.max(1.0, size.height - padY * 2);

    final List<Offset> offsets = [];
    for (int i = 0; i < pts.length; i++) {
      final double x = padX + (i / (pts.length - 1)) * usableW;
      final double normY = (pts[i] - minV) / (maxV - minV);
      final double y = padY + (1.0 - normY) * usableH;
      offsets.add(Offset(x, y));
    }

    final Path linePath = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (int i = 0; i < offsets.length - 1; i++) {
      final p0 = offsets[i];
      final p1 = offsets[i + 1];
      final double midX = (p0.dx + p1.dx) / 2;
      linePath.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final Path areaPath = Path.from(linePath)
      ..lineTo(offsets.last.dx, size.height)
      ..lineTo(offsets.first.dx, size.height)
      ..close();

    canvas.drawPath(
      areaPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withOpacity(0.32),
            lineColor.withOpacity(0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      linePath,
      Paint()
        ..color = lineColor.withOpacity(0.30)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.0
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawPath(
      linePath,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.1
        ..strokeCap = StrokeCap.round,
    );

    final Offset last = offsets.last;
    canvas.drawCircle(last, 5.2, Paint()..color = lineColor.withOpacity(0.35));
    canvas.drawCircle(last, 3.0, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _NeonSparklinePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.lineColor != lineColor;
}

/// Thẻ so sánh tăng tiến InBody giữa 2 lần đo gần nhất với phong cách Holo Glass.
class InBodyProgressComparisonCard extends StatelessWidget {
  final InBodyProgressComparison comparison;

  const InBodyProgressComparisonCard({
    super.key,
    required this.comparison,
  });

  @override
  Widget build(BuildContext context) {
    final _TrendStyle trendStyle = _styleForTrend(comparison.trend);
    final String rangeText =
        '${DateFormat('dd/MM').format(comparison.previousDate)} → ${DateFormat('dd/MM').format(comparison.latestDate)} (${comparison.daysBetween}d)';

    final List<_DeltaTileData> tiles = [
      _DeltaTileData(
        icon: Icons.monitor_weight_outlined,
        iconColor: AppColors.accentSecondary,
        label: 'Cân',
        rangeValue:
            '${comparison.previousWeight.toStringAsFixed(1)} → ${comparison.latestWeight.toStringAsFixed(1)}kg',
        deltaText: '${_signedDouble(comparison.weightDelta, 1)}kg',
        deltaColor: comparison.weightDelta.abs() < 0.05
            ? AppColors.textMuted
            : AppColors.accentSecondary,
      ),
    ];

    if (comparison.latestSmm != null && comparison.previousSmm != null) {
      final double d =
          comparison.smmDelta ?? (comparison.latestSmm! - comparison.previousSmm!);
      tiles.add(
        _DeltaTileData(
          icon: Icons.fitness_center_rounded,
          iconColor: const Color(0xFF34D399),
          label: 'Cơ',
          rangeValue:
              '${comparison.previousSmm!.toStringAsFixed(1)} → ${comparison.latestSmm!.toStringAsFixed(1)}kg',
          deltaText: '${_signedDouble(d, 1)}kg',
          deltaColor: d > 0.05
              ? AppColors.statusSuccess
              : (d < -0.05 ? AppColors.statusWarning : AppColors.textMuted),
        ),
      );
    }

    if (comparison.latestBodyFatPct != null &&
        comparison.previousBodyFatPct != null) {
      final double d = comparison.bodyFatDelta ??
          (comparison.latestBodyFatPct! - comparison.previousBodyFatPct!);
      tiles.add(
        _DeltaTileData(
          icon: Icons.water_drop_outlined,
          iconColor: const Color(0xFF38BDF8),
          label: 'Mỡ',
          rangeValue:
              '${comparison.previousBodyFatPct!.toStringAsFixed(1)} → ${comparison.latestBodyFatPct!.toStringAsFixed(1)}%',
          deltaText: '${_signedDouble(d, 1)}%',
          deltaColor: d < -0.05
              ? AppColors.statusSuccess
              : (d > 0.05 ? AppColors.statusWarning : AppColors.textMuted),
        ),
      );
    }

    if (comparison.latestVisceralFat != null &&
        comparison.previousVisceralFat != null) {
      final int d = comparison.visceralFatDelta ??
          (comparison.latestVisceralFat! - comparison.previousVisceralFat!);
      tiles.add(
        _DeltaTileData(
          icon: Icons.shield_outlined,
          iconColor: AppColors.textSecondary,
          label: 'Nội tạng',
          rangeValue:
              'Lv.${comparison.previousVisceralFat} → Lv.${comparison.latestVisceralFat}',
          deltaText: _signedInt(d),
          deltaColor: d < 0
              ? AppColors.statusSuccess
              : (d > 0 ? AppColors.statusWarning : AppColors.textMuted),
        ),
      );
    }

    if (comparison.latestScore != null && comparison.previousScore != null) {
      final int d = comparison.scoreDelta ??
          (comparison.latestScore! - comparison.previousScore!);
      tiles.add(
        _DeltaTileData(
          icon: Icons.stars_rounded,
          iconColor: AppColors.accentPrimary,
          label: 'Điểm',
          rangeValue:
              '${comparison.previousScore} → ${comparison.latestScore}',
          deltaText: _signedInt(d),
          deltaColor: d > 0
              ? AppColors.statusSuccess
              : (d < 0 ? AppColors.statusWarning : AppColors.textMuted),
        ),
      );
    }

    final List<Widget> gridRows = [];
    for (int i = 0; i < tiles.length; i += 2) {
      final bool hasSecond = i + 1 < tiles.length;
      gridRows.add(
        Padding(
          padding: EdgeInsets.only(bottom: i + 2 < tiles.length ? 10 : 0),
          child: Row(
            children: [
              Expanded(child: _buildDeltaTile(tiles[i])),
              if (hasSecond) ...[
                const SizedBox(width: 10),
                Expanded(child: _buildDeltaTile(tiles[i + 1])),
              ],
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: buildHoloGlassDecoration(
        accentColor: trendStyle.color,
        borderOpacity: 0.30,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Single-row header (360px-safe)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(trendStyle.icon, color: trendStyle.color, size: 17),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'TIẾN TRIỂN',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: trendStyle.color,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 145),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: trendStyle.color.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: trendStyle.color.withOpacity(0.5),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    comparison.verdictBadge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: trendStyle.color,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),

          // Minimal inline date range
          Row(
            children: [
              const Icon(
                Icons.date_range_rounded,
                size: 12,
                color: AppColors.textMuted,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  rangeText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Responsive 2-column icon-first delta tiles
          ...gridRows,
        ],
      ),
    );
  }

  Widget _buildDeltaTile(_DeltaTileData data) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFF07101A).withOpacity(0.72),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: AppColors.accentSecondary.withOpacity(0.16),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: data.iconColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(data.icon, size: 13, color: data.iconColor),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  data.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: data.deltaColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: data.deltaColor.withOpacity(0.4),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  data.deltaText,
                  style: TextStyle(
                    color: data.deltaColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              data.rangeValue,
              maxLines: 1,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _signedDouble(double val, int decimals) {
    final String formatted = val.toStringAsFixed(decimals);
    if (val > 0) return '+$formatted';
    return formatted;
  }

  static String _signedInt(int val) {
    if (val > 0) return '+$val';
    return '$val';
  }

  static _TrendStyle _styleForTrend(InBodyProgressTrend trend) {
    switch (trend) {
      case InBodyProgressTrend.recomp:
      case InBodyProgressTrend.leanBulk:
        return const _TrendStyle(
          color: AppColors.accentPrimary,
          icon: Icons.trending_up_rounded,
        );
      case InBodyProgressTrend.fatLoss:
      case InBodyProgressTrend.muscleGain:
        return const _TrendStyle(
          color: AppColors.statusSuccess,
          icon: Icons.trending_up_rounded,
        );
      case InBodyProgressTrend.needsAdjustment:
        return const _TrendStyle(
          color: AppColors.statusWarning,
          icon: Icons.warning_amber_rounded,
        );
      case InBodyProgressTrend.stable:
        return const _TrendStyle(
          color: AppColors.accentSecondary,
          icon: Icons.horizontal_rule_rounded,
        );
    }
  }
}

class _DeltaTileData {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String rangeValue;
  final String deltaText;
  final Color deltaColor;

  const _DeltaTileData({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.rangeValue,
    required this.deltaText,
    required this.deltaColor,
  });
}

class _TrendStyle {
  final Color color;
  final IconData icon;

  const _TrendStyle({
    required this.color,
    required this.icon,
  });
}
