import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/app_colors.dart';
import '../core/utils/file_picker_helper.dart';
import '../core/utils/fitness_calculators.dart';
import '../core/utils/inbody_analyzer.dart';
import '../models/biometrics.dart';
import '../models/client.dart';
import '../services/firestore_service.dart';
import '../services/inbody_ocr_service.dart';
import '../widgets/inbody_analysis_widgets.dart';

/// Screen 4.3: InBody AI Camera OCR & Progression Analytics Engine
class InBodyOcrScanScreen extends StatefulWidget {
  final Client client;
  final bool autoPickImage;

  const InBodyOcrScanScreen({
    super.key,
    required this.client,
    this.autoPickImage = false,
  });

  @override
  State<InBodyOcrScanScreen> createState() => _InBodyOcrScanScreenState();
}

class _InBodyOcrScanScreenState extends State<InBodyOcrScanScreen>
    with SingleTickerProviderStateMixin {
  static const List<({double factor, String label})> _activityOptions = [
    (factor: 1.2, label: '1.2x • Ít vận động'),
    (factor: 1.375, label: '1.375x • Nhẹ (1–3 buổi/tuần)'),
    (factor: 1.55, label: '1.55x • Vừa (3–5 buổi/tuần)'),
    (factor: 1.725, label: '1.725x • Nặng (6–7 buổi/tuần)'),
  ];

  bool _isScanning = false;
  bool _hasResult = false;
  late AnimationController _animController;
  late Animation<double> _laserAnim;

  // Controllers for verification editing
  final TextEditingController _weightCtrl = TextEditingController();
  final TextEditingController _smmCtrl = TextEditingController();
  final TextEditingController _fatCtrl = TextEditingController();
  final TextEditingController _visceralCtrl = TextEditingController();
  final TextEditingController _tbwCtrl = TextEditingController();
  final TextEditingController _scoreCtrl = TextEditingController();

  InBodyScanResult? _currentScan;
  InBodyScanResult? _previousScan;
  Biometrics? _previousBio;
  Uint8List? _uploadedImageBytes;
  DateTime _measuredDate = DateTime.now();
  double _activityFactor = 1.55;
  String? _loadedClientId;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _laserAnim = Tween<double>(begin: 0.1, end: 0.9).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );

    if (widget.autoPickImage) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pickAndAnalyzeImageFromDevice();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loadedClientId != widget.client.id) {
      _loadPreviousBiometricsForClient();
    }
  }

  @override
  void didUpdateWidget(InBodyOcrScanScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client.id != widget.client.id) {
      _uploadedImageBytes = null;
      _currentScan = null;
      _hasResult = false;
      _isScanning = false;
      _measuredDate = DateTime.now();
      _loadPreviousBiometricsForClient();
    }
  }

  void _loadPreviousBiometricsForClient() {
    final latestBio = Provider.of<FirestoreService>(context, listen: false)
        .getLatestBiometrics(widget.client.id);
    _loadedClientId = widget.client.id;
    _previousBio = latestBio;
    if (latestBio != null) {
      _activityFactor = latestBio.activityFactor;
      _previousScan = InBodyScanResult(
        id: latestBio.id,
        weightKg: latestBio.weight,
        skeletalMuscleMassKg: latestBio.skeletalMuscleMass ??
            (latestBio.weight * (widget.client.isMale ? 0.48 : 0.40)),
        bodyFatPercent:
            latestBio.bodyFatPct ?? (widget.client.isMale ? 17.0 : 23.0),
        visceralFatLevel: latestBio.visceralFatLevel ?? 5,
        totalBodyWater: latestBio.weight * 0.60,
        inBodyScore: latestBio.inBodyScore ?? 75,
        measuredAt: latestBio.date,
      );
    } else {
      _previousScan = null;
      _activityFactor = 1.55;
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    _weightCtrl.dispose();
    _smmCtrl.dispose();
    _fatCtrl.dispose();
    _visceralCtrl.dispose();
    _tbwCtrl.dispose();
    _scoreCtrl.dispose();
    super.dispose();
  }

  void _populateControllersFromResult(InBodyScanResult result) {
    _weightCtrl.text = result.weightKg.toStringAsFixed(1);
    _smmCtrl.text = result.skeletalMuscleMassKg.toStringAsFixed(1);
    _fatCtrl.text = result.bodyFatPercent.toStringAsFixed(1);
    _visceralCtrl.text = result.visceralFatLevel.toString();
    _tbwCtrl.text = result.totalBodyWater.toStringAsFixed(1);
    _scoreCtrl.text = result.inBodyScore.toString();
    _measuredDate = result.measuredAt;
  }

  Future<void> _startScan({String mockType = 'latest'}) async {
    setState(() {
      _uploadedImageBytes = null;
      _isScanning = true;
      _hasResult = false;
    });
    HapticFeedback.mediumImpact();

    final result = await InBodyOcrService.processScanImage(
      mockType: mockType,
      client: widget.client,
      previousScan: _previousScan,
    );

    if (!mounted) return;
    _populateControllersFromResult(result);

    setState(() {
      _isScanning = false;
      _hasResult = true;
      _currentScan = result;
    });
    HapticFeedback.lightImpact();
  }

  Future<void> _pickAndAnalyzeImageFromDevice() async {
    final picked = await pickFileFromDevice(
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'heic'],
    );
    if (picked == null || picked.bytes.isEmpty || !mounted) return;

    setState(() {
      _uploadedImageBytes = picked.bytes;
      _isScanning = true;
      _hasResult = false;
    });
    HapticFeedback.mediumImpact();

    final result = await InBodyOcrService.analyzeUploadedImageBytes(
      imageBytes: picked.bytes,
      fileName: picked.name,
      client: widget.client,
      previousScan: _previousScan,
    );

    if (!mounted) return;
    _populateControllersFromResult(result);

    setState(() {
      _currentScan = result;
      _isScanning = false;
      _hasResult = true;
    });
    HapticFeedback.lightImpact();
  }

  Biometrics _buildLiveBiometricsFromInputs({
    String? forceId,
    DateTime? overrideDate,
    String? note,
  }) {
    final double w = double.tryParse(_weightCtrl.text.trim()) ??
        _currentScan?.weightKg ??
        widget.client.weight ??
        (widget.client.isMale ? 68.0 : 52.0);
    final double? smm = double.tryParse(_smmCtrl.text.trim()) ??
        _currentScan?.skeletalMuscleMassKg;
    final double? fat = double.tryParse(_fatCtrl.text.trim()) ??
        _currentScan?.bodyFatPercent;
    final int? visceral = int.tryParse(_visceralCtrl.text.trim()) ??
        _currentScan?.visceralFatLevel;
    final int? score = int.tryParse(_scoreCtrl.text.trim()) ??
        _currentScan?.inBodyScore;

    final double bmr = FitnessCalculators.calculateBMR(
      weightKg: w,
      heightCm: widget.client.height,
      age: widget.client.age,
      isMale: widget.client.isMale,
    );
    final double tdee = FitnessCalculators.calculateTDEE(
      bmr: bmr,
      activityFactor: _activityFactor,
    );

    final effectiveDate = overrideDate ?? _measuredDate;

    return Biometrics(
      id: forceId ?? _currentScan?.id ?? 'inbody_${effectiveDate.millisecondsSinceEpoch}',
      date: effectiveDate,
      weight: w,
      bodyFatPct: fat,
      visceralFatLevel: visceral,
      bmr: bmr,
      tdee: tdee,
      activityFactor: _activityFactor,
      skeletalMuscleMass: smm,
      inBodyScore: score,
      note: note,
    );
  }

  Future<void> _pickMeasuredDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _measuredDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      builder: (ctx, child) {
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
    if (picked != null && mounted) {
      setState(() => _measuredDate = picked);
    }
  }

  void _openZoomableImageDialog() {
    final bytes = _uploadedImageBytes;
    if (bytes == null) return;

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.borderCard),
        ),
        child: Stack(
          children: [
            SizedBox(
              width: double.infinity,
              height: MediaQuery.of(ctx).size.height * 0.78,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 5.0,
                  child: Center(
                    child: Image.memory(bytes, fit: BoxFit.contain),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 8,
              top: 8,
              child: IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black.withOpacity(0.72),
                ),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _applyAndSave() async {
    if (_currentScan == null) return;

    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final history = firestore.getCachedBiometricsHistory(widget.client.id);
    final normalizedDate = Biometrics.normalizeMeasurementTimestamp(
      _measuredDate,
      history,
    );
    final bio = _buildLiveBiometricsFromInputs(
      forceId: const Uuid().v4(),
      overrideDate: normalizedDate,
      note: 'Quét phiếu InBody AI OCR',
    );
    await firestore.addBiometrics(widget.client.id, bio);
    await firestore.updateClientWeight(widget.client.id, bio.weight);

    HapticFeedback.heavyImpact();

    if (mounted) {
      final smmText = bio.skeletalMuscleMass != null
          ? ' • Cơ ${bio.skeletalMuscleMass!.toStringAsFixed(1)}kg'
          : '';
      final fatText = bio.bodyFatPct != null
          ? ' • Mỡ ${bio.bodyFatPct!.toStringAsFixed(1)}%'
          : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '✓ Đã áp dụng phiếu InBody: ${bio.weight.toStringAsFixed(1)}kg$smmText$fatText vào hồ sơ!',
            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black),
          ),
          backgroundColor: AppColors.accentPrimary,
          duration: const Duration(seconds: 3),
        ),
      );
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Biometrics? liveBio = _hasResult ? _buildLiveBiometricsFromInputs() : null;
    final InBodyStatusAssessment? statusAssessment = liveBio != null
        ? InBodyAnalyzer.evaluateCurrentStatus(
            latest: liveBio,
            client: widget.client,
          )
        : null;
    final InBodyProgressComparison? liveComparison = liveBio != null
        ? InBodyAnalyzer.compareProgress(
            latest: liveBio,
            previous: _previousBio,
            client: widget.client,
          )
        : null;

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'INBODY AI CAMERA OCR',
              maxLines: 1,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
                color: AppColors.accentSecondary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              'Học viên: ${widget.client.fullName} • Vision Engine 1.5',
              maxLines: 1,
              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.flash_auto, color: AppColors.accentPrimary),
            tooltip: 'Quét mẫu ngay',
            onPressed: _isScanning ? null : () => _startScan(mockType: 'latest'),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Camera Viewport / Uploaded Receipt Preview
            _buildCameraViewport(),

            const SizedBox(height: 16),

            // 2. Action Trigger Bar
            if (!_isScanning && !_hasResult) _buildCaptureButtons(),

            // 3. OCR Extracted Data, Live Status Evaluation & Comparison
            if (_hasResult && liveBio != null && statusAssessment != null) ...[
              _buildVerificationCard(),
              const SizedBox(height: 16),

              InBodyCurrentStatusCard(
                assessment: statusAssessment,
                latest: liveBio,
              ),

              if (liveComparison != null) ...[
                const SizedBox(height: 16),
                InBodyProgressComparisonCard(comparison: liveComparison),
              ],

              const SizedBox(height: 20),

              // 5. Apply Button
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentSecondary,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.check_circle_outline, size: 20),
                label: const Text(
                  'ÁP DỤNG VÀO HỒ SƠ & LƯU FIRESTORE',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 0.4),
                ),
                onPressed: _applyAndSave,
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textMuted,
                  side: const BorderSide(color: AppColors.borderCard),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                label: const Text('Tải ảnh phiếu khác'),
                onPressed: _pickAndAnalyzeImageFromDevice,
              ),
              const SizedBox(height: 30),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCameraViewport() {
    final bool hasUploadedImage = _uploadedImageBytes != null;

    return Container(
      height: 260,
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _isScanning ? AppColors.accentSecondary : AppColors.borderCard,
          width: _isScanning ? 2 : 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (hasUploadedImage)
              Positioned.fill(
                child: Material(
                  color: Colors.black,
                  child: InkWell(
                    onTap: _openZoomableImageDialog,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.memory(
                          _uploadedImageBytes!,
                          fit: BoxFit.contain,
                        ),
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.75),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: AppColors.accentSecondary.withOpacity(0.45),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.zoom_in_rounded,
                                  size: 14,
                                  color: AppColors.accentSecondary,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Phóng to',
                                  style: TextStyle(
                                    color: AppColors.accentSecondary,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else if (_hasResult)
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF141922), Color(0xFF1B2230)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.accentSecondary.withOpacity(0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.receipt_long,
                          color: AppColors.accentSecondary,
                          size: 40,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'PHIẾU INBODY 270 ĐÃ ĐƯỢC QUÉT',
                        style: TextStyle(
                          color: AppColors.accentSecondary,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Độ tin cậy: ${_currentScan?.confidenceScore ?? 99.2}% • 6/6 chỉ số trích xuất',
                        style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              )
            else
              Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _isScanning ? Icons.document_scanner : Icons.camera_alt_outlined,
                      size: 48,
                      color: _isScanning ? AppColors.accentSecondary : AppColors.textMuted,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _isScanning
                          ? 'GEMINI VISION AI ĐANG ĐỌC PHIẾU...'
                          : 'CĂN CHỈNH PHIẾU INBODY VÀO KHUNG',
                      style: TextStyle(
                        color: _isScanning ? AppColors.accentSecondary : AppColors.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Hỗ trợ máy InBody 270, 370, 570, 770',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                    ),
                  ],
                ),
              ),

            // Scanning Laser Line
            if (_isScanning)
              AnimatedBuilder(
                animation: _laserAnim,
                builder: (context, child) {
                  return Positioned(
                    top: 260 * _laserAnim.value,
                    left: 20,
                    right: 20,
                    child: Container(
                      height: 3,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Colors.transparent,
                            AppColors.accentSecondary,
                            AppColors.accentPrimary,
                            AppColors.accentSecondary,
                            Colors.transparent,
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.accentSecondary.withOpacity(0.8),
                            blurRadius: 10,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),

            // Reticle Corners (shown when no uploaded image overlays bottom badge)
            if (!hasUploadedImage) ...[
              Positioned(
                top: 14,
                left: 14,
                child: _reticleCorner(top: true, left: true),
              ),
              Positioned(
                top: 14,
                right: 14,
                child: _reticleCorner(top: true, left: false),
              ),
              Positioned(
                bottom: 14,
                left: 14,
                child: _reticleCorner(top: false, left: true),
              ),
              Positioned(
                bottom: 14,
                right: 14,
                child: _reticleCorner(top: false, left: false),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _reticleCorner({required bool top, required bool left}) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        border: Border(
          top: top ? const BorderSide(color: AppColors.accentSecondary, width: 3) : BorderSide.none,
          bottom: !top ? const BorderSide(color: AppColors.accentSecondary, width: 3) : BorderSide.none,
          left: left ? const BorderSide(color: AppColors.accentSecondary, width: 3) : BorderSide.none,
          right: !left ? const BorderSide(color: AppColors.accentSecondary, width: 3) : BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildCaptureButtons() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentSecondary,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.camera_alt, size: 18),
                label: const Text(
                  'CHỤP ẢNH PHIẾU',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5),
                ),
                onPressed: () => _startScan(mockType: 'latest'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.accentPrimary,
                  side: BorderSide(color: AppColors.accentPrimary.withOpacity(0.65)),
                  padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                label: const Text(
                  'CHỌN ẢNH TỪ MÁY',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                ),
                onPressed: _pickAndAnalyzeImageFromDevice,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        InkWell(
          onTap: () => _startScan(mockType: 'latest'),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
            decoration: BoxDecoration(
              color: AppColors.bgInput,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.accentPrimary.withOpacity(0.3)),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.auto_awesome, color: AppColors.accentPrimary, size: 16),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '⚡ DÙNG THỬ BẢNG SCAN MẪU (GEMINI AI OCR DEMO)',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.accentPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVerificationCard() {
    final double selectedActivity =
        _activityOptions.any((o) => (o.factor - _activityFactor).abs() < 0.01)
            ? _activityOptions
                .firstWhere((o) => (o.factor - _activityFactor).abs() < 0.01)
                .factor
            : 1.55;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.verified, color: AppColors.accentSecondary, size: 18),
                  SizedBox(width: 6),
                  Text(
                    'ĐỐI CHIẾU CHỈ SỐ OCR',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.accentSecondary,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.statusSuccess.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Chạm để sửa nếu mờ',
                  style: TextStyle(
                    fontSize: 10,
                    color: AppColors.statusSuccess,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Ngày đo & Mức vận động (360px-safe)
          Row(
            children: [
              Expanded(
                flex: 5,
                child: Material(
                  color: AppColors.bgInput,
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    onTap: _pickMeasuredDate,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.borderCard),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'NGÀY ĐO',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.textMuted,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              const Icon(
                                Icons.calendar_today_outlined,
                                size: 13,
                                color: AppColors.accentSecondary,
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  DateFormat('dd/MM/yyyy').format(_measuredDate),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.bgInput,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.borderCard),
                  ),
                  child: DropdownButtonFormField<double>(
                    value: selectedActivity,
                    isExpanded: true,
                    dropdownColor: AppColors.bgCard,
                    decoration: const InputDecoration(
                      labelText: 'MỨC VẬN ĐỘNG',
                      labelStyle: TextStyle(
                        fontSize: 10,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.bold,
                      ),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 2),
                      border: InputBorder.none,
                    ),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                    items: _activityOptions
                        .map(
                          (o) => DropdownMenuItem<double>(
                            value: o.factor,
                            child: Text(
                              o.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _activityFactor = val);
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Row 1: Cân nặng & Cơ xương SMM
          Row(
            children: [
              Expanded(
                child: _buildEditableField(
                  label: 'CÂN NẶNG',
                  controller: _weightCtrl,
                  suffix: 'kg',
                  color: AppColors.accentSecondary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildEditableField(
                  label: 'CƠ XƯƠNG (SMM)',
                  controller: _smmCtrl,
                  suffix: 'kg',
                  color: AppColors.accentPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Row 2: Tỷ lệ mỡ % & Mỡ nội tạng
          Row(
            children: [
              Expanded(
                child: _buildEditableField(
                  label: 'TỶ LỆ MỠ (PBF)',
                  controller: _fatCtrl,
                  suffix: '%',
                  color: AppColors.statusWarning,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildEditableField(
                  label: 'MỠ NỘI TẠNG',
                  controller: _visceralCtrl,
                  suffix: 'Cấp',
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Row 3: Nước cơ thể (TBW) & Điểm InBody Score
          Row(
            children: [
              Expanded(
                child: _buildEditableField(
                  label: 'NƯỚC (TBW)',
                  controller: _tbwCtrl,
                  suffix: 'L',
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildEditableField(
                  label: 'ĐIỂM INBODY',
                  controller: _scoreCtrl,
                  suffix: '/100',
                  color: AppColors.accentSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEditableField({
    required String label,
    required TextEditingController controller,
    required String suffix,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.bgInput,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              color: AppColors.textMuted,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: color,
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                  ),
                ),
              ),
              Text(suffix, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
            ],
          ),
        ],
      ),
    );
  }
}
