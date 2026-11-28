import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/client.dart';
import '../models/workout_session.dart';
import '../services/smart_reminder_service.dart';
import '../core/constants/app_colors.dart';
import 'smart_reminders_modal.dart';

class SmartReminderCard extends StatefulWidget {
  final Client client;
  final List<WorkoutSession> sessions;

  const SmartReminderCard({
    super.key,
    required this.client,
    required this.sessions,
  });

  @override
  State<SmartReminderCard> createState() => _SmartReminderCardState();
}

class _SmartReminderCardState extends State<SmartReminderCard> {
  SmartReminderSettings? _settings;
  bool _isLoadingSettings = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final s = await SmartReminderService.getSettings(widget.client.id);
    if (mounted) {
      setState(() {
        _settings = s;
        _isLoadingSettings = false;
      });
    }
  }

  void _copyCoachMessage(BuildContext context, SmartReminder reminder) {
    Clipboard.setData(ClipboardData(text: reminder.suggestedCoachMessage));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: AppColors.accentPrimary, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Đã sao chép tin nhắn chuẩn HLV cho ${widget.client.fullName}!',
                style: const TextStyle(fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 2),
        backgroundColor: AppColors.bgCard,
      ),
    );
  }

  void _openRemindersModal(BuildContext context, SmartReminder reminder) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SmartRemindersModal(
        client: widget.client,
        sessions: widget.sessions,
        initialReminder: reminder,
        settings: _settings ?? SmartReminderSettings(clientId: widget.client.id),
        onSettingsUpdated: (newSettings) {
          setState(() => _settings = newSettings);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingSettings) {
      return const SizedBox.shrink();
    }

    if (_settings != null && !_settings!.isEnabled) {
      return const SizedBox.shrink();
    }

    final reminder = SmartReminderService.generateSmartReminder(
      client: widget.client,
      sessions: widget.sessions,
      settings: _settings,
    );

    final isRest = reminder.isRestDay;
    final primaryColor = reminder.statusColor;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: primaryColor.withOpacity(0.35),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Tiêu đề & Tag phân loại
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isRest
                      ? (reminder.type == SmartReminderType.postWorkoutNutrition ? Icons.restaurant_rounded : Icons.bedtime_outlined)
                      : (reminder.type == SmartReminderType.habitStreakProtection ? Icons.bolt : Icons.alarm_on_rounded),
                  color: primaryColor,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            reminder.title,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              color: primaryColor,
                              letterSpacing: 0.3,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: primaryColor.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isRest ? 'NGÀY NGHỈ' : 'KHUNG GIỜ QUEN',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                              color: primaryColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      reminder.habitualTimeStr,
                      style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // 2. Nội dung phân tích thông minh
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.bgInput,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.borderCard),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reminder.message,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textPrimary,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.lightbulb_outline, color: AppColors.accentPrimary, size: 14),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        reminder.coachTip,
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppColors.textMuted,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // 3. Chỉ số Sẵn sàng thể lực & Khôi phục
          Row(
            children: [
              Text(
                'Chỉ số thể lực: ${reminder.readinessLabel}',
                style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
              ),
              const Spacer(),
              Text(
                '${reminder.readinessScore}%',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: primaryColor),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: reminder.readinessScore / 100.0,
              backgroundColor: AppColors.borderCard,
              color: primaryColor,
              minHeight: 4,
            ),
          ),
          const SizedBox(height: 12),

          // 4. Các nút hành động thông minh
          Row(
            children: [
              // Nút gửi qua Zalo / Tin nhắn
              Expanded(
                child: SizedBox(
                  height: 34,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      SmartReminderService.launchMessageApp(
                        phoneNumber: widget.client.phone,
                        messageText: reminder.suggestedCoachMessage,
                      );
                      _copyCoachMessage(context, reminder);
                    },
                    icon: const Icon(Icons.send_rounded, size: 14),
                    label: const Text(
                      'Gửi Zalo/SMS',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.black,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Nút Sao chép tin nhắn
              SizedBox(
                height: 34,
                child: OutlinedButton.icon(
                  onPressed: () => _copyCoachMessage(context, reminder),
                  icon: const Icon(Icons.copy_rounded, size: 14, color: AppColors.textPrimary),
                  label: const Text(
                    'Sao chép',
                    style: TextStyle(fontSize: 11, color: AppColors.textPrimary),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.borderCard),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Nút Cài đặt & Ma trận thói quen
              SizedBox(
                height: 34,
                width: 38,
                child: IconButton(
                  onPressed: () => _openRemindersModal(context, reminder),
                  icon: const Icon(Icons.tune_rounded, size: 18, color: AppColors.textMuted),
                  tooltip: 'Tùy chỉnh & Ma trận thói quen',
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.bgInput,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: const BorderSide(color: AppColors.borderCard),
                    ),
                    padding: EdgeInsets.zero,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
