# Smart Building V2.2 – Admin

## Cập nhật từ V2.1
1. Sao lưu cấu hình và dữ liệu. Upload đè index.html lên GitHub.
2. Trong config.js đang dùng, giữ nguyên url và key, thêm thuộc tính adminEmail: 'admin@smartbuilding.vn'. File config.js đi kèm chỉ là mẫu, không ghi đè cấu hình thật bằng giá trị mẫu.
3. Nếu chưa có Admin: Supabase > Authentication > Users > Add user. Tạo email trùng adminEmail, đặt mật khẩu riêng mạnh (ít nhất 12 ký tự), xác nhận email. Sau đó chạy create_admin.sql trong SQL Editor (đổi email nếu cần). Nếu đã có Admin, không cần chạy SQL; dùng email hiện tại. Không upload SQL lên Pages.
4. Truy cập website, bấm Đăng nhập Ban quản trị, nhập mật khẩu đã đặt. Sau khi vào, bấm Đổi mật khẩu trên thanh đầu trang hoặc menu Tài khoản.
5. Nhập mật khẩu hiện tại, mật khẩu mới, xác nhận. Sau khi thành công đăng nhập lại.

Cài mới: chạy setup.sql, upgrade_v2.sql, upgrade_v21.sql trước bước tạo Admin. Không chạy lại các script này trên hệ thống đang hoạt động.

Không lưu mật khẩu, service_role key hoặc secret key trong GitHub. adminEmail chỉ là gợi ý đăng nhập; quyền thật do sb_profiles và Supabase xác thực. Chưa kiểm thử Supabase trực tiếp.
