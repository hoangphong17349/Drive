# Drive

App quản lý file trên máy (Flutter, Android). File lưu riêng trong app, chưa đồng bộ online.

**Tính năng:** tạo thư mục, thêm file từ máy, mở bằng app khác, đổi tên, xóa, tìm theo tên.

**Thư mục chung với app Docs** (repo `test`): mục `Tài liệu Docs` đọc các file `.sdoc` trong thư mục người dùng chọn, bấm để mở trong Docs. Code Android ở `native/`.

**Lưu ý:** gỡ app là mất toàn bộ file đã lưu trong app.

## Lấy APK

Tải thẳng bản mới nhất: https://github.com/hoangphong17349/Drive/releases/download/apk/drive.apk

## Khóa ký: KHÔNG tạo lại

`signing/debug.keystore` là khóa cố định. **Không tạo mới, thay hay xóa**, nếu không sẽ không cài đè được.

Khóa này công khai, chỉ để test. Trước khi phát hành thật, đổi sang khóa bí mật (GitHub Secrets).
