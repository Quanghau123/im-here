# Audit bản Expo (baseline)

Ảnh: `docs/screens/before-*.png` (iPhone 18 Pro simulator, Expo Go).

## Giữ lại
- Một hành động chính trên màn hình: giữ nút để có mặt. Thao tác hằng ngày chỉ 2 bước (giữ, chụp).
- Logic streak (ngày nghỉ, tăng ca, hôm nay chưa đứt) — đã có test.
- Tông tối + một màu nhấn: đúng tinh thần "phá cách".

## Vấn đề
| Mảng | Vấn đề |
|---|---|
| Hierarchy | Streak và nút tranh nhau làm tiêu điểm; "0" khổng lồ khi mới cài là thông tin buồn nhất lại to nhất. |
| Composition | Mọi thứ căn giữa một cột, nửa dưới màn Lịch sử/Cài đặt trống trơn. |
| Typography | Một họ chữ hệ thống, chỉ khác nhau cỡ; không có giọng riêng. |
| Màu | Lime + tím + xám cùng lúc, tím của vòng tròn không mang nghĩa gì. Không hỗ trợ light mode. |
| Navigation | Tab bar tự vẽ bằng chữ, không icon, không phải native TabView. |
| Lịch sử | Lịch chỉ là lưới ô xám; không thấy nhịp tuần, không có thống kê, bấm ngày mới thấy ảnh. |
| Cài đặt | Chip ngày tự vẽ, giờ nhắc bằng −/+ thay vì picker native. |
| Interaction | Không haptic; giữ nút không có phản hồi tiến độ rõ (chỉ một hình tròn phóng to); không có khoảnh khắc ăn mừng sau khi chấm. |
| Empty state | Ngày đầu: "🔥 0 ngày liên tiếp" — tạo áp lực tiêu cực thay vì mời bắt đầu. |
| Accessibility | Không có accessibilityLabel, cỡ chữ cố định, không xét Reduce Motion. |

## Kết luận
Giữ luồng và logic, thiết kế lại toàn bộ giao diện bằng SwiftUI native.
