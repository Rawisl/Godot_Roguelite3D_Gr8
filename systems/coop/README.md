# Co-op 2 người: bản thử mạng

Bản thử để trả lời một câu: đánh và né qua mạng có công bằng không. Có hai tướng, grunt và archer, trên một khoảnh của map 1. Chưa có wave, thẻ, kỹ năng, trụ, thành, phòng chờ. Không ghi gì vào tài khoản.

## Chạy trên một máy

Sau khi lấy code mới, mở dự án bằng editor một lần, hoặc chạy lệnh import dưới đây. Bỏ qua bước này thì cả chơi đơn chạy bằng dòng lệnh cũng báo lỗi `Could not find type "CoopPuppet"`.

```
godot --headless --path . --import
```

Mở ba cửa sổ dòng lệnh ở thư mục dự án. Thay `godot` bằng đường dẫn tới Godot 4.7 của bạn. Trên PowerShell, đường dẫn có dấu cách viết là `& "C:\duong dan\godot_console.exe"`; nên dùng bản `_console.exe` để thấy log của server.

```
godot --headless --path . res://levels/coop/coop_server.tscn -- --units=8
godot --path . res://levels/coop/coop_game.tscn
godot --path . res://levels/coop/coop_game.tscn
```

Ở mỗi cửa sổ game, gõ tên, giữ địa chỉ `ws://127.0.0.1:8770`, bấm **Vào trận**. Ô độ trễ giả tính theo khứ hồi. Esc để rời trận. Muốn đánh một mình cũng được, server chỉ cần một người là bắt đầu.

Trong editor: mở `levels/coop/coop_game.tscn` rồi nhấn F6 thay cho cửa sổ game.

## Chạy qua Hamachi

1. Một máy chạy server như trên. Cho Godot qua tường lửa Windows ở cổng TCP 8770.
2. Người chơi nhập `ws://<IP Hamachi của máy server>:8770`.
3. Mọi máy phải cùng một commit. Xem ping trước khi kết luận game lag: Hamachi có lúc đi vòng qua máy trung gian.

`ws://` không mã hóa, chỉ dùng để thử. Bản web mở bằng HTTPS cần `wss://`, tức là cần proxy có TLS.

## Tham số

Server: `--port`, `--units` (số quái giữ trên sân), `--players` (chờ đủ mấy người), `--unit-hp` (nhân máu quái), `--seconds` (tự dừng), `--out` (ghi số đo ra JSON).

Game: `--connect=ws://...`, `--name`, `--bot` (tự đánh), `--delay` (ms mỗi chiều), `--loss` (phần trăm mất gói mỗi chiều), `--out`.

## Ai quyết định cái gì

| Việc | Ở đâu |
|---|---|
| Tướng: đi, chém, né, máu | Máy của người chơi (`coop_client.gd`), chạy `commander.tscn` nguyên bản |
| Quái: đi, chọn mục tiêu, máu, chết | Server (`coop_server.gd`) |
| Mình có trúng đòn hay tên không | Máy của người bị đánh, theo cái đang thấy trên màn hình |
| Đòn chém có hợp lệ không | Server, tua lại vị trí quái về lúc người chơi thấy |

- `coop_protocol.gd`: gói tin. Đổi gói nào thì tăng `VERSION`.
- `coop_transport.gd`: đường truyền WebSocket. Đổi sang WebRTC thì chỉ sửa file này.
- `coop_clock.gd`: đồng hồ chung và độ trễ khi vẽ.
- `coop_puppet.gd`: quái bản sao trên máy người chơi. `coop_hero_proxy.gd`: bóng của tướng trên server. `coop_ally.gd`: đồng đội.

Trong `entities/enemy/enemy.gd` chỉ thêm vài điểm nối. Chơi đơn không đi vào nhánh nào của chúng.

## Chưa chặn

Server kiểm tra tầm, sát thương và nhịp đánh, nhưng tin vị trí mà máy người chơi báo. Người sửa game vẫn có thể dịch chuyển. Chỉ chơi thử với người quen, và đừng để cổng 8770 mở ra internet lâu. Với trễ khứ hồi trên 200 ms, số đòn bị từ chối không còn đáng tin.

## Test

- `tests/test_coop_protocol_runner.tscn`: gói tin, đồng hồ, chọn mục tiêu. Vài giây.
- `tests/test_coop_net_runner.tscn`: một server và hai bot, trễ 100 ms, mất gói 1%. Khoảng 45 giây.
