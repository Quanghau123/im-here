# I'm here — Design spec (v2.1)

App chấm công cá nhân. Mỗi ngày làm: **giữ thẻ 1 giây → selfie → có mặt**. Streak, lịch sử, ngày làm việc, ngày nghỉ, tăng ca, nhắc nhở.
Nền tảng: **SwiftUI, iOS 18+**, mã ở `ios/ImHerePackage/Sources/ImHereFeature`.

**Hướng đã chốt: "Bầu trời sống + Nhật ký mặt".** Tham chiếu là prototype SwiftUI đang chạy (`Prototype/`), ảnh chụp ở `docs/screens/proto-h{8,13,17,23}-t{0,1,2}.png` (giờ × tab) và `proto-sky-picker-*.png`. Bản v1 (3 theme, mock HTML trong `docs/mocks/`, `docs/directions/`) **đã bỏ**.

## 1. Nguyên tắc
1. **Selfie là nội dung chính.** Không linh vật, không minh hoạ. Hình đẹp nhất của app là ảnh của chính người dùng.
2. **Bầu trời là không khí.** Nền đổi màu theo giờ thật; đó là gradient duy nhất được phép (ngoài lớp tối dưới chữ trên ảnh).
3. **Một tiêu điểm mỗi màn.** Hôm nay = thẻ hôm nay ở giữa. Lịch sử = lưới ảnh. Cài đặt = form hệ thống.
4. **Không gây tội lỗi.** Lỡ ngày không bôi đỏ, không đếm ngược. Đi muộn vẫn được khen vì có mặt.
5. **Native trước.** `TabView` (tab bar Liquid Glass của iOS 26 tự có), `Form`, `DatePicker`, `Toggle`, `.sheet`, SF Symbols, SF Pro Rounded, `.sensoryFeedback`. Không WebView, không font ngoài.

## 2. Bầu trời (`Sky`)
`MeshGradient` 3×3, điểm giữa lệch nhẹ `[0.62, 0.38]` cho cảm giác tự nhiên. Bảng màu theo giờ:

| Khung | Giờ | 9 màu (trên trái → dưới phải) | Chữ |
|---|---|---|---|
| `dawn` | 5–10 | 9EB3ED BDB8F0 DBBDE6 · FAC2B3 FFCCA3 FCBDB3 · FFE6C7 FFDBB3 FFEBD6 | tối |
| `day` | 10–16 | 7DB8F2 93C6F5 A9D2F7 · C4E0F7 D6E9F7 CFE4F5 · F7EFE3 F5F0E8 FAF3EA | tối |
| `dusk` | 16–19 | A796DB BE92CF D898C2 · F19AA6 F8A68E F29AA0 · FFC48A FFCF96 FFBF8C | tối |
| `night` | 19–5 | 0E1230 161A40 1E1C48 · 1B2150 272A63 231F55 · 2E2A5E 3A2F66 2A2558 | sáng |

- **Người dùng chọn chế độ** trong Cài đặt → Bầu trời (`@AppStorage("skyMode")`): **Tự động** (mặc định, theo giờ như bảng trên) · **Sáng sớm** · **Ban ngày** · **Hoàng hôn** · **Đêm** (cố định cả ngày). Đổi là áp dụng ngay toàn app, chuyển màu `.easeInOut(0.8)`.
- `Sky` hiện hành tính ở gốc app (`TimelineView(.everyMinute)` + chế độ) rồi truyền xuống bằng `@Environment(\.sky)`; view không tự đọc giờ.
- `night` ép `preferredColorScheme(.dark)` để control hệ thống (Form, DatePicker, tab bar) theo đúng tông.
- Không theo Dark Mode của máy: ai muốn app luôn tối thì chọn **Đêm**.

## 3. Token
Mọi màu/chữ lấy từ `Sky.now` và text style; **không hardcode** trong view.

| Token | Sáng (dawn/day/dusk) | Đêm |
|---|---|---|
| `ink` | #1C1A2E | #F7F2FF |
| `inkSecondary` | ink 80% (≥ 4.5:1 trên cả 9 màu trời, `SkyTests`) | ink 80% |
| `accent` | #F26B33 | #F26B33 |
| `surface` (hàng Form, ô nghỉ) | white 55% | white 9% |
| `viewfinder` (thẻ hôm nay) | radial #3D3352 → #1C1A2E | white 10% + viền white 18% |

### Chữ — SF Pro Rounded cho số và tiêu đề, SF Pro cho nội dung
| Vai trò | Kiểu | Ghi chú |
|---|---|---|
| Giờ lớn (Hôm nay) | rounded semibold 88pt, `@ScaledMetric(relativeTo: .largeTitle)`, tracking −2.5, `monospacedDigit` | |
| Tiêu đề màn | `.largeTitle` rounded bold | |
| Số thống kê, giờ trên ảnh | `.title` rounded semibold, `monospacedDigit` | |
| Tên tháng | `.title2` rounded semibold | |
| Dòng phụ dưới giờ | `.title3` medium | |
| Streak | `.headline` + `flame.fill` màu accent | `contentTransition(.numericText())` |
| Ngày tháng nhỏ | `.footnote` semibold, tracking 1.2, viết hoa | |
| Số ngày trong lưới | `.caption2` bold | |

### Hình khối & khoảng cách
- Lưới 4pt; lề màn 24 (Hôm nay), 20 (Lịch sử).
- Bo góc: thẻ ảnh 32 · ô lưới 10 · nút tròn ngày làm việc 40×40.
- Thẻ carousel 224×320 (tỉ lệ ảnh selfie 7:10), cách nhau 14, thẻ giữa canh tâm màn.
- Bóng: ảnh `black 18%, r18, y10`; thẻ hôm nay `black 25%, r24, y14`. Không bóng màu, không glow.

### Chuyển động
| Token | Giá trị | Dùng cho |
|---|---|---|
| `hold` | `linear(1.0s)` | viền cam chạy quanh thẻ hôm nay |
| `press` | `.snappy(duration: 0.25)`, scale 0.96 | thẻ lún khi đang giữ (M1) |
| `holdPop` | `spring(duration: 0.35, bounce: 0.3)`, nét 5→7pt | đủ 1s thẻ bật về 1.0 trước khi mở camera (M1) |
| `release` | `spring(duration: 0.35, bounce: 0.2)` | nhả giữa chừng hoặc huỷ, viền lùi về 0 |
| `borderFade` | `easeOut(0.2s)` | viền cam mờ đi sau khi chụp thành công (P1-1) |
| `reveal` | `spring(duration: 0.6, bounce: 0.15)`, blur 12→0 + scale 1.08→1 + opacity | ảnh selfie lấp thẻ sau khi camera đóng (M3) |
| `streakIncrement` | `spring(duration: 0.5, bounce: 0.2)`, trễ 0.35s sau ảnh + lửa `bounce.up` | streak tăng sau khi ảnh hiện (M4) |
| `numericSmooth` | `.smooth(duration: 0.4)` | giờ lớn đổi trạng thái & 4 số thống kê Lịch sử (M8) |
| `buttonPress` | `.snappy(duration: 0.2)`, scale 0.96 | nhấn ô Lịch sử / thẻ ảnh (M10) |
| `stateChange` | `.smooth(duration: 0.35)`, `.blurReplace` | chuyển thẻ nghỉ / tăng ca (M13) |
| `pickerSelect` | `.snappy(duration: 0.2)`, `matchedGeometryEffect` | chọn bầu trời & ngày làm việc (M14) |
| `skyModeChange` | `easeInOut(0.8s)` | chỉ khi đổi chế độ trời trong Cài đặt; tự động trộn màu theo phút (M7) |
| `checkOutDeal` | giữ 0.8s → `keyframeAnimator` x: 0→150 (0.25s cubic) → 10 (0.45s bounce 0.2), xoay 7°, scale 0.94 | ảnh ra về chia bài lùi xuống sau ảnh vào |
| `flip` | bay ra `spring(0.35, bounce: 0)`, đổi chỗ, về sau `spring(0.5, bounce: 0.15)` | lật xấp thẻ trong xem lớn |
| `carousel` | `scrollTransition(.interactive)`: thẻ lệch tâm scale 0.84, xoay Y 14°, mờ 35% | cuộn phim |

**Reduce Motion:** bỏ xoay 3D, scale và lật bay; ảnh hiện bằng fade 0.25s; chia bài đổi sang crossfade 0.3s không nghiêng; lật xấp bằng crossfade 0.25s; nút nhấn dùng opacity 0.8; viền giữ vẫn chạy (thông tin, không phải trang trí).

### Haptic (`.sensoryFeedback`)
Giữ ổn định 120ms `.impact(.light)` · đủ 1 giây `.impact(.medium)` rồi mở camera · streak tăng / ra về xong `.success` · lật tấm ảnh xem lớn `.impact(.soft)` · chọn bầu trời / ngày làm việc / nghỉ `.selection`.

## 4. Màn hình

### Hôm nay
Trên → dưới: ngày (footnote) → **giờ hiện tại** cực lớn → dòng trạng thái → **cuộn phim** → streak + kỷ lục → hành động phụ.

Cuộn phim: các ngày làm gần nhất (tối đa 14) ← **thẻ hôm nay** (canh giữa khi mở) → thẻ "Mai" viền nét đứt. Vuốt sang trái xem lại các ngày trước; chạm ảnh mở xem lớn.

| Trạng thái | Dòng trạng thái | Thẻ hôm nay | Hành động phụ |
|---|---|---|---|
| Chưa có mặt, trước giờ vào | "Còn 48 phút tới giờ làm" | khung ngắm + "Giữ để có mặt" | "Hôm nay nghỉ" |
| Chưa có mặt, sau giờ vào | "Muộn 12 phút, vẫn kịp mà" | như trên | "Hôm nay nghỉ" |
| Đã có mặt | "Có mặt lúc 8:12 · sớm 48 phút" | selfie + giờ | ẩn |
| Đã đánh dấu nghỉ | "Nghỉ ngơi đi, streak vẫn giữ" | thẻ kính + `moon.zzz.fill` "Nghỉ" | "Huỷ ngày nghỉ" |
| Không phải ngày làm | "Hôm nay được nghỉ" | khung ngắm mờ 50%, vẫn giữ được (tự tính tăng ca) | "Hôm nay tăng ca" |
| Lần đầu dùng | "Ngày đầu tiên. Giữ thẻ để bắt đầu" | khung ngắm, không có thẻ cũ bên trái | "Hôm nay nghỉ" |

Streak 0 hiện "Chưa có streak" thay vì "0 ngày".

### Lịch sử
Tiêu đề → 3 số (streak · giờ đến trung bình tháng này · kỷ lục) → **mỗi tháng một lưới 7 cột** (T2…CN), tháng mới nhất trên cùng, tháng hiện tại chỉ hiện tới hết tuần này.

| Ô | Hình |
|---|---|
| Có mặt | ảnh selfie phủ kín ô (3:4, bo 10), số ngày trắng góc trên trái trên lớp tối mờ |
| Nghỉ | nền `surface` + `moon.zzz.fill` |
| Hôm nay chưa có mặt | viền accent nét đứt |
| Vắng (ngày phải làm) | viền ink 20% mảnh, không màu cảnh báo |
| Không phải ngày làm / tương lai | chỉ số ngày, `inkSecondary` chữ mảnh (regular) thay vì nhạt màu |

Chạm ô ảnh → `.sheet` nền đen, ảnh lớn + giờ + ngày, nút đóng kính. Chưa có ngày nào → "Lần có mặt đầu tiên sẽ hiện ở đây."

### Cài đặt
`Form` hệ thống, `scrollContentBackground(.hidden)` trên bầu trời, hàng nền `surface`.
1. **Bầu trời** — hàng 5 ô xem trước tỉ lệ 3:4 bo 12 (ô Tự động ghép 4 dải trời + `clock.fill`), ô đang chọn có viền accent 2.5 cách 4pt, nhãn `.caption2` đậm. Haptic `.selection`. Footer: Tự động → "Trời đổi màu theo giờ thật…"; cố định → "Giữ cố định màu … cả ngày."
2. **Ngày làm việc** — 7 nút tròn T2…CN (bật = ink đặc), mặc định T2–T6. Footer: nghỉ/tăng ca bất chợt đánh dấu ở màn Hôm nay.
3. **Giờ vào làm** — `DatePicker` giờ:phút (mặc định 9:00) + `Toggle` "Nhắc nếu chưa có mặt". Một giá trị dùng cho "sớm/muộn N phút" và giờ nhắc.

## 5. Hành vi & dữ liệu (giữ logic bản Expo `src/streak.ts`)
- Model: `skyMode` (AppStorage), `checkins: [DayKey: CheckIn(time, photoFile)]`, `workDays: Set<Weekday>` (mặc định T2–T6), `offDays`, `overtimeDays: Set<DayKey>`, `workStart (giờ, phút)`, `remindersOn`.
- Streak: đi lùi từ hôm nay; có mặt +1; ngày nghỉ / không phải ngày làm bỏ qua; hôm nay chưa có mặt chưa đứt; ngày phải làm mà vắng → dừng; tăng ca đã đánh dấu mà vắng → đứt; có mặt ngày không phải ngày làm tự tính.
- Lưu: JSON `Codable` trong Application Support; ảnh JPEG (chất lượng 0.8, cạnh dài 1600) ở `Documents/checkins/yyyy-MM-dd.jpg`. Lưới lịch sử dùng ảnh thu nhỏ cache trong bộ nhớ.
- Nhắc: `UNUserNotificationCenter`, đặt lại 14 ngày tới mỗi lần dữ liệu đổi; chỉ ngày phải làm, chưa có mặt, sau thời điểm hiện tại. Nội dung: "Streak 12 ngày đang chờ bạn đó."
- Camera: `UIImagePickerController` camera trước. **Simulator không có camera** → `#if targetEnvironment(simulator)` dùng ảnh giả tạo bằng code.
- Test (Swift Testing): toàn bộ ca của `src/streak.test.ts` + sớm/muộn + chọn khung trời theo giờ.

## 6. Accessibility
- Dynamic Type tới AX5: giờ lớn co theo `@ScaledMetric` có giới hạn; màn Hôm nay cuộn được khi chữ lớn; carousel giữ kích thước thẻ, chữ trên ảnh xuống dòng.
- VoiceOver: thẻ hôm nay có `accessibilityAction(named: "Có mặt")` (không bắt giữ); mỗi ô lịch sử đọc cả thứ: "Thứ Hai, 2 tháng 12, có mặt lúc 8:33" / "nghỉ" / "vắng" (tiêu đề cột T2…CN ẩn); thẻ "Mai" ẩn.
- Tương phản chữ trên mọi khung trời ≥ 4.5:1: `SkyTests.secondaryInkContrast` tính trên cả 9 màu mỗi khung. Không tin cảnh báo tương phản của Xcode Accessibility Audit trên nền mesh (báo nhầm, đo điểm ảnh thật đạt).
- Cỡ chữ trợ năng (AX1+): thống kê Lịch sử và dòng streak xếp dọc, SkyPicker thành lưới 3 cột. Ô lưới, nút T2…CN, giờ lớn chặn cỡ chữ có chủ đích; nút T2…CN có Large Content Viewer.
- UI test `ImHereUITests` chạy Accessibility Audit 3 tab × sáng/đêm.
- Trạng thái không chỉ bằng màu: nghỉ có icon, hôm nay có viền nét đứt, vắng có viền.

## 7. Cấu trúc code
`Sky` (+ `Sky.Mode`), `SkyBackground`, `SkyMesh`, `SkyPicker`, `FilmStrip`, `TodayCard` (+ `Viewfinder`), `PhotoCard`, `MonthGrid`, `DayCell`, `DayDetail`, `WeekdayPicker`; dữ liệu qua một `@Observable AttendanceStore` đặt trong `@Environment`. Không ViewModel. Prototype hiện tại được viết lại theo spec này rồi xoá thư mục `Prototype/` và ảnh mẫu.

## 8. Ngoài phạm vi (v1)
Bộ màu ngoài 4 khung trời, cấp độ/phần thưởng, chia sẻ, iCloud, widget/Live Activity, ngày lễ tự động, geofence, xuất dữ liệu.

## 9. Đã chốt
- Có chọn bầu trời trong Cài đặt (Tự động + 4 khung cố định); không theo Dark Mode của máy.
- Sau audit `docs/audit/ui-ux-audit.md` (2026-12-10):
  - Nút "Hôm nay tăng ca" **giữ như cũ**: đánh dấu mà không đi thì streak dừng.
  - Đi muộn vẫn được khen: sau khi có mặt muộn, dòng trạng thái là "Có mặt lúc 9:20 · có mặt là được rồi"; số phút muộn chỉ hiện ở Lịch sử / xem lớn.
  - Giữ nguyên: thẻ "Vắng" trong cuộn phim, "Kỷ lục N" luôn hiện, ô vắng không sửa được thành nghỉ.
  - Giờ lớn ở Hôm nay đổi theo trạng thái: chưa vào → giờ hiện tại; đã vào → giờ có mặt; đã ra → tổng giờ làm.

## 10. Đã duyệt, chưa làm — Ra về (check-out) + thẻ xếp chồng
Duyệt ngày 2026-12-10. Làm sau đợt audit UI/UX.

**Luồng**
- Sau khi có mặt, thẻ hôm nay đổi thành "Giữ để ra về": giữ 1 giây → **selfie ra về** → lưu. Cùng `hold` / haptic / `reveal` như lúc vào.
- Chụp lại thì **thay** ảnh của mốc đó, không cộng dồn. Mỗi ngày tối đa 2 ảnh: vào, ra.
- Quên ra về: giờ ra là "—". Chạm ngày trong Lịch sử → thêm/sửa giờ ra (không bắt chụp bù).
- Streak vẫn chỉ tính theo giờ vào; thiếu giờ ra không làm đứt streak.

**Hiển thị — thẻ xếp chồng**
- **Ô lịch sử:** ảnh vào ở trên; ngày có ảnh ra thì tấm ảnh ra nằm sau, lệch vài pt và nghiêng ~7°, không lấn ô bên cạnh.
- **Thẻ hôm nay:** ảnh ra ló sau ảnh vào (hợp với cuộn phim 3D). Chữ trên thẻ: "8:12 → 17:45 · 9 giờ 33 phút".
- **Xem lớn:** cả xấp thẻ; vuốt tấm trên sang bên để lộ tấm dưới, như lật xấp ảnh. Nhãn từng tấm "Vào 8:12" / "Ra 17:45", tổng giờ làm ở dưới.
- Reduce Motion: đổi tấm bằng crossfade, không bay, không nghiêng.
- VoiceOver: ô đọc "Thứ Hai, 2 tháng 12, vào 8:12, ra 17:45, 2 ảnh"; xem lớn đọc từng tấm, có hành động "Ảnh tiếp".

**Trạng thái Hôm nay thêm**
| Trạng thái | Dòng trạng thái | Thẻ hôm nay | Hành động phụ |
|---|---|---|---|
| Đã vào, chưa ra | "Có mặt lúc 8:12 · sớm 48 phút" | ảnh vào + "Giữ để ra về" | ẩn |
| Đã ra | "Hôm nay làm 9 giờ 33 phút" | xấp 2 ảnh | ẩn |

**Dữ liệu & cài đặt**
- `CheckIn` thêm `checkOut: CheckOut?` (`time`, `photoFile` tuỳ chọn); file `yyyy-MM-dd-out.jpg`. Trường mới tuỳ chọn → dữ liệu cũ đọc được như cũ.
- Cài đặt thêm "Giờ tan làm" (mặc định 18:00) + `Toggle` "Nhắc ra về" (mặc định tắt).
- Lịch sử thêm số "giờ làm trung bình" tháng này.

