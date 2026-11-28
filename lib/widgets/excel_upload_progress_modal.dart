import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../services/excel_export_import_service.dart';

/// Lớp truyền tham số vào Background Isolate (compute)
class _ExcelParseParams {
  final Uint8List bytes;
  final String? fileName;
  final DateTime? clientStartDate;

  _ExcelParseParams({
    required this.bytes,
    this.fileName,
    this.clientStartDate,
  });
}

/// Hàm chạy trong Background Isolate để giải phóng hoàn toàn UI thread
ExcelImportResult _parseExcelInBackground(_ExcelParseParams params) {
  return ExcelExportImportService.parseExcelWorkoutFile(
    params.bytes,
    fileName: params.fileName,
    clientStartDate: params.clientStartDate,
  );
}

class ExcelUploadProgressModal extends StatefulWidget {
  final String fileName;
  final Uint8List bytes;
  final String? clientName; // Nếu nạp vào học viên cụ thể
  final DateTime? clientStartDate; // Ngày bắt đầu của học viên (nếu có)

  const ExcelUploadProgressModal({
    super.key,
    required this.fileName,
    required this.bytes,
    this.clientName,
    this.clientStartDate,
  });

  @override
  State<ExcelUploadProgressModal> createState() => _ExcelUploadProgressModalState();
}

class _ExcelUploadProgressModalState extends State<ExcelUploadProgressModal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmerController;
  Timer? _progressTimer;

  double _displayedProgress = 0.05;
  double _targetProgress = 0.15;
  String _statusMessage = 'Đang phân tích cấu trúc tệp tin Excel...';
  int _currentStep = 1; // 1..4
  bool _isFinished = false;
  String? _errorMessage;
  ExcelImportResult? _result;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();

    _startSmoothProgressDriver();
    _executeBackgroundParse();
  }

  @override
  void dispose() {
    _progressTimer?.cancel();
    _shimmerController.dispose();
    super.dispose();
  }

  /// Timer cập nhật tiến trình hiển thị liên tục mỗi 25ms, không bao giờ bị đứng
  void _startSmoothProgressDriver() {
    _progressTimer = Timer.periodic(const Duration(milliseconds: 25), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_errorMessage != null) {
        timer.cancel();
        return;
      }

      setState(() {
        // Làm mượt bước nhảy tiến trình (lerp mượt mà)
        if (_displayedProgress < _targetProgress) {
          final diff = _targetProgress - _displayedProgress;
          _displayedProgress += (diff * 0.12).clamp(0.002, 0.04);
          if (_displayedProgress > _targetProgress) {
            _displayedProgress = _targetProgress;
          }
        }

        // Cập nhật nhãn trạng thái và bước thực thi tương ứng
        if (!_isFinished) {
          if (_displayedProgress < 0.35) {
            _currentStep = 1;
            _statusMessage = 'Đọc và giải mã cấu trúc tệp tin Excel (.xlsx)...';
          } else if (_displayedProgress < 0.70) {
            _currentStep = 2;
            _statusMessage = 'Trích xuất buổi tập, bài tập, số tạ & thời gian...';
          } else if (_displayedProgress < 0.95) {
            _currentStep = 3;
            _statusMessage = 'Đồng bộ ghi chú kỹ thuật HLV & tính toán Volume...';
          }
        } else {
          _currentStep = 4;
          _statusMessage = 'Hoàn tất trích xuất dữ liệu thành công!';
        }
      });
    });
  }

  /// Thực thi giải mã file trong Background Isolate để UI hoàn toàn không bị giật lag
  Future<void> _executeBackgroundParse() async {
    try {
      // Cho thanh tiến trình khởi động nhẹ nhàng
      await Future.delayed(const Duration(milliseconds: 150));
      if (!mounted) return;
      _targetProgress = 0.35;

      await Future.delayed(const Duration(milliseconds: 200));
      if (!mounted) return;
      _targetProgress = 0.60;

      // Thực thi giải mã thực tế trên luồng ngầm (Background Isolate)
      final parseRes = await compute(
        _parseExcelInBackground,
        _ExcelParseParams(
          bytes: widget.bytes,
          fileName: widget.fileName,
          clientStartDate: widget.clientStartDate,
        ),
      );

      if (!mounted) return;

      if (!parseRes.success || parseRes.sessions.isEmpty) {
        setState(() {
          _errorMessage = parseRes.message;
          _statusMessage = 'Phân tích file thất bại';
        });
        return;
      }

      // Khi giải mã xong, lướt tiến trình qua bước 3 đến 100%
      _targetProgress = 0.88;
      await Future.delayed(const Duration(milliseconds: 280));
      if (!mounted) return;

      _targetProgress = 1.0;
      // Chờ tiến trình hiển thị chạm mốc 100%
      await Future.delayed(const Duration(milliseconds: 320));
      if (!mounted) return;

      setState(() {
        _displayedProgress = 1.0;
        _currentStep = 4;
        _isFinished = true;
        _result = parseRes;
        _statusMessage = 'Hoàn tất trích xuất dữ liệu thành công!';
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Lỗi không xác định khi xử lý file: $e';
          _statusMessage = 'Quá trình upload bị gián đoạn';
        });
      }
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final pct = (_displayedProgress * 100).toInt().clamp(0, 100);

    return AlertDialog(
      backgroundColor: AppColors.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: _errorMessage != null
              ? AppColors.statusWarning
              : (_isFinished ? const Color(0xFF10B981) : AppColors.accentPrimary.withOpacity(0.6)),
          width: 1.4,
        ),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _isFinished
                  ? const Color(0xFF10B981).withOpacity(0.18)
                  : (_errorMessage != null
                      ? AppColors.statusWarning.withOpacity(0.18)
                      : AppColors.accentPrimary.withOpacity(0.15)),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _errorMessage != null
                  ? Icons.error_outline
                  : (_isFinished ? Icons.task_alt_rounded : Icons.cloud_upload_outlined),
              color: _errorMessage != null
                  ? AppColors.statusWarning
                  : (_isFinished ? const Color(0xFF10B981) : AppColors.accentPrimary),
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _errorMessage != null ? 'LỖI ĐỌC FILE EXCEL' : 'TIẾN ĐỘ NẠP DỮ LIỆU EXCEL',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                    letterSpacing: 0.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${widget.fileName} (${_formatFileSize(widget.bytes.length)})',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width < 500
            ? (MediaQuery.of(context).size.width - 64).clamp(260.0, 440.0)
            : 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // THANH TIẾN TRÌNH & PHẦN TRĂM (ĐÃ KHẮC PHỤC TRIỆT ĐỂ OVERFLOW)
            Row(
              children: [
                Expanded(
                  child: Text(
                    _statusMessage,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _errorMessage != null
                          ? AppColors.statusWarning
                          : (_isFinished ? const Color(0xFF10B981) : AppColors.accentPrimary),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$pct%',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: _errorMessage != null
                        ? AppColors.statusWarning
                        : (_isFinished ? const Color(0xFF10B981) : AppColors.accentPrimary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // THANH TIẾN ĐỘ VỚI HIỆU ỨNG ÁNH SÁNG CHUYỂN ĐỘNG LIÊN TỤC (SHIMMER)
            _buildAnimatedProgressBar(),
            const SizedBox(height: 18),

            // DANH SÁCH CÁC BƯỚC THỰC THI (STEP CHECKLIST)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.bgInput,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderCard),
              ),
              child: Column(
                children: [
                  _buildStepRow(
                    stepNum: 1,
                    label: 'Đọc tệp tin Excel & phân tích bảng tính',
                    isCurrent: _currentStep == 1 && !_isFinished && _errorMessage == null,
                    isDone: _currentStep > 1 || _isFinished,
                  ),
                  const Divider(color: AppColors.borderCard, height: 14),
                  _buildStepRow(
                    stepNum: 2,
                    label: 'Trích xuất buổi tập, bài tập, số tạ & thời gian',
                    isCurrent: _currentStep == 2 && !_isFinished && _errorMessage == null,
                    isDone: _currentStep > 2 || _isFinished,
                  ),
                  const Divider(color: AppColors.borderCard, height: 14),
                  _buildStepRow(
                    stepNum: 3,
                    label: 'Trích xuất ghi chú HLV & thống kê Volume',
                    isCurrent: _currentStep == 3 && !_isFinished && _errorMessage == null,
                    isDone: _currentStep > 3 || _isFinished,
                  ),
                  const Divider(color: AppColors.borderCard, height: 14),
                  _buildStepRow(
                    stepNum: 4,
                    label: 'Chuẩn bị dữ liệu sẵn sàng ghi chép trên app',
                    isCurrent: _currentStep == 4 && !_isFinished && _errorMessage == null,
                    isDone: _isFinished,
                  ),
                ],
              ),
            ),

            // LỖI (NẾU CÓ)
            if (_errorMessage != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.statusWarning.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.statusWarning.withOpacity(0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: AppColors.statusWarning, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(color: AppColors.statusWarning, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // KẾT QUẢ TÓM TẮT KHI HOÀN TẤT
            if (_isFinished && _result != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withOpacity(0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF10B981).withOpacity(0.4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.verified, color: Color(0xFF10B981), size: 16),
                        SizedBox(width: 6),
                        Text(
                          'DỮ LIỆU ĐÃ TRÍCH XUẤT THÀNH CÔNG:',
                          style: TextStyle(
                            color: Color(0xFF10B981),
                            fontWeight: FontWeight.w900,
                            fontSize: 11.5,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _buildStatChip(
                          icon: Icons.calendar_month,
                          label: '${_result!.totalWeeks} Tuần',
                          sub: '${_result!.totalSessions} Buổi tập',
                        ),
                        const SizedBox(width: 8),
                        _buildStatChip(
                          icon: Icons.fitness_center,
                          label: '${_result!.totalExercises} Bài tập',
                          sub: '${_result!.totalSets} Hiệp tạ',
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Row(
                      children: [
                        Icon(Icons.timer_outlined, size: 13, color: AppColors.accentSecondary),
                        SizedBox(width: 5),
                        Text(
                          'Thời gian tập: Đã nhận diện thời lượng từng buổi',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Row(
                      children: [
                        Icon(Icons.sticky_note_2_outlined, size: 13, color: AppColors.accentPrimary),
                        SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            'Ghi chú HLV: Đã note ngược vào từng buổi tập trên app',
                            style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (_result!.mealPlan != null) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.accentPrimary.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppColors.accentPrimary.withOpacity(0.4),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.restaurant_menu_rounded,
                              size: 13,
                              color: AppColors.accentPrimary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Thực đơn: ${_result!.mealPlan!.meals.length} bữa • ${_result!.mealPlan!.targetKcal} kcal',
                                style: const TextStyle(
                                  color: AppColors.accentPrimary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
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
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, null),
          child: Text(
            _isFinished ? 'HỦY BỎ' : 'ĐÓNG',
            style: const TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.bold),
          ),
        ),
        if (_isFinished && _result != null)
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentPrimary,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.check_circle, size: 18, color: Colors.black),
            label: const Text(
              'ĐỒNG BỘ VÀO APP NGAY',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
            ),
            onPressed: () => Navigator.pop(context, _result),
          ),
      ],
    );
  }

  /// Widget thanh tiến độ chuyển động mượt mà với dải sáng quét liên tục
  Widget _buildAnimatedProgressBar() {
    final activeColor = _errorMessage != null
        ? AppColors.statusWarning
        : (_isFinished ? const Color(0xFF10B981) : AppColors.accentPrimary);

    return Container(
      height: 9,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.bgInput,
        borderRadius: BorderRadius.circular(8),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final barWidth = constraints.maxWidth * _displayedProgress.clamp(0.0, 1.0);

          return Stack(
            children: [
              // Thanh màu nền tiến trình
              Container(
                width: barWidth,
                decoration: BoxDecoration(
                  color: activeColor,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),

              // Dải ánh sáng quét chuyển động liên tục (chỉ chạy khi chưa xong và không lỗi)
              if (!_isFinished && _errorMessage == null && _displayedProgress > 0.05)
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: AnimatedBuilder(
                      animation: _shimmerController,
                      builder: (context, child) {
                        return FractionallySizedBox(
                          alignment: Alignment(
                            (_shimmerController.value * 2.6) - 1.3,
                            0.0,
                          ),
                          widthFactor: 0.35,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.white.withOpacity(0.0),
                                  Colors.white.withOpacity(0.40),
                                  Colors.white.withOpacity(0.0),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStepRow({
    required int stepNum,
    required String label,
    required bool isCurrent,
    required bool isDone,
  }) {
    Widget icon;
    Color textColor;

    if (isDone) {
      icon = const Icon(Icons.check_circle, color: Color(0xFF10B981), size: 16);
      textColor = AppColors.textPrimary;
    } else if (isCurrent) {
      icon = const SizedBox(
        width: 14,
        height: 14,
        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accentPrimary),
      );
      textColor = AppColors.accentPrimary;
    } else {
      icon = Icon(Icons.radio_button_unchecked, color: AppColors.textMuted.withOpacity(0.5), size: 16);
      textColor = AppColors.textMuted.withOpacity(0.7);
    }

    return Row(
      children: [
        icon,
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: textColor,
              fontWeight: isCurrent || isDone ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatChip({required IconData icon, required String label, required String sub}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.borderCard),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: AppColors.accentPrimary),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: AppColors.textPrimary)),
                  Text(sub, style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
