# Drive

App quản lý file (Flutter, Android), chưa đồng bộ online. Phiên bản 0.7.0.

Tải APK mới nhất: https://github.com/hoangphong17349/Drive/releases/download/apk/drive.apk

**Đọc README của repo `hoangphong17349/test` (app Soạn thảo) trước**: cách làm việc với chủ repo, định dạng file `.sdoc`, lưu ý build. Quy tắc chung: giải thích mọi từ tiếng Anh, không kẻ bảng, đang thảo luận thì không code, đẩy thẳng `main`, **KHÔNG tạo lại `signing/debug.keystore`**.

- Thêm hay sửa tính năng, cấu trúc, cách làm việc thì **cập nhật README.md luôn** trong cùng lần đẩy (cả repo nào bị ảnh hưởng).

## Tính năng

- Trang chính là thư mục người dùng chọn (chọn cùng thư mục với Soạn thảo).
- Nút +: tài liệu mới (mở ngay trong Soạn thảo), thư mục mới (thư mục thật), thêm file từ máy.
- Mở, đổi tên, di chuyển, xóa (xóa thật trên máy), tìm theo tên cả thư mục con, sao chép ID tài liệu.
- Tài liệu mở từ Drive: quay lại thì về Drive (do app Soạn thảo xử lý, cần Soạn thảo 0.12.1 trở lên).
- Nhấn giữ để chọn nhiều: di chuyển, xóa, đổi màu (khi chỉ chọn thư mục).
- Màu thư mục: lưu ở `mau-thu-muc.json` ngoài cùng (Drive ẩn file này), đi theo khi đổi tên, di chuyển trong Drive.
- Gỡ app không mất file. File của bản cũ (lưu trong app) tự chuyển sang thư mục đã chọn.

## Cấu trúc

- `lib/main.dart`: giao diện
- `lib/store.dart`: thao tác file, ID, chuyển file cũ
- `native/FolderChannel.kt`: **giống hệt** bản bên repo `test`
- `native/MainActivity.kt`: mở tài liệu bằng Soạn thảo
- `native/patch.py`: chép code Android, icon vào dự án
- `test/widget_test.dart`: kiểm thử
