# FITAPP - BẢNG ĐĂNG KÝ TÍNH NĂNG & QUY TRÌNH KIỂM THỬ CHỐNG MẤT TÍNH NĂNG (REGRESSION CHECKLIST)

> [!IMPORTANT]
> **QUY TẮC BẮT BUỘC CHO TRỢ LÝ AI (AI ASSISTANT RULE):**  
> Trước khi hoàn tất bất kỳ chỉnh sửa mã nguồn hoặc bàn giao tính năng mới nào, **BẮT BUỘC PHẢI ĐỌC LẠI FILE NÀY** và đối chiếu danh sách kiểm tra (Regression Checklist) ở Mục II để đảm bảo **100% các tính năng trong quá khứ KHÔNG BỊ MẤT ĐI HOẶC BỊ HỎNG**.

---

## I. DANH MỤC TOÀN BỘ TÍNH NĂNG CỐT LÕI (CORE FEATURES CATALOG)

### 1. Kiến trúc Ngoại tuyến (Offline-First) & Tự động đồng bộ (Cloud Auto-Sync)
- **Hoạt động không cần mạng:** Lưu trữ cục bộ qua SQLite & bộ nhớ đệm `FirestoreService`, duy trì phiên đăng nhập và dữ liệu tức thì 0ms.
- **Đồng bộ hai chiều & Kéo xuống để đồng bộ (Pull-to-Refresh):** Tự động đẩy dữ liệu lên Firebase Firestore khi có kết nối 4G/Wi-Fi, hỗ trợ vuốt kéo xuống để đồng bộ nhanh; `OfflineBannerWidget` tự động cảnh báo khi mất mạng (đã lược bỏ nút sync/đám mây thừa trên AppBar Danh sách học viên để tối ưu không gian).

### 2. Quản lý Học viên, Lịch tập Tuần hiện tại & Giáo án Chu kỳ (Client Directory, Current-Week Calendar & Program)
- **Lịch tập Tuần hiện tại (`T2 -> CN`) & Thông báo lịch tập phân màu:** Hiển thị gọn trong phạm vi 7 ngày của tuần hiện tại để tối ưu thị giác; mỗi học viên được gán một màu nhận diện riêng biệt đồng bộ giữa chấm lịch, thẻ thông báo ca tập và avatar học viên.
- **Thẻ học viên tối giản:** Hiển thị dạng chip gọn gàng (Tuổi • Chiều cao • Mục tiêu), không tràn chữ.
- **Bộ lọc & Phân loại:** Lọc nhanh theo mục tiêu (Tăng sức mạnh & cơ bắp, Tăng cân, Giảm mỡ...).
- **Nhập/Xuất Excel:** Nhập học viên hàng loạt từ file Excel `.xlsx`, tải file template mẫu cho HLV; tự động tách & đồng bộ thực đơn dinh dưỡng từ sheet `Meal` / `Meat` (BMR, TDEE, Macro mục tiêu/thực đơn, `goalNote`, các bữa ăn theo dòng thời gian) vào tab Dinh dưỡng (`MealPlanScreen` với `GymMacroRingCard`, `GymDailyFuelHeader`, `GymMealTimelineCard` và `FirestoreService.mealPlanChangeStream`).
- **Giáo án chu kỳ:** Quản lý lộ trình Macrocycle / Mesocycle / Tuần / Buổi, hỗ trợ nhân bản tuần tập và dời lịch tập linh hoạt.

### 3. Thư viện Bài tập Thực chiến (Exercise Library)
- **Kho bài tập phân loại:** Phân nhóm theo cơ bắp (Chân, Ngực, Lưng, Vai, Tay, Bụng, Toàn thân).
- **Tìm kiếm thông minh:** Tìm kiếm tức thì theo từ khóa không dấu / có dấu.
- **Thêm bài tập mới:** Cho phép HLV tạo bài tập tùy chỉnh vào thư viện.
- **Nhấn giữ (Long-press) để xóa bài tập:** Giữ vào bài tập bất kỳ để mở hộp thoại xác nhận xóa bài tập thừa khỏi thư viện.
- **Theo dõi PR cá nhân:** Ghi nhận mức tạ kỷ lục của từng học viên trên bài tập.

### 4. Buổi tập Thực chiến (Active Workout System)
- **Bộ đếm thời gian thực:** Đếm thời lượng buổi tập tính bằng giây (`elapsedSeconds`), hiển thị dạng `MM:SS` hoặc `HH:MM:SS`.
- **Thanh đếm ngược nghỉ ngơi (RestTimerBar):** Tự động kích hoạt đếm ngược 60s/90s khi hoàn thành một set tập.
- **Thao tác set tập trực quan:**
  - Tích chọn hoàn thành set (`isCompleted`).
  - Nút bấm nhanh tinh chỉnh mức tạ (+/- 2.5kg, +/- 5kg) và số rep (+/- 1).
  - Chọn mức gắng sức RPE (@6 -> @10, AMRAP, BW).
- **Linh hoạt bài tập:** Đổi bài tập (Swap) giữ nguyên cấu trúc set và ghost text mức tạ cũ; Thêm bài từ thư viện; Xóa bài tập.
- **Phân bổ Volume thời gian thực:** Thống kê số set của từng nhóm cơ ngay trong buổi tập.

### 5. Bảo toàn Tiến trình Buổi tập (Active Workout State Persistence) *(MỚI)*
- **Tự động lưu tức thì (Auto-Save):** Mọi thao tác tích set, đổi tạ, đổi rep, thêm bài tập đều được lưu ngay vào bộ nhớ máy và đồng bộ Firestore.
- **Bảo lưu khi back ra ngoài:** Khi HLV nhấn back hoặc vuốt màn hình để tra cứu thông tin học viên, InBody hay dinh dưỡng, tiến trình buổi tập KHÔNG bị mất trắng.
- **Hộp thoại Tạm dừng thông minh:** Thông báo dữ liệu đã lưu, cung cấp lựa chọn:
  1. *Tạm dừng & Ra ngoài* (Lưu trạng thái `inProgress` an toàn).
  2. *Tiếp tục buổi tập* (Ở lại màn hình tập).
  3. *Hủy bỏ & Reset buổi tập* (Khôi phục trạng thái chưa tập khi HLV muốn làm lại từ đầu).
- **Banner tiếp tục buổi tập (Resume Banner & Spotlight):** Hiển thị `ActiveWorkoutSpotlightCard` (với đồng hồ trực tiếp, nút `TIẾP TỤC TẬP NGAY`, và nút nhảy tuần `Tới Tuần X` khi khác tuần), khung viền nổi bật `AnimatedInProgressSessionFrame` (`ĐANG TẬP`, đồng hồ trực tiếp, số sets & thanh tiến độ, ghim lên đầu tuần đang xem trên `WeeklyRoutineScreen`), cùng hộp thoại bảo vệ 4 lựa chọn `ActiveWorkoutGuardSheet` (tiếp tục, hoàn thành & lưu buổi cũ, hủy buổi đang tập kèm cảnh báo mất dữ liệu, quay lại) ngăn mở trùng buổi mới làm mất tiến độ buổi đang tập (`WorkoutSessionHelper` & cache cô lập chặt chẽ theo `$clientId/$programId` trong `FirestoreService`).
- **Duy trì thời gian tập chính xác:** Lưu và khôi phục đúng thời lượng buổi tập đã trôi qua.

### 6. Theo dõi Tiến độ, Mô hình Cơ thể 3D Xoay 360° & Phân tích Mức tạ Set cao nhất (Progress & 3D Anatomy)
- **Tab "Tiến độ" tinh gọn 3 phân khu:** Chuyển đổi mượt mà giữa *Cơ thể 3D*, *Sức mạnh 1RM* và *Mức tạ & Sets*, loại bỏ thông tin rườm rà.
- **Mô hình Cơ thể 3D Giải phẫu Chân thực Xoay 360° & Focus Nhóm cơ:** Mô hình người thể hình điêu khắc 3D mượt mà đứng trên bệ phát sáng Holographic 3 tầng, đặt đối xứng 8 Icon nhóm cơ (*Vai, Ngực, Lưng, Tay | Bụng, Mông, Đùi, Chân*) hai bên với 8 màu sắc riêng biệt; **chỉ nhóm cơ đang được chọn mới sáng màu và camera tự động xoay + zoom focus trực diện vào vùng cơ đó**.
- **Thẻ Đánh giá Cân bằng Thân trên & Thân dưới:** Tự động tính tỷ lệ **% Thân trên** (*Vai, Ngực, Lưng, Tay*) và **% Thân dưới** (*Bụng, Mông, Đùi, Chân*) kèm nhận xét cân đối giải phẫu.
- **Thống kê Set tạ cao nhất & Tuần đạt được (Thay thế tổng Volume vĩ mô):** Ghi nhận chính xác mức tạ của set đi được nặng nhất (`kg × reps`) và tuần đạt kỷ lục (`Tuần X`) cho cả *Sức mạnh 1RM*, *Kỷ lục PR (Squat / Bench / Deadlift)* và *Mức tạ & Sets*.
- **Công thức 1RM chuẩn hóa & Phân tích độc lập:** Tự động tính 1RM theo Epley & Brzycki, hỗ trợ xem chi tiết theo **Buổi tập** hoặc theo **Nhóm cơ riêng biệt** với biểu đồ FlChart trực quan.

### 7. Sinh trắc học InBody & OCR AI (Biometrics & AI Scanner)
- **Quét & tải file ảnh InBody:** Chụp từ camera hoặc tải file ảnh phiếu InBody trực tiếp từ máy (`FilePickerHelper`, `InBodyOcrService.analyzeUploadedImageBytes`, tự suy luận ngày đo từ tên file qua `InBodyAnalyzer.inferDateFromFileName`) kèm trình xem phóng to `InteractiveViewer` để đối chiếu số liệu.
- **Bóc tách AI & Đánh giá Hiện trạng:** Tự động đọc Cân nặng, Khối lượng cơ SMM, Mỡ BFM, Tỷ lệ PBF, BMR, TDEE, Mỡ nội tạng VFL, Điểm InBody; hiển thị thẻ `InBodyCurrentStatusCard` đánh giá BMI, SMM%, PBF theo giới tính, mức mỡ nội tạng và khuyến nghị tập luyện/dinh dưỡng.
- **So sánh Tăng tiến Có Điều Kiện:** Khi đã có lần đo trước đó, `InBodyAnalyzer.compareProgress` & `InBodyProgressComparisonCard` tự động tính delta Cân nặng, SMM, PBF, Mỡ nội tạng, Điểm InBody và nhận định xu hướng (`BODY RECOMP`, `LEAN BULK`, `GIẢM MỠ GIỮ CƠ`, ...); ẩn gọn khi mới chỉ có 1 lần đo.

### 8. Nhắc nhở Thông minh (Smart Reminders)
- **Nhận diện thói quen:** Ghi nhận khung giờ tập ưa thích của từng học viên.
- **Gợi ý Ngày nghỉ (Rest Day):** Tinh tế gợi ý nghỉ ngơi phục hồi khi học viên đã tập liên tục nhiều ngày.
- **Cảnh báo gián đoạn:** Nhắc nhở HLV khi học viên nghỉ quá 3 ngày.

### 9. Cập nhật Tự động Trong App (In-App OTA Update) & Giới thiệu (About)
- **Cập nhật trực tiếp 100% trong app:** Tải ngầm từ máy chủ OTA (`downloadUrl` cấu hình động trên Firestore / LAN OTA Server `:8089`) với tiến trình MB/% trực quan, không cần mở trình duyệt thủ công.
- **Trình cài đặt Android gốc an toàn tuyệt đối (`MainActivity` + `FileProvider`):** Bắt toàn bộ `Throwable`, kiểm tra chữ ký ZIP & cấu trúc gói APK (`getPackageArchiveInfo`) trước khi mở `PackageInstaller`, tuyệt đối không crash trên Android 14/15/16 (Samsung One UI).
- **Kiểm tra quyền cài đặt & Tự động tiếp tục:** Nhận diện quyền `REQUEST_INSTALL_PACKAGES` và tự động tiếp tục tải/cài đặt ngay khi quay lại từ màn hình Cài đặt hệ thống.
- **Hộp thoại About FitApp:** Truy cập qua menu 3 chấm hoặc chạm dòng phiên bản, hiển thị 2 tab: *Tính năng chính* & *Điểm mới*, nút *Kiểm tra cập nhật* hoạt động ổn định với root `BuildContext`.

### 10. Tiêu chuẩn Giao diện & Trải nghiệm (UI/UX Standards)
- **Dark Athletic Minimalism:** Tông nền đen sâu (`#0D0D0D`, `#161616`), điểm nhấn Neon Volt (`#CCFF00`) và Cyber Orange (`#FF9426`).
- **Không tràn viền (Zero-Overflow):** Tuyệt đối không để xảy ra lỗi tràn pixel đỏ vàng (`A RenderFlex overflowed by X pixels`) trên các màn hình di động nhỏ (360px - 412px).
- **Menu an toàn:** Mọi `PopupMenuButton` luôn có `constraints: BoxConstraints(minWidth: ..., maxWidth: ...)`.

---

## II. DANH SÁCH KIỂM THỬ TRƯỚC KHI BÀN GIAO (PRE-RELEASE REGRESSION CHECKLIST)

Mỗi khi hoàn thành một yêu cầu hoặc chỉnh sửa mã nguồn, **BẮT BUỘC PHẢI DUYỆT QUA 10 ĐIỂM SAU**:

- [ ] **1. Offline Mode:** App có hoạt động mượt mà khi ngắt kết nối mạng không? Cache SQLite có lưu và nạp đúng không?
- [ ] **2. Buổi tập (Active Workout):** Khi đang trong buổi tập, nếu back ra ngoài xem InBody/học viên khác thì dữ liệu có bị mất không? Bấm "Tiếp tục" có quay lại đúng các set/mức tạ đã tập không?
- [ ] **3. Thư viện bài tập:** Nhấn giữ vào bài tập có hiện popup xác nhận xóa không? Tìm kiếm và thêm bài tập mới có chạy chuẩn không?
- [ ] **4. Tiến độ 1RM & Volume:** Tính toán Volume theo buổi tập và nhóm cơ có hiển thị chính xác không? Biểu đồ 1RM có hoạt động tốt không?
- [ ] **5. InBody & OCR AI:** Chức năng quét InBody và lưu số đo sinh trắc có hoạt động không?
- [ ] **6. Excel Import/Export:** Nạp file mẫu và nhập học viên từ Excel có bị lỗi format không?
- [ ] **7. Nhắc nhở thông minh:** Các thẻ gợi ý ngày nghỉ phục hồi và khung giờ tập có hiển thị đúng không?
- [ ] **8. In-App Update & About:** Menu 3 chấm có mục "Giới thiệu ứng dụng" và "Kiểm tra cập nhật" không? Quá trình tải OTA có bị crash không?
- [ ] **9. Hiển thị UI Responsive:** Có bị tràn pixel đỏ vàng ở bất kỳ màn hình nào không (đặc biệt tại menu 3 chấm, thẻ học viên, thẻ vận tốc 1RM)?
- [ ] **10. Flutter Analyze:** Chạy `flutter analyze` có đạt kết quả **0 issues (No issues found!)** không?
