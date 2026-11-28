# FITAPP - HỆ THỐNG QUẢN LÝ TẬP LUYỆN & HỒ SƠ HỌC VIÊN CHO PT (FITNESS TRAINER)
> **Tài liệu đặc tả kỹ thuật (Software Requirement Specification - SRS), Kiến trúc Cơ sở dữ liệu và Hướng dẫn Triển khai dành cho Antigravity (AGY)**

---

## 1. TỔNG QUAN DỰ ÁN (PROJECT OVERVIEW)

### 1.1. Mục tiêu
Chuyển đổi toàn bộ quy trình ghi chép thủ công từ bảng tính Excel sang ứng dụng di động chuyên nghiệp dành cho Huấn luyện viên cá nhân (PT). Ứng dụng giải quyết bài toán:
- **1 PT quản lý nhiều học viên**: Mỗi học viên là 1 profile độc lập (thông tin cá nhân, chỉ số sinh trắc học, dinh dưỡng, giáo án riêng).
- **Thao tác nhanh 1 chạm khi đứng lớp**: Tối ưu cho môi trường phòng gym (tay ướt mồ hôi, cầm 1 tay, ánh sáng gắt/tối).
- **Tránh sai sót nhập liệu**: Loại bỏ lỗi tự nhảy định dạng ngày tháng vào ô tạ, sai chính tả tên bài tập.
- **Tự động hóa hoàn toàn**: Tự tính BMR, TDEE, tổng hợp Volume theo nhóm cơ (Chân, Ngực, Lưng, Vai...), ước tính 1RM và kỷ lục cá nhân (PR).
- **Hoạt động Offline-First**: Lưu trữ đệm mượt mà ngay cả khi ở phòng gym tầng hầm không có sóng 4G/Wifi; tự đồng bộ khi có mạng.

### 1.2. Tech Stack lựa chọn
- **Mobile Framework**: Flutter (Dart) hoặc React Native (Expo) - khuyến nghị **Flutter**.
- **Backend & Database**: **Firebase**
  - **Firebase Authentication**: Quản lý đăng nhập PT (Email/Password, Google).
  - **Cloud Firestore**: Cơ sở dữ liệu NoSQL thời gian thực, bật Offline Persistence.
  - **Firebase Storage**: Lưu trữ ảnh InBody, ảnh tiến độ (Progress photos), video kỹ thuật.
  - **Firebase Security Rules**: Phân quyền nghiêm ngặt theo `ptId`.

---

## 2. DESIGN SYSTEM: "ATHLETIC DARK MINIMALISM"

Phong cách thiết kế tối giản thể thao nền tối, lấy cảm hứng từ *Whoop, Nike Training Club, Apple Fitness+*.

### 2.1. Bảng màu chuẩn (Color Palette)
```scss
$bg-primary:       #0F1115; // Nền chính (Deep Charcoal)
$bg-card:          #1A1D24; // Nền thẻ bài tập / profile (Slate Dark)
$bg-input:         #262A34; // Ô nhập liệu tạ, rep
$accent-primary:   #CCFF00; // Neon Volt / Electric Lime (Nút chính, tag highlight)
$accent-secondary: #00E5FF; // Hyper Cyan (Chỉ số InBody, Cardio, Rest Timer)
$status-success:   #10B981; // Emerald Green (Tick hoàn thành set, đạt mục tiêu)
$status-warning:   #FF5722; // Sunset Orange (RPE @9-@10, cảnh báo chấn thương)
$text-primary:     #FFFFFF; // Chữ chính
$text-muted:       #9CA3AF; // Chữ phụ, nhãn đơn vị
$border-card:      rgba(255, 255, 255, 0.08);
```

### 2.2. Tiêu chuẩn UI/UX phòng Gym
- **Touch Target**: Tối thiểu 48x48dp cho tất cả các nút bấm tương tác.
- **Typography**: Cỡ chữ hiển thị số tạ (Kg), Reps, Timer từ 16px - 28px in đậm (Bold).
- **Haptic Feedback**: Rung nhẹ máy mỗi khi tick hoàn thành 1 set hoặc khi đồng hồ đếm ngược kết thúc.
- **Màn hình luôn sáng (Keep Screen On)**: Tự động kích hoạt khi đang ở phiên tập luyện trực tiếp (Active Workout).

---

## 3. CẤU TRÚC 11 MÀN HÌNH (SCREEN ARCHITECTURE)

```
[Module 1: Auth & Account]
├── Screen 1: Login / Sign Up Screen
└── Screen 2: Client Directory (Danh sách học viên của PT)

[Module 2: Client Hub & Profiles]
├── Screen 3: Add / Edit Client Profile Screen
│    └── Screen 3.1: Delete & Archive Client Flow (Xóa vĩnh viễn & Lưu trữ tạm ngưng học viên)
├── Screen 4: Biometrics & InBody Dashboard (Theo dõi cân nặng & Tự tính BMR/TDEE)
│    ├── Screen 4.3: InBody AI Camera OCR & Progression Analytics Engine (Quét ảnh phiếu InBody bằng Camera, tự trích xuất chỉ số & Lưu trữ Storage)
│    └── Screen 4.4: Empty State & Vòng đời Dữ liệu (Data Lifecycle & Activation Flow)
└── Screen 5: Macro & Meal Plan Screen (Thực đơn & Phân bổ Calo)

[Module 3: Periodization & Planning (Bottom-Up Workout Engine)]
├── Screen 6: Dynamic Routine & Weekly Overview (Empty State, Thẻ Tuần 1-N, Thêm Tuần [+], Nhân bản tuần)
├── Screen 7: Session Planner & Template Picker (Chọn bài linh hoạt, Áp dụng mẫu Fullbody/Push-Pull-Legs)
└── Screen 8: Active Workout Screen (Màn hình ghi nhật ký trực tiếp, nút Vào tập ngay)

[Module 4: Live Workout & Exercise Library]
└── Screen 9: Exercise Library Modal (Thư viện bài tập theo nhóm cơ, đổi bài nhanh khi kẹt máy)

[Module 5: Post-Workout Analytics & Auto Roll-up]
├── Screen 10: Post-Workout Summary Screen (Tổng kết & Xuất ảnh gửi Zalo, PR Badge)
└── Screen 11: Progress Analytics & Program History (Tự động đúc kết Buổi -> Tuần -> Giáo án lưu trữ)
```

---

## 4. ĐẶC TẢ CHI TIẾT CÁC MÀN HÌNH CỐT LÕI

### 4.0. Mô hình Tạo Giáo Án "Từ Dưới Lên" (Bottom-Up Workout Engine)
Nhằm giải quyết thực tế: **Học viên mới chưa có giáo án cố định, buổi đầu cần test thể lực, và giáo án được hình thành dần từ chính các buổi tập thực tế.**

1. **Trạng thái Học viên Mới (Empty State)**:
   - Khi tạo học viên mới, không bắt buộc phải có giáo án 8 tuần ngay.
   - Màn hình hiển thị 2 nút lựa chọn:
     - `[ 🚀 Bắt đầu Buổi tập Ngay ]`: Mở trực tiếp màn hình tập luyện, cho phép PT thêm bài linh hoạt để khảo sát thể lực/form dáng buổi đầu.
     - `[ 📋 Chọn từ Giáo án Mẫu (Templates) ]`: Áp dụng nhanh các khung sườn: *Full Body (3 buổi/tuần)*, *Upper/Lower (4 buổi/tuần)*, *Push-Pull-Legs (6 buổi/tuần)*. PT có thể đổi bất kỳ bài nào sau khi áp dụng.
2. **Cơ chế Tự Động Gom Nhóm (Auto Roll-up)**:
   - `Buổi tập (Session)`: PT dạy buổi nào lưu buổi đó.
   - `Tuần tập (Week)`: Các buổi tập hoàn thành trong chu kỳ 7 ngày tự động gom thành *Tuần 1, Tuần 2...* và tự tổng hợp Volume nhóm cơ.
   - `Giáo án Tổng thể (Program History)`: Sau 4-8 tuần, hệ thống tự động đóng gói thành 1 *Phase / Khóa tập* để lưu vào hồ sơ xem lại lịch sử tăng tiến.
3. **Cơ chế Nhân Bản Tuần Tăng Tải (Progressive Overload Clone)**:
   - Sang tuần mới, PT chỉ cần bấm `[ ⚡ Nhân bản bài tập từ Tuần trước ]`.
   - Toàn bộ danh mục bài tập được sao chép nguyên vẹn, số tạ và rep tuần trước biến thành **Ghost Text mờ** để PT tiện theo dõi và tăng tạ.
4. **Linh hoạt Thay Đổi Bài Tập Tại Sàn**:
   - Khi thiết bị ở phòng gym bị kẹt/đông người, PT có nút `[ 🔄 Đổi bài tập tương đương ]` (ví dụ: đang chọn *Barbell Bench Press* có thể đổi nhanh sang *Dumbbell Incline Bench Press* hoặc *Chest Press Machine* mà không làm hỏng cấu trúc buổi tập).
   - Nút `[ 💾 Lưu buổi này thành Mẫu (Template) ]` để tái sử dụng cho các học viên khác.

### 4.1. Screen 8: Active Workout Screen (Màn hình Ghi Nhật Ký Trực Tiếp)
- **Header**:
  - Tên học viên + Tên buổi (*VD: Tuấn Akigai - Week 4 Session 1*).
  - Đồng hồ tổng thời gian buổi tập.
  - **Rest Timer Bar**: Nút chọn nhanh [30s] [45s] [60s] [90s] [120s] có thanh đếm lùi và chuông/rung.
  - Thanh tiến độ nhóm cơ thời gian thực (*Chân: 4/7 sets | Ngực: 2/8 sets*).
- **Thẻ bài tập (Exercise Card)**:
  - Tên bài tập chuẩn hóa + Badge nhóm cơ + Badge Superset (VD: `[🔗 SS1]`).
  - Gợi ý mức tạ tuần trước (**Ghost Text**: *65kg x 8r* màu xám mờ).
  - **Bảng Set**: Cột `Set #` | `Cũ` | `Kg` | `Reps` | `RPE` | `Tick Xong`.
  - Nút cộng tạ nhanh: `[+2.5 kg]` `[+5.0 kg]`.
  - Bộ chọn RPE 1 chạm: `[@6]` `[@7]` `[@8]` `[@9]` `[@10]` `[AMRAP]` `[BW]`.
  - Nút `+ Thêm Set`, `+ Thêm Bài Tập`.

### 4.2. Screen 10: Post-Workout Summary (Tổng kết sau buổi)
- Bật lên ngay khi PT nhấn **"Hoàn thành buổi tập"**.
- Tự động thống kê:
  - **Tổng Volume**: $\sum (\text{weight} \times \text{reps})$ (kg).
  - **Tổng Sets / Reps / Thời lượng**.
  - **Huy hiệu Kỷ lục mới (PR)**: Tự động so sánh với các tuần trước.
  - Phân bổ Volume thực tế theo nhóm cơ so với mục tiêu đề ra.
  - Ô đánh giá thể lực: *Năng lượng học viên, Ghi chú kỹ thuật/chấn thương (Check tư thế/Rehab)*.
  - Nút **"Xuất ảnh Infographic chia sẻ"** (tạo file ảnh tỷ lệ 9:16 để gửi qua Zalo/Messenger).

### 4.3. Screen 4.3: InBody AI Camera OCR & Progression Analytics Engine

#### 1. Mục tiêu & Vấn đề giải quyết
- **Thực trạng**: PT tại phòng gym phải tốn 2-3 phút để đọc phiếu in InBody 270/370/770 bằng giấy, sau đó gõ tay từng con số vào app rất dễ nhầm lẫn (cân nặng, % mỡ, cơ xương SMM, mỡ nội tạng).
- **Giải pháp**: Tích hợp Camera AI OCR (sử dụng Gemini Flash / Vision OCR / ML Kit) để quét trực tiếp phiếu giấy InBody. AI tự động trích xuất các thông số chuẩn hóa, tính toán BMR/TDEE tức thì và tự điền vào hồ sơ chỉ với 1 chạm.

#### 2. Kiến trúc & Luồng xử lý (Workflow)
1. **Camera Capture / Upload**:
   - PT nhấn `[ 📸 QUÉT INBODY AI CAMERA OCR ]`.
   - Chọn **Chụp ảnh trực tiếp từ Camera** hoặc **Tải ảnh chụp từ Thư viện**.
   - Hỗ trợ xem trước và crop/căn chỉnh khung phiếu InBody.
2. **AI Vision OCR Extraction Schema**:
   - Sử dụng prompt thị giác chuyên dụng để nhận diện nhãn tiếng Anh / tiếng Hàn / tiếng Việt trên phiếu InBody:
   ```json
   {
     "weightKg": 68.5,
     "skeletalMuscleMassKg": 34.2,
     "bodyFatPercent": 16.8,
     "visceralFatLevel": 4,
     "totalBodyWater": 42.1,
     "inBodyScore": 78,
     "measuredAt": "2026-11-11T09:30:00Z"
   }
   ```
3. **PT Verification & One-Tap Apply**:
   - Hiển thị bảng đối chiếu giữa ảnh chụp và kết quả nhận diện (Confidence Score > 95%).
   - PT có thể chạm sửa nhanh bất kỳ số nào nếu bản in mờ trước khi lưu.
   - Nhấn `[ ÁP DỤNG VÀO HỒ SƠ ]`: Tự động đồng bộ vào Subcollection `clients/{clientId}/biometrics`.
4. **Firebase Storage & Visual Progression History**:
   - Ảnh gốc phiếu InBody được upload lên Firebase Storage: `clients/{clientId}/inbody_scans/{scanId}.jpg`.
   - URL ảnh lưu vào `inBodyImageUrl`.
   - Trên Dashboard, PT và học viên có thể xem lại ảnh gốc phiếu InBody để so sánh trực quan Trước & Sau (Before/After Progression).

### 4.4. Cơ chế Empty State & Vòng đời Dữ liệu (Data Lifecycle)

#### 1. Nguyên tắc Trạng thái Rỗng (Empty State Principles)
- **Tuyệt đối không để màn hình trắng / lỗi trống rỗng**: Mọi màn hình khi học viên mới tạo hoặc chưa có dữ liệu bắt buộc phải hiển thị giao diện hướng dẫn hành vi (Onboarding / Empty State Card) kèm 1-2 nút kích hoạt (Call-To-Action - CTA) rõ ràng.
- **Phong cách thị giác Athletic Dark Minimalism**: Card màu `#1A1D24`, bo góc 14-16px, viền mảnh `rgba(255, 255, 255, 0.08)`, icon mô tả trực quan và các nút bấm mang màu nhấn nhận diện: Neon Volt (`#CCFF00`) cho hành động tập luyện, Hyper Cyan (`#00E5FF`) cho InBody / Dinh dưỡng.

#### 2. Quy định Trạng thái Rỗng cho từng Màn hình
1. **Screen 7: Lịch trình Giáo án tuần (Weekly Routine)**:
   - *Khi học viên mới hoặc tuần chưa có buổi tập*:
     - Không hiển thị danh sách buổi rỗng đơn điệu.
     - Hiển thị Empty State Card trung tâm: *"Chưa có buổi tập nào trong tuần này"*.
     - Cung cấp 2 lựa chọn kích hoạt luồng tập luyện:
       + **"Vào tập ngay" (Màu Neon Volt `#CCFF00`)**: Tạo nhanh buổi tập khảo sát thể lực & thử tạ (Diagnostic Workout), đưa học viên vào Screen 8 để ghi nhận set đầu tiên.
       + **"Chọn giáo án mẫu" (Viền Hyper Cyan `#00E5FF`)**: Mở kho giáo án template của PT (*Full Body 3 buổi, Upper/Lower 4 buổi, PPL 6 buổi*) để gán nhanh vào tuần chỉ với 1 chạm.
2. **Screen 4: Chỉ số InBody & Thể trạng (Biometrics Dashboard)**:
   - *Khi học viên chưa có lịch sử cân đo*:
     - Hiển thị Banner hướng dẫn: *"Học viên chưa có dữ liệu cân đo InBody ban đầu"*.
     - 2 đường dẫn kích hoạt dữ liệu:
       + `[ 📸 Quét InBody AI Camera OCR ]`: Mở Screen 4.3 chụp ảnh phiếu in giấy để AI trích xuất tự động 6 chỉ số cốt lõi.
       + `[ Ghi nhận thủ công ]`: Mở Bottom Sheet nhập Cân nặng, Chiều cao, % Mỡ ban đầu.
     - Đồng thời nạp chế độ trực quan mẫu (Demo Preview 3 mốc thời gian) để PT có thể demo biểu đồ xu hướng cho học viên trước khi tiến hành cân đo thực tế.
3. **Screen 5: Kế hoạch Dinh dưỡng & Macro (Meal Plan)**:
   - *Khi chưa gán thực đơn*:
     - Hiển thị Card *"Chưa thiết lập thực đơn dinh dưỡng"*.
     - Nút kích hoạt: `[ Tạo thực đơn tự động theo TDEE ]` (Hệ thống tính toán từ cân nặng/chiều cao học viên, phân bổ 40% Carbs - 30% Protein - 30% Fat) hoặc `[ Tùy biến Macro thủ công ]`.
4. **Screen 11: Phân tích Tiến độ 1RM & Cân bằng Nhóm cơ (Progression Analytics)**:
   - *Khi chưa có bài tập hoàn thành*:
     - Hiển thị trạng thái chờ: *"Chờ dữ liệu từ buổi tập đầu tiên"*.
     - Bản đồ nhóm cơ ở trạng thái trung tính (0 sets) kèm hướng dẫn hoàn thành tối thiểu 1 buổi tập để kích hoạt biểu đồ radar cân bằng nhóm cơ và tính toán chỉ số 1RM Brzycki.

#### 3. Vòng đời Dữ liệu & Luồng Kích hoạt (Data Lifecycle Transitions)
```mermaid
stateDiagram-v2
    [*] --> EmptyState: Học viên mới khởi tạo
    EmptyState --> ActiveWorkout: Nhấn "Vào tập ngay" / Quét InBody / Gán Giáo án mẫu
    ActiveWorkout --> InProgress: Bắt đầu bấm giờ (Timer running)
    InProgress --> Completed: Hoàn thành tất cả Sets & Nhấn "Hoàn thành"
    Completed --> Aggregated: Tự động tính toán KPIs & Lưu Firestore
    Aggregated --> OverloadCloned: Tuần tiếp theo: Nhân bản với mức tạ cũ (Ghost Text)
```

- **Giai đoạn 1 (Khởi tạo - Initial State)**: Dữ liệu ở trạng thái `Empty`. Firestore chỉ có Document học viên cơ bản (`fullName`, `gender`, `birthYear`, `height`, `primaryGoal`).
- **Giai đoạn 2 (Kích hoạt - Activation Flow)**: Khi người dùng chọn 1 trong các hành động CTA (Quét InBody, chọn giáo án mẫu, hoặc bấm "Vào tập ngay"):
  + Hệ thống tự động tạo Document mới trong subcollection tương ứng (`biometrics`, `sessions`, `meal_plans`).
- **Giai đoạn 3 (Thực thi - In Progress)**: Trạng thái buổi tập chuyển sang `in_progress`. Bộ đếm giờ `elapsedSeconds` bắt đầu chạy, PT nhập mức tạ và reps thực tế trên sàn tập.
- **Giai đoạn 4 (Tổng hợp & Hoàn tất - Aggregation on Completion)**: Khi PT nhấn **"HOÀN THÀNH"**:
  + `status`: chuyển sang `completed`.
  + Tự động tính: $\text{Total Volume (kg)} = \sum (\text{weight} \times \text{reps})$.
  + Tự động gom nhóm cơ: `muscleVolumeCount` (VD: Chân: 6 sets, Ngực: 9 sets...).
  + Tự động tính Estimated 1RM theo công thức Brzycki và so sánh với lịch sử để trao huy hiệu **Kỷ lục mới (PR)**.
- **Giai đoạn 5 (Kế thừa & Tăng tiến - Progressive Overload)**:
  + Khi chuyển sang Tuần tiếp theo (Tuần $N+1$), hệ thống hiển thị banner:
    `[ ⚡ NHÂN BẢN TỪ TUẦN N (+2.5KG OVERLOAD) ]`.
  + Các bài tập của tuần cũ được nhân bản nguyên vẹn, các mức tạ cũ hiển thị dưới dạng **Ghost Text mờ** (VD: `80k×8`) làm mốc tham chiếu cho học viên nâng tạ nặng hơn.

### 4.5. Đặc tả Chức năng Xóa & Lưu Trữ Học Viên (Client Deletion & Archiving)
Nhằm giải quyết thực tế quản lý: Học viên hết hạn gói tập, tạm nghỉ do bận việc, hoặc khách đăng ký nhầm cần xóa bỏ.

1. **Vị trí nút thao tác**:
   - Icon nút Thùng rác `[ 🗑️ ]` hoặc Menu ba chấm `[ ⋮ ]` trên thanh Header của hồ sơ học viên.
   - Thao tác vuốt sang trái (Swipe-to-left) trên danh sách học viên ở Screen 2 (Client Directory).
2. **Hai Chế độ Xóa (Two-tier Deletion Model)**:
   - **Chế độ 1: Lưu trữ học viên (Soft Delete / Archive - Khuyên dùng)**:
     - Đổi trường `status: "archived"`, ẩn học viên khỏi danh sách chính để không làm rối mắt PT.
     - **Ưu điểm vượt trội**: Bảo lưu 100% toàn bộ lịch sử tập luyện (Sessions), các lần đo InBody và ghi chú chấn thương. Khi học viên quay lại mua tiếp gói tập (Renew Contract), PT chỉ cần bấm `[ Khôi phục học viên ]` là toàn bộ giáo án cũ hiển thị lại ngay lập tức mà không phải nhập lại từ đầu.
   - **Chế độ 2: Xóa vĩnh viễn (Hard Delete / Permanent Wipe)**:
     - Dành cho học viên tạo nhầm, học viên test, hoặc học viên yêu cầu xóa dữ liệu cá nhân theo chính sách quyền riêng tư.
     - **Cơ chế an toàn chống xóa nhầm**: Hiển thị Modal cảnh báo màu đỏ (`#FF5722`), yêu cầu PT xác nhận 2 bước:
       > *"⚠️ CẢNH BÁO: Thao tác này sẽ xóa hoàn toàn học viên [Tên học viên] cùng toàn bộ ảnh InBody, video kỹ thuật và lịch sử buổi tập trên hệ thống Firebase. Dữ liệu KHÔNG THỂ KHÔI PHỤC!"*
3. **Cơ chế xử lý kỹ thuật trên Firebase Backend**:
   - Khi chọn **Lưu trữ (Soft Delete)**:
     ```javascript
     await db.collection('clients').doc(clientId).update({
       status: 'archived',
       archivedAt: firebase.firestore.FieldValue.serverTimestamp()
     });
     ```
   - Khi chọn **Xóa vĩnh viễn (Hard Delete)**:
     - Do Firestore không tự động xóa subcollection khi xóa document cha, hệ thống sử dụng **Firebase Cloud Function Trigger** (`onClientDeleted`) hoặc batch delete để xóa đệ quy toàn bộ:
       - Subcollection `clients/{clientId}/sessions/{sessionId}`
       - Subcollection `clients/{clientId}/biometrics/{logId}`
       - Subcollection `clients/{clientId}/meal_plans/{planId}`
       - File ảnh InBody trong Firebase Storage: `inbody_photos/{clientId}/*`
4. **Quy tắc bảo mật Firestore (Security Rules)**:
   ```javascript
   match /clients/{clientId} {
     // PT chỉ có quyền xóa học viên thuộc quyền quản lý của chính mình
     allow delete: if request.auth != null && request.auth.uid == resource.data.ptId;
   }
   ```

---

## 5. THUẬT TOÁN & CÔNG THỨC TOÁN HỌC TỰ ĐỘNG

### 5.1. Công thức tính BMR & TDEE (Mifflin-St Jeor)
- **Nam**:
  $$\text{BMR} = 10 \times \text{Weight (kg)} + 6.25 \times \text{Height (cm)} - 5 \times \text{Age} + 5$$
- **Nữ**:
  $$\text{BMR} = 10 \times \text{Weight (kg)} + 6.25 \times \text{Height (cm)} - 5 \times \text{Age} - 161$$
- **TDEE**:
  $$\text{TDEE} = \text{BMR} \times \text{Activity Factor}$$
  - *Ít vận động (ngồi nhiều)*: `1.2`
  - *Vận động nhẹ (1-3 buổi/tuần)*: `1.375`
  - *Vận động vừa (3-5 buổi/tuần)*: `1.55` *(Mặc định của học viên)*
  - *Vận động nhiều (6-7 buổi/tuần)*: `1.725`

### 5.2. Công thức ước tính 1RM (One Rep Max) từ RPE
$$\text{Reps tới thất bại (Reps to Failure)} = \text{Completed Reps} + (10 - \text{RPE})$$
$$\text{Estimated 1RM} = \text{Weight (kg)} \times \left(1 + \frac{\text{Reps to Failure}}{30}\right)$$

### 5.3. Công thức tính Tương quan Sức mạnh / Thể trọng (Strength-to-Weight Ratio)
Chỉ số Sức mạnh Tương đối (Relative Strength Ratio) đánh giá năng lực cơ bắp thực chất của học viên độc lập với thể trọng:

$$\text{Strength-to-Weight Ratio} = \frac{\text{Estimated 1RM (kg)}}{\text{Body Weight (kg)}}$$

#### 1. Bảng Tiêu chuẩn Phân hạng Sức mạnh (Strength Standards Matrix)
| Bài tập cốt lõi (Core Lift) | Người mới (Beginner) | Trung cấp (Intermediate) | Nâng cao (Advanced) | Vận động viên (Elite) |
| :--- | :---: | :---: | :---: | :---: |
| **Squat (Gánh tạ)** | $< 1.0\times$ BW | $1.0\times - 1.5\times$ BW | $1.5\times - 2.0\times$ BW | $> 2.0\times$ BW |
| **Bench Press (Đẩy ngực)** | $< 0.75\times$ BW | $0.75\times - 1.25\times$ BW | $1.25\times - 1.75\times$ BW | $> 1.75\times$ BW |
| **Deadlift (Kéo tạ)** | $< 1.25\times$ BW | $1.25\times - 1.75\times$ BW | $1.75\times - 2.5\times$ BW | $> 2.5\times$ BW |
| **Overhead Press (Đẩy vai)** | $< 0.5\times$ BW | $0.5\times - 0.75\times$ BW | $0.75\times - 1.0\times$ BW | $> 1.0\times$ BW |

#### 2. Ứng dụng Huấn luyện Thực tế (Coaching Insights)
- **Giai đoạn Giảm mỡ (Cut / Fat Loss)**: Nếu thể trọng học viên giảm từ $75\text{kg} \rightarrow 70\text{kg}$ trong khi mức tạ Bench Press 1RM giữ nguyên ở $85\text{kg}$:
  + Tỷ lệ tăng từ $\frac{85}{75} = 1.13\times \rightarrow \frac{85}{70} = 1.21\times$.
  + *Kết luận của hệ thống*: Học viên giảm mỡ thuần túy, bảo toàn tối đa khối lượng cơ xương (Preserved Lean Muscle Mass).
- **Giai đoạn Tăng cơ (Bulk / Hypertrophy)**: Nếu thể trọng tăng từ $65\text{kg} \rightarrow 72\text{kg}$ (+7kg) nhưng 1RM Squat chỉ tăng từ $90\text{kg} \rightarrow 92\text{kg}$:
  + Tỷ lệ giảm từ $\frac{90}{65} = 1.38\times \rightarrow \frac{92}{72} = 1.27\times$.
  + *Cảnh báo của hệ thống*: Học viên đang tăng mỡ nhanh hơn tăng cơ (Dirty Bulking), PT cần điều chỉnh lại Macro thâm hụt/thặng dư calo.

---

## 6. THIẾT KẾ CƠ SỞ DỮ LIỆU FIRESTORE (NOSQL SCHEMA)

```
firestore-root
│
├── users (Collection)
│    └── {ptId} (Doc)
│         ├── fullName: string
│         ├── email: string
│         ├── role: "pt"
│         │
│         └── workout_templates (Subcollection - Kho giáo án mẫu của PT)
│              └── {templateId} (Doc - VD: "Full Body 3 Buổi - Cho Người Mới")
│                   ├── templateName: string
│                   ├── splitType: "Full Body" | "Upper/Lower" | "PPL"
│                   ├── targetDaysPerWeek: 3
│                   └── sessionBlueprints: [ ... ]
│
├── clients (Collection)
│    └── {clientId} (Doc)
│         ├── ptId: string  <-- Khoá ngoại gắn với PT
│         ├── fullName: string
│         ├── gender: "Nam" | "Nữ"
│         ├── birthYear: number
│         ├── height: number
│         ├── primaryGoal: "Tăng cân" | "Giảm mỡ" | "Tăng sức mạnh"
│         ├── startDate: timestamp
│         ├── endDate: timestamp
│         │
│         ├── biometrics (Subcollection - Lịch sử Đo InBody & AI Scanner)
│         │    └── {logId} (Doc)
│         │         ├── recordedAt: timestamp
│         │         ├── inbodyPhotoUrl: string | null  <-- URL ảnh gốc lưu trên Firebase Storage
│         │         ├── inbodyModel: "InBody 270" | "InBody 370" | "Khác"
│         │         ├── weightKg: 60.5
│         │         ├── smmKg: 29.3                    <-- Khối lượng cơ xương (Skeletal Muscle Mass)
│         │         ├── bodyFatMassKg: 9.0             <-- Khối lượng mỡ
│         │         ├── bodyFatPct: 14.9               <-- Tỷ lệ % mỡ (PBF)
│         │         ├── visceralFatLevel: 3            <-- Mỡ nội tạng (Level 1..20)
│         │         ├── bmi: 21.4
│         │         ├── inbodyScore: 78                <-- Điểm InBody (78/100)
│         │         ├── bmrKcal: 1482                  <-- Chuyển hóa cơ bản
│         │         ├── tdeeKcal: 2297                 <-- BMR * 1.55
│         │         ├── targetWeightKg: 62.1           <-- Mục tiêu máy khuyến nghị
│         │         ├── muscleControlKg: 1.3           <-- Cần tăng +1.3kg cơ
│         │         ├── fatControlKg: 0.3              <-- Cần tăng +0.3kg mỡ
│         │         ├── segmentalLean: {               <-- Phân bố cơ từng phần (kg)
│         │         │     rightArm: 2.94, leftArm: 2.94, trunk: 24.0, rightLeg: 8.03, leftLeg: 8.19
│         │         │   }
│         │         └── aiAssessmentSummary: string    <-- Nhận xét AI đối chiếu với sức mạnh thực tế
│         │
│         ├── meal_plans (Subcollection)
│         │    └── {planId} (Doc)
│         │         ├── targetKcal: number
│         │         ├── carbsG: number
│         │         ├── proteinG: number
│         │         ├── fatG: number
│         │         └── meals: [ ... ]
│         │
│         └── sessions (Subcollection - Buổi tập linh hoạt & Tự động gom tuần)
│              └── {sessionId} (Doc)
│                   ├── programId: string | null  <-- Gắn với Phase nếu có (VD: "Phase 3")
│                   ├── weekNumber: number        <-- Tự động tính dựa theo chu kỳ 7 ngày (1..N)
│                   ├── sessionNumber: number     <-- Buổi 1, Buổi 2, Buổi 3 trong tuần
│                   ├── sessionName: string       <-- "Buổi 1: Thể lực & Thử tạ" hoặc "Session 1: Chân"
│                   ├── dayOfWeek: "T2" | "T3" | "T4" | "T5" | "T6" | "T7" | "CN"
│                   ├── status: "draft" | "in_progress" | "completed"
│                   ├── clonedFromSessionId: string | null <-- Metadata nhân bản từ tuần trước
│                   ├── totalVolumeKg: number     <-- Tự động tính: sum(weight * reps)
│                   ├── muscleVolumeCount: { "Chân": 7, "Ngực": 8, "Lưng": 0, "Vai": 0 }
│                   ├── coachNotes: string
│                   ├── startedAt: timestamp
│                   ├── completedAt: timestamp
│                   └── exercises: [
│                         {
│                           exerciseId: string,
│                           exerciseName: string,
│                           primaryMuscle: "Chân",
│                           supersetGroup: null | "SS1",
│                           orderIndex: 1,
│                           sets: [
│                             {
│                               setNumber: 1,
│                               weightKg: 70.0,
│                               reps: 4,
│                               rpe: "@7",
│                               isCompleted: true,
│                               previousWeight: 65.0,  <-- Ghost Text mức tạ cũ
│                               previousReps: 8
│                             }
│                           ]
│                         }
│                       ]
│
└── exercise_library (Collection dùng chung)
     └── {exerciseId} (Doc)
          ├── name: string
          ├── primaryMuscle: "Chân" | "Ngực" | "Lưng" | "Vai" | "Tay" | "Bụng"
          ├── secondaryMuscles: string[]
          ├── equipment: string
          └── category: "Compound" | "Isolation" | "Unilateral"
```

### 6.1. Firestore Security Rules
```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // PT chỉ có quyền đọc/ghi học viên của chính mình
    match /clients/{clientId} {
      allow read, write: if request.auth != null && request.auth.uid == resource.data.ptId;
      allow create: if request.auth != null && request.auth.uid == request.resource.data.ptId;

      match /{subcollection}/{docId} {
        allow read, write: if request.auth != null;
      }
    }
    
    // Thư viện bài tập dùng chung cho mọi PT đã xác thực
    match /exercise_library/{exerciseId} {
      allow read: if request.auth != null;
      allow write: if request.auth != null;
    }
  }
}
```

---

## 7. DANH MỤC BÀI TẬP CHUẨN HÓA (SEED DATA TỪ FILE EXCEL)

File dữ liệu sẵn sàng import vào Firestore `exercise_library`:

```json
[
  { "id": "hb_atg_squat", "name": "HB ATG Squat", "primaryMuscle": "Chân", "equipment": "Barbell", "category": "Compound" },
  { "id": "front_squat", "name": "Front Squat", "primaryMuscle": "Chân", "equipment": "Barbell", "category": "Compound" },
  { "id": "hack_squat", "name": "Hack Squat", "primaryMuscle": "Chân", "equipment": "Machine", "category": "Compound" },
  { "id": "rdl", "name": "Romanian Deadlift (RDL)", "primaryMuscle": "Chân", "equipment": "Barbell", "category": "Compound" },
  { "id": "dl_conven", "name": "Conventional Deadlift", "primaryMuscle": "Chân", "equipment": "Barbell", "category": "Compound" },
  { "id": "block_dl", "name": "Block Deadlift", "primaryMuscle": "Chân", "equipment": "Barbell", "category": "Compound" },
  { "id": "bss", "name": "Bulgarian Split Squat (BSS)", "primaryMuscle": "Chân", "equipment": "Dumbbell", "category": "Unilateral" },
  { "id": "leg_press", "name": "Leg Press 45°", "primaryMuscle": "Chân", "equipment": "Machine", "category": "Compound" },
  { "id": "hip_thrust", "name": "Hip Thrust", "primaryMuscle": "Chân", "equipment": "Barbell / Machine", "category": "Isolation" },
  { "id": "leg_extension", "name": "Leg Extension", "primaryMuscle": "Chân", "equipment": "Machine", "category": "Isolation" },
  { "id": "leg_curl", "name": "Lying / Seated Leg Curl", "primaryMuscle": "Chân", "equipment": "Machine", "category": "Isolation" },
  { "id": "lunge", "name": "Lunge / Zercher Lunge", "primaryMuscle": "Chân", "equipment": "Barbell / Dumbbell", "category": "Unilateral" },
  { "id": "hip_abduction", "name": "Hip Abduction (Abd)", "primaryMuscle": "Chân", "equipment": "Machine", "category": "Isolation" },
  { "id": "bb_bench_press", "name": "Barbell Bench Press", "primaryMuscle": "Ngực", "equipment": "Barbell", "category": "Compound" },
  { "id": "db_incline_bp", "name": "DB Incline Bench Press", "primaryMuscle": "Ngực", "equipment": "Dumbbell", "category": "Compound" },
  { "id": "incline_bb_smith", "name": "Incline BB Bench Press (Smith)", "primaryMuscle": "Ngực", "equipment": "Smith Machine", "category": "Compound" },
  { "id": "chest_press_machine", "name": "Chest Press Machine", "primaryMuscle": "Ngực", "equipment": "Machine", "category": "Compound" },
  { "id": "high_cable_fly", "name": "High Cable Fly", "primaryMuscle": "Ngực", "equipment": "Cable", "category": "Isolation" },
  { "id": "db_fly", "name": "Dumbbell Fly", "primaryMuscle": "Ngực", "equipment": "Dumbbell", "category": "Isolation" },
  { "id": "reverse_grip_row", "name": "Reverse Grip Row", "primaryMuscle": "Lưng", "equipment": "Barbell", "category": "Compound" },
  { "id": "pendlay_row", "name": "Pendlay Row", "primaryMuscle": "Lưng", "equipment": "Barbell", "category": "Compound" },
  { "id": "lat_pulldown", "name": "Lat Pulldown", "primaryMuscle": "Lưng", "equipment": "Cable", "category": "Compound" },
  { "id": "iliac_pulldown", "name": "Iliac Pulldown", "primaryMuscle": "Lưng", "equipment": "Cable", "category": "Isolation" },
  { "id": "pull_up", "name": "Pull Up (Bodyweight / Assisted)", "primaryMuscle": "Lưng", "equipment": "Bodyweight / Band", "category": "Compound" },
  { "id": "chest_supported_row", "name": "Chest Supported Row", "primaryMuscle": "Lưng", "equipment": "Machine / Dumbbell", "category": "Compound" },
  { "id": "low_lat_machine", "name": "Low Lat Machine Row", "primaryMuscle": "Lưng", "equipment": "Machine", "category": "Compound" },
  { "id": "wide_grip_row", "name": "Wide Grip Seated Row", "primaryMuscle": "Lưng", "equipment": "Cable", "category": "Compound" },
  { "id": "hyperextension", "name": "Hyperextension", "primaryMuscle": "Lưng", "equipment": "Bench / Plate", "category": "Isolation" },
  { "id": "bb_z_press", "name": "Barbell Z-Press", "primaryMuscle": "Vai", "equipment": "Barbell", "category": "Compound" },
  { "id": "shoulder_press_machine", "name": "Shoulder Press Machine", "primaryMuscle": "Vai", "equipment": "Machine", "category": "Compound" },
  { "id": "facepull", "name": "Facepull", "primaryMuscle": "Vai", "equipment": "Cable", "category": "Isolation" },
  { "id": "db_reverse_fly", "name": "DB Reverse Fly (Rear Delt)", "primaryMuscle": "Vai", "equipment": "Dumbbell", "category": "Isolation" },
  { "id": "triceps_pushdown", "name": "Triceps Pushdown (Straight / Rope)", "primaryMuscle": "Tay", "equipment": "Cable", "category": "Isolation" },
  { "id": "cable_overhead_triceps", "name": "Cable Overhead Triceps Extension", "primaryMuscle": "Tay", "equipment": "Cable", "category": "Isolation" },
  { "id": "bb_biceps_curl", "name": "Barbell / DB Biceps Curl", "primaryMuscle": "Tay", "equipment": "Barbell / Dumbbell", "category": "Isolation" },
  { "id": "dips", "name": "Dips (Bodyweight / Weighted)", "primaryMuscle": "Tay", "equipment": "Parallel Bars", "category": "Compound" },
  { "id": "plank_with_ball", "name": "Plank with Swiss Ball", "primaryMuscle": "Bụng", "equipment": "Swiss Ball", "category": "Core" },
  { "id": "hanging_leg_raise", "name": "Hanging Leg Raise", "primaryMuscle": "Bụng", "equipment": "Bar", "category": "Core" }
]
```

---

## 8. HƯỚNG DẪN DÀNH CHO AGY ĐỂ THỰC HIỆN CÁC BƯỚC TIẾP THEO

Khi bắt đầu phiên code kế tiếp, **Antigravity (AGY)** cần thực hiện theo các bước tuần tự sau:

1. **Khởi tạo dự án Flutter**:
   ```bash
   flutter create --org com.fitapp --platforms android,ios fitapp
   ```
2. **Thêm các dependencies cốt lõi vào `pubspec.yaml`**:
   - `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_storage`
   - `provider` hoặc `flutter_bloc` (Quản lý State)
   - `intl` (Định dạng ngày tháng)
   - `fl_chart` (Vẽ biểu đồ cân nặng & 1RM)
   - `google_fonts` (Tích hợp font Inter)
3. **Cấu hình Firebase Offline Persistence**:
   - Trong `main.dart`, kích hoạt:
     ```dart
     FirebaseFirestore.instance.settings = const Settings(
       persistenceEnabled: true,
       cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
     );
     ```
4. **Triển khai Models & Services**:
   - `lib/models/`: Chuyển đổi Firestore schema thành các class Dart (`Client`, `Biometrics`, `MealPlan`, `Session`, `WorkoutSet`, `Exercise`).
   - `lib/services/firestore_service.dart`: Các hàm CRUD học viên và buổi tập.
5. **Xây dựng UI Component theo đúng Style Guide**:
   - Triển khai `ActiveWorkoutScreen` với bàn phím số tùy biến và nút tăng tạ `+2.5kg`, `+5kg`.
   - Triển khai `PostWorkoutSummaryScreen` với logic tự động tính volume và phát hiện PR.
