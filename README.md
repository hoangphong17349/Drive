# Drive

App quản lý file trên máy (Flutter, Android). File lưu riêng trong app, chưa đồng bộ online.

**Tính năng:** tạo thư mục, thêm file từ máy, mở bằng app khác, đổi tên, xóa, tìm theo tên.

**Nối với app Docs** (repo `test`): Docs tự gửi bản `.txt` vào thư mục `Docs`. Code nhận ở `native/InboxProvider.kt`, chỉ nhận từ app ký cùng khóa.

**Lưu ý:** gỡ app là mất toàn bộ file đã lưu trong app.

## Lấy APK

Tab Actions → Build APK → lần chạy mới nhất có dấu ✅ → Artifacts → `drive-apk`.

## Khóa ký: KHÔNG tạo lại

`signing/debug.keystore` là khóa cố định. **Không tạo mới, thay hay xóa**, nếu không sẽ không cài đè được.

Khóa này công khai, chỉ để test. Trước khi phát hành thật, đổi sang khóa bí mật (GitHub Secrets).
