# Co-op 2-5 người

Tối đa 5 người chơi chung một trận chiến dịch 30 wave trên một server riêng. Chủ phòng chọn một trong bốn màn lúc tạo phòng. Server giữ quái, wave, trụ và thành. Mỗi máy giữ tướng, vàng, XP, thẻ và vũ khí của người chơi máy đó.

Trận co-op không ghi gì vào tài khoản.

## Chạy trên một máy

Sau khi lấy code mới, mở dự án bằng editor một lần, hoặc chạy `godot --headless --path . --import`.

Cần Python 3. Thay `godot` bằng đường dẫn tới Godot 4.7. Mở ba cửa sổ dòng lệnh ở thư mục dự án:

```
python tools/coop_rooms/rooms.py --no-accounts --godot godot
godot --path . res://levels/coop/coop_game.tscn -- --service=http://127.0.0.1:8780
godot --path . res://levels/coop/coop_game.tscn -- --service=http://127.0.0.1:8780
```

Cửa sổ thứ nhất bấm **Tạo phòng**, chọn màn, bấm **Tạo phòng** lần nữa; cửa sổ thứ hai bấm **Vào** ở phòng đó hoặc **Nhập mã**. Cả hai vào phòng chờ ngay, trong lúc máy chủ của phòng còn khởi động. Phòng chờ là quán rượu của menu chính: mỗi người một con cáo theo màu của mình, trên đầu có tên, ping và tiến độ tải màn chơi; chủ phòng đứng giữa. Quán chỉ được vẽ trên máy người chơi, server không biết đến nó. Tất cả và máy chủ tải xong thì chủ phòng mới bấm được **Bắt đầu**. Khi đó mỗi máy tự diễn cảnh cả nhóm rời quán, dài 10 giây, bấm phím bất kỳ để bỏ qua; trận được dựng sau màn trắng ở cuối. Ai vào khi trận đang chạy thì tải xong là vào luôn. Chủ phòng là người vào trước nhất trong số còn ở phòng. Từ menu chính thì bấm **Chơi nhiều người**; khi đó game dùng địa chỉ `coop_service_url` trong `autoload/game_config.gd`.

Trong trận: ai cũng xây được từ lượt trụ chung. Bấm nút gọi wave là bỏ phiếu, nút hiện số phiếu trên tổng số người; đủ phiếu thì wave ra. Từ wave 2, wave vẫn tự ra khi hết giờ. F1, F2, F3 là "Tới đây", "Cần giúp", "Về thành". Esc mở menu nhưng trận vẫn chạy: ai cũng có **Rời trận**, chỉ chủ phòng có **Bỏ cuộc**, kết thúc trận cho cả đội.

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
| Trận kết thúc, thua hoặc thắng | Mỗi máy chiếu phim kết thúc rồi hiện bảng tổng kết như chơi đơn, và rời phòng lúc đó. Người cuối rời thì phòng đóng |
| Mọi người bấm thoát giữa trận | Đóng ngay |
| Một người thoát giữa trận | Về thẳng menu chính. Những người còn lại chơi tiếp, giữ nguyên độ khó. Chỗ trống có người khác vào được |
| Rớt mạng | Giữ chỗ 60 giây, tự vào lại. Hết hạn mà không còn ai thì đóng |

Phòng công khai hiện trong danh sách. Phòng riêng tư chỉ vào bằng mã. Khách chơi được như người có tài khoản; người đã đăng nhập dùng tên tài khoản, nếu địa chỉ dịch vụ là `https://`.

## Luật

| Mục | Luật |
|---|---|
| Quái | Luật của màn, nhân thêm theo số người: máu, số lượng, sát thương, máu boss (`data/config/coop_scaling.tres`) |
| Vàng, XP, Mithril, thẻ kỹ năng, vũ khí, rương | Riêng. Mỗi quái và mỗi boss trả đủ cho từng người |
| Trụ | Lượt xây là của cả đội, ai xây cũng được |
| Thẻ trụ | Chung một pool. Số lá mỗi loại bằng số cấp còn nâng được; lá đang nằm trên bàn của ai thì người khác không rút được. Thẻ không còn gì để nâng vẫn mua được: mất vàng và không có tác dụng |
| Gọi wave | Cả đội cùng bỏ phiếu. Ai im lặng quá 15 giây thì không tính |
| Battle Cry | Quái theo người hô trước, tới khi hết giờ hoặc người đó gục, vào thành hay rời trận |
| Vết thương, thiêu đốt | Của người mạnh hơn được giữ |
| Sửa thành khẩn cấp | Chung lượt và hồi chiêu; người bấm trả Mithril |
| Sửa toàn bộ | Một lần mỗi wave cho cả đội. Có người mua rồi thì cửa hàng của những người khác khóa mục này |
| Một người gục | Thành mất một phần giá của chơi đơn, chia theo số người |
| Rớt mạng | Giữ chỗ 60 giây, tự vào lại, giữ nguyên vàng và thẻ. Trong lúc đó không mua được thẻ trụ và không sửa được thành |
| Độ khó | Có thêm người vào giữa trận thì tăng lên. Có người rời thì không giảm |
| Thời gian | Luôn x1. Mở menu không dừng trận. Riêng lúc boss ra sân thì cả phòng dừng vài giây để cùng xem |

## Máy bắn đá và đèn hồn

- **Máy bắn đá (Hỏa Ngục):** mỗi máy một người dùng, ai bấm trước thì được. Đi xa, gục hoặc rời trận thì nhả máy, đá còn lại ở nguyên trong máy. Đá bắn bằng tay (lúc rồng bay) trúng hay trượt do máy của người bắn quyết định.
- **Viêm Long:** đánh người đứng gần nhất, đổi mục tiêu giữa hai chiêu. Đá của mọi người cộng chung bốn viên.
- **Đèn hồn (Điểm Tối):** mỗi người mang linh hồn riêng, đèn là của chung. Ai đứng cạnh đèn cũng kích nổ được. Linh hồn góp vào trụ đổ cũng tính chung.

Server giữ tất cả, gửi trạng thái cùng gói trạng thái trận (`CoopField.pack`); máy người chơi chỉ hiển thị và gửi yêu cầu (`Ask.THROWER`, `Ask.LAMP`). Quái có trạng thái riêng ngoài dáng và máu (rồng, xe chở quân) khai báo `pack()` và `follow()`.

## Tham số

Server của một phòng: `--port`, `--bind`, `--code` (mã phòng khi không có dịch vụ phòng), `--seed`, `--map` (`campaign`, `cave`, `inferno`, `dark_point`). Để thử: `--wave` (bắt đầu từ wave mấy), `--unit-hp` (nhân máu quái), `--seconds` (tự dừng), `--out` (ghi số đo ra JSON), `--units=N` (sân tập với N quái thay cho trận thật). `--room` là do dịch vụ phòng thêm vào.

Game: `--service=http://...` (dịch vụ phòng khác với `coop_service_url`), hoặc `--connect=ws://...`, `--name`, `--code` để vào thẳng một phòng. Để thử: `--bot` (tự chơi), `--party=N` (bot là chủ phòng bắt đầu khi đủ N người, mặc định 2), `--delay` (ms mỗi chiều), `--loss` (phần trăm mất gói), `--cut=N` (đứt mạng một lần sau N giây), `--shots=THƯMỤC` (chụp màn hình), `--out`.

## Code

| File | Việc |
|---|---|
| `coop_mode.gd` | Cờ "đang chơi co-op", phía nào. Các hệ thống chơi đơn chỉ hỏi file này |
| `coop_protocol.gd` | Gói tin. Đổi gói nào thì tăng `VERSION` |
| `coop_transport.gd` | Đường truyền WebSocket. Đổi sang WebRTC thì chỉ sửa file này |
| `coop_clock.gd` | Đồng hồ chung và độ trễ khi vẽ |
| `coop_maps.gd` | Danh sách màn, file của từng màn, dựng trận |
| `coop_loader.gd` | Tải màn ở nền và đếm tiến độ, dùng cho cả server lẫn người chơi |
| `common/coop_scaling.gd` | Quái mạnh lên theo số người |
| `coop_rooms.gd` | Hỏi dịch vụ phòng: danh sách, tạo, vào |
| `ui/screens/coop_lobby.gd`, `coop_room_row.gd` | Panel tìm phòng |
| `tools/coop_rooms/rooms.py` | Dịch vụ phòng: mỗi phòng một tiến trình Godot, kiểm vé, nối người chơi vào phòng |
| `coop_server.gd` | Phòng: người vào ra, kiểm tra gói tin, quái, ảnh chụp |
| `coop_host_run.gd` | Trận thật trên server: `main.tscn` không có HUD và tướng |
| `coop_hero_proxy.gd` | Bóng của tướng trên server |
| `coop_client.gd` | Máy người chơi: nhận gói tin, vẽ quái, kết nối lại |
| `coop_guest_run.gd` | Trận thật trên máy người chơi, và xét đòn đánh vào tướng |
| `coop_puppet.gd` | Quái bản sao: chỉ hiển thị, gửi mọi tác động về server |
| `coop_field.gd` | Thứ trên map cho người chơi dùng: máy bắn đá, đèn hồn, trụ đổ |
| `coop_relay.gd` | Tín hiệu `EventBus` nào của server được chuyển sang máy người chơi |
| `coop_scenery.gd` | Vật thể và hiệu ứng do quái tạo ra (bom, mưa tên, vũng độc) |
| `coop_things.gd` | Vật tự chạy sau khi quái thả ra (mảnh băng, vết nứt, thiên thạch, phép của Necromancer, vòng của boss): máy người chơi dựng bản sao |
| `coop_ally.gd`, `coop_ally_fx.gd` | Đồng đội: hình, vũ khí, vệt kiếm, kỹ năng |
| `common/skill_actor.gd` | Lúc này kỹ năng đang chạy là của ai |
| `ui/screens/coop_waiting_room.gd`, `coop_player_card.gd` | Phòng chờ: trang tạo phòng, thẻ tên trên đầu mỗi người |
| `levels/coop/tavern/coop_tavern.gd` | Quán rượu của phòng chờ: chỗ ngồi, dáng từng con cáo |
| `levels/coop/tavern/tavern_exit.gd`, `tavern_body.gd` | Cảnh rời quán theo một đồng hồ chung, và phần đặt xương bằng tay |
| `coop_hud.gd`, `coop_bot.gd` | Giao diện trong trận, người chơi giả để test |

Mình có trúng đòn không: máy của người bị đánh quyết định. Đòn có báo vùng trên đất thì chỉ trúng khi đang đứng trong vùng đó trên màn hình của mình. Gói tin không nói đòn thuộc vùng nào, nên chỉ vùng mà mình vừa bước ra trong 0,6 giây trước đó mới gạt được đòn. Sát thương theo giây luôn trúng.

Kỹ năng của đồng đội được chạy lại trên máy mình với con cáo đồng đội là người tung chiêu (`SkillRunner.show_cast`). Trong lúc đó `SkillActor.current` khác null và quái không nhận tác động nào; sát thương thật do server báo về (`CoopProtocol.hits`). Kỹ năng mới dùng `TimedSkill` thì tự chạy được. Nếu nó nghe tín hiệu của tướng, kiểm `SkillActor.is_shown_only(caster)` trước khi nối.

Thêm quái mới vào map: thêm scene vào `CoopProtocol.UNIT_SCENES`. Cảnh vật và hiệu ứng mới của quái, server phải nói thì máy người chơi mới thấy:

- Hàm `static` vẽ một hiệu ứng ngắn: dòng đầu gọi `CoopMode.echo(&"<tên>", &"<hàm>", [<đủ tham số>])`, thêm file vào `CoopScenery.ECHOED`. Hiệu ứng do hiệu ứng khác gọi thì không gửi lần hai. Hiệu ứng kéo dài mãi (giây là `INF`) không gửi được.
- Vật tự dựng từ các biến của nó trong `_ready`: thêm file vào `CoopThings.BY_FIELDS`.
- Vật dựng bằng một hàm (`setup`, `open`, `fall`): dòng đầu hàm đó gọi `CoopMode.repeat(self, &"<hàm>", [<đủ tham số>])`, thêm file vào `CoopThings.BY_CALLS`.
- Vật đổi hình liên tục theo tính toán của server (xích, mỏ neo của Rồng Xích): khai báo `pack()` và `follow()`, thêm file vào `CoopThings.BY_STATE`.
- Động tác mà boss Điểm Tối ra lệnh thẳng cho model, xích hay giọng của nó: dòng đầu hàm nhận lệnh gọi `CoopMode.act_out(self, &"<hàm>", [<đủ tham số>])`, thêm tên hàm vào `CoopScenery.LIMB_CALLS`.
- Thứ boss hang băng dựng quanh mình (dấu, tảng rơi, khiên): tạo bằng `CaveBoss.set_up()`.

Vật chém được (đống xương, đầu đóng băng, cầu tuyết, lưới nhện): máy người chơi gửi hướng vung kiếm (`Ask.SWING`), server xét có trúng không rồi báo mọi máy cùng cắt bản sao. Vật mới cần có `take_swing()` và `cut()`.

Boss xoay, nghiêng, nhảy hay lặn bằng nút `Model` thì server tự gửi (`CoopServer._tell_bodies`), xích `chain_fx.gd` cũng vậy. Thứ khác boss cầm hay ném: khai báo `pack()`, `follow()` và `roll_along()`, như `BulwarkShow`. Boss tạo clip trong lúc đánh thì khai báo `make_all_clips()`, vì clip gửi đi bằng số thứ tự.

Chiêu của boss Hỏa Ngục (`boss_stage.gd` và các file dùng nó) thì khác: server chỉ gửi tên chiêu, máy người chơi tự diễn lại chiêu đó với `is_copy` bật. Bản diễn lại không gây sát thương, không báo vùng, không dời ai. Chỗ nào chiêu rẽ nhánh theo kết quả (tóm trúng hay hụt, tia chạm ở đâu) thì hỏi `_came_to("<tên>", <giá trị>)`; chỗ nào cần số ngẫu nhiên ảnh hưởng vị trí thì dùng `_dice`.

Boss giữ người (Rết, Thiết Quyền): gọi `grab()`, `release_grab()` trên tướng như chơi đơn. Server giữ vị trí của người bị giữ, máy của họ đi theo và gửi mỗi lần bấm chém (`Ask.STRUGGLE`). Máy của họ không xác nhận bị giữ trong khoảng một giây thì coi như đã thoát.

Bản sao không làm ai bị thương: `BattleSide.foes` và `DemonStrike` trả về rỗng trên máy người chơi.

## Chưa có

- Boss ẩn sau wave 30 và phòng Hazard Trial.
- Hiệu ứng của thẻ bị động bên đồng đội.
- Ma Kiếm không đổi phe được quái của server. Quân nó gọi lên chỉ người cầm kiếm thấy, và quái không đánh lại chúng.
- Cảnh vỡ giáp, cảnh rút kiếm và chậm hình khi boss gục: trận co-op không dừng nên bỏ qua. Kiếm vào tay ngay.
- Đồng đội bị hất lên chỉ thấy quái bay cao một mức cố định.
- Lượt mặc cả ở Bàn Thờ Sống.

## Chưa chặn

Server kiểm tra tầm, nhịp, sát thương, quãng đường di chuyển và số lần sửa thành, nhưng máy của người bị đánh tự quyết mình có trúng đòn không. Người sửa game vẫn có thể bất tử hoặc có thẻ không trả tiền. Vì vậy trận co-op không ghi gì vào tài khoản hay bảng xếp hạng. Tên khách chỉ được bỏ ký tự lạ, chưa lọc từ bậy.

## Test

- `test_coop_protocol_runner`: gói tin, đồng hồ, chọn mục tiêu.
- `test_coop_units_runner`: tác động lên quái, trả thưởng.
- `test_coop_boss_runner`: đòn của boss Hỏa Ngục, Điểm Tối, hang băng và cú tóm của Rết hiện trên máy người chơi, bản diễn lại không hại ai. Khoảng 45 giây.
- `test_coop_party_runner`: trụ và thẻ trụ dùng chung, phiếu gọi wave, hai người cùng tác động một quái, thưởng boss, bảng tổng kết.
- `test_coop_field_runner`: hiệu ứng và vật tự chạy được gửi và hiện lại, máy bắn đá, rồng, xe chở quân, đèn hồn, trụ dựng lại, và mọi quái của Hỏa Ngục trên máy người chơi. Chạy với `--fixed-fps 60`, khoảng 30 giây.
- `test_coop_maps_runner`: màn 2 và 3, mỗi màn một server và hai bot. Khoảng 1 phút.
- `test_coop_mode_runner`: thời gian, tài khoản, luật, vùng báo đòn.
- `test_heroes_runner`: quái, trụ, thành khi có hai tướng.
- `test_coop_tavern_runner`: chỗ ngồi theo chủ phòng, cảnh rời quán với đủ kiểu nhóm, bỏ qua, mất mạng giữa chừng. Chạy với `--fixed-fps 60`, khoảng 20 giây.
- `test_coop_ally_runner`: 32 kỹ năng của đồng đội, sát thương từ nơi khác, phòng chờ và chủ phòng.
- `test_coop_rooms_runner`: khi nào phòng đóng, và dịch vụ phòng thật với hai phòng cùng lúc. Cần Python 3. Khoảng 1 phút.
- `python -m unittest tools/coop_rooms/test_rooms.py`: dịch vụ phòng với phòng giả.
- `test_coop_net_runner`: sân tập, một server và hai bot. Khoảng 1 phút.
- `test_coop_run_runner`: trận thật wave 5 có boss, một bot đứt mạng rồi vào lại. Khoảng 1 phút.
