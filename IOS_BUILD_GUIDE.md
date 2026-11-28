# HƯỚNG DẪN XUẤT & CÀI FILE FITAPP CHO IPHONE (.IPA) QUA GITHUB ACTIONS

Tài liệu này hướng dẫn cách build file cài đặt iOS (`.ipa`) của **FitApp** trên máy chủ macOS miễn phí của **GitHub Actions** (không cần cài Xcode nặng trên máy Mac cá nhân).

---

## Bước 1: Đưa mã nguồn lên GitHub

Mở Terminal tại `/Users/odt2hc/fitapp` và push code lên repository GitHub riêng tư (**Private**) của bạn:

```bash
cd /Users/odt2hc/fitapp
git init
git add .
git commit -m "Setup FitApp v1.6.0 with iOS workflow"
git branch -M main
git remote add origin https://github.com/<TEN_GITHUB_CUA_BAN>/fitapp.git
git push -u origin main
```

> **Lưu ý:** File `.gitignore` đã tự động loại trừ các file `.apk` / `.ipa` nặng nên quá trình `git push` sẽ diễn ra rất nhanh.

---

## Bước 2: Chạy workflow build `.ipa` trên GitHub Cloud macOS

1. Truy cập repository của bạn trên trình duyệt GitHub → mở tab **Actions**.
2. Ở cột bên trái, chọn workflow **`Build FitApp iOS (.ipa)`**.
3. Nhấn nút **Run workflow** ở bên phải → chọn nhánh `main` → giữ `build_type` là **`unsigned`** → nhấn **Run workflow**.
4. Chờ khoảng **8–12 phút** để GitHub macOS hoàn tất `pod install` và `flutter build ios`.
5. Nhấp vào lượt chạy vừa xong (dấu tick xanh ✅) → cuộn xuống mục **Artifacts** → tải về file **`FitApp-iOS-v1.6.0-unsigned.zip`** (giải nén sẽ được **`FitApp-v1.6.0-unsigned.ipa`**).

---

## Bước 3: Cài `.ipa` lên iPhone (Miễn phí với Apple ID thường)

Bạn có thể cài file `FitApp-v1.6.0-unsigned.ipa` lên iPhone không cần jailbreak bằng **Sideloadly** hoặc **AltStore**:

### Cách A: Dùng Sideloadly (Nhanh nhất trên Mac/Windows)
1. Tải **Sideloadly** tại `https://sideloadly.io/`.
2. Cắm iPhone vào máy Mac qua cáp USB và chọn **Tin cậy (Trust)** trên iPhone.
3. Kéo file `FitApp-v1.6.0-unsigned.ipa` vào cửa sổ Sideloadly, nhập **Apple ID** của bạn → nhấn **Start** để tự động ký chứng chỉ cá nhân 7 ngày và cài thẳng vào iPhone.
4. Trên iPhone, vào **Cài đặt → Cài đặt chung → Quản lý VPN & Thiết bị** → chọn email Apple ID của bạn → nhấn **Tin cậy**.

### Cách B: Dùng AltStore
- Chọn file `.ipa` qua nút `+` trong app **AltStore** trên iPhone (tự gia hạn chứng chỉ qua Wi-Fi cùng máy tính).

---

## Bước 4: Cấu hình Firebase iOS & Ký chính thức (`signed`) (Tùy chọn)

### 1. Thêm cấu hình Firebase iOS chính xác (`GoogleService-Info.plist`)
1. Vào Firebase Console (`olympicday`) → **Project Settings** → **Add app → iOS** với Bundle ID: `com.fitapp.fitapp`.
2. Tải về file `GoogleService-Info.plist` và mã hóa Base64 trên máy Mac:
   ```bash
   base64 -i ~/Downloads/GoogleService-Info.plist | pbcopy
   ```
3. Trên GitHub repo → **Settings → Secrets and variables → Actions → New repository secret**:
   - Name: `GOOGLE_SERVICE_INFO_PLIST_BASE64`
   - Secret: dán chuỗi Base64 vừa copy.

### 2. Build `.ipa` đã ký (`signed`) cho Ad-Hoc / TestFlight (nếu có tài khoản Apple Developer)
Nếu bạn có chứng chỉ Apple Developer, hãy thêm 4 Secrets sau trên GitHub và chọn `build_type = signed` khi chạy **Run workflow**:
- `APPLE_CERTIFICATE_P12_BASE64`: File `.p12` mã hóa Base64
- `APPLE_CERTIFICATE_PASSWORD`: Mật khẩu mở khóa file `.p12`
- `APPLE_PROVISIONING_PROFILE_BASE64`: File `.mobileprovision` mã hóa Base64
- `APPLE_EXPORT_OPTIONS_PLIST_BASE64`: File `ExportOptions.plist` mã hóa Base64
