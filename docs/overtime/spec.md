# Đề xuất Spec UI/UX — Tăng ca & Ca đêm (`imin`)

> **Trạng thái:** ĐỀ XUẤT CHỜ CHỦ APP DUYỆT (chưa chốt, chưa code).
> **Nền tảng:** SwiftUI, iOS 18+, tuân thủ `DESIGN.md` và tương thích spec Nửa ngày & Lửa Streak ([agy-20/spec.md](file:///private/tmp/claude-501/s/130800043604/scratchpad/agy-20/spec.md)).
> **Phạm vi:** Luôn bật (không thêm công tắc trong Cài đặt), thông tin phụ không gây chú ý (không icon, không màu nổi, không mục tiêu, không thông báo, không ảnh hưởng streak, không nhập tay).
> **Minh hoạ trực quan:** [mock.png](file:///private/tmp/claude-501/s/130800043604/scratchpad/agy-21/mock.png).

---

## 1. Quy tắc dữ liệu & tính toán thuần (`StreakRules`, `HistoryPlan`, `TodayState`)

### 1.1. Giờ tăng ca trong ngày (`StreakRules.overtimeMinutes`)
Tham số cấu hình đề xuất: `overtimeThresholdMinutes = 15` *(xem phương án thay thế `30` phút trong `decisions.md`)*.

- **Điều kiện tiên quyết:** Chỉ tính khi ngày đã hoàn tất ra về (`checkIn.checkOut?.photoFile != nil`). Ngày đang làm hoặc ngày cũ nửa ngày → `0`.
- **Ngày không phải ngày làm** (`!data.workDays.contains(weekday)` của `dayKey`, bất kể người dùng có bấm `"Hôm nay tăng ca"` hay giữ thẻ trực tiếp):
  - `overtimeMinutes = workedMinutes(checkIn)` (nếu `> 0`, ngược lại `0`).
  - `isFullDayOvertime = true`.
- **Ngày làm thường** (`data.workDays.contains(weekday)`):
  - Mốc tan làm tính theo **đúng ngày `dayKey`** (không lấy theo ngày của `checkOut.time` để đúng cả ca qua nửa đêm):
    `workEndDate = calendar.date(bySettingHour: data.workEndHour, minute: data.workEndMinute, second: 0, of: dayStart)`.
  - `extra = Int(checkOut.time.timeIntervalSince(workEndDate) / 60)`.
  - Nếu `extra >= overtimeThresholdMinutes` → trả `extra`; ngược lại → `0`.
  - `isFullDayOvertime = false`.
- **Không đổi:** `streak`, `bestStreak`, `monthAttendance`, `showsFullMonthStamp`, `Reminders`.

### 1.2. Tổng hợp tăng ca tháng (`HistorySummary`)
Bổ sung 2 thuộc tính vào `HistorySummary`:
- `overtimeMinutes: Int`: tổng `overtimeMinutes` của các ngày có `dayKey` thuộc tháng hiện tại (ca đêm bắt đầu 31/12, ra 01:20 ngày 1/1 vẫn quy về tháng 12, đồng nhất với `averageWorkedMinutes`).
- `overtimeDays: Int`: số ngày trong tháng hiện tại có `overtimeMinutes > 0`.

### 1.3. Ca đêm qua nửa đêm (`OvernightShift`, mốc đề xuất `00:00 – 06:00`)
Tham số mốc đóng ca đề xuất: `overnightCutoffHour = 6` *(xem phương án thay thế theo `workStart` trong `decisions.md`)*.

- **Điều kiện kích hoạt `activeOvernightKey`:** Trả về `yesterdayKey` khi thỏa **đồng thời 4 điều kiện**:
  1. Giờ hiện tại `calendar.component(.hour, from: now) < overnightCutoffHour` (`00:00–05:59`).
  2. Hôm nay chưa có mặt (`data.checkins[todayKey] == nil`).
  3. Hôm qua đã vào nhưng chưa có ảnh ra về (`data.checkins[yesterdayKey]?.checkOut?.photoFile == nil`).
  4. Người dùng chưa chủ động bỏ qua ca hôm qua (`!dismissedOvernightKeys.contains(yesterdayKey)` lưu ở `@AppStorage`).
- **Hành vi dữ liệu khi `activeOvernightKey != nil`:**
  - `AttendanceStore.checkOut(photo:at:forDayKey:)` và `commitCheckOut(prepared:at:forDayKey:)` nhận `forDayKey: DayKey? = nil` (mặc định `calendar.dayKey(for: time)`): lưu `checkOut.time = now` (giờ thật sau 0:00) vào `data.checkins[yesterdayKey]`, file `<yesterdayKey>-out.jpg`/`.mp4`.
  - `TodayState.isNearWorkEnd = true` (bỏ qua hộp thoại xác nhận ra sớm, dù `now` ở 01:20 nhỏ hơn `workEnd − 60p`).
  - `StreakRules.weekWorkedMinutes`: cộng thời gian đang làm (`now - checkIn.time`) cho `activeOvernightKey` nếu `yesterday` thuộc cùng tuần (bắt đầu Thứ Hai).
  - **Tương thích `agy-20` (Nửa ngày & CarePrompt):** Trong khi `dayKey == activeOvernightKey`, hôm qua **chưa** phải ngày nửa đã đóng → ẩn `HalfDayBadge` (`◐`), không đếm vào `pastHalfDays`, ẩn `GentleCarePill` (không hỏi *"Hôm qua quên chụp ra về?"* khi đang làm ca đêm), `DayDetail` hiển thị `"đang làm"` thay vì `"Nửa ngày"`.
- **Khi đóng ca (qua `06:00` hoặc người dùng bấm `"Bỏ qua, sang hôm nay"`):**
  - `activeOvernightKey` trở về `nil`; hôm qua đóng lại thành **nửa ngày** (hiện `◐`, tính vào `pastHalfDays`, `StreakFlame` sang `.half(isToday: false)`, `GentleCarePill` được phép hiện).
- **Trạng thái ngay sau khi chụp ra về ca đêm (`completedOvernightKey` cục bộ trong `TodayView`):**
  - Sau khi chụp ra về thành công cho `yesterdayKey` lúc 0:00–5:59, giữ màn Hôm nay ở trạng thái `.overnightCheckedOut(yesterdayKey)` trong phiên hiện tại để chạy trọn hiệu ứng `reveal` → tô đầy nửa lửa → chia bài `checkOutDeal` và hiển thị tổng giờ + tăng ca vừa xong. Reset về `nil` khi người dùng bấm `"Sang hôm nay"`, khi `todayStart` đổi, hoặc khi mở lại app.

---

## 2. Tăng ca — 3 vị trí hiển thị (chỉ hiện khi `> 0`)

Không thêm icon, không dùng `sky.accent`, không tạo pill hay đường kẻ phân cách. Không gắn bất kỳ dấu hiệu tăng ca nào lên `DayCell` (lưới tháng), `MonthGrid` header, `PhotoCard` (cuộn phim), `TodayCard` (ảnh selfie), hay `StreakPill`.

| Màn hình / View | Vị trí chính xác | Điều kiện hiện | Câu chữ tiếng Việt | Kiểu chữ & Màu token |
|---|---|---|---|---|
| **Hôm nay** (`WorkdayRhythmCard`) | Trong `topSection` cột trái, ngay dưới `bigDisplay` (`"11:03"`), cùng `VStack(alignment: .leading, spacing: 2)` | `(state.kind == .checkedOut \|\| .overnightCheckedOut)` **và** `overtimeMinutes > 0` | Ngày thường: `"Tăng ca 1g 15p"` (`DayText.shortDuration`)<br>Ngày không làm: `"Tăng ca cả ngày"` | `.caption.weight(.medium).monospacedDigit()`<br>`sky.inkSecondary` |
| **Xem ngày** (`DayDetail.summarySection`) | Dòng phụ trong thẻ kính giờ (loại trừ hoàn toàn với dòng `◐ Nửa ngày`, không đè lên ảnh lớn) | `hasTwoPhotos` **và** `overtimeMinutes > 0` | **Ngày thường (dòng 3):**<br>Dòng 1: `"8:12 → 19:15 · 11 giờ 3 phút"`<br>Dòng 2: `"Có mặt sớm 48 phút"`<br>Dòng 3: `"Tăng ca 1 giờ 15 phút"` (`DayText.duration`)<br><br>**Ngày không làm (thay dòng 2):**<br>Dòng 1: `"10:00 → 15:20 · 5 giờ 20 phút"`<br>Dòng 2: `"Tăng ca cả ngày"` | `.footnote.monospacedDigit()`<br>`Sky.onPhotoSecondary` (`white 75%` trên nền kính đen `Sky.detailBackground`) |
| **Lịch sử — Nhịp tháng** (`MonthSummaryCard`) | Đáy `infoBlock`, dưới `statsPair` (`Giờ đến TB` / `Giờ làm TB`), cách `statsPair` `8pt`, canh trái thẳng hàng tiêu đề | `summary.overtimeMinutes > 0` (ẩn hoàn toàn, `0pt` chiều cao khi `== 0`) | `"Tăng ca 3g 20p · 2 ngày"` (`DayText.shortDuration` + `overtimeDays`) | `.caption.weight(.medium).monospacedDigit()`<br>`sky.inkSecondary` |

### Chi tiết phụ ở `DayDetail` cho ca qua nửa đêm
- **Nhãn trên tấm ảnh ra về (`slideBadge`):** Khi `calendar.dayKey(for: outTime) != dayKey`, hiện `"Ra 1:20 · hôm sau"` (giữ nguyên `.system(.title3, design: .rounded, weight: .semibold).monospacedDigit()`, `Sky.onPhoto`, `.lineLimit(1)`, `.minimumScaleFactor(0.6)`). Ngày cùng ngày giữ nguyên `"Ra 19:15"`.
- **Nút `"Chụp lại"`:** Hiện khi `dayKey == todayKey || dayKey == activeOvernightKey || dayKey == completedOvernightKey` để người vừa chụp ra về ca đêm lúc 1:20 sáng vẫn chụp lại được nếu ảnh mờ.

---

## 3. Màn Hôm nay khi đang giữ "Ca từ hôm qua" (0:00 – 6:00)

Giữ nguyên cấu trúc 4 tầng của màn Hôm nay; không dùng banner cảnh báo hay màu nổi; neo rõ ngữ cảnh **"hôm qua"** đồng bộ ở 3 điểm để không nhầm với chấm công sáng hôm nay:

| Tầng màn hình | Đang giữ ca hôm qua (`.overnightCheckedIn`) | Vừa chụp ra về ca đêm xong (`.overnightCheckedOut`) |
|---|---|---|
| **1. Hàng đầu (`topBar`)** | Ngày thật của hôm nay (`"Thứ Sáu, 11 tháng 12"`) + `StreakPill` (lửa nửa `.half(isToday: false)` hoặc `.half` đồng bộ `agy-20`). | Giữ nguyên ngày thật + `StreakPill` (lửa đã tô đầy `.full` tại mốc `0.35s`). |
| **2. Thẻ nhịp ngày (`WorkdayRhythmCard`)** | - `statusText`: `"Ca từ hôm qua · \(yesterdayShort)"` *(vd `"Ca từ hôm qua · Thứ Năm 10/12"`, `.footnote.weight(.medium)`, `sky.inkSecondary`)*<br>- `bigDisplay`: giờ vào hôm qua (`"9:00"`)<br>- `progressRing`: vòng đầy `1.0` `sky.accent`, giữa vòng `"16:20"` / `"đã làm"`<br>- `journeyBar`: thanh đầy `1.0`, chấm neo cuối phải; 3 nhãn `"Vào 9:00"` · `"Tuần 44g 51p"` · `"Tan 18:00"` | - `statusText`: `"Trọn vẹn ca hôm qua"`<br>- `bigDisplay`: tổng giờ làm (`"16:20"`)<br>- Dòng phụ dưới `bigDisplay`: `"Tăng ca 7g 20p"` *(hoặc `"Tăng ca cả ngày"` nếu hôm qua là ngày không làm)*<br>- `progressRing`: vòng kín + dấu tích<br>- `journeyBar`: thanh đầy; 3 nhãn `"Vào 9:00"` · `"Tuần 44g 51p"` · `"Ra 1:20"` |
| **3. Cuộn phim (`FilmStrip` + `TodayCard`)** | - **Chống trùng thẻ:** `FilmStripPlan` loại `yesterdayKey` khỏi danh sách thẻ bên trái; thẻ nét đứt bên phải (`NextDayCard`) hiện `"Hôm nay"` (nếu hôm nay phải làm).<br>- **Thẻ trung tâm (`TodayCard`):** ảnh selfie vào của hôm qua + Đốm đậu mép trên (bảng màu theo `sky` hiện hành: `.night` lúc 0–5h, `.dawn` lúc 5–6h).<br>- **Đáy thẻ (`overlay(alignment: .bottom)`):** `VStack(spacing: 8)` trên `Sky.bottomTextScrim`, `.padding(.bottom, 14)`:<br>&nbsp;&nbsp;1. Nhãn ngữ cảnh: `"Ca \(yesterdayShort)"` *(vd `"Ca Thứ Năm 10/12"`, `.caption.weight(.semibold)`, `Sky.onPhoto.opacity(0.92)`, `.lineLimit(1)`, `.minimumScaleFactor(0.85)`, căn giữa)*<br>&nbsp;&nbsp;2. Capsule kính mờ chuẩn: `"Giữ để ra về"` (`.footnote.weight(.semibold)`, `Sky.onPhoto`, `.padding(.horizontal, 14)`, `.padding(.vertical, 8)`, `Sky.photoScrim.opacity(0.45)` + `.glassCard(cornerRadius: 18)`)<br>- Chạm thẻ mở `DayDetail(dayKey: yesterdayKey)`. Giữ 1s mở camera ra về cho `yesterdayKey`. | - Xấp 2 ảnh của `yesterdayKey` (ảnh ra ló sau sau `checkOutDeal`).<br>- Đáy thẻ trên `Sky.bottomTextScrim`:<br>&nbsp;&nbsp;1. `"9:00 → 1:20"` (`.subheadline` rounded semibold `.monospacedDigit()`, `Sky.onPhoto`)<br>&nbsp;&nbsp;2. `"Hôm qua · 2 ảnh"` (`.footnote.weight(.medium)`, `Sky.onPhoto.opacity(0.88)`)<br>- Chạm thẻ mở `DayDetail(dayKey: yesterdayKey)`. |
| **4. Chân màn (`footerSection`)** | Nút kính capsule `minHeight: 44` (cùng kiểu nút hành động phụ hiện có): **`"Bỏ qua, sang hôm nay"`**.<br>Chạm → mở `.confirmationDialog`:<br>- Tiêu đề: `"Bỏ qua giờ ra hôm qua?"`<br>- Nội dung: `"\(yesterdayShort) sẽ lưu thành nửa ngày và màn hình chuyển sang hôm nay."`<br>- Nút: `"Sang hôm nay"` *(vai trò thường, không `.destructive`)* / `"Huỷ"` (`.cancel`). | Nút kính capsule `minHeight: 44`: **`"Sang hôm nay"`** (chạm chuyển thẳng sang thẻ chấm công hôm nay, không cần xác nhận). |

### Dynamic Type (AX1–AX5)
- `WorkdayRhythmCard`: dòng `"Tăng ca …"` nằm trong `VStack` cột trái, tự wrap nhiều dòng không cắt; vòng tiến độ vẫn tự xếp xuống dưới ở cỡ AX.
- `TodayCard` (đang giữ ca đêm): nhãn `"Ca \(yesterdayShort)"` giữ `.lineLimit(2)` ở cỡ AX (`typeSize.isAccessibilitySize`) và `.multilineTextAlignment(.center)`, `.padding(.horizontal, 14)` để không tràn khỏi thẻ `216×308`.
- `MonthSummaryCard`: dòng `"Tăng ca …"` kế thừa `VStackLayout` của `infoBlock`, tự mở rộng chiều cao thẻ khi AX5.

---

## 4. Chuyển động & Reduce Motion

Không thêm token chuyển động mới; tái dùng toàn bộ hệ `Motion` hiện có:

| Tình huống | Thường | Reduce Motion |
|---|---|---|
| **Chụp ra về ca đêm thành công** | Giữ nguyên chuỗi `agy-20`: ảnh ra lấp thẻ (`Motion.reveal`, `0.6s`) + Sunburst + Đốm nhảy → `0.35s` nửa lửa tô đầy (`Motion.flameFill`) + haptic `.success` → `0.80s` chia bài `checkOutDeal`. Dòng `"Tăng ca …"` hiện cùng nhịp `Motion.reveal` (`.contentTransition(.opacity)`). | Crossfade ảnh `0.25s`, 1 nhịp sáng tĩnh `0.35s` (không hạt), lửa crossfade `0.25s` (không bounce), chia bài crossfade `0.3s`, vẫn phát haptic `.success`. |
| **Chuyển từ ca đêm → Hôm nay** *(qua 6:00 hoặc bấm `"Sang hôm nay"`)* | `Motion.stateChange` (`.smooth(duration: 0.35)`) + `Motion.stateTransition` (`.blurReplace`) trên `TodayCard`; `Motion.numericSmooth` (`.smooth(duration: 0.4)`) trên `WorkdayRhythmCard`. Haptic `.selection` khi người dùng bấm nút. | `Motion.reducedStateChange` (`.easeInOut(duration: 0.2)`) + `.opacity` crossfade; bỏ `.blurReplace` và `.numericText()`. Haptic `.selection` giữ nguyên. |
| **Số tăng ca tháng cập nhật (`MonthSummaryCard`)** | `.contentTransition(.numericText(value: Double(overtimeMinutes)))` + `Motion.numericSmooth`. | `.contentTransition(.opacity)` + `Motion.numericSmooth`. |

---

## 5. Nhãn VoiceOver tiếng Việt

| Thành phần | Trạng thái | Nhãn VoiceOver (`accessibilityLabel` / `accessibilityHint` / `accessibilityAction`) |
|---|---|---|
| **`WorkdayRhythmCard`** | Đã ra về, có tăng ca (ngày thường) | `"\(bigDisplay), trọn vẹn một ngày, tăng ca \(DayText.duration(minutes: ot)), vào \(inClock), ra \(outClock), tuần này \(weekDuration)"` |
| | Đã ra về, ngày không làm | `"\(bigDisplay), trọn vẹn một ngày, tăng ca cả ngày, vào \(inClock), ra \(outClock), tuần này \(weekDuration)"` |
| | Ca đêm đang mở (`.overnightCheckedIn`) | `"Vào \(inClock), ca từ hôm qua, \(yesterdayLong), đã làm \(DayText.duration(minutes: elapsed)), tuần này \(weekDuration)"` |
| | Ca đêm vừa ra xong (`.overnightCheckedOut`) | `"\(bigDisplay), trọn vẹn ca hôm qua, tăng ca \(otPhrase), vào \(inClock), ra \(outClock) hôm sau, tuần này \(weekDuration)"` |
| **`TodayCard` (ca đêm 0–6h)** | `.overnightCheckedIn` | - Label: `"Ca hôm qua, \(yesterdayLong), đã có mặt lúc \(inClock)\(videoSuffix)"`<br>- Hint: `"Chạm để xem lớn, giữ 1 giây để ra về cho ca hôm qua"`<br>- Action: `accessibilityAction(named: "Ra về cho ca hôm qua")` + `accessibilityAction` mặc định mở `DayDetail`<br>- Input labels: `["Ra về", "Ra về ca hôm qua", "Xem lớn"]` |
| | `.overnightCheckedOut` | - Label: `"Hôm qua, \(yesterdayLong), vào \(inClock), ra \(outClock) hôm sau, 2 ảnh\(videoSuffix)"`<br>- Hint: `"Chạm để xem lớn"` |
| **Nút chân màn (ca đêm)** | `.overnightCheckedIn` | - Label: `"Bỏ qua ca hôm qua, chuyển sang hôm nay"`<br>- Hint: `"Lưu hôm qua thành nửa ngày và mở thẻ chấm công hôm nay"` |
| **`DayDetail.summarySection`** *(gộp 1 phần tử)* | Ngày thường có tăng ca | `"Vào \(inClock), ra \(outClock)\(nextDaySuffix), làm \(workedText), tăng ca \(DayText.duration(minutes: ot)), có mặt \(arrivalNote)"` |
| | Ngày không làm đã ra | `"Vào \(inClock), ra \(outClock)\(nextDaySuffix), làm \(workedText), tăng ca cả ngày"` |
| | Ca đêm đang mở (`0–6h`) | `"Ca hôm qua đang làm, vào \(inClock), có mặt \(arrivalNote)"` |
| **`MonthSummaryCard`** | `overtimeMinutes > 0` | Nối cuối chuỗi hiện có: `", tăng ca \(DayText.duration(minutes: ot)) trong \(overtimeDays) ngày"` |
| | `overtimeMinutes == 0` | Giữ nguyên như `agy-20` (không đọc gì về tăng ca). |

*(Ghi chú: `nextDaySuffix` là `" hôm sau"` khi `calendar.dayKey(for: outTime) != dayKey`, ngược lại `""`; `otPhrase` là `"cả ngày"` nếu hôm qua là ngày không làm, ngược lại `DayText.duration(minutes: ot)`.)*
