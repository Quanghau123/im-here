# Nợ (backlog)

Việc đã bàn nhưng chưa làm. Chốt xong mới giao.

## Tăng ca và ca đêm (iOS + Android)

Trạng thái: **đề xuất, chưa chốt** (11/12/2026). Đề xuất của designer: [overtime/decisions.md](overtime/decisions.md), [overtime/spec.md](overtime/spec.md), [overtime/mock.png](overtime/mock.png).

Hướng đã thống nhất:
- Luôn bật, không có công tắc Cài đặt; chỉ là thông tin phụ, chỉ hiện khi > 0, chữ nhỏ màu nhạt.
- Tự tính từ giờ vào/ra đã lưu; không nhập tay, không ảnh hưởng streak, không thông báo, không mục tiêu.
- Hiện ở: thẻ Hôm nay sau khi ra về, thẻ giờ ở Xem ngày, một dòng nhỏ ở Nhịp tháng.
- Ca đêm: hôm qua đã vào chưa ra thì sau 0:00 vẫn được chụp ra về cho ca hôm qua, ghi giờ thật.

Cần chốt trước khi làm:
1. Ngưỡng tính tăng ca ngày thường: 15 hay 30 phút (designer đề xuất 30).
2. Đi muộn về muộn có tính tăng ca không (designer đề xuất chỉ tính phần vượt tổng giờ chuẩn).
3. Mốc đóng ca đêm: cố định 6:00 hay `min(6:00, giờ vào − 2 giờ)`.
4. Có nút "Bỏ qua, sang hôm nay" trong 0–6 giờ không (designer đề xuất có).

Hiện trạng: ca qua 0 giờ chưa chụp ra về được, ngày đó thành nửa ngày (thiếu ra). Android có cùng lỗi (audit Codex P1-5).
