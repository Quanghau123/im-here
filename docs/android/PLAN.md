# Port imin sang Android

Bản iOS (`ios/`) là bản gốc. Port không sửa code app iOS; chỉ thêm test đọc bộ ca chung (bước 1).

## Vai trò

| Ai | Làm gì | Không làm |
|---|---|---|
| **Codex** (coder + tester) | Code Kotlin, Gradle, JUnit, chạy test, sửa đến khi xanh | Tự đổi luật nghiệp vụ, tự chọn thư viện ngoài danh sách dưới |
| **Antigravity** (visual) | Màu, bầu trời, linh vật, icon, bố cục và độ hoàn thiện từng màn, widget | Sửa logic trong `core/`, sửa test |
| **Claude** (quyết định) | Chốt quyết định, viết brief, review diff, chạy lại test, nhận hoặc trả việc | Viết phần lớn code |
| **Bạn** | Cài Android Studio, chạy trên máy thật, duyệt hình | |

Mỗi bước: Claude giao brief → người làm xong và báo → Claude review + chạy test → bạn duyệt nếu là phần nhìn thấy được.

## Quyết định đã chốt

- Kotlin + Jetpack Compose, thư mục `android/` trong repo này.
- Package `io.github.duong6003.imhere`, tên hiển thị `imin`. minSdk 26, targetSdk mới nhất.
- Thư viện chỉ dùng: Compose BOM, Material 3, CameraX, Media3 (xuất và phát video), Glance (widget), kotlinx.serialization, JUnit. Không DI framework, không database: một file `attendance.json` giống iOS.
- File JSON cùng cấu trúc với `AttendanceData` của iOS, để sau này xuất/nhập giữa hai bản được. Lưu ý: iOS ghi ngày giờ theo mặc định của `JSONEncoder` (số giây kể từ 2001-01-01, kiểu Double); Kotlin phải đọc ghi đúng kiểu đó. Bộ ca chung thì dùng chuỗi giờ địa phương + múi giờ, chỉ để test.
- Port nguyên luật, không "cải tiến" khi port. Muốn đổi luật thì đổi ở iOS trước, cập nhật bộ ca chung, rồi mới sửa Kotlin.
- Kính (glass): iOS gom hết vào `glassCard` / `glassPill` (`UI/Sky/SkyBackground.swift`). Android làm đúng hai modifier cùng tên trên một engine duy nhất: Kyant Backdrop (`io.github.kyant0:backdrop` 2.0.x, Apache-2.0, github.com/Kyant0/AndroidLiquidGlass). Khúc xạ cần Android 13+ (RuntimeShader); máy cũ hơn chỉ blur + màu mờ. Thư viện không có component sẵn: lấy mẫu `LiquidButton`, `LiquidBottomTabs` trong catalog của repo làm điểm xuất phát, giữ ghi chú giấy phép. Không trộn shader của nhiều thư viện. Dự phòng nếu Backdrop gặp vấn đề: Haze 2.2 (`haze-glass`).
- Màn hình khoá: Android không có widget màn khoá, thay bằng thông báo đang làm ("Vào 8:44 · tan 18:00"). Làm sau cùng, tuỳ chọn.

## Bộ ca test chung

`shared/test-cases.json`: mỗi ca gồm dữ liệu chấm công, cài đặt, thời điểm "bây giờ", múi giờ, và kết quả mong đợi (chuỗi ngày, trạng thái hôm nay, giờ nhắc). Test Swift và test Kotlin cùng đọc file này. Bản nào lệch luật thì test bản đó đỏ.

## Các bước

| # | Việc | Ai | Xong khi |
|---|---|---|---|
| 0 | Cài Android Studio (SDK, emulator), bật USB debugging trên máy Android nếu có | Bạn | `adb devices` thấy máy |
| 1 | Rút ca test từ `StreakRulesTests`, `TodayStateTests`, `ReminderPlannerTests` ra `shared/test-cases.json`; thêm test Swift đọc file đó | Codex | Test iOS vẫn xanh, có test mới đọc JSON |
| 2 | Dựng `android/` (Gradle, app chạy được màn trống); port `core/`: AttendanceData, StreakRules, TodayState, Reminders, đọc ghi JSON | Codex | `./gradlew test` xanh, gồm toàn bộ ca chung |
| 3 | Màn Hôm nay và màn chụp selfie riêng (CameraX) cho check-in/ra về. Chạm để chụp, giữ để quay khi có video ở bước 7. Màn xem lại có "Chụp lại" và "Dùng ảnh" / "Dùng video". | Codex | Chụp, xem lại và lưu ảnh được trên emulator, dữ liệu ghi đúng |
| 4 | Lịch sử (lưới tháng, xem ngày, nút chia sẻ ảnh/video), Cài đặt theo spec iOS mới nhất | Codex | Chạy được, không crash khi dữ liệu rỗng |
| 5 | Nhắc giờ: AlarmManager + thông báo, nhắc lại (mặc định 1 lần sau 10 phút, luật đã nằm trong `core/` và ca chung), tuỳ chọn reo như báo thức; xin quyền exact alarm | Codex | Nhắc và nhắc lại đúng giờ trên máy thật |
| 6 | Phần nhìn: bầu trời theo giờ, linh vật, icon adaptive, chỉnh từng màn cho khớp `DESIGN.md` | Antigravity | Bạn duyệt ảnh chụp từng màn |
| 7 | Video ngắn tối đa **5 giây**, không tiếng (CameraX VideoCapture + Media3) | Codex | Quay và phát lại được video tối đa 5 giây, không tiếng |
| 7a | Dải hỏi thăm ở Hôm nay theo luật `CarePrompt` của iOS | Codex | Hiện cho ngày làm gần nhất trong 3 ngày, lưu được lần ẩn |
| 7b | Sao lưu / Khôi phục: đọc và ghi đúng định dạng `.iminbackup` của bản iOS (chữ ký `imin-backup`, phiên bản, manifest JSON, các tệp nối tiếp, SHA-256; xem `ios/.../Core/AttendanceBackup.swift`), để sao lưu từ iPhone khôi phục được trên Android và ngược lại | Codex | Test khôi phục file mẫu do iOS tạo ra đúng dữ liệu |
| 8 | Widget màn hình chính (Glance), chạm mở camera | Codex làm, Antigravity chỉnh hình | Widget cập nhật sau check-in |

Bước 6 có thể chạy song song với 3–5 sau khi bước 2 xong, vì chỉ đụng `ui/`.

### Tiến độ bước 5–8

- **5. Nhắc giờ** đã nối bộ lập lịch chung với AlarmManager và hai kênh thông báo. Cần thử trên máy thật khi màn hình khoá, sau khởi động lại, khi đổi giờ hoặc múi giờ và khi thu hồi quyền báo đúng phút.
- **6. Phần nhìn** có icon adaptive và biến thể theo chủ đề. Cần duyệt trên launcher.
- **7. Video** đã quay, phát và chia sẻ clip không tiếng trên emulator. Cần thử camera trước và chế độ ảnh gọn trên máy thật.
- **Camera Trước · Sau · Cả hai** dùng CameraX đồng thời khi mở được cặp camera trước/sau. Máy có hai camera dùng chụp tuần tự từ trước sang sau khi không mở được cả hai cùng lúc. Máy có một camera mở thẳng camera đó. Video ở Cả hai dùng camera trước. PiP lưu cùng hai ảnh gốc, hiện trong Xem lại, Hôm nay, Cuộn phim, Lịch sử và Xem ngày. Xem ngày cho đổi ảnh chính và chia sẻ một JPEG ghép theo bố cục hiện tại. Widget tiếp tục dùng lối mở chung, mặc định Trước nếu có.
- **Sao lưu ảnh Cả hai** giữ `.iminbackup` v1 với cùng trường camera của iOS ở cả hai mốc. Android giữ tên tệp có mã riêng khi thay cả nhóm ảnh/video trong lượt chụp lại để có thể khôi phục bản cũ nếu lưu thất bại. Bộ đọc hai nền tảng tra tên tệp từ JSON.
- **7a. Dải hỏi thăm** dùng chung `CarePrompt` và tuỳ chọn lưu ngày đã ẩn với widget. Cần duyệt với TalkBack và Reduce Motion.
- **7b. Sao lưu** có luồng SAF và bộ đọc/ghi v1. Test Android khôi phục fixture tạo bằng `AttendanceBackupArchive` của iOS, kiểm tra ảnh, video, tuỳ chọn và phục hồi dữ liệu cũ khi thay thế thất bại. Cần thử trình chọn tệp Google Drive và chuyển tệp giữa hai thiết bị.
- **8. Widget** có Glance 2×2 và dùng chung luật mở camera với thao tác giữ thẻ. Cần duyệt trên launcher, với TalkBack và khi đổi kích thước. Widget cập nhật khi đổi ca, chấm công, đổi giao diện hoặc ẩn lời hỏi thăm.

## Công cụ hỗ trợ

- Android skills chính thức (github.com/android/skills) đã nằm trong `android/.agents/skills/`, danh sách và khi nào dùng ở `android/AGENTS.md`: camerax, ios-to-android, hai skill Glance, edge-to-edge, testing-setup, android-permissions-security, jetpack-compose-performance, android-cli.
- Material Theme Builder: Antigravity dùng để xuất theme Compose từ màu bầu trời, rồi chỉnh tay.
- Migration Assistant của Android Studio (bản Canary, cần Gemini): chỉ thử làm bản nháp để so, không dùng làm đường chính.

## Nguồn tham chiếu trong bản iOS

- Luật: `ios/ImHerePackage/Sources/ImHereFeature/Core/` và `UI/Today/TodayState.swift`
- Test: `ios/ImHerePackage/Tests/ImHereFeatureTests/`
- Màu bầu trời: `UI/Sky/Sky.swift`; linh vật: `UI/Shared/CompanionView.swift`
- Icon: `docs/icon/v2/g-print*`; thiết kế và chữ: `DESIGN.md`
