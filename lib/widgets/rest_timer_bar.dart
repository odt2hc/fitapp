import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/constants/app_colors.dart';

class RestTimerBar extends StatefulWidget {
  final VoidCallback? onTimerFinished;

  const RestTimerBar({super.key, this.onTimerFinished});

  @override
  State<RestTimerBar> createState() => RestTimerBarState();
}

class RestTimerBarState extends State<RestTimerBar> {
  Timer? _timer;
  int _totalSeconds = 0;
  int _remainingSeconds = 0;
  bool _isRunning = false;

  final List<int> _quickPresets = [30, 45, 60, 90, 120];

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void startTimer(int seconds) {
    _timer?.cancel();
    HapticFeedback.lightImpact();
    setState(() {
      _totalSeconds = seconds;
      _remainingSeconds = seconds;
      _isRunning = true;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() {
          _remainingSeconds = 0;
          _isRunning = false;
        });
        // Báo rung hoàn thành nghỉ
        HapticFeedback.heavyImpact();
        widget.onTimerFinished?.call();
      } else {
        setState(() {
          _remainingSeconds--;
        });
      }
    });
  }

  void addTime(int seconds) {
    if (_isRunning) {
      HapticFeedback.selectionClick();
      setState(() {
        _totalSeconds += seconds;
        _remainingSeconds += seconds;
      });
    }
  }

  void cancelTimer() {
    _timer?.cancel();
    HapticFeedback.selectionClick();
    setState(() {
      _remainingSeconds = 0;
      _isRunning = false;
    });
  }

  String _formatTime(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final progress = _totalSeconds > 0 ? (_remainingSeconds / _totalSeconds) : 0.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _isRunning ? AppColors.accentSecondary.withOpacity(0.5) : AppColors.borderCard,
          width: 1.2,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                Icons.timer_outlined,
                color: _isRunning ? AppColors.accentSecondary : AppColors.textMuted,
                size: 20,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'REST TIMER',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: _isRunning ? AppColors.accentSecondary : AppColors.textMuted,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Spacer(),
              if (_isRunning) ...[
                Text(
                  _formatTime(_remainingSeconds),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: AppColors.accentSecondary,
                    fontFamily: 'monospace',
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () => addTime(15),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.bgInput,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.borderCard),
                    ),
                    child: const Text(
                      '+15s',
                      style: TextStyle(color: AppColors.textPrimary, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: cancelTimer,
                  child: const Padding(
                    padding: EdgeInsets.all(4.0),
                    child: Icon(Icons.close, color: AppColors.statusWarning, size: 20),
                  ),
                ),
              ],
            ],
          ),

          if (_isRunning) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor: AppColors.bgInput,
                valueColor: const AlwaysStoppedAnimation<Color>(AppColors.accentSecondary),
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            // Quick preset buttons: [30s] [45s] [60s] [90s] [120s]
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: _quickPresets.map((sec) {
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: InkWell(
                      onTap: () => startTimer(sec),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.bgInput,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.borderCard),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '${sec}s',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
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
