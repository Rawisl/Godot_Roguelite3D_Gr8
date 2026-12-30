# Bản Switch của Unyielding Twilight: ghi chú để làm tiếp

Viết ngày 30/12/2026, dành cho người hoặc AI (Codex, Claude) tiếp tục việc này. Bản hướng dẫn chơi và cập nhật cho người dùng nằm ở `D:\gr8_switch_xuat\HUONG_DAN.txt`.

## Tình trạng

- Game chạy được trên Switch V1 đã mod (CFW emuMMC, homebrew), từ main `a5fe83ca`. Gói mới nhất làm ngày 27/12 lúc 20:57, đã chép vào thẻ.
- **Chưa có log nào của gói đó trên máy Switch.** Mọi con số FPS bên dưới là của các gói trước nó.
- Mục tiêu người dùng muốn là 45 fps. Mốc đã đề xuất là 30 fps ổn định khi đánh nhau. Trước các cắt giảm mới nhất, đánh nhau ở map 1 chỉ khoảng 9 đến 13 fps.
- Lỗi văng khi driver ghép shader **chưa sửa**, mới chỉ có thêm log để tìm.

## Việc cần làm tiếp

1. Người dùng chơi map 1 đến khi bài đo tốc độ chạy xong, chơi thêm vài wave, cắm thẻ rồi chạy `CAP_NHAT_SWITCH.bat`. Log về `D:\gr8_switch_xuat\log_tu_may\<ngày_giờ>\`.
2. Đọc FPS từng phút: `python -X utf8 D:/gr8_switch_tools/doc_fps.py <thư mục>/godot*.log`. Đọc các dòng `BENCH` để biết phần nào nặng nhất rồi mới cắt tiếp.
3. Nếu có báo cáo văng mới (`<số>_0100429011144000.log`), xem mục "Lỗi văng".
4. Còn để dành: hạ 3D từ 66% xuống 50% (hình mờ hơn), giới hạn số quái (đổi độ khó), giảm nặng riêng cho map hang và map quỷ (chưa làm gì), tăng xung bằng sys-clk (người dùng tự cài).
5. Nhánh đã đẩy lên GitHub ngày 30/12/2026. Công cụ chỉ commit ở máy, nên sau mỗi lần dựng gói mới phải tự đẩy nếu muốn GitHub có bản mới. Hỏi người dùng trước khi đẩy.

## Các thư mục

| Chỗ | Là gì |
|---|---|
| `D:\gr8_switch` | Worktree của nhánh `build/switch-homebrew` |
| `D:\gr8_switch\switch` | Toàn bộ code riêng cho Switch, chạy trong game |
| `D:\gr8_switch\tools\switch` | Công cụ dựng gói, bài chạy thử, file này |
| `D:\gr8_switch_xuat` | File `.bat`, gói đã xong (`switch/`), log dựng, log lấy từ máy |
| `D:\gr8_switch_tools` | Script thử và đo dùng tạm, file `.nro` gốc, mã nguồn bản port. Không nằm trong git |

Thư mục `D:\Godot_Roguelite3D_Gr8` là dự án chính và có việc dở của người dùng. Đừng làm việc Switch ở đó.

## Cách dựng gói

`CAP_NHAT_SWITCH.bat` gọi `tools/switch/dua_vao_switch.py`. Nó làm lần lượt:

1. `git fetch origin main`.
2. Dựng lại cây mã: main nguyên bản + `switch/` + `tools/switch/` + danh sách `PATCHES` (sửa bằng regex) + vài khóa trong `project.godot` + mẫu xuất "Switch pack".
3. Nhập tài nguyên, vẽ lại mặt đất map 1 nếu `levels/arena_blockout` đổi, xuất file `.pck`.
4. Chạy thử 3 map trên PC bằng `thu_goi.gd`, mỗi map một cửa sổ và một chỗ lưu riêng.
5. Commit vào nhánh ở máy (không đẩy), lấy log từ thẻ, chép gói vào thẻ và so lại từng byte.

Tùy chọn: `--khong-hoi`, `--lam-lai` (dựng lại dù không có gì mới), `--khong-chep` (không đụng thẻ). Không có `--khong-chep` thì thẻ thật đang cắm sẽ bị ghi.

**Luật quan trọng nhất:** chỉ sửa trong `switch/`, `tools/switch/` hoặc `PATCHES`. Sửa file khác của nhánh này sẽ mất ở lần chạy sau (công cụ cất phần đó ra một file `.patch`). Ưu tiên đặt mọi thứ từ `switch/` lúc game chạy; `PATCHES` chỉ dùng khi không còn cách nào khác.

File `.nro` là Godot 4.7.2 dựng sẵn từ bản port `bavvtm/godot-platform-switch` v0.4.6-dev. Main lên Godot khác 4.7 thì công cụ dừng, vì cần `.nro` mới.

Commit và PR không ghi tên AI.

## Code trong `switch/`

Tất cả chỉ chạy khi có feature `switch`. `switch_setup.gd` là autoload đầu tiên và nạp các file còn lại.

| File | Việc |
|---|---|
| `switch_setup.gd` | Bật chế độ cảm ứng, gán nút Joy-Con, tắt nạp trước (hơn 1 GB hình), không vẽ 3D sau truyện tranh, tắt bóng đèn ở menu, giữ ánh sáng thẻ bị động dính vào kiếm |
| `switch_light_map.gd` | Map 1: mặt đất vẽ sẵn, tắt đèn nhỏ, ẩn núi, rừng, nhà, cỏ khi camera nhìn từ trên. Camera khác (boss ra mắt, vỡ giáp, thắng, thua) thì hiện lại hết |
| `switch_cuts.gd` | Va chạm 30 nhịp mỗi giây và tối đa 2 bước mỗi khung, nửa số hạt, bỏ dân trong thành trừ chủ tiệm, quái thay phiên tính từ 10 con |
| `switch_hud.gd` | Vẽ giao diện trận đấu vào ảnh riêng, 2 khung hình một lần. Thanh máu quái và tháp vẫn vẽ mỗi khung |
| `switch_log.gd` | Dòng `SWITCH` mỗi 2 giây, dòng `SHADER` ghi nhóm shader sắp dựng. Hai lần liền dở dang lúc dựng shader thì lần sau bỏ qua phần dựng trước |
| `switch_bench.gd` | Bài đo tốc độ, dòng `BENCH` |

Lưu ý khi sửa:

- Bài đo chỉ chạy khi có file `data/do_toc_do` trên thẻ. Công cụ đặt file này mỗi lần chép gói mới. Ở map 1, khi có 12 quái trở lên, trận đứng yên hơn một phút rồi chạy tiếp.
- `CanvasLayer.custom_viewport` không nhận `null`. Muốn trả giao diện về thì gán `get_tree().root`.
- Khi chọn hồi sinh hoặc mở bảng vũ khí, `switch_hud.gd` phải quay về cách vẽ thường, vì các màn đó đọc hình phía sau.
- Cầm tay máy chạy 1280×720, 3D ở 66% là khoảng 845×475. Cắm TV thì 1920×1080.

## Số đo trên máy Switch

Đánh nhau ở map 1, FPS mức giữa của từng phút:

| Gói | FPS |
|---|---|
| 25/12, trận 6 phút | 13 đến 23 |
| 27/12 tối, trước các cắt giảm trong `switch_cuts.gd` và `switch_hud.gd`, trận 23 phút | phần lớn 9 đến 13 |
| 27/12 lúc 20:57 | chưa có |

Hai trận đầu không so thẳng được: độ dài và số quái khác nhau, và trận 27/12 bỏ qua phần dựng shader trước nên có lúc đứng hình vài giây.

Bài đo ngày 25/12 ở map 1 (gói cũ, một khung 40 ms): lớp 2D 19 ms, trong đó bảng chọn thẻ khi mở 11 ms; cảnh 3D 17,6 ms; code 9,7 ms. Các số chồng lên nhau và khá nhiễu. Trong trận đông quái, phần vật lý thường 10 đến 40 ms mỗi khung.

Máy tính quá mạnh nên không dùng để đoán FPS trên Switch được. PC chỉ dùng để kiểm tra lỗi và đếm lệnh vẽ.

## Lỗi văng

| Lúc | Ở đâu | Chết trong |
|---|---|---|
| 25/12 18:57 | Truyện tranh map 1 | Driver, lúc gửi dữ liệu đỉnh để vẽ (`+0x3b46af4`) |
| 25/12 20:11 | Khoảng wave 10, map 1 | Driver, lúc ghép shader (`+0x347fa8c`) |
| 27/12 20:37 | Map quỷ, phút thứ 4 | Driver, lúc ghép shader (`+0x347e650`) |

- Hai lần sau có cùng chuỗi gọi hàm, nằm trong `glLinkProgram` của Mesa. Chưa biết shader nào, cũng chưa biết là do thiếu bộ nhớ hay lỗi trình dịch.
- Lần chơi map 1 sau đó qua được wave 10, nhưng đó không phải là đã sửa.
- Dòng `SHADER` cuối cùng trước khi log dừng cho biết nhóm đang dựng. Nó không ghi shader dựng ngay trong trận, nên nếu văng giữa trận thì vẫn cần ghi thêm.
- Dò địa chỉ: chạy `python -I dia_chi.py <địa chỉ hex>...` trong `D:\gr8_switch_tools`. Nó in các chuỗi chữ gần địa chỉ đó trong file `.nro`.

## Thử trên PC

- Chạy gói: `bash D:/gr8_switch_tools/goi.sh <số> <chế độ> <giới hạn fps>`, với chế độ `new`, `old` (nhịp 60), `hud`, `lose`, `bench`. Bài `bench` đủ dài thì dùng `goi_dai.sh`.
- `film.gd` chụp cảnh boss ra mắt, `thu_cay.py <ref>` thử gắn phần Switch vào một bản main khác mà không dựng gói.
- Luôn dùng chỗ lưu riêng (`APPDATA` khác), nếu không sẽ đụng vào file lưu thật của người dùng.
- Kết quả đã có ở mức 12 fps: trận chạy được 79% tốc độ thật, so với 60% khi dùng nhịp 60. Ở fps cao, số quái bị hạ của hai nhịp bằng nhau (22).
