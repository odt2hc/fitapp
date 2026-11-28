# FITAPP — HỒ SƠ BÀN GIAO & TIẾP NỐI DỰ ÁN (`.history`)

> **Hướng dẫn cho AI ở phiên làm việc tiếp theo:**
> Khi người dùng yêu cầu *"đọc folder `.history` và làm tiếp"*, hãy đọc file `README.md` này đầu tiên, kết hợp đọc [2026-11-25_26_session_changelog.md](./2026-11-25_26_session_changelog.md) và **bắt buộc** đọc [/Users/odt2hc/fitapp/FEATURES_REGISTRY.md](../FEATURES_REGISTRY.md) trước/sau mọi chỉnh sửa mã nguồn.

---

## 1. Trạng Thái Hiện Tại Của Dự Án (Cập nhật: 26/11/2026)

| Hạng mục | Trạng thái hiện tại | Ghi chú |
| :--- | :--- | :--- |
| **Thư mục dự án** | `/Users/odt2hc/fitapp` | Flutter (Android Mobile + Web) |
| **Phiên bản APK / OTA đã phát hành gần nhất** | **`v1.6.0+20`** | Đã nâng cấp lên `v1.6.0+20` (`26/11/2026`), đồng bộ Firestore `system_config/app_release` & lưu tại `ota_releases/FitApp-v1.6.0-release.apk` + `~/Downloads/` |
| **Thay đổi mới đã hoàn thiện trong `v1.6.0+20`** | 1. **Trang Danh sách học viên (`ClientDirectoryScreen` & `WeeklyClientCalendarCard`)**: Xoá icon đồng bộ & huy hiệu đám mây trên `AppBar`, thêm **Calendar Tuần hiện tại (`T2 -> CN`)**, sắp xếp ca tập thuần theo lịch/giờ dự kiến (`client_id` cô lập), thêm **Thông báo lịch tập học viên** + phân **màu riêng biệt** cho từng học viên.<br>2. **Luồng Active Workout, Cô lập Đa Học Viên, Thẻ Thu Gọn, Khóa Chỉ Xem Tuần Quá Khứ & Web No-PWA**: Căn chỉnh `getWeekStartDate` về Thứ Hai (`T2`), thêm `isPastWeek`/`isWeekCompleted`/`canCloneFromPreviousWeek`, khóa chỉnh sửa (`readOnly`) cho tuần đã qua & ẩn nút nhân bản khi tuần đã qua/hoàn thành, cô lập cache nghiêm ngặt theo `$clientId/$programId`, nâng cấp `AnimatedInProgressSessionFrame` + `ActiveWorkoutGuardSheet` **4 lựa chọn**, thêm `CollapsibleCompletedSessionCard`, và dọn Service Worker trong `web/index.html` + build `--pwa-strategy=none`.<br>3. **Đồng Bộ Dinh Dưỡng Từ Excel (`Meal`/`Meat`) & Giao Diện Pro Gym Nutrition**: Tự động tách BMR, TDEE, Macro mục tiêu/thực đơn, `goalNote`, và 7 bữa ăn (kể cả bữa Col A trống sau tập) qua `ExcelExportImportService` + `FirestoreService.mealPlanChangeStream`; nâng cấp `MealPlanScreen` với `GymMacroRingCard`, `GymDailyFuelHeader` và `GymMealTimelineCard`.<br>4. **InBody Holographic AI 3D & Tải Ảnh Từ Máy**: Tích hợp mô hình người 3D xoay 360° (`Human3DHologramStage`), đồng hồ đo BMI (`InBodyBmiGaugeCard`), vòng năng lượng (`InBodyEnergyRingCard`), phân tích `Khối nạc / Khối mỡ` + Sparkline (`InBodyCurrentStatusCard`), so sánh tăng tiến (`InBodyProgressComparisonCard`), tải ảnh từ máy & tinh gọn thanh công cụ (không lưu tên file/ảnh). | Đã pass `flutter analyze` (**0 issues**), pass **60/60 tests**, đã build cả `build/web` và Android APK Release `v1.6.0+20`. |
| **Chất lượng mã nguồn** | `flutter analyze` $\rightarrow$ **`No issues found!`** | Toàn bộ **60/60 tests** trong `test/` đều pass 100%; APK Release & Web Release build thành công. |

---

## 2. Quy Tắc Làm Việc Quan Trọng Của Người Dùng (User Preferences)

1. **KHÔNG tự ý xuất APK / tăng version liên tục:**
   - Trong quá trình chỉnh sửa UI/UX và tính năng, **chỉ kiểm tra `flutter analyze`, chạy `flutter test` và build bản Web local (`flutter build web --release --no-wasm-dry-run`)** để người dùng test nhanh tại `http://localhost:8080`.
   - **Chỉ khi người dùng yêu cầu rõ ràng** (ví dụ: *"chuẩn bị bản cập nhật mới"* / *"xuất APK mới"*), mới tăng `version` trong `pubspec.yaml` + `lib/core/constants/app_version.dart`, build APK Release và đẩy lên máy chủ OTA + Firestore.
2. **Bắt buộc tuân thủ Chống Mất Tính Năng (`FEATURES_REGISTRY.md`):**
   - Luôn đọc `/Users/odt2hc/fitapp/FEATURES_REGISTRY.md` trước và sau khi sửa code.
   - Không làm gãy 10 nhóm tính năng cốt lõi (Offline-first, Giáo án & Excel, Thư viện bài tập & nhấn giữ xoá, Active Workout Auto-Save & Resume Banner, Tiến độ 3D + 1RM + Mức tạ theo buổi/nhóm cơ, InBody OCR AI, Smart Reminders, In-App OTA Update & About Modal, Dark Athletic Minimalism không tràn pixel 360px+, và `flutter analyze` = 0 issues).
3. **Tương thích đa nền tảng (Android + Web):**
   - Tuyệt đối không `import 'dart:io';` trực tiếp trong các file dùng chung cho Web; luôn sử dụng conditional import (như `ota_downloader_stub.dart` if `dart.library.io` `ota_downloader_io.dart`).

---

## 3. Đường Dẫn Môi Trường & Lệnh Khởi Động Nhanh Trên Máy Mac Này

### A. Biến môi trường chuẩn
```bash
export JAVA_HOME="/Users/odt2hc/development/jdk17/Contents/Home"
export ANDROID_HOME="/Users/odt2hc/development/android-sdk"
export PATH="$HOME/development/flutter/bin:$PATH"
```

### B. Chạy kiểm tra & Build Web Local để test giao diện (`http://localhost:8080`)
```bash
cd /Users/odt2hc/fitapp
export PATH="$HOME/development/flutter/bin:$PATH"
flutter analyze && flutter test && flutter build web --release --no-wasm-dry-run --pwa-strategy=none

# Khởi động Web Server ở cổng 8080 (nếu chưa chạy):
python3 -m http.server 8080 --bind 0.0.0.0 --directory /Users/odt2hc/fitapp/build/web
```

### C. Khởi động Máy chủ OTA Nội bộ cổng `8089` (phục vụ tải APK trong App trên điện thoại cùng Wi-Fi)
```bash
# Kiểm tra IP LAN hiện tại: ipconfig getifaddr en0 (hiện tại: 192.168.88.228)
python3 /Users/odt2hc/fitapp/serve_ota.py
```
- Điện thoại truy cập trực tiếp hoặc tải ngầm qua `http://192.168.88.228:8089/FitApp-v{VERSION}-release.apk` (hoặc trang web tải nhanh `http://192.168.88.228:8089`).

### D. Quy trình xuất bản cập nhật OTA mới (chỉ chạy khi người dùng yêu cầu)
1. Tăng `version` đồng bộ tại:
   - `pubspec.yaml`
   - `lib/core/constants/app_version.dart`
   - Cập nhật ghi chú phiên bản tại `lib/services/app_update_service.dart`, `lib/widgets/about_app_modal.dart`, `ota_releases/index.html`, và `APK_VERSIONING_GUIDE.md`.
2. Build APK Release:
   ```bash
   cd /Users/odt2hc/fitapp
   export JAVA_HOME="/Users/odt2hc/development/jdk17/Contents/Home"
   export ANDROID_HOME="/Users/odt2hc/development/android-sdk"
   export PATH="$HOME/development/flutter/bin:$PATH"
   flutter build apk --release
   ```
3. Sao chép sang `ota_releases/` (`FitApp-vX.Y.Z-release.apk` & `FitApp-latest.apk`) và `~/Downloads/`, sau đó cập nhật document Firestore `projects/olympicday/databases/(default)/documents/system_config/app_release` (sử dụng OAuth token từ `~/.config/configstore/firebase-tools.json`).

---

## 4. Danh Mục Tài Liệu Lịch Sử Trong `.history/`
- [2026-11-25_26_session_changelog.md](./2026-11-25_26_session_changelog.md) — Chi tiết toàn bộ kiến trúc, thuật toán và danh sách các file đã tạo mới / nâng cấp trong đợt phát triển ngày 25–26/11/2026.
