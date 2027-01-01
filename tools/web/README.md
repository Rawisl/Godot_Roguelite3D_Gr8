# Đóng gói bản web lên itch.io

## Làm một lần trên máy mới

- Godot **4.7.2** kèm export template Web (Editor > Manage Export Templates). Template này dùng khi không tải được template của dự án.
- [Git for Windows](https://git-scm.com/download/win) (cần Git Bash) và Python 3.

Không cần build engine, không cần chép thêm asset nào: mọi thứ game dùng đều nằm trong repo.

## Export

1. Đóng editor Godot.
2. Bấm đúp `tools/web/pack_itch.cmd` (macOS/Linux: `tools/web/pack_itch.sh <đường dẫn godot>`).
3. Khi được hỏi số shader dựng cùng lúc, bấm Enter để dùng số mặc định.
4. Chờ 15–25 phút. Kết quả là `../web_itch/web_itch.zip`.

Lần đầu script tự tải template web của dự án (khoảng 10 MB) vào `.godot/web_template/`.

Đọc dòng gần cuối để biết bản vừa build dùng engine nào:

| Dòng in ra | Nghĩa là |
|---|---|
| `engine: patched template` | Đúng: template của dự án cộng các tối ưu trong `tools/web`. |
| `engine: Godot's own template` | Không lấy được template (mất mạng, chưa có Release, sai phiên bản Godot). Game vẫn chạy, chỉ thiếu phần tối ưu của engine. Lý do nằm ở các dòng bắt đầu bằng `web template:`. |

Export xong, `git status` có thể báo `project.godot` và vài file `.res` đã đổi: Godot tự lưu lại chúng khi import. Đừng commit, chạy `git restore <file>`.

## Up lên itch

- Kind of project: **HTML**, up `web_itch.zip` và tick *This file will be played in the browser*.
- Tick **SharedArrayBuffer support**.
- itch.io chỉ nhận tối đa 500 MB sau khi giải nén. Script in ra dung lượng và dừng nếu vượt.

## Chọn template khác

Đặt biến môi trường `WEB_TEMPLATE` trước khi chạy:

- `stock`: dùng template gốc của Godot, để so sánh hoặc khi nghi template gây lỗi.
- đường dẫn một file `.zip`: dùng template vừa tự build (xem [engine/README.md](engine/README.md)).

## Asset mua ngoài

Game không còn dùng hai gói đã mua (`golem/` và `rime_monsters/`, đều bị git bỏ qua). Giấy phép cấm chia sẻ file gốc, nên không đưa chúng vào git, Release hay Drive công khai. Mọi preset export đã loại hai thư mục này, nên máy có hay không có chúng đều cho ra bản build giống nhau.

Nếu sau này game cần một asset không được phép đưa vào repo công khai: trao riêng cho từng thành viên được phép dùng theo giấy phép, và thêm bước kiểm tra vào script để export dừng lại khi thiếu file.

## Khi export lỗi

- `cannot apply '...'; check the engine version`: phiên bản Godot khác 4.7.2, hoặc template được build từ bản khác.
- Script bị tắt giữa chừng: chạy lại. `export_presets.cfg` và các file `.import` được trả về như cũ ở lần chạy sau. Nếu vẫn còn thay đổi lạ, kiểm tra bằng `git status` trước khi commit.
