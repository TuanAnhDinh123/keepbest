# CLAUDE.md – Hướng dẫn cho Claude Code

## Dự án
**Keepbest** – app Flutter dọn dẹp bộ nhớ điện thoại: tìm ảnh trùng hoặc gần giống, ảnh mờ, và nén ảnh/video.
Ưu tiên Android trước, iOS sau.

**Luôn đọc `docs/PLAN.md` trước khi bắt đầu một việc mới.** Khi một quyết định thay đổi hoặc một mục trong lộ trình hoàn thành, cập nhật `docs/PLAN.md` (tick checkbox, ghi lại quyết định).

## Quy tắc bắt buộc
1. **Không bao giờ xóa ảnh/video mà không có xác nhận của người dùng.** Mọi thao tác xóa phải đi qua màn hình duyệt và hộp thoại xác nhận của hệ thống.
2. **Không gửi dữ liệu ra mạng.** Không thêm analytics, crash report hay bất kỳ lệnh gọi mạng nào nếu chưa được hỏi ý kiến.
3. Ảnh được đánh dấu yêu thích không bao giờ được chọn sẵn để xóa.
4. Khi nén: tạo bản mới, kiểm tra bản mới hợp lệ, rồi mới xóa bản gốc.

## Lệnh thường dùng
```bash
flutter pub get          # cài dependencies
flutter run              # chạy trên thiết bị/emulator đang kết nối
flutter test             # chạy unit test
flutter analyze          # kiểm tra lỗi và style
flutter build apk        # build APK Android
```
Sau mỗi thay đổi đáng kể: chạy `flutter analyze` và `flutter test`, sửa hết lỗi trước khi báo xong.

## Cấu trúc thư mục (dự kiến)
```
lib/
  main.dart
  core/          # thuật toán thuần Dart, KHÔNG phụ thuộc Flutter UI
    hashing/     # dHash, khoảng cách Hamming
    grouping/    # gom nhóm (Union-Find), cửa sổ thời gian
    scoring/     # độ nét (Laplacian), chọn tấm giữ lại
  data/          # truy cập thư viện ảnh (photo_manager), cache (database)
  features/      # mỗi tính năng một thư mục: duplicates/, blurry/, compress/
  ui/            # widget dùng chung, theme
test/            # unit test, ưu tiên test cho lib/core
docs/
  PLAN.md
```

## Quy ước code
- Thuật toán trong `lib/core` phải là hàm thuần, có **unit test**, để test được mà không cần điện thoại.
- Tính toán nặng (hash, độ nét) chạy trong **isolate**, không chạy trên luồng giao diện.
- Dùng thumbnail nhỏ từ hệ thống để tính hash, không giải mã ảnh gốc.
- Văn bản giao diện bằng **tiếng Việt**. Gom chuỗi vào một chỗ để sau này dễ thêm tiếng Anh.
- Commit nhỏ, mô tả rõ ràng (ví dụ: `feat: tính dHash cho ảnh`, `fix: lỗi quyền truy cập Android 14`).

## Giao tiếp
- Người dùng nói tiếng Việt, đang học vibe code: giải thích ngắn gọn, dễ hiểu, tránh thuật ngữ khi không cần thiết.
- Trước khi làm thay đổi lớn (đổi kiến trúc, thêm package mới), nêu phương án và hỏi trước.
