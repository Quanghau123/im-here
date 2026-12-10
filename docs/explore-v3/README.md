# Khảo sát & 3 hướng thiết kế mới cho khối thông tin (v3)

![So sánh 3 hướng thiết kế — Hôm nay đã vào & Lịch sử](compare.png)

> **Cấu trúc thư mục:**
> - [`research.md`](research.md) — Phân tích vì sao bản cũ và mock `v3-info-cards` chưa đạt, khảo sát app iOS 2025–2026 và 10 nước đi thiết kế có số liệu.
> - [`a.html`](a.html) / [`a.png`](a.png) — **Hướng A: Khí quyển** (Apple Weather).
> - [`b.html`](b.html) / [`b.png`](b.png) — **Hướng B: Nhịp ngày** (Fitness + Lumy + Structured).
> - [`c.html`](c.html) / [`c.png`](c.png) — **Hướng C: Nhật ký** (Apple Journal + Gentler Streak).
> - [`compare.png`](compare.png) — Đối chiếu Hôm nay (đã vào) + Lịch sử của cả 3 hướng cạnh nhau.

---

## Tổng quan 3 hướng

### Hướng A — Khí quyển (Apple Weather) · [`a.png`](a.png)

- **Ý tưởng (2 câu):** Đặt cụm ngày, giờ chủ đạo và dòng trạng thái căn giữa đối xứng trực tiếp lên nền trời sống, chỉ gom các chỉ số phụ (streak, tiến độ nhỏ, tổng tuần) vào một viên thuốc kính mảnh duy nhất. Trên Lịch sử, thay hàng 4 số bằng khối Bento bất đối xứng (1 ô streak lớn + 2 ô giờ đến/làm TB) và để lưới ảnh từng tháng thở tự nhiên trên bầu trời mà không đóng hộp kín.
- **Vì sao hợp với *I'm here*:** Tôn trọng tối đa hai tài sản đắt nhất của app là **bầu trời sống 4 khung** và **cuộn phim thẻ selfie `224×320`**. Xử lý triệt để cảm giác "trống lệch góc trên phải" ở bản hiện tại mà không rơi vào bẫy hộp kính chồng hộp kính như `v3-info-cards`.
- **Điểm critique (`impeccable` + `better-layout` / `better-typography` / `better-ui`):**
  - **Health score (sau 2 vòng sửa):** **29/32** (91% — *Excellent*; chấm 8/10 heuristic áp dụng cho màn hình đọc/trạng thái, `H7` và `H10` đánh `n/a`).
  - **Cognitive load:** 0/8 lỗi (1 tiêu điểm rõ, ≤ 3 mục trong viên thuốc kính, không vạch kẻ bảng tính).
  - **Đã sửa qua 2 vòng:** Vòng 1→2 sửa lỗi CSS `.photo` đè `position: absolute` làm tụt thẻ ảnh; bỏ chữ "Tháng 12" lặp trên đầu Lịch sử; tách lại nhịp dọc ô Bento streak. Vòng 2→3 bỏ lặp từ `"Liên tiếp"` / `"ngày liên tiếp"` (đổi nhãn thành `"Đang giữ"`), rút gọn viên thuốc kính màn đã vào để mép ngang thoáng ≥ 24pt, tăng độ đậm `--accent-text` lên `#8E2C06` để vượt chuẩn WCAG AA ≥ 4.68:1 trên cả 9 màu trời.
  - **Lỗi nhỏ còn lại:** Màn Lịch sử giữ lưới tháng không đóng hộp nên người dùng muốn thấy mỗi tháng được "bo, gói" rõ ràng có thể thấy hơi thoáng hơn Hướng B/C.
- **Rủi ro:** Viên thuốc kính trên màn Hôm nay dễ tràn chiều ngang khi bật Dynamic Type lớn (cần `ViewThatFits` tự gãy 2 dòng hoặc xếp dọc ở AX1+). Trên bầu trời `night`, chữ trong viên thuốc cần kiểm tra độ tương phản với `.glassEffect(.regular)` ở dark color scheme.
- **Công sức code ước lượng:** **S** (nhỏ — giữ gần như toàn bộ kích thước thẻ `FilmStrip`, chỉ đổi căn giữa `TodayView.header`, thêm 1 `Capsule` kính và bố cục Bento 1+2 trong `HistoryView`).
- **File SwiftUI cần sửa:**
  - `ios/ImHerePackage/Sources/ImHereFeature/UI/Today/TodayView.swift`
  - `ios/ImHerePackage/Sources/ImHereFeature/UI/Today/TodayState.swift`
  - `ios/ImHerePackage/Sources/ImHereFeature/UI/History/HistoryView.swift`
  - `ios/ImHerePackage/Sources/ImHereFeature/UI/History/MonthGrid.swift`
  - `ios/ImHerePackage/Sources/ImHereFeature/Core/StreakRules.swift` (thêm hàm tính tổng giờ tuần & tỉ lệ ngày làm/tháng)

---

### Hướng B — Nhịp ngày (Fitness + Lumy + Structured) · [`b.png`](b.png) *(Đề xuất)*

- **Ý tưởng (2 câu):** Gom giờ chủ đạo, vòng tiến độ ngày làm và trục hành trình `9:00 → 18:00` vào duy nhất một mô-đun kính bo lớn `26pt` ở đầu màn Hôm nay (hàng trên cùng cân bằng hai đầu bằng ngày bên trái và pill streak bên phải). Trên Lịch sử, một thẻ kính nổi có vòng tròn tỉ lệ ngày làm tháng (`5/6`) dẫn dắt hai số trung bình, phía dưới mỗi tháng được bọc nhẹ bằng thẻ kính đồng tâm `22pt` có thanh tiến độ mini.
- **Vì sao hợp với *I'm here*:** Trả lời trực diện toàn bộ góp ý của chủ app — cụm giờ, số và ngày tháng được **"bo, gói, bọc" chuyên nghiệp, cân đối trái–phải**, tạo rõ thứ bậc (vòng + giờ `50pt` dẫn mắt, trục `9:00–18:00` kể tiến độ ngày làm mà **không đếm ngược gây áp lực**), trong khi phân tách độ trong bề mặt giữa thẻ tóm tắt (`0.46`) và khung tháng (`0.28`, bo đồng tâm `22pt = 10pt + 12pt`) nên không hề đơn điệu hay chật chội như `v3-info-cards`.
- **Điểm critique (`impeccable` + `better-layout` / `better-typography` / `better-ui`):**
  - **Health score (sau 2 vòng sửa):** **30/32** (94% — *Excellent*; `H7`, `H10` `n/a`). Điểm `Visibility of System Status` (4/4) và `Aesthetic & Minimalist Design` (4/4) cao nhất trong 3 hướng nhờ 3 trạng thái vòng trực quan (`chờ` nét đứt → `đang làm` cung cam `5:53` → `hoàn thành` vòng kín + dấu tích).
  - **Cognitive load:** 0/8 lỗi (mỗi thẻ tối đa 1 số chủ đạo + 1 hình tiến độ + 1 dải mốc, không cột bảng tính, không vạch chia dọc).
  - **Đã sửa qua 2 vòng:** Vòng 1→2 sửa lỗi `.photo` lệch vị trí và lỗi selector `.ring-wrap svg` làm lệch icon đồng hồ/dấu tích khỏi tâm vòng; chia đều 2 cột `8:44` / `9:11` trên thẻ tóm tắt Lịch sử; thêm chữ `"ngày"` vào pill streak đầu Lịch sử. Vòng 2→3 mở rộng vòng lên `68px` và đổi `"5g 53"` → `"5:53"` cho đồng bộ định dạng giờ toàn app; đưa chấm trước giờ làm về đúng vạch xuất phát `9:00` để không gây hiểu nhầm đã qua 9:00; nâng tương phản `--accent-text` (`#8E2C06`, ≥ 4.68:1).
  - **Lỗi nhỏ còn lại:** Thẻ selfie thu nhẹ từ `224×320` xuống `216×308` (giữ nguyên tỉ lệ 7:10) để chừa khoảng thở với thẻ nhịp ngày; trên màn hình nhỏ hơn (iPhone SE / mini 375pt) cần co nhẹ chiều cao thẻ xuống ~`196×280` qua `ViewThatFits` hoặc tỉ lệ tương đối.
- **Rủi ro:** Cần chăm chút `Gauge` / trục tiến độ cho ca đặc biệt (vào trước `9:00` như `8:12`, làm quá `18:00` / tăng ca, hoặc ngày nghỉ không có lịch — lúc nghỉ đổi vòng thành icon `moon.zzz.fill` và ẩn trục giờ). Với Dynamic Type AX1+, thẻ nhịp ngày cần `ViewThatFits` xếp vòng tiến độ xuống dưới giờ lớn.
- **Công sức code ước lượng:** **M** (trung bình — tạo 2 subview gọn `WorkdayRhythmCard` và `MonthSummaryCard` dùng `Gauge` + `Capsule` trim + `.glassEffect`, mở rộng `StreakRules` tính tổng tuần và tỉ lệ tháng).
- **File SwiftUI cần sửa:**
  - `ios/ImHerePackage/Sources/ImHereFeature/UI/Today/TodayView.swift`
  - `ios/ImHerePackage/Sources/ImHereFeature/UI/Today/TodayState.swift`
  - `ios/ImHerePackage/Sources/ImHereFeature/UI/Today/FilmStrip.swift` (nếu cần co nhẹ thẻ theo không gian)
  - `ios/ImHerePackage/Sources/ImHereFeature/UI/Shared/Motion.swift` (token `Metrics` nếu tinh chỉnh kích thước thẻ & bo góc `22/26pt`)
  - `ios/ImHerePackage/Sources/ImHereFeature/UI/History/HistoryView.swift`
  - `ios/ImHerePackage/Sources/ImHereFeature/UI/History/MonthGrid.swift`
  - `ios/ImHerePackage/Sources/ImHereFeature/UI/History/HistoryPlan.swift` (gắn thống kê từng tháng: số ngày có mặt / phải làm, giờ đến TB)
  - `ios/ImHerePackage/Sources/ImHereFeature/Core/StreakRules.swift`

---

### Hướng C — Nhật ký (Apple Journal + Gentler Streak) · [`c.png`](c.png)

- **Ý tưởng (2 câu):** Đưa giọng văn ấm áp thành tiêu đề kể chuyện trong ngày bên trái, đối trọng bằng ô Tem ngày bằng kính (`TH 12 / 10 / Thứ 5`) bên phải để giải phóng toàn bộ tâm màn hình cho thẻ selfie cỡ lớn nhất (`234×334`). Trên Lịch sử, thay khung thống kê khô cứng bằng một câu tóm tắt tự nhiên kèm dải chip nhẹ và trình bày từng tháng như các chương album ảnh có chú thích ngắn.
- **Vì sao hợp với *I'm here*:** Đậm bản sắc **"Nhật ký mặt"** nhất và bám sát tinh thần không áp lực (đi muộn đổi tiêu đề thành *"Có mặt là được rồi."*). Rất khác biệt so với mọi app chấm công thông thường trên App Store.
- **Điểm critique (`impeccable` + `better-layout` / `better-typography` / `better-ui`):**
  - **Health score (sau 2 vòng sửa):** **28/32** (88% — *Good–Excellent*; `H7`, `H10` `n/a`). Điểm `Design Specificity` cao nhất (rất khó nhầm với app khác), nhưng `Visibility of System Status` thấp hơn Hướng B một chút (3/4) vì thiếu tín hiệu đồ họa trực quan cho tiến độ ngày làm.
  - **Cognitive load:** 0/8 lỗi (rất ít con số cạnh tranh cùng lúc, đọc theo một mạch tự nhiên từ trên xuống).
  - **Đã sửa qua 2 vòng:** Vòng 1→2 sửa lỗi CSS `.photo`; tăng vùng chạm nút `"Nghỉ hôm nay"` từ `40px` lên `44px`; bỏ chip `"Tháng 12 5/6 ngày"` lặp với thẻ tháng ngay dưới, thay bằng `"Tuần này 35g 40p"`; thêm đủ hàng cho `Tháng 11`. Vòng 2→3 bỏ lặp `8:12` và `9:33` giữa câu dẫn trên đầu và dấu giờ dưới ảnh; làm dịu độ đục thẻ chương tháng (`0.36`) để tách lớp với dải chip trên đầu; tăng tương phản `--accent-text` lên `#8E2C06` (≥ 4.68:1).
  - **Lỗi nhỏ còn lại:** Khi đã check-in, giờ `8:12` nằm ở đáy ảnh selfie nên nếu người dùng cuộn cuộn phim sang ngày hôm qua thì mốc `8:12` của hôm nay tạm đi theo thẻ (chấp nhận được nhưng kém cố định hơn Hướng B).
- **Rủi ro:** Bỏ giờ lớn `88pt` cố định ở trên đầu (chuyển giờ vào khung ngắm / đáy ảnh) là thay đổi lớn nhất so với spec mục 9 (`DESIGN.md`); cần xác nhận lại với chủ app xem có muốn giữ đồng hồ lớn cố định ở đầu màn hay không. Ngoài ra câu tiêu đề tiếng Việt 2 dòng cần kiểm tra cẩn thận ở mọi trạng thái (ngày đầu, đi muộn, nghỉ, tăng ca) để không bị gãy dòng lẻ từ.
- **Công sức code ước lượng:** **M** (trung bình — đổi cấu trúc `TodayView`, thêm `DateStampView`, `TodayDockView`, cập nhật `PhotoCard` nhận nhãn lớn, và viết formatter câu tự nhiên cho `HistoryView` + `MonthGrid`).
- **File SwiftUI cần sửa:**
  - `ios/ImHerePackage/Sources/ImHereFeature/UI/Today/TodayView.swift`
  - `ios/ImHerePackage/Sources/ImHereFeature/UI/Today/TodayState.swift`
  - `ios/ImHerePackage/Sources/ImHereFeature/UI/Today/TodayCard.swift`
  - `ios/ImHerePackage/Sources/ImHereFeature/UI/Shared/PhotoCard.swift`
  - `ios/ImHerePackage/Sources/ImHereFeature/UI/History/HistoryView.swift`
  - `ios/ImHerePackage/Sources/ImHereFeature/UI/History/MonthGrid.swift`
  - `ios/ImHerePackage/Sources/ImHereFeature/UI/History/HistoryPlan.swift`
  - `ios/ImHerePackage/Sources/ImHereFeature/Core/StreakRules.swift`

---

## Bảng so sánh nhanh & Kết luận đề xuất

| Tiêu chí | A · Khí quyển | B · Nhịp ngày | C · Nhật ký |
|---|---|---|---|
| **Cân đối đầu màn Hôm nay** | Đối xứng giữa | Cân 2 bên + 1 khối bọc gọn | Câu chuyện trái + Tem ngày phải |
| **Cảm giác "bo, gói, bọc chuyên nghiệp"** | Nhẹ (chỉ 1 viên thuốc + Bento) | **Mạnh & sạch nhất** (nhịp ngày + thẻ tháng đồng tâm) | Khá mạnh (Tem ngày + chân dock + chương album) |
| **Trực quan tiến độ ngày làm** | Thấp (thanh mini trong pill) | **Cao nhất** (vòng + trục `9:00 → 18:00`) | Thấp (chỉ ghi bằng chữ) |
| **Không gian cho thẻ selfie** | Rất tốt (`224×320`) | Tốt (`216×308`) | Lớn nhất (`234×334`) |
| **Bám sát `DESIGN.md` mục 9** | Rất sát | **Rất sát** | Thay đổi vị trí giờ lớn |
| **Điểm critique (sau 2 vòng sửa)** | 29/32 | **30/32** | 28/32 |
| **Công sức SwiftUI** | S | M | M |

### Đề xuất: **Chọn Hướng B (Nhịp ngày)** — có thể mượn thêm giọng văn ấm của Hướng C
- **Lý do:** Hướng B giải quyết trọn vẹn nhất lời chê gốc của chủ app (*"cụm giờ thiếu, không cân đối"*, *"chưa được bo, gói, bọc chuyên nghiệp"*, *"Lịch sử chưa được gói"*) mà **tránh sạch 6 lỗi của `v3-info-cards`**: chỉ có **1 mô-đun kính duy nhất** trên Hôm nay (không còn cảnh đồng hồ 88pt đánh nhau với hộp 3 cột), không có nhãn viết hoa li ti hay vạch kẻ bảng tính, không đếm ngược gây áp lực, và trên Lịch sử tách rõ 2 độ sâu bề mặt kính cùng bo góc đồng tâm `22pt`.
- **Gợi ý kết hợp nhẹ nếu muốn mềm hơn nữa:** Giữ nguyên bố cục **Hướng B**, nhưng thay dòng nhãn `"Hôm nay đã hoàn thành"` / `"Có mặt sớm 48 phút"` bằng giọng văn thân mật hơn kiểu Hướng C (vd. `"Có mặt là được rồi"` khi đi muộn, `"Trọn vẹn một ngày"` khi đã ra).

---

## Ghi chú tài nguyên, trợ năng & giới hạn kiểm chứng
- **Ảnh selfie & icon:** Không dùng ảnh mạng không rõ giấy phép và không dùng emoji. Toàn bộ ảnh trong mock là ánh sáng/bokeh chân dung thuần CSS (8 bảng màu khác nhau theo ngày cho Lịch sử); toàn bộ icon (`flame`, `moon.zzz`, `clock`, `checkmark`, `sun.max`, `square.grid.3x3`, `gearshape`, status bar) là SVG tự vẽ đồng bộ độ dày nét kiểu SF Symbols.
- **Font:** Chỉ dùng font cục bộ của macOS (`SFNSRounded.ttf` và `SFNS.ttf`).
- **Tương phản đo thực tế (WCAG 2.1 AA ≥ 4.5:1 trên toàn bộ 9 ô màu mỗi khung trời):**
  - `ink` (`#1C1A2E`): tối thiểu **6.49:1** (`dusk`), **8.10:1** (`day`), **8.19:1** (`dawn`).
  - `inkSecondary` (`rgba(28,26,46,0.8)`): tối thiểu **4.58:1** (`dusk`), **5.41:1** (`day`), **5.44:1** (`dawn`).
  - `--accent-text` (`#8E2C06`) trên kính 36% / 44% / tab bar 66%: tối thiểu **4.68:1** / **5.06:1** / **6.23:1** (`dusk`).
- **Chưa làm được:** Môi trường sandbox không có kết nối mạng nên không chạy được `study.mjs` chụp trực tiếp website giới thiệu app và `images.mjs` tải ảnh CC0; khảo sát dựa trên 16 ảnh App Store đã lưu trong `docs/research/*.png`, ảnh app thực tế `docs/screens/v2-*.png`, HIG và dữ liệu kỹ năng cục bộ.
