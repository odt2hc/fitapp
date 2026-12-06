import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/workout_session_helper.dart';
import '../models/client.dart';
import '../models/shared_profile.dart';
import '../models/workout_session.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../widgets/active_workout_spotlight_card.dart';
import '../widgets/share_profile_modal.dart';
import 'weekly_routine_screen.dart';
import 'biometrics_dashboard_screen.dart';
import 'meal_plan_screen.dart';
import 'progress_analytics_screen.dart';
import 'active_workout_screen.dart';

class ClientHubScreen extends StatefulWidget {
  final Client client;
  final int initialTabIndex;
  final int? initialWeek;
  final bool readOnly;
  final SharedProfileBundle? sharedProfile;
  final VoidCallback? onExitReadOnlyView;

  const ClientHubScreen({
    super.key,
    required this.client,
    this.initialTabIndex = 0,
    this.initialWeek,
    this.readOnly = false,
    this.sharedProfile,
    this.onExitReadOnlyView,
  });

  @override
  State<ClientHubScreen> createState() => _ClientHubScreenState();
}

class _ClientHubScreenState extends State<ClientHubScreen> {
  late int _currentIndex;
  late final Set<int> _loadedTabs;
  Stream<List<Client>>? _clientsStream;
  StreamSubscription<String>? _sessionsSub;
  StreamSubscription<String>? _biometricsSub;
  String? _ptId;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTabIndex;
    _loadedTabs = {widget.initialTabIndex};

    if (!widget.readOnly) {
      final firestore = Provider.of<FirestoreService>(context, listen: false);
      _sessionsSub = firestore.sessionsChangeStream.listen((_) {
        if (mounted) setState(() {});
      });
      _biometricsSub = firestore.biometricsChangeStream.listen((id) {
        if (id == widget.client.id && mounted) setState(() {});
      });

      // Tự động Prefetch ngầm toàn bộ dữ liệu & pre-warm các tab để chuyển tab tức thì 0ms
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        firestore.prefetchClientData(widget.client.id).then((_) {
          if (mounted) {
            setState(() {
              _loadedTabs.addAll([0, 1, 2, 3]);
            });
          }
        });
      });
    } else {
      _loadedTabs.addAll([0, 1, 2, 3]);
    }
  }

  @override
  void dispose() {
    _sessionsSub?.cancel();
    _biometricsSub?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(ClientHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.readOnly) {
      _loadedTabs.addAll([0, 1, 2, 3]);
      return;
    }
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    if (oldWidget.client.ptId != widget.client.ptId) {
      _ptId = widget.client.ptId;
      _clientsStream = firestore.getClientsStream(_ptId!);
    }
    if (oldWidget.client.id != widget.client.id) {
      _currentIndex = widget.initialTabIndex;
      _loadedTabs
        ..clear()
        ..add(widget.initialTabIndex);
      firestore.prefetchClientData(widget.client.id).then((_) {
        if (mounted) {
          setState(() {
            _loadedTabs.addAll([0, 1, 2, 3]);
          });
        }
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.readOnly && (_clientsStream == null || _ptId != widget.client.ptId)) {
      _ptId = widget.client.ptId;
      final firestore = Provider.of<FirestoreService>(context, listen: false);
      _clientsStream = firestore.getClientsStream(_ptId!);
    }
  }

  Widget _buildTab(int index, Client client) {
    final shared = widget.sharedProfile;
    switch (index) {
      case 0:
        return WeeklyRoutineScreen(
          client: client,
          initialWeek: widget.initialWeek,
          readOnly: widget.readOnly,
          overrideSessions: shared?.sessions,
          onShareProfile: widget.readOnly
              ? null
              : () {
                  final auth = Provider.of<AuthService>(context, listen: false);
                  final ownerName = auth.currentUser?.displayName?.isNotEmpty == true
                      ? auth.currentUser!.displayName!
                      : (auth.currentPtProfile?.fullName ?? 'Huấn luyện viên PT');
                  ShareProfileModal.show(
                    context,
                    client: client,
                    ownerPtId: auth.activePtId,
                    ownerName: ownerName,
                  );
                },
        );
      case 1:
        return BiometricsDashboardScreen(
          client: client,
          readOnly: widget.readOnly,
          overrideBiometrics: shared?.biometrics,
          overrideSessions: shared?.sessions,
        );
      case 2:
        return MealPlanScreen(
          client: client,
          readOnly: widget.readOnly,
          overrideMealPlan: shared?.mealPlan,
          overrideLatestBiometrics: (shared != null && shared.biometrics.isNotEmpty)
              ? shared.biometrics.first
              : null,
        );
      case 3:
        return ProgressAnalyticsScreen(
          client: client,
          readOnly: widget.readOnly,
          overrideSessions: shared?.sessions,
          overrideBiometrics: shared?.biometrics,
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildReadOnlyBanner(BuildContext context) {
    final ownerName = widget.sharedProfile?.ownerName ?? 'PT FitApp';
    return Container(
      width: double.infinity,
      color: const Color(0xFF0E2233),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            const Icon(Icons.lock_outline_rounded, color: AppColors.accentSecondary, size: 15),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                'CHẾ ĐỘ CHỈ XEM • Chia sẻ bởi $ownerName • Không thể chỉnh sửa',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.accentSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (widget.onExitReadOnlyView != null) ...[
              const SizedBox(width: 6),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: Colors.black,
                  backgroundColor: AppColors.accentPrimary,
                  minimumSize: const Size(0, 26),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: widget.onExitReadOnlyView,
                child: const Text(
                  'Mở FitApp',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.readOnly) {
      return Scaffold(
        body: Column(
          children: [
            _buildReadOnlyBanner(context),
            Expanded(
              child: IndexedStack(
                index: _currentIndex,
                children: List.generate(4, (i) {
                  return _loadedTabs.contains(i)
                      ? _buildTab(i, widget.client)
                      : const SizedBox.shrink();
                }),
              ),
            ),
          ],
        ),
        bottomNavigationBar: _buildBottomNavBar(),
      );
    }

    final firestore = Provider.of<FirestoreService>(context);
    final activeSession = firestore.getActiveSession(widget.client.id);

    return StreamBuilder<List<Client>>(
      stream: _clientsStream,
      builder: (context, snapshot) {
        final clients = snapshot.data ?? [];
        final currentClient = clients.firstWhere(
          (c) => c.id == widget.client.id,
          orElse: () => widget.client,
        );

        return Scaffold(
          body: IndexedStack(
            index: _currentIndex,
            children: List.generate(4, (i) {
              return _loadedTabs.contains(i)
                  ? _buildTab(i, currentClient)
                  : const SizedBox.shrink();
            }),
          ),
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (activeSession != null && _currentIndex != 0)
                _buildActiveFloatingStrip(context, currentClient, activeSession),
              _buildBottomNavBar(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBottomNavBar() {
    return Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF14171F),
                  border: Border(
                    top: BorderSide(color: Colors.white.withOpacity(0.08), width: 1.0),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.45),
                      blurRadius: 16,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Row(
                      children: [
                        _buildModernNavItem(
                          index: 0,
                          icon: Icons.calendar_month_outlined,
                          activeIcon: Icons.calendar_month_rounded,
                          label: 'Giáo án',
                        ),
                        _buildModernNavItem(
                          index: 1,
                          icon: Icons.insights_outlined,
                          activeIcon: Icons.insights_rounded,
                          label: 'InBody',
                        ),
                        _buildModernNavItem(
                          index: 2,
                          icon: Icons.restaurant_outlined,
                          activeIcon: Icons.restaurant_rounded,
                          label: 'Dinh dưỡng',
                        ),
                        _buildModernNavItem(
                          index: 3,
                          icon: Icons.bar_chart_rounded,
                          activeIcon: Icons.bar_chart_rounded,
                          label: 'Tiến độ',
                        ),
                      ],
                    ),
                  ),
                ),
              );
  }

  Widget _buildModernNavItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
  }) {
    final isSelected = _currentIndex == index;
    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() {
            _currentIndex = index;
            _loadedTabs.add(index);
          });
        },
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.accentPrimary.withOpacity(0.12) : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: isSelected
                ? Border.all(color: AppColors.accentPrimary.withOpacity(0.32), width: 1)
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isSelected ? activeIcon : icon,
                size: 22,
                color: isSelected ? AppColors.accentPrimary : AppColors.textMuted,
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
                    color: isSelected ? AppColors.accentPrimary : AppColors.textMuted,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActiveFloatingStrip(
    BuildContext context,
    Client client,
    WorkoutSession session,
  ) {
    final elapsedSeconds = session.durationSeconds > 0
        ? session.durationSeconds
        : (session.startTime != null
            ? DateTime.now().difference(session.startTime!).inSeconds.clamp(0, 86400)
            : 0);
    final elapsedText = WorkoutSessionHelper.formatDuration(elapsedSeconds);

    return Container(
      color: const Color(0xFF1B2312),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: SafeArea(
        top: false,
        bottom: false,
        child: Row(
          children: [
            const AnimatedLivePulseDot(size: 8),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Đang tập: T${session.weekNumber} • B${session.sessionNumber} (${session.completedSetsCount}/${session.totalSetsCount} sets • $elapsedText)',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accentPrimary,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                minimumSize: const Size(60, 28),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ActiveWorkoutScreen(
                      client: client,
                      programId: 'program_strength_phase3',
                      session: session,
                    ),
                  ),
                );
              },
              child: const Text('TIẾP TỤC', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
            ),
          ],
        ),
      ),
    );
  }
}

