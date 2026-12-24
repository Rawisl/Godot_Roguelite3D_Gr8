# Co-op 2 người

Hai người chơi chung một trận Trấn Môn Quan (30 wave) trên một server riêng. Server giữ quái, wave, trụ và thành. Mỗi máy giữ tướng, vàng, XP, thẻ và vũ khí của người chơi máy đó.

Trận co-op không ghi gì vào tài khoản.

## Chạy trên một máy

Sau khi lấy code mới, mở dự án bằng editor một lần, hoặc chạy `godot --headless --path . --import`.

Thay `godot` bằng đường dẫn tới Godot 4.7. Mở ba cửa sổ dòng lệnh ở thư mục dự án:

```
godot --headless --path . res://levels/coop/coop_server.tscn
godot --path . res://levels/coop/coop_game.tscn
godot --path . res://levels/coop/coop_game.tscn
```

Ở mỗi cửa sổ game: gõ tên, đổi địa chỉ thành `ws://127.0.0.1:8770`, bấm **Vào phòng**. Địa chỉ điền sẵn là server chơi thử của nhóm (`DEFAULT_URL` trong `coop_hud.gd`); server đó tắt rồi bật lại thì IP đổi, phải sửa theo. Cũng vào được từ menu chính, chọn chế độ **Hai người**.

Trong trận: mỗi người đặt một trụ, rồi cả hai gọi wave để bắt đầu. Từ wave 2, ai gọi cũng được. F1, F2, F3 là "Tới đây", "Cần giúp", "Về thành". Esc để rời trận.

Trận xong, server mở trận mới sau 20 giây.

## Chạy qua Hamachi

1. Một máy chạy server như trên. Cho Godot qua tường lửa Windows ở cổng TCP 8770.
2. Người chơi nhập `ws://<IP Hamachi của máy server>:8770`.
3. Mọi máy phải cùng một commit.

`ws://` không mã hóa, chỉ dùng để thử. Bản web mở bằng HTTPS cần `wss://`, tức là cần proxy có TLS.

## Luật

| Mục | Luật |
|---|---|
| Quái | Nhiều gấp 1,4 và trâu gấp 1,15 so với chơi đơn; boss trâu gấp 1,6 (`data/config/game_modes/coop.tres`) |
| Vàng, XP, Mithril, thẻ, vũ khí | Riêng. Mỗi quái chết trả đủ cho cả hai |
| Trụ | Mỗi người đặt một trụ. Thẻ nâng trụ của ai cũng tính |
| Sửa thành khẩn cấp | Chung lượt và hồi chiêu; người bấm trả Mithril |
| Sửa toàn bộ | Một lần mỗi wave cho cả đội |
| Một người gục | Thành mất 2,5% máu |
| Rớt mạng | Giữ chỗ 60 giây, tự vào lại, giữ nguyên vàng và thẻ. Trong lúc đó độ khó về mức một người |
| Thời gian | Luôn x1. Mở menu không dừng trận |

## Tham số

Server: `--port`, `--code` (mã phòng), `--seed`. Để thử: `--wave` (bắt đầu từ wave mấy), `--unit-hp` (nhân máu quái), `--seconds` (tự dừng), `--out` (ghi số đo ra JSON), `--units=N` (sân tập với N quái thay cho trận thật).

Game: `--connect=ws://...`, `--name`, `--code`. Để thử: `--bot` (tự chơi), `--delay` (ms mỗi chiều), `--loss` (phần trăm mất gói), `--cut=N` (đứt mạng một lần sau N giây), `--shots=THƯMỤC` (chụp màn hình), `--out`.

## Code

| File | Việc |
|---|---|
| `coop_mode.gd` | Cờ "đang chơi co-op", phía nào. Các hệ thống chơi đơn chỉ hỏi file này |
| `coop_protocol.gd` | Gói tin. Đổi gói nào thì tăng `VERSION` |
| `coop_transport.gd` | Đường truyền WebSocket. Đổi sang WebRTC thì chỉ sửa file này |
| `coop_clock.gd` | Đồng hồ chung và độ trễ khi vẽ |
| `coop_server.gd` | Phòng: người vào ra, kiểm tra gói tin, quái, ảnh chụp |
| `coop_host_run.gd` | Trận thật trên server: `main.tscn` không có HUD và tướng |
| `coop_hero_proxy.gd` | Bóng của tướng trên server |
| `coop_client.gd` | Máy người chơi: nhận gói tin, vẽ quái, kết nối lại |
| `coop_guest_run.gd` | Trận thật trên máy người chơi, và xét đòn đánh vào tướng |
| `coop_puppet.gd` | Quái bản sao: chỉ hiển thị, gửi mọi tác động về server |
| `coop_relay.gd` | Tín hiệu `EventBus` nào của server được chuyển sang máy người chơi |
| `coop_scenery.gd` | Vật thể và hiệu ứng do quái tạo ra (bom, mưa tên, vũng độc) |
| `coop_ally.gd`, `coop_hud.gd`, `coop_bot.gd` | Đồng đội, giao diện, người chơi giả để test |

Mình có trúng đòn không: máy của người bị đánh quyết định. Đòn có báo vùng trên đất thì chỉ trúng khi đang đứng trong vùng đó trên màn hình của mình.

Thêm quái mới vào map: thêm scene vào `CoopProtocol.UNIT_SCENES`. Quái tạo ra vật thể mới: xem `CoopScenery.PROPS`.

## Chưa có

- Boss ẩn sau wave 30 và phòng Hazard Trial.
- Cú tóm của Rết chỉ lao tới, không giữ người. Rìu ném của Bulwark chưa bay trên máy người chơi, chỉ có vùng báo.
- Kỹ năng của đồng đội chỉ hiện tên chiêu trên đầu họ, chưa có hiệu ứng.
- Chỉ có map 1.

## Chưa chặn

Server kiểm tra tầm, sát thương và nhịp đánh ở mức vô lý, nhưng tin vị trí và máu tướng mà máy người chơi báo. Chỉ chơi với người quen, và đừng để cổng 8770 mở ra Internet.

## Test

- `test_coop_protocol_runner`: gói tin, đồng hồ, chọn mục tiêu.
- `test_coop_units_runner`: tác động lên quái, trả thưởng.
- `test_coop_mode_runner`: thời gian, tài khoản, luật, vùng báo đòn.
- `test_heroes_runner`: quái, trụ, thành khi có hai tướng.
- `test_coop_net_runner`: sân tập, một server và hai bot. Khoảng 1 phút.
- `test_coop_run_runner`: trận thật wave 5 có boss, một bot đứt mạng rồi vào lại. Khoảng 1 phút.
