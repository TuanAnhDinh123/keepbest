# keepbest

A new Flutter project.

## Cài lại app lên iPhone (khi app hết hạn sau 7 ngày)

Dùng Apple ID miễn phí thì app chỉ chạy được 7 ngày, sau đó phải cài lại từ máy Mac.
**Đừng xóa app trên iPhone trước khi cài lại**, để giữ dữ liệu app đã lưu.

1. Cắm iPhone vào Mac bằng cáp, mở khóa iPhone.
2. Mở Terminal, chạy:

   ```bash
   cd ~/Desktop/tuananh_pj/keepbest
   flutter run --release
   ```

3. Nếu được hỏi chọn thiết bị, gõ số ứng với iPhone rồi Enter.
4. App tự mở trên iPhone là xong. Nhấn `q` trong Terminal để thoát, rồi rút cáp.

Muốn đưa code mới sửa lên iPhone cũng làm y như vậy.

### Nếu gặp lỗi

| Hiện tượng | Cách xử lý |
|---|---|
| Không thấy iPhone | Mở khóa iPhone, bấm **Tin cậy**, thử cáp khác. Chạy `flutter devices` để kiểm tra. |
| Báo Developer Mode đang tắt | iPhone: **Cài đặt → Quyền riêng tư & Bảo mật → Chế độ nhà phát triển**, bật lên rồi khởi động lại. |
| Báo nhà phát triển chưa được tin cậy | iPhone: **Cài đặt → Cài đặt chung → Quản lý VPN & Thiết bị**, chọn Apple ID, bấm **Tin cậy** (cần có mạng). |
| Lỗi ký app (code sign, provisioning profile) | Xcode: **Settings → Accounts**, đăng nhập lại Apple ID. Sau đó chạy `open ios/Runner.xcworkspace`, vào **Runner → Signing & Capabilities**, kiểm tra ô **Team**. |
| Mac hỏi mật khẩu cho `codesign` | Nhập mật khẩu máy Mac, bấm **Always Allow**. |
| Kết nối bị ngắt khi đang cài | Giữ iPhone mở khóa và chạy lại lệnh. |

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
