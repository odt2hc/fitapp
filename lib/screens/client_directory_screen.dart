import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../core/constants/app_colors.dart';
import '../models/client.dart';
import '../models/biometrics.dart';
import '../models/shared_profile.dart';
import '../models/workout_session.dart';
import '../core/utils/fitness_calculators.dart';
import '../core/utils/workout_session_helper.dart';
import 'active_workout_screen.dart';
import 'biometrics_dashboard_screen.dart';
import 'client_hub_screen.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/profile_share_service.dart';
import '../core/utils/file_picker_helper.dart';
import '../services/excel_export_import_service.dart';
import '../widgets/excel_upload_progress_modal.dart';
import 'exercise_library_screen.dart';
import '../core/constants/app_version.dart';
import '../services/app_update_service.dart';
import '../services/smart_reminder_service.dart';
import '../widgets/smart_reminders_modal.dart';
import '../services/sync_service.dart';
import '../widgets/about_app_modal.dart';
import '../widgets/share_profile_modal.dart';
import '../widgets/weekly_client_calendar_card.dart';

class ClientDirectoryScreen extends StatefulWidget {
  const ClientDirectoryScreen({super.key});

  @override
  State<ClientDirectoryScreen> createState() => _ClientDirectoryScreenState();
}

class _ClientDirectoryScreenState extends State<ClientDirectoryScreen> {
  Stream<List<Client>>? _clientsStream;
  StreamSubscription<String>? _sessionsSub;
  String? _currentPtId;
  bool _isSyncing = false;
  bool _hasTriggeredInitialPrefetch = false;
  List<Client> _lastLoadedClients = [];
  final ProfileShareService _shareService = ProfileShareService();
  List<SavedSharedProfileRef> _savedSharedProfiles = [];

  Future<void> _handleRefresh(BuildContext context, String ptId) async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    try {
      await firestore.refreshAndSyncAll(ptId: ptId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.bolt, color: AppColors.accentPrimary, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Đã nạp trước (Prefetch) & đồng bộ dữ liệu mới nhất!',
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
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi đồng bộ: $e'),
            backgroundColor: AppColors.statusWarning,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  Future<void> _manualPrefetchAll(BuildContext context, List<Client> clients) async {
    if (clients.isEmpty) return;
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accentPrimary),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Đang nạp trước toàn bộ giáo án & InBody học viên...',
                style: TextStyle(color: AppColors.textPrimary),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        duration: Duration(seconds: 1),
        backgroundColor: AppColors.bgCard,
      ),
    );

    await firestore.prefetchClients(clients, maxCount: 20, force: true);

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.bolt, color: AppColors.accentPrimary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Đã nạp trước dữ liệu ${clients.length.clamp(1, 20)} học viên vào bộ nhớ!',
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
  }

  @override
  void initState() {
    super.initState();
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    _sessionsSub = firestore.sessionsChangeStream.listen((_) {
      if (mounted) setState(() {});
    });

    // Tự động kiểm tra bài tập và nạp trước dữ liệu nền khi khởi động
    WidgetsBinding.instance.addPostFrameCallback((_) {
      firestore.seedExercisesIfNeeded();
      final auth = Provider.of<AuthService>(context, listen: false);
      if (auth.activePtId.isNotEmpty) {
        firestore.prefetchAppStartupData(auth.activePtId);
        _loadSavedSharedProfiles(auth.activePtId);
      }
    });
  }

  Future<void> _loadSavedSharedProfiles(String ptId) async {
    final saved = await _shareService.loadSavedShares(ptId);
    if (mounted) {
      setState(() => _savedSharedProfiles = saved);
    }
  }

  Future<void> _openEnterShareDialog(String ptId) async {
    final added = await EnterShareCodeDialog.show(context, viewerId: ptId);
    if (added == true && mounted) {
      await _loadSavedSharedProfiles(ptId);
    }
  }

  Future<void> _openSavedSharedProfile(
    SavedSharedProfileRef ref,
    String ptId,
  ) async {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.bgCard,
        duration: const Duration(seconds: 1),
        content: Text('Đang mở hồ sơ chia sẻ "${ref.clientName}" (Chỉ xem)...'),
      ),
    );
    try {
      final bundle = await _shareService.fetchSharedProfileByCode(ref.shareCode);
      if (!mounted) return;
      if (bundle == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.bgCard,
            content: Text(
              'Mã chia sẻ này đã bị chủ sở hữu tạm khóa hoặc thu hồi.',
              style: TextStyle(color: AppColors.statusWarning),
            ),
          ),
        );
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ClientHubScreen(
            client: bundle.client,
            readOnly: true,
            sharedProfile: bundle,
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.bgCard,
            content: Text(
              'Không thể tải hồ sơ được chia sẻ lúc này.',
              style: TextStyle(color: AppColors.statusWarning),
            ),
          ),
        );
      }
    }
  }

  String _resolveOwnerDisplayName(AuthService auth) {
    final dn = auth.currentUser?.displayName?.trim();
    if (dn != null && dn.isNotEmpty) return dn;
    final profileName = auth.currentPtProfile?.fullName.trim();
    if (profileName != null && profileName.isNotEmpty) return profileName;
    return auth.currentUser?.email ?? 'Huấn luyện viên PT';
  }

  @override
  void dispose() {
    _sessionsSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = Provider.of<AuthService>(context);
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final ptId = auth.activePtId;
    if (_clientsStream == null || _currentPtId != ptId) {
      _currentPtId = ptId;
      _clientsStream = firestore.getClientsStream(ptId);
    }
  }

  Future<void> _confirmContinueTraining(BuildContext context, Client c, String ptId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.accentPrimary, width: 1.2),
        ),
        title: const Row(
          children: [
            Icon(Icons.replay_circle_filled_rounded, color: AppColors.accentPrimary, size: 26),
            SizedBox(width: 8),
            Text(
              'TẬP LUYỆN TIẾP',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RichText(
              text: TextSpan(
                style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4),
                children: [
                  const TextSpan(text: 'Khởi động chu kỳ tập luyện mới cho '),
                  TextSpan(
                    text: c.fullName,
                    style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentPrimary),
                  ),
                  TextSpan(text: ' (Chu kỳ ${c.cycleNumber + 1})?'),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.bgInput,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF10B981).withOpacity(0.35)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.history_edu, color: Color(0xFF10B981), size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Toàn bộ lịch sử tập luyện, 1RM và InBody của chu kỳ trước được bảo lưu nguyên vẹn để tiếp tục so sánh đối chiếu.',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('HỦY', style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentPrimary,
              foregroundColor: Colors.black,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('BẮT ĐẦU CHU KỲ MỚI'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final firestore = Provider.of<FirestoreService>(context, listen: false);
      await firestore.startNextTrainingCycle(c, 'program_strength_phase3');
      if (mounted) {
        setState(() {
          _clientsStream = firestore.getClientsStream(ptId);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã bắt đầu Chu kỳ ${c.cycleNumber + 1} cho "${c.fullName}"!'),
            backgroundColor: AppColors.statusSuccess,
            duration: const Duration(seconds: 2),
          ),
        );
        final updatedClient = c.copyWith(
          status: 'active',
          cycleNumber: c.cycleNumber + 1,
        );
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ClientHubScreen(client: updatedClient)),
        );
      }
    }
  }

  Future<void> _exportClientExcel(BuildContext context, Client client) async {
    final firestore = Provider.of<FirestoreService>(context, listen: false);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppColors.bgCard,
        duration: Duration(seconds: 1),
        content: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accentPrimary),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Đang nạp dữ liệu và xuất file Excel...',
                style: TextStyle(color: AppColors.textPrimary),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );

    final sessions = await firestore.getOrFetchSessions(client.id, 'program_strength_phase3');
    final latestBio = firestore.getLatestBiometrics(client.id);

    final ok = await ExcelExportImportService.exportClientWorkoutExcel(
      client: client,
      sessions: sessions,
      latestBio: latestBio,
    );

    if (!context.mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.bgCard,
          duration: const Duration(seconds: 3),
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Color(0xFF10B981)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Đã xuất file Excel cho ${client.fullName}! (${sessions.length} buổi tập)',
                  style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.bgCard,
          content: Text('Không thể xuất file Excel. Vui lòng thử lại.', style: TextStyle(color: AppColors.statusWarning)),
        ),
      );
    }
  }

  Future<void> _downloadSampleTemplate(BuildContext context) async {
    final ok = await ExcelExportImportService.exportSampleTemplateExcel();
    if (!context.mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.bgCard,
          duration: Duration(seconds: 3),
          content: Row(
            children: [
              Icon(Icons.check_circle, color: Color(0xFF10B981)),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Đã tải file Excel mẫu chuẩn (Template_Giao_An_Excel_BDWonderland.xlsx)!',
                  style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  Future<void> _handleImportNewClientFromExcel(BuildContext context, String ptId) async {
    try {
      final picked = await pickFileFromDevice(
        allowedExtensions: ['xlsx', 'xls'],
      );

      if (picked == null) return;

      final bytes = picked.bytes;
      final fileName = picked.name;
      if (bytes.isEmpty) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.bgCard,
            content: Text('Không thể đọc dữ liệu file Excel đã chọn.'),
          ),
        );
        return;
      }

      if (!context.mounted) return;

      // Hiển thị modal tiến độ upload 4 giai đoạn và tóm tắt dữ liệu
      final importResult = await showDialog<ExcelImportResult>(
        context: context,
        barrierDismissible: false,
        builder: (_) => ExcelUploadProgressModal(
          fileName: fileName,
          bytes: bytes,
        ),
      );

      if (importResult == null || !importResult.success || importResult.sessions.isEmpty) {
        return;
      }

      // Trích xuất metadata học viên từ sheet THONG_TIN_HOC_VIEN nếu có
      final meta = importResult.clientMetadata ?? {};
      final parsedName = meta['Họ và tên'] ?? meta['Tên'] ?? fileName.replaceAll('.xlsx', '').replaceAll('.xls', '').replaceAll('_', ' ');
      final parsedGender = meta['Giới tính'] ?? 'Nam';
      final parsedBirthYear = int.tryParse(meta['Năm sinh']?.toString() ?? '') ?? 1998;
      final parsedHeight = double.tryParse(meta['Chiều cao (cm)']?.toString() ?? '') ?? 170.0;
      final parsedGoal = meta['Mục tiêu'] ?? 'Tăng sức mạnh & cơ bắp';

      DateTime startDate;
      if (meta['startDate'] != null) {
        startDate = DateTime.tryParse(meta['startDate'].toString()) ??
            DateTime.now().subtract(Duration(days: (importResult.totalWeeks - 1) * 7));
      } else {
        startDate = DateTime.now().subtract(Duration(days: (importResult.totalWeeks - 1) * 7));
      }

      // Đảm bảo toàn bộ buổi tập & bài tập trong quá khứ có trạng thái ĐÃ HOÀN THÀNH
      final now = DateTime.now();
      for (final session in importResult.sessions) {
        final sessionDate = session.startTime ?? startDate.add(Duration(days: (session.weekNumber - 1) * 7));
        if (sessionDate.isBefore(now)) {
          session.status = SessionStatus.completed;
          session.startTime = sessionDate;
          session.endTime ??= sessionDate.add(const Duration(minutes: 45));
          for (final ex in session.exercises) {
            for (final st in ex.sets) {
              st.isCompleted = true;
            }
          }
          session.recalculateVolume();
        }
      }

      final firestore = Provider.of<FirestoreService>(context, listen: false);
      final newClientId = 'c_excel_${DateTime.now().millisecondsSinceEpoch}';
      final parsedWeight = double.tryParse(meta['Cân nặng']?.toString() ?? '') ??
          importResult.initialBiometrics?.weight;

      final newClient = Client(
        id: newClientId,
        ptId: ptId,
        fullName: parsedName,
        gender: parsedGender,
        birthYear: parsedBirthYear,
        height: parsedHeight,
        weight: parsedWeight,
        primaryGoal: parsedGoal,
        startDate: startDate,
        endDate: startDate.add(Duration(days: (importResult.totalWeeks + 4) * 7)),
        status: 'active',
        cycleNumber: 1,
      );

      await firestore.addClient(newClient);
      await firestore.replaceProgramSessions(
        newClientId,
        'program_strength_phase3',
        importResult.sessions,
      );

      // Lưu trữ chỉ số InBody sinh trắc học thực tế từ file Excel
      if (importResult.initialBiometrics != null) {
        await firestore.addBiometrics(newClientId, importResult.initialBiometrics!);
      }
      for (final bio in importResult.historicalBiometrics) {
        await firestore.addBiometrics(newClientId, bio);
      }

      // Lưu thực đơn dinh dưỡng từ tab Meal/Meat nếu có
      if (importResult.mealPlan != null) {
        await firestore.saveMealPlan(newClientId, importResult.mealPlan!);
      }

      if (!context.mounted) return;
      final mealSuffix = importResult.mealPlan != null ? ' & thực đơn dinh dưỡng' : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.bgCard,
          duration: const Duration(seconds: 4),
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Color(0xFF10B981)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Đã thêm học viên "$parsedName" cùng ${importResult.totalSessions} buổi tập$mealSuffix từ Excel!',
                  style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      );

      // Mở ngay màn hình học viên vừa tạo
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ClientHubScreen(client: newClient)),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.bgCard,
          content: Text('Lỗi import file Excel: $e', style: const TextStyle(color: AppColors.statusWarning)),
        ),
      );
    }
  }

  Future<bool> _confirmDeleteClient(BuildContext context, Client client, String ptId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.borderCard, width: 1.2),
        ),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.statusWarning, size: 26),
            SizedBox(width: 8),
            Text(
              'XÁC NHẬN XOÁ',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RichText(
              text: TextSpan(
                style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4),
                children: [
                  const TextSpan(text: 'Bạn có chắc chắn muốn xoá học viên '),
                  TextSpan(
                    text: client.fullName,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.accentPrimary,
                    ),
                  ),
                  const TextSpan(text: ' khỏi hệ thống?'),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.bgInput,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.statusWarning.withOpacity(0.35)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, color: AppColors.statusWarning, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Hành động này sẽ xoá toàn bộ lịch sử tập luyện, giáo án và hồ sơ InBody của học viên. Không thể hoàn tác.',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('HỦY', style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.statusWarning,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('XOÁ HỌC VIÊN'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await Provider.of<FirestoreService>(context, listen: false).deleteClient(client.id);
      if (mounted) {
        setState(() {
          _clientsStream = Provider.of<FirestoreService>(context, listen: false).getClientsStream(ptId);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã xoá học viên "${client.fullName}" thành công!'),
            backgroundColor: AppColors.statusWarning,
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return true;
    }
    return false;
  }

  void _showAddClientDialog(BuildContext context, String ptId) {
    final nameCtrl = TextEditingController();
    final heightCtrl = TextEditingController(text: '170');
    final weightCtrl = TextEditingController();
    final birthCtrl = TextEditingController(text: '1995');
    String gender = 'Nam';
    String goal = 'Tăng sức mạnh';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'THÊM HỌC VIÊN MỚI',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.accentPrimary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: 'Họ tên học viên'),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: gender,
                            decoration: const InputDecoration(labelText: 'Giới tính'),
                            dropdownColor: AppColors.bgCard,
                            items: const [
                              DropdownMenuItem(value: 'Nam', child: Text('Nam')),
                              DropdownMenuItem(value: 'Nữ', child: Text('Nữ')),
                            ],
                            onChanged: (val) => setModalState(() => gender = val!),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: birthCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Năm sinh'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: heightCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Chiều cao (cm)'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: weightCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'Cân nặng ban đầu (kg)'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: goal,
                      decoration: const InputDecoration(labelText: 'Mục tiêu chính'),
                      dropdownColor: AppColors.bgCard,
                      items: const [
                        DropdownMenuItem(value: 'Tăng sức mạnh', child: Text('Tăng sức mạnh')),
                        DropdownMenuItem(value: 'Giảm mỡ', child: Text('Giảm mỡ')),
                        DropdownMenuItem(value: 'Tăng cân', child: Text('Tăng cân')),
                      ],
                      onChanged: (val) => setModalState(() => goal = val!),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () async {
                        if (nameCtrl.text.trim().isEmpty) return;
                        final enteredWeight = double.tryParse(weightCtrl.text);
                        final newClient = Client(
                          id: const Uuid().v4(),
                          ptId: ptId,
                          fullName: nameCtrl.text.trim(),
                          gender: gender,
                          birthYear: int.tryParse(birthCtrl.text) ?? 1995,
                          height: double.tryParse(heightCtrl.text) ?? 170.0,
                          weight: enteredWeight,
                          primaryGoal: goal,
                          startDate: DateTime.now(),
                          endDate: DateTime.now().add(const Duration(days: 60)),
                        );

                        final firestore = Provider.of<FirestoreService>(context, listen: false);
                        await firestore.addClient(newClient);

                        if (enteredWeight != null && enteredWeight > 0) {
                          final bmr = FitnessCalculators.calculateBMR(
                            weightKg: enteredWeight,
                            heightCm: newClient.height,
                            age: newClient.age,
                            isMale: newClient.isMale,
                          );
                          final tdee = FitnessCalculators.calculateTDEE(bmr: bmr, activityFactor: 1.55);
                          final initialBio = Biometrics(
                            id: const Uuid().v4(),
                            date: DateTime.now(),
                            weight: enteredWeight,
                            bmr: bmr,
                            tdee: tdee,
                            activityFactor: 1.55,
                            note: 'Khởi tạo hồ sơ học viên',
                          );
                          await firestore.addBiometrics(newClient.id, initialBio);
                        }

                        if (mounted) {
                          setState(() {
                            _clientsStream = Provider.of<FirestoreService>(context, listen: false)
                                .getClientsStream(ptId);
                          });
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Đã thêm học viên "${newClient.fullName}" thành công!'),
                              backgroundColor: AppColors.statusSuccess,
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        }
                      },
                      child: const Text('LƯU HỌC VIÊN'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showEditClientDialog(BuildContext context, Client client, String ptId) {
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final latestBio = firestore.getLatestBiometrics(client.id);

    final nameCtrl = TextEditingController(text: client.fullName);
    final currentWeightVal = client.weight ?? latestBio?.weight ?? 70.0;
    final weightCtrl = TextEditingController(text: currentWeightVal > 0 ? currentWeightVal.toStringAsFixed(1) : '70.0');
    final heightCtrl = TextEditingController(text: client.height > 0 ? client.height.toStringAsFixed(0) : '170');
    final birthCtrl = TextEditingController(text: client.birthYear.toString());
    final phoneCtrl = TextEditingController(text: client.phone ?? '');
    final notesCtrl = TextEditingController(text: client.notes ?? '');
    String gender = client.gender.isNotEmpty ? client.gender : 'Nam';
    String goal = client.primaryGoal.isNotEmpty ? client.primaryGoal : 'Tăng sức mạnh';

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
            final enteredBirthYear = int.tryParse(birthCtrl.text) ?? client.birthYear;
            final calculatedAge = DateTime.now().year - enteredBirthYear;

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.edit_note, color: AppColors.accentPrimary, size: 24),
                            SizedBox(width: 8),
                            Text(
                              'CHỈNH SỬA THÔNG TIN HỌC VIÊN',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: AppColors.textPrimary,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: AppColors.textMuted, size: 20),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: nameCtrl,
                      style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
                      decoration: InputDecoration(
                        labelText: 'Họ và tên học viên *',
                        labelStyle: const TextStyle(color: AppColors.accentPrimary),
                        prefixIcon: const Icon(Icons.person, color: AppColors.accentPrimary, size: 20),
                        filled: true,
                        fillColor: AppColors.bgInput,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: weightCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: const TextStyle(color: AppColors.textPrimary),
                            decoration: InputDecoration(
                              labelText: 'Cân nặng (kg) *',
                              labelStyle: const TextStyle(color: AppColors.textMuted),
                              prefixIcon: const Icon(Icons.monitor_weight_outlined, color: AppColors.accentSecondary, size: 20),
                              suffixText: 'kg',
                              suffixStyle: const TextStyle(color: AppColors.accentSecondary, fontWeight: FontWeight.bold),
                              filled: true,
                              fillColor: AppColors.bgInput,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: heightCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: const TextStyle(color: AppColors.textPrimary),
                            decoration: InputDecoration(
                              labelText: 'Chiều cao (cm) *',
                              labelStyle: const TextStyle(color: AppColors.textMuted),
                              prefixIcon: const Icon(Icons.height, color: AppColors.accentSecondary, size: 20),
                              suffixText: 'cm',
                              suffixStyle: const TextStyle(color: AppColors.accentSecondary, fontWeight: FontWeight.bold),
                              filled: true,
                              fillColor: AppColors.bgInput,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: gender,
                            dropdownColor: AppColors.bgCard,
                            style: const TextStyle(color: AppColors.textPrimary),
                            decoration: InputDecoration(
                              labelText: 'Giới tính',
                              labelStyle: const TextStyle(color: AppColors.textMuted),
                              prefixIcon: const Icon(Icons.wc, color: AppColors.textMuted, size: 20),
                              filled: true,
                              fillColor: AppColors.bgInput,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                            ),
                            items: const [
                              DropdownMenuItem(value: 'Nam', child: Text('Nam')),
                              DropdownMenuItem(value: 'Nữ', child: Text('Nữ')),
                            ],
                            onChanged: (val) => setModalState(() => gender = val ?? 'Nam'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: birthCtrl,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(color: AppColors.textPrimary),
                            onChanged: (_) => setModalState(() {}),
                            decoration: InputDecoration(
                              labelText: 'Năm sinh ($calculatedAge tuổi)',
                              labelStyle: const TextStyle(color: AppColors.textMuted),
                              prefixIcon: const Icon(Icons.cake_outlined, color: AppColors.textMuted, size: 20),
                              filled: true,
                              fillColor: AppColors.bgInput,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: ['Tăng sức mạnh', 'Giảm mỡ', 'Tăng cân', 'Tăng cơ & Sức mạnh', 'Phục hồi thể lực'].contains(goal)
                          ? goal
                          : 'Tăng sức mạnh',
                      dropdownColor: AppColors.bgCard,
                      style: const TextStyle(color: AppColors.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Mục tiêu huấn luyện',
                        labelStyle: const TextStyle(color: AppColors.textMuted),
                        prefixIcon: const Icon(Icons.track_changes, color: AppColors.accentPrimary, size: 20),
                        filled: true,
                        fillColor: AppColors.bgInput,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Tăng sức mạnh', child: Text('Tăng sức mạnh')),
                        DropdownMenuItem(value: 'Giảm mỡ', child: Text('Giảm mỡ')),
                        DropdownMenuItem(value: 'Tăng cân', child: Text('Tăng cân')),
                        DropdownMenuItem(value: 'Tăng cơ & Sức mạnh', child: Text('Tăng cơ & Sức mạnh')),
                        DropdownMenuItem(value: 'Phục hồi thể lực', child: Text('Phục hồi thể lực')),
                      ],
                      onChanged: (val) => setModalState(() => goal = val ?? 'Tăng sức mạnh'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      style: const TextStyle(color: AppColors.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Số điện thoại liên hệ (Tùy chọn)',
                        labelStyle: const TextStyle(color: AppColors.textMuted),
                        prefixIcon: const Icon(Icons.phone_outlined, color: AppColors.textMuted, size: 20),
                        filled: true,
                        fillColor: AppColors.bgInput,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 2,
                      style: const TextStyle(color: AppColors.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Ghi chú PT (Bệnh lý / Lưu ý form dáng)',
                        labelStyle: const TextStyle(color: AppColors.textMuted),
                        prefixIcon: const Icon(Icons.note_alt_outlined, color: AppColors.textMuted, size: 20),
                        filled: true,
                        fillColor: AppColors.bgInput,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accentPrimary,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.save, size: 18),
                      label: const Text(
                        'LƯU THAY ĐỔI',
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: 0.5),
                      ),
                      onPressed: () async {
                        final trimmedName = nameCtrl.text.trim();
                        if (trimmedName.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              backgroundColor: AppColors.bgCard,
                              content: Text('Họ tên học viên không được để trống!'),
                            ),
                          );
                          return;
                        }

                        final parsedWeight = double.tryParse(weightCtrl.text.replaceAll(',', '.')) ?? currentWeightVal;
                        final parsedHeight = double.tryParse(heightCtrl.text.replaceAll(',', '.')) ?? client.height;
                        final parsedBirth = int.tryParse(birthCtrl.text) ?? client.birthYear;

                        final updatedClient = client.copyWith(
                          fullName: trimmedName,
                          weight: parsedWeight,
                          height: parsedHeight,
                          gender: gender,
                          birthYear: parsedBirth,
                          primaryGoal: goal,
                          phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
                          notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                        );

                        // 1. Cập nhật hồ sơ học viên trên Firestore & Cache
                        await firestore.updateClient(updatedClient);

                        // 2. Lưu mốc cân nặng mới vào lịch sử Biometrics (không ghi đè bản ghi cũ)
                        if (parsedWeight > 0) {
                          var bioHistory = firestore.getCachedBiometricsHistory(client.id);
                          if (bioHistory.isEmpty) {
                            bioHistory = await firestore.refreshBiometrics(client.id);
                          }
                          final latestExisting = bioHistory.isNotEmpty ? bioHistory.first : latestBio;
                          final double? prevWeight = latestExisting?.weight ?? client.weight;
                          final bool weightChanged =
                              prevWeight == null || (parsedWeight - prevWeight).abs() >= 0.05;

                          if (latestExisting == null || weightChanged) {
                            final newBmr = FitnessCalculators.calculateBMR(
                              weightKg: parsedWeight,
                              heightCm: parsedHeight,
                              age: updatedClient.age,
                              isMale: updatedClient.isMale,
                            );
                            final factor = latestExisting?.activityFactor ?? 1.55;
                            final newTdee = FitnessCalculators.calculateTDEE(
                              bmr: newBmr,
                              activityFactor: factor,
                            );
                            final historyNote =
                                (prevWeight != null && (parsedWeight - prevWeight).abs() >= 0.05)
                                    ? 'Cập nhật hồ sơ (${prevWeight.toStringAsFixed(1)} → ${parsedWeight.toStringAsFixed(1)} kg)'
                                    : 'Khởi tạo hồ sơ học viên';
                            final newHistoryEntry = Biometrics(
                              id: const Uuid().v4(),
                              date: Biometrics.normalizeMeasurementTimestamp(
                                DateTime.now(),
                                bioHistory,
                              ),
                              weight: double.parse(parsedWeight.toStringAsFixed(1)),
                              bmr: newBmr,
                              tdee: newTdee,
                              activityFactor: factor,
                              note: historyNote,
                            );
                            await firestore.addBiometrics(client.id, newHistoryEntry);
                          }
                        }

                        if (mounted) {
                          setState(() {
                            _clientsStream = firestore.getClientsStream(ptId);
                          });
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: AppColors.bgCard,
                              content: Row(
                                children: [
                                  const Icon(Icons.check_circle, color: Color(0xFF10B981)),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Đã cập nhật thông tin học viên "${updatedClient.fullName}" (Cân nặng: ${parsedWeight.toStringAsFixed(1)} kg)!',
                                      style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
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
    );
  }

  void _openActiveWorkout(BuildContext context, Client c, WorkoutSession session) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ActiveWorkoutScreen(
          client: c,
          programId: 'program_strength_phase3',
          session: session,
        ),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _handleQuickStartWorkout(BuildContext context, Client c) async {
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final sessions = await firestore.getOrFetchSessions(c.id, 'program_strength_phase3');
    if (!context.mounted) return;

    final res = WorkoutSessionHelper.resolveQuickStart(
      client: c,
      existingSessions: sessions,
    );

    if (res.type == QuickStartActionType.resumeActive ||
        res.type == QuickStartActionType.startTodayScheduled) {
      _openActiveWorkout(context, c, res.session);
      return;
    }

    final alt = res.alternativePendingSession;
    if (alt != null) {
      final choice = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.85,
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
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.accentPrimary.withOpacity(0.14),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.flash_on_rounded,
                            color: AppColors.accentPrimary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Chọn buổi tập muốn bắt đầu hôm nay',
                                style: TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Material(
                      color: AppColors.bgInput,
                      borderRadius: BorderRadius.circular(14),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => Navigator.pop(ctx, 'planned'),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.accentPrimary.withOpacity(0.55),
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.event_available_rounded,
                                color: AppColors.accentPrimary,
                                size: 22,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Tập buổi theo giáo án',
                                      style: TextStyle(
                                        color: AppColors.accentPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Tuần ${alt.weekNumber} • Buổi ${alt.sessionNumber} (${alt.dayOfWeek}) • ${alt.exercises.length} bài tập',
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.accentPrimary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Material(
                      color: AppColors.bgInput,
                      borderRadius: BorderRadius.circular(14),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => Navigator.pop(ctx, 'new'),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.borderCard),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.add_circle_outline_rounded,
                                color: AppColors.accentSecondary,
                                size: 22,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Tạo buổi tập mới hôm nay',
                                      style: TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Tuần ${res.session.weekNumber} • Buổi ${res.session.sessionNumber} (${res.session.dayOfWeek})',
                                      style: const TextStyle(
                                        color: AppColors.textMuted,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.textMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text(
                        'QUAY LẠI',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      if (!context.mounted || choice == null) return;
      if (choice == 'planned') {
        _openActiveWorkout(context, c, alt);
        return;
      }
      if (choice == 'new') {
        await firestore.updateSession(c.id, 'program_strength_phase3', res.session);
        if (!context.mounted) return;
        _openActiveWorkout(context, c, res.session);
      }
      return;
    }

    await firestore.updateSession(c.id, 'program_strength_phase3', res.session);
    if (!context.mounted) return;
    _openActiveWorkout(context, c, res.session);
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthService>(context);
    final firestore = Provider.of<FirestoreService>(context);
    final ptId = auth.activePtId;

    return Scaffold(
      appBar: AppBar(
        title: const Text('DANH SÁCH HỌC VIÊN'),
        actions: [
          IconButton(
            icon: const Icon(Icons.link_rounded, color: AppColors.accentSecondary),
            tooltip: 'Xem hồ sơ được chia sẻ (Nhập mã)',
            onPressed: () => _openEnterShareDialog(ptId),
          ),
          IconButton(
            icon: const Icon(Icons.file_upload_outlined, color: AppColors.accentPrimary),
            tooltip: 'Nhập học viên & giáo án từ Excel (.xlsx)',
            onPressed: () => _handleImportNewClientFromExcel(context, ptId),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: AppColors.textMuted),
            color: AppColors.bgCard,
            constraints: const BoxConstraints(minWidth: 240, maxWidth: 320),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: AppColors.borderCard),
            ),
            onSelected: (val) {
              if (val == 'enter_share') {
                _openEnterShareDialog(ptId);
              } else if (val == 'sync_data') {
                _handleRefresh(context, ptId);
              } else if (val == 'prefetch_all') {
                _manualPrefetchAll(context, _lastLoadedClients);
              } else if (val == 'exercise_library') {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ExerciseLibraryScreen()),
                );
              } else if (val == 'import_excel') {
                _handleImportNewClientFromExcel(context, ptId);
              } else if (val == 'download_template') {
                _downloadSampleTemplate(context);
              } else if (val == 'check_update') {
                AppUpdateService.checkForUpdate(context, showNoUpdateMessage: true);
              } else if (val == 'about_app') {
                AboutAppModal.show(context);
              } else if (val == 'logout') {
                auth.signOut();
              }
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: 'enter_share',
                child: Row(
                  children: [
                    Icon(Icons.visibility_rounded, color: AppColors.accentSecondary, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Xem hồ sơ được chia sẻ (Nhập mã)',
                        style: TextStyle(color: AppColors.accentSecondary, fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(height: 1),
              const PopupMenuItem(
                value: 'sync_data',
                child: Row(
                  children: [
                    Icon(Icons.sync_rounded, color: AppColors.accentPrimary, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Làm mới & Đồng bộ dữ liệu',
                        style: TextStyle(color: AppColors.textPrimary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'prefetch_all',
                child: Row(
                  children: [
                    Icon(Icons.bolt, color: AppColors.accentPrimary, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Nạp trước dữ liệu (Prefetch)',
                        style: TextStyle(color: AppColors.textPrimary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(height: 1),
              const PopupMenuItem(
                value: 'exercise_library',
                child: Row(
                  children: [
                    Icon(Icons.menu_book_rounded, color: AppColors.accentSecondary, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Thư viện bài tập tham khảo',
                        style: TextStyle(color: AppColors.textPrimary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(height: 1),
              const PopupMenuItem(
                value: 'import_excel',
                child: Row(
                  children: [
                    Icon(Icons.file_upload_outlined, color: AppColors.accentPrimary, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Nhập học viên từ Excel',
                        style: TextStyle(color: AppColors.textPrimary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'download_template',
                child: Row(
                  children: [
                    Icon(Icons.download_for_offline_outlined, color: AppColors.accentSecondary, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Tải template mẫu (.xlsx)',
                        style: TextStyle(color: AppColors.textPrimary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(height: 1),
              if (!kIsWeb)
                const PopupMenuItem(
                  value: 'check_update',
                  child: Row(
                    children: [
                      Icon(Icons.system_update_rounded, color: AppColors.accentPrimary, size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Kiểm tra cập nhật',
                          style: TextStyle(color: AppColors.textPrimary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              const PopupMenuItem(
                value: 'about_app',
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded, color: AppColors.accentSecondary, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Giới thiệu ứng dụng (About)',
                        style: TextStyle(color: AppColors.textPrimary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(height: 1),
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, color: AppColors.statusWarning, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Đăng xuất',
                        style: TextStyle(color: AppColors.statusWarning),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          const OfflineBannerWidget(),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.accentPrimary,
              backgroundColor: AppColors.bgCard,
              onRefresh: () => _handleRefresh(context, ptId),
              child: StreamBuilder<List<Client>>(
          stream: _clientsStream ?? firestore.getClientsStream(ptId),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
              return const Center(child: CircularProgressIndicator(color: AppColors.accentPrimary));
            }

            final clients = snapshot.data ?? [];
            _lastLoadedClients = clients;

            // Kích hoạt nạp trước (Prefetch) danh sách học viên ưu tiên ngầm
            if (clients.isNotEmpty && !_hasTriggeredInitialPrefetch) {
              _hasTriggeredInitialPrefetch = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                firestore.prefetchClients(clients);
              });
            }

            if (clients.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
                children: [
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.52,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.people_outline, size: 64, color: AppColors.textMuted.withOpacity(0.5)),
                          const SizedBox(height: 16),
                          const Text(
                            'Chưa có học viên nào',
                            style: TextStyle(color: AppColors.textMuted, fontSize: 16),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(200, 48),
                            ),
                            icon: const Icon(Icons.person_add),
                            label: const Text('THÊM HỌC VIÊN ĐẦU TIÊN'),
                            onPressed: () => _showAddClientDialog(context, ptId),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.accentSecondary,
                              side: BorderSide(color: AppColors.accentSecondary.withOpacity(0.5)),
                            ),
                            icon: const Icon(Icons.visibility_rounded, size: 18),
                            label: const Text('XEM HỒ SƠ BẰNG MÃ CHIA SẺ'),
                            onPressed: () => _openEnterShareDialog(ptId),
                          ),
                        ],
                      ),
                    ),
                  ),
                  _buildSharedWithMeSection(ptId),
                  const SizedBox(height: 20),
                  Center(
                    child: InkWell(
                      onTap: () => AboutAppModal.show(context),
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        child: Text(
                          'FITAPP ${AppVersion.formatted}',
                          style: TextStyle(
                            color: AppColors.textMuted.withOpacity(0.4),
                            fontSize: 10.5,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }

            final colorMap = ClientColorPalette.buildColorMap(clients);

            return ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
              itemCount: clients.length + 3,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return WeeklyClientCalendarCard(
                    clients: clients,
                    firestore: firestore,
                    onTapScheduleEntry: (selectedClient, scheduledSession) {
                      firestore.prefetchClientData(selectedClient.id);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ClientHubScreen(
                            client: selectedClient,
                            initialWeek: scheduledSession?.weekNumber,
                          ),
                        ),
                      ).then((_) {
                        if (mounted) {
                          setState(() {
                            _clientsStream = Provider.of<FirestoreService>(
                              context,
                              listen: false,
                            ).getClientsStream(ptId);
                          });
                        }
                      });
                    },
                  );
                }
                if (index == clients.length + 1) {
                  return _buildSharedWithMeSection(ptId);
                }
                if (index == clients.length + 2) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 24),
                    child: Center(
                      child: InkWell(
                        onTap: () => AboutAppModal.show(context),
                        borderRadius: BorderRadius.circular(6),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          child: Text(
                            'FITAPP ${AppVersion.formatted}',
                            style: TextStyle(
                              color: AppColors.textMuted.withOpacity(0.4),
                              fontSize: 10.5,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }
                final c = clients[index - 1];
                final clientAccent = colorMap[c.id] ?? AppColors.accentPrimary;
                final activeSession = firestore.getActiveSession(c.id, 'program_strength_phase3');
                final bool isTrainingNow = activeSession != null && !c.isFinished;
                return Dismissible(
                  key: Key('client_${c.id}'),
                  direction: DismissDirection.endToStart,
                  confirmDismiss: (direction) async {
                    return await _confirmDeleteClient(context, c, ptId);
                  },
                  background: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.only(right: 20),
                    decoration: BoxDecoration(
                      color: AppColors.statusWarning.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.centerRight,
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          'Xoá học viên',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        SizedBox(width: 8),
                        Icon(Icons.delete_outline, color: Colors.white, size: 26),
                      ],
                    ),
                  ),
                  child: Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    color: c.isFinished ? const Color(0xFF12221A) : AppColors.bgCard,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: c.isFinished
                            ? const Color(0xFF10B981).withOpacity(0.6)
                            : clientAccent.withOpacity(0.32),
                        width: c.isFinished ? 1.4 : 1.05,
                      ),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        horizontalTitleGap: 12,
                        onLongPress: () => _confirmDeleteClient(context, c, ptId),
                        leading: Container(
                          width: 42,
                          height: 42,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: c.isFinished
                                ? const Color(0xFF10B981).withOpacity(0.2)
                                : clientAccent.withOpacity(0.16),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: c.isFinished
                                  ? const Color(0xFF10B981).withOpacity(0.6)
                                  : clientAccent.withOpacity(0.65),
                              width: 1.3,
                            ),
                          ),
                          child: Text(
                            c.fullName.isNotEmpty ? c.fullName[0].toUpperCase() : '?',
                            style: TextStyle(
                              color: c.isFinished ? const Color(0xFF10B981) : clientAccent,
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              c.fullName,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ),
                          if (c.isFinished) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981).withOpacity(0.18),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFF10B981), width: 1),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.check_circle, color: Color(0xFF10B981), size: 10),
                                  SizedBox(width: 3),
                                  Text(
                                    'DONE',
                                    style: TextStyle(
                                      color: Color(0xFF10B981),
                                      fontWeight: FontWeight.w900,
                                      fontSize: 9,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                Text(
                                  '${c.age}t • ${c.height.toInt()}cm',
                                  style: const TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: AppColors.bgInput,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    c.primaryGoal,
                                    style: const TextStyle(
                                      color: AppColors.accentSecondary,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (c.cycleNumber > 1)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                    decoration: BoxDecoration(
                                      color: AppColors.accentPrimary.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      'CK ${c.cycleNumber}',
                                      style: const TextStyle(
                                        color: AppColors.accentPrimary,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            // Hint Nhắc nhở Thông minh (Chỉ xuất hiện ngoài Main Board)
                            _buildClientSmartHint(context, c, firestore),
                          ],
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (c.isFinished)
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.accentPrimary,
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                              ),
                              icon: const Icon(Icons.replay_rounded, size: 13, color: Colors.black),
                              label: const Text(
                                'TẬP TIẾP',
                                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900),
                              ),
                              onPressed: () => _confirmContinueTraining(context, c, ptId),
                            )
                          else ...[
                            // Nút mở Screen 4 trên màn hình rộng
                            if (MediaQuery.of(context).size.width >= 480)
                              IconButton(
                                icon: const Icon(Icons.insights, color: AppColors.accentSecondary, size: 20),
                                tooltip: 'Chỉ số InBody & BMR/TDEE',
                                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                                padding: EdgeInsets.zero,
                                visualDensity: VisualDensity.compact,
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => BiometricsDashboardScreen(client: c),
                                    ),
                                  );
                                },
                              ),
                            // Nút Bắt đầu / Tiếp tục buổi tập nhanh
                            if (isTrainingNow)
                              Tooltip(
                                message: 'Tiếp tục buổi đang tập',
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: AppColors.accentPrimary,
                                    borderRadius: BorderRadius.circular(10),
                                    boxShadow: [
                                      BoxShadow(
                                        color: AppColors.accentPrimary.withOpacity(0.45),
                                        blurRadius: 10,
                                        spreadRadius: 0.5,
                                      ),
                                    ],
                                  ),
                                  child: IconButton(
                                    icon: const Icon(
                                      Icons.play_arrow_rounded,
                                      color: Colors.black,
                                      size: 22,
                                    ),
                                    tooltip: 'Tiếp tục buổi đang tập',
                                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                                    padding: EdgeInsets.zero,
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => _handleQuickStartWorkout(context, c),
                                  ),
                                ),
                              )
                            else
                              IconButton(
                                icon: const Icon(Icons.fitness_center, color: AppColors.accentPrimary, size: 20),
                                tooltip: 'Vào tập ngay',
                                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                                padding: EdgeInsets.zero,
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _handleQuickStartWorkout(context, c),
                              ),
                          ],
                          const SizedBox(width: 2),
                          // Menu 3 chấm gom gọn tất cả thao tác phụ, không chiếm chỗ trên điện thoại
                          PopupMenuButton<String>(
                            icon: const Icon(Icons.more_vert, color: AppColors.textMuted, size: 20),
                            tooltip: 'Tuỳ chọn',
                            color: AppColors.bgCard,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(color: AppColors.borderCard),
                            ),
                            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                            padding: EdgeInsets.zero,
                            onSelected: (val) {
                              if (val == 'share') {
                                ShareProfileModal.show(
                                  context,
                                  client: c,
                                  ownerPtId: ptId,
                                  ownerName: _resolveOwnerDisplayName(auth),
                                );
                              } else if (val == 'reminder') {
                                final firestore = Provider.of<FirestoreService>(context, listen: false);
                                final sessions = firestore.getCachedClientSessions(c.id, 'program_strength_phase3');
                                final reminder = SmartReminderService.generateSmartReminder(
                                  client: c,
                                  sessions: sessions,
                                );
                                showModalBottomSheet(
                                  context: context,
                                  isScrollControlled: true,
                                  backgroundColor: Colors.transparent,
                                  builder: (ctx) => SmartRemindersModal(
                                    client: c,
                                    sessions: sessions,
                                    initialReminder: reminder,
                                    settings: SmartReminderSettings(clientId: c.id),
                                  ),
                                );
                              } else if (val == 'edit') {
                                _showEditClientDialog(context, c, ptId);
                              } else if (val == 'inbody') {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => BiometricsDashboardScreen(client: c),
                                  ),
                                );
                              } else if (val == 'export') {
                                _exportClientExcel(context, c);
                              } else if (val == 'continue') {
                                _confirmContinueTraining(context, c, ptId);
                              } else if (val == 'delete') {
                                _confirmDeleteClient(context, c, ptId);
                              }
                            },
                            itemBuilder: (ctx) => [
                              const PopupMenuItem(
                                value: 'share',
                                child: Row(
                                  children: [
                                    Icon(Icons.share_rounded, color: AppColors.accentPrimary, size: 18),
                                    SizedBox(width: 10),
                                    Text(
                                      'Chia sẻ hồ sơ (Chỉ xem)',
                                      style: TextStyle(
                                        color: AppColors.accentPrimary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const PopupMenuDivider(height: 1),
                              const PopupMenuItem(
                                value: 'reminder',
                                child: Row(
                                  children: [
                                    Icon(Icons.notifications_active_outlined, color: AppColors.accentPrimary, size: 18),
                                    SizedBox(width: 10),
                                    Text('Nhắc nhở thông minh', style: TextStyle(color: AppColors.textPrimary, fontSize: 13)),
                                  ],
                                ),
                              ),
                              const PopupMenuDivider(height: 1),
                              const PopupMenuItem(
                                value: 'edit',
                                child: Row(
                                  children: [
                                    Icon(Icons.edit_outlined, color: AppColors.accentPrimary, size: 18),
                                    SizedBox(width: 10),
                                    Text('Chỉnh sửa thông tin', style: TextStyle(color: AppColors.textPrimary, fontSize: 13)),
                                  ],
                                ),
                              ),
                              const PopupMenuItem(
                                value: 'inbody',
                                child: Row(
                                  children: [
                                    Icon(Icons.insights, color: AppColors.accentSecondary, size: 18),
                                    SizedBox(width: 10),
                                    Text('Chỉ số InBody & BMR', style: TextStyle(color: AppColors.textPrimary, fontSize: 13)),
                                  ],
                                ),
                              ),
                              const PopupMenuItem(
                                value: 'export',
                                child: Row(
                                  children: [
                                    Icon(Icons.file_download_outlined, color: Color(0xFF10B981), size: 18),
                                    SizedBox(width: 10),
                                    Text('Xuất giáo án Excel (.xlsx)', style: TextStyle(color: AppColors.textPrimary, fontSize: 13)),
                                  ],
                                ),
                              ),
                              if (c.isFinished)
                                const PopupMenuItem(
                                  value: 'continue',
                                  child: Row(
                                    children: [
                                      Icon(Icons.replay_rounded, color: AppColors.accentPrimary, size: 18),
                                      SizedBox(width: 10),
                                      Text('Tập tiếp (Chu kỳ mới)', style: TextStyle(color: AppColors.accentPrimary, fontSize: 13, fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                ),
                              const PopupMenuDivider(height: 1),
                              const PopupMenuItem(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(Icons.delete_outline, color: AppColors.statusWarning, size: 18),
                                    SizedBox(width: 10),
                                    Text('Xoá học viên', style: TextStyle(color: AppColors.statusWarning, fontSize: 13)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      onTap: () {
                        // Kích hoạt nạp trước dữ liệu học viên ngay lập tức khi HLV chạm
                        Provider.of<FirestoreService>(context, listen: false).prefetchClientData(c.id);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ClientHubScreen(client: c),
                          ),
                        ).then((_) {
                          if (mounted) {
                            setState(() {
                              _clientsStream = Provider.of<FirestoreService>(context, listen: false)
                                  .getClientsStream(ptId);
                            });
                          }
                        });
                      },
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    ),
  ),
],
),
    floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.accentPrimary,
        foregroundColor: Colors.black,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        tooltip: 'Thêm học viên mới',
        onPressed: () => _showAddClientDialog(context, ptId),
        child: const Icon(Icons.person_add, size: 24),
      ),
    );
  }

  Widget _buildSharedWithMeSection(String ptId) {
    if (_savedSharedProfiles.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Row(
          children: [
            const Icon(Icons.folder_shared_outlined, color: AppColors.accentSecondary, size: 18),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'HỒ SƠ ĐƯỢC CHIA SẺ (CHỈ XEM)',
                style: TextStyle(
                  color: AppColors.accentSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.accentSecondary,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.add_link, size: 16),
              label: const Text('Thêm mã', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              onPressed: () => _openEnterShareDialog(ptId),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ..._savedSharedProfiles.map((ref) {
          return Card(
            color: AppColors.bgCard,
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: AppColors.accentSecondary.withOpacity(0.35)),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              leading: CircleAvatar(
                backgroundColor: AppColors.accentSecondary.withOpacity(0.15),
                child: const Icon(Icons.lock_outline_rounded, color: AppColors.accentSecondary, size: 20),
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      ref.clientName,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.accentSecondary.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: AppColors.accentSecondary.withOpacity(0.45)),
                    ),
                    child: const Text(
                      'CHỈ XEM',
                      style: TextStyle(
                        color: AppColors.accentSecondary,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              subtitle: Text(
                'Chia sẻ bởi: ${ref.ownerName} • Mã: ${ref.shareCode}',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                overflow: TextOverflow.ellipsis,
              ),
              trailing: IconButton(
                tooltip: 'Gỡ khỏi danh sách đã lưu',
                icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textMuted),
                onPressed: () async {
                  await _shareService.removeSavedShare(ptId, ref.shareCode);
                  if (mounted) _loadSavedSharedProfiles(ptId);
                },
              ),
              onTap: () => _openSavedSharedProfile(ref, ptId),
            ),
          );
        }),
      ],
    );
  }

  /// 💡 Hint Nhắc nhở Thông minh (Chỉ xuất hiện ngoài Main Board)
  Widget _buildClientSmartHint(BuildContext context, Client c, FirestoreService firestore) {
    if (c.isFinished) return const SizedBox.shrink();

    final sessions = firestore.getCachedClientSessions(c.id, 'program_strength_phase3');
    if (sessions.isEmpty) return const SizedBox.shrink();

    final reminder = SmartReminderService.generateSmartReminder(
      client: c,
      sessions: sessions,
    );

    final color = reminder.statusColor;

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: InkWell(
        onTap: () {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (ctx) => SmartRemindersModal(
              client: c,
              sessions: sessions,
              initialReminder: reminder,
              settings: SmartReminderSettings(clientId: c.id),
            ),
          );
        },
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: color.withOpacity(0.25), width: 0.8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(reminder.icon, size: 12, color: color),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  reminder.hintText,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: color,
                    letterSpacing: 0.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.chevron_right, size: 11, color: color.withOpacity(0.6)),
            ],
          ),
        ),
      ),
    );
  }
}
