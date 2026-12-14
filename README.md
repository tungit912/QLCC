# Smart Building – GitHub Pages V2.0

## 1. Supabase
- Tạo project mới tại https://supabase.com/dashboard.
- SQL Editor > New query: dán toàn bộ setup.sql và Run một lần.
- Authentication > Users > Add user > Create new user: tạo email quản trị và mật khẩu mạnh, chọn xác nhận email nếu phù hợp. Tắt Allow new users to sign up trong Authentication settings nếu chỉ cấp tài khoản nội bộ.
- SQL Editor > New query: chạy lệnh sau, thay email bằng email quản trị thực tế:
```sql
insert into public.sb_profiles(id,username,name,role)
select id,email,'Ban quản trị','admin' from auth.users where email='admin@example.com';
```
- Trong Connect / API Keys của project, lấy Project URL và Publishable key (hoặc legacy anon key). Điền vào config.js. TUYỆT ĐỐI không dùng secret key, service_role hay mật khẩu cơ sở dữ liệu.

## 2. GitHub Pages
- Tạo repository mới, ví dụ smart-building, public nếu dùng GitHub Free.
- Upload index.html, config.js, .nojekyll vào thư mục gốc repository. Không cần đưa setup.sql lên GitHub.
- Settings > Pages > Build and deployment > Deploy from a branch > main > /(root) > Save.
- Mở URL GitHub cung cấp, ví dụ https://TEN-TAI-KHOAN.github.io/smart-building/.
- Đăng nhập bằng email quản trị đã tạo. Tạo căn hộ trong menu Căn hộ.
- Với mỗi cư dân: tạo email/password tại Supabase Authentication > Users trước, sau đó vào menu Cư dân trên website để gán email vào căn hộ. Không tạo tài khoản cư dân bằng mật khẩu trong giao diện website.

## 3. Kiểm thử trước khi dùng thật
- Dùng hai tài khoản cư dân thuộc cùng căn hộ, thử bỏ phiếu cùng một phiếu; chỉ một phiếu được chấp nhận.
- Kiểm tra tài khoản cư dân không thể tạo hoặc kết thúc phiếu, không thấy kết quả trước khi đóng, không xem kiến nghị của căn hộ khác.
- Thử trên hai điện thoại, kiểm tra dữ liệu sau tải lại trang, xuất CSV, thời hạn giờ Việt Nam.
- SQL dùng RPC kiểm tra quyền và khóa hàng khi bỏ phiếu; các bảng không cấp quyền truy cập trực tiếp cho anon/authenticated. Không bỏ các kiểm soát này.
- Đây là bản chuyển đổi demo, chưa chạy kiểm thử với Supabase thật, chưa kiểm thử tải, chưa kiểm toán bảo mật. Không nhập dữ liệu cá nhân thật trước khi thẩm định. Chưa tự động tạo tài khoản, chưa QR, chưa đồng bộ thời gian thực (tải lại trang để cập nhật), chưa di chuyển dữ liệu SQLite cũ. Không có tài khoản mẫu mặc định.

## V2.0 – Nâng cấp không xóa dữ liệu
- Nếu đã dùng V1.0: sao lưu Supabase, chạy upgrade_v2.sql trong SQL Editor. Không chạy lại setup.sql. Giữ config.js hiện tại, chỉ thay index.html trên GitHub.
- Nếu cài mới: chạy setup.sql trước, sau đó upgrade_v2.sql, rồi thực hiện các bước cấu hình V1.0 phía trên.
- QR được tạo trong trình duyệt từ URL đang sử dụng; QR không chứa thông tin cá nhân hay khóa truy cập. Cư dân vẫn phải đăng nhập. Phụ thuộc CDN qrcodejs và Supabase JS.
- Hội nghị: tạo lịch, cư dân xác nhận tham dự trong thời gian mở; mỗi căn hộ một lượt. Đây là tự xác nhận trực tuyến, không chứng minh hiện diện vật lý.
- Trình chiếu: chỉ admin, tự truy vấn mỗi 5 giây khi tab hiển thị; không phải push realtime. Chỉ trình chiếu kết quả đang mở khi quy chế cho phép.
- Biên bản: in hoặc lưu PDF bằng trình duyệt; bản đang mở ghi tạm tính. Tỷ lệ theo số phiếu đã nhận; số căn hộ là số hiện tại, không phải danh sách đủ điều kiện đã chốt.
- Chưa có trọng số diện tích, phí dịch vụ, phương tiện, xuất Word hay kiểm thử tích hợp Supabase thật. Kiểm tra trên project thử nghiệm trước khi áp dụng dữ liệu thật.
