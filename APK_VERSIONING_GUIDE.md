# 🏷️ QUY ƯỚC ĐẶT TÊN & QUẢN LÝ PHIÊN BẢN APK (FITAPP)

Tài liệu này định nghĩa quy chuẩn đặt tên file APK, cấu trúc phiên bản (Semantic Versioning) và cơ chế nâng cấp ứng dụng trên điện thoại Android (đặc biệt là Samsung Galaxy S25 Ultra).

---

## 1. Cấu Trúc Đặt Tên File APK Chuẩn (Naming Convention)

Để dễ dàng phân biệt giữa **bản mới** và **bản cũ** ngay khi nhìn vào tên tệp tin, FITAPP áp dụng 2 quy chuẩn đặt tên:

### A. Tên rút gọn (Khuyên dùng khi gửi cho người dùng / HLV)
```text
FitApp-v{MAJOR}.{MINOR}.{PATCH}-release.apk
```
* **Ví dụ**:
  - `FitApp-v1.0.0-release.apk` (Bản xuất xưởng đầu tiên)
  - `FitApp-v1.1.0-release.apk` (Bản thêm tính năng Thư Viện Bài Tập)
  - `FitApp-v1.1.1-release.apk` (Bản sửa lỗi nhỏ)

### B. Tên đầy đủ (Khuyên dùng cho lưu trữ & kiểm thử nội bộ)
```text
FitApp-v{MAJOR}.{MINOR}.{PATCH}+{BUILD}_{YYYYMMDD}-release.apk
```
* **Ví dụ**:
  - `FitApp-v1.1.0+2_20261122-release.apk`
* **Ý nghĩa từng thành phần**:
  - `FitApp`: Tên ứng dụng.
  - `v1.1.0`: Phiên bản hiển thị cho người dùng (`versionName`).
  - `+2`: Mã build tăng dần bắt buộc cho Android (`versionCode`).
  - `20261122`: Ngày biên dịch (Năm - Tháng - Ngày).
  - `release`: Đã tối ưu hoá AOT, sẵn sàng cài đặt thực tế.

---

## 2. Ý Nghĩa Của Semantic Versioning (X.Y.Z + BUILD)

Trong file cấu hình [pubspec.yaml](file:///Users/odt2hc/fitapp/pubspec.yaml), phiên bản được khai báo tại dòng:
```yaml
version: 1.1.0+2
```

| Thành phần | Vị trí | Quy tắc tăng số | Ví dụ áp dụng |
| :--- | :---: | :--- | :--- |
| **MAJOR** | **X** . y . z | Tăng khi có thay đổi mang tính cách mạng về kiến trúc, luồng nghiệp vụ hoặc giao diện mới hoàn toàn. | v1.0.0 $\rightarrow$ v2.0.0 |
| **MINOR** | x . **Y** . z | Tăng khi bổ sung **tính năng mới** lớn mà không làm hỏng tính năng cũ. | v1.0.0 $\rightarrow$ v1.1.0 (Thêm Thư Viện Bài Tập) |
| **PATCH** | x . y . **Z** | Tăng khi **sửa lỗi (bug fix)**, vá lỗi tràn màn hình, tối ưu biểu đồ, chỉnh sửa nhỏ. | v1.1.0 $\rightarrow$ v1.1.1 (Sửa lỗi hiển thị) |
| **BUILD NUMBER** | + **N** | **Số nguyên tăng dần (+1, +2, +3...)**. Bắt buộc tăng mỗi lần xuất file APK mới. | `+1` $\rightarrow$ `+2` $\rightarrow$ `+3` |

> [!IMPORTANT]
> **Tại sao BUILD NUMBER (+N) là quan trọng nhất khi cài trên điện thoại?**
> Hệ điều hành Android (One UI 7 trên Samsung S25 Ultra) dựa vào `versionCode` (số sau dấu `+`) để xác định bản cài mới hơn bản cũ.
> - **Khi `versionCode` cao hơn (VD: `+2` so với `+1`)**: Điện thoại tự động hiển thị popup *"Bạn có muốn cập nhật ứng dụng? Dữ liệu hiện có của bạn sẽ không bị mất."* $\rightarrow$ Nâng cấp đè an toàn 100%.
> - **Nếu giữ nguyên `versionCode`**: Android có thể báo lỗi *"Gói cài đặt xung đột với phiên bản hiện có"* hoặc không cho cài đè.

---

## 3. Bảng Lịch Sử Các Phiên Bản Đã Phát Hành (Changelog Matrix)

| Tên File APK | Phiên bản | Ngày xuất | Các thay đổi chính | Trạng thái |
| :--- | :---: | :---: | :--- | :---: |
| [FitApp-v1.0.0-release.apk](file:///Users/odt2hc/Downloads/FitApp-v1.0.0-release.apk) | `1.0.0+1` | 21/11/2026 | • Bản phát hành khởi đầu.<br>• Icon tạ lục giác Neon Volt chuẩn Android Adaptive Icon.<br>• Nạp dữ liệu Excel cơ bản. | *Bản cũ* |
| [FitApp-v1.1.0-release.apk](file:///Users/odt2hc/Downloads/FitApp-v1.1.0-release.apk) | `1.1.0+2` | 22/11/2026 | • **Thư Viện Bài Tập Thực Chiến** (menu 3 chấm).<br>• **Thuật toán tự động học bài tập** từ Excel.<br>• Tối ưu thị giác thẻ học viên (dạng chip `28t • 170cm`).<br>• Sửa lỗi tràn 360px & chuẩn hoá 1RM. | **Bản mới nhất (Khuyên dùng)** |
| [FitApp-v1.1.0+2_20261122-release.apk](file:///Users/odt2hc/Downloads/FitApp-v1.1.0+2_20261122-release.apk) | `1.1.0+2` | 22/11/2026 | • Tệp tin đầy đủ gắn nhãn ngày build phục vụ đối chiếu lưu trữ. | *Bản cũ* |
| [FitApp-v1.5.0-release.apk](file:///Users/odt2hc/Downloads/FitApp-v1.5.0-release.apk) | `1.5.0+19` | 25/11/2026 | • **Mô hình Cơ thể 3D Xoay 360°** điêu khắc giải phẫu + 8 Icon nhóm cơ đối xứng, Zoom Focus vào vùng cơ được chọn.<br>• **Đánh giá % Thân trên & % Thân dưới**.<br>• **Set tạ cao nhất (`kg × reps`) & Tuần đạt được** cho 1RM, PR & Mức tạ.<br>• Cập nhật OTA ổn định trên Android 14-16. | *Bản cũ* |
| [FitApp-v1.6.0-release.apk](file:///Users/odt2hc/Downloads/FitApp-v1.6.0-release.apk) | `1.6.0+20` | 26/11/2026 | • **InBody Holographic AI 3D Xoay 360°**: đồng hồ BMI, vòng năng lượng TDEE/BMR, sparkline mỡ, tách Khối nạc/Khối mỡ.<br>• **Tải ảnh phiếu InBody từ máy** & so sánh tăng tiến có điều kiện; tinh gọn bar & bỏ lưu tên ảnh.<br>• **Thực đơn Excel (`Meal`/`Meat`) & Pro Gym Nutrition UI**.<br>• **Calendar tuần T2–CN, khóa Chỉ xem tuần quá khứ, thẻ thu gọn & bảo vệ buổi đang tập**. | **Bản mới nhất (Khuyên dùng)** |

---

## 4. Quy Trình Xuất Bản APK Phiên Bản Mới

Khi bạn cần xuất một bản APK mới trong tương lai, quy trình chuẩn gồm 3 bước:

### Bước 1: Cập nhật phiên bản trong `pubspec.yaml`
Mở [pubspec.yaml](file:///Users/odt2hc/fitapp/pubspec.yaml) và tăng số version:
```yaml
# Ví dụ bản vá lỗi tiếp theo:
version: 1.1.1+3
```

### Bước 2: Biên dịch APK Release
Chạy lệnh biên dịch tối ưu hoá AOT trong terminal:
```bash
cd /Users/odt2hc/fitapp
export JAVA_HOME="/Users/odt2hc/development/jdk17/Contents/Home"
export ANDROID_HOME="/Users/odt2hc/development/android-sdk"
export PATH="$HOME/development/flutter/bin:$PATH"

flutter build apk --release
```

### Bước 3: Đổi tên theo quy chuẩn và chép vào thư mục Downloads
```bash
# Đặt tên gọn gàng
cp build/app/outputs/flutter-apk/app-release.apk ~/Downloads/FitApp-v1.1.1-release.apk

# Đặt tên đầy đủ kèm mã build và ngày
cp build/app/outputs/flutter-apk/app-release.apk ~/Downloads/FitApp-v1.1.1+3_$(date +%Y%m%d)-release.apk
```

---

## 5. Cập Nhật Trực Tiếp Không Cần Tải Thủ Công (In-App Auto Update)
- Phiên bản đang chạy trên thiết bị được hiển thị mờ ở cuối danh sách học viên và màn hình đăng nhập:
  `FITAPP v1.1.0 (Build 2) • Chạm để kiểm tra cập nhật`
- Người dùng chỉ cần chạm vào dòng này hoặc chọn **"Kiểm tra cập nhật"** trong menu 3 chấm để tải và cài đè tự động.
- Máy chủ Cloud OTA 24/7 hỗ trợ download mọi lúc (Wi-Fi/4G/5G): `https://github.com/odt2hc/fitapp/releases/download/v1.7.4/FitApp-v1.7.4-release.apk` (hoặc `https://github.com/odt2hc/fitapp/releases/latest/download/FitApp-latest.apk`).
- Website trực tuyến 24/7: `https://fitapp-pt.web.app`.
