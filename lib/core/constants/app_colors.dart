import 'package:flutter/material.dart';

/// Design System: "Athletic Dark Minimalism"
/// Bảng màu chuẩn theo đặc tả FITAPP_SPECIFICATION.md
class AppColors {
  // Nền chính (Deep Charcoal)
  static const Color bgPrimary = Color(0xFF0F1115);

  // Nền thẻ bài tập / profile (Slate Dark)
  static const Color bgCard = Color(0xFF1A1D24);

  // Ô nhập liệu tạ, rep
  static const Color bgInput = Color(0xFF262A34);

  // Neon Volt / Electric Lime (Nút chính, tag highlight)
  static const Color accentPrimary = Color(0xFFCCFF00);

  // Hyper Cyan (Chỉ số InBody, Cardio, Rest Timer)
  static const Color accentSecondary = Color(0xFF00E5FF);

  // Emerald Green (Tick hoàn thành set, đạt mục tiêu)
  static const Color statusSuccess = Color(0xFF10B981);

  // Sunset Orange (RPE @9-@10, cảnh báo chấn thương)
  static const Color statusWarning = Color(0xFFFF5722);

  // Red / Danger (Xoá, cảnh báo nguy hiểm, lỗi hệ thống)
  static const Color statusDanger = Color(0xFFEF4444);
  static const Color error = Color(0xFFEF4444);

  // Chữ chính
  static const Color textPrimary = Color(0xFFFFFFFF);

  // Chữ phụ cấp 2 (Silver Gray)
  static const Color textSecondary = Color(0xFFD1D5DB);

  // Chữ phụ, nhãn đơn vị
  static const Color textMuted = Color(0xFF9CA3AF);

  // Đường viền thẻ
  static const Color borderCard = Color(0x14FFFFFF); // rgba(255, 255, 255, 0.08)
}
