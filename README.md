# Drive

App quản lý file trên máy (Flutter, Android), chưa đồng bộ online.

**Tính năng:** trang chính là thư mục người dùng chọn; tạo tài liệu, tạo thư mục, thêm file từ máy, mở, đổi tên, di chuyển, xóa, sao chép ID tài liệu (để liên kết trong Soạn thảo), tìm theo tên (cả thư mục con).

**Dùng chung với app Soạn thảo** (repo `test`): hai app chọn cùng thư mục, bấm file `.sdoc` để mở trong Soạn thảo. Code Android ở `native/` (`FolderChannel.kt` giống hệt bên repo `test`).

File nằm trong thư mục trên máy nên gỡ app không mất. Bản cũ lưu file riêng trong app, bản mới tự chuyển sang thư mục đã chọn.

## Lấy APK

Tải thẳng bản mới nhất: https://github.com/hoangphong17349/Drive/releases/download/apk/drive.apk

## Khóa ký: KHÔNG tạo lại

`signing/debug.keystore` là khóa cố định. **Không tạo mới, thay hay xóa**, nếu không sẽ không cài đè được.

Khóa này công khai, chỉ để test. Trước khi phát hành thật, đổi sang khóa bí mật (GitHub Secrets).
