# Khảo sát giao diện khối thông tin & lịch sử (iOS 2025–2026)

> **Phạm vi & nguồn:** Khảo sát 16 bộ ảnh App Store có sẵn trong `docs/research/*.png`, ảnh app hiện tại (`docs/screens/v2-*.png`), bản mock bị loại (`docs/mocks/v3-info-cards.png`), Apple HIG (Layout, Typography, Materials / Liquid Glass iOS 26, Charts) và dữ liệu quy chuẩn trong `.agy-skills/` (`impeccable`, `better-layout`, `better-typography`, `better-ui`, `ui-ux-pro-max`, `swiftui-pro`).
> **Lưu ý mạng:** Môi trường sandbox không có kết nối mạng nên chưa chạy được `study.mjs` chụp trang web giới thiệu trực tiếp; mọi nhận xét về app tham khảo dựa trên ảnh thật trong `docs/research/` và kiến thức chuẩn HIG / ứng dụng gốc của Apple.

---

## 1. Vì sao hiện tại chưa ổn & vì sao mock `v3-info-cards` bị chê "còn quá xấu"

### Bản hiện tại (`v2-h8-t0`, `v2-h8-t0-in`, `v2-h17-t0-out`, `v2-h8-t1`)
- **Màn Hôm nay:** Cụm `THỨ NĂM, 10 THÁNG 12` + giờ `8:12` (88pt) + dòng trạng thái căn trái trơ trọi ở góc trên trái, để khoảng trống lớn lệch hẳn sang phải trong khi thẻ selfie nằm chính giữa — bố cục thiếu đối trọng ("thiếu, không cân đối"). Khi đã vào, `8:12` lặp lại ở giờ lớn và dòng phụ. Dòng streak + kỷ lục phía dưới trôi lơ lửng giữa hai `Spacer`.
- **Màn Lịch sử:** 4 con số (`5`, `8:44`, `9:11`, `21`) đứng trần trên nền trời, khoảng cách ngang không đều, thiếu khung gom nhóm nên nhìn rời rạc. Mỗi tháng chỉ có mỗi tên `Tháng 12` trần trụi, chưa gom lưới vào một đơn vị có đầu–đuôi và tóm tắt tháng.

### Mock cũ (`docs/mocks/v3-info-cards.png`) — 6 lỗi chí mạng
1. **Tranh chấp tiêu điểm (3 vật thể nặng ngang nhau):** Giữ nguyên giờ 88pt phía trên, lại nhét thêm hộp kính 3 cột + thanh tiến độ + vạch chia + dòng streak ở giữa, đẩy thẻ selfie tụt sát thanh tab. Mắt không biết nhìn vào đâu trước.
2. **Kiểu bảng tính văn phòng / template AI:** Nhãn chữ hoa li ti 11px (`GIỜ VÀO`, `GIỜ VỀ`, `TUẦN NÀY`) kẹp giữa các vạch dọc `1px` và vạch ngang `1px`. Biến một app nhật ký ấm áp thành bảng chấm công nhân sự.
3. **Bằng phẳng — không có thứ bậc số:** Ba số trong thẻ Hôm nay cùng cỡ 24pt đậm như nhau; bốn số Lịch sử bị nhét chung vào một viên thuốc chia 4 ô bằng nhau (22pt đều tăm tắp). Không có con số "nhân vật chính".
4. **Hộp kính chồng hộp kính giống hệt nhau:** Trên Lịch sử, 3 khối cùng nền `rgba(255,255,255,.42)`, cùng bo `24px`, xếp chồng liên tiếp làm bầu trời sống phía sau bị che mờ thành phông nền vô nghĩa (ngược nguyên tắc Liquid Glass: dùng kính tiết chế cho lớp nổi/điều hướng, không bọc kính mọi thứ cùng một kiểu).
5. **Trái nguyên tắc "không gây áp lực":** Hiển thị ô `CÒN LẠI 3:55` biến màn đang làm thành đồng hồ đếm ngược.
6. **Chi tiết dựng mock thô:** Hình người giả bằng hai hình tròn/bán nguyệt quá thô làm hỏng cảm giác ảnh thật; thanh tab vẽ tạm bằng ô vuông/chấm tròn thay vì icon nét đều chuẩn SF Symbols + kính nổi iOS 26.

---

## 2. Khảo sát các app iOS xuất sắc (2025–2026)

| Nhóm / App | Nguồn | Cách xử lý "hôm nay + tiến độ + streak" & "lịch sử tháng" | Điểm đáng học cho *I'm here* |
|---|---|---|---|
| **Apple Weather** (iOS 18–26) | HIG + iOS native | Nền bầu trời toàn màn; cụm tiêu điểm trên cùng **căn giữa hoặc gom gọn thành 1 khối duy nhất** (nhiệt độ cực lớn + 1 câu ngắn + cặp biên độ cao/thấp). Các mô-đun bên dưới là **vật liệu mờ mỏng** (tinted translucency), có tiêu đề nhỏ kèm icon đồng bộ, **không lồng hộp trong hộp**. | Trên nền trời sống, chỉ giữ **1 mô-đun thông tin mạch lạc**, chữ đặt trực tiếp hoặc trong đúng 1 lớp vật liệu thống nhất có độ trong cao. |
| **Apple Fitness / Activity** | HIG + iOS native | Vòng tròn tiến độ (ring) là **ngôn ngữ thị giác duy nhất** cho cả hôm nay lẫn lịch sử (mỗi ô lịch là bản thu nhỏ của chính vòng đó). Số chính cực đậm, số phụ ghép gọn thành hàng phụ bên cạnh thay vì chia 3–4 cột đều. | Tiến độ ngày làm (9:00 → 18:00) có thể kể bằng **1 đường/vòng trực quan** thay vì 3 con số `Đã làm / Còn lại / Tuần này`. |
| **Gentler Streak** (ADA 2024) | `docs/research/s-Gentler_Streak.png` | Dùng **câu chữ ấm áp kiểu biên tập** ("Today Feels Great" + 2 dòng giải thích tự nhiên) dẫn dắt trước mọi con số. Ở màn Sleep, chỉ số được chia **lưới 2×2 thoáng, không vạch kẻ**, mỗi ô gồm số đậm + nhãn bình thường + chấm trạng thái ngắn ("Normal", "As Usual"). | Nhóm bằng **khoảng trắng**, bỏ vạch chia dọc/ngang; đặt giọng văn tử tế làm nhân vật chính thay vì nhãn viết hoa khô cứng. |
| **Structured** (ADA finalist) | `docs/research/s-Structured_Day_Planner.png` | Dải tuần `T2–CN` cực gọn dưới tiêu đề ngày, hôm nay khoanh tròn màu accent; tiến trình ngày đọc theo **trục thời gian (timeline)** có mốc giờ rõ, dễ định vị "mình đang ở đâu trong ngày". | Mốc `9:00 — hiện tại — 18:00` đọc như một hành trình trong ngày, không phải đồng hồ đếm ngược. |
| **Lumy** & **Tide Guide** (ADA 2026) | `docs/research/t-Lumy_sun.png`, `t-Tide_Guide.png` | Dùng **cung mặt trời / đường cong dữ liệu** đặt trực tiếp trên nền bầu trời sâu; mốc giờ (`Solar Noon`, `Sunset`) xếp thẳng hàng tabular gọn gàng, không có hộp thừa. | Một **cung nắng / thanh hành trình ngày làm** mảnh đặt hài hòa với bầu trời biến giờ vào–ra thành hình ảnh giàu cảm xúc. |
| **The Outsiders** (ADA 2026 finalist) | `docs/research/t-The_Outsiders.png` | **1 số chủ đạo cực lớn** (`1.27`, `95%`) + 1 đoạn nhận xét ngắn ngay bên dưới; bên dưới là lịch sử có nhịp độ rõ (`W14…W19`, ma trận trực quan). Không bao giờ để 4 số ngang hàng nhau. | Phân cấp mạnh tay: trên Lịch sử, tách rõ **1 số chính (streak hoặc tỉ lệ đi làm tháng)** nổi bật hẳn so với 2–3 chỉ số phụ. |
| **How We Feel** & **Daylio** & **Bears Gratitude** | `docs/research/s-How_We_Feel.png`, `s-Daylio.png`, `s-Bears_Gratitude.png` | Lịch sử là **bộ sưu tập ký ức**, không phải bảng thống kê. *How We Feel* dùng nền sạch + lưới lịch gọn không viền dày; *Bears Gratitude* và *Apple Journal* cho thẻ nội dung thở rộng rãi, ngày tháng gọn như trang nhật ký. | Ở tab Lịch sử, **lưới ảnh selfie** phải là ngôi sao; khung tháng phải nhẹ, bo đồng tâm với ô ảnh, không biến lưới thành bảng dữ liệu nặng nề. |
| **Opal** (ADA 2025) & **Rise** | `docs/research/t-Opal_Screen.png`, `s-Rise_sleep_tracker.png` | *Opal* giữ **1 vòng sáng trung tâm** (`1h 23m`) và chỉ 2 dòng so sánh gọn phía dưới (`Usually` / `This week`), không chia 3 cột. *Rise* dùng 1 thẻ lớn nổi + 2 ô con bất đối xứng. | Bento **bất đối xứng** (1 ô chính lớn + 2–3 ô phụ nhỏ) tạo thứ bậc tức thì hơn hẳn hàng 4 cột đều. |
| **Streaks** / **Things 3** / **Clock** / **Timing** | iOS native & indie chuẩn HIG | *Things 3* gom theo không gian trắng tinh tế, đường phân cách cực hiếm. *Apple Clock* dùng `monospacedDigit` cỡ lớn, chữ phụ đặt gọn trên cùng một trục. *Timing/Clockify* bản tốt hiện thanh đoạn giờ làm (`8:12 — 17:45`) kèm tổng giờ làm tròn, tránh đếm từng phút còn lại. | Mọi số giờ phải bật `tabular-nums` (`monospacedDigit`); tổng tuần hoặc giờ làm dùng làm ngữ cảnh nhẹ chứ không tạo áp lực KPI. |

---

## 3. 10 "nước đi" cụ thể có số liệu để thiết kế 3 hướng mới

1. **Một tiêu điểm chính mỗi màn, không tranh chỗ với thẻ selfie:**
   Trên màn Hôm nay (402×874pt), tổng chiều cao khối thông tin phía trên thẻ selfie giữ trong khoảng **132–188pt** (kể cả khoảng thở), để thẻ selfie (`224×320pt` hoặc `210×300pt`, tỉ lệ 7:10) vẫn đứng vững ở trung tâm thị giác và cách thanh tab Liquid Glass ít nhất **48–60pt**.
2. **Thứ bậc số ≥ 1.8× giữa số chính và số phụ (bỏ cột đều nhau):**
   - Số chủ đạo: **48–72pt** (Hôm nay) hoặc **34–40pt** (Lịch sử, SF Pro Rounded Semibold/Bold, tracking `-0.03em` đến `-0.02em`, `tabular-nums`).
   - Số phụ đi kèm: **17–20pt** (Rounded Semibold, `tabular-nums`). Không bao giờ đặt 3–4 số cùng cỡ 22–24pt xếp hàng ngang cạnh nhau.
3. **Bỏ nhãn viết hoa li ti + vạch kẻ bảng tính:**
   Thay nhãn `11px UPPERCASE` + vạch dọc `1px` bằng **chữ thường tự nhiên 12–13pt Regular/Medium** (`better-typography`: sàn chữ chức năng ≥ 11pt, ưu tiên 12–13pt; không lạm dụng eyebrow/kicker viết hoa), nhóm bằng khoảng cách theo tỉ lệ ≥ 2:1 (trong nhóm `4–6pt`, giữa các nhóm `16–20pt`).
4. **Dùng vật liệu kính có tiết chế (Apple Liquid Glass iOS 26):**
   - Tối đa **1 cấp bề mặt kính** trên mỗi vùng nội dung; **không lồng kính trong kính**.
   - Độ trong vừa đủ để bầu trời 4 khung vẫn "thở" xuyên qua (`rgba(255,255,255, 0.34–0.46)` + `backdrop-filter: blur(22px) saturate(1.4)` + viền highlight đỉnh mảnh `rgba(255,255,255, 0.58)`), thay cho khối trắng đục lì.
   - Trên Lịch sử: tách biệt **vai trò bề mặt** giữa khối tóm tắt (bento kính hoặc dải trong suốt nhẹ) và từng tháng (khung tinh tế hoặc không đóng hộp kín), tránh 3 hộp y hệt chồng nhau.
5. **Bo góc đồng tâm (`outerRadius = innerRadius + padding`, theo `better-ui`):**
   - Khối chứa ô lịch (ô ảnh bo `10pt`, padding trong khung tháng `12pt`) → khung tháng bo **`22pt`** (`10 + 12`), không chọn tùy tiện `24px` hay `16px`.
   - Khối chứa pill con (pill bo `14pt`, padding `8pt`) → vỏ ngoài bo **`22pt`**.
6. **Hiển thị tiến độ ngày làm KHÔNG đếm ngược, KHÔNG gây tội lỗi:**
   - Thay `Còn lại 3:55` bằng **vị trí trên dòng chảy ngày làm**: thanh/cung `8:12 ━━●━━ 18:00` kèm nhãn trung tính `"Đã làm 5g 53p"` hoặc `"Đang trong ngày làm"`, mốc vào làm `9:00` đánh dấu bằng một vạch tick mảnh.
   - Chưa vào làm: không đếm lùi đỏ; chỉ báo nhẹ `"Còn 22 phút tới giờ làm"` hoặc `"Nhịp hôm nay: 9:00 – 18:00"`.
   - Đã ra về: đóng trọn thanh/vòng màu cam ấm `#F26B33` và tổng kết `"9 giờ 33 phút"`.
7. **Gói cặp Ngày + Streak có nhịp điệu, không để góc trên phải trống hơ:**
   - Hoặc **căn giữa cân đối kiểu Apple Weather**, hoặc **khóa 2 đầu trên cùng một trục ngang** (trái = ngày/giờ, phải = pill streak / vòng tiến độ nhỏ / tóm tắt lịch 9:00–18:00) để cân bằng trọng lượng trái–phải.
8. **Chữ và tương phản đo thật trên cả 9 màu nền trời:**
   - Mực chính `#1C1A2E` và mực phụ `rgba(28, 26, 46, 0.80)` đạt **≥ 4.5:1** trên mọi vùng sáng nhất của `dawn` (`#FFEBD6`), `day` (`#FAF3EA`), `dusk` (`#FFCF96`).
   - Không dùng chữ màu cam `#F26B33` làm chữ nhỏ trên nền vàng/đào (tương phản chỉ ~2.6:1!); màu `#F26B33` chỉ dùng cho **đồ họa lớn / fill thanh tiến độ / icon lửa / viền chấm nét đứt / nền pill nhạt kết hợp chữ cam đậm `#B84210` (≥ 5.1:1)** khi làm chữ tab đang chọn.
9. **Mỗi tháng trong Lịch sử có đầu đề + 1 chỉ số nhịp tháng, vẫn nhường chỗ cho ảnh selfie:**
   - Hàng tiêu đề tháng: trái = **`Tháng 12`** (`20–22pt` Rounded Semibold), phải = tóm tắt ngắn **`5/6 ngày · TB 8:44`** (`13pt` Medium, `tabular-nums`) hoặc thanh tiến độ mini của tháng.
   - Ô lưới ảnh giữ tỉ lệ `3:4`, bo `10pt`, khoảng cách `6–7pt`, đủ thở cho hiệu ứng thẻ xếp chồng 2 ảnh (`vào` + `ra`).
10. **Ánh xạ trực tiếp sang SwiftUI 2025–2026 (iOS 18+ / Liquid Glass iOS 26+):**
    - Bề mặt kính dùng `.glassEffect(.regular, in: .rect(cornerRadius: ...))` (iOS 26+) kèm fallback `.background(.ultraThinMaterial)` trên iOS 18–25.
    - Tiến độ dùng `Gauge` / `ProgressView` custom `GaugeStyle` hoặc `Canvas` + `Shape` trim (tôn trọng `accessibilityReduceMotion`).
    - Nhóm chỉ số dùng `Grid` + `ViewThatFits` để tự co dãn khi Dynamic Type tăng lên AX1–AX5; số động dùng `.contentTransition(.numericText(value:))` kết hợp `.monospacedDigit()`.

---

## 4. Định hướng 3 phương án thiết kế khác biệt rõ rệt

| Hướng | Tựa đề & Cảm hứng | Trục khác biệt chính | Giọng điệu / Cảm giác |
|---|---|---|---|
| **Hướng A** | **Khí quyển (Apple Weather)** | Bố cục **căn giữa đối xứng** không khung chồng khung: cụm giờ + ngày + trạng thái đặt thẳng lên bầu trời, chỉ gom **1 dải kính duy nhất cực gọn** kiểu Weather module (Lịch sử dùng **bento bất đối xứng 1 lớn + 3 phụ** phía trên lưới tháng sạch không đóng hộp nặng). | Thoáng, thanh lịch, tôn bầu trời sống và selfie tối đa. |
| **Hướng B** | **Nhịp ngày (Fitness + Lumy + Structured)** | **Đường cung / thanh tiến độ ngày làm (9:00 → 18:00)** là cầu nối thị giác: một **module kính duy nhất tích hợp cả giờ chủ đạo + cung/trục thời gian + mốc vào/ra** gọn thành 1 khối bo lớn, không tách rời giờ và hộp thông tin như mock cũ; Lịch sử có **vòng tỉ lệ tháng + thẻ tháng bo đồng tâm 22pt**. | Rõ nhịp làm việc, trực quan trong 1 cái liếc mắt, gọn gàng hiện đại. |
| **Hướng C** | **Nhật ký (Apple Journal + Gentler Streak)** | **Câu chữ dẫn dắt như trang nhật ký trong ngày**: lời chào/trạng thái ấm áp cỡ lớn làm tiêu đề, số giờ & streak cài tinh tế như **tem ngày (date stamp) và thẻ ghim nhỏ** ôm quanh thẻ selfie; Lịch sử trình bày như **cuốn album tháng** với lời tóm tắt câu tự nhiên ("Tháng 12 · 5 trong 6 ngày làm, thường đến 8:44") thay vì 4 ô số khô khan. | Ấm áp nhất, ít áp lực nhất, đậm chất "Nhật ký mặt" độc bản. |
