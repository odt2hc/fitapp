import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../models/client.dart';
import '../models/shared_profile.dart';
import '../screens/client_hub_screen.dart';
import '../services/firestore_service.dart';
import '../services/profile_share_service.dart';

/// Modal dành cho chủ hồ sơ tạo mã/link chia sẻ CHỈ XEM, đồng bộ dữ liệu mới nhất hoặc thu hồi.
class ShareProfileModal extends StatefulWidget {
  final Client client;
  final String ownerPtId;
  final String ownerName;

  const ShareProfileModal({
    super.key,
    required this.client,
    required this.ownerPtId,
    required this.ownerName,
  });

  static Future<void> show(
    BuildContext context, {
    required Client client,
    required String ownerPtId,
    required String ownerName,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ShareProfileModal(
        client: client,
        ownerPtId: ownerPtId,
        ownerName: ownerName,
      ),
    );
  }

  @override
  State<ShareProfileModal> createState() => _ShareProfileModalState();
}

class _ShareProfileModalState extends State<ShareProfileModal> {
  final ProfileShareService _shareService = ProfileShareService();
  SharedProfileBundle? _bundle;
  bool _isLoading = true;
  bool _isBusy = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _loadExistingShare();
  }

  Future<void> _loadExistingShare() async {
    setState(() {
      _isLoading = true;
      _errorText = null;
    });
    final existing = await _shareService.findExistingShareForClient(
      ownerPtId: widget.ownerPtId,
      clientId: widget.client.id,
    );
    if (mounted) {
      setState(() {
        _bundle = existing;
        _isLoading = false;
      });
    }
  }

  Future<void> _createOrSyncShare() async {
    if (_isBusy) return;
    setState(() {
      _isBusy = true;
      _errorText = null;
    });

    try {
      final firestore = Provider.of<FirestoreService>(context, listen: false);
      final bundle = await _shareService.createOrUpdateShare(
        client: widget.client,
        ownerPtId: widget.ownerPtId,
        ownerName: widget.ownerName,
        firestore: firestore,
        existingShareCode: _bundle?.shareCode,
        existingCreatedAt: _bundle?.createdAt,
      );
      if (mounted) {
        setState(() {
          _bundle = bundle;
          _isBusy = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.bgCard,
            content: Text(
              'Đã cập nhật & sẵn sàng chia sẻ hồ sơ "${widget.client.fullName}" (Chỉ xem)!',
              style: const TextStyle(
                color: AppColors.accentPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _errorText = 'Không thể tạo/đồng bộ liên kết chia sẻ. Vui lòng kiểm tra kết nối mạng.';
        });
      }
    }
  }

  Future<void> _toggleActive(bool nextActive) async {
    final current = _bundle;
    if (current == null || _isBusy) return;
    setState(() => _isBusy = true);
    try {
      await _shareService.setShareActive(
        shareCode: current.shareCode,
        isActive: nextActive,
      );
      if (mounted) {
        setState(() {
          _bundle = SharedProfileBundle(
            shareCode: current.shareCode,
            clientId: current.clientId,
            ownerPtId: current.ownerPtId,
            ownerName: current.ownerName,
            isActive: nextActive,
            createdAt: current.createdAt,
            updatedAt: DateTime.now(),
            client: current.client,
            sessions: current.sessions,
            biometrics: current.biometrics,
            mealPlan: current.mealPlan,
            totalOriginalSessions: current.totalOriginalSessions,
          );
          _isBusy = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _errorText = 'Không thể cập nhật trạng thái chia sẻ.';
        });
      }
    }
  }

  Future<void> _revokeAndDelete() async {
    final current = _bundle;
    if (current == null || _isBusy) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Thu hồi liên kết chia sẻ?',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
        ),
        content: Text(
          'Mã ${current.shareCode} và đường dẫn web cũ sẽ ngừng hoạt động ngay lập tức.',
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('HỦY', style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.statusWarning),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('THU HỒI & XÓA', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    setState(() => _isBusy = true);
    try {
      await _shareService.deleteShare(current.shareCode);
      if (mounted) {
        setState(() {
          _bundle = null;
          _isBusy = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _errorText = 'Lỗi khi thu hồi liên kết.';
        });
      }
    }
  }

  void _copyText(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.bgCard,
        duration: const Duration(seconds: 2),
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: AppColors.accentPrimary, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Đã sao chép $label!',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final updatedStr = _bundle != null
        ? DateFormat('HH:mm • dd/MM/yyyy').format(_bundle!.updatedAt)
        : null;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Material(
        color: AppColors.bgPrimary,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: AppColors.textMuted.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    const Icon(Icons.share_rounded, color: AppColors.accentPrimary, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'CHIA SẺ HỒ SƠ (CHỈ XEM)',
                            style: TextStyle(
                              color: AppColors.accentPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                          Text(
                            widget.client.fullName,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: AppColors.textMuted),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Read-only protection banner
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.accentSecondary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.accentSecondary.withOpacity(0.35)),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.lock_outline_rounded, color: AppColors.accentSecondary, size: 18),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Người nhận chỉ có quyền XEM giáo án, chỉ số InBody, dinh dưỡng & tiến độ — KHÔNG THỂ chỉnh sửa hay xóa dữ liệu gốc của bạn (số điện thoại cá nhân cũng được ẩn).',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (_errorText != null) ...[
                  Text(
                    _errorText!,
                    style: const TextStyle(color: AppColors.statusWarning, fontSize: 12.5),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(
                      child: CircularProgressIndicator(color: AppColors.accentPrimary),
                    ),
                  )
                else if (_bundle == null)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accentPrimary,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: _isBusy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                          )
                        : const Icon(Icons.qr_code_2_rounded, size: 20),
                    label: Text(
                      _isBusy ? 'ĐANG ĐÓNG GÓI HỒ SƠ...' : 'TẠO MÃ & LINK CHIA SẺ (CHỈ XEM)',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                    ),
                    onPressed: _isBusy ? null : _createOrSyncShare,
                  )
                else ...[
                  // Share code display box
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.bgCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _bundle!.isActive
                            ? AppColors.accentPrimary.withOpacity(0.5)
                            : AppColors.borderCard,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'MÃ CHIA SẺ TRONG APP',
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Spacer(),
                            if (updatedStr != null)
                              Text(
                                'Cập nhật: $updatedStr',
                                style: const TextStyle(color: AppColors.textMuted, fontSize: 10),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: SelectableText(
                                _bundle!.shareCode,
                                style: const TextStyle(
                                  color: AppColors.accentPrimary,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.5,
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.accentPrimary,
                                side: BorderSide(color: AppColors.accentPrimary.withOpacity(0.5)),
                              ),
                              icon: const Icon(Icons.copy, size: 15),
                              label: const Text('Copy Mã', style: TextStyle(fontSize: 12)),
                              onPressed: () => _copyText(_bundle!.shareCode, 'mã ${_bundle!.shareCode}'),
                            ),
                          ],
                        ),
                        const Divider(color: AppColors.borderCard, height: 20),
                        const Text(
                          'LINK MỞ TRỰC TIẾP TRÊN WEB (KHÔNG CẦN ĐĂNG NHẬP)',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: SelectableText(
                                _bundle!.shareUrl,
                                style: const TextStyle(
                                  color: AppColors.accentSecondary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: 'Sao chép đường dẫn web',
                              icon: const Icon(Icons.copy_rounded, color: AppColors.accentSecondary, size: 20),
                              onPressed: () => _copyText(_bundle!.shareUrl, 'đường dẫn Web'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accentPrimary,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: const Text(
                      'SAO CHÉP TIN NHẮN GỬI NHANH (ZALO / MESSENGER)',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                    ),
                    onPressed: () => _copyText(
                      ProfileShareService.buildShareMessage(
                        clientName: widget.client.fullName,
                        ownerName: _bundle!.ownerName,
                        shareCode: _bundle!.shareCode,
                      ),
                      'tin nhắn chia sẻ',
                    ),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile.adaptive(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    activeColor: AppColors.accentPrimary,
                    value: _bundle!.isActive,
                    title: const Text(
                      'Cho phép xem qua mã / link',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      _bundle!.isActive
                          ? 'Đang bật (${_bundle!.sessions.length} buổi, ${_bundle!.biometrics.length} bản ghi InBody)'
                          : 'Đang tạm khóa — người khác không thể mở link/mã này',
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
                    ),
                    onChanged: _isBusy ? null : _toggleActive,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.accentSecondary,
                            side: BorderSide(color: AppColors.accentSecondary.withOpacity(0.5)),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                          icon: _isBusy
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.accentSecondary,
                                  ),
                                )
                              : const Icon(Icons.sync_rounded, size: 17),
                          label: const Text(
                            'Cập nhật mới nhất',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                          onPressed: _isBusy ? null : _createOrSyncShare,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.statusWarning,
                            side: BorderSide(color: AppColors.statusWarning.withOpacity(0.5)),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                          icon: const Icon(Icons.link_off_rounded, size: 17),
                          label: const Text(
                            'Thu hồi link',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                          onPressed: _isBusy ? null : _revokeAndDelete,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Hộp thoại nhập mã (FIT-XXXXXX) hoặc dán đường dẫn để mở hồ sơ chia sẻ (Chỉ xem).
class EnterShareCodeDialog extends StatefulWidget {
  final String? viewerId;

  const EnterShareCodeDialog({super.key, this.viewerId});

  static Future<bool?> show(BuildContext context, {String? viewerId}) {
    return showDialog<bool>(
      context: context,
      builder: (_) => EnterShareCodeDialog(viewerId: viewerId),
    );
  }

  @override
  State<EnterShareCodeDialog> createState() => _EnterShareCodeDialogState();
}

class _EnterShareCodeDialogState extends State<EnterShareCodeDialog> {
  final TextEditingController _inputCtrl = TextEditingController();
  final ProfileShareService _shareService = ProfileShareService();
  bool _isLoading = false;
  String? _errorMsg;

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final code = ProfileShareService.extractShareCode(_inputCtrl.text);
    if (code == null) {
      setState(() => _errorMsg = 'Mã không hợp lệ. Vui lòng nhập mã dạng FIT-XXXXXX hoặc dán link.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });

    try {
      final bundle = await _shareService.fetchSharedProfileByCode(code);
      if (bundle == null) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _errorMsg = 'Không tìm thấy hồ sơ cho mã $code hoặc chủ sở hữu đã tạm khóa chia sẻ.';
          });
        }
        return;
      }

      if (widget.viewerId != null && widget.viewerId!.isNotEmpty) {
        await _shareService.saveSharedRef(widget.viewerId!, bundle);
      }

      if (!mounted) return;
      Navigator.pop(context, true);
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
        setState(() {
          _isLoading = false;
          _errorMsg = 'Không thể kết nối máy chủ để tải hồ sơ. Vui lòng thử lại.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.borderCard),
      ),
      title: const Row(
        children: [
          Icon(Icons.visibility_rounded, color: AppColors.accentSecondary, size: 22),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'XEM HỒ SƠ CHIA SẺ',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Dán đường dẫn hoặc nhập mã chia sẻ (VD: FIT-7K9M2X) để mở xem hồ sơ tập luyện, InBody & dinh dưỡng ở chế độ Chỉ xem.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, height: 1.35),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _inputCtrl,
            autofocus: true,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              labelText: 'Mã chia sẻ hoặc Link Web',
              hintText: 'VD: FIT-7K9M2X',
              filled: true,
              fillColor: AppColors.bgInput,
              suffixIcon: IconButton(
                tooltip: 'Dán từ Clipboard',
                icon: const Icon(Icons.paste_rounded, color: AppColors.accentSecondary, size: 18),
                onPressed: () async {
                  final clip = await Clipboard.getData('text/plain');
                  if (clip?.text != null && mounted) {
                    _inputCtrl.text = clip!.text!.trim();
                  }
                },
              ),
            ),
            onSubmitted: (_) => _isLoading ? null : _submit(),
          ),
          if (_errorMsg != null) ...[
            const SizedBox(height: 10),
            Text(
              _errorMsg!,
              style: const TextStyle(color: AppColors.statusWarning, fontSize: 12),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context, false),
          child: const Text('ĐÓNG', style: TextStyle(color: AppColors.textMuted)),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.accentPrimary,
            foregroundColor: Colors.black,
          ),
          icon: _isLoading
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                )
              : const Icon(Icons.open_in_new_rounded, size: 16),
          label: Text(
            _isLoading ? 'ĐANG TẢI...' : 'MỞ XEM (CHỈ XEM)',
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
          ),
          onPressed: _isLoading ? null : _submit,
        ),
      ],
    );
  }
}

/// Màn hình mở trực tiếp khi truy cập đường dẫn Web `https://fitapp-pt.web.app/?share=FIT-XXXXXX`.
class SharedProfileLoaderScreen extends StatefulWidget {
  final String shareCode;
  final VoidCallback onExitToApp;

  const SharedProfileLoaderScreen({
    super.key,
    required this.shareCode,
    required this.onExitToApp,
  });

  @override
  State<SharedProfileLoaderScreen> createState() => _SharedProfileLoaderScreenState();
}

class _SharedProfileLoaderScreenState extends State<SharedProfileLoaderScreen> {
  final ProfileShareService _shareService = ProfileShareService();
  SharedProfileBundle? _bundle;
  bool _isLoading = true;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });
    try {
      final result = await _shareService.fetchSharedProfileByCode(widget.shareCode);
      if (mounted) {
        setState(() {
          _bundle = result;
          _isLoading = false;
          if (result == null) {
            _errorMsg =
                'Liên kết chia sẻ ${widget.shareCode} không tồn tại hoặc đã bị chủ sở hữu thu hồi.';
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMsg = 'Không thể tải hồ sơ được chia sẻ lúc này. Vui lòng thử lại.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.bgPrimary,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: AppColors.accentPrimary),
              SizedBox(height: 16),
              Text(
                'Đang tải hồ sơ chia sẻ (Chế độ Chỉ xem)...',
                style: TextStyle(color: AppColors.textMuted, fontSize: 14),
              ),
            ],
          ),
        ),
      );
    }

    if (_bundle == null || _errorMsg != null) {
      return Scaffold(
        backgroundColor: AppColors.bgPrimary,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.bgCard,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.borderCard),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.link_off_rounded, color: AppColors.statusWarning, size: 48),
                    const SizedBox(height: 14),
                    const Text(
                      'Không thể mở hồ sơ chia sẻ',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _errorMsg ?? 'Liên kết chia sẻ không khả dụng.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 13, height: 1.4),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _load,
                            child: const Text('Thử lại'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.accentPrimary,
                              foregroundColor: Colors.black,
                            ),
                            onPressed: widget.onExitToApp,
                            child: const Text(
                              'Mở FitApp',
                              style: TextStyle(fontWeight: FontWeight.bold),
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
      );
    }

    return ClientHubScreen(
      client: _bundle!.client,
      readOnly: true,
      sharedProfile: _bundle,
      onExitReadOnlyView: widget.onExitToApp,
    );
  }
}
