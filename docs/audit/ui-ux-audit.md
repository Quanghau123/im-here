# Audit UI/UX + chuyển động — I'm here (v1, 2026-12-10)

Chỉ đọc, không sửa code. Đường dẫn code tính từ `ios/ImHerePackage/Sources/ImHereFeature/`. Ảnh: `docs/screens/v1-*` (có sẵn), `docs/audit/shots/*` (tự chụp lần này: `h9-t0` muộn 20 phút, `h13-t0/t1/t2` ban ngày).

> Không chụp được các trạng thái cần thao tác chạm (đang giữ, vừa có mặt, xem lớn, ngày nghỉ, ngày không phải làm): `simctl` không gửi được thao tác chạm, máy không có idb/axe, và brief cấm thêm UI test vào `ios/`. Dữ liệu mẫu rơi vào thứ Năm nên cũng không có ngày không phải làm. Các trạng thái đó được đánh giá qua code. `docs/screens/proto-today-checked.png` dùng làm tham chiếu cho trạng thái đã có mặt.

## Tóm tắt
- **Điểm mạnh:** hướng thiết kế rõ, đúng một tiêu điểm. Thẻ khung ngắm tối trên nền trời là hình đẹp nhất app. Bộ token chuyển động/haptic nhỏ gọn, đã có Reduce Motion. Câu chữ nhìn chung tử tế.
- **Vấn đề 1 — Khoảnh khắc có mặt bị đứt đoạn:** khi chụp xong, viền cam chạy *ngược về 0* (trông như bị huỷ), ảnh hiện ra lúc màn camera còn đang đóng, hộp thoại xin quyền thông báo lần đầu che mất khoảnh khắc đó, và streak tăng cùng lúc không có nhịp nào.
- **Vấn đề 2 — Xem lớn và thẻ hôm nay không liền mạch:** sheet trượt lên từ dưới, không nối với ảnh vừa chạm. Thẻ hôm nay đã có mặt thì chạm không làm gì, giữ lại mở camera chụp lại. Mục 10 sẽ dùng thao tác giữ cho ra về nên chỗ này sẽ xung đột.
- **Vấn đề 3 — Một số chỗ ngược nguyên tắc "không gây tội lỗi" và quy tắc chạm:** khung ngắm mờ 50% nhưng vẫn giữ được. Nút "Hôm nay tăng ca" chỉ thêm rủi ro đứt streak. Footer cài đặt viết "đừng để đứt nhé". Có mặt muộn thì bị ghi "muộn N phút" cả ngày, không có câu khen nào.

---

## Phát hiện theo mức độ

### P0 — hỏng / khó dùng
Không có lỗi chặn luồng. Mấy lỗi gần P0 nhất được xếp đầu P1.

### P1 — nên sửa

**1. Viền giữ lùi về 0 khi chụp thành công** · Hôm nay
Ở `UI/Today/TodayView.swift:68-75`, khi camera đóng thì `holdProgress` về 0 bằng `Motion.release`, tức viền cam chạy ngược. Trong ngôn ngữ chuyển động, chạy ngược nghĩa là đã huỷ, nên tín hiệu này mâu thuẫn với haptic `.success`.
Đề xuất: tách hai nhánh. Huỷ thì giữ nguyên kiểu lùi về. Thành công thì làm mờ viền (`opacity 1→0`, `.easeOut(0.2)`) rồi đặt `trim = 0` mà không animate (`Transaction(animation: nil)`).

**2. Ảnh hiện ra trong lúc camera đang đóng** · Hôm nay (máy thật)
Ở `TodayView.swift:183-189`, `handleCapture` gọi `withAnimation(reveal)` ngay sau khi chụp. Lúc đó `fullScreenCover` (`Camera/SelfieCapture.swift:64-73`) vẫn đang trượt xuống, nên spring 0.6s gần như bị che mất.
Đề xuất: giữ ảnh vào biến tạm, đến `onDismiss` của cover mới chèn vào store. Tốt hơn nữa là dùng zoom transition cho camera (xem bảng chuyển động, dòng M2).

**3. Hộp thoại xin quyền thông báo đè lên khoảnh khắc đầu tiên** · Hôm nay
Ở `TodayView.swift:191-193`, `onFirstCheckIn()` được gọi ngay khi lưu, nên alert hệ thống bật lên giữa animation lần có mặt đầu tiên.
Đề xuất: chờ animation xong (`withAnimation(…) { } completion: { }`) và thêm khoảng 1.2s, hoặc chuyển việc xin quyền sang lúc người dùng tự bật toggle nhắc nhở.

**4. Thẻ hôm nay đã có mặt: chạm không làm gì, giữ thì chụp lại** · Hôm nay
`UI/Today/FilmStrip.swift:49-55` chỉ gắn chạm-để-xem-lớn cho các thẻ cũ. Thẻ hôm nay (`:76-87`) vẫn nhận giữ 1s để chụp lại mà không có dấu hiệu nào trên giao diện. Nút VoiceOver vẫn tên "Có mặt" (`:87`) dù hint ghi "chụp lại" (`:110`).
Đề xuất: chạm = xem lớn, giống mọi thẻ khác. Chuyển "Chụp lại" vào màn xem lớn (nút trên thanh công cụ). Giữ thao tác giữ cho "ra về" (mục 10).

**5. Khung ngắm mờ 50% nhưng vẫn giữ được** · Hôm nay, ngày không phải làm
Ở `UI/Today/TodayCard.swift:105`, độ mờ 50% là quy ước của control bị tắt, nên người dùng sẽ không thử giữ.
Đề xuất: giữ 100% độ đậm, đổi chữ thành "Giữ nếu hôm nay có làm", dùng nền kính (`glassCard`) thay cho khối tối để phân biệt với ngày làm.

**6. Nút "Hôm nay tăng ca" chỉ có hại** · Hôm nay
Theo `TodayState.swift:56` và mục 5 của DESIGN, có mặt ngày nghỉ đã tự tính tăng ca. Đánh dấu trước chỉ thêm nhắc nhở và *thêm khả năng đứt streak* nếu hôm đó không đi.
Đề xuất: bỏ nút này, hoặc đổi thành "Nhắc tôi hôm nay" và không tính hôm đó là ngày phải làm. Nếu giữ, thêm footnote "Đánh dấu rồi mà không đi thì streak sẽ dừng".

**7. Đi muộn không được khen** · Hôm nay (nguyên tắc 4)
Sau khi có mặt, dòng trạng thái ghi "Có mặt lúc 9:20 · muộn 20 phút" cả ngày (`TodayState.swift:45,85-89`). Đây là câu trung tính, chưa phải câu khen như nguyên tắc yêu cầu.
Đề xuất: muộn thì ghi "Có mặt lúc 9:20 · có mặt là được rồi". Thông tin muộn bao nhiêu phút để trong Lịch sử, nơi người dùng chủ động xem. Ảnh: `docs/audit/shots/h9-t0.png`.

**8. Footer nhắc nhở gây áp lực** · Cài đặt
`UI/Settings/SettingsView.swift:73` viết "Streak đang 5 ngày, đừng để đứt nhé.", đánh vào nỗi sợ mất streak. Ảnh: `v1-h17-t2.png`.
Đề xuất: "Tới giờ này mà chưa có mặt, app sẽ nhắc nhẹ một lần."

**9. Tiêu đề nhảy chỗ khi đổi tab** · Lịch sử ↔ Cài đặt
"Lịch sử" nằm ở y≈95pt, còn "Cài đặt" ở y≈125pt, do Form thêm khoảng đệm cho section (`SettingsView.swift:19-24`). Xem `v1-sheet-history-settings.png`, ô 1 và ô 2.
Đề xuất: đặt tiêu đề Cài đặt ngoài Form, cùng `padding(.top, 12)` như Lịch sử, hoặc dùng `.contentMargins(.top, …, for: .scrollContent)`.

**10. Lần đầu dùng đếm ngược theo giờ vào mà người dùng chưa từng đặt** · Hôm nay
`v1-empty-t0`: dòng trạng thái tính theo 9:00 và T2–T6 mặc định nhưng không nói ra, và nút đầu tiên người dùng thấy lại là "Hôm nay nghỉ".
Đề xuất: ngày đầu thêm một dòng nhỏ "Giờ vào 9:00 · Đổi" (liên kết sang tab Cài đặt) và ẩn "Hôm nay nghỉ" cho tới lần có mặt đầu tiên.

**11. Quên chấm công hôm qua thì không có đường sửa** · Lịch sử (nguyên tắc 4)
Ô vắng không chạm được (`UI/History/MonthGrid.swift:62-66`), nên một ngày ốm quên đánh dấu là streak đứt luôn.
Đề xuất: chạm ô vắng mở menu "Đánh dấu là ngày nghỉ" (không cần chụp bù, vì nghỉ vẫn giữ streak như spec). Giới hạn 7 ngày gần nhất.

**12. Xem lớn: sheet không nối với ảnh vừa chạm** · Hôm nay, Lịch sử
`UI/Shared/DayDetail.swift:12-18` dùng sheet trượt từ dưới lên, ảnh có lề 12 (`:34`). Không có quan hệ không gian với thẻ hay ô vừa chạm, và mục 10 (lật xấp) sẽ cần nền này.
Đề xuất: `matchedTransitionSource` + `.navigationTransition(.zoom)` (iOS 18), chi tiết ở dòng M5.

### P2 — trau chuốt

**13. Ba lần "8:12" trên cùng màn** · Hôm nay đã có mặt
Giờ lớn, dòng trạng thái và chữ trên ảnh (`UI/Shared/PhotoCard.swift:79`) cùng ghi 8:12 (`proto-today-checked.png`).
Đề xuất: sau khi có mặt, bỏ giờ trên thẻ hôm nay, chỉ giữ nhãn "Hôm nay". Sau khi ra về, giờ lớn có thể đổi thành tổng giờ làm.

**14. Giờ lớn lặp lại thanh trạng thái** · Hôm nay
88pt cho thông tin mà thanh trạng thái đã có. Thẻ, tức tiêu điểm của màn, phải tranh chỗ với nó.
Đề xuất (cân nhắc): giữ cỡ chữ nhưng cho nội dung theo trạng thái: trước khi vào là giờ hiện tại, sau khi vào là giờ có mặt, sau khi ra là tổng giờ làm. Như vậy số lớn nhất luôn là số có ý nghĩa nhất.

**15. Khoảng trống dọc phân bổ lỏng** · Hôm nay
Hai `Spacer` (`TodayView.swift:41-42,57`) tạo khoảng 110pt trên thẻ và 85pt dưới streak. Dòng streak và nút phụ trôi lơ lửng (`v1-h8-t0`).
Đề xuất: streak bám sát thẻ (cách 16), đẩy phần dư lên trên header, để nút phụ cách thanh tab đúng 8pt.

**16. Thẻ hàng xóm khó đọc** · Hôm nay
Thẻ hôm qua chỉ ló ra khoảng 45pt và bị xoay đi nên trông như một mảng hồng, không ra ảnh. Scale 0.84 làm khoảng cách nhìn thấy tăng từ 14 lên khoảng 32pt.
Đề xuất: scale 0.88, xoay 10°, thêm `.offset(x: -phase.value * 18)` để bù khoảng cách. Chi tiết ở dòng M6.

**17. Thẻ "Vắng" chiếm nguyên một ô trong cuộn phim** · Hôm nay (nguyên tắc 4)
`FilmStripPlan.swift:48-49`: mỗi ngày vắng là một thẻ 224×320 có chữ "Vắng" ngay trên màn chính.
Đề xuất: không đưa ngày vắng vào cuộn phim (Lịch sử đã có viền mảnh), hoặc làm thẻ hẹp 40pt không có chữ.

**18. "Kỷ lục 21" luôn đặt cạnh "5 ngày"** · Hôm nay
So sánh này thường trực trên màn chính, dễ thành lời nhắc là mình kém hơn trước.
Đề xuất: chỉ hiện kỷ lục khi streak ≥ 70% kỷ lục ("còn 3 ngày nữa là kỷ lục") hoặc khi vừa phá kỷ lục. Số kỷ lục vẫn có trong Lịch sử.

**19. Ô Lịch sử và thẻ ảnh không có trạng thái nhấn** · Lịch sử, Hôm nay
`MonthGrid.swift:59` dùng `.buttonStyle(.plain)`, `FilmStrip.swift:51` dùng `onTapGesture`. Chạm vào không có phản hồi gì.
Đề xuất: một `ButtonStyle` scale 0.96, `.snappy(duration: 0.2)`, áp dụng cho cả ô lẫn thẻ.

**20. Ô "Đêm" gần như biến mất trên nền đêm** · Cài đặt
`v1-h23-t2`: ô xem trước "Đêm" chìm vào nền.
Đề xuất: viền trong `white 12%` 1pt cho mọi ô xem trước trong `SkyPicker.swift:20-27`.

**21. Icon ngày nghỉ trong lưới quá nhạt** · Lịch sử
`MonthGrid.swift:84-88`: `moon.zzz.fill` cỡ footnote, opacity 0.55, trên nền `surface` trắng 55%. Icon mang thông tin nên cần tương phản ≥ 3:1.
Đề xuất: bỏ opacity, dùng `inkSecondary`.

**22. Vài chỗ trông chung chung kiểu AI tạo**
Nhãn ngày viết hoa có giãn chữ, hàng 3 số thống kê kèm nhãn nhỏ, icon máy ảnh nằm giữa bốn góc khung kiểu quét mã QR. Từng thứ riêng lẻ thì ổn, nhưng gộp lại thì giống template.
Đề xuất: bỏ `camera.fill` (`TodayCard.swift:137-138`), vì bốn góc khung đã đủ nói đây là camera. Cho viền giữ làm điểm nhấn. Làm số Lịch sử có thứ bậc: streak lớn, hai số còn lại nhỏ hơn.

**23. Đồng hồ mỗi phút làm vẽ lại cả 3 tab** · Hiệu năng
`ContentView.swift:53,69` ghi `\.now` vào environment mỗi phút. Lịch sử tính lại `months`. Ở Hôm nay, `streak`/`bestStreak` cũng được tính lại mỗi phút (`TodayView.swift:30-31`).
Đề xuất: theo `swiftui-pro/performance.md` (không đưa nhịp timer vào environment): chỉ Hôm nay đọc giờ theo phút. Lịch sử chỉ cần ngày (`dayKey`).

**24. Thao tác giữ 1s khó với Voice Control / Switch Control** · Trợ năng
Đã có `accessibilityAction`, nhưng người dùng Voice Control vẫn phải nói "giữ".
Đề xuất: thêm `.accessibilityAction(.default)` hoặc `.accessibilityInputLabels(["Có mặt"])`.

**25. Ảnh demo giống hệt nhau** · Công cụ
Mọi ô trong `DemoData` dùng chung một hình người giả, nên ảnh chụp không cho thấy mật độ thật của lưới mặt.
Đề xuất: đổi màu nền và hình khối theo ngày để đánh giá được nhịp của lưới.

---

## Chuyển động

### Kiểm kê hiện có

| # | Chỗ | File:dòng | Giá trị | Đánh giá |
|---|---|---|---|---|
| 1 | Đổi màu trời | `ContentView.swift:73` | `.easeInOut(0.8)`, implicit trên toàn `TabView` | Giá trị ổn, nhưng gắn ở gốc nên mọi thay đổi xảy ra cùng lúc (giờ lớn, trạng thái) cũng bị animate theo. Lúc qua mốc giờ, màu nhảy một lần trong 0.8s, chưa ra cảm giác "trời sống". |
| 2 | Viền giữ | `TodayView.swift:163-165`, `TodayCard.swift:109-114` | linear 1s, trim, nét 5pt | Đúng: viền là đồng hồ đếm nên phải linear. `opacity` bật/tắt tức thì ở `progress>0`, chấp nhận được. |
| 3 | Nhả giữa chừng | `TodayView.swift:166-169` | spring(0.35, 0.8) | Tốt. |
| 4 | Reset sau camera | `TodayView.swift:68-75` | spring(0.35, 0.8) | **Sai nghĩa** khi chụp thành công (P1-1). |
| 5 | Thẻ lún khi giữ | `TodayCard.swift:115-116` | spring(0.3, 0.7), scale 0.96, tắt khi Reduce Motion | Damping 0.7 (bounce khoảng 0.3) hơi nảy cho động tác nhấn xuống. Nên dùng `.snappy(duration: 0.25)`. |
| 6 | Ảnh lấp thẻ | `TodayCard.swift:98-100`, `Motion.swift:16-18` | scale 1.15 + fade, spring(0.6, 0.75); RM: fade 0.2 | Ý tốt. Transition đối xứng nên khi chụp lại, ảnh cũ cũng phóng to rồi mờ đi, hơi rối. Đang bị cover che (P1-2). |
| 7 | Có mặt (bọc thay đổi store) | `TodayView.swift:187` | reveal | Gói chung ảnh, trạng thái và streak trong một transaction nên mọi thứ đổi cùng lúc, không có thứ tự. |
| 8 | Dòng trạng thái | `TodayView.swift:111` | `.contentTransition(.opacity)` | Ổn. |
| 9 | Streak / kỷ lục | `TodayView.swift:126,138,141` | `.numericText()` + reveal spring | Nên dùng `.numericText(value:)` để số cuộn đúng chiều. Icon lửa không có phản hồi gì. |
| 10 | Nghỉ / tăng ca | `TodayView.swift:201` | reveal spring trên crossfade mặc định | Spring áp lên opacity không có tác dụng (WWDC23 khuyên không dùng spring nảy cho opacity hay màu). Nhãn nút đổi chữ đột ngột. |
| 11 | Cuộn phim | `FilmStrip.swift:115-127` | `scrollTransition(.interactive)`: scale 0.84, xoay Y −14°, mờ 35%; RM chỉ mờ | Đúng API, không tốn `body`. Thông số hơi mạnh (P2-16). |
| 12 | Snap cuộn phim | `FilmStrip.swift:33` | `.viewAligned` | Tốt. |
| 13 | Haptic | `TodayView.swift:81-84`, `SkyPicker.swift:43`, `WeekdayPicker.swift:43` | light / medium / success / selection | Đủ và đúng spec. `.light` bắn ngay lúc chạm nên cả khi bắt đầu vuốt trên thẻ cũng rung (cần kiểm tra trên máy thật). |
| 14 | SkyPicker / WeekdayPicker | `SkyPicker.swift:25`, `WeekdayPicker.swift:31` | không có animation | Viền chọn và nền tròn đổi tức thì. Hơi cứng so với picker của hệ thống. |
| 15 | Xem lớn | `DayDetail.swift:13` | slide của sheet hệ thống | Không nối với nguồn (P1-12). |
| 16 | Đổi tab / lưới Lịch sử | — | không có | Đổi tab: đúng, nên giữ nguyên. Lưới: ổn, chỉ thiếu trạng thái nhấn. |

### Đề xuất

Quy ước: `spring(duration:bounce:)` theo WWDC23 *Animate with springs*. Bounce mặc định 0, dưới 0.3 cho phản hồi, không quá 0.4. RM = bản Reduce Motion.

| # | Khoảnh khắc | API | Giá trị | Haptic | RM | Ưu tiên |
|---|---|---|---|---|---|---|
| M1 | **Có mặt: giữ** | `onLongPressGesture(onPressingChanged:)` | Lún `.snappy(duration: 0.25)` scale 0.96. Viền linear 1s. Đủ 1s thì nét 5→7pt, thẻ bật về 1.0 bằng `spring(duration: 0.35, bounce: 0.3)` | `.impact(.light)` sau khoảng 120ms giữ ổn định (tránh rung khi vuốt), `.impact(.medium)` lúc đủ 1s | Bỏ lún và bật; viền vẫn chạy | P1 |
| M2 | **Có mặt: mở camera** | `.fullScreenCover` + `.navigationTransition(.zoom(sourceID: "today", in: ns))`, nguồn `.matchedTransitionSource(id: "today", in: ns) { $0.clipShape(.rect(cornerRadius: 32)) }` | Thời lượng do hệ thống: camera nở ra từ thẻ và thu về đúng thẻ. Dài hạn: camera AVFoundation tự làm, preview nằm *trong* khung thẻ (khung ngắm thành camera thật, đúng ẩn dụ) | — | Hệ thống tự đổi sang fade | P1 (zoom) · P2 (camera trong thẻ) |
| M3 | **Có mặt: ảnh lấp thẻ** | `.transition(.asymmetric(insertion: scale(1.08)+opacity+blur, removal: .opacity))`, chạy trong `onDismiss` của cover | Blur 12→0 + scale 1.08→1, `spring(duration: 0.6, bounce: 0.15)`, như ảnh hiện dần. Viền cam mờ đi trong 0.2s (P1-1) | — | Crossfade 0.25s | P1 |
| M4 | **Có mặt: streak tăng** | `withAnimation(…, completion:)` nối sau M3. `contentTransition(.numericText(value: Double(streak)))`, lửa `.symbolEffect(.bounce.up, value: streak)` | Trễ 0.35s sau ảnh. Số `spring(duration: 0.5, bounce: 0.2)`. Dòng trạng thái đổi ở 0.15s | Dời `.success` vào lúc số tăng, cao trào là ở đây | `.opacity`, không bounce | P1 |
| M5 | **Mở/đóng xem lớn** | `matchedTransitionSource(id: dayKey)` trên `PhotoCard`/`DayCell` + `.navigationTransition(.zoom(sourceID: dayKey, in: ns))` trên nội dung sheet hoặc fullScreenCover | Do hệ thống, có sẵn kéo xuống để đóng có tương tác. Bo góc nguồn 32 (thẻ) / 10 (ô) | — | Hệ thống tự xử lý | P1 |
| M6 | **Cuộn phim** | `scrollTransition(.interactive)` + `visualEffect` nếu cần | Scale 0.88, xoay 10°, perspective 0.6, mờ 30%, `offset(x: -phase.value * 18)`. Quay lại hôm nay: `withAnimation(.smooth(duration: 0.45)) { position = todayID }` | Không | Chỉ mờ (giữ như hiện tại) | P2 |
| M7 | **Màu trời** | Hàm thuần `Sky.colors(at:)` trộn màu hai khung trong cửa sổ 45 phút quanh mốc; `TimelineView(.everyMinute)` có sẵn nên **không cần animation** | Bỏ `.animation` ở gốc (`ContentView.swift:73`). Chỉ đổi chế độ trong Cài đặt mới dùng `withAnimation(.easeInOut(duration: 0.8)) { skyMode = … }` | — | Giữ (chỉ đổi màu) | P2 |
| M8 | **Số streak / thống kê** | `.contentTransition(.numericText(value:))` cho cả 3 số Lịch sử | `.smooth(duration: 0.4)` | — | `.opacity` | P2 |
| M9 | **Ô lịch sử xuất hiện** | Chỉ ô hôm nay: viền nét đứt → ảnh, `.transition(.scale(0.9).combined(with: .opacity))` | `spring(duration: 0.5, bounce: 0.2)`, chạy khi mở tab Lịch sử lần đầu sau khi có mặt | — | Fade | P2 |
| M10 | **Nhấn ô / thẻ** | `ButtonStyle` tự viết dùng `configuration.isPressed` | Scale 0.96, `.snappy(duration: 0.2)` | — | Bỏ scale, opacity 0.8 | P2 |
| M11 | **Kỷ lục mới** | `phaseAnimator([.idle, .lift, .settle], trigger: newRecord)` trên nhãn kỷ lục | Scale 1→1.1→1, màu ink→accent, chữ "Kỷ lục mới" giữ 2.5s rồi trở lại, `spring(duration: 0.4, bounce: 0.3)` | Dùng chung `.success` của M4, không thêm | Chỉ đổi màu và chữ | P2 |
| M12 | **Ngày đầu tiên** | Sau M4: thẻ "Mai" `keyframeAnimator` một lần: offset x 0→−8→0 | Tổng 0.6s, trễ 0.8s. Dòng trạng thái "Xong ngày đầu. Hẹn mai nhé". Sau đó mới xin quyền thông báo (P1-3) | — | Bỏ dịch chuyển, chỉ đổi chữ | P2 |
| M13 | **Nghỉ / tăng ca** | Thẻ: `.transition(.blurReplace)`. Icon: `moon.zzz.fill` `.symbolEffect(.bounce, value:)`. Nhãn nút: `.contentTransition(.opacity)` | `.smooth(duration: 0.35)`, không nảy vì chủ yếu là opacity | `.selection` (có sẵn) | Crossfade 0.2 | P2 |
| M14 | **SkyPicker / ngày làm** | Viền chọn trượt giữa các ô: `matchedGeometryEffect(id: "sel", in: ns)`. Nền nút ngày: `.animation(.snappy(duration: 0.2), value: isSelected)` | Như trên | `.selection` (có sẵn) | Không trượt, đổi tức thì | P2 |
| M15 | **Đổi tab** | Giữ `TabView` hệ thống | — | — | — | Không làm |

## Ra về + thẻ xếp chồng (mục 10)

**Đặt luồng**
1. **Thao tác trên thẻ hôm nay sau khi có mặt:** chạm = xem lớn (P1-4), giữ 1s = ra về. Chụp lại ảnh vào/ra chuyển vào màn xem lớn (nút "Chụp lại" theo từng tấm).
2. **Chống ra về nhầm:** trong 60 phút đầu sau giờ vào, thẻ không hiện "Giữ để ra về". Nếu vẫn giữ thì hiện confirmationDialog "Ra về lúc 8:20?". Từ (giờ tan − 60′), nhãn kính "Giữ để ra về" nằm ở đáy ảnh thay cho chữ "Hôm nay".
3. **Quên ra về:** ngày hôm sau, ô và thẻ hôm qua ghi "8:12 → —". Màn xem lớn có nút "Thêm giờ ra" mở sheet `DatePicker` (`presentationDetents([.height(300)])`). Không bao giờ dùng màu cảnh báo.
4. **Giờ lớn** (nếu nhận P2-14): đã ra thì hiện "9:33", kèm dòng trạng thái "Hôm nay làm 9 giờ 33 phút". Chuyển bằng `.numericText()`.

**Chuyển động**

| Khoảnh khắc | Cách làm | Giá trị | RM |
|---|---|---|---|
| Chụp ra về xong | Ảnh ra hiện *lên trên* (M3) để người dùng thấy ảnh vừa chụp, giữ 0.8s, rồi `keyframeAnimator` "chia bài": tấm ra trượt sang phải và lùi xuống dưới ảnh vào | x: 0→150→10 (0.25s cubic, rồi `SpringKeyframe` 0.45s bounce 0.2); xoay 0→7°; scale 1→0.94; zIndex đổi ở đỉnh quỹ đạo (x=150) | Ảnh ra fade in rồi đổi sang trạng thái xếp chồng bằng crossfade 0.3s, không nghiêng |
| Thẻ hôm nay (đứng yên) | Tấm ra nằm sau | offset (10, −6), xoay 7°, scale 0.94, bóng như thẻ ảnh. Đi cùng `scrollTransition` của cuộn phim, không có hiệu ứng riêng | Không nghiêng, chỉ lệch 6pt |
| Ô lịch sử | Tấm ra nằm sau, *nằm gọn trong ô* | Ảnh vào thu 3pt mỗi cạnh; tấm ra scale 0.9, xoay 6°, offset (2, −2); `compositingGroup()` | Không nghiêng |
| Xem lớn: lật xấp | `DragGesture` trên tấm trên: offset = translation, xoay = dx/20 (tối đa 12°). \|dx\| > 100pt hoặc vận tốc > 600pt/s thì tấm bay ra `spring(duration: 0.35, bounce: 0)`, đổi zIndex, rồi về *sau* xấp bằng `spring(duration: 0.5, bounce: 0.15)`. Chưa đủ ngưỡng thì về chỗ với `.snappy` | Nhãn "Vào 8:12"/"Ra 17:45" `.contentTransition(.opacity)`, 2 chấm chỉ vị trí. Tổng giờ cố định ở dưới | Vuốt hoặc chạm thì crossfade 0.25s, không bay, không nghiêng |
| Haptic | Lúc tấm đổi chỗ | `.impact(.soft)`. Không rung khi đang kéo | Giữ |
| VoiceOver | `accessibilityAction(named: "Ảnh tiếp")`, đọc từng tấm | — | — |
| Mở/đóng | Zoom transition M5, nguồn là cả xấp (`matchedTransitionSource` trên ZStack) | — | Hệ thống |

## Không nên làm
- **Pháo giấy, hạt, lửa bập bùng** khi tăng streak hay phá kỷ lục: lố, chung chung, và biến streak thành áp lực.
- **Animation lặp liên tục:** thẻ "thở", chữ "Giữ để có mặt" nhấp nháy, lửa lập loè, mesh trôi nhanh. Vừa tốn pin vừa làm mất tập trung. Nếu muốn trời "sống" thì dùng màu trộn theo phút (M7), không dùng chuyển động.
- **Cuộn số giờ lớn mỗi phút** bằng `numericText`: ở rìa mắt, cứ mỗi phút lại có thứ nhảy.
- **Stagger cả lưới** mỗi lần mở Lịch sử, hay **tự làm transition giữa các tab**.
- **Rung lắc hay chuyển đỏ khi nhả giữa chừng**: đó là ngôn ngữ của lỗi, là trách phạt.
- **Cuộn số streak *xuống*** khi streak đứt: chỉ đổi giá trị, không cho người dùng xem nó tụt.
- **Easing cong cho viền giữ**: viền là đồng hồ, phải linear.
- **Rung mỗi lần snap cuộn phim**, nghiêng thẻ theo con quay hồi chuyển, spring bounce > 0.4, spring nảy trên opacity hay màu.

## Nguồn tham khảo
- Apple HIG — Motion: https://developer.apple.com/design/human-interface-guidelines/motion (có mục đích, ngắn, thực tế, tôn trọng Reduce Motion).
- WWDC23 *Animate with springs* (10158): https://developer.apple.com/videos/play/wwdc2023/10158 (duration/bounce, bắt đầu từ bounce 0, trên 0.4 dễ thành lố).
- WWDC23 *Wind your way through advanced animations in SwiftUI* (10157): `PhaseAnimator`, `KeyframeAnimator`.
- WWDC23 *Animate symbols in your app* (10258): `symbolEffect`.
- WWDC24 *Enhance your UI animations and transitions* (10145): `.navigationTransition(.zoom)` + `matchedTransitionSource` cho push, sheet, fullScreenCover.
- Apple Developer — `sensoryFeedback(_:trigger:)`.
- Gentler Streak, Apple Design Award 2024 Social Impact (apple.com/newsroom, gentler.app): nghỉ vẫn giữ streak, câu chữ khẳng định, chuyển động êm. Tham chiếu cho P1-6/7/8/11 và P2-17/18.
- Apple Photos (lưới → zoom vào ảnh, kéo xuống để đóng), Apple Journal (thẻ ảnh trong nhật ký), BeReal (hai ảnh chồng nhau, ảnh nhỏ nằm trên ảnh lớn, chạm để đổi): tham chiếu cho M5 và phần thẻ xếp chồng.

## Skill đã dùng
| Skill | Dùng cho |
|---|---|
| `.claude/skills/swiftui-pro` (`SKILL.md`, `references/views.md`, `accessibility.md`, `performance.md`, `design.md`, `api.md`) | Kiểm kê animation: luôn có `value:`, nối animation bằng `completion` (M4, P1-3), Reduce Motion đổi sang opacity, `scrollTransition`/`visualEffect` (M6), không đưa nhịp timer vào environment (P2-23), `sensoryFeedback` |
| `.claude/skills/swiftui-ui-patterns` (`SKILL.md`) | `sheet(item:)` cho xem lớn, nơi đặt state cho luồng ra về, không dùng nhiều cờ bool cho các sheet |
| `better-interface`, `better-motion`, `better-layout`, `impeccable`, `ui-ux-pro-max` (trong `~/.claude/…`) | **Không đọc được:** bị từ chối quyền truy cập thư mục `~/.claude`. Các phần xếp hạng, bố cục và chuyển động dựa trên HIG/WWDC ở trên và đánh giá của tôi, không theo checklist của các skill này. Nếu muốn đối chiếu, cấp quyền đọc thư mục đó rồi chạy lại phần tương ứng. |
