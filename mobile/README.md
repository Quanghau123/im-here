# imin Mobile (React Native · Expo)

Ứng dụng chấm công cá nhân (**Hôm nay**, **Lịch sử**, **Cài đặt**) kết hợp **tab Bạn bè (kiểu Locket)** với Supabase Realtime, Push Notification và Widget màn hình chính Android.

## 1. Cài đặt & kiểm tra local
```powershell
cd D:\study\im-here\mobile
npm install
npm run typecheck
npm test
```

## 2. Cấu hình Supabase (tab Bạn bè & Push Notification)
Xem hướng dẫn chi tiết từng bước tại [`supabase/README.md`](./supabase/README.md) để:
- Chạy [`supabase/schema.sql`](./supabase/schema.sql)
- Tạo file `mobile/.env` với `EXPO_PUBLIC_SUPABASE_URL` và `EXPO_PUBLIC_SUPABASE_ANON_KEY` (`sb_publishable_...`)
- Deploy Edge Function `notify-moment` và tạo Database Webhook trên bảng `public.moments` (`Insert`)

## 3. Build file APK cài thẳng lên điện thoại Android (EAS Cloud)
Không cần cài Android Studio hay Android SDK trên máy:

```powershell
cd D:\study\im-here\mobile
npx eas-cli login
npx eas-cli build --profile preview --platform android
```

- **`preview`**: build file `.apk` độc lập (đã đóng gói sẵn JS bundle), tải về cài lên điện thoại là dùng luôn không cần quét QR.
- **`development`**: build Development Client để code & hot-reload qua `npm start` + quét QR.
- *(Nếu trước đó đã cài bản `development`, hãy gỡ ra trước khi cài bản `preview` để tránh xung đột chữ ký).*

## 4. Ghim Widget màn hình chính Android
Sau khi cài APK và đăng nhập tab **Bạn bè**:
1. Nhấn giữ màn hình chính Android → chọn **Tiện ích (Widgets)**.
2. Tìm **"imin · Ảnh bạn bè"** và kéo ra màn hình chính.
3. Ảnh mới nhất từ bạn bè (cùng tên người gửi, giờ và caption) sẽ tự động cập nhật lên Widget.
