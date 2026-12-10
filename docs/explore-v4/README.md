# Khảo sát & 3 hướng lấp khoảng trống + hiệu ứng nền (v4)

![So sánh 3 hướng v4 — Ngày & Đêm trên cả 3 màn](compare.png)

> **Cấu trúc thư mục `docs/explore-v4/`:**
> - [`research.md`](research.md) — Đo đạc khoảng trống theo `pt` (402×874), khảo sát app nổi tiếng, 11 ý tưởng dễ thương gắn dữ liệu thật, phân tích kỹ thuật hiệu ứng nền SwiftUI (pin/CPU/Reduce Motion/tương phản) và 4 kiểu phản hồi check-in `< 1,5s`.
> - **Hướng A — Bầu trời sống:** [`a.html`](a.html) · [`a-day.png`](a-day.png) · [`a-night.png`](a-night.png)
> - **Hướng B — Bạn đồng hành ("Đốm"):** [`b.html`](b.html) · [`b-day.png`](b-day.png) · [`b-night.png`](b-night.png)
> - **Hướng C — Mùa & Khoảnh khắc:** [`c.html`](c.html) · [`c-day.png`](c-day.png) · [`c-night.png`](c-night.png)
> - [`compare.png`](compare.png) — Bảng đối chiếu 3 hướng (Ngày & Đêm, đủ 3 màn Hôm nay · Lịch sử · Cài đặt).
>
> *Mẹo xem hiệu ứng thật:* Mở trực tiếp `a.html`, `b.html` hoặc `c.html` bằng trình duyệt để bấm đổi **Ngày / Đêm**, bật **Reduce Motion**, và chạy thử nút **Thử có mặt (< 1,2s)**.

---

## 1. Tóm tắt 3 hướng

### Hướng A — Bầu trời sống (*Living Sky*) · [`a-day.png`](a-day.png) · [`a-night.png`](a-night.png)
- **Ý tưởng:** Thuần quang học & khí quyển kiểu Apple Weather + Lumy — giữ trọn 100% nguyên tắc không linh vật của `DESIGN.md`. Nền `MeshGradient` thở chậm 20fps, cung mặt trời/trăng chạy theo giờ thật, mây lụa & hạt nắng lướt sau lớp kính Liquid Glass (ngày), chòm sao nối theo số ngày streak + sao băng hiếm (đêm).
- **Lấp khoảng trống:** Vầng sáng thở trong vòng 68pt khi chưa vào; dải `sky-whisper` chân màn Hôm nay; tem `"Trọn tháng 11 · 21/21"` trong 6 ô trống hàng đầu Tháng 11; pill trạng thái trời góc phải `"Cài đặt"` + 5 ô `SkyPicker` có mini-cảnh quang học.
- **Check-in (`1,05s`):** *Sunburst Ripple* — vòng sáng cam-vàng bung từ viền thẻ + 8 hạt nắng vút cong về pill streak.
- **Công sức:** **S–M** (~1,5–2 ngày).

### Hướng B — Bạn đồng hành ("Đốm") · [`b-day.png`](b-day.png) · [`b-night.png`](b-night.png)
- **Ý tưởng:** Linh vật giọt nắng/mây vector tối giản (**"Đốm"**, lấy cảm hứng Gentler Streak / Finch, vẽ bằng SwiftUI `Shape` thuần), tự đổi bảng màu theo 4 khung trời và biểu cảm theo `TodayState.Kind`.
- **Lấp khoảng trống:** Ngồi gọn trong vòng 68pt vẫy chờ khi chưa vào; nhảy lên đậu mép trên thẻ selfie (không che mặt) + bong bóng lời khen ấm ở đáy màn khi đã vào; cười bên `"Nhịp tháng 12"` và đội vương miện lấp 6 ô trống hàng đầu Tháng 11; đeo chuông `"Nhắc 09:00"` góc phải `"Cài đặt"` + dòng chân Form `"Đồng hành 26 ngày cùng bạn"`.
- **Check-in (`1,15s`):** *Companion Hop* — Đốm nhảy bật vui trên mép thẻ, nhắm mắt cười `^ ◡ ^` và tung 3 tia sao nhỏ.
- **Công sức:** **M** (~2–3 ngày).

### Hướng C — Mùa & Khoảnh khắc (*Seasons & Moments*) · [`c-day.png`](c-day.png) · [`c-night.png`](c-night.png)
- **Ý tưởng:** 100% offline theo dương lịch + âm lịch built-in (`Calendar(identifier: .chinese)`). Hôm nay **10/12/2026 (Chớm đông / Noel)** có tuyết 2 lớp rơi chậm, ánh đèn bokeh ấm mờ dải trên ban đêm, chân trời tán thông mờ ≤11% ở đáy màn Hôm nay; tự đổi sang hoa mai/đào dịp Tết và trăng rằm + đèn sao dịp Trung thu.
- **Lấp khoảng trống:** Bông tuyết quay chậm trong vòng 68pt khi chưa vào; dải khoảnh khắc `"Chớm đông · Còn 1 ngày tròn 1 tuần"` đáy Hôm nay; dấu mùa theo từng tháng Lịch sử (bông tuyết Thg 12, lá thu Thg 11) + tem `"Mùa thu trọn vẹn"`; pill `"Đông · Thg 12"` góc phải Cài đặt + **`Toggle("Hiệu ứng theo mùa")`** cho phép tắt nhanh.
- **Check-in (`1,15s`):** *Seasonal Spark* — viền thẻ lóe ấm 1 nhịp + 12 hạt tuyết/hoa bung tỏa từ tâm ảnh rồi tan biến.
- **Công sức:** **M–L** (~3–4 ngày cho đủ 4 mùa + 2 dịp âm lịch).

---

## 2. Đề xuất: **Trộn Hướng A (nền cốt lõi) + một điểm nhấn chọn lọc từ Hướng B**

- **Lý do chọn làm nền cốt lõi (Hướng A):**
  1. Giải quyết đồng thời cảm giác "trống tĩnh" trên **cả 3 màn hình** vì chuyển động mây lụa, ánh sáng và sao phía sau làm sống dậy chất liệu Liquid Glass (`glassCard`, `softGlassCard`, tab bar).
  2. Tuân thủ chặt nhất tinh thần sang, ít áp lực của `DESIGN.md` — mở 200 ngày/năm không bao giờ bị nhàm hay rối mắt.
  3. Mini-cảnh trong 5 ô `SkyPicker`, pill góc phải `Cài đặt`, và tem lấp hàng trống đầu tháng Lịch sử (`leadingBlanks ≥ 4`) là các thắng lợi bố cục rẻ công (`XS`) mà đẹp rõ rệt.
- **Tại sao nên trộn thêm một lớp nhẹ từ Hướng B (hoặc C tuỳ gu chủ app):**
  - Nếu chủ app ưu tiên **"dễ thương"**: giữ toàn bộ nền khí quyển Hướng A, **thêm Đốm mini** đúng 3 chỗ có giá trị cảm xúc cao nhất — (1) ngồi chờ trong vòng 68pt khi chưa vào, (2) đậu trên mép thẻ selfie + câu khen ấm ở chân màn khi đã vào, (3) đội vương miện ở hàng trống tháng 100% — và không lặp ở quá nhiều chỗ trên Lịch sử/Cài đặt để tránh loãng.
  - Nếu chủ app ưu tiên **"giàu không khí, không nhân vật"**: giữ nền Hướng A và chỉ bật gói **Mùa nhẹ (Hướng C)** cho 3 dịp lớn trong năm (Noel tháng 12, Tết Nguyên đán, Trung thu) kèm nút tắt trong Cài đặt.
- **Lộ trình triển khai gợi ý (chia 2 bước gọn):**
  - **Bước 1 (S–M, ~2 ngày):** `SkyAtmosphereLayer` (Mesh thở + mây/nắng/sao + chòm sao streak + cổng Reduce Motion / Low Power Mode) + `Sunburst Ripple` check-in + neo góc Cài đặt + mini-cảnh `SkyPicker` + tem hàng trống đầu tháng Lịch sử.
  - **Bước 2 (S–M, ~1,5 ngày — chọn 1):** Thêm `CompanionView` ("Đốm") **hoặc** `SeasonTheme` (Noel / Tết / Trung thu).

---

## 3. Ước lượng công sức & Danh sách file Swift sẽ sửa / thêm

> Phạm vi dự kiến hoàn toàn nằm trong `ios/ImHerePackage/Sources/ImHereFeature/` (và unit test trong `Tests/`).

| File SwiftUI | Trạng thái | Thay đổi chính |
|---|---|---|
| `UI/Sky/SkyBackground.swift` | Sửa | Thêm điểm giữa dao động nhẹ trên `SkyMesh`; kẹp `SkyAtmosphereLayer` phía trên mesh; gắn `AmbientPowerMonitor` dừng khi `reduceMotion \|\| isLowPower \|\| scenePhase != .active` (giữ nguyên P2-23, không kích re-render `TabView`). |
| `UI/Sky/SkyAtmosphereLayer.swift` | Thêm mới | Một `Canvas` + `TimelineView(.animation(minimumInterval: 1/24, paused:))` duy nhất vẽ mặt trời/trăng cung giờ, mây lụa, hạt bụi nắng, sao lấp lánh, chòm sao theo `streak` & sao băng hiếm. |
| `UI/Sky/AmbientPowerMonitor.swift` | Thêm mới | `@Observable` theo dõi `ProcessInfo.processInfo.isLowPowerModeEnabled` (`@MainActor`, Swift 6 `Sendable` sạch). |
| `UI/Today/WorkdayRhythmCard.swift` | Sửa | Lấp vòng trống 68pt khi `.beforeStart`/`.late`/`.firstDay` bằng vầng sáng thở (Hướng A) hoặc Đốm chờ / icon mùa (B/C). |
| `UI/Today/TodayView.swift` & `TodayCard.swift` | Sửa | Thêm lớp overlay check-in celebration (`< 1,2s`, `allowsHitTesting(false)`); thay dòng `"Kỷ lục N ngày"` trơ trọi ở chân màn bằng pill lời chào + kỷ lục; (nếu chọn B) đặt `CompanionView` đậu mép trên thẻ selfie. |
| `UI/Shared/Motion.swift` | Sửa | Bổ sung hằng số thời lượng celebration (`1.05–1.15s`) và nhánh Reduce Motion. |
| `UI/History/MonthGrid.swift` | Sửa | Khi `month.leadingBlanks >= 4`, hiển thị 1 ô tem `gridCellColumns(month.leadingBlanks)` (hoặc overlay trên hàng đầu) ghi nhận thành tích tháng; thêm dấu mùa nhỏ (nếu chọn C). |
| `UI/Settings/SettingsView.swift` & `SkyPicker.swift` | Sửa | Thêm pill trạng thái trời/mùa/nhắc ở góc phải ngang chữ `"Cài đặt"`; nâng cấp 5 ô `SkyPicker` với mini-cảnh quang học; (nếu chọn C) thêm `Toggle("Hiệu ứng theo mùa")` lưu `@AppStorage`. |
| `UI/Shared/CompanionView.swift` *(nếu chọn B)* hoặc `Core/SeasonCalendar.swift` *(nếu chọn C)* | Thêm mới | Vẽ vector Đốm thuần `Shape` + nhịp chớp mắt `.phaseAnimator`; hoặc tính mùa/lễ offline bằng `Calendar(identifier: .chinese)`. |
| `Tests/ImHereFeatureTests/SkyTests.swift` | Sửa | Giữ & mở rộng test tương phản WCAG AA ≥ 4.5:1; thêm test logic chòm sao / mùa âm-dương. |

---

## 4. Rủi ro & Cách kiểm soát

| Rủi ro | Mức độ | Biện pháp kiểm soát |
|---|---|---|
| **Hao pin / nóng máy khi chạy hiệu ứng nền liên tục** | Trung bình | Khóa tốc độ `TimelineView` ở `20–24fps` (không chạy 120fps ProMotion); gộp toàn bộ mây/sao/tuyết vào **1 `Canvas` duy nhất** không dùng nhiều `.blur()` SwiftUI; dừng ngay khi `scenePhase != .active`, `isLowPowerModeEnabled`, hoặc `accessibilityReduceMotion`. |
| **Tụt tương phản chữ (< 4.5:1) trên nền trời hoặc kính** | Trung bình | Tuyệt đối không thay 9 màu đỉnh `Sky.hexes`; giới hạn độ sáng mây/tuyết/đèn ban đêm ≤ `14%` phía sau vùng chữ; chân trời ban ngày (Hướng C) giữ opacity ≤ `11%` và nằm dưới vùng chữ. Kiểm lại bằng `SkyTests.secondaryInkContrast` + `ImHereUITests`. |
| **Vẽ lại toàn bộ `TabView` theo nhịp animation (phá P2-23)** | Thấp (nếu giữ đúng kiến trúc) | Toàn bộ state nhịp thở/hạt nằm cục bộ bên trong `SkyBackground` và overlay celebration; tuyệt đối không đưa timer/phase vào `@Environment`. |
| **Rối mắt / mất ngôi vị của ảnh Selfie** | Thấp–TB | Không dán sticker/badge lên vùng mặt trong thẻ `216×308pt`; giữ kích thước Đốm ≤ `44–56pt` và chỉ đặt ở biên trên hoặc vùng trống đã quy hoạch; giữ khe thở 37pt hai bên `FilmStrip`. |
| **Dynamic Type AX1–AX5 vỡ tem hàng trống Lịch sử hoặc pill góc phải Cài đặt** | Thấp | Xếp dọc `HStack` → `VStack` ở `typeSize.isAccessibilitySize` giống `HistoryView.headerRow`; ẩn tem hàng trống đầu tháng ở cỡ chữ AX để ưu tiên ô lịch. |
| **Phạm vi nguyên tắc `DESIGN.md` mục 1** | Quy trình | Nếu chọn Hướng B (Đốm) hoặc C (Mùa), cần cập nhật lại câu *"Không linh vật, không minh hoạ"* trong `DESIGN.md` mục 1 sau khi chủ app duyệt. |

---

## 5. Kiểm tra trực quan đã thực hiện

Đã tự mở và rà soát toàn bộ 7 ảnh PNG (`a-day.png`, `a-night.png`, `b-day.png`, `b-night.png`, `c-day.png`, `c-night.png`, `compare.png`):
- Đã sửa vị trí mặt trăng khuyết trên `a-night.png` từ góc trên phải (bị pill `"5 ngày"` đè) sang khoảng trời thoáng phía trên khung ngắm cạnh chòm sao streak.
- Đã rút gọn tiêu đề cột để 3 khung máy 402×874 thẳng hàng ngang tuyệt đối, mở rộng khoảng thở trên tab bar đêm (`b-night.png`, `c-night.png`), đổi biểu tượng tuyết trên Hướng C sang bông tuyết 6 nhánh xanh băng (`#2B629E` ngày / `#B8DCFF` đêm) dễ nhận diện ngay và đạt chuẩn tương phản, căn lại khung cắt `compare.png` hiển thị trọn vẹn đáy cả 18 màn hình.
