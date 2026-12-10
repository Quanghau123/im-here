# Audit màn xem lớn (DayDetail) — 2026-12-10

Chỉ audit, chưa sửa code.

## Phạm vi

- **Màn:** xem ảnh lớn khi chạm một ảnh ở Hôm nay hoặc Lịch sử. Gồm xấp thẻ lật vào/ra, tóm tắt giờ, nút Chụp lại / Thêm·Sửa giờ ra, sheet chọn giờ ra.
- **Code:** `ios/ImHerePackage/Sources/ImHereFeature/UI/Shared/DayDetail.swift`.
- **Nền tảng:** SwiftUI, iOS 18+, token màu trong `Sky`, `glassCard`, `Motion`, `Metrics`.
- **Tài liệu dự án đã đọc:** `AGENTS.md`, `ios/CLAUDE.md`, `DESIGN.md`, `docs/audit/ui-ux-audit.md`.
- **Không gồm:** màn camera chụp lại, chuyển cảnh zoom của hệ thống, VoiceOver chạy thật.

**Trạng thái đã xem trên simulator** (iPhone 18 Pro, iOS 27.2, `-demoData YES -skyHour 14 -tab 1`). Ảnh lưu trong `docs/audit/shots/` (thư mục bị gitignore, chỉ có trên máy):

| Trạng thái | Ảnh |
| --- | --- |
| Hai ảnh, ảnh vào ở trên | `detail-checkin.png` |
| Hai ảnh, đã lật sang ảnh ra | `detail-checkout.png` |
| Quên ra về | `detail-forgot-checkout.png` |
| Sheet chọn giờ ra | `detail-time-sheet.png` |
| Cỡ chữ AX5 | `detail-ax5.png` |

| Mảng | Đã xem | Kết quả |
| --- | --- | --- |
| Trợ năng | Nhãn VoiceOver, thao tác thay thế cho vuốt, cỡ chữ AX5, tương phản (đo pixel) | 4 lỗi |
| Bố cục | Sắp xếp theo chiều dọc, giãn ở AX5, các nhóm thông tin | 1 lỗi (gộp vào lỗi AX5) |
| Câu chữ | Nhãn nút, thông báo lỗi, từ ngữ so với màn Hôm nay | 2 lỗi |
| Chữ | `monospacedDigit`, dấu → và —, cỡ chữ | Không có lỗi |
| Màu | Token `Sky.onPhoto*`, lớp tối dưới chữ, nền sheet | Gộp vào hai lỗi tương phản |
| Hoàn thiện giao diện | Bo góc, bóng đổ, đồng bộ với hướng B | 1 lỗi |
| Chuyển động | Lật thẻ, nhánh Reduce Motion, haptic | Không có lỗi (đọc code; chưa chạy thử Reduce Motion) |

## Các lỗi

Sắp theo mức độ nghiêm trọng, rồi theo số chỗ bị ảnh hưởng.

| Mức | Mảng | Vị trí | Hiện tại | Đề xuất | Vì sao |
| --- | --- | --- | --- | --- | --- |
| HIGH | Trợ năng / Màu | `DayDetail.swift:165-171` | Nhãn "Vào 9:01" / "Ra 17:46" chữ trắng trên lớp tối `LinearGradient([.clear, photoScrim.opacity(0.55)])`. Lớp tối bắt đầu trong suốt nên ngay chỗ có chữ gần như không còn che. Đo được **1,95:1** (ảnh vào) và **2,2:1** (ảnh ra). | Phủ tối sớm hơn và đậm hơn, ví dụ `Gradient(stops: [.init(color: .clear, location: 0), .init(color: Sky.photoScrim.opacity(0.6), location: 0.45)])`, rồi đo lại. Ảnh nền gần trắng cũng phải đạt ≥ 3:1. | Chữ 20pt cần tối thiểu 3:1 (WCAG 1.4.3). Selfie thật hay có áo sáng hoặc mặt sáng ở nửa dưới, nên giờ vào/ra sẽ khó đọc. |
| HIGH | Trợ năng / Màu | `DayDetail.swift:72-76` | Sheet chọn giờ ra cao 300pt, nền là kính mờ mặc định nên ảnh phía sau lộ qua. "Huỷ" đo được **1,97:1**, "Lưu" **2,43:1**, tiêu đề "Giờ ra về" **3,05:1**. | Thêm `.presentationBackground(Sky.detailBackground)` cho sheet này. Token này đã có sẵn và đang dùng ở sheet xem lớn. | Chữ 17pt cần 4,5:1. Hai nút chính của sheet gần như không đọc được khi ảnh phía sau sáng. |
| HIGH | Trợ năng / Bố cục | `DayDetail.swift:51-63`, `:289-305`, `:311-349`, `:104` | Ở AX5, dòng tóm tắt bị cắt còn "9:01 → 17:4…" và mất luôn tổng giờ làm. Hai nút bị cắt còn "Ch ụ…" và "Sử a…". Icon nút đóng to tràn ra ngoài vòng tròn 44pt cố định. | Ở cỡ chữ trợ năng, xếp hai nút theo chiều dọc bằng `AnyLayout(isAccessibilitySize ? VStackLayout : HStackLayout)`, cách hướng B đã làm. Thêm `.layoutPriority(1)` cho tóm tắt và hàng nút để thẻ ảnh co lại trước. Nút đóng dùng `.frame(minWidth: 44, minHeight: 44)` thay cho kích thước cố định. | Chữ bị cắt mà không có cách nào xem đủ (WCAG 1.4.4). Người dùng chữ lớn không đọc được tổng giờ làm và không biết hai nút làm gì. |
| HIGH | Trợ năng | `DayDetail.swift:130-133` | Chỉ khi bật Reduce Motion thì chạm vào thẻ mới lật. Bình thường chỉ lật được bằng vuốt. Hai chấm vị trí bị ẩn và không bấm được. Mình đã thử chạm trên simulator: thẻ không lật. | Bỏ điều kiện `reduceMotion` trong `onTapGesture` và gọi `flipProgrammatically()`. Chạm sẽ lật ở mọi chế độ, và vẫn giữ animation khi không bật Reduce Motion. | Thao tác vuốt cần có cách thay thế bằng một lần chạm (WCAG 2.5.1). Người khó vuốt không xem được ảnh ra về, cũng không chụp lại được ảnh đó. |
| MEDIUM | Câu chữ / Trợ năng | `DayDetail.swift:416-426`, `:389-393` | Bánh xe chọn giờ cho chọn cả giờ trước giờ vào. Bấm "Lưu" thì sheet đóng lại, giờ vừa chọn mất, rồi mới hiện báo lỗi. | Chặn ngay trên picker: `DatePicker(…, in: checkIn.time.addingTimeInterval(60)…)`. Khi đó không chọn được giờ sai, nên không cần báo lỗi này nữa. | Lỗi nên được ngăn trước khi xảy ra. Hiện người dùng phải mở lại sheet và chọn lại từ đầu. |
| MEDIUM | Câu chữ | `DayDetail.swift:315` | Nút "Chụp lại" thay ảnh đang nằm trên cùng, nhưng nhãn không nói là ảnh nào. Sau khi lật sang ảnh ra, nút vẫn ghi y hệt. | Đổi nhãn theo ảnh đang hiện: "Chụp lại ảnh vào" / "Chụp lại ảnh ra". | Nhãn nút nên gồm động từ và đối tượng. Ảnh cũ bị thay thế vĩnh viễn, nên dễ thay nhầm tấm. |
| LOW | Hoàn thiện giao diện / Câu chữ | `DayDetail.swift:284-306` | Tóm tắt là hai dòng chữ trơ trên nền đen. Màn Hôm nay (hướng B) gói thông tin trong thẻ kính. Từ ngữ cũng khác nhau: ở đây ghi "Vào sớm 14 phút", màn Hôm nay ghi "Có mặt sớm 48 phút" / "Có mặt là được rồi". | Đặt giờ vào → ra, tổng giờ và nhãn đến sớm/muộn vào một `glassCard` có bo góc như thẻ nhịp ngày. Dùng chung cách nói "Có mặt…" với màn Hôm nay. | Cùng một thông tin đang được trình bày theo hai cách trong app. |

## Kiểm tra

**Đã chạy:**

- Đo tương phản bằng cách đọc pixel ảnh chụp: dùng script Swift `NSBitmapImageRep`, so chữ với nền ngay sau chữ. Kết quả đã ghi trong bảng lỗi.
- Chạm vào thẻ khi không bật Reduce Motion: thẻ không lật.
- Vuốt ngang: thẻ lật, chấm vị trí và nhãn "Ra 17:46" đổi đúng.
- Bật cỡ chữ AX5 bằng `xcrun simctl ui … content_size accessibility-extra-extra-extra-large` rồi mở ngày 9/12: thấy các chỗ bị cắt như bảng lỗi.
- Đọc code để xác nhận nhãn VoiceOver: nút đóng là "Đóng"; xấp thẻ đọc "ngày, Vào 9:01, ảnh 1 trên 2"; có thao tác "Ảnh tiếp".

**Chưa kiểm tra:**

- VoiceOver chạy thật.
- Chuyển động khi bật Reduce Motion: simctl không bật được tuỳ chọn này.
- Màn camera chụp lại.
- Màn này chưa có trong test audit trợ năng XCUITest: test hiện chỉ quét 3 tab, chưa mở màn xem lớn.
- Ảnh selfie thật: chỉ thử với ảnh demo.

**Không phải lỗi:** góc dưới bên phải của thẻ bị vát đen là do ảnh demo (`SimulatorSelfie` vẽ gradient không phủ kín khung), không phải do giao diện.

## Ngoài phạm vi, thấy khi kiểm tra

- **Lưới Lịch sử ở AX5:** lưới tháng 12 tràn ra khỏi thẻ tháng (`history-ax5-grid.png`). Lỗi này mới xuất hiện từ hướng B.
- **Cùng kiểu lớp tối dưới chữ ở chỗ khác:** `TodayCard.swift:246/262/284`, `PhotoCard.swift:141`, `MonthGrid.swift:153/176`. Chưa đo tương phản, nhiều khả năng cùng lỗi.
- **Chụp lại bị lỗi khi lưu:** ảnh mới đã được nạp sẵn vào `ThumbnailCache` trước khi lưu (`DayDetail.swift:437-442`). Nếu lưu thất bại, màn hình vẫn hiện ảnh mới dù ảnh trên đĩa là ảnh cũ.

## Kết luận

Ban đầu: **Block** — 4 lỗi HIGH.

## Đã sửa 4 lỗi HIGH (2026-12-10)

| Lỗi | Đã sửa | Đo lại |
| --- | --- | --- |
| Nhãn giờ trên ảnh | Lớp tối đạt 0,6 từ 30% chiều cao dải | Ảnh vào 4,7:1, ảnh ra 5,2:1 trên mọi dòng chữ (cần 3:1) |
| Sheet chọn giờ ra | `.presentationBackground(Sky.detailBackground)` | "Huỷ"/"Lưu" 8,1:1, tiêu đề 21:1 |
| Chữ bị cắt ở AX5 | `layoutPriority(1)` cho tóm tắt và nút; nút xếp dọc ở cỡ chữ trợ năng; nút đóng `minWidth/minHeight 44`; nhãn trên ảnh giới hạn ở xxxLarge vì giờ đầy đủ đã có ở dòng tóm tắt | Ở AX5: tóm tắt "9:01 → 17:46 · 8 giờ 45 phút" hiện đủ, hai nút đọc đủ, nhãn "Vào 9:01" hiện đủ |
| Chỉ lật được bằng vuốt | Chạm vào thẻ cũng lật, ở mọi chế độ | Đã chạm trên simulator: thẻ lật qua lại |

Kết luận sau khi sửa: **Approve** — không còn lỗi HIGH. 3 lỗi MEDIUM/LOW vẫn chưa sửa.
