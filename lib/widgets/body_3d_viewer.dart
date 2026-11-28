import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show rootBundle;
import '../core/constants/app_colors.dart';
import '../core/utils/muscle_development_analyzer.dart';

/// Mô hình Người Thể hình Giải phẫu 3D Cao cấp (Sculpted Realistic Male 15,602 Vertices)
/// - Icon nào được chọn thì CHỈ vùng cơ đó phát sáng màu đặc trưng trên cơ thể 3D & Camera tự động Zoom Focus vào vùng đó.
/// - Tích hợp Card Đánh giá Cân bằng % Thân trên & % Thân dưới.
/// - Thống kê thực chiến theo Mức tạ Set cao nhất & Tuần đạt được (không dùng tổng vĩ mô).
class Body3DDevelopmentView extends StatefulWidget {
  final BodyDevelopmentReport report;
  final ValueChanged<int?> onWeekChanged;
  final ValueChanged<String>? onInspectExercise1Rm;

  const Body3DDevelopmentView({
    super.key,
    required this.report,
    required this.onWeekChanged,
    this.onInspectExercise1Rm,
  });

  @override
  State<Body3DDevelopmentView> createState() => _Body3DDevelopmentViewState();
}

class _Human3DMeshCache {
  static _LoadedHumanMesh? _cachedMesh;
  static Future<_LoadedHumanMesh>? _loadingFuture;

  static _LoadedHumanMesh? get current => _cachedMesh;

  static Future<_LoadedHumanMesh> load() async {
    if (_cachedMesh != null) return _cachedMesh!;
    _loadingFuture ??=
        _LoadedHumanMesh.loadFromAsset('assets/models/athletic_male_3d.bin');
    final loaded = await _loadingFuture!;
    _cachedMesh = loaded;
    return loaded;
  }
}

/// Sân khấu mô hình người 3D Hologram xoay 360° tái sử dụng chung (ví dụ tab InBody).
class Human3DHologramStage extends StatefulWidget {
  final double initialYaw;
  final bool interactive;
  final bool showHologramWire;
  final bool showPedestal;

  const Human3DHologramStage({
    super.key,
    this.initialYaw = 0.0,
    this.interactive = true,
    this.showHologramWire = true,
    this.showPedestal = true,
  });

  @override
  State<Human3DHologramStage> createState() => _Human3DHologramStageState();
}

class _Human3DHologramStageState extends State<Human3DHologramStage>
    with SingleTickerProviderStateMixin {
  _LoadedHumanMesh? _mesh;
  late double _yaw;
  double _angularVelocity = 0.0;
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;

  @override
  void initState() {
    super.initState();
    _yaw = _normalizeAngle(widget.initialYaw);
    _mesh = _Human3DMeshCache.current;
    _ticker = createTicker(_onTick);
    if (_mesh == null) {
      _loadMesh();
    }
  }

  Future<void> _loadMesh() async {
    try {
      final loaded = await _Human3DMeshCache.load();
      if (mounted) {
        setState(() {
          _mesh = loaded;
        });
      }
    } catch (_) {
      // Graceful fallback if asset bundle is unavailable in minimal test env
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  static double _normalizeAngle(double a) {
    var r = a % (math.pi * 2);
    if (r < 0) r += math.pi * 2;
    return r;
  }

  void _onTick(Duration elapsed) {
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }
    final dt = ((elapsed - _lastTick).inMicroseconds / 1000000.0).clamp(0.0, 0.05);
    _lastTick = elapsed;

    if (_angularVelocity.abs() > 0.012) {
      if (mounted) {
        setState(() {
          _yaw = _normalizeAngle(_yaw + _angularVelocity * dt);
          _angularVelocity *= math.pow(0.07, dt).toDouble();
        });
      }
    } else {
      _angularVelocity = 0.0;
      _lastTick = Duration.zero;
      if (_ticker.isActive) {
        _ticker.stop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_mesh == null) {
      return const Center(
        child: CircularProgressIndicator(
          color: Color(0xFF38BDF8),
          strokeWidth: 2.0,
        ),
      );
    }

    final paint = CustomPaint(
      painter: _InBodyHolo3DPainter(
        mesh: _mesh!,
        yaw: _yaw,
        showHologramWire: widget.showHologramWire,
        showPedestal: widget.showPedestal,
      ),
      child: const SizedBox.expand(),
    );

    if (!widget.interactive) return paint;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) {
        _angularVelocity = 0.0;
        _lastTick = Duration.zero;
        if (_ticker.isActive) _ticker.stop();
      },
      onHorizontalDragUpdate: (d) {
        setState(() {
          _yaw = _normalizeAngle(_yaw - d.delta.dx * 0.013);
        });
      },
      onHorizontalDragEnd: (d) {
        _angularVelocity =
            (-d.velocity.pixelsPerSecond.dx * 0.0042).clamp(-5.5, 5.5);
        if (_angularVelocity.abs() > 0.012 && !_ticker.isActive) {
          _lastTick = Duration.zero;
          _ticker.start();
        }
      },
      child: paint,
    );
  }
}

class _Body3DDevelopmentViewState extends State<Body3DDevelopmentView>
    with SingleTickerProviderStateMixin {
  _LoadedHumanMesh? _mesh;

  double _yaw = 2.35;
  double _angularVelocity = 0.0;
  double? _targetYaw = 2.72;

  // Chế độ Camera Focus vào nhóm cơ đang chọn (yOffset & zoom)
  double _focusY = 0.0;
  double _targetFocusY = 0.0;
  double _zoom = 1.0;
  double _targetZoom = 1.0;

  bool _showHologramWire = true;

  // null = Chế độ Toàn thân (chưa khóa riêng 1 vùng cơ); khi chọn Icon sẽ chỉ tô sáng & zoom focus vùng đó
  BodyMuscleId? _selectedMuscleId;
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  _ScreenHitGrid? _lastHitGrid;

  @override
  void initState() {
    super.initState();
    if (widget.report.strongestMuscle != null) {
      _selectedMuscleId = widget.report.strongestMuscle!.id;
      _targetYaw = _idealYawForMuscle(_selectedMuscleId!);
      final focus = _idealFocusForMuscle(_selectedMuscleId!);
      _targetFocusY = focus.$1;
      _targetZoom = focus.$2;
    }
    _mesh = _Human3DMeshCache.current;
    if (_mesh == null) {
      _loadMesh();
    }
    _ticker = createTicker(_onTick)..start();
  }

  Future<void> _loadMesh() async {
    final loaded = await _Human3DMeshCache.load();
    if (mounted) {
      setState(() {
        _mesh = loaded;
      });
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }
    final dt = ((elapsed - _lastTick).inMicroseconds / 1000000.0).clamp(0.0, 0.05);
    _lastTick = elapsed;

    bool needsRepaint = false;
    final lerpFactor = (dt * 8.5).clamp(0.0, 0.42);

    if (_targetYaw != null) {
      final diff = _shortestAngleDiff(_yaw, _targetYaw!);
      if (diff.abs() < 0.008) {
        _yaw = _normalizeAngle(_targetYaw!);
        _targetYaw = null;
      } else {
        _yaw = _normalizeAngle(_yaw + diff * lerpFactor);
      }
      needsRepaint = true;
    } else if (_angularVelocity.abs() > 0.012) {
      _yaw = _normalizeAngle(_yaw + _angularVelocity * dt);
      _angularVelocity *= math.pow(0.07, dt).toDouble();
      needsRepaint = true;
    } else if (_angularVelocity != 0.0) {
      _angularVelocity = 0.0;
    }

    if ((_focusY - _targetFocusY).abs() > 0.003) {
      _focusY += (_targetFocusY - _focusY) * lerpFactor;
      needsRepaint = true;
    } else {
      _focusY = _targetFocusY;
    }

    if ((_zoom - _targetZoom).abs() > 0.003) {
      _zoom += (_targetZoom - _zoom) * lerpFactor;
      needsRepaint = true;
    } else {
      _zoom = _targetZoom;
    }

    if (needsRepaint && mounted) {
      setState(() {});
    }
  }

  static double _normalizeAngle(double a) {
    var r = a % (math.pi * 2);
    if (r < 0) r += math.pi * 2;
    return r;
  }

  static double _shortestAngleDiff(double from, double to) {
    var diff = (to - from) % (math.pi * 2);
    if (diff > math.pi) diff -= math.pi * 2;
    if (diff < -math.pi) diff += math.pi * 2;
    return diff;
  }

  static double _idealYawForMuscle(BodyMuscleId id) {
    switch (id) {
      case BodyMuscleId.chest:
        return 0.22;
      case BodyMuscleId.abs:
        return 0.0;
      case BodyMuscleId.shoulders:
        return 0.62;
      case BodyMuscleId.arms:
        return 0.82;
      case BodyMuscleId.back:
        return 2.75;
      case BodyMuscleId.glutes:
        return 2.68;
      case BodyMuscleId.thighs:
        return -0.32;
      case BodyMuscleId.calves:
        return 2.82;
    }
  }

  /// Trả về (tâm độ cao Y chuẩn hoá -1..1 cần focus, hệ số phóng đại Zoom) cho từng vùng cơ
  static (double, double) _idealFocusForMuscle(BodyMuscleId id) {
    switch (id) {
      case BodyMuscleId.shoulders:
        return (0.52, 1.38);
      case BodyMuscleId.chest:
        return (0.44, 1.38);
      case BodyMuscleId.back:
        return (0.38, 1.34);
      case BodyMuscleId.arms:
        return (0.32, 1.35);
      case BodyMuscleId.abs:
        return (0.20, 1.40);
      case BodyMuscleId.glutes:
        return (-0.02, 1.40);
      case BodyMuscleId.thighs:
        return (-0.28, 1.36);
      case BodyMuscleId.calves:
        return (-0.60, 1.42);
    }
  }

  void _selectMuscle(BodyMuscleId id, {bool autoRotateAndZoom = true}) {
    setState(() {
      // Nếu bấm lại chính icon đang được focus -> thu phóng về góc nhìn Toàn thân nhưng vẫn giữ chọn nhóm cơ đó, hoặc bấm nút Toàn thân để bỏ lọc
      if (_selectedMuscleId == id && _targetZoom > 1.05 && autoRotateAndZoom) {
        _targetFocusY = 0.0;
        _targetZoom = 1.0;
        return;
      }
      _selectedMuscleId = id;
      _angularVelocity = 0.0;
      if (autoRotateAndZoom) {
        _targetYaw = _normalizeAngle(_idealYawForMuscle(id));
        final focus = _idealFocusForMuscle(id);
        _targetFocusY = focus.$1;
        _targetZoom = focus.$2;
      }
    });
  }

  void _resetFullBodyView() {
    setState(() {
      _angularVelocity = 0.0;
      _targetFocusY = 0.0;
      _targetZoom = 1.0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final fallbackMuscle =
        report.strongestMuscle ?? report.muscles[BodyMuscleId.chest]!;
    final selectedEval = _selectedMuscleId != null
        ? (report.muscles[_selectedMuscleId!] ?? fallbackMuscle)
        : fallbackMuscle;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Thanh chọn Tuần tập luyện nhỏ gọn
        if (report.availableWeeks.isNotEmpty) ...[
          SizedBox(
            height: 30,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _buildWeekChip(
                  label: 'Toàn quá trình',
                  selected: report.selectedWeek == null,
                  onTap: () => widget.onWeekChanged(null),
                ),
                ...report.availableWeeks.map(
                  (w) => _buildWeekChip(
                    label: 'Tuần $w',
                    selected: report.selectedWeek == w,
                    onTap: () => widget.onWeekChanged(w),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],

        // 2. SÂN KHẤU MÔ HÌNH 3D + 2 CỘT ICON NHÓM CƠ MÀU PHÂN BIỆT 2 BÊN
        Container(
          decoration: BoxDecoration(
            gradient: const RadialGradient(
              center: Alignment(0.0, 0.08),
              radius: 0.96,
              colors: [
                Color(0xFF0E2545),
                Color(0xFF071122),
                Color(0xFF040812),
              ],
              stops: [0.0, 0.56, 1.0],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: const Color(0xFF38BDF8).withOpacity(0.24),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF00D4FF).withOpacity(0.10),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final stageW = constraints.maxWidth;
              final stageH = (stageW * 1.18).clamp(370.0, 445.0);

              return SizedBox(
                width: stageW,
                height: stageH,
                child: Stack(
                  children: [
                    // Vùng vẽ & vuốt xoay 3D 360° ở trung tâm
                    Positioned.fill(
                      child: _mesh == null
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: Color(0xFF38BDF8),
                                strokeWidth: 2.5,
                              ),
                            )
                          : GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onHorizontalDragStart: (_) {
                                _targetYaw = null;
                                _angularVelocity = 0.0;
                              },
                              onHorizontalDragUpdate: (d) {
                                setState(() {
                                  _yaw = _normalizeAngle(_yaw - d.delta.dx * 0.013);
                                });
                              },
                              onHorizontalDragEnd: (d) {
                                _angularVelocity =
                                    (-d.velocity.pixelsPerSecond.dx * 0.0042)
                                        .clamp(-6.0, 6.0);
                              },
                              onTapUp: (d) {
                                final hit = _lastHitGrid?.lookup(d.localPosition);
                                if (hit != null) {
                                  _selectMuscle(hit, autoRotateAndZoom: true);
                                }
                              },
                              child: CustomPaint(
                                painter: _RealisticHuman3DPainter(
                                  mesh: _mesh!,
                                  yaw: _yaw,
                                  focusY: _focusY,
                                  zoom: _zoom,
                                  muscles: report.muscles,
                                  selectedMuscleId: _selectedMuscleId,
                                  showHologramWire: _showHologramWire,
                                  onHitGridUpdated: (grid) {
                                    _lastHitGrid = grid;
                                  },
                                ),
                              ),
                            ),
                    ),

                    // Thanh điều khiển góc nhìn gọn nhẹ trên đỉnh
                    Positioned(
                      top: 10,
                      left: 12,
                      right: 12,
                      child: Row(
                        children: [
                          _buildTopTinyBtn(
                            label: 'Trước',
                            onTap: () => setState(() {
                              _angularVelocity = 0;
                              _targetYaw = 0.15;
                            }),
                          ),
                          const SizedBox(width: 5),
                          _buildTopTinyBtn(
                            label: 'Sau',
                            onTap: () => setState(() {
                              _angularVelocity = 0;
                              _targetYaw = 2.75;
                            }),
                          ),
                          if (_targetZoom > 1.05 || _zoom > 1.05) ...[
                            const SizedBox(width: 5),
                            _buildTopTinyBtn(
                              label: 'Toàn thân',
                              highlight: true,
                              onTap: _resetFullBodyView,
                            ),
                          ],
                          const Spacer(),
                          InkWell(
                            onTap: () =>
                                setState(() => _showHologramWire = !_showHologramWire),
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: _showHologramWire
                                    ? const Color(0xFF0EA5E9).withOpacity(0.22)
                                    : Colors.white.withOpacity(0.06),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: _showHologramWire
                                      ? const Color(0xFF38BDF8).withOpacity(0.55)
                                      : Colors.white.withOpacity(0.12),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.grid_4x4_rounded,
                                    size: 12,
                                    color: _showHologramWire
                                        ? const Color(0xFF7DD3FC)
                                        : AppColors.textMuted,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Scan 3D',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: _showHologramWire
                                          ? const Color(0xFF7DD3FC)
                                          : AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // CỘT TRÁI: 4 ICON NHÓM CƠ THÂN TRÊN (Vai • Ngực • Lưng • Tay)
                    Positioned(
                      left: 10,
                      top: 46,
                      bottom: 34,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: report.leftSideMuscles
                            .map((m) => _buildSideMuscleIconPod(m))
                            .toList(),
                      ),
                    ),

                    // CỘT PHẢI: 4 ICON NHÓM CƠ THÂN DƯỚI (Bụng • Mông • Đùi • Chân)
                    Positioned(
                      right: 10,
                      top: 46,
                      bottom: 34,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: report.rightSideMuscles
                            .map((m) => _buildSideMuscleIconPod(m))
                            .toList(),
                      ),
                    ),

                    // Chú thích vuốt 360° dưới đáy
                    Positioned(
                      bottom: 8,
                      left: 0,
                      right: 0,
                      child: IgnorePointer(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.threed_rotation_rounded,
                              size: 12,
                              color: Colors.white.withOpacity(0.45),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Vuốt xoay 360° • Chạm Icon để tô màu & Focus vùng cơ',
                              style: TextStyle(
                                fontSize: 9.8,
                                color: Colors.white.withOpacity(0.48),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 12),

        // 3. CARD PHÂN TÍCH ĐÁNH GIÁ % THÂN TRÊN VÀ % THÂN DƯỚI
        _buildUpperLowerEvaluationCard(report),

        const SizedBox(height: 12),

        // 4. CARD THÔNG TIN NHÓM CƠ ĐANG FOCUS (Hiển thị Set tạ cao nhất & Tuần đạt đỉnh)
        _buildFocusedMuscleCard(selectedEval),
      ],
    );
  }

  /// Card Phân tích & Đánh giá Cân bằng % Thân trên (Upper Body) vs % Thân dưới (Lower Body)
  Widget _buildUpperLowerEvaluationCard(BodyDevelopmentReport report) {
    final upperPct = report.upperBodyPct;
    final lowerPct = report.lowerBodyPct;
    final hasData = (upperPct + lowerPct) > 0.1;

    const upperColor = AppColors.accentPrimary; // Neon Volt #CCFF00
    const lowerColor = Color(0xFF00E5FF); // Hyper Cyan #00E5FF

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF111622),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.balance_rounded, color: Color(0xFF38BDF8), size: 17),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'ĐÁNH GIÁ THÂN TRÊN & THÂN DƯỚI',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: 0.3,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (report.upperLowerStatusLabel == 'Phát triển cân đối'
                          ? const Color(0xFF10B981)
                          : const Color(0xFF38BDF8))
                      .withOpacity(0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  report.upperLowerStatusLabel,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: report.upperLowerStatusLabel == 'Phát triển cân đối'
                        ? const Color(0xFF34D399)
                        : const Color(0xFF7DD3FC),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Hai khối phần trăm đối xứng trực quan
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFF182030),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: upperColor.withOpacity(0.28)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 4,
                        height: 28,
                        decoration: BoxDecoration(
                          color: upperColor,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'THÂN TRÊN',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              hasData ? '${upperPct.toStringAsFixed(1)}%' : '0%',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: upperColor,
                              ),
                            ),
                            const Text(
                              'Vai • Ngực • Lưng • Tay',
                              style: TextStyle(fontSize: 9, color: AppColors.textMuted),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFF182030),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: lowerColor.withOpacity(0.28)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 4,
                        height: 28,
                        decoration: BoxDecoration(
                          color: lowerColor,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'THÂN DƯỚI',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              hasData ? '${lowerPct.toStringAsFixed(1)}%' : '0%',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: lowerColor,
                              ),
                            ),
                            const Text(
                              'Bụng • Mông • Đùi • Chân',
                              style: TextStyle(fontSize: 9, color: AppColors.textMuted),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Thanh tỷ lệ đối xứng 2 đầu
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 7,
              child: hasData
                  ? Row(
                      children: [
                        if (upperPct > 0)
                          Expanded(
                            flex: (upperPct * 10).round().clamp(1, 1000),
                            child: Container(color: upperColor),
                          ),
                        if (lowerPct > 0)
                          Expanded(
                            flex: (lowerPct * 10).round().clamp(1, 1000),
                            child: Container(color: lowerColor),
                          ),
                      ],
                    )
                  : Container(color: const Color(0xFF232C3D)),
            ),
          ),

          const SizedBox(height: 8),
          Text(
            report.upperLowerAdvice,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  /// Nút Icon nhóm cơ đặt dọc 2 bên mô hình 3D với màu sắc đặc trưng riêng biệt
  Widget _buildSideMuscleIconPod(MuscleGroupEvaluation m) {
    final isSelected = m.id == _selectedMuscleId;
    final color = m.signatureColor;
    final isTrained = m.mqScore > 0;
    final progress = isTrained ? ((m.mqScore - 60) / 75.0).clamp(0.18, 1.0) : 0.0;

    return GestureDetector(
      onTap: () => _selectMuscle(m.id, autoRotateAndZoom: true),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 54,
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withOpacity(0.22)
              : const Color(0xFF0A1426).withOpacity(0.78),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? color : color.withOpacity(0.32),
            width: isSelected ? 1.6 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: color.withOpacity(0.38),
                    blurRadius: 14,
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 34,
              height: 34,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 32,
                    height: 32,
                    child: CircularProgressIndicator(
                      value: isTrained ? progress : 1.0,
                      strokeWidth: 2.3,
                      backgroundColor: Colors.white.withOpacity(0.07),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        isSelected
                            ? color
                            : (isTrained ? color.withOpacity(0.8) : color.withOpacity(0.28)),
                      ),
                    ),
                  ),
                  CustomPaint(
                    size: const Size(18, 18),
                    painter: _MuscleVectorIconPainter(
                      muscleId: m.id,
                      color: isSelected ? Colors.white : color,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 3),
            Text(
              m.shortLabelVi,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                color: isSelected ? Colors.white : color.withOpacity(0.92),
                height: 1.05,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeekChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF38BDF8) : const Color(0xFF131822),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? const Color(0xFF38BDF8) : Colors.white.withOpacity(0.08),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10.8,
              fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
              color: selected ? const Color(0xFF04101C) : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopTinyBtn({
    required String label,
    required VoidCallback onTap,
    bool highlight = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: highlight
              ? AppColors.accentPrimary.withOpacity(0.18)
              : Colors.white.withOpacity(0.07),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: highlight
                ? AppColors.accentPrimary.withOpacity(0.55)
                : Colors.white.withOpacity(0.11),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: highlight ? AppColors.accentPrimary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildFocusedMuscleCard(MuscleGroupEvaluation m) {
    final color = m.signatureColor;
    final maxSetStr = m.maxSetWeightKg > 0
        ? '${m.maxSetWeightKg % 1 == 0 ? m.maxSetWeightKg.toInt() : m.maxSetWeightKg.toStringAsFixed(1)} kg × ${m.maxSetReps}'
        : '--';
    final maxWeekStr =
        (m.maxSetWeightKg > 0 && m.maxSetWeek != null) ? 'Tuần ${m.maxSetWeek}' : '--';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF111622),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withOpacity(0.38)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  m.nameVi,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  m.mqScore > 0
                      ? '${m.tierLabelVi} • ${m.effectiveSetsPerWeek.toStringAsFixed(1)} sets/tuần'
                      : 'Chưa tập',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
            ],
          ),

          if (m.mqScore > 0) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                _buildStatPill('Set tạ cao nhất', maxSetStr, color),
                const SizedBox(width: 8),
                _buildStatPill('Đạt tại', maxWeekStr, Colors.white),
                const SizedBox(width: 8),
                _buildStatPill('Chỉ số cơ', '${m.mqScore} MQ', AppColors.accentPrimary),
              ],
            ),
          ],

          if (m.weeklyTrend.length > 1 &&
              m.weeklyTrend.any((w) => w.maxSetWeightKg > 0)) ...[
            const SizedBox(height: 10),
            _buildMiniWeeklyBars(m.weeklyTrend, color),
          ],

          if (m.exercises.isNotEmpty) ...[
            const SizedBox(height: 10),
            ...m.exercises.take(3).map((ex) {
              final wLabel = ex.maxSetWeightKg > 0
                  ? '${ex.maxSetWeightKg % 1 == 0 ? ex.maxSetWeightKg.toInt() : ex.maxSetWeightKg.toStringAsFixed(1)} kg × ${ex.maxSetReps} (T${ex.maxSetWeek})'
                  : '${ex.rawCompletedSets} sets';

              return Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: InkWell(
                  onTap: (widget.onInspectExercise1Rm != null && ex.maxSetWeightKg > 0)
                      ? () => widget.onInspectExercise1Rm!(ex.exerciseName)
                      : null,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF182030),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 3.5,
                          height: 20,
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            ex.exerciseName,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          wLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: color,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ] else ...[
            const SizedBox(height: 8),
            Text(
              m.coachInsight,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textMuted,
                height: 1.38,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatPill(String label, String value, Color valueColor) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFF182030),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 9.2, color: AppColors.textMuted),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 12.8,
                  fontWeight: FontWeight.w900,
                  color: valueColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniWeeklyBars(List<WeeklyMusclePoint> points, Color barColor) {
    final visible = points.length > 8 ? points.sublist(points.length - 8) : points;
    final maxW = visible.map((e) => e.maxSetWeightKg).fold<double>(10.0, math.max);

    return SizedBox(
      height: 46,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: visible.map((pt) {
          final hFactor =
              maxW > 0 ? (pt.maxSetWeightKg / maxW).clamp(0.12, 1.0) : 0.12;
          final isFocus = widget.report.selectedWeek == pt.weekNumber;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      pt.maxSetWeightKg > 0 ? '${pt.maxSetWeightKg.toInt()}k' : '-',
                      style: TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w700,
                        color: pt.maxSetWeightKg > 0 ? barColor : AppColors.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Container(
                    height: 19 * hFactor,
                    decoration: BoxDecoration(
                      color: pt.maxSetWeightKg > 0
                          ? (isFocus ? Colors.white : barColor)
                          : const Color(0xFF232C3D),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'T${pt.weekNumber}',
                    style: TextStyle(
                      fontSize: 8.8,
                      fontWeight: isFocus ? FontWeight.w900 : FontWeight.w500,
                      color: isFocus ? Colors.white : AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Bộ vẽ Vector Icon giải phẫu tối giản cho từng nhóm cơ đặt 2 bên mô hình
class _MuscleVectorIconPainter extends CustomPainter {
  final BodyMuscleId muscleId;
  final Color color;

  const _MuscleVectorIconPainter({
    required this.muscleId,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color.withOpacity(0.28)
      ..style = PaintingStyle.fill;

    final p = Path();
    switch (muscleId) {
      case BodyMuscleId.shoulders:
        p.moveTo(w * 0.12, h * 0.68);
        p.quadraticBezierTo(w * 0.14, h * 0.25, w * 0.42, h * 0.30);
        p.lineTo(w * 0.58, h * 0.30);
        p.quadraticBezierTo(w * 0.86, h * 0.25, w * 0.88, h * 0.68);
        canvas.drawPath(p, stroke);
        canvas.drawCircle(Offset(w * 0.24, h * 0.48), w * 0.12, fill);
        canvas.drawCircle(Offset(w * 0.76, h * 0.48), w * 0.12, fill);
        break;

      case BodyMuscleId.chest:
        final leftPec = Path()
          ..moveTo(w * 0.16, h * 0.30)
          ..lineTo(w * 0.46, h * 0.34)
          ..lineTo(w * 0.46, h * 0.68)
          ..quadraticBezierTo(w * 0.20, h * 0.70, w * 0.16, h * 0.46)
          ..close();
        final rightPec = Path()
          ..moveTo(w * 0.84, h * 0.30)
          ..lineTo(w * 0.54, h * 0.34)
          ..lineTo(w * 0.54, h * 0.68)
          ..quadraticBezierTo(w * 0.80, h * 0.70, w * 0.84, h * 0.46)
          ..close();
        canvas.drawPath(leftPec, fill);
        canvas.drawPath(rightPec, fill);
        canvas.drawPath(leftPec, stroke);
        canvas.drawPath(rightPec, stroke);
        break;

      case BodyMuscleId.back:
        p.moveTo(w * 0.16, h * 0.24);
        p.lineTo(w * 0.84, h * 0.24);
        p.lineTo(w * 0.66, h * 0.80);
        p.lineTo(w * 0.34, h * 0.80);
        p.close();
        canvas.drawPath(p, fill);
        canvas.drawPath(p, stroke);
        canvas.drawLine(Offset(w * 0.5, h * 0.24), Offset(w * 0.5, h * 0.80), stroke);
        break;

      case BodyMuscleId.arms:
        p.moveTo(w * 0.24, h * 0.74);
        p.quadraticBezierTo(w * 0.34, h * 0.40, w * 0.56, h * 0.44);
        p.quadraticBezierTo(w * 0.68, h * 0.46, w * 0.74, h * 0.22);
        p.lineTo(w * 0.84, h * 0.28);
        p.quadraticBezierTo(w * 0.80, h * 0.76, w * 0.50, h * 0.78);
        p.close();
        canvas.drawPath(p, fill);
        canvas.drawPath(p, stroke);
        break;

      case BodyMuscleId.abs:
        final r = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.26, h * 0.18, w * 0.48, h * 0.64),
          const Radius.circular(4),
        );
        canvas.drawRRect(r, fill);
        canvas.drawRRect(r, stroke);
        canvas.drawLine(Offset(w * 0.5, h * 0.18), Offset(w * 0.5, h * 0.82), stroke);
        canvas.drawLine(Offset(w * 0.26, h * 0.40), Offset(w * 0.74, h * 0.40), stroke);
        canvas.drawLine(Offset(w * 0.26, h * 0.61), Offset(w * 0.74, h * 0.61), stroke);
        break;

      case BodyMuscleId.glutes:
        canvas.drawOval(
          Rect.fromCenter(
              center: Offset(w * 0.36, h * 0.52), width: w * 0.34, height: h * 0.48),
          fill,
        );
        canvas.drawOval(
          Rect.fromCenter(
              center: Offset(w * 0.64, h * 0.52), width: w * 0.34, height: h * 0.48),
          fill,
        );
        canvas.drawOval(
          Rect.fromCenter(
              center: Offset(w * 0.36, h * 0.52), width: w * 0.34, height: h * 0.48),
          stroke,
        );
        canvas.drawOval(
          Rect.fromCenter(
              center: Offset(w * 0.64, h * 0.52), width: w * 0.34, height: h * 0.48),
          stroke,
        );
        break;

      case BodyMuscleId.thighs:
        final lThigh = Path()
          ..moveTo(w * 0.22, h * 0.18)
          ..quadraticBezierTo(w * 0.16, h * 0.52, w * 0.28, h * 0.82)
          ..lineTo(w * 0.44, h * 0.82)
          ..lineTo(w * 0.46, h * 0.18)
          ..close();
        final rThigh = Path()
          ..moveTo(w * 0.78, h * 0.18)
          ..quadraticBezierTo(w * 0.84, h * 0.52, w * 0.72, h * 0.82)
          ..lineTo(w * 0.56, h * 0.82)
          ..lineTo(w * 0.54, h * 0.18)
          ..close();
        canvas.drawPath(lThigh, fill);
        canvas.drawPath(rThigh, fill);
        canvas.drawPath(lThigh, stroke);
        canvas.drawPath(rThigh, stroke);
        break;

      case BodyMuscleId.calves:
        final lCalf = Path()
          ..moveTo(w * 0.32, h * 0.16)
          ..quadraticBezierTo(w * 0.18, h * 0.44, w * 0.30, h * 0.64)
          ..lineTo(w * 0.33, h * 0.85)
          ..lineTo(w * 0.43, h * 0.85)
          ..quadraticBezierTo(w * 0.48, h * 0.45, w * 0.42, h * 0.16)
          ..close();
        final rCalf = Path()
          ..moveTo(w * 0.68, h * 0.16)
          ..quadraticBezierTo(w * 0.82, h * 0.44, w * 0.70, h * 0.64)
          ..lineTo(w * 0.67, h * 0.85)
          ..lineTo(w * 0.57, h * 0.85)
          ..quadraticBezierTo(w * 0.52, h * 0.45, w * 0.58, h * 0.16)
          ..close();
        canvas.drawPath(lCalf, fill);
        canvas.drawPath(rCalf, fill);
        canvas.drawPath(lCalf, stroke);
        canvas.drawPath(rCalf, stroke);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _MuscleVectorIconPainter oldDelegate) {
    return oldDelegate.muscleId != muscleId || oldDelegate.color != color;
  }
}

class _LoadedHumanMesh {
  final int vertexCount;
  final int triCount;
  final int edgeCount;
  final Float32List vx;
  final Float32List vy;
  final Float32List vz;
  final Float32List nx;
  final Float32List ny;
  final Float32List nz;
  final Uint8List vRegion;
  final Float32List vCavity;
  final Uint16List triIndices;
  final Uint8List triRegions;
  final Uint16List quadEdges;

  final Float32List screenXY;
  final Float32List camZ;
  final Float32List camX;
  final Int32List vertexColors;
  final Int32List triNext;
  final Int32List bucketHeads = Int32List(512);

  _LoadedHumanMesh({
    required this.vertexCount,
    required this.triCount,
    required this.edgeCount,
    required this.vx,
    required this.vy,
    required this.vz,
    required this.nx,
    required this.ny,
    required this.nz,
    required this.vRegion,
    required this.vCavity,
    required this.triIndices,
    required this.triRegions,
    required this.quadEdges,
  })  : screenXY = Float32List(vertexCount * 2),
        camZ = Float32List(vertexCount),
        camX = Float32List(vertexCount),
        vertexColors = Int32List(vertexCount),
        triNext = Int32List(triCount);

  static Future<_LoadedHumanMesh> loadFromAsset(String assetPath) async {
    final byteData = await rootBundle.load(assetPath);
    final bd = ByteData.sublistView(byteData);

    final nv = bd.getUint32(4, Endian.little);
    final nt = bd.getUint32(8, Endian.little);
    final ne = bd.getUint32(12, Endian.little);

    final vx = Float32List(nv);
    final vy = Float32List(nv);
    final vz = Float32List(nv);
    final nx = Float32List(nv);
    final ny = Float32List(nv);
    final nz = Float32List(nv);
    final vRegion = Uint8List(nv);
    final vCavity = Float32List(nv);

    int offset = 16;
    const invPos = 1.0 / 24000.0;
    const invNorm = 1.0 / 127.0;

    for (int i = 0; i < nv; i++) {
      vx[i] = bd.getInt16(offset, Endian.little) * invPos;
      vy[i] = bd.getInt16(offset + 2, Endian.little) * invPos;
      vz[i] = bd.getInt16(offset + 4, Endian.little) * invPos;
      nx[i] = bd.getInt8(offset + 6) * invNorm;
      ny[i] = bd.getInt8(offset + 7) * invNorm;
      nz[i] = bd.getInt8(offset + 8) * invNorm;
      vRegion[i] = bd.getUint8(offset + 9);
      vCavity[i] = (bd.getUint8(offset + 10) / 135.0).clamp(0.42, 1.35);
      offset += 12;
    }

    final triIndices = Uint16List(nt * 3);
    final triRegions = Uint8List(nt);
    for (int t = 0; t < nt; t++) {
      triIndices[t * 3] = bd.getUint16(offset, Endian.little);
      triIndices[t * 3 + 1] = bd.getUint16(offset + 2, Endian.little);
      triIndices[t * 3 + 2] = bd.getUint16(offset + 4, Endian.little);
      triRegions[t] = bd.getUint16(offset + 6, Endian.little);
      offset += 8;
    }

    final quadEdges = Uint16List(ne * 2);
    for (int e = 0; e < ne; e++) {
      quadEdges[e * 2] = bd.getUint16(offset, Endian.little);
      quadEdges[e * 2 + 1] = bd.getUint16(offset + 2, Endian.little);
      offset += 4;
    }

    return _LoadedHumanMesh(
      vertexCount: nv,
      triCount: nt,
      edgeCount: ne,
      vx: vx,
      vy: vy,
      vz: vz,
      nx: nx,
      ny: ny,
      nz: nz,
      vRegion: vRegion,
      vCavity: vCavity,
      triIndices: triIndices,
      triRegions: triRegions,
      quadEdges: quadEdges,
    );
  }
}

class _ScreenHitGrid {
  static const int cols = 48;
  static const int rows = 64;
  final double width;
  final double height;
  final Uint8List cells = Uint8List(cols * rows);

  _ScreenHitGrid(this.width, this.height);

  void record(double x, double y, int regionId) {
    if (regionId < 2 || regionId > 9) return;
    final c = ((x / width) * cols).floor();
    final r = ((y / height) * rows).floor();
    if (c >= 0 && c < cols && r >= 0 && r < rows) {
      cells[r * cols + c] = regionId;
    }
  }

  BodyMuscleId? lookup(Offset pos) {
    final c0 = ((pos.dx / width) * cols).floor();
    final r0 = ((pos.dy / height) * rows).floor();
    for (int dr = 0; dr <= 1; dr++) {
      for (int dc = -dr; dc <= dr; dc++) {
        for (int s in const [-1, 1]) {
          final r = r0 + dr * s;
          final c = c0 + dc;
          if (c >= 0 && c < cols && r >= 0 && r < rows) {
            final reg = cells[r * cols + c];
            final m = BodyMuscleMeshRegion.fromMeshRegion(reg);
            if (m != null) return m;
          }
        }
      }
    }
    return null;
  }
}

class _RealisticHuman3DPainter extends CustomPainter {
  final _LoadedHumanMesh mesh;
  final double yaw;
  final double focusY;
  final double zoom;
  final Map<BodyMuscleId, MuscleGroupEvaluation> muscles;
  final BodyMuscleId? selectedMuscleId;
  final bool showHologramWire;
  final ValueChanged<_ScreenHitGrid> onHitGridUpdated;

  _RealisticHuman3DPainter({
    required this.mesh,
    required this.yaw,
    required this.focusY,
    required this.zoom,
    required this.muscles,
    required this.selectedMuscleId,
    required this.showHologramWire,
    required this.onHitGridUpdated,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final baseScale = math.min((w - 110) * 0.88, h * 0.415);
    final scale = baseScale * zoom;
    // Dịch chuyển tâm dọc để camera focus mượt vào đúng vùng cơ đang được chọn
    final cy = h * 0.46 + focusY * scale * 0.72;

    _drawHudGrid(canvas, size, cx, h * 0.46);

    final pedestalY = cy + scale * 0.99;
    if (pedestalY < h * 1.25) {
      _drawHoloPedestal(canvas, cx, pedestalY, scale);
    }

    // CHỈ ICON NÀO ĐƯỢC CHỌN THÌ VÙNG CƠ ĐÓ MỚI HIỆN MÀU ĐẶC TRƯNG, CÒN LẠI GIỮ TÔNG DA 3D XANH ĐEN SANG TRỌNG!
    final regionR = Float32List(10);
    final regionG = Float32List(10);
    final regionB = Float32List(10);
    final regionIsSelected = List<bool>.filled(10, false);

    // Tông da điêu khắc ánh kim xanh đen chuẩn như ảnh mẫu cho mọi vùng không được chọn
    for (int r = 0; r < 10; r++) {
      regionR[r] = 24.0;
      regionG[r] = 48.0;
      regionB[r] = 80.0;
    }

    // Region 1: Quần thể thao Compression Shorts tối mờ
    regionR[1] = 13.0;
    regionG[1] = 20.0;
    regionB[1] = 34.0;

    if (selectedMuscleId != null) {
      final selId = selectedMuscleId!;
      final rId = selId.meshRegionId;
      final eval = muscles[selId];
      if (eval != null) {
        final sig = eval.signatureColor;
        regionIsSelected[rId] = true;
        // Làm nổi bật rực rỡ màu riêng của duy nhất nhóm cơ đang được chọn!
        regionR[rId] = sig.red.toDouble();
        regionG[rId] = sig.green.toDouble();
        regionB[rId] = sig.blue.toDouble();
      }
    }

    final cosY = math.cos(yaw);
    final sinY = math.sin(yaw);
    const pitch = 0.055;
    final cosP = math.cos(pitch);
    final sinP = math.sin(pitch);
    const camDist = 3.75;

    final nv = mesh.vertexCount;
    final vx = mesh.vx, vy = mesh.vy, vz = mesh.vz;
    final nx = mesh.nx, ny = mesh.ny, nz = mesh.nz;
    final vReg = mesh.vRegion;
    final vCav = mesh.vCavity;
    final sXY = mesh.screenXY;
    final cZ = mesh.camZ;
    final cX = mesh.camX;
    final vCols = mesh.vertexColors;

    // Khi đang có vùng cơ được chọn, dìm nhẹ độ sáng các vùng cơ khác xuống 78% để vùng cơ được chọn thực sự Focus nổi bật
    final hasSelection = selectedMuscleId != null;

    for (int i = 0; i < nv; i++) {
      final px = vx[i], py = vy[i], pz = vz[i];
      final rx = px * cosY + pz * sinY;
      final rz1 = -px * sinY + pz * cosY;
      final ry = py * cosP - rz1 * sinP;
      final rz = py * sinP + rz1 * cosP;

      cX[i] = rx;
      cZ[i] = rz;

      final persp = camDist / (camDist - rz);
      sXY[i * 2] = cx + rx * scale * persp;
      sXY[i * 2 + 1] = cy - ry * scale * persp;

      final rnx = nx[i] * cosY + nz[i] * sinY;
      final rnz1 = -nx[i] * sinY + nz[i] * cosY;
      final rny = ny[i] * cosP - rnz1 * sinP;
      final rnz = ny[i] * sinP + rnz1 * cosP;

      final key = (rnx * -0.46 + rny * 0.55 + rnz * 0.69).clamp(0.0, 1.0);
      final fill = (rnx * 0.55 + rny * 0.15 + rnz * 0.45).clamp(0.0, 1.0) * 0.25;
      final rim = math.pow((1.0 - rnz.abs()).clamp(0.0, 1.0), 2.3).toDouble();
      final spec =
          math.pow((rnx * -0.22 + rny * 0.36 + rnz * 0.90).clamp(0.0, 1.0), 20.0)
              .toDouble();

      final reg = vReg[i];
      final isSel = regionIsSelected[reg];
      final cav = vCav[i];

      final focusDim = (hasSelection && !isSel) ? 0.82 : 1.0;
      final lightMul = ((0.24 + key * 0.74 + fill) * cav * focusDim).clamp(0.08, 1.35);
      final rimBoost = rim * (isSel ? 0.65 : 0.34 * focusDim);
      final specBoost = spec * (reg == 1 ? 0.06 : (isSel ? 0.40 : 0.26 * focusDim));

      final r = (regionR[reg] * lightMul +
              (isSel ? 255 : 40) * rimBoost +
              255 * specBoost)
          .round()
          .clamp(0, 255);
      final g = (regionG[reg] * lightMul +
              (isSel ? 255 : 195) * rimBoost +
              255 * specBoost)
          .round()
          .clamp(0, 255);
      final b = (regionB[reg] * lightMul + 255 * rimBoost + 255 * specBoost)
          .round()
          .clamp(0, 255);

      vCols[i] = (0xFF << 24) | (r << 16) | (g << 8) | b;
    }

    final heads = mesh.bucketHeads;
    heads.fillRange(0, 512, -1);
    final nextArr = mesh.triNext;
    final triIdx = mesh.triIndices;
    final triRegs = mesh.triRegions;
    final nt = mesh.triCount;

    int visibleTris = 0;
    const zMin = -0.65;
    const zScale = 511.0 / 1.30;

    for (int t = 0; t < nt; t++) {
      final base = t * 3;
      final i0 = triIdx[base];
      final i1 = triIdx[base + 1];
      final i2 = triIdx[base + 2];

      final x0 = sXY[i0 * 2], y0 = sXY[i0 * 2 + 1];
      final x1 = sXY[i1 * 2], y1 = sXY[i1 * 2 + 1];
      final x2 = sXY[i2 * 2], y2 = sXY[i2 * 2 + 1];

      final cross = (x1 - x0) * (y2 - y0) - (y1 - y0) * (x2 - x0);
      if (cross >= 0.0) continue;

      final zAvg = (cZ[i0] + cZ[i1] + cZ[i2]) * 0.3333333;
      final bucket = ((zAvg - zMin) * zScale).toInt().clamp(0, 511);

      nextArr[t] = heads[bucket];
      heads[bucket] = t;
      visibleTris++;
    }

    final sortedIndices = Uint16List(visibleTris * 3);
    final hitGrid = _ScreenHitGrid(w, h);
    int outCursor = 0;

    for (int b = 0; b < 512; b++) {
      int t = heads[b];
      while (t != -1) {
        final base = t * 3;
        final i0 = triIdx[base];
        final i1 = triIdx[base + 1];
        final i2 = triIdx[base + 2];

        sortedIndices[outCursor++] = i0;
        sortedIndices[outCursor++] = i1;
        sortedIndices[outCursor++] = i2;

        final reg = triRegs[t];
        if (reg >= 2) {
          final mx = (sXY[i0 * 2] + sXY[i1 * 2] + sXY[i2 * 2]) * 0.3333333;
          final my =
              (sXY[i0 * 2 + 1] + sXY[i1 * 2 + 1] + sXY[i2 * 2 + 1]) * 0.3333333;
          hitGrid.record(mx, my, reg);
        }

        t = nextArr[t];
      }
    }

    if (visibleTris > 0) {
      final vertices = ui.Vertices.raw(
        ui.VertexMode.triangles,
        sXY,
        colors: vCols,
        indices: sortedIndices,
      );
      canvas.drawVertices(vertices, BlendMode.dst, Paint());
      vertices.dispose();
    }

    if (showHologramWire) {
      final edges = mesh.quadEdges;
      final ne = mesh.edgeCount;
      final wireBuf = Float32List(ne * 4);
      final selBuf = Float32List(ne * 4);
      int wireLen = 0;
      int selLen = 0;
      final selRegId = selectedMuscleId?.meshRegionId ?? -1;

      for (int e = 0; e < ne; e++) {
        final a = edges[e * 2];
        final b = edges[e * 2 + 1];
        if (cZ[a] < -0.04 && cZ[b] < -0.04) continue;

        final isSelEdge = selRegId >= 2 && (vReg[a] == selRegId || vReg[b] == selRegId);
        if (isSelEdge) {
          selBuf[selLen++] = sXY[a * 2];
          selBuf[selLen++] = sXY[a * 2 + 1];
          selBuf[selLen++] = sXY[b * 2];
          selBuf[selLen++] = sXY[b * 2 + 1];
        } else if (cX[a] > -0.005 && cX[b] > -0.005) {
          wireBuf[wireLen++] = sXY[a * 2];
          wireBuf[wireLen++] = sXY[a * 2 + 1];
          wireBuf[wireLen++] = sXY[b * 2];
          wireBuf[wireLen++] = sXY[b * 2 + 1];
        }
      }

      if (wireLen > 0) {
        final wirePaint = Paint()
          ..color = const Color(0xFF38BDF8).withOpacity(0.20)
          ..strokeWidth = 0.52;
        canvas.drawRawPoints(
          ui.PointMode.lines,
          Float32List.sublistView(wireBuf, 0, wireLen),
          wirePaint,
        );
      }

      if (selLen > 0 && selectedMuscleId != null) {
        final selColor = muscles[selectedMuscleId!]?.signatureColor ?? Colors.white;
        final selWirePaint = Paint()
          ..color = Color.lerp(selColor, Colors.white, 0.5)!.withOpacity(0.55)
          ..strokeWidth = 0.78;
        canvas.drawRawPoints(
          ui.PointMode.lines,
          Float32List.sublistView(selBuf, 0, selLen),
          selWirePaint,
        );
      }

      final laserPaint = Paint()
        ..strokeWidth = 1.1
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            const Color(0xFF00E5FF).withOpacity(0.75),
            const Color(0xFF38BDF8).withOpacity(0.35),
            Colors.transparent,
          ],
          stops: const [0.0, 0.65, 1.0],
        ).createShader(Rect.fromLTWH(cx - 2, cy - scale, 4, scale * 2.0));
      canvas.drawLine(
        Offset(cx, math.min(pedestalY, h)),
        Offset(cx, cy - scale * 0.98),
        laserPaint,
      );
    }

    onHitGridUpdated(hitGrid);
  }

  void _drawHudGrid(Canvas canvas, Size size, double cx, double cy) {
    final gridPaint = Paint()
      ..color = const Color(0xFF38BDF8).withOpacity(0.035)
      ..strokeWidth = 0.75;
    const step = 34.0;
    for (double x = (cx % step); x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = (cy % step); y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _RealisticHuman3DPainter oldDelegate) {
    return oldDelegate.yaw != yaw ||
        oldDelegate.focusY != focusY ||
        oldDelegate.zoom != zoom ||
        oldDelegate.selectedMuscleId != selectedMuscleId ||
        oldDelegate.showHologramWire != showHologramWire ||
        oldDelegate.muscles != muscles;
  }
}

class _InBodyHolo3DPainter extends CustomPainter {
  final _LoadedHumanMesh mesh;
  final double yaw;
  final bool showHologramWire;
  final bool showPedestal;

  const _InBodyHolo3DPainter({
    required this.mesh,
    required this.yaw,
    required this.showHologramWire,
    required this.showPedestal,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final scale = math.min((w - 110).clamp(110.0, 260.0) * 0.62, h * 0.415);
    final cy = h * 0.46;

    // Soft radial cyan/blue ambient aura behind torso
    final auraRadius = scale * 0.95;
    canvas.drawCircle(
      Offset(cx, cy - scale * 0.05),
      auraRadius,
      Paint()
        ..shader = const RadialGradient(
          colors: [
            Color(0x4200E5FF),
            Color(0x1E2563EB),
            Color(0x0009121C),
          ],
          stops: [0.0, 0.54, 1.0],
        ).createShader(Rect.fromCircle(
          center: Offset(cx, cy - scale * 0.05),
          radius: auraRadius,
        )),
    );

    final pedestalY = cy + scale * 0.99;
    if (showPedestal && pedestalY < h * 1.25) {
      _drawHoloPedestal(canvas, cx, pedestalY, scale);
    }

    final cosY = math.cos(yaw);
    final sinY = math.sin(yaw);
    const pitch = 0.055;
    final cosP = math.cos(pitch);
    final sinP = math.sin(pitch);
    const camDist = 3.75;

    final nv = mesh.vertexCount;
    final vx = mesh.vx, vy = mesh.vy, vz = mesh.vz;
    final nx = mesh.nx, ny = mesh.ny, nz = mesh.nz;
    final vReg = mesh.vRegion;
    final vCav = mesh.vCavity;
    final sXY = mesh.screenXY;
    final cZ = mesh.camZ;
    final cX = mesh.camX;
    final vCols = mesh.vertexColors;

    for (int i = 0; i < nv; i++) {
      final px = vx[i], py = vy[i], pz = vz[i];
      final rx = px * cosY + pz * sinY;
      final rz1 = -px * sinY + pz * cosY;
      final ry = py * cosP - rz1 * sinP;
      final rz = py * sinP + rz1 * cosP;

      cX[i] = rx;
      cZ[i] = rz;

      final persp = camDist / (camDist - rz);
      sXY[i * 2] = cx + rx * scale * persp;
      sXY[i * 2 + 1] = cy - ry * scale * persp;

      final rnx = nx[i] * cosY + nz[i] * sinY;
      final rnz1 = -nx[i] * sinY + nz[i] * cosY;
      final rny = ny[i] * cosP - rnz1 * sinP;
      final rnz = ny[i] * sinP + rnz1 * cosP;

      final key = (rnx * -0.46 + rny * 0.55 + rnz * 0.69).clamp(0.0, 1.0);
      final fill = (rnx * 0.55 + rny * 0.15 + rnz * 0.45).clamp(0.0, 1.0) * 0.28;
      final rim = math.pow((1.0 - rnz.abs()).clamp(0.0, 1.0), 2.1).toDouble();
      final spec =
          math.pow((rnx * -0.22 + rny * 0.36 + rnz * 0.90).clamp(0.0, 1.0), 18.0)
              .toDouble();

      final reg = vReg[i];
      final cav = vCav[i];
      final double baseR = reg == 1 ? 12.0 : 26.0;
      final double baseG = reg == 1 ? 22.0 : 72.0;
      final double baseB = reg == 1 ? 38.0 : 128.0;

      final lightMul = ((0.28 + key * 0.72 + fill) * cav).clamp(0.10, 1.32);
      final rimBoost = rim * 0.52;
      final specBoost = spec * (reg == 1 ? 0.08 : 0.32);

      final r = (baseR * lightMul + 24 * rimBoost + 225 * specBoost)
          .round()
          .clamp(0, 255);
      final g = (baseG * lightMul + 220 * rimBoost + 245 * specBoost)
          .round()
          .clamp(0, 255);
      final b = (baseB * lightMul + 255 * rimBoost + 255 * specBoost)
          .round()
          .clamp(0, 255);

      vCols[i] = (0xFF << 24) | (r << 16) | (g << 8) | b;
    }

    final heads = mesh.bucketHeads;
    heads.fillRange(0, 512, -1);
    final nextArr = mesh.triNext;
    final triIdx = mesh.triIndices;
    final nt = mesh.triCount;

    int visibleTris = 0;
    const zMin = -0.65;
    const zScale = 511.0 / 1.30;

    for (int t = 0; t < nt; t++) {
      final base = t * 3;
      final i0 = triIdx[base];
      final i1 = triIdx[base + 1];
      final i2 = triIdx[base + 2];

      final x0 = sXY[i0 * 2], y0 = sXY[i0 * 2 + 1];
      final x1 = sXY[i1 * 2], y1 = sXY[i1 * 2 + 1];
      final x2 = sXY[i2 * 2], y2 = sXY[i2 * 2 + 1];

      final cross = (x1 - x0) * (y2 - y0) - (y1 - y0) * (x2 - x0);
      if (cross >= 0.0) continue;

      final zAvg = (cZ[i0] + cZ[i1] + cZ[i2]) * 0.3333333;
      final bucket = ((zAvg - zMin) * zScale).toInt().clamp(0, 511);

      nextArr[t] = heads[bucket];
      heads[bucket] = t;
      visibleTris++;
    }

    final sortedIndices = Uint16List(visibleTris * 3);
    int outCursor = 0;

    for (int b = 0; b < 512; b++) {
      int t = heads[b];
      while (t != -1) {
        final base = t * 3;
        sortedIndices[outCursor++] = triIdx[base];
        sortedIndices[outCursor++] = triIdx[base + 1];
        sortedIndices[outCursor++] = triIdx[base + 2];
        t = nextArr[t];
      }
    }

    if (visibleTris > 0) {
      final vertices = ui.Vertices.raw(
        ui.VertexMode.triangles,
        sXY,
        colors: vCols,
        indices: sortedIndices,
      );
      canvas.drawVertices(vertices, BlendMode.dst, Paint());
      vertices.dispose();
    }

    if (showHologramWire) {
      final edges = mesh.quadEdges;
      final ne = mesh.edgeCount;
      final wireBuf = Float32List(ne * 4);
      int wireLen = 0;

      for (int e = 0; e < ne; e++) {
        final a = edges[e * 2];
        final b = edges[e * 2 + 1];
        if (cZ[a] < -0.04 && cZ[b] < -0.04) continue;
        if (cX[a] > -0.005 && cX[b] > -0.005) {
          wireBuf[wireLen++] = sXY[a * 2];
          wireBuf[wireLen++] = sXY[a * 2 + 1];
          wireBuf[wireLen++] = sXY[b * 2];
          wireBuf[wireLen++] = sXY[b * 2 + 1];
        }
      }

      if (wireLen > 0) {
        canvas.drawRawPoints(
          ui.PointMode.lines,
          Float32List.sublistView(wireBuf, 0, wireLen),
          Paint()
            ..color = const Color(0xFF38BDF8).withOpacity(0.18)
            ..strokeWidth = 0.50,
        );
      }

      final laserPaint = Paint()
        ..strokeWidth = 1.0
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            const Color(0xFF00E5FF).withOpacity(0.70),
            const Color(0xFF38BDF8).withOpacity(0.30),
            Colors.transparent,
          ],
          stops: const [0.0, 0.65, 1.0],
        ).createShader(Rect.fromLTWH(cx - 2, cy - scale, 4, scale * 2.0));
      canvas.drawLine(
        Offset(cx, math.min(pedestalY, h)),
        Offset(cx, cy - scale * 0.98),
        laserPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _InBodyHolo3DPainter oldDelegate) =>
      oldDelegate.yaw != yaw ||
      oldDelegate.showHologramWire != showHologramWire ||
      oldDelegate.showPedestal != showPedestal ||
      oldDelegate.mesh != mesh;
}

void _drawHoloPedestal(Canvas canvas, double cx, double topY, double scale) {
  final wBase = scale * 1.12;

  final upGlow = Paint()
    ..shader = RadialGradient(
      center: const Alignment(0, 0.35),
      radius: 0.68,
      colors: [
        const Color(0xFF00E5FF).withOpacity(0.36),
        const Color(0xFF0284C7).withOpacity(0.10),
        Colors.transparent,
      ],
    ).createShader(Rect.fromCenter(
      center: Offset(cx, topY - scale * 0.06),
      width: wBase * 1.32,
      height: scale * 0.48,
    ));
  canvas.drawOval(
    Rect.fromCenter(
      center: Offset(cx, topY - scale * 0.03),
      width: wBase * 1.28,
      height: scale * 0.38,
    ),
    upGlow,
  );

  _drawHoloCylinderTier(
    canvas,
    cx: cx,
    yTop: topY + scale * 0.10,
    width: wBase * 1.04,
    ovalHeight: scale * 0.13,
    thickness: scale * 0.068,
    rimColor: const Color(0xFF38BDF8).withOpacity(0.35),
  );
  _drawHoloCylinderTier(
    canvas,
    cx: cx,
    yTop: topY + scale * 0.048,
    width: wBase * 0.86,
    ovalHeight: scale * 0.105,
    thickness: scale * 0.054,
    rimColor: const Color(0xFF00E5FF).withOpacity(0.58),
  );
  _drawHoloCylinderTier(
    canvas,
    cx: cx,
    yTop: topY,
    width: wBase * 0.70,
    ovalHeight: scale * 0.086,
    thickness: scale * 0.042,
    rimColor: const Color(0xFF00E5FF),
  );

  final innerRing = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8
    ..color = const Color(0xFF7DD3FC).withOpacity(0.9);
  canvas.drawOval(
    Rect.fromCenter(
      center: Offset(cx, topY),
      width: wBase * 0.40,
      height: scale * 0.046,
    ),
    innerRing,
  );
}

void _drawHoloCylinderTier(
  Canvas canvas, {
  required double cx,
  required double yTop,
  required double width,
  required double ovalHeight,
  required double thickness,
  required Color rimColor,
}) {
  final topRect = Rect.fromCenter(
    center: Offset(cx, yTop),
    width: width,
    height: ovalHeight,
  );
  final botRect = Rect.fromCenter(
    center: Offset(cx, yTop + thickness),
    width: width,
    height: ovalHeight,
  );

  final bodyPath = Path()
    ..moveTo(topRect.left, yTop)
    ..lineTo(botRect.left, yTop + thickness)
    ..arcTo(botRect, math.pi, -math.pi, false)
    ..lineTo(topRect.right, yTop)
    ..close();

  final sidePaint = Paint()
    ..shader = const LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [
        Color(0xFF070D18),
        Color(0xFF1E293B),
        Color(0xFF0F172A),
        Color(0xFF050911),
      ],
    ).createShader(Rect.fromLTWH(topRect.left, yTop, width, thickness + ovalHeight));
  canvas.drawPath(bodyPath, sidePaint);

  final topPaint = Paint()
    ..shader = const RadialGradient(
      colors: [
        Color(0xFF163758),
        Color(0xFF0A1424),
      ],
    ).createShader(topRect);
  canvas.drawOval(topRect, topPaint);

  final neonStroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4
    ..color = rimColor;
  canvas.drawOval(topRect, neonStroke);
}
