# Hướng dẫn cấu hình Supabase cho tab Bạn bè (Locket)

1. Tạo project miễn phí tại [supabase.com](https://supabase.com).
2. Vào **SQL Editor**, dán toàn bộ nội dung file `schema.sql` và bấm **Run**.
3. Vào **Authentication -> Providers -> Email**: tắt **Confirm email** nếu muốn đăng ký xong vào dùng ngay không cần xác minh email.
4. Vào **Project Settings -> API**, copy **Project URL** và **anon public key** vào file `mobile/.env`:
   ```env
   EXPO_PUBLIC_SUPABASE_URL=https://xxxx.supabase.co
   EXPO_PUBLIC_SUPABASE_ANON_KEY=eyJ...
   ```
5. *(Để nhận Push Notification khi bạn bè gửi ảnh)* Deploy Edge Function `notify-moment`:
   ```bash
   npx supabase functions deploy notify-moment --no-verify-jwt
   ```
   Sau đó vào **Database -> Webhooks -> Create a new hook**:
   - Table: `public.moments`
   - Events: `Insert`
   - Type: `Supabase Edge Functions` -> chọn `notify-moment`.
