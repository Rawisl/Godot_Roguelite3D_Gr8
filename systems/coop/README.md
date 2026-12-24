# Co-op 2 người

Hai người chơi chung một trận Trấn Môn Quan (30 wave) trên một server riêng. Server giữ quái, wave, trụ và thành. Mỗi máy giữ tướng, vàng, XP, thẻ và vũ khí của người chơi máy đó.

Trận co-op không ghi gì vào tài khoản.

## Chạy trên một máy

Sau khi lấy code mới, mở dự án bằng editor một lần, hoặc chạy `godot --headless --path . --import`.

Cần Python 3. Thay `godot` bằng đường dẫn tới Godot 4.7. Mở ba cửa sổ dòng lệnh ở thư mục dự án:

```
python tools/coop_rooms/rooms.py --no-accounts --godot godot
godot --path . res://levels/coop/coop_game.tscn -- --service=http://127.0.0.1:8780
godot --path . res://levels/coop/coop_game.tscn -- --service=http://127.0.0.1:8780
```

Cửa sổ thứ nhất bấm **Tạo phòng**, cửa sổ thứ hai bấm **Vào** ở phòng đó hoặc **Nhập mã**. Cả hai vào phòng chờ; chủ phòng bấm **Bắt đầu** thì cùng vào trận. Chủ phòng là người vào trước nhất trong số còn ở phòng. Từ menu chính thì chọn chế độ **Hai người**; khi đó game dùng địa chỉ `coop_service_url` trong `autoload/game_config.gd`.

Trong trận: mỗi người đặt một trụ, rồi cả hai gọi wave để bắt đầu. Từ wave 2, ai gọi cũng được. F1, F2, F3 là "Tới đây", "Cần giúp", "Về thành". Esc mở menu nhưng trận vẫn chạy: ai cũng có **Rời trận**, chỉ chủ phòng có **Bỏ cuộc**, kết thúc trận cho cả hai.

Đưa dịch vụ phòng lên máy chủ: xem `tools/coop_rooms/README.md`.

## Một phòng, không cần dịch vụ phòng

```
godot --headless --path . res://levels/coop/coop_server.tscn
godot --path . res://levels/coop/coop_game.tscn -- --connect=ws://<IP máy server>:8770 --name=A
```

Mọi người vào chung một phòng. Hết người thì phòng tự mở trận mới. Chỉ dùng để thử trong mạng nội bộ hoặc qua Hamachi.

## Phòng

| Chuyện xảy ra | Phòng |
|---|---|
| Trận kết thúc, thua hoặc thắng | Hiện kết quả. Ai thoát thì về menu chính luôn; người cuối cùng thoát thì phòng đóng. Để quá 5 phút thì phòng tự đóng |
| Cả hai bấm thoát giữa trận | Đóng ngay |
| Một người thoát giữa trận | Người còn lại chơi tiếp, giữ độ khó hai người. Chỗ trống có người khác vào được |
| Rớt mạng | Giữ chỗ 60 giây, tự vào lại. Hết hạn mà không còn ai thì đóng |

Phòng công khai hiện trong danh sách. Phòng riêng tư chỉ vào bằng mã. Khách chơi được như người có tài khoản; người đã đăng nhập dùng tên tài khoản, nếu địa chỉ dịch vụ là `https://`.

## Luật

| Mục | Luật |
|---|---|
| Quái | Nhiều gấp 1,4 và trâu gấp 1,15 so với chơi đơn; boss trâu gấp 1,6 (`data/config/game_modes/coop.tres`) |
| Vàng, XP, Mithril, thẻ, vũ khí | Riêng. Mỗi quái chết trả đủ cho cả hai |
| Trụ | Mỗi người đặt một trụ. Thẻ nâng trụ của ai cũng tính |
| Sửa thành khẩn cấp | Chung lượt và hồi chiêu; người bấm trả Mithril |
| Sửa toàn bộ | Một lần mỗi wave cho cả đội |
| Một người gục | Thành mất 2,5% máu |
| Rớt mạng | Giữ chỗ 60 giây, tự vào lại, giữ nguyên vàng và thẻ |
| Độ khó | Trận đã bắt đầu với hai người thì giữ độ khó hai người tới hết. Người thứ hai vào giữa trận thì độ khó tăng lên |
| Thời gian | Luôn x1. Mở menu không dừng trận |

## Tham số

Server của một phòng: `--port`, `--bind`, `--code` (mã phòng khi không có dịch vụ phòng), `--seed`. Để thử: `--wave` (bắt đầu từ wave mấy), `--unit-hp` (nhân máu quái), `--seconds` (tự dừng), `--out` (ghi số đo ra JSON), `--units=N` (sân tập với N quái thay cho trận thật). `--room` là do dịch vụ phòng thêm vào.

Game: `--service=http://...` (dịch vụ phòng khác với `coop_service_url`), hoặc `--connect=ws://...`, `--name`, `--code` để vào thẳng một phòng. Để thử: `--bot` (tự chơi), `--delay` (ms mỗi chiều), `--loss` (phần trăm mất gói), `--cut=N` (đứt mạng một lần sau N giây), `--shots=THƯMỤC` (chụp màn hình), `--out`.

## Code

| File | Việc |
|---|---|
| `coop_mode.gd` | Cờ "đang chơi co-op", phía nào. Các hệ thống chơi đơn chỉ hỏi file này |
| `coop_protocol.gd` | Gói tin. Đổi gói nào thì tăng `VERSION` |
| `coop_transport.gd` | Đường truyền WebSocket. Đổi sang WebRTC thì chỉ sửa file này |
| `coop_clock.gd` | Đồng hồ chung và độ trễ khi vẽ |
| `coop_rooms.gd` | Hỏi dịch vụ phòng: danh sách, tạo, vào |
| `ui/screens/coop_lobby.gd`, `coop_room_row.gd` | Panel tìm phòng |
| `tools/coop_rooms/rooms.py` | Dịch vụ phòng: mỗi phòng một tiến trình Godot, kiểm vé, nối người chơi vào phòng |
| `coop_server.gd` | Phòng: người vào ra, kiểm tra gói tin, quái, ảnh chụp |
| `coop_host_run.gd` | Trận thật trên server: `main.tscn` không có HUD và tướng |
| `coop_hero_proxy.gd` | Bóng của tướng trên server |
| `coop_client.gd` | Máy người chơi: nhận gói tin, vẽ quái, kết nối lại |
| `coop_guest_run.gd` | Trận thật trên máy người chơi, và xét đòn đánh vào tướng |
| `coop_puppet.gd` | Quái bản sao: chỉ hiển thị, gửi mọi tác động về server |
| `coop_relay.gd` | Tín hiệu `EventBus` nào của server được chuyển sang máy người chơi |
| `coop_scenery.gd` | Vật thể và hiệu ứng do quái tạo ra (bom, mưa tên, vũng độc) |
| `coop_ally.gd`, `coop_ally_fx.gd` | Đồng đội: hình, vũ khí, vệt kiếm, kỹ năng |
| `common/skill_actor.gd` | Lúc này kỹ năng đang chạy là của ai |
| `ui/screens/coop_waiting_room.gd`, `coop_player_card.gd` | Phòng chờ |
| `coop_hud.gd`, `coop_bot.gd` | Giao diện trong trận, người chơi giả để test |

Mình có trúng đòn không: máy của người bị đánh quyết định. Đòn có báo vùng trên đất thì chỉ trúng khi đang đứng trong vùng đó trên màn hình của mình.

Kỹ năng của đồng đội được chạy lại trên máy mình với con cáo đồng đội là người tung chiêu (`SkillRunner.show_cast`). Trong lúc đó `SkillActor.current` khác null và quái không nhận tác động nào; sát thương thật do server báo về (`CoopProtocol.hits`). Kỹ năng mới dùng `TimedSkill` thì tự chạy được. Nếu nó nghe tín hiệu của tướng, kiểm `SkillActor.is_shown_only(caster)` trước khi nối.

Thêm quái mới vào map: thêm scene vào `CoopProtocol.UNIT_SCENES`. Quái tạo ra vật thể mới: xem `CoopScenery.PROPS`.

## Chưa có

- Boss ẩn sau wave 30 và phòng Hazard Trial.
- Cú tóm của Rết chỉ lao tới, không giữ người. Rìu ném của Bulwark chưa bay trên máy người chơi, chỉ có vùng báo.
- Hiệu ứng của thẻ bị động bên đồng đội.
- Chỉ có map 1.

## Chưa chặn

Server kiểm tra tầm, nhịp, sát thương, quãng đường di chuyển và số lần sửa thành, nhưng máy của người bị đánh tự quyết mình có trúng đòn không. Người sửa game vẫn có thể bất tử hoặc có thẻ không trả tiền. Vì vậy trận co-op không ghi gì vào tài khoản hay bảng xếp hạng. Tên khách chỉ được bỏ ký tự lạ, chưa lọc từ bậy.

## Test

- `test_coop_protocol_runner`: gói tin, đồng hồ, chọn mục tiêu.
- `test_coop_units_runner`: tác động lên quái, trả thưởng.
- `test_coop_mode_runner`: thời gian, tài khoản, luật, vùng báo đòn.
- `test_heroes_runner`: quái, trụ, thành khi có hai tướng.
- `test_coop_ally_runner`: 32 kỹ năng của đồng đội, sát thương từ nơi khác, phòng chờ và chủ phòng.
- `test_coop_rooms_runner`: khi nào phòng đóng, và dịch vụ phòng thật với hai phòng cùng lúc. Cần Python 3. Khoảng 1 phút.
- `python -m unittest tools/coop_rooms/test_rooms.py`: dịch vụ phòng với phòng giả.
- `test_coop_net_runner`: sân tập, một server và hai bot. Khoảng 1 phút.
- `test_coop_run_runner`: trận thật wave 5 có boss, một bot đứt mạng rồi vào lại. Khoảng 1 phút.
