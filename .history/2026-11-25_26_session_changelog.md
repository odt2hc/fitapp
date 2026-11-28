# NHẬT KÝ KỸ THUẬT CHI TIẾT — PHIÊN LÀM VIỆC 25–26/11/2026

Tài liệu này lưu trữ toàn bộ lịch sử thay đổi kỹ thuật, cấu trúc file và quyết định thiết kế đã hoàn thành để các phiên làm việc tiếp theo nắm bắt ngữ cảnh tức thì mà không cần đọc lại toàn bộ mã nguồn từ đầu.

---

## 1. Khắc Phục Triệt Để Lỗi Crash Cập Nhật Trong App (In-App OTA Update) Trên Android 14/15/16 (Samsung One UI)

### Nguyên nhân gốc rễ
- Các bản APK cũ (`< Build 15`) dùng plugin bên thứ ba `ota_update` gặp xung đột quyền / `FileProvider` trên Android `targetSdk = 36` (One UI), kết hợp máy chủ OTA cổng `:8089` chưa bật và `BuildContext` của `AboutAppModal` / `PopupMenuButton` bị `unmounted` sau `Navigator.pop()`.
- Firebase Hosting gói Spark chặn upload file thực thi `.apk` (`HTTP 400`).

### Giải pháp đã triển khai
- **`android/app/src/main/kotlin/com/fitapp/fitapp/MainActivity.kt`:**
  - Xây dựng `MethodChannel('com.fitapp.fitapp/installer')` gốc bằng Kotlin, bọc `try/catch (Throwable)` toàn diện.
  - Kiểm tra chữ ký ZIP (`PK\x03\x04`) và xác thực cấu trúc gói APK bằng `packageManager.getPackageArchiveInfo(...)` trước khi gọi `Intent.ACTION_VIEW` + `FileProvider` để ngăn chặn crash trình cài đặt hệ thống khi file lỗi/tải dở.
  - Hỗ trợ kiểm tra & mở cài đặt quyền `Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES` (`canRequestPackageInstalls` / `openInstallSettings`).
- **`android/app/proguard-rules.pro` & `android/app/src/main/res/xml/keep.xml`:**
  - Giữ nguyên vẹn `androidx.core.content.FileProvider` và `res/xml/file_paths.xml` khi R8 minify/shrink ở chế độ `--release`.
- **`lib/services/app_update_service.dart`, `lib/services/ota_downloader_io.dart`, `lib/services/ota_downloader_stub.dart`:**
  - Tách downloader bằng conditional import để biên dịch sạch 100% trên cả Android và Web.
  - Tự động lấy root `Navigator` context an toàn (`_resolveSafeContext`), lắng nghe `WidgetsBindingObserver` để tự động tiếp tục tải/cài đặt ngay khi người dùng gạt bật quyền cài đặt và quay lại app.
- **`serve_ota.py` & `ota_releases/index.html`:**
  - Máy chủ HTTP đa luồng chạy cổng `8089` trả đúng `Content-Type: application/vnd.android.package-archive` và `Content-Length` chuẩn xác.

---

## 2. Tab "Tiến Độ" & Mô Hình Cơ Thể Giải Phẫu 3D Xoay 360° + Focus Nhóm Cơ

### Thay đổi tên & Điều hướng
- Đổi toàn bộ nhãn `"Tiến độ 1RM"` thành **`"Tiến độ"`** tại `lib/screens/client_hub_screen.dart`, `lib/screens/progress_analytics_screen.dart`, `lib/screens/weekly_routine_screen.dart`, `lib/screens/active_workout_screen.dart`.
- Nâng cấp thanh điều hướng dưới của `ClientHubScreen` theo chuẩn Dark Athletic Minimalism hiện đại.

### Mô hình 3D Giải phẫu Chân thực (`assets/models/athletic_male_3d.bin` & `lib/widgets/body_3d_viewer.dart`)
- **Dữ liệu Mesh 3D:** Điêu khắc giải phẫu từ base mesh CC0 chuẩn của Blender Studio (`15,602` đỉnh / `31,192` tam giác + `31,080` cạnh tứ giác holographic, hạ góc tay tự nhiên bằng trọng số topo mượt không gãy khớp, kèm quần tập thể thao, cavity AO và pháp tuyến đỉnh mượt). Đóng gói nhị phân `561 KB` tại `assets/models/athletic_male_3d.bin`.
- **Engine Render 3D thời gian thực trên Flutter `Canvas`:**
  - Backface culling + sắp xếp độ sâu $O(N)$ bằng 512-bucket counting sort + render 1 lần qua GPU `Canvas.drawVertices(ui.Vertices.raw(...), BlendMode.dst, Paint())` với nội suy màu Gouraud mượt từng pixel (nhớ gọi `vertices.dispose()`).
  - Đứng trên bệ phát sáng Holographic 3 tầng xoay 360° tự do.
- **8 Icon Nhóm cơ đối xứng 2 bên & Tự động Focus:**
  - Bên trái (Thân trên): `Vai`, `Ngực`, `Lưng`, `Tay`.
  - Bên phải (Thân dưới & Core): `Bụng`, `Mông`, `Đùi`, `Chân`.
  - Mỗi nhóm cơ có **1 màu sắc đặc trưng riêng biệt** (`signatureColor`).
  - **Exclusive Highlight & Camera Focus:** Chỉ duy nhất nhóm cơ đang được chọn mới sáng màu rực rỡ trên cơ thể 3D (các vùng còn lại giữ tông màu kim loại tối đồng nhất); đồng thời camera 3D tự động xoay đúng góc giải phẫu (`focusYaw`) và phóng cận cảnh (`zoom ~1.34x - 1.42x`, `focusY`) trực diện vào vùng cơ đó. Có nút **Toàn thân** (hoặc chạm lại icon đang chọn) để thu nhỏ về `1.0x`.
- **Thẻ Đánh giá Cân bằng `% Thân trên` & `% Thân dưới` (`lib/core/utils/muscle_development_analyzer.dart`):**
  - Tự động tính tỷ lệ phần trăm kích thích giữa **Thân trên** (*Vai, Ngực, Lưng, Tay*) và **Thân dưới** (*Bụng, Mông, Đùi, Chân*), hiển thị thanh đối chiếu trực quan và nhận xét chuyên môn ngay bên dưới mô hình 3D.

---

## 3. Chuẩn Hoá Thống Kê: Set Tạ Cao Nhất (`kg × reps`) & Tuần Đạt Kỷ Lục (Thay Cho Tổng Volume Vĩ Mô)

- **File cập nhật:** `lib/core/utils/muscle_development_analyzer.dart`, `lib/widgets/body_3d_viewer.dart`, `lib/screens/progress_analytics_screen.dart`, `test/muscle_development_test.dart`.
- **Thay đổi logic cốt lõi:**
  - Loại bỏ việc cộng dồn tổng khối lượng tạ vĩ mô (hàng chục/trăm nghìn kg gây khó hình dung thực tế).
  - Trên cả 3 phân khu của màn hình **Tiến độ**:
    1. **Cơ thể 3D (Thẻ chi tiết nhóm cơ & biểu đồ tuần mini):** Hiển thị mức tạ của **Set đi được cao nhất (`kg × reps`)** và **Tuần đạt được (`Tuần X`)**.
    2. **Sức mạnh 1RM & Kỷ lục PR (`Squat`, `Bench`, `Deadlift`):** KPI chính và biểu đồ mặc định hiển thị **Set tạ thực tế cao nhất theo tuần (`kg × reps • Tuần X`)** và mức tăng tạ so với tuần gốc (`+kg`); bảng Kỷ lục PR tính trực tiếp set tạ nặng nhất thực tế đã nâng được + số reps + tuần lập kỷ lục.
    3. **Mức tạ & Sets (Theo buổi tập & Nhóm cơ riêng):** Vẫn giữ nguyên đầy đủ 2 chế độ tách biệt *Theo buổi tập* và *Nhóm cơ riêng*, nhưng hiển thị trực diện **Set tạ nặng nhất (`kg × reps`)**, **Tuần đạt đỉnh (`Tuần X`)** và tổng số sets hoàn thành.

---

## 4. Cải Tiến Trang Danh Sách Học Viên: Xoá Nút Đồng Bộ Thừa, Thêm Calendar Tuần Hiện Tại & Thông Báo Lịch Tập Phân Màu *(Staged sau bản v1.5.0+19)*

- **File tạo mới / cập nhật:**
  - `lib/widgets/weekly_client_calendar_card.dart` *(Mới)*
  - `lib/screens/client_directory_screen.dart`
  - `lib/services/firestore_service.dart`
- **Chi tiết tính năng:**
  1. **Làm gọn `AppBar` trang Danh sách học viên:** Đã xoá `SyncStatusBadge` (đám mây đã đồng bộ) và `IconButton(Icons.sync_rounded)` vì đã có thao tác kéo xuống `RefreshIndicator` để đồng bộ; vẫn giữ nguyên `OfflineBannerWidget` khi mất mạng.
  2. **Calendar gọn trong Tuần hiện tại (`T2 -> CN`):** Chỉ hiển thị duy nhất dải 7 ngày của tuần hiện tại (`T2` đến `CN`) để tối ưu thị giác, không tràn màn hình nhỏ 360px.
  3. **Bảng màu riêng biệt cho từng học viên (`ClientColorPalette`):** Cấp phát 10 màu tương phản cao không trùng lặp, đồng bộ giữa:
     - Các chấm màu dưới từng ngày trên thanh Calendar `T2..CN`.
     - Dải chip tên học viên dưới Calendar (chạm để lọc nhanh lịch của riêng học viên đó).
     - Thanh viền trái, huy hiệu giờ tập và avatar trên từng dòng **Thông báo lịch tập học viên** (kèm nút gửi nhắc nhở Zalo/SMS 1 chạm qua `SmartRemindersModal`).
     - Viền thẻ & vòng Avatar của học viên trong danh sách bên dưới.
  4. **Đồng bộ cache đa học viên trong `FirestoreService`:** Sửa `prefetchClientData` mặc định nạp đúng `'program_strength_phase3'` và tách biệt `_clientSessionsCache['$clientId/$programId']` để nhiều học viên cùng hiển thị chính xác lịch tập riêng trên Calendar trang chủ.

---

## 5. Nâng Cấp Luồng Active Workout, Cô Lập Cache Đa Học Viên, Guard Sheet 4 Lựa Chọn & Bộ Kiểm Thử TDD (`test/active_workout_flow_test.dart`)

- **File mới / cập nhật:**
  - `lib/core/utils/workout_session_helper.dart`
  - `lib/widgets/active_workout_spotlight_card.dart`
  - `lib/widgets/weekly_client_calendar_card.dart`
  - `lib/services/firestore_service.dart` (tách biệt chặt chẽ `_clientSessionsCache['$clientId/$programId']` và thêm các helper `@visibleForTesting`: `seedClientSessionsCacheForTesting`, `clearSessionsCacheForTesting`, `getActiveSessionFromCacheForTesting`, `getActiveProgramCachedSessionsForTesting`, `getAllClientSessionsForTesting`)
  - `lib/screens/client_directory_screen.dart`, `lib/screens/weekly_routine_screen.dart`, `lib/screens/active_workout_screen.dart`
  - `test/active_workout_flow_test.dart` *(Mới — 16 unit & widget tests)*
- **Chi tiết tính năng & sửa lỗi đã kiểm chứng:**
  1. **Cô lập cache nghiêm ngặt theo học viên (`FirestoreService`):** Loại bỏ dùng chung cache phẳng theo `programId`, đảm bảo các học viên có cùng `sessionId` (như `session_w1_s1`) trong cùng `'program_strength_phase3'` hoàn toàn độc lập, không ghi đè lẫn nhau.
  2. **Lịch tuần `WeeklyClientCalendarCard`:** Sắp xếp danh sách nhắc lịch thuần túy theo giờ dự kiến tăng dần và tên học viên, tách bạch hoàn toàn theo dữ liệu từng học viên.
  3. **`WorkoutSessionHelper`:** Tính tuần tập hiện tại (`calculateCurrentTrainingWeek`), phân giải Quick Start (`resolveQuickStart` ưu tiên resume `inProgress`, tới buổi `pending` hôm nay, hoặc tạo buổi mới tuần hiện tại kèm `alternativePendingSession`), phát hiện xung đột buổi đang chạy (`findConflictingActiveSession`), hoàn thành buổi tập an toàn (`completeSessionSafely`), và kiểm tra xóa khi hủy buổi trống (`shouldDeleteOnCancel`).
  4. **UI Spotlight, Khung Đang Tập Ghim Đầu & Guard Sheet 4 Lựa Chọn:**
     - `AnimatedInProgressSessionFrame`: Hiển thị nhãn `'ĐANG TẬP'`, đồng hồ đếm giây trực tiếp, chip `completedSets/totalSets sets`, thanh `LinearProgressIndicator`, và được ghim lên đầu danh sách buổi tập trong `WeeklyRoutineScreen` khi ở cùng tuần (tránh trùng lặp với `ActiveWorkoutSpotlightCard` chỉ hiện khi khác tuần).
     - `ActiveWorkoutGuardSheet`: Nâng cấp lên **4 lựa chọn** (`resumeExisting` — `'TIẾP TỤC BUỔI ĐANG TẬP'`, `completeOldAndStartNew` — `'HOÀN THÀNH & LƯU BUỔI CŨ, TẬP MỚI'`, `cancelOldAndStartNew` — `'HỦY BUỔI ĐANG TẬP & TẬP BUỔI MỚI'` kèm cảnh báo mất toàn bộ dữ liệu đã ghi, và `cancel` — `'QUAY LẠI'`).
     - Sửa lỗi runtime `AssertionError` (`Border.paint`: `"A borderRadius can only be given on borders with uniform colors."`) tại `ActiveWorkoutGuardSheet` (`lib/widgets/active_workout_spotlight_card.dart`) và modal xác nhận Quick Start (`lib/screens/client_directory_screen.dart`), chuyển sang `Border.all(...)` đồng nhất.
  5. **Kiểm thử & Cổng chất lượng:**
     - `flutter analyze` $\rightarrow$ `No issues found!`
     - `flutter test` $\rightarrow$ `34/34` tests pass (`+34: All tests passed!`, gồm 16 tests mới trong `test/active_workout_flow_test.dart`, kiểm tra cô lập trùng ID `session_w1_s1`, `shouldDeleteOnCancel`, viewport hẹp `360×800` không tràn viền và dispose timer/ticker sạch).
     - `flutter build web --release --no-wasm-dry-run` $\rightarrow$ `✓ Built build/web`.

---

## 6. Kiểm Toán Mapping Đa Học Viên, Căn Tuần Thứ Hai, Cô Lập UI Hub/Tab & Dọn Service Worker Web

- **File cập nhật / mở rộng kiểm thử:**
  - `lib/core/utils/workout_session_helper.dart`
  - `lib/services/firestore_service.dart` (`_getAllClientTaggedSessionsAcrossAllClients`, `getAllClientTaggedSessionsAcrossAllClients`, `getAllClientTaggedSessionsForTesting`)
  - `lib/screens/exercise_library_screen.dart`
  - `lib/screens/client_hub_screen.dart`, `lib/screens/weekly_routine_screen.dart`, `lib/screens/progress_analytics_screen.dart`, `lib/screens/biometrics_dashboard_screen.dart`, `lib/screens/meal_plan_screen.dart`
  - `web/index.html`
  - `test/active_workout_flow_test.dart` *(Mở rộng lên 19 unit & widget tests)*
- **Chi tiết thay đổi đã kiểm chứng:**
  1. **Căn tuần theo Thứ Hai (`T2`) & kiểm tra ngày quá khứ chính xác (`WorkoutSessionHelper`):**
     - `getWeekStartDate(client, weekNumber)` chuẩn hoá ngày bắt đầu Tuần 1 về Thứ Hai (`normalizedStart.subtract(Duration(days: normalizedStart.weekday - 1))`) kể cả khi `client.startDate` rơi vào giữa tuần (ví dụ Thứ Năm `T5`).
     - `calculateCurrentTrainingWeek` tính `calWeek` theo chênh lệch Thứ Hai đầu tuần (`todayMonday` vs `week1Monday`) và giữ tuần 1 cho tới hết Chủ Nhật trước khi sang Tuần 2 vào Thứ Hai (nếu có buổi tập; trả về `1` khi danh sách rỗng).
     - `isStrictlyBeforeToday(date, {now})` so sánh theo ngày dương lịch địa phương (`00:00` hôm nay), không đánh nhầm buổi trong ngày hôm nay là quá khứ.
  2. **Gắn nhãn `clientId` xuyên suốt & cô lập `didUpdateWidget`:**
     - `FirestoreService.getAllClientTaggedSessionsAcrossAllClients()` trả về `List<({String clientId, WorkoutSession session})>` giữ nguyên `clientId` ngay cả khi các học viên dùng chung `sessionId` (ví dụ `session_w1_s1`), được sử dụng bởi `ExerciseLibraryScreen`.
     - Toàn bộ các màn hình Hub/Tab (`ClientHubScreen`, `WeeklyRoutineScreen`, `ProgressAnalyticsScreen`, `BiometricsDashboardScreen`, `MealPlanScreen`) đều triển khai `didUpdateWidget` để reset state, stream và cache cục bộ khi đổi `client.id` hoặc `programId`.
  3. **Dọn Service Worker Web (`web/index.html` & `--pwa-strategy=none`):**
     - `web/index.html` tự động huỷ đăng ký các Service Worker cũ (`navigator.serviceWorker.getRegistrations()`) và xoá cache `flutter-*` khi tải trang.
  4. **Kiểm thử & Cổng chất lượng (sau đợt chỉnh sửa cuối):**
     - `flutter analyze` $\rightarrow$ `No issues found!` (`1.0s`)
     - `flutter test` $\rightarrow$ `37/37` tests pass (`+37: All tests passed!`, gồm **19** tests trong `test/active_workout_flow_test.dart`: Monday alignment, `isStrictlyBeforeToday`, cross-client `getAllClientTaggedSessionsForTesting` với trùng ID `session_w1_s1`, và 360×800 widget tests)
     - `flutter build web --release --no-wasm-dry-run --pwa-strategy=none` $\rightarrow$ `✓ Built build/web` (`15.6s`, `build/web/flutter_service_worker.js` = `0 bytes`)
     - `http://localhost:8080` $\rightarrow$ HTTP `200`.

---

## 7. Thẻ Buổi Tập Đã Hoàn Thành Thu Gọn / Mở Rộng (`CollapsibleCompletedSessionCard`)

- **File tạo mới / cập nhật:**
  - `lib/widgets/collapsible_completed_session_card.dart` *(Mới)*
  - `lib/screens/weekly_routine_screen.dart` (quản lý `_expandedCompletedSessionIds` và bọc các buổi đã hoàn thành không ở trạng thái `inProgress`)
  - `test/active_workout_flow_test.dart` *(Mở rộng lên 20 unit & widget tests)*
- **Chi tiết tính năng & kiểm chứng:**
  1. **`CollapsibleCompletedSessionCard`:**
     - Trạng thái thu gọn mặc định hiển thị gọn gàng trên 1 hàng: chip thứ (`T2..CN`), `Buổi X`, huy hiệu `ĐÃ TẬP`, tóm tắt `$exerciseCount bài • $totalSets sets • $compactDateLabel` và nút mũi tên `Icons.keyboard_arrow_down_rounded` góc phải (xoay `180°` mượt 220ms khi mở).
     - Khi chạm để mở rộng (`AnimatedSize` 220ms `easeOutCubic`), hiển thị `trailingMenu` và `expandedBody` chi tiết bài tập + nút xem lại.
  2. **Kiểm thử & Cổng chất lượng:**
     - Widget test trên viewport `360×800` xác nhận thu gọn / mở rộng / thu gọn lại với 0 lỗi tràn viền (`FlutterError` = `null`).
     - `flutter analyze` $\rightarrow$ `No issues found!`
     - `flutter test` $\rightarrow$ `38/38` tests pass (`+38: All tests passed!`, gồm 20 tests trong `test/active_workout_flow_test.dart`).
     - `flutter build web --release --no-wasm-dry-run --pwa-strategy=none` $\rightarrow$ `✓ Built build/web`.
     - `http://localhost:8080` $\rightarrow$ HTTP `200`.

---

## 8. Tự Động Đồng Bộ Thực Đơn Excel (`Meal`/`Meat`) & Giao Diện Pro Gym Nutrition (`GymMacroRingCard`, `GymDailyFuelHeader`, `GymMealTimelineCard`)

- **File tạo mới / cập nhật:**
  - `lib/models/meal_plan.dart` (bổ sung `timeLabel`, `category`, `isCompleted`, `goalNote`, `planKcal`, `planCarbsG`, `planProteinG`, `planFatG`, `bmr`, `tdee`, `sourceSheetName`, `inferCategory`)
  - `lib/services/excel_export_import_service.dart` (`parseMealPlanFromExcelBytes`, `_extractMealPlanFromWorkbook`, `_extractFormulaCachedValuesFromBytes` đọc cached `<v>` của ô công thức trong `.xlsx`)
  - `lib/services/firestore_service.dart` (`mealPlanChangeStream` broadcast tự động cập nhật khi import Excel)
  - `lib/widgets/gym_nutrition_widgets.dart` *(Mới)*
  - `lib/screens/meal_plan_screen.dart`, `lib/screens/client_directory_screen.dart`, `lib/screens/weekly_routine_screen.dart`, `lib/widgets/excel_upload_progress_modal.dart`
  - `test/meal_plan_excel_test.dart` *(Mới — 5 unit & widget tests 360×800)*
- **Chi tiết tính năng & sửa lỗi đã kiểm chứng:**
  1. **Parser Excel `Meal` / `Meat` (`ExcelExportImportService`):**
     - Đọc được cả ô công thức Excel (nhờ `_extractFormulaCachedValuesFromBytes`), BMR/TDEE, Macro mục tiêu (`3250 kcal`, `280C / 180P / 150F`), Macro thực tế (`2900 kcal`, `342C / 145P / 71F`), `goalNote`, và toàn bộ 7 bữa ăn bao gồm dòng bữa chính sau tập có cột A để trống.
     - Sửa lỗi trong `lib/services/excel_export_import_service.dart` (dùng `double.tryParse(...) == null` thay cho `_parseDouble(...) == null`) để không làm rơi `goalNote` có chứa chữ số (như `'Mục tiêu 1% trọng lượng mỗi 10 ngày'`).
     - Sửa thứ tự ưu tiên trong `MealItem.inferCategory` (`lib/models/meal_plan.dart`) để `'Bữa chính sau tập'` được phân loại đúng là `'lunch'` (`BỮA CHÍNH`) thay vì `'post_workout'`.
  2. **Giao diện Pro Gym Nutrition (`lib/widgets/gym_nutrition_widgets.dart` & `MealPlanScreen`):**
     - `GymMacroRingCard`: Vòng tròn 3 phân đoạn động (Carbs / Protein / Fat), huy hiệu `BULKING` / `CUTTING` / `MAINTAIN`, BMR/TDEE, `goalNote`, 3 thẻ fuel `g/kg`, dải đối chiếu thực đơn hiện tại, và nút nhập Excel / sửa Macro.
     - `GymDailyFuelHeader` & `GymMealTimelineCard`: Thanh tiến độ `completedMeals/totalMeals bữa đã nạp`, dòng thời gian phân màu theo vai trò (`SÁNG`, `PRE-WORKOUT`, `POST-WORKOUT`, `BỮA CHÍNH`, `TỐI`, `SNACK`), chip `kcal` từng món, và đánh dấu hoàn thành 1 chạm.
  3. **Kiểm thử & Cổng chất lượng:**
     - `test/meal_plan_excel_test.dart` pass **5/5** tests (cả Excel tạo trong bộ nhớ, file thật `Training Log 1  a Tuấn Akari.xlsx`, và widget tests ở `360×800`).
     - `flutter analyze` $\rightarrow$ `No issues found!`
     - `flutter test` $\rightarrow$ `43/43` tests pass (`+43: All tests passed!`).
     - `flutter build web --release --no-wasm-dry-run --pwa-strategy=none` $\rightarrow$ `✓ Built build/web`.
     - `http://localhost:8080` $\rightarrow$ HTTP `200`.

---

## 9. Tải Ảnh InBody, Xem Phóng To & Phân Tích Đánh Giá Hiện Trạng + So Sánh Tăng Tiến Có Điều Kiện

- **File tạo mới / cập nhật:**
  - `lib/core/utils/inbody_analyzer.dart` *(Mới)*
  - `lib/widgets/inbody_analysis_widgets.dart` *(Mới)*
  - `lib/services/inbody_ocr_service.dart` (`analyzeUploadedImageBytes`, `sourceFileName`, `isFromUploadedFile`)
  - `lib/screens/inbody_ocr_scan_screen.dart` (tải file ảnh bằng `FilePickerHelper`, xem trước phóng to bằng `InteractiveViewer`, phân tích trực tiếp qua `InBodyAnalyzer` & hiển thị `InBodyCurrentStatusCard` / `InBodyProgressComparisonCard`)
  - `lib/screens/biometrics_dashboard_screen.dart` (hiển thị `InBodyCurrentStatusCard` và `InBodyProgressComparisonCard` có điều kiện)
  - `test/inbody_analysis_test.dart` *(Mới — 10 unit & widget tests 360×800)*
- **Chi tiết tính năng & kiểm chứng:**
  1. **`InBodyAnalyzer` (`lib/core/utils/inbody_analyzer.dart`):**
     - `evaluateCurrentStatus`: Tính BMI + phân loại (`'Thiếu cân'`, `'Cân đối'`, `'Thừa cân'`, `'Béo phì'`), tỷ lệ cơ SMM% & phân hạng theo giới tính (Nam/Nữ), PBF theo giới tính, mỡ nội tạng (`'An toàn'`, `'Cảnh báo nhẹ'`, `'Nguy cơ cao'`), tiêu đề tổng quan và tối đa 3 khuyến nghị tập luyện/dinh dưỡng cụ thể.
     - `compareProgress`: Trả về `null` khi `previous == null`; khi đã có lần đo trước đó, tính `daysBetween`, `weightDelta`, `smmDelta`, `bodyFatDelta`, `visceralFatDelta`, `scoreDelta`, phân loại xu hướng (`recomp`, `leanBulk`, `fatLoss`, `muscleGain`, `needsAdjustment`, `stable`) và `verdictBadge` (`BODY RECOMP`, `LEAN BULK`, `GIẢM MỠ GIỮ CƠ`, ...).
     - `inferDateFromFileName`: Nhận diện ngày đo từ tên file (`YYYY-MM-DD`, `YYYYMMDD`, `DD-MM-YYYY`), trả về `null` nếu tên file không chứa ngày hợp lệ.
  2. **Tải ảnh InBody & Xem trước phóng to (`InBodyOcrService` & `InBodyOcrScanScreen`):**
     - `InBodyOcrService.analyzeUploadedImageBytes` kiểm tra bytes rỗng (ném `ArgumentError`), tự suy luận ngày từ tên file, và đánh dấu `isFromUploadedFile = true` + `sourceFileName`.
     - Giao diện `InBodyOcrScanScreen` cho phép chọn ảnh phiếu InBody đa nền tảng (Web/Mobile) và phóng to/thu nhỏ xem đối chiếu qua `InteractiveViewer`.
  3. **Kiểm thử & Cổng chất lượng:**
     - `test/inbody_analysis_test.dart` pass **10/10** tests (unit tests `InBodyAnalyzer`, `InBodyOcrService.analyzeUploadedImageBytes`, và widget tests `InBodyCurrentStatusCard` / `InBodyProgressComparisonCard` trên viewport `360×800`).
     - `flutter analyze` $\rightarrow$ `No issues found!`
     - `flutter test` $\rightarrow$ `53/53` tests pass (`+53: All tests passed!`).
     - `flutter build web --release --no-wasm-dry-run --pwa-strategy=none` $\rightarrow$ `✓ Built build/web`.
     - `http://localhost:8080` $\rightarrow$ HTTP `200`.
