# Nghiên cứu: Lấp khoảng trống & Hiệu ứng nền cho *I'm here* (v4)

> **Ngày thực hiện:** 2026-12-10 · **Phạm vi:** Nghiên cứu & dựng mock cho 3 màn (`Hôm nay`, `Lịch sử`, `Cài đặt`) trên nền Hướng B *"Nhịp ngày"* đã duyệt (`docs/explore-v3/b.html`, `DESIGN.md` mục 4). Không sửa mã Swift trong `ios/`.
> **Tham chiếu đo đạc:** Ảnh chụp thật độ phân giải `1206×2622px` (@3x = **`402×874pt`**) tại `docs/screens/v3-h8-t0.png`, `v3-h14-t0-in.png`, `v3-h18-t0-out.png`, `v3-h8-t1.png`, `v3-h23-t0.png`, `v3-h23-t1.png`, `v2-h8-t2.png`, `v2-h23-t2.png`.

---

## 1. Giải phẫu khoảng trống trên 3 màn (đo theo pt trên khung 402×874pt)

### 1.1. Màn Hôm nay (`TodayView`)

| Vùng (từ trên xuống) | Toạ độ Y (pt) | Kích thước (pt) | Hiện trạng trên ảnh `v3-*` | Phán quyết |
|---|---:|---:|---|---|
| Status bar + Dynamic Island | `0 – 62` | `402 × 62` | Vùng an toàn hệ thống | **Giữ nguyên** (nền trời tràn lên đây) |
| Hàng đầu (`Thứ Năm…` + Streak pill) | `72 – 104` | `362 × 32` | Cân đối 2 đầu, sạch | **Giữ nguyên** |
| Thẻ `WorkdayRhythmCard` | `116 – 272` | `370 × 156` | Gọn, đẹp; **riêng vòng 68×68pt khi chưa vào hoàn toàn rỗng** (`v3-h8-t0.png`, `v3-h23-t0.png`) | **Lấp nhẹ bên trong vòng 68×68pt** khi chưa vào (nhân vật chờ / icon theo mùa / vầng sáng chờ) |
| **Khoảng trống trên cuộn phim** | **`272 – 348`** | **`402 × 76`** | Gradient phẳng đứng im hoàn toàn | **Giữ cấu trúc thoáng, lấp bằng không khí** (mây trôi / vầng mặt trời-trăng / sao) — KHÔNG nhét thêm card |
| Cuộn phim `FilmStrip` (thẻ giữa) | `348 – 656` | `216 × 308` (tâm `x: 93–309`) | Đẹp khi đã có selfie; **khung ngắm khi chưa vào tối trơn** `216×308pt` chỉ có 1 dòng chữ; khe trái/phải `37pt` mỗi bên để thẻ xoay 3D | **Giữ khe 37pt cho thở & xoay 3D**; khung ngắm thêm hơi thở tinh tế (nhịp viền / hạt sáng / lời mời ngắn); mép trên thẻ có thể là điểm đậu nhẹ |
| **Khoảng trống dưới cuộn phim** | **`656 – 732`** | **`402 × 76`** | Hoàn toàn trống trơn | **Giữ tối thiểu 28–36pt thở** dưới bóng đổ thẻ (`radius 24, y 14`), phần còn lại mở cho **chân trời mờ** hoặc **1 dòng lời nhắn / khoảnh khắc** |
| **Chân màn (`footerSection`)** | **`732 – 776`** | **`354 × 44`** | Chưa vào: nút `"Hôm nay nghỉ"` (`~140×44pt`). **Đã vào / Đã ra (`v3-h14-t0-in`, `v3-h18-t0-out`):** chỉ 1 dòng `"Kỷ lục 21 ngày"` cao `16pt` nổi lỏm giữa khoảng **`136pt`** (`y: 656–792`) | **Điểm trống lộ nhất của màn Hôm nay!** Nên biến thành điểm neo ấm (lời chào theo giờ + kỷ lục / linh vật nghỉ ngơi / dải chân trời + khoảnh khắc mùa) |
| Tab bar Liquid Glass + Home indicator | `792 – 874` | `402 × 82` | Nổi Liquid Glass | **Giữ nguyên** — nhưng khi nền phía sau có mây/sao/tuyết trôi qua, chính tab bar kính sẽ đẹp hẳn lên nhờ hiệu ứng khúc xạ |

> **Kết luận Hôm nay:** Khoảng **`31%` diện tích màn hình** (`~110.000 pt²`, tăng lên `~35%` sau khi check-in) là bầu trời gradient tĩnh hoàn toàn không có chuyển động hay điểm nhấn thị giác. Tuy nhiên, không gian quanh `FilmStrip` **không phải để nhét thêm ô số liệu** — nó là sân khấu tự nhiên cho **hiệu ứng khí quyển**, **điểm neo ấm ở đáy màn** và **trạng thái vòng tròn rỗng 68pt**.

---

### 1.2. Màn Lịch sử (`HistoryView`)

| Vùng (từ trên xuống) | Toạ độ Y (pt) | Kích thước (pt) | Hiện trạng trên ảnh `v3-h8-t1.png` | Phán quyết |
|---|---:|---:|---|---|
| Safe Area Top | `0 – 62` | `402 × 62` | Vùng an toàn | **Giữ nguyên** |
| Tiêu đề `Lịch sử` + Pill streak | `74 – 116` | `362 × 42` | Cân đối, sắc nét | **Giữ nguyên** |
| Thẻ `MonthSummaryCard` | `132 – 242` | `370 × 110` | Đậm đà, cân đối | **Giữ bố cục**, có thể thêm dấu cảm xúc/mùa nhỏ bên tiêu đề `"Nhịp tháng 12"` |
| Thẻ `MonthGrid` Tháng 12 (2 tuần) | `258 – 462` | `370 × 204` | Các ô T7/CN & tương lai (`x: 270–374`) thoáng, chỉ có số ngày nhỏ | **Giữ thoáng để đọc lịch nhanh**; thêm dấu mùa nhỏ cạnh tên tháng |
| **Hàng đầu trống của Tháng 11** | **`546 – 608`** | **`~305 × 62`** | Ngày 1/11 rơi vào Chủ Nhật → **6 ô T2–T7 bỏ trắng hoàn toàn** giữa màn hình | **Lấp có điều kiện!** Khi một tháng có `leadingBlanks ≥ 4` (xảy ra ~3–4 tháng mỗi năm), đặt một **tem/chú thích tổng kết tháng** gọn trong vùng trống đó (vd. `"Trọn vẹn 21/21 ngày"` + minh hoạ/icon nhỏ) — vừa lấp lỗ hổng tự nhiên, vừa gắn dữ liệu thật |
| Nửa dưới màn khi người dùng mới (1 tháng, 1–2 tuần) | `462 – 792` | `402 × 330` | Trống toàn bầu trời tĩnh | **Lấp bằng hiệu ứng nền sống** + một câu động viên nhỏ ấm áp ở chân danh sách (`"Hành trình mới bắt đầu..."`) |
| Lớp nền sau 2 cấp kính (`summaryGlassCard` & `softGlassCard`) | Toàn màn | `402 × 874` | Gradient đứng yên nên kính mờ trông gần như hộp màu bán trong suốt tĩnh | **Lấp bằng chuyển động nền siêu chậm** (mây/sao/tuyết lướt qua sau thẻ kính) để đánh thức chất liệu Liquid Glass |

---

### 1.3. Màn Cài đặt (`SettingsView`)

| Vùng (từ trên xuống) | Toạ độ Y (pt) | Kích thước (pt) | Hiện trạng trên ảnh `v2-h8-t2.png` | Phán quyết |
|---|---:|---:|---|---|
| Safe Area Top | `0 – 62` | `402 × 62` | Vùng an toàn | **Giữ nguyên** |
| **Hàng tiêu đề `Cài đặt`** | **`74 – 116`** | Trái `140pt`, **phải trống `222 × 42pt`** | Khác hẳn Hôm nay & Lịch sử (đều có pill cân bên phải), Cài đặt lệch hẳn về trái | **Nên lấp nhẹ góc trên phải!** Đặt 1 pill nhỏ ăn theo dữ liệu: trạng thái bầu trời hiện tại (`"Ban ngày · Tự động"`), hoặc linh vật đeo chuông (`"Nhắc 9:00"`), hoặc thẻ mùa (`"Đông · Thg 12"`) |
| Section `Bầu trời` (`SkyPicker`) | `132 – 362` | `370 × 230` | 5 ô xem trước là gradient phẳng tĩnh — hơi khô | **Lấp tinh tế bên trong 5 ô preview**: thêm chi tiết quang học mini (tia sáng, mây, vầng hoàng hôn, trăng & sao) tương ứng với hiệu ứng nền thật |
| Section `Ngày làm việc` | `376 – 536` | `370 × 160` | 7 nút tròn rõ ràng, dễ bấm | **Giữ nguyên** (vùng thao tác cốt lõi, cần rõ ràng tuyệt đối) |
| Section `Giờ làm` | `550 – 840` | `370 × 290` | 4 hàng native `DatePicker` / `Toggle` | **Giữ chuẩn native**; có thể thêm 1 dòng `Toggle` hiệu ứng nền/mùa (tùy hướng) hoặc footer ấm áp khi cuộn hết Form |
| Khoảng thở giữa các section & mép Form (`20pt` 2 bên) | Rải đều | `14–20pt` mỗi khe | Lộ nền tĩnh | Hưởng lợi tự động từ nền trời sống chạy phía sau `sky.surface` bán trong suốt |

---

### 1.4. Nguyên tắc phân ranh: Khoảng nào NÊN lấp vs Khoảng nào PHẢI giữ cho thở

- **NÊN lấp (5 điểm vàng):**
  1. **Vòng tròn rỗng `68×68pt`** trong `WorkdayRhythmCard` khi chưa check-in.
  2. **Khoảng trống chân màn Hôm nay (`y: 656–792pt`)** sau khi đã vào / đã ra (hiện chỉ có 1 dòng `"Kỷ lục 21 ngày"` nhỏ xíu giữa `136pt`).
  3. **Chiều sâu nền bầu trời phía sau các lớp kính** (giải quyết cảm giác "trống tĩnh" của cả 3 màn cùng lúc mà không tăng tải nhận thức).
  4. **Góc trên phải ngang hàng `"Cài đặt"` (`222×42pt`)** và **5 ô `SkyPicker` phẳng**.
  5. **Vùng trống đầu tháng Lịch sử khi `leadingBlanks ≥ 4`** (như hàng 1 Tháng 11 rộng `305×62pt`) và chân danh sách khi ít dữ liệu.
- **PHẢI giữ cho thở (4 vùng cấm):**
  1. **Lề ngang màn hình (`16–20pt`)** và **khoảng cách giữa các thẻ (`12–16pt`)** — theo `better-layout`, khoảng trống giữa nhóm phải ≥ 2× khoảng bên trong nhóm để mắt nghỉ.
  2. **Khe hai bên thẻ selfie (`37pt` mỗi bên)** trong `FilmStrip` — cần không gian cho hiệu ứng `scrollTransition` xoay Y `14°` và tấm ảnh ra về lệch `7°`.
  3. **Bề mặt ảnh selfie (`216×308pt`)** — không dán sticker/badge che khuôn mặt người dùng (`DESIGN.md` nguyên tắc 1: selfie vẫn là ngôi sao chính).
  4. **Vùng chữ trên thẻ kính & Form** — không để hạt sáng, mây trắng gắt hay minh hoạ chạy cắt ngang làm giảm độ tương phản chữ xuống dưới `4.5:1`.

---

## 2. Tham khảo các app nổi tiếng (Phân tích kỹ thuật & cơ chế)

| App | Điều làm xuất sắc | Cơ chế thiết kế / kỹ thuật rút ra cho *I'm here* | Điều KHÔNG nên chép |
|---|---|---|---|
| **Apple Weather** | Nền khí quyển sống toàn màn hình (mây trôi, ánh nắng, sao lấp lánh, tuyết rơi) chạy liên tục **phía sau** các thẻ kính mờ bán trong suốt. | Tách biệt rõ 2 lớp: lớp nền khí quyển (độ tương phản nội tại thấp, chuyển động chậm `15–40s`) và lớp thẻ thông tin dùng material kính. Giữ chữ trên kính luôn ổn định ≥ 4.5:1. | Không vẽ mật độ thời tiết quá dày hay cần API vị trí/mạng (app ta chạy hoàn toàn offline theo giờ & lịch). |
| **Lumy** | Đường cung mặt trời/trăng thật (*sun path*) và ánh sáng "giờ vàng" đổi dần theo phút trong ngày. | Gắn trực tiếp vị trí vầng sáng bầu trời với đồng hồ `now` — người dùng liếc màu & vị trí ánh sáng là biết đang buổi nào trong ngày. | Không hiển thị thuật ngữ nhiếp ảnh phức tạp (golden hour, blue hour). |
| **(Not Boring) Weather** | Vật thể khí quyển 3D/tối giản có chiều sâu parallax tinh tế, phản hồi xúc giác (haptic) ăn khớp với chuyển động. | Parallax cực nhẹ (`±6–10pt`) theo góc nghiêng máy (`CMMotionManager` 20Hz) tạo cảm giác nhìn qua cửa sổ trời thật; tắt hoàn toàn khi Reduce Motion / Low Power Mode. | Không chạy engine 3D/Metal nặng gây nóng máy cho app chấm công mở 2 lần/ngày. |
| **Gentler Streak** | Linh vật **Yorhart** (một hình khối tối giản, 2 mắt, đổi biểu cảm theo trạng thái hoạt động — nghỉ ngơi, sung sức, vừa đủ) và giọng văn **không gây tội lỗi** (*"Take a break"*). | Rất trùng DNA của *I'm here*! Một nhân vật siêu tối giản vẽ bằng `Shape`/`Path` thuần SwiftUI (không cần Lottie nặng), đổi biểu cảm trực tiếp theo `TodayState.Kind` & `streak`. | Không làm linh vật to hơn thẻ selfie; giữ ở kích thước `28–48pt` làm bạn đồng hành khiêm tốn. |
| **Finch** | Linh vật bé chào theo khung giờ, có phản hồi ngắn cực ấm khi hoàn thành thói quen hàng ngày. | Lời chào theo khung giờ + hành động hoàn thành có micro-animation dưới `1.2s` (nhảy vui, tung vài tia sáng nhỏ) khiến thao tác lặp 200 ngày/năm vẫn dễ mến. | Không gamification nặng (cấp độ, tiền xu, cửa hàng trang phục — ngoài phạm vi `DESIGN.md` mục 8). |
| **Headspace** | Các khối hình học hữu cơ "thở" chậm bằng nội suy mềm, mang lại cảm giác bình tĩnh thay vì hối thúc. | Dùng nhịp thở `16–24s` cho điểm giữa `MeshGradient` và vầng hào quang; không dùng chuyển động giật hay đếm ngược gây áp lực. | Không biến app thành app thiền màu cam-vàng đặc cứng làm mất bảng 4 khung trời. |
| **Structured** | Trục thời gian trong ngày sạch sẽ, kèm icon nhỏ mang tính cá nhân hoá nhẹ theo ngữ cảnh sự kiện. | Dùng icon tinh giản gắn với dữ liệu thật (mùa hiện tại, tháng trọn vẹn `21/21`, nhắc giờ vào) đặt ở những điểm neo còn trống như góc tiêu đề Cài đặt hoặc đầu tháng Lịch sử. | Không nhồi nhiều icon màu sặc sỡ làm vỡ hệ màu đơn sắc `ink` + 1 `accent` cam. |

---

## 3. Ý tưởng "Dễ thương" gắn chặt với dữ liệu thật trong app

> **Nguyên tắc vàng:** Mọi chi tiết dễ thương phải **đọc từ dữ liệu có sẵn** (`AttendanceData`, `TodayState`, `Sky`, `Calendar`), không phải hình dán vô nghĩa. Khi trạng thái đổi, chi tiết cũng đổi theo.

| # | Ý tưởng | Gắn với dữ liệu nào | Phản ứng theo trạng thái / thời điểm | Độ dễ thương | Độ đẹp | Công sức | Rủi ro |
|---|---|---|---|---:|---:|---:|---|
| 1 | **Linh vật tối giản "Đốm"** (hạt nắng/mây tròn vẽ bằng `Path` SwiftUI, 2 mắt chấm + má hồng, đổi màu theo `Sky`) | `TodayState.Kind`, `sky`, `streak` | • Chưa vào: ngồi trong vòng 68pt vẫy tay chờ<br>• Đã vào: đậu trên mép thẻ selfie, mắt cười<br>• Đã ra: nằm cuộn / vẫy tạm biệt ở chân màn<br>• Nghỉ: đắp mây ngủ `zZz`<br>• Streak ≥ 7: đội sao nhỏ trên đầu | **5/5** | 4/5 | M | Nhẹ: lệch nguyên tắc 1 `DESIGN.md` cũ ("không linh vật"), cần chủ app duyệt nới lỏng |
| 2 | **Vầng Mặt trời / Mặt trăng đi theo cung giờ thật** | `now` (05:00–19:00 / 19:00–05:00), `sky` | Di chuyển theo cung parabol trên phần trời trên cùng; ban đêm là trăng lưỡi liềm (hoặc trăng rằm vào rằm âm lịch!) | 3/5 | **5/5** | S | Rất thấp: mờ nhẹ sau lớp kính, không giảm tương phản |
| 3 | **Chòm sao theo chuỗi Streak ban đêm** | `store.streak(today:)`, `sky == .night` | Streak 0–2: vài sao rải rác; Streak 3–6: cụm sao sáng hơn; Streak ≥ 7: các sao nối nhau thành **chòm sao mảnh** (số đỉnh = `min(streak, 12)`); Streak ≥ 14: thêm sao băng hiếm mỗi 18s | 4/5 | **5/5** | S–M | Thấp: chỉ hiện rõ ở `night`, ban ngày dùng hạt nắng thay thế |
| 4 | **Đàn chim / cánh én bay ngang thoáng qua khi sáng sớm & hoàng hôn** | `sky == .dawn \|\| .dusk`, `state.kind == .checkedIn` | Chỉ xuất hiện 1 lượt chậm rãi 2–3 cánh chim silhouette mờ (`12%` opacity) ở nền trời cao khi vừa có mặt buổi sáng hoặc lúc tan tầm hoàng hôn | 4/5 | 4/5 | S | Thấp: nếu lặp quá nhanh dễ rối, cần chu kỳ dài (>30s) |
| 5 | **Lời chào ấm theo khung giờ & trạng thái** | `now` (giờ), `TodayState.Kind`, `streak`, `bestStreak` | Thay vùng trống chân màn bằng 1 dòng ngắn: sáng sớm *"Sáng tốt lành · Giữ nhẹ để bắt đầu"*, đã vào sớm *"Sớm 48 phút, ngày mới nhẹ tênh"*, đi muộn *"Có mặt là vui rồi · Kỷ lục 21 ngày"*, đêm khuya *"Khuya rồi, nhớ nghỉ ngơi nhé"* | 4/5 | 4/5 | **XS** | Rất thấp: chữ thuần `inkSecondary`, đạt ≥ 4.5:1 tự nhiên |
| 6 | **Chi tiết theo mùa & lễ Việt Nam (hoàn toàn offline)** | `Calendar.current` (dương lịch) + `Calendar(identifier: .chinese)` (âm lịch built-in của Foundation!) | • **Noel / Đông (1–31/12 — hôm nay 10/12/2026):** bông tuyết 2 lớp rơi chậm + dây ánh đèn ấm mờ ban đêm + chân trời tán thông mờ 8%<br>• **Tết Nguyên đán (25 Chạp – mùng 7 ÂL):** cánh hoa mai/đào rơi nhẹ + lồng đèn đỏ mờ góc trời<br>• **Trung thu (10–17/8 ÂL):** trăng rằm to tròn + đèn ông sao nhỏ lơ lửng<br>• **Hạ (Thg 5–8):** hạt nắng & đom đóm đêm<br>• **Thu (Thg 9–11):** 2–3 chiếc lá vàng nhẹ bay ngang | **5/5** | **5/5** | M | Trung bình: nếu vẽ quá sặc sỡ dễ sến; phải giữ độ mờ thấp (`10–35%`), nét mảnh, có nút tắt trong Cài đặt |
| 7 | **Tem tổng kết lấp hàng trống đầu tháng Lịch sử** | `month.leadingBlanks >= 4`, `month.presentDays`, `month.requiredDays` | Khi đầu tháng trống ≥ 4 ô (như Tháng 11), đặt 1 tem nhỏ trong vùng trống: *"Trọn tháng 21/21"* kèm icon/linh vật đội vương miện nhỏ | 4/5 | 4/5 | **XS** | Rất thấp: tự ẩn khi tháng chỉ trống 0–3 ô |
| 8 | **Dấu mùa / thành tích bên tên từng tháng Lịch sử** | `month.month`, `month.attendanceRatio == 1` | Tháng 12 có bông tuyết nhỏ, Tháng 11 có lá thu, Tháng 1–2 có bông hoa 5 cánh; tháng đạt 100% thêm chấm sao cam dịu | 3.5/5 | 4/5 | **XS** | Rất thấp |
| 9 | **Pill trạng thái sống góc trên phải màn `Cài đặt`** | `skyMode`, `sky`, `remindersOn`, `workStart` | Lấp khoảng trống `222×42pt` ngang hàng chữ `"Cài đặt"`: hiện mini-pill `"Ban ngày · Tự động"` hoặc Đốm đeo chuông `"Nhắc 9:00"` hoặc `"Đông · Thg 12"` | 3.5/5 | 4.5/5 | **XS** | Rất thấp: tăng tính nhất quán 3 màn hình |
| 10 | **Cảnh mini bên trong 5 ô `SkyPicker`** | `Sky.Mode.allCases` | Mỗi ô xem trước không còn là màu phẳng mà có 1–2 yếu tố siêu tinh tế (tia bình minh, mây trắng, mặt trời lặn, trăng + 3 chấm sao) | 3.5/5 | **5/5** | **XS** | Không có |
| 11 | **Chân trang ấm áp cuối Form `Cài đặt`** | `store.data.checkins.count` | Khi cuộn xuống đáy Form, hiện dòng nhỏ dịu mắt: `"I'm here · Đã đồng hành 26 ngày cùng bạn"` (kèm chấm Đốm / dấu mùa) | 4/5 | 3.5/5 | **XS** | Không có |

> **Điểm cộng kỹ thuật lớn của iOS Foundation:** `Calendar(identifier: .chinese)` có sẵn trong iOS 18+ cho phép tính chính xác mùng 1 Tết Nguyên đán và rằm Trung thu (15/8 âm lịch) **100% offline, không cần server, không cần bảng tra cứng theo năm**!

---

## 4. Phân tích kỹ thuật các hiệu ứng nền trong SwiftUI (iOS 18+, Swift 6)

### 4.1. Bảng so sánh từng hiệu ứng

| Hiệu ứng | Cách làm chuẩn SwiftUI | Chi phí CPU / GPU / Pin | Giảm thiểu khi Reduce Motion / Low Power / nền ẩn | Bảo toàn tương phản chữ (≥ 4.5:1) |
|---|---|---|---|---|
| **1. `MeshGradient` thở chậm** | `TimelineView(.animation(minimumInterval: 1/20, paused: isPaused))` tính offset sin cực nhỏ (`±0.045`) cho 3 điểm giữa của `MeshGradient` 3×3 (`[0.62 + dx, 0.38 + dy]`). Không đổi màu 9 đỉnh nên `SkyTests` giữ nguyên 100%! | **Rất thấp** (~1–2% GPU, chạy trực tiếp shader nền của SwiftUI ở 20fps). | Khi `reduceMotion \|\| isLowPower \|\| scenePhase != .active`: đặt `paused: true`, trả về tọa độ gốc `[0.62, 0.38]`. | **An toàn tuyệt đối** — 9 màu đỉnh không thay đổi, tương phản giữ nguyên theo `SkyTests.secondaryInkContrast`. |
| **2. Mây lụa trôi đa lớp** | 1 `Canvas` duy nhất (`TimelineView` 24fps) vẽ 3–4 cụm mây bằng `GraphicsContext.fill` với `RadialGradient` trắng mờ (`opacity 0.16–0.32` ban ngày, `0.06` ban đêm), dịch chuyển `x = (baseX + t * speed) mod (w + pad)`. Không tạo nhiều `View` + `.blur()`. | **Thấp** (~2–4% GPU nếu vẽ gradient mềm trong `Canvas` thay vì `.blur(radius: 30)` nhiều lớp). | `paused: true` → mây đứng yên đẹp như tranh tĩnh ở vị trí cố định, không biến mất đột ngột. | Mây ban ngày dùng trắng mờ `≤ 0.28` trên nền sáng (`ink` #1C1A2E tối → tương phản chữ **thậm chí còn tăng** nhẹ!). Ban đêm giới hạn `opacity ≤ 0.06` để không làm sáng nền sau chữ trắng `#F7F2FF`. |
| **3. Hạt bụi nắng (ngày) & Sao lấp lánh / Sao băng (đêm)** | 1 `Canvas` chung với mây (`TimelineView` 24–30fps). Mảng `struct StarSeed` cố định `let` (24–32 hạt sinh xác định theo seed, không cấp phát bộ nhớ trong `Canvas`). Lấp lánh bằng `0.35 + 0.65 * sin(t * freq + phase)`. Sao băng: mỗi 18s vẽ 1 `LinearGradient` đoạn thẳng lướt trong `0.7s`. | **Rất thấp** (~1–2% CPU/GPU cho ≤ 35 particle hình học đơn giản trên `Canvas`). | Khi `reduceMotion`: tắt sao băng và chuyển động trôi, giữ sao ở độ sáng tĩnh dịu. Khi `isLowPower`: tắt `TimelineView`, vẽ 1 frame tĩnh. | Hạt có bán kính nhỏ (`1.2–2.8pt`) và `opacity ≤ 0.55`; vùng chữ chính đã nằm trong `glassCard` / `softGlassCard` nên không bao giờ bị nhiễu nét chữ. |
| **4. Vầng Mặt trời / Mặt trăng cung giờ** | `Canvas` hoặc `Circle` + `RadialGradient` định vị theo tỷ lệ giờ trong ngày (`hourFloat`). Không cần chạy 30fps — chỉ cần cập nhật cùng nhịp `TimelineView(.everyMinute)` hiện có của `SkyBackground`! | **Gần như 0%** (cập nhật 1 lần/phút). | Luôn hiển thị tĩnh đẹp kể cả khi Reduce Motion / Low Power Mode bật! | Đặt vầng sáng ở độ mờ `0.20–0.35` (sáng) / `0.15` (đêm), tâm lệch góc trên phải phía trên thẻ kính, tránh đè trực tiếp lên dòng chữ ngày bên trái. |
| **5. Tuyết / Hoa đào / Đom đóm theo mùa** | Dùng cùng 1 `Canvas` khí quyển (`TimelineView` 24–30fps), số hạt giới hạn **`16–24` hạt** chia 2 lớp xa/gần (tọa độ xác định bằng hàm `t`, không lưu mutable state mảng vật lý để tránh cấp phát mỗi frame). | **Thấp** (~2–4% CPU/GPU ở 24fps). | Khi `reduceMotion`: tắt rơi, chỉ giữ vài chấm sương/hoa tĩnh mờ ở vùng viền trên & dưới. Khi `isLowPower`: dừng animation (`paused: true`). | Bông tuyết/cánh hoa giữ nhỏ (`2–5pt`), độ mờ `0.25–0.55`, ưu tiên phân bố vùng ngoài khung thẻ hoặc ẩn nhẹ qua lớp kính mờ. |
| **6. Parallax nghiêng máy (CoreMotion)** | `CMMotionManager` (`deviceMotionUpdateInterval = 1/20`), lọc thông thấp (*low-pass filter*) góc `roll`/`pitch`, chỉ dịch chuyển lớp bầu trời/mây `±8pt` qua `.offset` hoặc tham số `Canvas`. **KHÔNG đặt vào `@Environment`** (tránh kích vẽ lại toàn cây view theo `swiftui-pro/references/performance.md`). | **Trung bình-thấp** (cảm biến gyro + cập nhật 20Hz; tốn pin hơn animation thuần nếu chạy liên tục). | Tắt hoàn toàn khi `reduceMotion \|\| isLowPower \|\| scenePhase != .active` (gọi `stopDeviceMotionUpdates()` ngay khi rời app). | Không ảnh hưởng tương phản; biên `scaleEffect(1.04)` để không hở viền đen khi nghiêng. |
| **7. Linh vật "Đốm" (Vector + `phaseAnimator`)** | Vẽ 100% bằng SwiftUI `Shape` / `Canvas` (không ảnh bitmap, không Lottie). Nhịp thở/chớp mắt dùng `.phaseAnimator` hoặc `TimelineView(.periodic)` mỗi 4–6 giây chớp mắt 1 lần (`0.15s`), **không chạy vòng lặp 60fps liên tục**. | **Cực thấp** (<1% CPU, chỉ animate khi chớp mắt hoặc khi đổi trạng thái `TodayState`). | Khi `reduceMotion`: bỏ nhún/lắc, chỉ đổi biểu cảm bằng crossfade `0.25s`. | Linh vật đặt ở vùng trống đã quy hoạch (trong vòng 68pt, trên mép thẻ, cạnh footer), không nằm dưới lớp chữ. |

### 4.2. Kiến trúc tiết kiệm pin & tuân thủ P2-23 (không làm re-render TabView)

Theo phân tích code hiện tại (`ContentView.swift` P2-23 và `SkyBackground.swift`):
- Toàn bộ hiệu ứng nền phải nằm **bên trong `SkyBackground`** (một leaf view độc lập) — tuyệt đối không đưa biến `phase` hay `now` theo giây vào `@Environment`.
- Dùng một `@Observable final class AmbientPowerMonitor` nhẹ lắng nghe `NotificationCenter.default.notifications(named: .NSProcessInfoPowerStateDidChange)` để cập nhật `isLowPowerModeEnabled`.
- Cổng tắt chung cho mọi `TimelineView` nền:
  ```swift
  let pauseAmbient = reduceMotion || isLowPower || scenePhase != .active
  TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: pauseAmbient)) { context in
      // Vẽ 1 Canvas duy nhất cho mây + hạt + sao + mùa
  }
  ```
- **Lưu ý độ tương phản ban ngày vs ban đêm:**
  - Ban ngày (`dawn`, `day`, `dusk`): chữ `ink` tối (`#1C1A2E`) và `inkSecondary` (`80%`). Mọi hiệu ứng sáng (mây trắng, nắng vàng nhạt, tuyết trắng) **không làm giảm** tương phản của chữ tối; ngược lại, tuyệt đối không vẽ hình khối **tối** (như chân trời quá đậm) nằm phía sau chữ tối `inkSecondary`! (Ví dụ chân trời tán thông ở Hướng C phải giới hạn opacity `≤ 0.08` ban ngày, hoặc dùng tông sáng hơn/nhạt hơn vùng chữ).
  - Ban đêm (`night`): chữ `ink` sáng (`#F7F2FF`). Mọi hiệu ứng sáng (trăng, mây, tuyết, đèn ấm) phía sau vùng chữ phải giữ `opacity ≤ 0.14` hoặc đặt bên dưới `glassCard` tối (`white 9–12%`) có scrim nhẹ để chữ luôn đạt **≥ 4.5:1**.

---

## 5. Phản hồi khi có mặt (Check-in Celebration) — Đẹp hơn mà vẫn < 1,5 giây

### Hiện trạng (`TodayView.swift` + `Motion.swift`)
- `0.00s`: Ảnh selfie mở ra (`spring(0.6, bounce: 0.15)`, blur `12→0`, scale `1.08→1`), viền cam mờ đi (`0.2s`).
- `0.15s`: Dòng trạng thái đổi sang `"Có mặt sớm 48 phút"` / `"Có mặt là được rồi"`.
- `0.35s`: Số streak nhảy (`numericText`, `spring(0.5)`), icon `flame.fill` nảy `.bounce.up`, rung haptic `.success`.
- **Tổng thời gian hiện tại:** ~`0.90s`. Sạch và chắc chắn, nhưng hơi "im ắng" trên nền bầu trời rộng — chưa có khoảnh khắc làm người dùng mỉm cười sau 1 giây giữ thẻ.

### 4 nâng cấp đề xuất (mỗi phương án đều ≤ 1,25s, không chặn thao tác, lặp 200 lần vẫn dễ chịu)

| Phương án | Kịch bản thời gian (Timeline) | Tổng thời lượng | Chi tiết Reduce Motion | Hợp với hướng nào |
|---|---|---:|---|---|
| **1. Tia sáng bung nở (*Sunburst Ripple*)** | `0.00s`: Ảnh selfie reveal + 1 vòng hào quang cam-vàng mỏng (`accentLight`) nở từ viền thẻ `1.0→1.22` rồi tan (`0.55s`)<br>`0.15s`: 6–8 hạt nắng mảnh bay cong nhẹ từ đỉnh thẻ lên hướng pill streak (`0.65s`)<br>`0.35s`: Streak tăng + lửa nảy + 1 nhịp sáng dịu trên nền trời (`+6%` brightness rồi về `0` trong `0.5s`) | **`1.05s`** | Bỏ hạt bay & vòng nở; chỉ giữ 1 nhịp ấm nhẹ quanh pill streak (`opacity 0→0.3→0`, `0.35s`) + `.success` haptic | **Hướng A (Bầu trời sống)** |
| **2. Đốm nhảy vui (*Companion Hop*)** | `0.00s`: Ảnh selfie reveal<br>`0.12s`: Đốm từ vòng 68pt nhảy 1 cung mềm sang đậu trên mép trên thẻ selfie (`spring(0.45, bounce: 0.35)`)<br>`0.35s`: Đốm nhắm mắt cười `^ ◡ ^` + bung 3 ngôi sao nhỏ trên đỉnh đầu (`0.55s`) + streak tăng + dòng lời khen đổi câu mới | **`1.15s`** | Đốm đổi vị trí & biểu cảm bằng crossfade `0.25s`, không nhảy cung | **Hướng B (Bạn đồng hành)** |
| **3. Khoảnh khắc bung nhẹ (*Seasonal Spark*)** | `0.00s`: Ảnh selfie reveal + viền thẻ lóe sáng ấm 1 nhịp (`0.35s`)<br>`0.10s`: 10–12 hạt theo mùa (bông tuyết ánh vàng tháng 12 / cánh mai Tết / sao Trung thu) bung tỏa từ mép thẻ rồi chậm dần tan biến (`0.95s`)<br>`0.35s`: Streak tăng + vòng tiến độ bắt đầu chạy cung cam đầu tiên | **`1.15s`** | Không bung hạt; thay bằng viền sáng ấm mảnh + crossfade chữ | **Hướng C (Mùa & Khoảnh khắc)** |
| **4. Phiên bản cột mốc đặc biệt (Streak 7 / 14 / 21 / 30 ngày)** | Chạy đúng hiệu ứng cơ bản ở trên + thêm **1 câu chúc ngắn** trong dòng chân màn (vd. `"Tròn 1 tuần liền mạch!"`) và kéo dài hào quang thêm `0.2s` | **`1.35s`** | Giữ dòng chúc mới + haptic `.success` | **Áp dụng cho cả 3 hướng** |

> **Tuân thủ `impeccable/reference/delight.md`:** Toàn bộ phản hồi diễn ra song song trên lớp overlay không chặn chạm (`allowsHitTesting(false)`). Người dùng muốn chuyển tab hay đóng app ngay sau 0.2s vẫn mượt mà 100%, không bị bắt chờ animation xong.

---

## 6. Bảng tổng hợp chấm điểm 3 hướng thiết kế (v4)

| Tiêu chí (thang 5) | Hướng A · Bầu trời sống | Hướng B · Bạn đồng hành ("Đốm") | Hướng C · Mùa & Khoảnh khắc |
|---|---:|---:|---:|
| **Độ dễ thương** | 3.2 / 5 *(dịu dàng, thơ)* | **5.0 / 5** *(có hồn, biểu cảm rõ)* | 4.4 / 5 *(ấm áp, giàu không khí)* |
| **Độ đẹp & sang (chuẩn iOS)** | **5.0 / 5** *(Apple Weather / Lumy)* | 4.3 / 5 *(Finch / Gentler Streak)* | 4.6 / 5 *(giàu chiều sâu quanh năm)* |
| **Lấp khoảng trống 3 màn hiệu quả** | 4.2 / 5 *(lấp bằng không khí & ánh sáng)* | **4.9 / 5** *(lấp trúng từng lỗ hổng cụ thể)* | 4.6 / 5 *(lấp bằng mùa, chân trời & khoảnh khắc)* |
| **Giữ nguyên ngôi vị của ảnh Selfie** | **5.0 / 5** | 4.3 / 5 *(nếu giữ Đốm nhỏ ≤ 44pt)* | 4.7 / 5 |
| **Gắn chặt dữ liệu thật của app** | 4.6 / 5 *(giờ, streak → chòm sao)* | **5.0 / 5** *(mọi `TodayState.Kind`, streak, tháng)* | 4.6 / 5 *(ngày âm/dương, streak, tháng)* |
| **Công sức code SwiftUI** | **S–M** (~1,5–2 ngày) | **M** (~2–3 ngày) | **M–L** (~3–4 ngày cho đủ 4 mùa) |
| **Rủi ro pin / CPU** | Thấp (1 `Canvas` 24fps + Mesh thở 20fps) | **Rất thấp** (vector + blink định kỳ) | Thấp–TB (1 `Canvas` 24fps + 4 bộ cấu hình mùa) |
| **Rủi ro tương phản / rối mắt** | Thấp (cần tiết chế độ sáng mây đêm) | Thấp (cần không che chữ/mặt selfie) | Trung bình (cần tiết chế tuyết/hoa để không sến, có nút tắt) |
| **Độ bám `DESIGN.md` gốc** | **100%** (mở rộng tự nhiên mục 2) | Điều chỉnh nhẹ mục 1 (*thêm linh vật tối giản*) | Điều chỉnh nhẹ mục 1 & 2 (*thêm lớp mùa*) |

### Gợi ý hướng trộn tiềm năng ("A + B nhẹ" hoặc "A + C nhẹ")
- **Bầu trời sống (Hướng A)** là lớp nền gần như **bắt buộc có** vì nó giải quyết vấn đề chung của cả 3 màn (nền tĩnh làm Liquid Glass mất tác dụng) với chi phí pin rất thấp và giữ 100% chuẩn thẩm mỹ Apple.
- Trên lớp nền A đó, chủ app có thể chọn thêm **hoặc** linh vật bé "Đốm" (Hướng B) nếu thích cảm giác có người bạn chờ mình mỗi sáng, **hoặc** gói mùa nhẹ theo lịch âm/dương Việt Nam (Hướng C) nếu thích app luôn mới mẻ mỗi dịp Noel / Tết / Trung thu. Chi tiết đề xuất cuối nằm trong [`README.md`](README.md).
