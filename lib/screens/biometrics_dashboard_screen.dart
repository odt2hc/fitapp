import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'package:fl_chart/fl_chart.dart';

import '../core/constants/app_colors.dart';
import '../core/utils/biomechanical_load_standards.dart';
import '../core/utils/fitness_calculators.dart';
import '../core/utils/inbody_analyzer.dart';
import '../core/utils/muscle_development_analyzer.dart';
import '../core/utils/training_intelligence_analyzer.dart';
import '../models/client.dart';
import '../models/biometrics.dart';
import '../models/workout_session.dart';
import '../services/firestore_service.dart';
import '../widgets/inbody_analysis_widgets.dart';
import '../widgets/training_intelligence_widgets.dart';
import 'inbody_ocr_scan_screen.dart';

class BiometricsDashboardScreen extends StatefulWidget {
  final Client client;
  final String programId;
  final bool readOnly;
  final List<Biometrics>? overrideBiometrics;
  final List<WorkoutSession>? overrideSessions;

  const BiometricsDashboardScreen({
    super.key,
    required this.client,
    this.programId = 'program_strength_phase3',
    this.readOnly = false,
    this.overrideBiometrics,
    this.overrideSessions,
  });

  @override
  State<BiometricsDashboardScreen> createState() => _BiometricsDashboardScreenState();
}

class _BiometricsDashboardScreenState extends State<BiometricsDashboardScreen> {
  final GlobalKey _historySectionKey = GlobalKey();
  String _chartMetric = 'weight'; // 'weight', 'smm', 'bodyFat'
  Stream<List<Biometrics>>? _biometricsStream;
  Stream<List<WorkoutSession>>? _sessionsStream;
  String? _currentClientId;
  String? _currentProgramId;
  List<Biometrics> _latestStreamLogs = const [];

  void _scrollToHistorySection() {
    final targetCtx = _historySectionKey.currentContext;
    if (targetCtx != null) {
      Scrollable.ensureVisible(
        targetCtx,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_biometricsStream == null ||
        _currentClientId != widget.client.id ||
        _currentProgramId != widget.programId) {
      _currentClientId = widget.client.id;
      _currentProgramId = widget.programId;
      _initStreams();
    }
  }

  void _initStreams() {
    if (widget.overrideBiometrics != null) {
      _biometricsStream = Stream.value(widget.overrideBiometrics!);
    } else {
      final firestore = Provider.of<FirestoreService>(context, listen: false);
      _biometricsStream = firestore.getBiometricsStream(widget.client.id);
    }

    if (widget.overrideSessions != null) {
      _sessionsStream = Stream.value(widget.overrideSessions!);
    } else {
      final firestore = Provider.of<FirestoreService>(context, listen: false);
      _sessionsStream =
          firestore.getAllClientSessionsStream(widget.client.id, widget.programId);
    }
  }

  @override
  void didUpdateWidget(BiometricsDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client.id != widget.client.id ||
        oldWidget.programId != widget.programId ||
        oldWidget.overrideBiometrics != widget.overrideBiometrics ||
        oldWidget.overrideSessions != widget.overrideSessions ||
        oldWidget.readOnly != widget.readOnly) {
      _currentClientId = widget.client.id;
      _currentProgramId = widget.programId;
      _initStreams();
      setState(() {
        _chartMetric = 'weight';
      });
    }
  }

  void _openInBodyScanScreen(BuildContext context, {bool autoPickImage = true}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => InBodyOcrScanScreen(
          client: widget.client,
          autoPickImage: autoPickImage,
        ),
      ),
    );
  }

  void _showAddBiometricsSheet(BuildContext context, [Biometrics? latest]) {
    final double defaultWeight = widget.client.weight ?? latest?.weight ?? (widget.client.isMale ? 68.0 : 52.0);
    final weightCtrl = TextEditingController(text: defaultWeight.toStringAsFixed(1));
    final fatCtrl = TextEditingController(text: latest?.bodyFatPct != null ? latest!.bodyFatPct!.toStringAsFixed(1) : '');
    final smmCtrl = TextEditingController(text: latest?.skeletalMuscleMass != null ? latest!.skeletalMuscleMass!.toStringAsFixed(1) : '');
    final visceralCtrl = TextEditingController(text: latest?.visceralFatLevel != null ? latest!.visceralFatLevel.toString() : '5');
    final scoreCtrl = TextEditingController(text: latest?.inBodyScore != null ? latest!.inBodyScore.toString() : '');
    final noteCtrl = TextEditingController();
    DateTime selectedDate = DateTime.now();
    double activityFactor = latest?.activityFactor ?? 1.55;

    double liveBmr = latest?.bmr != null && latest!.bmr > 0
        ? latest.bmr
        : FitnessCalculators.calculateBMR(
            weightKg: defaultWeight,
            heightCm: widget.client.height,
            age: widget.client.age,
            isMale: widget.client.isMale,
          );
    double liveTdee = latest?.tdee != null && latest!.tdee > 0
        ? latest.tdee
        : FitnessCalculators.calculateTDEE(
            bmr: liveBmr,
            activityFactor: activityFactor,
          );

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
            void updateLiveCalculations() {
              final w = double.tryParse(weightCtrl.text) ?? 70.0;
              liveBmr = FitnessCalculators.calculateBMR(
                weightKg: w,
                heightCm: widget.client.height,
                age: widget.client.age,
                isMale: widget.client.isMale,
              );
              liveTdee = FitnessCalculators.calculateTDEE(
                bmr: liveBmr,
                activityFactor: activityFactor,
              );
              setModalState(() {});
            }

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'GHI NHẬN CHỈ SỐ INBODY',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: AppColors.accentSecondary,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: AppColors.textMuted),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Phím tắt mở AI Camera OCR ngay từ Sheet
                    InkWell(
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => InBodyOcrScanScreen(client: widget.client),
                          ),
                        );
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
                        decoration: BoxDecoration(
                          color: AppColors.accentSecondary.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.accentSecondary.withOpacity(0.4)),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.document_scanner, color: AppColors.accentSecondary, size: 18),
                            SizedBox(width: 8),
                            Text(
                              '📸 QUÉT TỰ ĐỘNG BẰNG AI CAMERA OCR',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppColors.accentSecondary,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Ngày đo
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now().add(const Duration(days: 1)),
                          builder: (context, child) {
                            return Theme(
                              data: ThemeData.dark().copyWith(
                                colorScheme: const ColorScheme.dark(
                                  primary: AppColors.accentSecondary,
                                  surface: AppColors.bgCard,
                                ),
                              ),
                              child: child!,
                            );
                          },
                        );
                        if (picked != null) {
                          setModalState(() => selectedDate = picked);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.bgInput,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.borderCard),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Ngày đo', style: TextStyle(color: AppColors.textMuted)),
                            Text(
                              DateFormat('dd/MM/yyyy').format(selectedDate),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Cân nặng & % Mỡ (Row 1)
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: weightCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Cân nặng (kg)',
                              suffixText: 'kg',
                            ),
                            onChanged: (_) => updateLiveCalculations(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: fatCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Tỷ lệ mỡ (%)',
                              suffixText: '%',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Cơ xương (SMM) & Mỡ nội tạng (Row 2)
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: smmCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Cơ xương (SMM)',
                              suffixText: 'kg',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: visceralCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Mỡ nội tạng',
                              hintText: 'Cấp 1-12',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Mức vận động (Row 3 - FULL WIDTH KHÔNG OVERFLOW)
                    DropdownButtonFormField<double>(
                      value: activityFactor,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Mức vận động (Activity Factor)',
                        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      ),
                      dropdownColor: AppColors.bgCard,
                      items: const [
                        DropdownMenuItem(
                          value: 1.2,
                          child: Text('Ít vận động (ngồi nhiều) • 1.2x', style: TextStyle(fontSize: 13)),
                        ),
                        DropdownMenuItem(
                          value: 1.375,
                          child: Text('Nhẹ (1-3 buổi/tuần) • 1.38x', style: TextStyle(fontSize: 13)),
                        ),
                        DropdownMenuItem(
                          value: 1.55,
                          child: Text('Vừa (3-5 buổi/tuần) • 1.55x (Chuẩn)', style: TextStyle(fontSize: 13)),
                        ),
                        DropdownMenuItem(
                          value: 1.725,
                          child: Text('Nhiều (6-7 buổi/tuần) • 1.73x', style: TextStyle(fontSize: 13)),
                        ),
                      ],
                      onChanged: (val) {
                        activityFactor = val!;
                        updateLiveCalculations();
                      },
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: noteCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Ghi chú lần đo (tùy chọn)',
                        hintText: 'VD: Đo InBody buổi sáng tại phòng tập',
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Live calculation Box: BMR & TDEE
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.bgInput,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.accentSecondary.withOpacity(0.3)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          Column(
                            children: [
                              const Text('BMR TỰ ĐỘNG', style: TextStyle(fontSize: 10, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              Text(
                                '${liveBmr.toInt()} kcal',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.accentSecondary),
                              ),
                            ],
                          ),
                          Container(width: 1, height: 30, color: AppColors.borderCard),
                          Column(
                            children: [
                              const Text('TDEE MỤC TIÊU', style: TextStyle(fontSize: 10, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              Text(
                                '${liveTdee.toInt()} kcal',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.accentPrimary),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accentSecondary,
                        foregroundColor: Colors.black,
                      ),
                      onPressed: () async {
                        final w = double.tryParse(weightCtrl.text.replaceAll(',', '.')) ?? defaultWeight;
                        final f = double.tryParse(fatCtrl.text.replaceAll(',', '.'));
                        final smm = double.tryParse(smmCtrl.text.replaceAll(',', '.'));
                        final v = int.tryParse(visceralCtrl.text);
                        final score = int.tryParse(scoreCtrl.text);
                        final cleanNote = noteCtrl.text.trim();

                        final firestore = Provider.of<FirestoreService>(context, listen: false);
                        final existingHistory = _latestStreamLogs.isNotEmpty
                            ? _latestStreamLogs
                            : firestore.getCachedBiometricsHistory(widget.client.id);
                        final normalizedDate = Biometrics.normalizeMeasurementTimestamp(
                          selectedDate,
                          existingHistory,
                        );

                        final newBio = Biometrics(
                          id: const Uuid().v4(),
                          date: normalizedDate,
                          weight: double.parse(w.toStringAsFixed(1)),
                          bodyFatPct: f,
                          visceralFatLevel: v,
                          bmr: liveBmr,
                          tdee: liveTdee,
                          activityFactor: activityFactor,
                          skeletalMuscleMass: smm,
                          inBodyScore: score,
                          note: cleanNote.isNotEmpty ? cleanNote : 'Ghi nhận phiếu InBody',
                        );

                        await firestore.addBiometrics(widget.client.id, newBio);

                        HapticFeedback.mediumImpact();
                        if (mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                            SnackBar(
                              backgroundColor: AppColors.bgCard,
                              duration: const Duration(seconds: 2),
                              content: Text(
                                '✓ Đã lưu phiếu InBody (${newBio.weight.toStringAsFixed(1)} kg) vào lịch sử!',
                                style: const TextStyle(
                                  color: AppColors.accentSecondary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          );
                        }
                      },
                      child: const Text('LƯU CHỈ SỐ VÀO LỊCH SỬ'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      Future.delayed(const Duration(milliseconds: 300), () {
        weightCtrl.dispose();
        fatCtrl.dispose();
        smmCtrl.dispose();
        visceralCtrl.dispose();
        scoreCtrl.dispose();
        noteCtrl.dispose();
      });
    });
  }

  /// Bottom sheet cập nhật cân nặng nhanh (luôn tạo mốc mới trong lịch sử & quy đổi mức tạ gợi ý)
  void _showQuickWeightSheet(
    BuildContext context,
    List<Biometrics> logs,
  ) {
    final sortedExisting = List<Biometrics>.from(logs)
      ..sort((a, b) => b.date.compareTo(a.date));
    final Biometrics? latestComposite =
        sortedExisting.isNotEmpty ? Biometrics.compositeFromHistory(sortedExisting) : null;
    final double defaultWeight =
        latestComposite?.weight ??
        widget.client.weight ??
        (widget.client.isMale ? 68.0 : 54.0);
    final double activityFactor = latestComposite?.activityFactor ?? 1.55;

    final weightCtrl = TextEditingController(text: defaultWeight.toStringAsFixed(1));
    final noteCtrl = TextEditingController();
    DateTime selectedDate = DateTime.now();
    String? errorMsg;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final parsedWeight =
                double.tryParse(weightCtrl.text.trim().replaceAll(',', '.'));
            final double previewWeight = (parsedWeight != null &&
                    parsedWeight >= 25 &&
                    parsedWeight <= 250)
                ? parsedWeight
                : defaultWeight;

            final double previewBmr = FitnessCalculators.calculateBMR(
              weightKg: previewWeight,
              heightCm: widget.client.height,
              age: widget.client.age,
              isMale: widget.client.isMale,
            );
            final double previewTdee = FitnessCalculators.calculateTDEE(
              bmr: previewBmr,
              activityFactor: activityFactor,
            );

            final previewEntry = Biometrics(
              id: '__preview__',
              date: selectedDate,
              weight: previewWeight,
              bmr: previewBmr,
              tdee: previewTdee,
              activityFactor: activityFactor,
            );

            final simulatedHistory = <Biometrics>[
              previewEntry,
              ...sortedExisting,
            ]..sort((a, b) => b.date.compareTo(a.date));

            final double? refPrevWeight =
                sortedExisting.isNotEmpty ? sortedExisting.first.weight : null;
            final double? deltaKg = refPrevWeight != null
                ? double.parse((previewWeight - refPrevWeight).toStringAsFixed(1))
                : null;

            final squatPreview = BiomechanicalLoadStandards.assessExerciseLoad(
              exerciseName: 'High Bar Deep Squat',
              primaryMuscle: 'Chân',
              equipment: 'Barbell',
              category: 'Compound',
              client: widget.client.copyWith(weight: previewWeight),
              biometricsHistory: simulatedHistory,
            );
            final rdlPreview = BiomechanicalLoadStandards.assessExerciseLoad(
              exerciseName: 'Romanian Deadlift',
              primaryMuscle: 'Chân',
              equipment: 'Barbell',
              category: 'Compound',
              client: widget.client.copyWith(weight: previewWeight),
              biometricsHistory: simulatedHistory,
            );
            final benchPreview = BiomechanicalLoadStandards.assessExerciseLoad(
              exerciseName: 'Barbell Bench Press',
              primaryMuscle: 'Ngực',
              equipment: 'Barbell',
              category: 'Compound',
              client: widget.client.copyWith(weight: previewWeight),
              biometricsHistory: simulatedHistory,
            );

            void adjustWeight(double delta) {
              final cur =
                  double.tryParse(weightCtrl.text.trim().replaceAll(',', '.')) ??
                      defaultWeight;
              final next = (cur + delta).clamp(25.0, 250.0);
              weightCtrl.text = next.toStringAsFixed(1);
              setModalState(() => errorMsg = null);
            }

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 18,
                bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.monitor_weight_rounded,
                            color: AppColors.accentPrimary, size: 20),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'CẬP NHẬT CÂN NẶNG TRONG INBODY',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                              color: AppColors.textPrimary,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: AppColors.textMuted),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Ô nhập cân nặng chính
                    TextField(
                      controller: weightCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: AppColors.accentPrimary,
                      ),
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(
                        labelText: 'Cân nặng hiện tại (kg)',
                        suffixText: 'kg',
                        errorText: errorMsg,
                      ),
                      onChanged: (_) => setModalState(() => errorMsg = null),
                    ),
                    const SizedBox(height: 10),

                    // Nút tăng/giảm nhanh 1 chạm
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: [-1.0, -0.5, -0.2, 0.2, 0.5, 1.0].map((d) {
                        final label = d > 0 ? '+${d.toStringAsFixed(1)}' : d.toStringAsFixed(1);
                        return InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            adjustWeight(d);
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppColors.bgInput,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.borderCard),
                            ),
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: d > 0
                                    ? AppColors.accentPrimary
                                    : AppColors.accentSecondary,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),

                    // Ngày cân & Ghi chú
                    Row(
                      children: [
                        Expanded(
                          flex: 5,
                          child: InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: modalCtx,
                                initialDate: selectedDate,
                                firstDate: DateTime(2020),
                                lastDate:
                                    DateTime.now().add(const Duration(days: 1)),
                                builder: (context, child) {
                                  return Theme(
                                    data: ThemeData.dark().copyWith(
                                      colorScheme: const ColorScheme.dark(
                                        primary: AppColors.accentPrimary,
                                        surface: AppColors.bgCard,
                                      ),
                                    ),
                                    child: child!,
                                  );
                                },
                              );
                              if (picked != null) {
                                setModalState(() => selectedDate = picked);
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 12),
                              decoration: BoxDecoration(
                                color: AppColors.bgInput,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.borderCard),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.calendar_today_outlined,
                                      size: 14, color: AppColors.textMuted),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      DateFormat('dd/MM/yyyy')
                                          .format(selectedDate),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12.5,
                                        color: AppColors.textPrimary,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 6,
                          child: TextField(
                            controller: noteCtrl,
                            style: const TextStyle(fontSize: 12.5),
                            decoration: const InputDecoration(
                              hintText: 'Ghi chú (VD: cân sáng)',
                              contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 11),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Dự báo mức tạ gợi ý & BMR/TDEE theo cân nặng mới
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.bgInput,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: AppColors.accentPrimary.withOpacity(0.32)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.auto_graph_rounded,
                                  size: 15, color: AppColors.accentPrimary),
                              const SizedBox(width: 6),
                              const Expanded(
                                child: Text(
                                  'MỨC TẠ GỢI Ý THEO CÂN NẶNG MỚI',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.accentPrimary,
                                  ),
                                ),
                              ),
                              if (deltaKg != null)
                                Text(
                                  '${deltaKg > 0 ? '+' : ''}${deltaKg.toStringAsFixed(1)}kg',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w900,
                                    color: deltaKg == 0
                                        ? AppColors.textMuted
                                        : (deltaKg > 0
                                            ? AppColors.accentPrimary
                                            : AppColors.accentSecondary),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'BMR ${previewBmr.toInt()} kcal • TDEE ${previewTdee.toInt()} kcal',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _buildLoadPreviewPill('Squat', squatPreview),
                              _buildLoadPreviewPill('RDL', rdlPreview),
                              _buildLoadPreviewPill('Bench', benchPreview),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accentPrimary,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: const Icon(Icons.save_rounded, size: 19),
                      label: const Text(
                        'LƯU CÂN NẶNG & LỊCH SỬ',
                        style: TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 13),
                      ),
                      onPressed: () async {
                        final raw = double.tryParse(
                            weightCtrl.text.trim().replaceAll(',', '.'));
                        if (raw == null || raw < 25 || raw > 250) {
                          setModalState(() =>
                              errorMsg = 'Nhập cân nặng hợp lệ (25–250 kg)');
                          return;
                        }
                        final roundedW =
                            double.parse(raw.toStringAsFixed(1));
                        final cleanNote = noteCtrl.text.trim();
                        final entryBmr = FitnessCalculators.calculateBMR(
                          weightKg: roundedW,
                          heightCm: widget.client.height,
                          age: widget.client.age,
                          isMale: widget.client.isMale,
                        );
                        final entryTdee = FitnessCalculators.calculateTDEE(
                          bmr: entryBmr,
                          activityFactor: activityFactor,
                        );

                        final firestore =
                            Provider.of<FirestoreService>(context, listen: false);
                        final existingLogs = sortedExisting.isNotEmpty
                            ? sortedExisting
                            : firestore.getCachedBiometricsHistory(widget.client.id);
                        final normalizedDate =
                            Biometrics.normalizeMeasurementTimestamp(
                          selectedDate,
                          existingLogs,
                        );
                        final autoNote = existingLogs.isNotEmpty
                            ? 'Cập nhật cân nặng (${existingLogs.first.weight.toStringAsFixed(1)} → ${roundedW.toStringAsFixed(1)} kg)'
                            : 'Thiết lập cân nặng ban đầu';

                        final created = Biometrics(
                          id: const Uuid().v4(),
                          date: normalizedDate,
                          weight: roundedW,
                          bmr: entryBmr,
                          tdee: entryTdee,
                          activityFactor: activityFactor,
                          note: cleanNote.isNotEmpty ? cleanNote : autoNote,
                        );
                        await firestore.addBiometrics(widget.client.id, created);

                        HapticFeedback.mediumImpact();
                        if (mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                            SnackBar(
                              backgroundColor: AppColors.bgCard,
                              duration: const Duration(seconds: 2),
                              content: Text(
                                '✓ Đã lưu cân nặng ${roundedW.toStringAsFixed(1)} kg vào lịch sử & cập nhật gợi ý tạ!',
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
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      Future.delayed(const Duration(milliseconds: 300), () {
        weightCtrl.dispose();
        noteCtrl.dispose();
      });
    });
  }

  Widget _buildLoadPreviewPill(String label, ExerciseLoadAssessment assessment) {
    final startStr = assessment.starterWorkingKg % 1 == 0
        ? '${assessment.starterWorkingKg.toInt()}'
        : assessment.starterWorkingKg.toStringAsFixed(1);
    final optStr = assessment.optimalWorkingMaxKg % 1 == 0
        ? '${assessment.optimalWorkingMaxKg.toInt()}'
        : assessment.optimalWorkingMaxKg.toStringAsFixed(1);
    final ceilStr = assessment.injuryRiskCeilingKg % 1 == 0
        ? '${assessment.injuryRiskCeilingKg.toInt()}'
        : assessment.injuryRiskCeilingKg.toStringAsFixed(1);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderCard),
      ),
      child: Text(
        '$label: $startStr–$optStr kg (trần $ceilStr)',
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  Widget _buildWeightTrackerAndRecommendCard(
    BuildContext context,
    List<Biometrics> logs,
  ) {
    final trajectory = BiomechanicalLoadStandards.analyzeWeightTrajectory(
      biometricsHistory: logs,
      client: widget.client,
    );
    final squat = BiomechanicalLoadStandards.assessExerciseLoad(
      exerciseName: 'High Bar Deep Squat',
      primaryMuscle: 'Chân',
      equipment: 'Barbell',
      category: 'Compound',
      client: widget.client,
      biometricsHistory: logs,
    );
    final rdl = BiomechanicalLoadStandards.assessExerciseLoad(
      exerciseName: 'Romanian Deadlift',
      primaryMuscle: 'Chân',
      equipment: 'Barbell',
      category: 'Compound',
      client: widget.client,
      biometricsHistory: logs,
    );
    final bench = BiomechanicalLoadStandards.assessExerciseLoad(
      exerciseName: 'Barbell Bench Press',
      primaryMuscle: 'Ngực',
      equipment: 'Barbell',
      category: 'Compound',
      client: widget.client,
      biometricsHistory: logs,
    );

    final Color phaseColor;
    switch (trajectory.phase) {
      case WeightTrendPhase.leanGain:
        phaseColor = AppColors.accentPrimary;
        break;
      case WeightTrendPhase.rapidCut:
        phaseColor = AppColors.statusDanger;
        break;
      case WeightTrendPhase.steadyCut:
      case WeightTrendPhase.rapidBulk:
        phaseColor = AppColors.statusWarning;
        break;
      case WeightTrendPhase.stable:
        phaseColor = AppColors.accentSecondary;
        break;
    }

    String fmtSigned(double v) {
      final sign = v > 0 ? '+' : '';
      return v % 1 == 0
          ? '$sign${v.toInt()} kg'
          : '$sign${v.toStringAsFixed(1)} kg';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: buildHoloGlassDecoration(
        accentColor: phaseColor,
        borderOpacity: 0.30,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.monitor_weight_rounded, size: 17, color: phaseColor),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'THEO DÕI CÂN NẶNG & MỨC TẠ GỢI Ý',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.4,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: _scrollToHistorySection,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: phaseColor.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${trajectory.entriesCount} mốc',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: phaseColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            trajectory.summaryVi,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: phaseColor,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildWeightKpiBox(
                  label: 'Hiện tại',
                  value: '${trajectory.latestWeightKg.toStringAsFixed(1)} kg',
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildWeightKpiBox(
                  label: 'Đổi gần nhất',
                  value: trajectory.previousWeightKg != null
                      ? fmtSigned(trajectory.recentDeltaKg)
                      : '--',
                  color: trajectory.recentDeltaKg == 0
                      ? AppColors.textSecondary
                      : (trajectory.recentDeltaKg > 0
                          ? AppColors.accentPrimary
                          : AppColors.accentSecondary),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildWeightKpiBox(
                  label: 'Tổng thay đổi',
                  value: trajectory.entriesCount >= 2
                      ? fmtSigned(trajectory.totalDeltaKg)
                      : '--',
                  color: phaseColor,
                ),
              ),
            ],
          ),
          if (logs.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF07101A).withOpacity(0.72),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.receipt_long_rounded,
                          size: 13, color: AppColors.accentSecondary),
                      const SizedBox(width: 5),
                      const Expanded(
                        child: Text(
                          'NHẬT KÝ THAY ĐỔI ĐÃ LƯU',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: AppColors.accentSecondary,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: _scrollToHistorySection,
                        borderRadius: BorderRadius.circular(6),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 2),
                          child: Text(
                            'Xem tất cả (${logs.length}) ↓',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: AppColors.accentPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ...List.generate(
                    logs.length > 3 ? 3 : logs.length,
                    (idx) {
                      final entry = logs[idx];
                      final prev =
                          (idx + 1 < logs.length) ? logs[idx + 1] : null;
                      final double? dKg = prev != null
                          ? double.parse(
                              (entry.weight - prev.weight).toStringAsFixed(1))
                          : null;
                      final String transitionText = prev != null
                          ? '${prev.weight.toStringAsFixed(1)} → ${entry.weight.toStringAsFixed(1)} kg'
                          : 'Mốc đầu: ${entry.weight.toStringAsFixed(1)} kg';
                      final String? dBadge = dKg != null
                          ? '${dKg > 0 ? '+' : ''}${dKg.toStringAsFixed(1)} kg'
                          : null;
                      final Color dColor = dKg == null
                          ? AppColors.accentSecondary
                          : (dKg == 0
                              ? AppColors.textMuted
                              : (dKg > 0
                                  ? AppColors.accentPrimary
                                  : AppColors.accentSecondary));
                      return Padding(
                        padding: EdgeInsets.only(top: idx == 0 ? 0 : 4),
                        child: Row(
                          children: [
                            Text(
                              DateFormat('dd/MM • HH:mm').format(entry.date),
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: AppColors.textMuted,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                transitionText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                            if (dBadge != null) ...[
                              const SizedBox(width: 6),
                              Text(
                                dBadge,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w900,
                                  color: dColor,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          const Text(
            'Ngưỡng tạ khuyến nghị & trần bảo vệ theo cân nặng hiện tại:',
            style: TextStyle(
              fontSize: 10.5,
              color: AppColors.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _buildLoadPreviewPill('Squat', squat),
              _buildLoadPreviewPill('RDL', rdl),
              _buildLoadPreviewPill('Bench', bench),
            ],
          ),
          if (!widget.readOnly) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accentPrimary,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(
                          vertical: 10, horizontal: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.monitor_weight_outlined,
                        size: 16, color: Colors.black),
                    label: const Text(
                      'CẬP NHẬT CÂN NẶNG',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 11.5,
                      ),
                    ),
                    onPressed: () => _showQuickWeightSheet(context, logs),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.accentSecondary,
                      side: BorderSide(
                        color: AppColors.accentSecondary.withOpacity(0.65),
                      ),
                      padding: const EdgeInsets.symmetric(
                          vertical: 10, horizontal: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.post_add_rounded, size: 16),
                    label: const Text(
                      '+ INBODY ĐẦY ĐỦ',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 11.5,
                      ),
                    ),
                    onPressed: () => _showAddBiometricsSheet(
                      context,
                      logs.isNotEmpty ? Biometrics.compositeFromHistory(logs) : null,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWeightKpiBox({
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF07101A).withOpacity(0.75),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              color: AppColors.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final firestore = widget.overrideBiometrics != null && widget.overrideSessions != null
        ? null
        : Provider.of<FirestoreService>(context, listen: false);

    return Scaffold(
      backgroundColor: const Color(0xFF070D14),
      appBar: AppBar(
        backgroundColor: const Color(0xFF070D14),
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.client.fullName,
              maxLines: 1,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '${widget.client.gender} • ${widget.client.age}t • ${widget.client.height.toInt()}cm • ${widget.client.primaryGoal}',
              maxLines: 1,
              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: widget.readOnly
            ? null
            : [
                IconButton(
                  icon: const Icon(Icons.monitor_weight_outlined,
                      color: AppColors.accentPrimary, size: 20),
                  tooltip: 'Cập nhật cân nặng nhanh',
                  constraints:
                      const BoxConstraints(minWidth: 34, minHeight: 34),
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  onPressed: () =>
                      _showQuickWeightSheet(context, _latestStreamLogs),
                ),
                IconButton(
                  icon: const Icon(Icons.post_add_rounded,
                      color: AppColors.textPrimary, size: 20),
                  tooltip: 'Nhập chỉ số InBody',
                  constraints:
                      const BoxConstraints(minWidth: 34, minHeight: 34),
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _showAddBiometricsSheet(
                    context,
                    _latestStreamLogs.isNotEmpty
                        ? Biometrics.compositeFromHistory(_latestStreamLogs)
                        : null,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.camera_alt,
                      color: AppColors.accentSecondary, size: 20),
                  tooltip: 'Quét / Tải ảnh InBody OCR',
                  constraints:
                      const BoxConstraints(minWidth: 34, minHeight: 34),
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  onPressed: () =>
                      _openInBodyScanScreen(context, autoPickImage: false),
                ),
                const SizedBox(width: 4),
              ],
      ),
      body: RefreshIndicator(
        color: AppColors.accentPrimary,
        backgroundColor: AppColors.bgCard,
        onRefresh: () async {
          if (widget.readOnly || firestore == null) return;
          await firestore.refreshBiometrics(widget.client.id);
          await firestore.refreshProgramSessions(
              widget.client.id, widget.programId);
        },
        child: StreamBuilder<List<Biometrics>>(
          stream: _biometricsStream,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator(color: AppColors.accentSecondary));
            }

            final rawLogs = snapshot.data ?? [];
            final logs = List<Biometrics>.from(rawLogs)
              ..sort((a, b) => b.date.compareTo(a.date));
            _latestStreamLogs = logs;

            // Nếu chưa có bản ghi InBody, hiển thị màn hình Onboarding thiết lập mốc đo ban đầu
            if (logs.isEmpty) {
              return _buildEmptyState(context);
            }

            final compositeLatest = Biometrics.compositeFromHistory(logs);
            final previous = logs.length > 1 ? logs[1] : null;
            final statusAssessment = InBodyAnalyzer.evaluateCurrentStatus(
              latest: compositeLatest,
              client: widget.client,
            );
            final progressComparison = InBodyAnalyzer.compareProgress(
              latest: compositeLatest,
              previous: previous,
              client: widget.client,
            );

            return StreamBuilder<List<WorkoutSession>>(
              stream: _sessionsStream,
              builder: (context, sessionSnap) {
                final sessions = sessionSnap.data ?? const <WorkoutSession>[];
                final bodyReport = MuscleDevelopmentAnalyzer.evaluate(
                  sessions: sessions,
                  selectedWeek: null,
                );
                final trainingReport = TrainingIntelligenceAnalyzer.evaluate(
                  sessions: sessions,
                  bodyReport: bodyReport,
                  client: widget.client,
                  latestBiometrics: compositeLatest,
                  biometricsHistory: logs,
                );
                final synergy = TrainingIntelligenceAnalyzer.evaluateInBodySynergy(
                  training: trainingReport,
                  latest: compositeLatest,
                  previous: previous,
                  client: widget.client,
                  bodyReport: bodyReport,
                );

                return SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Holographic Body Overview (Silhouette + 4 Core Stats)
                      InBodyHoloBodyOverviewCard(
                        client: widget.client,
                        latest: compositeLatest,
                        previous: previous,
                        assessment: statusAssessment,
                        onTapWeight: widget.readOnly
                            ? null
                            : () => _showQuickWeightSheet(context, logs),
                      ),

                      const SizedBox(height: 12),

                      // 1b. Quick Weight Check-In & Trajectory-Driven Weight Recommendations
                      _buildWeightTrackerAndRecommendCard(context, logs),

                      const SizedBox(height: 12),

                      // 2. BMI Arc Gauge & Energy TDEE/BMR Ring Side-by-Side
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: InBodyBmiGaugeCard(
                                bmi: statusAssessment.bmi,
                                bmiLabel: statusAssessment.bmiLabel,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: InBodyEnergyRingCard(
                                bmr: compositeLatest.bmr,
                                tdee: compositeLatest.tdee,
                                activityFactor: compositeLatest.activityFactor,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      // 3. Body Fat & Composition Analyzer + Conditional Progress Comparison
                      InBodyCurrentStatusCard(
                        assessment: statusAssessment,
                        latest: compositeLatest,
                        historyLogs: logs,
                      ),
                      if (progressComparison != null) ...[
                        const SizedBox(height: 12),
                        InBodyProgressComparisonCard(comparison: progressComparison),
                      ],

                      const SizedBox(height: 12),

                      // 3b. Cross-Analysis: Progressive Overload, Compensation & Fatigue x InBody
                      InBodyTrainingSynergyCard(synergy: synergy),

                      const SizedBox(height: 20),

                      // 4. Chart Section with Tabs (Kg / SMM / % Mỡ)
                      _buildChartCard(logs),

                      const SizedBox(height: 24),

                  // 3. Biometrics History List
                  Row(
                    key: _historySectionKey,
                    children: [
                      const Icon(Icons.history_rounded, size: 16, color: AppColors.textMuted),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'LỊCH SỬ THAY ĐỔI CÂN NẶNG & INBODY',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.6,
                            color: AppColors.textMuted,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.bgCard,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: AppColors.borderCard),
                        ),
                        child: Text(
                          '${logs.length}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textSecondary,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  _buildHistoryList(logs),
                  const SizedBox(height: 28),
                ],
              ),
            );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildChartCard(List<Biometrics> logs) {
    // Sắp xếp tăng dần theo ngày để vẽ biểu đồ từ trái qua phải
    final sorted = List<Biometrics>.from(logs)..sort((a, b) => a.date.compareTo(b.date));

    if (sorted.length == 1) {
      final single = sorted.first;
      return Container(
        padding: const EdgeInsets.all(14.0),
        decoration: buildHoloGlassDecoration(
          accentColor: AppColors.accentSecondary,
          borderOpacity: 0.24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.show_chart_rounded, color: AppColors.accentSecondary, size: 17),
                SizedBox(width: 6),
                Text(
                  'BIỂU ĐỒ',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF07101A).withOpacity(0.72),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.accentSecondary.withOpacity(0.16)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.flag_circle_rounded, color: AppColors.accentSecondary, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Mốc đầu ${single.weight.toStringAsFixed(1)}kg (${DateFormat('dd/MM/yyyy').format(single.date)}) — cần thêm 1 lần đo để vẽ biểu đồ.',
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary, height: 1.3),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final spots = <FlSpot>[];
    for (int i = 0; i < sorted.length; i++) {
      double val;
      if (_chartMetric == 'weight') {
        val = sorted[i].weight;
      } else if (_chartMetric == 'smm') {
        val = sorted[i].skeletalMuscleMass ?? (sorted[i].weight * (widget.client.isMale ? 0.48 : 0.40));
      } else {
        val = sorted[i].bodyFatPct ?? 0.0;
      }
      spots.add(FlSpot(i.toDouble(), val));
    }

    double minY = spots.map((s) => s.y).reduce((a, b) => a < b ? a : b);
    double maxY = spots.map((s) => s.y).reduce((a, b) => a > b ? a : b);
    minY = (minY - 2).clamp(0.0, 500.0);
    maxY = maxY + 2;

    Color lineColor;
    if (_chartMetric == 'weight') {
      lineColor = AppColors.accentSecondary;
    } else if (_chartMetric == 'smm') {
      lineColor = AppColors.accentPrimary;
    } else {
      lineColor = AppColors.statusWarning;
    }

    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: buildHoloGlassDecoration(
        accentColor: lineColor,
        borderOpacity: 0.26,
      ),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.show_chart_rounded, color: AppColors.accentSecondary, size: 17),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'BIỂU ĐỒ',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textPrimary,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _chartSwitchBtn('Kg', 'weight'),
                    const SizedBox(width: 4),
                    _chartSwitchBtn('SMM', 'smm'),
                    const SizedBox(width: 4),
                    _chartSwitchBtn('% Mỡ', 'bodyFat'),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 200,
              child: LineChart(
                LineChartData(
                  minY: minY,
                  maxY: maxY,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (value) => const FlLine(color: AppColors.borderCard, strokeWidth: 1),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 38,
                        getTitlesWidget: (val, meta) => Text(
                          val.toInt().toString(),
                          style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        interval: sorted.length > 6
                            ? (sorted.length / 5).ceilToDouble()
                            : 1.0,
                        getTitlesWidget: (val, meta) {
                          if (val % 1 != 0) return const SizedBox.shrink();
                          final idx = val.toInt();
                          if (idx >= 0 && idx < sorted.length) {
                            final d = sorted[idx].date;
                            final sameDayAsNeighbor = (idx > 0 &&
                                    sorted[idx - 1].date.year == d.year &&
                                    sorted[idx - 1].date.month == d.month &&
                                    sorted[idx - 1].date.day == d.day) ||
                                (idx + 1 < sorted.length &&
                                    sorted[idx + 1].date.year == d.year &&
                                    sorted[idx + 1].date.month == d.month &&
                                    sorted[idx + 1].date.day == d.day);
                            final label = sameDayAsNeighbor
                                ? DateFormat('HH:mm').format(d)
                                : DateFormat('dd/MM').format(d);
                            return Padding(
                              padding: const EdgeInsets.only(top: 8.0),
                              child: Text(
                                label,
                                style: const TextStyle(
                                    color: AppColors.textMuted, fontSize: 10),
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
                      isCurved: true,
                      color: lineColor,
                      barWidth: 3,
                      isStrokeCapRound: true,
                      dotData: const FlDotData(show: true),
                      belowBarData: BarAreaData(
                        show: true,
                        color: lineColor.withOpacity(0.12),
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

  Widget _chartSwitchBtn(String label, String metricKey) {
    final isSelected = _chartMetric == metricKey;
    return InkWell(
      onTap: () => setState(() => _chartMetric = metricKey),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.accentSecondary : AppColors.bgInput,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: isSelected ? Colors.black : AppColors.textMuted,
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryList(List<Biometrics> logs) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: logs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final item = logs[index];
        final Biometrics? prevItem =
            (index + 1 < logs.length) ? logs[index + 1] : null;
        final double? weightDelta = prevItem != null
            ? double.parse((item.weight - prevItem.weight).toStringAsFixed(1))
            : null;
        final String? deltaLabel = weightDelta == null
            ? (index == logs.length - 1 ? 'Mốc đầu' : null)
            : '${weightDelta > 0 ? '+' : ''}${weightDelta.toStringAsFixed(1)} kg';
        final Color deltaColor = weightDelta == null
            ? AppColors.accentSecondary
            : (weightDelta == 0
                ? AppColors.textMuted
                : (weightDelta > 0
                    ? AppColors.accentPrimary
                    : AppColors.accentSecondary));
        final bool isFullScan = item.isFullInBodyScan;
        final bool isProfileSync = !isFullScan && item.isProfileSync;
        final String sourceLabel = isFullScan
            ? 'Phiếu InBody'
            : (isProfileSync ? 'Cập nhật hồ sơ' : 'Cân nặng');
        final Color sourceColor = isFullScan
            ? AppColors.accentSecondary
            : (isProfileSync ? AppColors.textSecondary : AppColors.accentPrimary);

        double? prevSmm;
        if (item.skeletalMuscleMass != null) {
          for (int k = index + 1; k < logs.length; k++) {
            if (logs[k].skeletalMuscleMass != null) {
              prevSmm = logs[k].skeletalMuscleMass;
              break;
            }
          }
        }
        final double? smmDelta = (item.skeletalMuscleMass != null && prevSmm != null)
            ? double.parse((item.skeletalMuscleMass! - prevSmm).toStringAsFixed(1))
            : null;

        double? prevBf;
        if (item.bodyFatPct != null) {
          for (int k = index + 1; k < logs.length; k++) {
            if (logs[k].bodyFatPct != null) {
              prevBf = logs[k].bodyFatPct;
              break;
            }
          }
        }
        final double? bfDelta = (item.bodyFatPct != null && prevBf != null)
            ? double.parse((item.bodyFatPct! - prevBf).toStringAsFixed(1))
            : null;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: buildHoloGlassDecoration(
            accentColor:
                isFullScan ? AppColors.accentSecondary : AppColors.accentPrimary,
            borderOpacity: index == 0 ? 0.38 : 0.22,
            radius: 14,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.calendar_today_outlined,
                                size: 12, color: AppColors.textMuted),
                            const SizedBox(width: 5),
                            Text(
                              DateFormat('dd/MM/yyyy • HH:mm').format(item.date),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                                color: AppColors.textPrimary,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        if (index == 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.accentPrimary.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: AppColors.accentPrimary.withOpacity(0.45),
                                width: 0.7,
                              ),
                            ),
                            child: const Text(
                              'Mới nhất',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                color: AppColors.accentPrimary,
                              ),
                            ),
                          ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: sourceColor.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            sourceLabel,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: sourceColor,
                            ),
                          ),
                        ),
                        if (deltaLabel != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: deltaColor.withOpacity(0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              deltaLabel,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                color: deltaColor,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ),
                        if (item.inBodyScore != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.accentPrimary.withOpacity(0.16),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.stars_rounded,
                                    size: 11, color: AppColors.accentPrimary),
                                const SizedBox(width: 3),
                                Text(
                                  '${item.inBodyScore}',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.accentPrimary,
                                    fontFeatures: [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (!widget.readOnly)
                    IconButton(
                      icon: const Icon(Icons.delete_outline,
                          size: 18, color: AppColors.textMuted),
                      tooltip: 'Xóa bản ghi',
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 28, minHeight: 28),
                      visualDensity: VisualDensity.compact,
                      onPressed: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            backgroundColor: AppColors.bgCard,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                            title: const Text('Xác nhận xóa',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16)),
                            content: Text(
                              'Bạn có chắc muốn xóa bản ghi ngày ${DateFormat('dd/MM/yyyy • HH:mm').format(item.date)} (${item.weight.toStringAsFixed(1)} kg)?',
                              style: const TextStyle(
                                  color: AppColors.textMuted, fontSize: 13),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('HỦY',
                                    style:
                                        TextStyle(color: AppColors.textMuted)),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.statusWarning),
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('XÓA',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        );
                        if (confirm == true && context.mounted) {
                          await Provider.of<FirestoreService>(context,
                                  listen: false)
                              .deleteBiometrics(widget.client.id, item.id);
                        }
                      },
                    ),
                ],
              ),
              if (prevItem != null) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _buildChangeTransitionPill(
                      'Cân nặng: ${prevItem.weight.toStringAsFixed(1)} → ${item.weight.toStringAsFixed(1)} kg',
                      deltaColor,
                    ),
                    if (smmDelta != null && prevSmm != null)
                      _buildChangeTransitionPill(
                        'Cơ: ${prevSmm.toStringAsFixed(1)} → ${item.skeletalMuscleMass!.toStringAsFixed(1)} kg (${smmDelta > 0 ? '+' : ''}${smmDelta.toStringAsFixed(1)})',
                        smmDelta >= 0
                            ? AppColors.accentPrimary
                            : AppColors.statusWarning,
                      ),
                    if (bfDelta != null && prevBf != null)
                      _buildChangeTransitionPill(
                        'Mỡ: ${prevBf.toStringAsFixed(1)} → ${item.bodyFatPct!.toStringAsFixed(1)}% (${bfDelta > 0 ? '+' : ''}${bfDelta.toStringAsFixed(1)}%)',
                        bfDelta <= 0
                            ? AppColors.accentPrimary
                            : AppColors.statusWarning,
                      ),
                  ],
                ),
              ],
              if (item.note != null && item.note!.trim().isNotEmpty) ...[
                const SizedBox(height: 5),
                Text(
                  'Ghi chú: ${item.note}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    fontStyle: FontStyle.italic,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                children: [
                  _buildMiniMetric(
                    Icons.monitor_weight_outlined,
                    '${item.weight.toStringAsFixed(1)}kg',
                    AppColors.accentSecondary,
                  ),
                  if (item.skeletalMuscleMass != null)
                    _buildMiniMetric(
                      Icons.fitness_center_rounded,
                      '${item.skeletalMuscleMass!.toStringAsFixed(1)}kg',
                      AppColors.accentPrimary,
                    ),
                  if (item.bodyFatPct != null)
                    _buildMiniMetric(
                      Icons.water_drop_outlined,
                      '${item.bodyFatPct!.toStringAsFixed(1)}%',
                      AppColors.statusWarning,
                    ),
                  if (item.visceralFatLevel != null)
                    _buildMiniMetric(
                      Icons.shield_outlined,
                      'Lv.${item.visceralFatLevel}',
                      AppColors.textSecondary,
                    ),
                  _buildMiniMetric(
                    Icons.bolt_rounded,
                    '${item.tdee.toInt()}',
                    AppColors.textMuted,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildChangeTransitionPill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withOpacity(0.28), width: 0.7),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: color,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }

  Widget _buildMiniMetric(IconData icon, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
      decoration: BoxDecoration(
        color: AppColors.bgPrimary.withOpacity(0.75),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: AppColors.borderCard, width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  /// Màn hình trạng thái trống & Thiết lập mốc đo ban đầu cho học viên
  Widget _buildEmptyState(BuildContext context) {
    final hasWeight = widget.client.weight != null && widget.client.weight! > 0;
    final defaultWeight = widget.client.weight ?? (widget.client.isMale ? 68.0 : 52.0);
    final refBmr = FitnessCalculators.calculateBMR(
      weightKg: defaultWeight,
      heightCm: widget.client.height,
      age: widget.client.age,
      isMale: widget.client.isMale,
    );
    final refTdee = FitnessCalculators.calculateTDEE(
      bmr: refBmr,
      activityFactor: 1.55,
    );

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF131822), Color(0xFF1B2330)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.accentSecondary.withOpacity(0.35)),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.accentSecondary.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.monitor_weight_outlined,
                    color: AppColors.accentSecondary,
                    size: 36,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'CHƯA CÓ BẢN GHI INBODY',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                    color: AppColors.textPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Học viên "${widget.client.fullName}" chưa có bản ghi InBody nào. Hãy ghi nhận số đo đầu tiên để kích hoạt biểu đồ tiến độ sinh trắc học và đối soát tương quan 1RM.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textMuted,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borderCard),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.badge_outlined, color: AppColors.accentPrimary, size: 18),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'THÔNG SỐ HỒ SƠ HỌC VIÊN',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _buildInfoCol('CHIỀU CAO', '${widget.client.height.toInt()} cm', AppColors.textPrimary),
                    ),
                    Container(width: 1, height: 32, color: AppColors.borderCard),
                    Expanded(
                      child: _buildInfoCol(
                        'CÂN NẶNG',
                        hasWeight ? '${widget.client.weight!.toStringAsFixed(1)} kg' : 'Chưa nhập',
                        hasWeight ? AppColors.accentSecondary : AppColors.textMuted,
                      ),
                    ),
                    Container(width: 1, height: 32, color: AppColors.borderCard),
                    Expanded(
                      child: _buildInfoCol('ĐỘ TUỔI', '${widget.client.age}t (${widget.client.gender})', AppColors.textPrimary),
                    ),
                  ],
                ),
                const Divider(color: AppColors.borderCard, height: 24),
                Row(
                  children: [
                    Expanded(
                      child: _buildInfoCol('BMR CƠ SỞ', '${refBmr.toInt()} kcal', AppColors.accentSecondary),
                    ),
                    Container(width: 1, height: 32, color: AppColors.borderCard),
                    Expanded(
                      child: _buildInfoCol('TDEE MỤC TIÊU', '${refTdee.toInt()} kcal', AppColors.accentPrimary),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          if (widget.readOnly) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderCard),
              ),
              child: const Text(
                'Hồ sơ được chia sẻ hiện chưa có bản ghi InBody nào.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
            ),
          ] else ...[
            if (hasWeight) ...[
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentSecondary,
                  foregroundColor: Colors.black,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.flag_rounded, size: 20),
                label: Text(
                  'THIẾT LẬP MỐC BAN ĐẦU (${widget.client.weight!.toStringAsFixed(1)} KG)',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                ),
                onPressed: () async {
                  final bio = Biometrics(
                    id: const Uuid().v4(),
                    date: DateTime.now(),
                    weight: widget.client.weight!,
                    bmr: refBmr,
                    tdee: refTdee,
                    activityFactor: 1.55,
                    note: 'Thiết lập mốc cân nặng ban đầu',
                  );
                  await Provider.of<FirestoreService>(context, listen: false)
                      .addBiometrics(widget.client.id, bio);
                  HapticFeedback.mediumImpact();
                },
              ),
              const SizedBox(height: 12),
            ],

            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accentPrimary,
                foregroundColor: Colors.black,
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.monitor_weight_outlined,
                  size: 20, color: Colors.black),
              label: const Text(
                '⚖️ CẬP NHẬT CÂN NẶNG NHANH',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
              ),
              onPressed: () => _showQuickWeightSheet(context, const []),
            ),
            const SizedBox(height: 12),

            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.accentSecondary,
                side: const BorderSide(color: AppColors.accentSecondary, width: 1.2),
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
              label: const Text(
                'TẢI ẢNH PHIẾU INBODY TỪ MÁY',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              onPressed: () => _openInBodyScanScreen(context, autoPickImage: true),
            ),
            const SizedBox(height: 12),

            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
                minimumSize: const Size(double.infinity, 48),
                backgroundColor: AppColors.bgInput,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.edit_note, size: 22, color: AppColors.accentPrimary),
              label: const Text(
                'GHI NHẬN CHỈ SỐ INBODY THỦ CÔNG',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              onPressed: () => _showAddBiometricsSheet(context),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoCol(String label, String value, Color valueColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.textMuted),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: valueColor),
            ),
          ),
        ],
      ),
    );
  }
}

