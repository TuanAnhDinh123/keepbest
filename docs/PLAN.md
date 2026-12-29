# Keepbest – Kế hoạch dự án

> Tài liệu này là "nguồn sự thật" của dự án. Mọi quyết định về tính năng, cơ chế và lộ trình đều ghi ở đây. Khi chốt điều gì mới, cập nhật file này.

## 1. Tổng quan

**Keepbest** là app dọn dẹp bộ nhớ điện thoại, tập trung vào ảnh và video:

- Tìm ảnh **trùng** và **gần giống nhau** (chụp liên tiếp, ảnh tải lại từ Zalo/Messenger…), tự gợi ý **tấm đẹp nhất để giữ**, người dùng duyệt rồi xóa phần còn lại.
- Tìm ảnh **mờ, rung, chụp nhầm**.
- **Nén ảnh và video** để giảm dung lượng (hữu ích nhất cho người dùng iCloud).

**Nguyên tắc cốt lõi**

1. **Không bao giờ tự xóa.** Mọi thao tác xóa đều do người dùng duyệt và xác nhận.
2. **Xử lý 100% trên máy.** Không upload ảnh lên server. Đây cũng là điểm mạnh để quảng bá. Ngoại lệ duy nhất: khi người dùng bấm “Chuyển sang PC”, clip được chép tới PC của chính họ trong mạng nhà.
3. **An toàn trước, tiện sau.** Ảnh xóa đi vào thùng rác hệ thống (còn khôi phục được khoảng 30 ngày).

## 2. Nền tảng và công nghệ

- **Flutter** – một codebase cho cả Android và iOS.
- **Ưu tiên Android trước**, sau đó chỉnh cho iOS.
- Truy cập thư viện ảnh và xóa: package `photo_manager`.
- Lưu cache kết quả (dấu vân tay ảnh, điểm độ nét): database cục bộ (`sqflite`).
- Tính toán nặng chạy trong **isolate** để giao diện không bị giật.
- Nén video: dùng bộ mã hóa có sẵn của hệ điều hành (Android: Media3 Transformer / MediaCodec; iOS: AVFoundation) qua plugin hoặc platform channel.

## 3. Lộ trình

### Bản 1 – Ảnh trùng và gần giống (Android)

> **Bản thử nghiệm (12/2026):** đã viết code, `flutter analyze` sạch, `flutter test` qua 142/142 (gồm cả mục “Dọn ảnh linh tinh” của Bản 2 và mục “Clip” của Bản 3). Đã build được APK debug sau khi thêm mục “Clip”. **Chưa thử trên điện thoại.** Chỉ tick một mục khi đã làm đủ và chạy được trên máy thật.

- [ ] Xin quyền truy cập ảnh, xử lý cả trường hợp người dùng chỉ cho phép một phần ảnh. *(đã viết code, chờ thử)*
- [ ] Quét thư viện ảnh, hiển thị tiến độ. *(đã viết code: luôn quét hết thư viện, đọc danh sách theo trang, có tiến độ "đã xử lý / tổng số" và nút dừng; chờ thử)*
- [ ] Tính dấu vân tay (dHash) cho mỗi ảnh, lưu cache. *(đã viết dHash và cache, lưu kèm độ nét, độ sáng, dung lượng; chờ thử)*
- [ ] So sánh, gom nhóm ảnh trùng hoặc gần giống. *(đã viết code, có thanh trượt ngưỡng 0–20, chờ thử)*
- [ ] Chấm điểm và chọn sẵn tấm giữ lại trong mỗi nhóm. *(đã viết theo yêu thích → độ phân giải → dung lượng, có test cho 0/1/nhiều ảnh yêu thích; độ nét đã tính và lưu nhưng chưa dùng để chọn)*
- [ ] Màn hình duyệt nhóm: xem ảnh to, tự chọn số ảnh giữ. *(đã viết: chạm ảnh để đổi giữ/xóa, giữ bao nhiêu tấm tùy ý hoặc xóa hết; nút “Giữ tất cả” và “Chọn xóa hết”; chạm kính lúp để xem toàn màn hình, phóng to, vuốt so sánh; chờ thử)*
- [ ] Nút "Xóa X ảnh, tiết kiệm Y MB" → hộp thoại xác nhận của hệ thống. *(đã viết code, chuyển vào thùng rác; có thêm nút xóa riêng cho từng nhóm; xóa hết cả nhóm thì có cảnh báo riêng trước; chờ thử)*
- [ ] Mục “Đã xử lý”: nhớ nhóm đã duyệt xong, không hiện lại ở lần quét sau. *(đã viết code, có màn hình xem và nút đưa lại; chờ thử)*

### Bản 2 – Ảnh mờ và màn hình tổng quan
- [ ] Mục “Dọn ảnh linh tinh”: chụp màn hình, quá tối, mờ; có “Giữ lại” và chỗ bỏ quyết định. *(đã viết code và test, chờ thử trên máy thật)*
- [ ] Phát hiện ảnh mờ, rung. *(đã viết, đo theo vùng nét nhất; rung theo một hướng có thể bị bỏ sót; chờ chỉnh ngưỡng trên ảnh thật)*
- [ ] Phát hiện ảnh chụp nhầm (quá tối, quá sáng). *(đã viết phần quá tối; chưa làm quá sáng)*
- [ ] Màn hình chính: "Bạn có thể giải phóng ~X GB", chia theo từng loại. *(đã có vòng dung lượng cho ảnh trùng và ảnh linh tinh; chưa gồm clip; chờ thử)*

### Bản 3 – Nén ảnh và video
- [ ] Liệt kê video và ảnh nặng nhất. *(đã viết phần clip: mục “Clip” xếp theo dung lượng, xem trước, chọn xóa; chờ thử trên máy thật; chưa làm phần ảnh nặng nhất)*
- [ ] Gợi ý clip nên xóa: trùng y hệt và quá ngắn (dưới 3 giây). *(đã viết code và test, chờ thử trên máy thật)*
- [ ] Chuyển clip sang thư mục share trên PC, kiểm tra khớp rồi mới hỏi xóa (Android 11+). *(đã viết code và test, đã chép thử với máy chủ share Samba; chưa thử với Windows và điện thoại thật)*
- [ ] Chọn mức nén, xem trước dung lượng sau nén.
- [ ] Nén → lưu bản mới (giữ ngày chụp, vị trí) → xóa bản gốc sau khi người dùng xác nhận.

### Bản 4 – iOS
- [ ] Chạy và kiểm tra trên iPhone, chỉnh phần quyền truy cập, xóa và nén. *(đã viết phần quyền và xóa, đã gắn icon; chưa build được vì máy chưa có Xcode; chờ thử)*
- [ ] Hỗ trợ chế độ "Quyền truy cập giới hạn" của iOS. *(dùng chung code với Android 14, chờ thử)*

### Ý tưởng để sau
- Lọc riêng ảnh chụp màn hình cũ (OTP, mã QR, hóa đơn).
- Dọn ảnh và video Zalo/Messenger (Android).
- Dùng AI (embedding ảnh) để nhận ra "cùng cảnh, khác góc chụp".
- Kiếm tiền: freemium – miễn phí cơ bản, trả phí để mở nén video, xóa hàng loạt không giới hạn…

## 4. Cơ chế tìm ảnh trùng

### 4.1. Dấu vân tay ảnh (dHash – difference hash)
1. Lấy **thumbnail nhỏ** của ảnh từ hệ thống (không giải mã ảnh gốc, để chạy nhanh).
2. Thu nhỏ còn **9×8 pixel**, chuyển sang **ảnh xám**.
3. Mỗi hàng so từng pixel với pixel bên phải: sáng hơn → `1`, ngược lại → `0`.
4. Thu được **64 bit** = dấu vân tay của ảnh.

Ảnh bị nén lại, đổi kích thước hay chỉnh màu nhẹ vẫn cho dấu vân tay gần như giống hệt.

### 4.2. So sánh
- Khoảng cách **Hamming** = số bit khác nhau giữa hai dấu vân tay.
- `0–5`: gần như chắc chắn trùng hoặc chụp liên tiếp. `≥ 20`: khác hẳn.
- Ngưỡng mặc định ban đầu: **≤ 8** (sẽ chỉnh lại sau khi thử trên ảnh thật). Cho phép người dùng chọn mức "Chặt / Vừa / Lỏng".

### 4.3. Tăng tốc và giảm nhầm
- Sắp xếp ảnh theo **thời gian chụp**, chỉ so các ảnh nằm trong một cửa sổ thời gian (ví dụ 5 phút).
- Riêng ảnh **trùng y hệt** (cùng dấu vân tay, cùng chiều rộng × cao, cùng dung lượng file) thì so trên toàn thư viện, bất kể thời gian (bắt được ảnh tải đi tải lại nhiều lần).
- Lưu cache theo `asset id + thời gian sửa đổi`, lần quét sau chỉ xử lý ảnh mới hoặc đã sửa.
- Gom nhóm chạy trong isolate.

### 4.4. Gom nhóm
- Dùng **Union-Find**: A giống B, B giống C → A, B, C chung một nhóm.

### 4.5. Chọn tấm giữ lại
Chấm điểm mỗi ảnh trong nhóm, ưu tiên theo thứ tự:
1. **Độ nét** – phương sai của bộ lọc Laplacian (ảnh nét có nhiều cạnh sắc → phương sai cao).
2. **Độ phân giải** cao hơn.
3. **Dung lượng file** lớn hơn (thường là bản gốc, chưa qua nén của Zalo/Messenger).
4. Ảnh đã được người dùng đánh dấu **yêu thích** thì luôn giữ, không bao giờ chọn sẵn để xóa.

### 4.6. Trường hợp dễ nhầm (phải để người dùng duyệt)
- Hai ảnh chụp cùng chỗ nhưng khác người.
- Ảnh tài liệu, hóa đơn cùng mẫu.
- Ảnh nền đơn sắc, ảnh tối gần như đen.

## 5. Cơ chế nén

- **Ảnh:** giảm độ phân giải (ví dụ cạnh dài tối đa 4000 px), lưu lại bằng HEIC/JPEG chất lượng ~80–85, **giữ EXIF** (ngày chụp, vị trí). Thường giảm 50–80%.
- **Video:** chuyển 4K → 1080p, mã hóa H.265 (HEVC) nếu máy hỗ trợ. Đây là phần tiết kiệm nhiều nhất.
- Nén là **mất chi tiết vĩnh viễn** → luôn cảnh báo người dùng, khuyên giữ bản gốc cho ảnh quan trọng.
- Không ghi đè được file gốc → quy trình: tạo bản nén mới, kiểm tra bản mới hợp lệ, rồi mới xóa bản gốc.
- Ghi chú: Google Photos đã có chế độ "Tiết kiệm dung lượng" khi tải lên; iCloud thì luôn lưu bản gốc → tính năng nén có giá trị nhất với người dùng iCloud.

## 6. Lưu ý theo nền tảng

### Android
- Quyền: Android 13+ dùng `READ_MEDIA_IMAGES` và `READ_MEDIA_VIDEO`; Android 12 trở xuống dùng `READ_EXTERNAL_STORAGE`. Android 14+ có thể chỉ được cấp quyền một phần ảnh.
- Xóa: Android 11+ bắt buộc hiện hộp thoại xác nhận của hệ thống. Gom nhiều ảnh vào **một lần xác nhận**.

### iOS
- Truy cập qua PhotoKit, có chế độ "Quyền truy cập giới hạn".
- Xóa ảnh luôn có hộp thoại xác nhận của hệ thống; ảnh vào album "Đã xóa gần đây".
- Nén: không sửa được ảnh gốc theo cách giảm dung lượng → phải tạo ảnh mới rồi xóa ảnh cũ.

## 7. Các quyết định đã chốt
- Tên app: **Keepbest**. Tên project Flutter: `keepbest`.
- Công nghệ: Flutter.
- Thứ tự: Android trước, iOS sau.
- Gộp tìm ảnh trùng, ảnh mờ và nén vào chung một app.
- Không có backend, xử lý hoàn toàn trên máy.
- Xóa ảnh = chuyển vào thùng rác hệ thống (Android 11+). Bản thử nghiệm **không xóa** trên Android 10 trở xuống, vì ở đó ảnh sẽ mất vĩnh viễn.
- "Trùng y hệt" phải cùng cả dung lượng file, để ảnh nền trơn hay ảnh tối (dấu vân tay dễ giống nhau) không bị gom nhầm trên toàn thư viện.
- Phạm vi quét: luôn quét hết thư viện, không hỏi. Bấm dừng thì hiện kết quả của phần đã xử lý; lần sau quét tiếp phần còn lại.
- Cache phân tích ảnh (12/2026): dùng `sqflite`, lưu dần mỗi đợt 20 ảnh.
  - Đổi cách tính (hash, độ nét, độ sáng, kích thước thumbnail) thì **phải tăng `analysisVersion`** trong `lib/core/analysis/photo_analysis.dart` để ảnh được phân tích lại.
  - Không lưu trạng thái yêu thích. Ảnh lỗi cũng không lưu, lần sau thử lại.
  - Chỉ xóa mục cũ khi app có quyền xem toàn bộ ảnh, đã đọc đủ danh sách và danh sách không rỗng (`photo_manager` có thể trả về rỗng khi bộ nhớ tạm thời không đọc được).
  - Tắt sao lưu Android (`allowBackup="false"`) để dữ liệu này không lên Google Drive.
- Thumbnail để phân tích: 256 px (trước là 64 px), vì 64 px quá nhỏ để đo độ nét.
- Sau khi xóa (theo nhóm hoặc xóa tất cả): **không quét hay gom nhóm lại**, chỉ bỏ những ảnh đã thực sự bị xóa; nhóm đã xóa hết ảnh được chọn thì chuyển vào “Đã xử lý”. Kéo thanh ngưỡng sau đó sẽ gom lại trên các ảnh còn lại, trừ nhóm đã xử lý.
- Số ảnh giữ (12/2026): người dùng giữ bao nhiêu tấm tùy ý, kể cả **xóa hết cả nhóm**. App vẫn đề xuất một tấm và không chọn sẵn ảnh yêu thích; “Chọn xóa hết” là lựa chọn chủ động nên gồm cả ảnh yêu thích, và cảnh báo ghi rõ số ảnh yêu thích.
- Nhóm đã xử lý (12/2026):
  - Vào mục này khi mọi ảnh đã chọn trong nhóm được xóa thành công, hoặc khi bấm “Giữ tất cả”. Hủy, lỗi hay xóa một phần thì chưa tính. Khi xóa nhiều nhóm cùng lúc thì xét riêng từng nhóm.
  - Lưu ở `resolved_groups.db`, tách khỏi cache `photo_analysis.db`. Đây là quyết định của người dùng, **không được xóa khi tăng `analysisVersion` hay dọn cache**.
  - Nhận diện theo id các ảnh được giữ: nhóm mà **mọi ảnh** đều đã được quyết định giữ thì ẩn, ở mọi ngưỡng. Có ít nhất một ảnh chưa quyết định thì hiện lại, ghi nhãn “Mới” và “Đã chọn giữ”; ảnh đã chọn giữ không bị chọn sẵn để xóa.
  - Xử lý lại thì gộp với bản ghi cũ có chung ảnh, mỗi ảnh chỉ nằm trong một nhóm đã xử lý.
- Dọn ảnh linh tinh (12/2026):
  - Ba mục, mỗi ảnh chỉ nằm một mục theo thứ tự ưu tiên: chụp màn hình → quá tối → mờ. Không chọn sẵn ảnh nào. Không có mục ảnh tải về từ Zalo/Messenger.
  - Không hiện ảnh yêu thích, ảnh đã quyết định giữ (theo nhóm hoặc từng ảnh), ảnh trong nhóm trùng chưa duyệt (theo ngưỡng giống nhau đang chọn) và ảnh không đọc được.
  - Ngưỡng nằm ở đầu `lib/core/junk/junk_photos.dart`, thiên về bỏ sót. Sửa ngưỡng **không cần** tăng `analysisVersion`. Giá trị ban đầu được ước lượng từ ảnh mẫu, chưa chỉnh trên ảnh thật.
  - Chụp màn hình: theo thư mục `Screenshots` (Android) hoặc cờ của hệ thống (iOS), không đoán theo nội dung.
  - Mờ: lấy độ nét của vùng 32 px nét nhất, đo ở cỡ cạnh ngắn 256 px; bỏ qua ảnh trơn và ảnh gốc nhỏ. Thumbnail có cạnh ngắn dưới 256 px thì không đo, cần kiểm tra lại khi làm iOS.
  - Quá tối: độ sáng trung bình thấp **và** vùng sáng nhất cũng tối.
  - Ảnh lẻ đã giữ lưu ở bảng `kept_singles` trong `resolved_groups.db`, xem và bỏ ở mục “Đã xử lý” → “Ảnh lẻ đã giữ”. Ảnh này vào nhóm trùng thì không bị chọn sẵn để xóa; khi nhóm đó xử lý xong thì quyết định chuyển sang nhóm.
- Mục “Clip” (12/2026):
  - Package: `video_player` (phát xem trước) và `crypto` (SHA-256). Chỉ dùng với file trên máy.
  - Quyền ảnh và video được xin trong **cùng một lần hỏi**, sau đó xét riêng từng loại: không có quyền video thì chỉ phần Clip không dùng được.
  - Clip trùng y hệt: chỉ đọc nội dung những clip cùng dung lượng và thời lượng, so SHA-256 của toàn bộ file. Đọc từng phần trong isolate, dừng được giữa chừng. Đang so thì khóa nút xóa và giữ, vì chưa đủ thông tin để cảnh báo xóa hết mọi bản.
  - Clip quá ngắn: hằng số `shortVideoLimit` trong `lib/core/videos/video_suggestions.dart`. Không rõ thời lượng thì bỏ qua.
  - Không chọn sẵn. Clip yêu thích và clip đã giữ không được gợi ý, nhưng vẫn nằm trong danh sách theo dung lượng (có ghi nhãn) và vẫn được tính khi cảnh báo xóa hết mọi bản.
  - Dung lượng và hash lưu ở bảng `video_analysis` trong `photo_analysis.db`; clip đã giữ lưu ở bảng `kept_videos` trong `resolved_groups.db`. Nâng cấp không làm mất dữ liệu ảnh.
  - Clip chỉ có trên đám mây: không đọc, không tải, ghi “chưa kiểm tra được”. Trên Android, clip chỉ nằm trên Google Photos không có trong thư viện của máy nên app không thấy.
  - Android 10: không so clip trùng, vì phải chép cả clip vào bộ nhớ app mới đọc được.
- Chuyển clip sang PC (12/2026):
  - Kết nối thẳng tới thư mục share của Windows (SMB) bằng `dart_smb2`, có ký dữ liệu (`signing`). Thư viện này còn mới và ít người dùng nên **cố định đúng phiên bản**; muốn nâng thì chạy lại `test/data/smb_pc_transfer_test.dart` với một máy chủ share thật (cách chạy ghi ở đầu file).
  - Quyền `INTERNET` chỉ dùng cho việc này, chỉ kết nối tới địa chỉ người dùng nhập. Không dùng cho việc khác nếu chưa hỏi.
  - Thông tin PC và mật khẩu lưu bằng `flutter_secure_storage` (mã hóa, chỉ trên máy), và chỉ lưu khi đã thử ghi được.
  - Thứ tự: chép → đọc lại từ PC và so từng byte → người dùng bấm xóa → hệ thống hỏi xác nhận. Chỉ clip đã khớp mới được đưa vào nút xóa. Clip vào thùng rác như bình thường.
  - Nhận **tên máy** hoặc IP, vì IP của PC dùng Wi-Fi có thể đổi. App tự hỏi tên trong mạng nhà bằng mDNS, LLMNR và NetBIOS (`lib/data/pc_finder.dart`), không cần thêm thư viện, và bỏ mọi địa chỉ nằm ngoài mạng nhà. *(NetBIOS đã thử với Samba; chưa thử với Windows và điện thoại thật)*
  - Có thể chọn thư mục con (ví dụ `Clip/android`), chưa có thì app tạo.
  - Không ghi đè file trên PC: trùng tên mà khác nội dung thì thêm số, giống hệt thì coi như đã chép. File duy nhất app xóa trên PC là file do chính nó tạo: file thử, bản không khớp và bản chép dở (`.part-…`).
  - Xin `ACCESS_MEDIA_LOCATION` lúc bấm chuyển, vì thiếu quyền này Android xóa vị trí quay trong bản chép. Bị từ chối thì vẫn chép nhưng cảnh báo trước khi xóa.
  - Phải mở app và để màn hình sáng khi chép (app tự giữ sáng); chưa chạy nền.
  - Khi nâng `targetSdk` lên 37 (Android 17) phải xin thêm quyền `ACCESS_LOCAL_NETWORK`.
  - iOS chưa có nút này.
- iOS (12/2026):
  - Yêu cầu iOS 15 trở lên. Mã app (bundle ID): `app.keepbest.cleaner`; Android vẫn là `com.example.keepbest`, cần đổi trước khi phát hành.
  - Xóa = chuyển vào album “Đã xóa gần đây”, iOS tự hỏi xác nhận. iOS không phân biệt “người dùng hủy” với “lỗi”, nên cả hai đều báo là đã hủy.
  - iOS bắt chép clip ra bộ nhớ riêng của app mới đọc được. Bản sao tạm do `lib/data/temp_copies.dart` quản lý, xóa ngay khi so hoặc xem xong; máy gần đầy thì clip nặng có thể chưa so được.
  - Thư mục dữ liệu của app được đánh dấu không sao lưu lên iCloud (trong `AppDelegate.swift`).
  - Clip chỉ có trên iCloud: không tải. Ảnh chỉ có trên iCloud: iOS có thể tự tải bản xem trước từ iCloud của người dùng khi quét hoặc xem lớn (`photo_manager` không cho tắt).
- Ảnh yêu thích: đọc từ `MediaStore.IS_FAVORITE`, chỉ có từ **Android 11** trở lên (Android 10 trở xuống luôn coi là "không yêu thích"). Chỉ thấy ảnh mà ứng dụng thư viện đã ghi trạng thái yêu thích vào MediaStore – cần thử với Google Photos / thư viện của hãng.
- Xem ảnh to: tải bản giải mã từ ảnh gốc, cạnh dài tối đa 4096 px (không phải thumbnail nhỏ), để không tốn bộ nhớ với ảnh 48–200 MP.

- Giao diện (12/2026, phương án A “Ngọc đêm”):
  - Chỉ có nền tối, màu lấy từ icon app. Màu ở `lib/ui/app_colors.dart`, theme ở `lib/ui/app_theme.dart`. Font Be Vietnam Pro đóng gói sẵn trong app, không tải từ mạng.
  - iOS dùng chung giao diện; màn hình khởi động cũng nền tối, và `UIUserInterfaceStyle = Dark` để hộp thoại của hệ thống cùng tông. *(chưa build được trên iPhone)*
  - Tối giản chữ: giữ hay xóa thể hiện bằng **cả màu và biểu tượng** (dấu tích xanh ngọc, thùng rác đỏ cam). Nút chỉ có biểu tượng thì phải có `tooltip`.
  - Mỗi nhóm là một thẻ, không đánh số. Việc xóa chủ yếu làm theo từng nhóm; nút xóa mọi nhóm nằm **cuối danh sách**, không ghim dưới màn hình, chỉ hiện khi có từ 2 nhóm.
  - Bố cục ảnh (12/2026, thay cho ô vuông): ảnh giữ đúng tỉ lệ, phần tính nằm ở `lib/core/layout/photo_layout.dart`.
    - Nhóm trùng: tấm nên giữ là ảnh lớn, có nhãn “Nên giữ”; ảnh dọc thì các tấm nhỏ xếp bên phải, ảnh ngang thì xếp bên dưới. Chọn giữ hay xóa không làm ảnh đổi chỗ. Nhóm hai ảnh, hoặc tấm lớn sẽ cao quá, thì xếp hàng đều.
    - Ảnh linh tinh: ngang dọc xen kẽ, lấp kín từng hàng. “Ảnh lẻ đã giữ” vẫn là ô vuông vì chỉ lưu id.
    - Ảnh dài hơn tỉ lệ 0,45–2,4 thì bị cắt bớt khi hiện trong danh sách. Ảnh lớn dùng thumbnail 720 px, ảnh nhỏ 300 px.
    - Kích thước ảnh lấy theo chiều đã xoay (`orientatedWidth/Height`). *(chờ thử trên máy thật)*
  - Thanh chỉnh ngưỡng nằm trong bảng mở từ nút cạnh tiêu đề “Ảnh trùng”.
  - Màn hình xem ảnh: thông số ảnh, dải ảnh nhỏ để chuyển nhanh, công tắc giữ/xóa.
  - Vòng dung lượng ở màn hình chính = ảnh trùng đang chọn xóa + toàn bộ ảnh linh tinh (chưa gồm clip).

## 8. Câu hỏi còn mở
- Ngưỡng Hamming và cửa sổ thời gian tối ưu (cần thử trên ảnh thật).
- Chọn plugin nén video cụ thể.
- Mô hình thu phí (khi nào và giới hạn gì ở bản miễn phí).

## Nhận diện thương hiệu

- **Icon app (chốt 19/12/2026, phương án D "Vòng dung lượng"):** vòng đo dung lượng đang trống dần ra, ngôi sao lấp lánh ở giữa = bộ nhớ được giải phóng. Ý tưởng chung là tối ưu bộ nhớ, không chỉ riêng ảnh. Nền xanh lục đậm chuyển xanh đêm (`#0F766E` → `#0B1E3F`), vòng xanh ngọc chuyển xanh chanh. File gốc ở `assets/icon/`, đã gắn vào Android (icon thích ứng cho Android 8+ và icon thường cho máy cũ). Đã gắn vào iOS (12/2026).
