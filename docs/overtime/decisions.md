# Đánh giá & Quyết định thiết kế — Tăng ca & Ca đêm (`imin`)

> **Trạng thái:** ĐỀ XUẤT ĐỂ CHỦ APP DUYỆT. Tài liệu tổng hợp điểm đồng ý, điểm nên cân nhắc lại, rủi ro UX thực tế và phương án thay thế cho [spec.md](file:///private/tmp/claude-501/s/130800043604/scratchpad/agy-21/spec.md).

---

## 1. Điểm đồng ý mạnh với hướng của chủ app

1. **Luôn bật, không thêm công tắc Cài đặt:** Rất đúng tinh thần `imin`. Màn Cài đặt hiện đã có 6 nhóm (`Bầu trời`, `Linh vật`, `Ngày làm việc`, `Giờ làm`, `Ảnh`, `Sao lưu`); thêm công tắc "Tính tăng ca" cho một chỉ số phụ ẩn khi `= 0` chỉ làm phình form.
2. **Tự tính, không nhập tay, không mục tiêu, không thông báo, không ảnh hưởng streak:** Bảo vệ trọn vẹn nguyên tắc *"Không gây tội lỗi"* và *"Nhật ký mặt"*. Tăng ca không nên biến `imin` thành phần mềm quản lý chấm công gắt gao hay khuyến khích làm việc quá sức (burnout).
3. **Chỉ hiện khi `> 0`, không icon / không màu nổi:** Dùng thuần `sky.inkSecondary` / `Sky.onPhotoSecondary` giúp người không bao giờ tăng ca **không thấy bất kỳ thay đổi nào** trên toàn app.
4. **Đặt tăng ca ở đúng 3 chỗ (Hôm nay sau ra về, Xem ngày, Nhịp tháng), không gắn badge lên lưới Lịch sử / cuộn phim:** Tránh làm loãng hệ thống huy hiệu trên ảnh (`DayCell` và `PhotoCard` hiện đã có `VideoBadge` và `HalfDayBadge` — thêm badge thứ 3 sẽ biến lưới ảnh thành bảng điều khiển).

---

## 2. Điểm không đồng ý / Rủi ro UX cần chủ app chốt trước khi code

### Rủi ro 1 — Ngưỡng `≥ 15 phút` quá nhạy, dễ gây "nhiễu tăng ca" mỗi ngày *(Đề xuất xem xét đổi)*
- **Vấn đề:** Thực tế văn phòng, giờ tan là `18:00` nhưng đóng máy, đi vệ sinh, chờ thang máy, chụp selfie ra về lúc `18:16`–`18:22` xảy ra **gần như mỗi ngày**. Với ngưỡng `15 phút`, app sẽ ghi `"Tăng ca 16p"` vào những ngày hoàn toàn bình thường, và thẻ `Nhịp tháng` hầu như tháng nào cũng hiện `"Tăng ca 2g 10p · 7 ngày"` — làm mất đi ý nghĩa *"chỉ hiện khi thật sự tăng ca, ít gây chú ý"*.
- **Điểm cần chốt:**
  - **Phương án 1A (Hướng gốc của chủ app — `≥ 15 phút`):** Hợp nếu người dùng muốn đối chiếu sát với bảng công công ty tính theo block 15 phút.
  - **Phương án 1B (Khuyến nghị của designer — `≥ 30 phút`, tính đủ phần dư từ `workEnd`):** Ra lúc `18:25` → không hiện tăng ca (màn hình giữ nguyên độ tĩnh). Ra lúc `18:35` → hiện `"Tăng ca 35p"`. Lọc sạch nhiễu dọn đồ/thang máy, giữ đúng cảm giác "thông tin phụ chỉ xuất hiện khi đáng kể".
  - *(Phụ: với ngày không phải ngày làm, nên cân nhắc áp cùng ngưỡng `≥ 15p` hoặc `≥ 30p` để tránh hiện `"Tăng ca 2p"` nếu lỡ chụp nhầm rồi ra ngay.)*

### Rủi ro 2 — Công thức "sau giờ tan" với người làm giờ linh hoạt (đi muộn, về muộn)
- **Vấn đề:** Cài đặt `Vào 9:00 – Tan 18:00` (chuẩn 9 tiếng). Người đến lúc `10:30` và về lúc `19:30` (làm đúng 9 tiếng) vẫn sẽ bị gắn `"Tăng ca 1g 30p"` mỗi ngày — trong khi lại **không có công tắc để tắt** trong Cài đặt.
- **Điểm cần chốt:**
  - **Phương án 2A (Hướng gốc — chỉ so `checkOut − workEnd`):** Đơn giản nhất, cực dễ nhẩm (`Tan 18:00`, `Ra 19:30` = `1g 30p`), không hiểu nhầm việc đi sớm (8:00 → 18:00) là tăng ca.
  - **Phương án 2B (Chặn tăng ca ảo):** Chỉ tính phần dư sau `workEnd` **và** không vượt quá phần dư so với tổng thời lượng lịch:
    `extra = min(checkOut − workEnd, workedMinutes − scheduledMinutes)` (khi `>= ngưỡng`).
    → Đi sớm `8:00 → 18:00`: `afterEnd = 0` → không tính OT. Đi muộn về muộn `10:30 → 19:30`: `worked − scheduled = 0` → không tính OT ảo. Đi đúng/sớm và ở lại muộn `9:00 → 19:30`: tính đủ `1g 30p`.
  - **Đánh giá designer:** Nếu không có công tắc tắt trong Cài đặt, **2B an toàn hơn cho số đông** (nhất là giới tech/creative đi 9:30–10:00, về 18:30–19:00). Nhược điểm duy nhất: người đến `9:20` và ở lại tới `19:00` sẽ thấy `"Tăng ca 40p"` thay vì `"1g"` — hơi khó nhẩm hơn 2A một chút.

### Rủi ro 3 — Ca đêm 0:00–6:00 **khóa người dậy sớm** nếu không có nút thoát *(Không đồng ý nếu bỏ nút thoát)*
- **Vấn đề:** Người quên chụp ra về hôm qua lúc `18:00`, đi ngủ, dậy sớm lúc `5:15`–`5:45` sáng (`Sky.dawn` đã sáng từ `5:00`!) để chấm công hôm nay hoặc bấm `"Hôm nay nghỉ"`. Nếu màn Hôm nay bị khoá cứng vào ca hôm qua tới `6:00` mà không có cách thoát:
  1. Người dùng bị **kẹt cứng 15–45 phút** không chấm công được cho hôm nay.
  2. Nguy hiểm hơn: họ tưởng đang chấm công sáng nay, giữ 1 giây → **ghi nhầm ra về 21 tiếng vào hôm qua** và tạo `11g 30p` tăng ca ảo không sửa được!
- **Giải pháp bắt buộc trong `spec.md`:**
  1. Neo nhãn `"Ca từ hôm qua · Thứ Năm 10/12"` ở **cả** `WorkdayRhythmCard` **và** ngay trên capsule `"Giữ để ra về"` của thẻ selfie.
  2. Đặt nút kính capsule **`"Bỏ qua, sang hôm nay"`** ở chân màn (vị trí `state.action` vốn trống khi đang làm) kèm hộp thoại xác nhận nhẹ (không màu đỏ). Không thêm cài đặt, không cản người làm ca đêm thật, nhưng giải cứu hoàn toàn người quên ra hôm qua dậy sớm.

### Rủi ro 4 — Mốc đóng ca đêm `06:00` cứng so với theo giờ vào (`workStart`)
| Phương án | Cách tính mốc đóng ca | Ưu điểm | Nhược điểm |
|---|---|---|---|
| **3A. Cố định `06:00`** *(Hướng chủ app)* | `hour < 6` | Cực dễ hiểu, không phụ thuộc cài đặt giờ vào, khớp nhịp đa số dân văn phòng (`workStart` 8:00–9:30). | Người cài `Vào 6:00` hoặc `6:30` đi làm sớm từ `5:30` sẽ luôn thấy ca hôm qua (nếu quên ra) đúng lúc cần chấm công. |
| **3B. Tự co theo giờ vào** *(Khuyến nghị thay thế)* | `min(6:00, workStart − 2 giờ)` *(chặn dưới `02:00`)* | Với 90% người dùng (`workStart ≥ 8:00`), vẫn y hệt **`06:00`**. Với người làm ca sớm (`Vào 6:30` → đóng `4:30`; `Vào 7:00` → đóng `5:00`), không bao giờ va vào giờ đi làm sáng. Không cần thêm cài đặt. | Hơi kém "tròn số" nếu giải thích trên giấy, dù thực tế người dùng không thấy đồng hồ đếm ngược. |
| **3C. Theo độ dài ca tối đa** | `min(6:00, checkIn + 18 giờ)` | Loại sớm ca quên chụp từ 7–8h sáng hôm qua (đóng lúc 1–2h đêm). | Người vào `8:30` và thật sự thức chạy deadline tới `3:00` sáng (`18.5h`) bị đóng đúng phút chót → rất ức chế. |

→ **Khuyến nghị:** Chọn **3B (`min(6:00, workStart − 2 giờ)`)** kết hợp nút **`"Bỏ qua, sang hôm nay"`** — vừa giữ nguyên `06:00` cho phần lớn người dùng, vừa an toàn tuyệt đối cho người cài giờ vào sớm.

---

## 3. Lý do các lựa chọn bố cục cụ thể trong `spec.md`

1. **Vì sao đặt dòng tăng ca Hôm nay trong `WorkdayRhythmCard` thay vì trên `TodayCard` (ảnh selfie)?**
   - `WorkdayRhythmCard` là nơi sở hữu toàn bộ chỉ số thời gian (`11:03`, `Vào`, `Tuần`, `Ra`) và dùng trực tiếp token `sky.inkSecondary`.
   - `TodayCard` nằm trên ảnh selfie (nguyên tắc 1: *Selfie là nội dung chính*); thêm dòng chữ thứ 3 lên ảnh sẽ che thêm mặt/người và chật ở Dynamic Type AX5.
2. **Vì sao đặt tăng ca tháng ở đáy `infoBlock` của `MonthSummaryCard` thay vì thêm cột thứ 3 hay nối vào dòng `"5 ngày trọn vẹn · ◐ 1 nửa ngày"`?**
   - Dòng `"5 ngày trọn vẹn · ◐ 1 nửa ngày"` đã gần kín chiều ngang (~220pt bên phải vòng 72pt); nối thêm `"· Tăng ca 3g 20p"` sẽ gãy dòng xấu.
   - Thêm cột `.title2` bold thứ 3 bên cạnh `Giờ đến TB` / `Giờ làm TB` sẽ nâng tăng ca lên ngang hàng chỉ số chính (trái yêu cầu *"thông tin phụ, ít gây chú ý"*) và gây chật ngang trên iPhone nhỏ.
   - Đặt dưới `"Giờ làm TB"` dễ gây hiểu nhầm `3g 20p` là tăng ca trung bình/ngày thay vì tổng tháng.
   - Một dòng `.caption` `sky.inkSecondary` ở đáy `infoBlock` (`"Tăng ca 3g 20p · 2 ngày"`) tách rõ ngữ nghĩa tổng tháng, thẳng lề, giữ nguyên bố cục 2 cột đối xứng, và biến mất hoàn toàn (`0pt`) khi tháng không có tăng ca.
3. **Vì sao ngày không phải ngày làm dùng `"Tăng ca cả ngày"` (bỏ `"Có mặt sớm/muộn …"` ở `DayDetail`)?**
   - Trên `WorkdayRhythmCard`, số lớn phía trên đã ghi `"5:20"`, viết `"Tăng ca cả ngày"` tránh lặp `"5g 20p"` và nói thẳng lý do.
   - Ở `DayDetail`, hiện tại nếu đi làm Thứ Bảy lúc `10:00` (lịch ngày thường `9:00`), app đang hiện `"Có mặt muộn 1 giờ"` — khá vô lý cho ngày nghỉ. Thay bằng `"Tăng ca cả ngày"` vừa tự nhiên vừa đúng nguyên tắc *"Không gây tội lỗi"*.
4. **Vì sao cần `completedOvernightKey` sau khi chụp ra về ca đêm lúc 0–6h?**
   - Nếu `TodayState` nhảy lập tức sang khung ngắm ngày mới ngay khi `store.checkOut` lưu xong lúc `01:20`, người dùng sẽ mất toàn bộ chuỗi phản hồi thưởng (`reveal`, nửa lửa tô đầy, chia bài, tổng giờ làm + tăng ca). Giữ thẻ ca đêm vừa hoàn tất trong phiên kèm nút `"Sang hôm nay"` giúp khép ca trọn vẹn rồi đi ngủ tự nhiên.
5. **Chống xung đột với `CarePrompt`, `HalfDayBadge` và `FilmStrip` lúc 0–6h:**
   - Trong lúc ca đêm mở (`00:00–05:59`), phải loại `yesterdayKey` khỏi danh sách thẻ trái của `FilmStrip` (tránh hiện 2 thẻ của cùng ngày hôm qua cạnh nhau), tắt `CarePrompt` hỏi *"Hôm qua quên chụp ra về?"* và chưa đánh dấu `◐` cho đến khi ca thật sự đóng (sau `6:00` hoặc sau khi bấm `"Bỏ qua, sang hôm nay"`).
6. **Ghi chú ngoài phạm vi đợt này:**
   - `workEnd <= workStart` (người cài lịch làm ca đêm cố định kiểu `22:00 → 06:00`): hệ trục `WorkdayRhythmCard` hiện giả định `workEnd > workStart`, nên giữ ngoài phạm vi đợt này.
   - `TodayWidget`: widget hiện chưa có trạng thái ca đêm; khi chạm widget lúc 0–6h để mở app, `openCameraFromWidget()` sẽ tự theo `TodayState` (mở camera ra về cho ca hôm qua).

---

## 4. Tóm tắt 4 điểm cần chủ app chốt để chuyển sang code

1. **Ngưỡng tăng ca ngày thường:** `15 phút` (hướng gốc) hay `30 phút` *(khuyến nghị)*?
2. **Công thức ngày thường:** chỉ `checkOut − workEnd` (2A) hay chặn tăng ca ảo theo tổng giờ chuẩn `min(afterEnd, worked − scheduled)` (2B)?
3. **Mốc đóng ca đêm:** cố định `06:00` (3A) hay `min(6:00, workStart − 2 giờ)` (3B)?
4. **Nút thoát `"Bỏ qua, sang hôm nay"`** ở chân màn lúc 0–6h: đồng ý giữ để tránh kẹt người dậy sớm?
