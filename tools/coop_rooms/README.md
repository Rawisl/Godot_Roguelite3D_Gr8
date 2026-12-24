# Dịch vụ phòng co-op

`rooms.py` mở phòng, liệt kê phòng công khai và cho người chơi vào. Chỉ cần Python 3.11 trở lên, không cài thêm gì. Mỗi phòng là một tiến trình Godot headless chỉ nghe trong máy; người chơi luôn đi qua dịch vụ này.

```
python3 tools/coop_rooms/rooms.py --godot ~/godot/godot --bind 0.0.0.0 --port 8770 --rooms 2
```

| Tham số | Nghĩa |
|---|---|
| `--godot` | Đường dẫn tới Godot đúng phiên bản dự án |
| `--bind`, `--port` | Mặc định `127.0.0.1:8780` |
| `--rooms` | Số phòng cùng lúc. Mỗi phòng khoảng 450 MB RAM |
| `--no-accounts` | Không hỏi Supabase, ai cũng là khách |
| sau `--` | Tham số thêm cho mọi phòng, ví dụ `-- --wave=5` |

Địa chỉ Supabase và khóa công khai đọc từ `autoload/game_config.gd`. Không cần khóa bí mật nào.

## Trên máy chủ Linux

1. Lấy code về `/home/ubuntu/game`, Godot về `/home/ubuntu/godot/godot`, chạy `--import` một lần.
2. Chép `coop-rooms.service` vào `/etc/systemd/system/`, sửa `--rooms` theo RAM, rồi `sudo systemctl enable --now coop-rooms`.
3. Xem nhật ký: `journalctl -u coop-rooms -f`.
4. Đặt `coop_service_url` trong `autoload/game_config.gd` thành địa chỉ máy chủ.

Đổi `VERSION` trong `coop_protocol.gd` thì máy chủ và mọi người chơi phải cùng cập nhật. Cập nhật xong thì `sudo systemctl restart coop-rooms`; các trận đang chơi sẽ mất.

## TLS

Không có TLS thì phiên đăng nhập không được gửi đi, nên ai cũng là khách. Bản web trên trang HTTPS bắt buộc phải có TLS.

1. Trỏ một tên miền về máy chủ, mở cổng 80 và 443.
2. Cài Caddy, chép `Caddyfile` vào `/etc/caddy/`, thay tên miền. Caddy tự xin và gia hạn chứng chỉ.
3. Trong `coop-rooms.service` đổi thành `--bind 127.0.0.1 --port 8780`, rồi đóng cổng 8770 lại.
4. Đặt `coop_service_url` thành `https://<tên miền>`.
