import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/client.dart';
import '../models/workout_session.dart';
import '../services/smart_reminder_service.dart';
import '../core/constants/app_colors.dart';

class SmartRemindersModal extends StatefulWidget {
  final Client client;
  final List<WorkoutSession> sessions;
  final SmartReminder initialReminder;
  final SmartReminderSettings settings;
  final ValueChanged<SmartReminderSettings>? onSettingsUpdated;

  const SmartRemindersModal({
    super.key,
    required this.client,
    required this.sessions,
    required this.initialReminder,
    required this.settings,
    this.onSettingsUpdated,
  });

  @override
  State<SmartRemindersModal> createState() => _SmartRemindersModalState();
}

class _SmartRemindersModalState extends State<SmartRemindersModal> {
  late TextEditingController _messageController;
  late bool _isEnabled;
  late bool _autoDetectHabit;
  late int _leadTimeMinutes;
  late bool _enableRestDayTips;
  TimeOfDay? _customTime;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _messageController = TextEditingController(text: widget.initialReminder.suggestedCoachMessage);
    _isEnabled = widget.settings.isEnabled;
    _autoDetectHabit = widget.settings.autoDetectHabit;
    _leadTimeMinutes = widget.settings.leadTimeMinutes;
    _enableRestDayTips = widget.settings.enableRestDayTips;
    if (widget.settings.customHour != null) {
      _customTime = TimeOfDay(
        hour: widget.settings.customHour!,
        minute: widget.settings.customMinute ?? 0,
      );
    } else {
      _customTime = widget.initialReminder.targetTime;
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _pickCustomTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _customTime ?? const TimeOfDay(hour: 17, minute: 30),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.accentPrimary,
              onPrimary: Colors.black,
              surface: AppColors.bgCard,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _customTime = picked;
      });
    }
  }

  Future<void> _saveSettings() async {
    setState(() => _isSaving = true);
    final updated = SmartReminderSettings(
      clientId: widget.client.id,
      isEnabled: _isEnabled,
      autoDetectHabit: _autoDetectHabit,
      customHour: _customTime?.hour,
      customMinute: _customTime?.minute,
      leadTimeMinutes: _leadTimeMinutes,
      enableRestDayTips: _enableRestDayTips,
    );

    await SmartReminderService.saveSettings(updated);
    widget.onSettingsUpdated?.call(updated);

    if (mounted) {
      setState(() => _isSaving = false);
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              Icon(Icons.check_circle, color: AppColors.accentPrimary, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Đã lưu cấu hình Nhắc nhở thông minh!',
                  style: TextStyle(fontWeight: FontWeight.bold),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          duration: Duration(seconds: 2),
          backgroundColor: AppColors.bgCard,
        ),
      );
    }
  }

  void _copyMessage() {
    Clipboard.setData(ClipboardData(text: _messageController.text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã sao chép tin nhắn vào bộ nhớ tạm!'),
        duration: Duration(seconds: 2),
        backgroundColor: AppColors.bgCard,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pattern = SmartReminderService.analyzeHabitualPattern(widget.sessions, settings: widget.settings);

    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: const BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 10, bottom: 6),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderCard,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.accentPrimary.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.notifications_active_rounded, color: AppColors.accentPrimary, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'NHẮC NHỞ THÔNG MINH',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                          letterSpacing: 0.5,
                        ),
                      ),
                      Text(
                        '${widget.initialReminder.title} • ${widget.initialReminder.readinessLabel}',
                        style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          const Divider(color: AppColors.borderCard, height: 1),

          // Body
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // 1. MA TRẬN THÓI QUEN TẬP LUYỆN
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.bgInput,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borderCard),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.auto_graph_rounded, color: AppColors.accentSecondary, size: 18),
                          SizedBox(width: 8),
                          Text(
                            'MA TRẬN THÓI QUEN TẬP LUYỆN',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.accentSecondary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _buildMetricTile(
                              label: 'Khung giờ thói quen',
                              value: '${pattern.hour.toString().padLeft(2, '0')}:${pattern.minute.toString().padLeft(2, '0')}',
                              color: AppColors.accentPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildMetricTile(
                              label: 'Ngày tập quen',
                              value: pattern.habitualDays.join(' • '),
                              color: const Color(0xFF10B981),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildMetricTile(
                              label: 'Đã phân tích',
                              value: '${pattern.analyzedSessionsCount} buổi',
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 2. KHUNG SOẠN & XEM TRƯỚC TIN NHẮN GỬI HỌC VIÊN
                const Text(
                  'NỘI DUNG TIN NHẮN CHUẨN HLV (CÓ THỂ CHỈNH SỬA):',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textMuted),
                ),
                const SizedBox(height: 6),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.bgInput,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.accentPrimary.withOpacity(0.3)),
                  ),
                  child: TextField(
                    controller: _messageController,
                    maxLines: 4,
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textPrimary, height: 1.4),
                    decoration: const InputDecoration(
                      contentPadding: EdgeInsets.all(12),
                      border: InputBorder.none,
                      hintText: 'Nhập nội dung nhắc nhở...',
                      hintStyle: TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Nút hành động gửi tin nhắn
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          SmartReminderService.launchMessageApp(
                            phoneNumber: widget.client.phone,
                            messageText: _messageController.text,
                          );
                          _copyMessage();
                        },
                        icon: const Icon(Icons.send_rounded, size: 16),
                        label: const Text('Gửi Zalo / SMS', style: TextStyle(fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accentPrimary,
                          foregroundColor: Colors.black,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _copyMessage,
                      icon: const Icon(Icons.copy, size: 16, color: AppColors.textPrimary),
                      label: const Text('Sao chép', style: TextStyle(color: AppColors.textPrimary)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.borderCard),
                        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // 3. CẤU HÌNH THÔNG MINH
                const Text(
                  'CẤU HÌNH NHẮC NHỞ TỰ ĐỘNG:',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textMuted),
                ),
                const SizedBox(height: 8),

                Container(
                  decoration: BoxDecoration(
                    color: AppColors.bgInput,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borderCard),
                  ),
                  child: Column(
                    children: [
                      // Switch Bật/Tắt
                      SwitchListTile(
                        value: _isEnabled,
                        activeColor: AppColors.accentPrimary,
                        title: const Text('Kích hoạt Nhắc nhở Thông minh', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                        subtitle: const Text('Tự động gợi ý lịch tập và ngày nghỉ theo thể trạng', style: TextStyle(fontSize: 10.5, color: AppColors.textMuted)),
                        onChanged: (val) => setState(() => _isEnabled = val),
                      ),
                      const Divider(color: AppColors.borderCard, height: 1),

                      // Switch Tự động nhận diện thói quen
                      SwitchListTile(
                        value: _autoDetectHabit,
                        activeColor: AppColors.accentSecondary,
                        title: const Text('Tự động học khung giờ theo lịch sử', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                        subtitle: Text(
                          _autoDetectHabit
                              ? 'Đang tự phát hiện: ${pattern.hour.toString().padLeft(2, '0')}:${pattern.minute.toString().padLeft(2, '0')}'
                              : 'Đang dùng giờ cố định HLV chỉ định',
                          style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                        ),
                        onChanged: (val) => setState(() => _autoDetectHabit = val),
                      ),

                      if (!_autoDetectHabit) ...[
                        const Divider(color: AppColors.borderCard, height: 1),
                        ListTile(
                          title: const Text('Khung giờ cố định', style: TextStyle(fontSize: 12.5)),
                          trailing: OutlinedButton(
                            onPressed: _pickCustomTime,
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppColors.accentPrimary),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            child: Text(
                              _customTime != null
                                  ? '${_customTime!.hour.toString().padLeft(2, '0')}:${_customTime!.minute.toString().padLeft(2, '0')}'
                                  : 'Chọn giờ',
                              style: const TextStyle(color: AppColors.accentPrimary, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                      const Divider(color: AppColors.borderCard, height: 1),

                      // Switch Gợi ý ngày nghỉ phục hồi
                      SwitchListTile(
                        value: _enableRestDayTips,
                        activeColor: const Color(0xFF10B981),
                        title: const Text('Gợi ý Ngày nghỉ phục hồi (Rest Day)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                        subtitle: const Text('Tránh gửi thông báo nhắc tập vào những ngày cơ bắp cần nghỉ', style: TextStyle(fontSize: 10.5, color: AppColors.textMuted)),
                        onChanged: (val) => setState(() => _enableRestDayTips = val),
                      ),
                      const Divider(color: AppColors.borderCard, height: 1),

                      // Nhắc trước bao nhiêu phút
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Thời gian nhắc trước giờ tập', style: TextStyle(fontSize: 12.5)),
                                Text('Để học viên chuẩn bị trước khi đến phòng tập', style: TextStyle(fontSize: 10.5, color: AppColors.textMuted)),
                              ],
                            ),
                            DropdownButtonHideUnderline(
                              child: DropdownButton<int>(
                                value: _leadTimeMinutes,
                                dropdownColor: AppColors.bgCard,
                                style: const TextStyle(fontSize: 12, color: AppColors.accentPrimary, fontWeight: FontWeight.bold),
                                items: const [
                                  DropdownMenuItem(value: 15, child: Text('15 phút')),
                                  DropdownMenuItem(value: 30, child: Text('30 phút')),
                                  DropdownMenuItem(value: 45, child: Text('45 phút')),
                                  DropdownMenuItem(value: 60, child: Text('60 phút')),
                                ],
                                onChanged: (val) {
                                  if (val != null) setState(() => _leadTimeMinutes = val);
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Nút Lưu cài đặt
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _saveSettings,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accentPrimary,
                      foregroundColor: Colors.black,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: _isSaving
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                        : const Text('Lưu Cấu Hình Nhắc Nhở', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricTile({
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 9.5, color: AppColors.textMuted)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: color),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
