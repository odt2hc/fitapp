import 'dart:async';
import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../models/workout_session.dart';

/// Tính số giây đã trôi qua ban đầu của một buổi tập đang diễn ra.
int _computeInitialElapsedSeconds(WorkoutSession session) {
  if (session.durationSeconds > 0) {
    return session.durationSeconds;
  }
  if (session.startTime != null) {
    return DateTime.now().difference(session.startTime!).inSeconds.clamp(0, 86400);
  }
  return 0;
}

/// Định dạng giây sang MM:SS hoặc HH:MM:SS.
String _formatElapsedDuration(int totalSeconds) {
  final safeSeconds = totalSeconds < 0 ? 0 : totalSeconds;
  final hours = safeSeconds ~/ 3600;
  final minutes = (safeSeconds % 3600) ~/ 60;
  final seconds = safeSeconds % 60;
  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    final hh = hours.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }
  return '$mm:$ss';
}

/// Chấm radar nhấp nháy trực tiếp (60fps) biểu thị buổi tập đang diễn ra.
class AnimatedLivePulseDot extends StatefulWidget {
  final Color color;
  final double size;

  const AnimatedLivePulseDot({
    super.key,
    this.color = AppColors.accentPrimary,
    this.size = 10,
  });

  @override
  State<AnimatedLivePulseDot> createState() => _AnimatedLivePulseDotState();
}

class _AnimatedLivePulseDotState extends State<AnimatedLivePulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();

    _scaleAnimation = Tween<double>(begin: 1.0, end: 2.3).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _opacityAnimation = Tween<double>(begin: 0.75, end: 0.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final containerExtent = widget.size * 2.0;

    return SizedBox(
      width: containerExtent,
      height: containerExtent,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return Transform.scale(
                scale: _scaleAnimation.value,
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: widget.color.withOpacity(_opacityAnimation.value),
                      width: 1.6,
                    ),
                    color: widget.color.withOpacity(_opacityAnimation.value * 0.25),
                  ),
                ),
              );
            },
          ),
          Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color,
              boxShadow: [
                BoxShadow(
                  color: widget.color.withOpacity(0.75),
                  blurRadius: widget.size * 0.85,
                  spreadRadius: 0.8,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Thẻ spotlight nổi bật hiển thị buổi tập đang diễn ra với viền thở Neon Volt,
/// hiệu ứng shimmer quét chéo tinh tế và đồng hồ đếm giây trực tiếp cục bộ.
class ActiveWorkoutSpotlightCard extends StatefulWidget {
  final WorkoutSession session;
  final String? clientName;
  final Color accentColor;
  final VoidCallback onResume;
  final bool isDifferentWeek;
  final VoidCallback? onJumpToWeek;
  final EdgeInsetsGeometry margin;

  const ActiveWorkoutSpotlightCard({
    super.key,
    required this.session,
    this.clientName,
    this.accentColor = AppColors.accentPrimary,
    required this.onResume,
    this.isDifferentWeek = false,
    this.onJumpToWeek,
    this.margin = const EdgeInsets.fromLTRB(16, 10, 16, 6),
  });

  @override
  State<ActiveWorkoutSpotlightCard> createState() =>
      _ActiveWorkoutSpotlightCardState();
}

class _ActiveWorkoutSpotlightCardState extends State<ActiveWorkoutSpotlightCard>
    with TickerProviderStateMixin {
  late final AnimationController _glowController;
  late final Animation<double> _glowAnim;
  late final AnimationController _shimmerController;
  Timer? _elapsedTimer;

  late int _baseSeconds;
  late DateTime _anchorTime;
  late int _elapsedSeconds;

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _glowAnim = CurvedAnimation(
      parent: _glowController,
      curve: Curves.easeInOut,
    );

    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();

    _resetElapsedTracking();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final delta =
          DateTime.now().difference(_anchorTime).inSeconds.clamp(0, 86400);
      final nextSeconds = _baseSeconds + delta;
      if (nextSeconds != _elapsedSeconds) {
        setState(() {
          _elapsedSeconds = nextSeconds;
        });
      }
    });
  }

  void _resetElapsedTracking() {
    _baseSeconds = _computeInitialElapsedSeconds(widget.session);
    _anchorTime = DateTime.now();
    _elapsedSeconds = _baseSeconds;
  }

  @override
  void didUpdateWidget(covariant ActiveWorkoutSpotlightCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.id != widget.session.id ||
        oldWidget.session.durationSeconds != widget.session.durationSeconds ||
        oldWidget.session.startTime != widget.session.startTime) {
      _resetElapsedTracking();
    }
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    _glowController.dispose();
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final totalSets = session.totalSetsCount;
    final completedSets = session.completedSetsCount;
    final progress =
        totalSets > 0 ? (completedSets / totalSets).clamp(0.0, 1.0) : 0.0;
    final hasClientName =
        widget.clientName != null && widget.clientName!.trim().isNotEmpty;

    return Padding(
      padding: widget.margin,
      child: AnimatedBuilder(
        animation: _glowAnim,
        builder: (context, child) {
          final borderOpacity = 0.45 + (_glowAnim.value * 0.45);
          final shadowOpacity = 0.12 + (_glowAnim.value * 0.2);
          final blurRadius = 12.0 + (_glowAnim.value * 10.0);

          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  widget.accentColor.withOpacity(0.10),
                  AppColors.bgCard,
                  AppColors.bgCard,
                ],
              ),
              border: Border.all(
                color: widget.accentColor.withOpacity(borderOpacity),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: widget.accentColor.withOpacity(shadowOpacity),
                  blurRadius: blurRadius,
                  spreadRadius: 0.5,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: child,
          );
        },
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onResume,
            borderRadius: BorderRadius.circular(16),
            splashColor: widget.accentColor.withOpacity(0.14),
            highlightColor: widget.accentColor.withOpacity(0.06),
            child: Stack(
              children: [
                // Subtle diagonal shimmer sweep across the card highlight
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _shimmerController,
                      builder: (context, _) {
                        final shift = (_shimmerController.value * 2.6) - 1.3;
                        return DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment(shift - 0.6, -1.0),
                              end: Alignment(shift + 0.6, 1.0),
                              colors: [
                                Colors.transparent,
                                widget.accentColor.withOpacity(0.045),
                                Colors.white.withOpacity(0.035),
                                Colors.transparent,
                              ],
                              stops: const [0.0, 0.42, 0.52, 1.0],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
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
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AnimatedLivePulseDot(
                                      color: widget.accentColor,
                                      size: 9,
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        'BUỔI TẬP ĐANG DIỄN RA',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: widget.accentColor,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.45,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                _buildSavedChip(),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildLiveTimerPill(),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Middle info
                      if (hasClientName) ...[
                        Text(
                          widget.clientName!.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 3),
                      ],
                      Text(
                        'Tuần ${session.weekNumber} • Buổi ${session.sessionNumber} (${session.dayOfWeek})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: hasClientName
                              ? AppColors.textSecondary
                              : AppColors.textPrimary,
                          fontSize: hasClientName ? 13.5 : 15,
                          fontWeight:
                              hasClientName ? FontWeight.w600 : FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Sets & exercises summary + progress percent
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '$completedSets/$totalSets sets • ${session.exercises.length} bài',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${(progress * 100).round()}%',
                            style: TextStyle(
                              color: widget.accentColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),

                      // Sleek Neon Volt progress bar
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0, end: progress),
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeOutCubic,
                          builder: (context, value, _) {
                            return LinearProgressIndicator(
                              value: value,
                              minHeight: 6,
                              backgroundColor: AppColors.bgInput,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                widget.accentColor,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Bottom CTA row (360px-safe)
                      Row(
                        children: [
                          Expanded(
                            child: _buildPrimaryCtaButton(),
                          ),
                          if (widget.isDifferentWeek &&
                              widget.onJumpToWeek != null) ...[
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: widget.onJumpToWeek,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.accentSecondary,
                                side: BorderSide(
                                  color: AppColors.accentSecondary
                                      .withOpacity(0.55),
                                  width: 1.2,
                                ),
                                backgroundColor: AppColors.accentSecondary
                                    .withOpacity(0.08),
                                minimumSize: const Size(0, 44),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(11),
                                ),
                              ),
                              child: Text(
                                'Tới Tuần ${session.weekNumber}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSavedChip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
      decoration: BoxDecoration(
        color: AppColors.statusSuccess.withOpacity(0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: AppColors.statusSuccess.withOpacity(0.45),
          width: 0.9,
        ),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.cloud_done_rounded,
            size: 10.5,
            color: AppColors.statusSuccess,
          ),
          SizedBox(width: 3),
          Text(
            'ĐÃ LƯU',
            style: TextStyle(
              color: AppColors.statusSuccess,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveTimerPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.bgInput,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: widget.accentColor.withOpacity(0.32),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.timer_outlined,
            size: 13,
            color: widget.accentColor,
          ),
          const SizedBox(width: 4),
          Text(
            _formatElapsedDuration(_elapsedSeconds),
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              fontFamily: 'monospace',
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrimaryCtaButton() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: Stack(
        children: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: widget.onResume,
              style: ElevatedButton.styleFrom(
                backgroundColor: widget.accentColor,
                foregroundColor: Colors.black,
                elevation: 0,
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.play_arrow_rounded, size: 19),
                  SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      'TIẾP TỤC TẬP NGAY',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Subtle diagonal shimmer sweep across CTA
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _shimmerController,
                builder: (context, _) {
                  final shift = (_shimmerController.value * 2.8) - 1.4;
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(shift - 0.35, -1.0),
                        end: Alignment(shift + 0.35, 1.0),
                        colors: [
                          Colors.transparent,
                          Colors.white.withOpacity(0.24),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.5, 1.0],
                      ),
                    ),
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

/// Khung viền phát sáng động bọc quanh thẻ buổi tập đang diễn ra trong danh sách.
class AnimatedInProgressSessionFrame extends StatefulWidget {
  final Widget child;
  final WorkoutSession session;
  final Color accentColor;

  const AnimatedInProgressSessionFrame({
    super.key,
    required this.child,
    required this.session,
    this.accentColor = AppColors.accentPrimary,
  });

  @override
  State<AnimatedInProgressSessionFrame> createState() =>
      _AnimatedInProgressSessionFrameState();
}

class _AnimatedInProgressSessionFrameState
    extends State<AnimatedInProgressSessionFrame>
    with TickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnim;
  late final AnimationController _shimmerController;
  Timer? _elapsedTimer;

  late int _baseSeconds;
  late DateTime _anchorTime;
  late int _elapsedSeconds;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _pulseAnim = CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    );

    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();

    _resetElapsedTracking();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final delta =
          DateTime.now().difference(_anchorTime).inSeconds.clamp(0, 86400);
      final nextSeconds = _baseSeconds + delta;
      if (nextSeconds != _elapsedSeconds) {
        setState(() {
          _elapsedSeconds = nextSeconds;
        });
      }
    });
  }

  void _resetElapsedTracking() {
    _baseSeconds = _computeInitialElapsedSeconds(widget.session);
    _anchorTime = DateTime.now();
    _elapsedSeconds = _baseSeconds;
  }

  @override
  void didUpdateWidget(covariant AnimatedInProgressSessionFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.id != widget.session.id ||
        oldWidget.session.durationSeconds != widget.session.durationSeconds ||
        oldWidget.session.startTime != widget.session.startTime) {
      _resetElapsedTracking();
    }
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    _pulseController.dispose();
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final completedSets = widget.session.completedSetsCount;
    final totalSets = widget.session.totalSetsCount;
    final progress =
        totalSets > 0 ? (completedSets / totalSets).clamp(0.0, 1.0) : 0.0;

    return AnimatedBuilder(
      animation: _pulseAnim,
      builder: (context, child) {
        final borderAlpha = 0.55 + (_pulseAnim.value * 0.45);
        final auraAlpha = 0.14 + (_pulseAnim.value * 0.20);
        final auraBlur = 10.0 + (_pulseAnim.value * 10.0);

        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: widget.accentColor.withOpacity(borderAlpha),
              width: 2.0,
            ),
            boxShadow: [
              BoxShadow(
                color: widget.accentColor.withOpacity(auraAlpha),
                blurRadius: auraBlur,
                spreadRadius: 0.8,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: child,
          ),
        );
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      widget.accentColor.withOpacity(0.22),
                      widget.accentColor.withOpacity(0.08),
                    ],
                  ),
                ),
                child: Row(
                  children: [
                    AnimatedLivePulseDot(
                      color: widget.accentColor,
                      size: 8,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'ĐANG TẬP',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: widget.accentColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.45,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.bgPrimary.withOpacity(0.8),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: widget.accentColor.withOpacity(0.45),
                          width: 0.9,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.timer_outlined,
                            size: 11.5,
                            color: widget.accentColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _formatElapsedDuration(_elapsedSeconds),
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'monospace',
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.bgPrimary.withOpacity(0.8),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: widget.accentColor.withOpacity(0.45),
                          width: 0.9,
                        ),
                      ),
                      child: Text(
                        '$completedSets/$totalSets sets',
                        style: TextStyle(
                          color: widget.accentColor,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _shimmerController,
                    builder: (context, _) {
                      final shift = (_shimmerController.value * 2.8) - 1.4;
                      return DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment(shift - 0.45, -1.0),
                            end: Alignment(shift + 0.45, 1.0),
                            colors: [
                              Colors.transparent,
                              widget.accentColor.withOpacity(0.10),
                              Colors.white.withOpacity(0.08),
                              Colors.transparent,
                            ],
                            stops: const [0.0, 0.42, 0.52, 1.0],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
          ClipRRect(
            borderRadius: BorderRadius.zero,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: progress),
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                return LinearProgressIndicator(
                  value: value,
                  minHeight: 3.5,
                  backgroundColor: AppColors.bgInput,
                  valueColor: AlwaysStoppedAnimation<Color>(widget.accentColor),
                );
              },
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

/// Lựa chọn của huấn luyện viên khi có một buổi tập khác đang dang dở.
enum ActiveWorkoutGuardChoice {
  resumeExisting,
  completeOldAndStartNew,
  cancelOldAndStartNew,
  cancel,
}

/// Bottom sheet bảo vệ tiến độ buổi tập đang diễn ra khỏi việc mở trùng buổi mới.
class ActiveWorkoutGuardSheet extends StatelessWidget {
  final WorkoutSession activeSession;
  final String clientName;
  final String? requestedLabel;

  const ActiveWorkoutGuardSheet({
    super.key,
    required this.activeSession,
    required this.clientName,
    this.requestedLabel,
  });

  static Future<ActiveWorkoutGuardChoice?> show(
    BuildContext context, {
    required WorkoutSession activeSession,
    required String clientName,
    String? requestedLabel,
  }) {
    return showModalBottomSheet<ActiveWorkoutGuardChoice>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.76),
      builder: (ctx) => ActiveWorkoutGuardSheet(
        activeSession: activeSession,
        clientName: clientName,
        requestedLabel: requestedLabel,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final completedSets = activeSession.completedSetsCount;
    final totalSets = activeSession.totalSetsCount;
    final elapsedText = _formatElapsedDuration(
      _computeInitialElapsedSeconds(activeSession),
    );
    final hasRequestedLabel =
        requestedLabel != null && requestedLabel!.trim().isNotEmpty;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.bgCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(
              color: AppColors.accentPrimary.withOpacity(0.32),
              width: 1.2,
            ),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Drag handle
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.textMuted.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Prominent flash/shield icon + Header title
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.statusWarning.withOpacity(0.14),
                        border: Border.all(
                          color: AppColors.statusWarning.withOpacity(0.55),
                          width: 1.4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.statusWarning.withOpacity(0.2),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                      child: const Stack(
                        alignment: Alignment.center,
                        children: [
                          Icon(
                            Icons.shield_outlined,
                            color: AppColors.statusWarning,
                            size: 26,
                          ),
                          Icon(
                            Icons.bolt_rounded,
                            color: AppColors.accentPrimary,
                            size: 15,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'ĐANG CÓ BUỔI TẬP CHƯA HOÀN THÀNH',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.2,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Highlighted active session summary card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.bgPrimary,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.accentPrimary.withOpacity(0.42),
                      width: 1.2,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const AnimatedLivePulseDot(
                            color: AppColors.accentPrimary,
                            size: 9,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              clientName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Tuần ${activeSession.weekNumber} • Buổi ${activeSession.sessionNumber} (${activeSession.dayOfWeek})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.accentPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _buildStatChip(
                            icon: Icons.fitness_center_rounded,
                            label: '$completedSets/$totalSets sets',
                            color: AppColors.accentSecondary,
                          ),
                          _buildStatChip(
                            icon: Icons.timer_outlined,
                            label: elapsedText,
                            color: AppColors.accentPrimary,
                            monospace: true,
                          ),
                          _buildStatChip(
                            icon: Icons.list_alt_rounded,
                            label: '${activeSession.exercises.length} bài tập',
                            color: AppColors.textSecondary,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.statusSuccess.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: AppColors.statusSuccess.withOpacity(0.35),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.verified_user_rounded,
                              size: 15,
                              color: AppColors.statusSuccess,
                            ),
                            SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                'Dữ liệu mức tạ & rep đã được lưu an toàn',
                                style: TextStyle(
                                  color: AppColors.statusSuccess,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Warning explanation
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.bgInput.withOpacity(0.65),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borderCard),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'FitApp tạm khóa mở cùng lúc buổi tập thứ hai để đảm bảo toàn bộ tiến độ, lịch sử set và thời gian tập trước đó không bị ghi đè hay thất lạc.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      ),
                      if (hasRequestedLabel) ...[
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.arrow_forward_rounded,
                              size: 15,
                              color: AppColors.accentSecondary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Buổi bạn vừa chọn: ${requestedLabel!.trim()}',
                                style: const TextStyle(
                                  color: AppColors.accentSecondary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Action 1: Primary Neon Volt ElevatedButton
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.pop(
                      context,
                      ActiveWorkoutGuardChoice.resumeExisting,
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 20),
                    label: const Text(
                      'TIẾP TỤC BUỔI ĐANG TẬP',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.35,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accentPrimary,
                      foregroundColor: Colors.black,
                      elevation: 0,
                      minimumSize: const Size(double.infinity, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Action 2: Secondary Emerald OutlinedButton
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(
                      context,
                      ActiveWorkoutGuardChoice.completeOldAndStartNew,
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.statusSuccess,
                      backgroundColor:
                          AppColors.statusSuccess.withOpacity(0.08),
                      side: BorderSide(
                        color: AppColors.statusSuccess.withOpacity(0.65),
                        width: 1.3,
                      ),
                      minimumSize: const Size(double.infinity, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle_outline_rounded, size: 18),
                        SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'HOÀN THÀNH & LƯU BUỔI CŨ, TẬP MỚI',
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.25,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Action 3: Destructive Sunset Orange / Red OutlinedButton + Warning Caption
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(
                      context,
                      ActiveWorkoutGuardChoice.cancelOldAndStartNew,
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.statusWarning,
                      backgroundColor:
                          AppColors.statusDanger.withOpacity(0.08),
                      side: BorderSide(
                        color: AppColors.statusDanger.withOpacity(0.65),
                        width: 1.3,
                      ),
                      minimumSize: const Size(double.infinity, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.delete_sweep_outlined,
                          size: 18,
                          color: AppColors.statusWarning,
                        ),
                        SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'HỦY BUỔI ĐANG TẬP & TẬP BUỔI MỚI',
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.statusWarning,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.25,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.statusDanger.withOpacity(0.09),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.statusDanger.withOpacity(0.4),
                      width: 1,
                    ),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 15,
                        color: AppColors.statusWarning,
                      ),
                      SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'Cảnh báo: Hủy buổi đang tập sẽ làm mất toàn bộ dữ liệu (mức tạ, reps, sets) đã ghi của buổi đó.',
                          style: TextStyle(
                            color: AppColors.statusWarning,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),

                // Action 4: Muted TextButton
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => Navigator.pop(
                      context,
                      ActiveWorkoutGuardChoice.cancel,
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textMuted,
                      minimumSize: const Size(double.infinity, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'QUAY LẠI',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatChip({
    required IconData icon,
    required String label,
    required Color color,
    bool monospace = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.bgInput,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderCard),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              fontFamily: monospace ? 'monospace' : null,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
