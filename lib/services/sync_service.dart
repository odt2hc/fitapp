import 'dart:async';
import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../core/constants/app_colors.dart';

enum SyncState {
  onlineSynced,   // Có mạng, toàn bộ dữ liệu đã đồng bộ lên cloud
  syncing,        // Đang đồng bộ dữ liệu hai chiều giữa máy và đám mây
  offlineSaved,   // Không có mạng (4G/WiFi), dữ liệu lưu an toàn trên máy
}

/// Dịch vụ giám sát Trạng thái Mạng & Tự động Đồng bộ Ngoại tuyến (Offline-First Sync Engine)
class SyncService extends ChangeNotifier {
  static final SyncService _instance = SyncService._internal();
  static SyncService get instance => _instance;

  SyncService._internal() {
    _initConnectivityListener();
  }

  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  bool _isOnline = true;
  bool _hasPendingWrites = false;
  bool _isSyncing = false;
  DateTime? _lastSyncTime;
  String _lastSyncMessage = 'Đã sẵn sàng';

  // Callback đăng ký để kích hoạt đồng bộ dữ liệu khi mạng có lại
  Future<void> Function()? _onReconnectSyncCallback;

  bool get isOnline => _isOnline;
  bool get hasPendingWrites => _hasPendingWrites;
  bool get isSyncing => _isSyncing;
  DateTime? get lastSyncTime => _lastSyncTime;
  String get lastSyncMessage => _lastSyncMessage;

  SyncState get state {
    if (!_isOnline) {
      return SyncState.offlineSaved;
    }
    if (_isSyncing || _hasPendingWrites) {
      return SyncState.syncing;
    }
    return SyncState.onlineSynced;
  }

  void registerReconnectCallback(Future<void> Function() callback) {
    _onReconnectSyncCallback = callback;
  }

  void _initConnectivityListener() async {
    try {
      final initialResults = await _connectivity.checkConnectivity();
      _updateConnectionStatus(initialResults);
    } catch (_) {
      _isOnline = true;
    }

    _connectivitySub = _connectivity.onConnectivityChanged.listen((results) {
      final wasOffline = !_isOnline;
      _updateConnectionStatus(results);

      // Nếu vừa chuyển từ Mất mạng sang Có mạng -> Tự động kích hoạt đồng bộ nền
      if (wasOffline && _isOnline) {
        _triggerAutoSyncOnReconnect();
      }
    });
  }

  void _updateConnectionStatus(List<ConnectivityResult> results) {
    final connected = results.any((r) => r != ConnectivityResult.none);
    if (_isOnline != connected) {
      _isOnline = connected;
      notifyListeners();
    }
  }

  /// Cập nhật trạng thái hàng đợi ghi từ Firestore snapshot metadata
  void updateFirestoreWriteStatus({required bool hasPendingWrites, required bool isFromCache}) {
    bool changed = false;
    if (_hasPendingWrites != hasPendingWrites) {
      _hasPendingWrites = hasPendingWrites;
      changed = true;
    }
    if (changed) {
      notifyListeners();
    }
  }

  /// Đánh dấu bắt đầu quá trình đồng bộ
  void setSyncing(bool syncing, {String? message}) {
    _isSyncing = syncing;
    if (message != null) {
      _lastSyncMessage = message;
    }
    if (!syncing) {
      _lastSyncTime = DateTime.now();
      _lastSyncMessage = 'Đã đồng bộ lúc ${_formatTime(_lastSyncTime!)}';
    }
    notifyListeners();
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  /// Tự động đồng bộ khi phát hiện mạng phục hồi
  Future<void> _triggerAutoSyncOnReconnect() async {
    if (_onReconnectSyncCallback != null) {
      setSyncing(true, message: 'Phát hiện kết nối mạng! Đang tự động đồng bộ...');
      try {
        await _onReconnectSyncCallback!();
        setSyncing(false, message: 'Đã tự động đồng bộ lên máy chủ thành công');
      } catch (e) {
        setSyncing(false, message: 'Đồng bộ tự động sẽ thử lại sau');
      }
    }
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    super.dispose();
  }
}

/// Widget thanh thông báo / Huy hiệu Trạng thái Ngoại tuyến & Đồng bộ
class SyncStatusBadge extends StatelessWidget {
  final VoidCallback? onManualSync;
  final bool compact;

  const SyncStatusBadge({
    super.key,
    this.onManualSync,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: SyncService.instance,
      builder: (context, _) {
        final sync = SyncService.instance;
        final state = sync.state;

        Color badgeColor;
        IconData icon;
        String label;

        switch (state) {
          case SyncState.offlineSaved:
            badgeColor = const Color(0xFFEAB308); // Amber vàng cảnh báo
            icon = Icons.cloud_off_rounded;
            label = compact ? 'Ngoại tuyến' : 'Ngoại tuyến (Đã lưu máy)';
            break;
          case SyncState.syncing:
            badgeColor = const Color(0xFF00E5FF); // Cyan
            icon = Icons.sync_rounded;
            label = compact ? 'Đang đồng bộ' : 'Đang đồng bộ...';
            break;
          case SyncState.onlineSynced:
            badgeColor = const Color(0xFF10B981); // Emerald Green
            icon = Icons.cloud_done_rounded;
            label = compact ? 'Đã đồng bộ' : 'Đã đồng bộ trực tuyến';
            break;
        }

        return GestureDetector(
          onTap: () => _showSyncDetailsSheet(context, sync),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 8 : 10,
              vertical: compact ? 3 : 5,
            ),
            decoration: BoxDecoration(
              color: badgeColor.withOpacity(0.18),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: badgeColor.withOpacity(0.4), width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (state == SyncState.syncing)
                  SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(badgeColor),
                    ),
                  )
                else
                  Icon(icon, color: badgeColor, size: compact ? 13 : 15),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    color: badgeColor,
                    fontSize: compact ? 10.5 : 11.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showSyncDetailsSheet(BuildContext context, SyncService sync) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final isOffline = !sync.isOnline;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderCard,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: (isOffline ? const Color(0xFFEAB308) : const Color(0xFF10B981)).withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isOffline ? Icons.cloud_off_rounded : Icons.cloud_done_rounded,
                      color: isOffline ? const Color(0xFFEAB308) : const Color(0xFF10B981),
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isOffline ? 'CHẾ ĐỘ NGOẠI TUYẾN (OFFLINE)' : 'KẾT NỐI ĐÁM MÂY TRỰC TUYẾN',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          isOffline
                              ? 'Không có kết nối 4G hoặc Wi-Fi'
                              : 'Kết nối mạng ổn định với Firebase',
                          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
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
                    Row(
                      children: [
                        const Icon(Icons.shield_outlined, color: AppColors.accentPrimary, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          isOffline ? 'Dữ liệu được bảo toàn 100%' : 'Trạng thái đồng bộ',
                          style: const TextStyle(
                            color: AppColors.accentPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isOffline
                          ? 'Mọi thay đổi bài tập, buổi tập, InBody và danh sách học viên đang được lưu trực tiếp vào bộ nhớ máy (SQLite Persistence).\n\nNgay khi bạn kết nối lại 4G hoặc Wi-Fi, hệ thống sẽ tự động đồng bộ hai chiều lên đám mây mà không mất dữ liệu.'
                          : 'Hệ thống đã lưu trữ cục bộ và đồng bộ thành công lên Firebase Cloud. Dữ liệu được bảo toàn ngay cả khi bạn di chuyển vào khu vực không có sóng.',
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.45),
                    ),
                    if (sync.lastSyncTime != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Lần đồng bộ gần nhất: ${sync.lastSyncMessage}',
                        style: const TextStyle(color: AppColors.accentSecondary, fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (!isOffline && onManualSync != null)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentPrimary,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.sync_rounded, color: Colors.black, size: 18),
                  label: const Text('ĐỒNG BỘ NGAY BÂY GIỜ', style: TextStyle(fontWeight: FontWeight.bold)),
                  onPressed: () {
                    Navigator.pop(ctx);
                    onManualSync!();
                  },
                ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Đã hiểu', style: TextStyle(color: AppColors.textMuted)),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Banner hiển thị toàn bộ chiều rộng khi thiết bị ở chế độ ngoại tuyến
class OfflineBannerWidget extends StatelessWidget {
  const OfflineBannerWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: SyncService.instance,
      builder: (context, _) {
        final isOffline = !SyncService.instance.isOnline;
        if (!isOffline) return const SizedBox.shrink();

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFEAB308).withOpacity(0.15),
            border: const Border(
              bottom: BorderSide(color: Color(0xFFEAB308), width: 1),
            ),
          ),
          child: const Row(
            children: [
              Icon(Icons.wifi_off_rounded, color: Color(0xFFEAB308), size: 16),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Đang hoạt động Ngoại tuyến (Offline). Dữ liệu được lưu máy và tự động đồng bộ khi có 4G/WiFi.',
                  style: TextStyle(
                    color: Color(0xFFEAB308),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
