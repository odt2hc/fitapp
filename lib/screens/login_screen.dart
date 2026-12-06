import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_version.dart';
import '../services/app_update_service.dart';
import '../services/auth_service.dart';
import '../widgets/share_profile_modal.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  bool _isSignUp = false;
  bool _isLoading = false;
  String? _errorMessage;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final auth = Provider.of<AuthService>(context, listen: false);
    try {
      if (_isSignUp) {
        await auth.registerPT(
          fullName: _nameCtrl.text,
          email: _emailCtrl.text,
          password: _passCtrl.text,
        );
      } else {
        await auth.signInWithEmailAndPassword(
          email: _emailCtrl.text,
          password: _passCtrl.text,
        );
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceAll(RegExp(r'\[.*?\]'), '').trim();
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final auth = Provider.of<AuthService>(context, listen: false);
    try {
      await auth.signInWithGoogle();
    } catch (e) {
      String msg = e.toString().replaceAll(RegExp(r'\[.*?\]'), '').trim();
      if (msg.contains('sign_in_canceled') || msg.contains('canceled') || msg.contains('cancelled')) {
        msg = '';
      } else if (msg.contains('network_error')) {
        msg = 'Lỗi kết nối mạng khi xác thực Google. Vui lòng kiểm tra WiFi/4G và thử lại.';
      } else if (msg.contains('sign_in_failed') || msg.contains('10:')) {
        msg = 'Google Sign-In chưa được cấp mã định danh SHA-1 trên Firebase Console cho bản build này. Vui lòng dùng Đăng nhập Email hoặc Chế độ trải nghiệm PT.';
      }
      if (mounted && msg.isNotEmpty) {
        setState(() {
          _errorMessage = msg;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo / Title
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.accentPrimary.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.accentPrimary, width: 1.5),
                        ),
                        child: const Icon(
                          Icons.fitness_center_rounded,
                          color: AppColors.accentPrimary,
                          size: 36,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'FITAPP',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.5,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            'TRAINER ENGINE',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 2,
                              color: AppColors.accentPrimary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 36),

                  if (_errorMessage != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: AppColors.statusWarning.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.statusWarning),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(color: AppColors.statusWarning, fontSize: 13),
                      ),
                    ),

                  if (_isSignUp) ...[
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Họ và tên PT',
                        prefixIcon: Icon(Icons.person_outline, color: AppColors.textMuted),
                      ),
                      validator: (val) => val == null || val.isEmpty ? 'Vui lòng nhập họ tên' : null,
                    ),
                    const SizedBox(height: 16),
                  ],

                  TextFormField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email PT',
                      prefixIcon: Icon(Icons.email_outlined, color: AppColors.textMuted),
                    ),
                    validator: (val) => val == null || !val.contains('@') ? 'Email không hợp lệ' : null,
                  ),
                  const SizedBox(height: 16),

                  TextFormField(
                    controller: _passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Mật khẩu',
                      prefixIcon: Icon(Icons.lock_outline, color: AppColors.textMuted),
                    ),
                    validator: (val) => val == null || val.length < 6 ? 'Mật khẩu tối thiểu 6 ký tự' : null,
                  ),
                  const SizedBox(height: 24),

                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _submit,
                      child: _isLoading
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.black),
                            )
                          : Text(_isSignUp ? 'ĐĂNG KÝ TÀI KHOẢN PT' : 'ĐĂNG NHẬP PHÒNG TẬP'),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Divider "HOẶC"
                  const Row(
                    children: [
                      Expanded(child: Divider(color: AppColors.borderCard)),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          'HOẶC TIẾP TỤC VỚI',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                      Expanded(child: Divider(color: AppColors.borderCard)),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Nút Đăng nhập với Google
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textPrimary,
                      backgroundColor: AppColors.bgCard,
                      side: const BorderSide(color: AppColors.borderCard, width: 1.2),
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: Image.network(
                      'https://www.gstatic.com/firebasejs/ui/2.0.0/images/auth/google.svg',
                      width: 20,
                      height: 20,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.g_mobiledata,
                        color: AppColors.textPrimary,
                        size: 26,
                      ),
                    ),
                    label: const Text(
                      'ĐĂNG NHẬP BẰNG GOOGLE',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    onPressed: _isLoading ? null : _signInWithGoogle,
                  ),
                  const SizedBox(height: 12),

                  // Nút Đăng nhập Demo 1 chạm
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.accentPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.flash_on, size: 20, color: AppColors.accentPrimary),
                    label: const Text(
                      'ĐĂNG NHẬP NHANH (CHẾ ĐỘ TRẢI NGHIỆM PT)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    onPressed: () {
                      final auth = Provider.of<AuthService>(context, listen: false);
                      auth.signInWithDemoAccount();
                    },
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.accentSecondary,
                      side: BorderSide(color: AppColors.accentSecondary.withOpacity(0.45)),
                      minimumSize: const Size(double.infinity, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.visibility_rounded, size: 18),
                    label: const Text(
                      'XEM HỒ SƠ BẰNG MÃ CHIA SẺ (CHỈ XEM)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                    ),
                    onPressed: () => EnterShareCodeDialog.show(context),
                  ),
                  const SizedBox(height: 12),

                  TextButton(
                    onPressed: () => setState(() => _isSignUp = !_isSignUp),
                    child: Text(
                      _isSignUp
                          ? 'Đã có tài khoản? Đăng nhập ngay'
                          : 'Chưa có tài khoản PT? Đăng ký mới',
                      style: const TextStyle(color: AppColors.accentSecondary),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: kIsWeb
                        ? Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            child: Text(
                              'FITAPP ${AppVersion.formatted} • Tự động cập nhật trực tuyến',
                              style: TextStyle(
                                color: AppColors.textMuted.withOpacity(0.45),
                                fontSize: 11,
                                letterSpacing: 0.5,
                                fontWeight: FontWeight.w500,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          )
                        : InkWell(
                            onTap: () => AppUpdateService.checkForUpdate(
                              context,
                              showNoUpdateMessage: true,
                            ),
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              child: Text(
                                'FITAPP ${AppVersion.formatted} • Chạm để kiểm tra cập nhật',
                                style: TextStyle(
                                  color: AppColors.textMuted.withOpacity(0.45),
                                  fontSize: 11,
                                  letterSpacing: 0.5,
                                  fontWeight: FontWeight.w500,
                                ),
                                textAlign: TextAlign.center,
                              ),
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
  }
}
