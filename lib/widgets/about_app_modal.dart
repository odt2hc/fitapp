import 'package:flutter/foundation.dart';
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
                          Flexible(
                            child: Text(
                              'FITAPP COACHING',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w900,
                                color: AppColors.textPrimary,
                                letterSpacing: 0.5,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          SizedBox(width: 6),
                          Icon(Icons.verified, color: AppColors.accentPrimary, size: 16),
                        ],
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Huấn luyện 3D • Khoa học Tập luyện • InBody AI & Dinh dưỡng',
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
                if (kIsWeb)
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                      decoration: BoxDecoration(
                        color: const Color(0xFF38BDF8).withOpacity(0.10),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFF38BDF8).withOpacity(0.32),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.cloud_done_rounded,
                            size: 17,
                            color: Color(0xFF38BDF8),
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Tự động cập nhật trực tuyến',
                              style: TextStyle(
                                color: Color(0xFF7DD3FC),
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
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
        icon: Icons.psychology_rounded,
        iconColor: AppColors.accentPrimary,
        badge: 'MỚI',
        title: 'Khoa học Tập luyện 3 Trụ Cột',
        desc: 'Tab Hiệu suất phân tích Progressive Overload (mục tiêu buổi tới), Compensation Tracking (cân bằng Đẩy/Kéo – Trên/Dưới & cảnh báo ego-lift) và Fatigue Management (ACWR, mật độ RPE cao, điểm Sẵn sàng & Deload).',
      ),
      _FeatureItem(
        icon: Icons.hub_rounded,
        iconColor: AppColors.accentSecondary,
        badge: 'MỚI',
        title: 'Tương quan Chéo Tập luyện × InBody AI 3D',
        desc: 'Mô hình giải phẫu Holographic 3D xoay 360°, quét/tải ảnh InBody, tự động phân loại Tăng cơ sạch / Thích nghi thần kinh / Quá tải dị hóa và đề xuất Calo/ngày theo chu kỳ tải.',
      ),
      _FeatureItem(
        icon: Icons.auto_fix_high_rounded,
        iconColor: Color(0xFF38BDF8),
        badge: 'MỚI',
        title: 'Chuẩn hóa Tên Bài Tập & Import Excel Thông Minh',
        desc: 'Tự động dịch tên bài viết tắt từ file Excel (RDL, BSS, HB ATG Squat, DL, Tricept, Inc bb bsmith...) sang tên đầy đủ hoàn chỉnh và khử trùng lặp xuyên suốt Thư viện, Picker & Tiến độ.',
      ),
      _FeatureItem(
        icon: Icons.accessibility_new_rounded,
        iconColor: Color(0xFF10B981),
        title: 'Mô hình Cơ thể 3D, Sức mạnh 1RM & Kỷ lục PR',
        desc: 'Xoay 360° Focus từng nhóm cơ, theo dõi Set tạ cao nhất theo tuần, 1RM Epley/Brzycki, Vận tốc tăng tiến và Kỷ lục cá nhân Squat / Bench / Deadlift.',
      ),
      _FeatureItem(
        icon: Icons.restaurant_menu_rounded,
        iconColor: Color(0xFFFF9800),
        title: 'Thực đơn Dinh dưỡng Pro Gym (Meal/Meat)',
        desc: 'Tự động bóc tách BMR, TDEE, Macro và 7 bữa ăn (kể cả sau tập) từ sheet Meal/Meat trong file Excel với vòng tròn Macro và Timeline bữa ăn.',
      ),
      _FeatureItem(
        icon: Icons.calendar_month_rounded,
        iconColor: Color(0xFF8B5CF6),
        title: 'Calendar Tuần, Khóa Chỉ Xem Tuần Cũ & Anti-Loss',
        desc: 'Lịch tập tuần T2–CN trực quan đa học viên, khóa Chỉ xem cho các tuần quá khứ, tự động lưu tức thì buổi tập đang diễn ra & khôi phục 1 chạm.',
      ),
      _FeatureItem(
        icon: Icons.offline_bolt_rounded,
        iconColor: Color(0xFFEAB308),
        title: 'Động cơ Ngoại tuyến (Offline-First) & Cập nhật OTA',
        desc: 'Hoạt động 100% không cần mạng trong phòng tập, tự động đồng bộ Cloud khi có sóng và cập nhật phiên bản mới trực tiếp ngay trong ứng dụng.',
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
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            f.title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (f.badge != null) ...[
                          const SizedBox(width: 6),
                          Flexible(
                            flex: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: f.iconColor.withOpacity(0.16),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: f.iconColor.withOpacity(0.4),
                                  width: 0.8,
                                ),
                              ),
                              child: Text(
                                f.badge!,
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                  color: f.iconColor,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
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
        tag: 'LỊCH SỬ',
        tagColor: AppColors.accentPrimary,
        title: 'Lưu Toàn Bộ Thay Đổi Cân Nặng & InBody Vào Lịch Sử',
        desc: 'Mỗi lần cập nhật cân nặng nhanh, nhập phiếu InBody, quét AI OCR hoặc chỉnh sửa cân nặng trong hồ sơ học viên đều tự động tạo mốc mới theo giờ thực (không ghi đè bản ghi cũ), lưu dự phòng cục bộ và hiển thị nhật ký thay đổi chi tiết.',
      ),
      _UpdateItem(
        tag: 'INBODY + TẠ',
        tagColor: AppColors.accentPrimary,
        title: 'Cập nhật Cân nặng InBody, Lịch sử Biến động & Gợi ý Tạ theo Cân nặng',
        desc: 'Cập nhật cân nặng nhanh 1 chạm ngay trong tab InBody, lưu lịch sử biến động (+/- kg) qua từng lần cân và tự động quy đổi mức tạ gợi ý & trần an toàn theo sự thay đổi cân nặng.',
      ),
      _UpdateItem(
        tag: 'AUTO WEB',
        tagColor: Color(0xFF38BDF8),
        title: 'Tự động Cập nhật Phiên bản Web (Không cần kiểm tra thủ công)',
        desc: 'Bản Web (fitapp-pt.web.app) tự động phát hiện bản phát hành mới qua thời gian thực, tự xóa cache cũ và làm mới lên bản mới nhất mà không cần bấm kiểm tra cập nhật.',
      ),
      _UpdateItem(
        tag: 'S&C AI',
        tagColor: AppColors.accentPrimary,
        title: 'Nắm bắt Mức Tạ & Chuẩn Trần An Toàn Theo Cơ Thể',
        desc: 'Phân tách Progressive Overload cho bài đa khớp chủ lực (Squat, RDL, DL, Bench, Row) vs Double Progression bài cô lập; tính trần tạ an toàn từ Cân nặng, InBody (% Mỡ & SMM), Tuổi & Tiền sử chấn thương, cảnh báo vượt trần phòng chấn thương.',
      ),
      _UpdateItem(
        tag: 'CHIA SẺ',
        tagColor: AppColors.accentSecondary,
        title: 'Chia sẻ Hồ sơ (Profile) Chế độ Chỉ Xem — Không thể chỉnh sửa',
        desc: 'Tạo mã chia sẻ FIT-XXXXXX hoặc link Web (fitapp-pt.web.app/?share=...) để gửi đồng nghiệp/học viên xem giáo án, InBody, dinh dưỡng & tiến độ; bảo vệ 2 lớp UI + Firestore Rules và cho phép thu hồi link tức thì.',
      ),
      _UpdateItem(
        tag: 'GỢI Ý AI',
        tagColor: AppColors.accentPrimary,
        title: 'Gợi ý Bài Tiếp Theo, Combo Thân Trên/Dưới & Chuỗi Superset',
        desc: 'Tự động tính toán thể trạng để tránh lặp nhóm cơ đang mỏi (trong buổi và buổi kế trước), đồng thời cân bằng Thân trên–Thân dưới và Mặt trước–Mặt sau ngay khi thêm bài tập vào buổi.',
      ),
      _UpdateItem(
        tag: 'WEB 24/7',
        tagColor: Color(0xFF38BDF8),
        title: 'Phiên bản Website Trực Tuyến Tại fitapp-pt.web.app',
        desc: 'Truy cập FitApp trên máy tính hoặc điện thoại qua https://fitapp-pt.web.app 24/7, đồng bộ trực tiếp giáo án, buổi tập và InBody với App Android qua Firestore.',
      ),
      _UpdateItem(
        tag: 'CLOUD OTA',
        tagColor: AppColors.statusSuccess,
        title: 'Cập nhật Online 24/7 qua Cloud HTTPS (Không cần máy local)',
        desc: 'Chuyển máy chủ phân phối APK lên GitHub Releases 24/7 HTTPS (github.com/odt2hc/fitapp/releases) kèm truyền tải identity giữ nguyên % tiến độ — cập nhật mọi lúc qua Wi-Fi hoặc 4G/5G.',
      ),
      _UpdateItem(
        tag: 'OVERLOAD',
        tagColor: AppColors.accentPrimary,
        title: 'Tab Hiệu suất: Progressive Overload & Mục tiêu buổi tới',
        desc: 'Tự động theo dõi tăng tiến mức tạ, số rep, volume & e1RM qua từng tuần (Tăng tiến / Chững tải / Sụt tải) và gợi ý mục tiêu buổi tiếp theo (+2.5kg, +1–2 reps hoặc Giữ tạ • Siết form).',
      ),
      _UpdateItem(
        tag: 'BÙ TRỪ',
        tagColor: Color(0xFF38BDF8),
        title: 'Compensation Tracking: Cân bằng Đẩy/Kéo & Cảnh báo Ego-lift',
        desc: 'Đo tỷ lệ sinh cơ học Đẩy/Kéo, Thân trên/dưới, Đùi/Chuỗi sau; tự động phát hiện tăng tạ đột ngột làm rớt rep tại RPE kịch trần hoặc ghi chú đau/lệch từ HLV.',
      ),
      _UpdateItem(
        tag: 'MỆT MỎI',
        tagColor: Color(0xFFFF9800),
        title: 'Fatigue Management: Phổ tải ACWR, Điểm Sẵn sàng & Deload',
        desc: 'Tính tỷ lệ tải Cấp/Mạn (ACWR vùng tối ưu 0.8–1.3), mật độ set RPE >= 9 và chuỗi tuần tập nặng liên tiếp để tính điểm Sẵn sàng (0–100) kèm cảnh báo tuần Deload.',
      ),
      _UpdateItem(
        tag: 'INBODY × TẬP',
        tagColor: AppColors.accentSecondary,
        title: 'Tương quan Chéo Tập luyện × InBody & Cầu nối Tab 3D / 1RM / Sets',
        desc: 'Kết nối Overload & Fatigue trực tiếp lên màn hình InBody để phân loại Tăng cơ sạch, Thích nghi thần kinh hay Quá tải dị hóa; đề xuất Calo/ngày & gắn dải cảnh báo ngay trên tab 3D, 1RM và Sets.',
      ),
      _UpdateItem(
        tag: 'EXCEL AI',
        tagColor: Color(0xFF10B981),
        title: 'Chuẩn hóa Tên Bài Tập Đầy Đủ & Chống Trùng Lặp Toàn App',
        desc: 'Tự động mở rộng chữ viết tắt và sửa lỗi gõ khi đọc file Excel (RDL → Romanian Deadlift, BSS → Bulgarian Split Squat, HB ATG Squat → High Bar Deep Squat...), đồng thời gộp các biến thể trùng nhau ở Thư viện, Picker & Tiến độ.',
      ),
      _UpdateItem(
        tag: 'v1.6.0',
        tagColor: Color(0xFF38BDF8),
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
                      maxLines: 2,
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
  final String? badge;
  final String title;
  final String desc;

  const _FeatureItem({
    required this.icon,
    required this.iconColor,
    this.badge,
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
