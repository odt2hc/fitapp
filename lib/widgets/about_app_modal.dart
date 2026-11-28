import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_version.dart';
import '../services/app_update_service.dart';

/// Modal giới thiệu tổng quan ứng dụng FitApp và nhật ký các tính năng mới
class AboutAppModal extends StatefulWidget {
  const AboutAppModal({super.key});

  /// Hiển thị Modal Giới thiệu về Ứng dụng
  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const AboutAppModal(),
    );
  }

  @override
  State<AboutAppModal> createState() => _AboutAppModalState();
}

class _AboutAppModalState extends State<AboutAppModal> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final maxHeight = mediaQuery.size.height * 0.88;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Thanh kéo (Drag handle)
          const SizedBox(height: 12),
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderCard,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Header: Icon, Tiêu đề, Phiên bản
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.bgInput,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.accentPrimary.withOpacity(0.5), width: 1.5),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    'assets/icon/app_icon.png',
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.fitness_center_rounded,
                      color: AppColors.accentPrimary,
                      size: 28,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Text(
                            'FITAPP COACHING',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w900,
                              color: AppColors.textPrimary,
                              letterSpacing: 0.5,
                            ),
                          ),
                          SizedBox(width: 6),
                          Icon(Icons.verified, color: AppColors.accentPrimary, size: 16),
                        ],
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Hệ thống Quản lý Huấn luyện & Sinh trắc học PT',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textMuted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.accentPrimary.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.accentPrimary.withOpacity(0.3), width: 0.8),
                        ),
                        child: const Text(
                          AppVersion.full,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: AppColors.accentPrimary,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Tab Bar chọn giữa Tính năng cốt lõi và Điểm mới cập nhật
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: AppColors.bgInput,
              borderRadius: BorderRadius.circular(12),
            ),
            child: TabBar(
              controller: _tabController,
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              indicator: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: AppColors.accentPrimary.withOpacity(0.35), width: 1),
              ),
              labelColor: AppColors.accentPrimary,
              unselectedLabelColor: AppColors.textMuted,
              labelStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
              unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
              tabs: const [
                Tab(
                  icon: Icon(Icons.stars_rounded, size: 16),
                  text: 'Tính năng chính',
                ),
                Tab(
                  icon: Icon(Icons.new_releases_rounded, size: 16),
                  text: 'Điểm mới v${AppVersion.versionName}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Nội dung tab
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildCoreFeaturesTab(),
                _buildWhatsNewTab(),
              ],
            ),
          ),

          // Footer Action
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            decoration: const BoxDecoration(
              color: AppColors.bgCard,
              border: Border(top: BorderSide(color: AppColors.borderCard, width: 1)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accentPrimary,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.system_update_rounded, size: 18, color: Colors.black),
                    label: const Text(
                      'KIỂM TRA CẬP NHẬT',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5),
                    ),
                    onPressed: () {
                      final rootCtx = Navigator.of(context, rootNavigator: true).context;
                      Navigator.pop(context);
                      AppUpdateService.checkForUpdate(rootCtx, showNoUpdateMessage: true);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textMuted,
                    side: const BorderSide(color: AppColors.borderCard),
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Đóng', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Tab 1: Tổng quan các tính năng cốt lõi của ứng dụng
  Widget _buildCoreFeaturesTab() {
    const features = [
      _FeatureItem(
        icon: Icons.offline_bolt_rounded,
        iconColor: AppColors.accentPrimary,
        title: 'Động cơ Ngoại tuyến (Offline-First)',
        desc: 'Sử dụng trọn vẹn 100% tính năng kể cả khi phòng tập mất mạng 4G/Wi-Fi. Dữ liệu tự động lưu cục bộ (SQLite) và đồng bộ Cloud ngay khi có sóng.',
      ),
      _FeatureItem(
        icon: Icons.trending_up_rounded,
        iconColor: Color(0xFF10B981),
        title: 'Theo dõi 1RM & Khối lượng (Volume)',
        desc: 'Tự động tính toán 1RM theo chuẩn Epley/Brzycki, đo lường Vận tốc tăng tiến theo tuần (Weekly Velocity), phân tích Volume theo buổi tập và nhóm cơ riêng biệt.',
      ),
      _FeatureItem(
        icon: Icons.assignment_outlined,
        iconColor: AppColors.accentSecondary,
        title: 'Quản lý Giáo án & Học viên chuyên sâu',
        desc: 'Xây dựng lộ trình tập luyện theo chu kỳ (Macrocycle / Mesocycle), hỗ trợ nhập và xuất file Excel (.xlsx) chuẩn HLV thực chiến.',
      ),
      _FeatureItem(
        icon: Icons.document_scanner_rounded,
        iconColor: Color(0xFFFF9800),
        title: 'Sinh trắc học InBody & OCR AI',
        desc: 'Quét ảnh phiếu đo InBody bằng camera/ảnh, tự động bóc tách các chỉ số BMR, TDEE, mỡ nội tạng, khối lượng cơ và chỉ số hiệu suất NME.',
      ),
      _FeatureItem(
        icon: Icons.notifications_active_outlined,
        iconColor: Color(0xFFEAB308),
        title: 'Nhắc nhở Thông minh (Smart Reminders)',
        desc: 'Ghi nhớ khung giờ tập quen thuộc của từng học viên, tinh tế gợi ý Ngày nghỉ phục hồi (Rest Day) thay vì spam thông báo đại trà.',
      ),
      _FeatureItem(
        icon: Icons.menu_book_rounded,
        iconColor: Color(0xFF8B5CF6),
        title: 'Thư viện bài tập tương tác',
        desc: 'Kho bài tập phong phú phân loại theo nhóm cơ, cho phép tìm kiếm nhanh, bổ sung bài tập mới hoặc nhấn giữ để xóa bài tập thừa.',
      ),
    ];

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      itemCount: features.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final f = features[index];
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.bgInput,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.borderCard),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: f.iconColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(f.icon, color: f.iconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      f.title,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      f.desc,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Tab 2: Danh sách các cải tiến và điểm mới trong phiên bản hiện tại
  Widget _buildWhatsNewTab() {
    const updates = [
      _UpdateItem(
        tag: 'MỚI NHẤT',
        tagColor: AppColors.accentSecondary,
        title: 'InBody Holographic AI 3D Xoay 360° & Đồng hồ Sinh trắc học',
        desc: 'Tái sử dụng mô hình giải phẫu 3D xoay 360° trực diện giữa 4 chỉ số cốt lõi, bổ sung đồng hồ đo BMI phát sáng, vòng năng lượng TDEE/BMR, sparkline mỡ cơ thể và tách Khối nạc / Khối mỡ.',
      ),
      _UpdateItem(
        tag: 'INBODY OCR',
        tagColor: Color(0xFF38BDF8),
        title: 'Tải Ảnh Phiếu InBody Từ Máy & So Sánh Tăng Tiến',
        desc: 'Chọn ảnh phiếu InBody sẵn có trên điện thoại để phân tích, so sánh tăng tiến có điều kiện khi đã có lần đo trước, tinh gọn thanh công cụ còn duy nhất nút Camera và không lưu tên file ảnh thừa.',
      ),
      _UpdateItem(
        tag: 'DINH DƯỠNG',
        tagColor: AppColors.accentPrimary,
        title: 'Đồng Bộ Thực Đơn Excel (Meal/Meat) & Giao Diện Pro Gym',
        desc: 'Tự động bóc tách BMR, TDEE, Macro và 7 bữa ăn (kể cả sau tập) từ sheet Meal/Meat trong file Excel với vòng tròn Macro và Timeline bữa ăn.',
      ),
      _UpdateItem(
        tag: 'GIÁO ÁN',
        tagColor: Color(0xFF10B981),
        title: 'Calendar Tuần, Khóa Chỉ Xem Tuần Cũ & Thu Gọn Buổi Đã Tập',
        desc: 'Thêm Calendar tuần (T2–CN) ngoài danh sách học viên, khóa Chỉ xem & ẩn Nhân bản cho các tuần quá khứ, thu gọn thẻ buổi đã tập và bảo vệ buổi tập đang dở.',
      ),
      _UpdateItem(
        tag: 'TRƯỚC ĐÓ',
        tagColor: AppColors.accentPrimary,
        title: 'Mô hình Cơ thể 3D Xoay 360°, Focus Nhóm cơ & Đánh giá Thân trên/dưới',
        desc: 'Mô hình giải phẫu 3D xoay 360° với 8 Icon nhóm cơ hai bên: chỉ nhóm cơ được chọn mới hiện màu riêng biệt và tự động Zoom Focus; bổ sung thẻ đánh giá % Thân trên / % Thân dưới.',
      ),
      _UpdateItem(
        tag: 'PHÂN TÍCH',
        tagColor: Color(0xFF38BDF8),
        title: 'Thống kê Set tạ cao nhất & Tuần lập kỷ lục (PR & Mức tạ)',
        desc: 'Tính chính xác khối lượng tạ của set đi được nặng nhất (kg × reps) và tuần đạt được cho cả Sức mạnh 1RM, Kỷ lục PR (Squat/Bench/Deadlift) và Mức tạ & Sets.',
      ),
      _UpdateItem(
        tag: 'CẬP NHẬT',
        tagColor: AppColors.accentSecondary,
        title: 'Khắc phục triệt để Crash OTA trên Android 14-16 (One UI)',
        desc: 'Nâng cấp trình cài đặt gốc (Native FileProvider + APK Integrity Check), tự động tiếp tục tải sau khi cấp quyền và bảo vệ chống văng ứng dụng tuyệt đối trên Samsung One UI.',
      ),
      _UpdateItem(
        tag: 'QUAN TRỌNG',
        tagColor: AppColors.accentSecondary,
        title: 'Bảo toàn Tiến trình Buổi tập (Anti-Loss Workout State)',
        desc: 'Tự động lưu tức thì mọi mức tạ, số rep và set đã tập. Khi back ra ngoài xem InBody, dinh dưỡng hay đổi học viên, dữ liệu buổi tập KHÔNG bị mất trắng. Banner "Tiếp tục buổi tập" cho phép quay lại tập ngay 1 chạm.',
      ),
      _UpdateItem(
        tag: 'TIỆN ÍCH',
        tagColor: AppColors.accentSecondary,
        title: 'Hộp thoại Cập nhật Chủ động & Tùy chọn "Để sau"',
        desc: 'Thông báo bản mới nhẹ nhàng, cho phép bạn chọn "Cập nhật ngay trong app" hoặc "Để sau" để không làm gián đoạn buổi tập.',
      ),
      _UpdateItem(
        tag: 'SỬA LỖI',
        tagColor: Color(0xFF10B981),
        title: 'Khắc phục triệt để mọi lỗi tràn pixel (Overflow)',
        desc: 'Xử lý dứt điểm lỗi tràn lề phải tại Menu 3 chấm, thẻ Vận tốc tăng tiến 1RM (Weekly Velocity) và thanh thông báo SnackBar khi nạp trước dữ liệu.',
      ),
      _UpdateItem(
        tag: 'GIAO DIỆN',
        tagColor: Color(0xFFFF9800),
        title: 'Bố cục Responsive & Co giãn Thông minh',
        desc: 'Bổ sung BoxConstraints và tự động ngắt dòng linh hoạt, đảm bảo ứng dụng hiển thị vừa vặn hoàn hảo trên mọi kích thước màn hình Android.',
      ),
      _UpdateItem(
        tag: 'DỮ LIỆU',
        tagColor: Color(0xFF8B5CF6),
        title: 'Bảo toàn Dữ liệu 100% khi Cập nhật Đè',
        desc: 'Cơ chế In-place Update đảm bảo toàn bộ hồ sơ học viên, lịch sử buổi tập và chỉ số InBody được duy trì trọn vẹn xuyên suốt các lần nâng cấp.',
      ),
    ];

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      itemCount: updates.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final u = updates[index];
        return Container(
          padding: const EdgeInsets.all(12),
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
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: u.tagColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: u.tagColor.withOpacity(0.3), width: 0.8),
                    ),
                    child: Text(
                      u.tag,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                        color: u.tagColor,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      u.title,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                u.desc,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textMuted,
                  height: 1.4,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FeatureItem {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String desc;

  const _FeatureItem({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.desc,
  });
}

class _UpdateItem {
  final String tag;
  final Color tagColor;
  final String title;
  final String desc;

  const _UpdateItem({
    required this.tag,
    required this.tagColor,
    required this.title,
    required this.desc,
  });
}
