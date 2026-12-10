# Hướng dẫn cấu hình Supabase cho tab Bạn bè (Locket)

## 1. Tạo project & chạy SQL Schema
1. Tạo project miễn phí tại [supabase.com](https://supabase.com).
2. Vào **SQL Editor**, dán toàn bộ nội dung file [`schema.sql`](./schema.sql) và bấm **Run**.
3. Vào **Authentication → Providers → Email**: tắt **Confirm email** nếu muốn đăng ký xong vào dùng ngay không cần xác minh email.

## 2. Lấy Project URL & Publishable Key cho `mobile/.env`
Trên giao diện Supabase mới:
1. **Lấy Key (`EXPO_PUBLIC_SUPABASE_ANON_KEY`):**
   - Vào **Project Settings → API Keys**.
   - Copy **Publishable key (`default`)** có dạng `sb_publishable_...` (dùng trực tiếp thay cho `anon` key cũ; **không** dùng `Secret keys` `sb_secret_...` trong app).
   - *(Hoặc bấm **View legacy API keys** ở góc trên phải nếu muốn lấy key `eyJ...` kiểu cũ).*
2. **Lấy Project URL (`EXPO_PUBLIC_SUPABASE_URL`):**
   - Ở menu bên trái, vào **INTEGRATIONS → Data API** (hoặc bấm nút **Connect** màu xanh lá ở thanh trên cùng) và copy **Project URL** dạng `https://xxxx.supabase.co` *(chỉ lấy phần gốc `https://xxxx.supabase.co`, **bỏ** đuôi `/rest/v1` nếu thấy).*
3. Tạo file `mobile/.env` (từ `mobile/.env.example`):
   ```env
   EXPO_PUBLIC_SUPABASE_URL=https://xxxx.supabase.co
   EXPO_PUBLIC_SUPABASE_ANON_KEY=sb_publishable_...
   ```

## 3. Deploy Edge Function `notify-moment` (Push Notification)
### Cách A: Deploy trực tiếp trên Web (nhanh nhất, không cần CLI)
1. Vào **Supabase Dashboard → Edge Functions → Deploy a new function → Via Editor**.
2. Đặt tên function là `notify-moment`.
3. Copy toàn bộ nội dung file [`functions/notify-moment/index.ts`](./functions/notify-moment/index.ts) dán vào rồi bấm **Deploy function**.

### Cách B: Deploy bằng Supabase CLI
1. Đăng nhập Supabase CLI:
   ```powershell
   npx supabase login
   ```
2. Deploy với `<project-ref>` (mã project trong URL `https://supabase.com/dashboard/project/<project-ref>`):
   ```powershell
   npx supabase functions deploy notify-moment --project-ref <project-ref> --no-verify-jwt
   ```

## 4. Tạo Database Webhook để tự gửi thông báo khi có ảnh mới
1. Vào **Database → Webhooks → Create a new hook**.
2. Nếu thấy mục **Required extensions (`pg_net`)** chưa bật thì bấm bật lên.
3. Điền cấu hình:
   - **General → Name:** `locket` (hoặc `notify_moment`, viết liền không dấu cách).
   - **Conditions to fire webhook:**
     - **Table:** `public.moments`
     - **Events:** chỉ tick **`Insert`** (bỏ `Update` và `Delete`).
   - **Webhook configuration → Type of webhook:** chọn **`Supabase Edge Functions`** (không chọn `HTTP Request`).
   - **Edge Function:** chọn **`notify-moment`**.
   - **Method:** `POST`, **Timeout:** `5000 ms`, **HTTP Headers:** giữ `Content-type: application/json`.
4. Bấm **Create webhook**.
