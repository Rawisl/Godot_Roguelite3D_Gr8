# Sửa thành: ba điều kiện

## Tóm tắt
Tài liệu thiết kế cho việc sửa thành (Fortress) theo luồng trận liền mạch (PREP không còn bắt buộc và không khóa việc gì). Emergency repair (phím R) và sửa bằng Mithril ở panel Fortress gộp thành một hành động duy nhất, làm được ngay trong trận khi đủ ba điều kiện: còn lượt sửa, có Mithril, Hero ở gần thành. Chưa đưa vào Godot.

## Nội dung chính
- **Một hành động, hai chỗ bấm:** nút tròn sửa khẩn cấp (phím R) trên HUD và nút Sửa thành trong panel Fortress. Hai nút gọi cùng một hàm, cùng điều kiện, cùng kết quả.
- **Ba điều kiện, thiếu một là không sửa được:**
  1. **Còn lượt sửa** (lượt emergency repair): còn ít nhất 1 lượt và lượt không đang hồi chiêu.
  2. **Có Mithril:** đủ Mithril cho một lần sửa.
  3. **Ở gần thành:** Hero ở chế độ Commander thì luôn tính là gần thành; Hero ở Frontline thì phải đứng trong vùng gần thành.
- Mỗi lần sửa tốn 1 lượt, tốn Mithril, bắt đầu hồi chiêu và hồi một phần máu thành.
- **Vùng gần thành** là vùng `ReturnZone` của game, bán kính giữ 5 m. Đây cũng là nơi đổi chế độ Tiền tuyến / Chỉ huy, cùng một vùng cho cả hai việc. Command Post nằm ngoài vùng này (cách tâm vùng 7 m ở corridor, 7,5 m ở arena), nên chế độ Commander được tính là gần thành riêng, không dựa vào vùng.
- **Luật đổi chế độ không đổi:** ngoài vùng gần thành vẫn đổi được như hiện tại (kênh 3 s); vùng chỉ được dùng chung cho sửa thành.
- Hai luật cũ không còn: sửa thành không bị khóa ở PREP và không cần đang ở chế độ Commander. Emergency repair không còn miễn phí.
- Số lượt giữ như hiện tại: khởi điểm 3, tối đa 3, hạ boss ngoài map thì được cộng 1 lượt, không lưu giữa các run. Boss trong phòng Hazard (wave boss) không cộng lượt. Mithril dùng chung với sửa vũ khí (xem `docs/update1/weapon-durability/design_weapon_durability.md`).

## Vì sao cần
- PREP không còn chắc chắn có giữa các wave nên điều kiện "chỉ sửa được ở PREP" của sửa bằng Mithril không còn chỗ đứng; luật mới thay bằng điều kiện về lượt, Mithril và vị trí.
- Trước đây sửa thành có hai đường với hai luật khác nhau: Emergency repair miễn phí nhưng chỉ ở chế độ Commander, sửa bằng Mithril tốn Mithril nhưng chỉ ở PREP. Gộp lại thì người chơi chỉ cần nhớ một luật.

## Hiện tại (đã kiểm trong code)
- `entities/commander/emergency_repair.gd`: phím R, miễn phí, chỉ khi `is_commander_mode`; khởi điểm `emg_repair_charges_start` lượt, tối đa `emg_repair_charges_max`; hồi chiêu `emergency_repair_cooldown` (60 s game time, chạy xuyên wave); hồi `get_heal_pct()` (20% cộng thưởng từ meta shop). Thứ tự từ chối: pause, boss intro, không phải Commander, hết lượt, đang hồi chiêu, thành không dùng được, thành đầy máu. Diệt boss thì khi `wave_cleared` được cộng lại 1 lượt (`grant_charge`).
- `ui/panels/fortress_panel.gd`: nút `RepairMithril` gọi `repair_fortress_mithril` của `build_service`; mỗi Mithril hồi `mithril_repair_pct` (20%) máu tối đa (`data/config/fortress_stats.tres`); khóa khi không phải PREP (`panel.fortress.prep_only`), khi thành đầy (`full`), khi hết Mithril (`need_mithril`).
- `ui/hud/parts/emergency_repair.gd`: khóa nút theo chế độ (`hud.emg.commander_only`), pause, hết lượt, hồi chiêu, thành đầy.
- `entities/commander/mode_switch.gd`: `_in_return_zone()` đo khoảng cách Hero tới marker `ReturnZone` (bán kính lấy từ CylinderShape3D của marker, mặc định 5 m). Trong vùng, recall mất 0,6 s (`recall_time_in_zone`), ngoài vùng 3 s (`recall_time_outside`); hiện đổi chế độ được ở mọi nơi.

## Quy tắc
| # | Quy tắc |
| --- | --- |
| 1 | **Một hàm dùng chung.** Nút R và nút trong panel Fortress cùng gọi một hàm sửa thành; người làm chọn chỗ đặt (gợi ý `build_service`, nơi đã có giao dịch Mithril nguyên tử). Hàm trả lý do từ chối để HUD hiện đúng |
| 2 | **Điều kiện 1.** `charges > 0` và hồi chiêu bằng 0. Hồi chiêu đo bằng game time như hiện tại, chạy xuyên wave, không giảm được bằng meta hay vật phẩm |
| 3 | **Điều kiện 2.** Mithril trong RunState đủ giá một lần sửa (khởi điểm 1) |
| 4 | **Điều kiện 3.** Đạt khi Hero đang ở chế độ Commander, hoặc đang ở Frontline và vị trí lúc bấm nằm trong vùng gần thành. `mode_switch.gd` mở một hàm công khai trả lời "Hero đang gần thành" (gồm cả hai trường hợp) để Emergency repair, HUD và panel Fortress dùng chung, không dò vùng riêng |
| 5 | **Một lần sửa.** Trừ 1 lượt, trừ Mithril, hồi máu thành và bắt đầu hồi chiêu trong cùng một lượt xử lý. Lượng hồi giữ cách tính của Emergency repair (`get_heal_pct()`), thay cho tỉ lệ `mithril_repair_pct` của sửa bằng Mithril |
| 6 | **Từ chối không tốn gì.** Thiếu điều kiện nào thì từ chối, không trừ lượt, không trừ Mithril, không bắt đầu hồi chiêu. Thiếu nhiều điều kiện cùng lúc thì trả đủ các lý do thiếu |
| 7 | **Từ chối khác.** Đang pause (kể cả lúc các panel chỉ đọc), thành đã vỡ, thành đầy máu. Cũng không tốn gì |
| 8 | **Bỏ luật cũ.** Bỏ khóa PREP của sửa thành (`is_prep()` ở `build_service.gd` và `fortress.gd`) và bỏ điều kiện `is_commander_mode` của Emergency repair |
| 9 | **Cộng lượt.** Hạ boss ngoài map thì +1 lượt, kẹp ở tối đa, như hiện tại. Điểm móc đổi sang lúc boss chết: `wave_cleared` giờ chỉ phát khi clear tuần tự (cả quân wave cũ đã chết), có thể muộn hơn lúc boss chết. Boss trong phòng Hazard không cộng lượt |
| 10 | **Hazard Trial.** Hero ở trong phòng Hazard thì không ở gần thành nên không sửa được, không cần luật riêng; cần kiểm vị trí phòng Hazard nằm ngoài vùng gần thành |
| 11 | **Vùng gần thành.** Là marker `ReturnZone`, bán kính giữ 5 m (CylinderShape3D của marker, corridor và arena đều 5 m). Đổi chế độ dùng cùng vùng này (đổi nhanh 0,6 s khi đứng trong vùng) |
| 12 | **Đổi chế độ.** Luật đổi chế độ giữ nguyên: ngoài vùng gần thành vẫn đổi được bằng kênh 3 s (`recall_time_outside`). Plan này chỉ dùng chung vùng, không giới hạn nơi đổi chế độ |

## Hiển thị
Bố cục và vị trí nút ở `docs/update1/hud-rework/design_main_hud_in_run.md`, mục Sửa thành: ba điều kiện; mockup tab "Giao tranh" và "Panel bên phải" có thanh nút "Vị trí" và "Mithril" để thử từng điều kiện.
- **Nút tròn sửa khẩn cấp:** đủ ba điều kiện thì sáng rõ, thiếu thì mờ. Rê chuột hiện bảng nhỏ gồm tên "Sửa thành (R)", **chỉ các dòng của điều kiện còn thiếu** (dấu ✗ đỏ kèm chữ) và dòng giá; điều kiện đã đạt thì không viết dòng nào.
- **Ba dòng chữ:** "Không đủ lượt sửa", "Không đủ mithril (<số Mithril đang có>)", "Hãy di chuyển đến gần thành trì để sửa chữa". Lượt đang hồi chiêu cũng dùng dòng "Không đủ lượt sửa" (số giây hồi nằm trên nút). Ở chế độ Commander dòng "gần thành" không bao giờ hiện.
- **Bấm khi còn thiếu:** nút rung, bảng nhỏ hiện thêm 2,2 s. **Bấm thành công:** thành hồi máu, một chấm lượt chuyển từ đặc sang rỗng, hồi chiêu chạy trên nút, số đỏ nổi "-1 Mithril" bay lên rồi mờ.
- **Panel Fortress:** thanh máu thành, Mithril, số lượt (hoặc "đang hồi"), các dòng điều kiện còn thiếu cùng quy tắc trên, và nút Sửa thành (icon Mithril, giá, phần trăm hồi). Thiếu điều kiện thì nút xám; thành đầy máu thì nút xám kèm dòng cam "Thành đang đầy máu".
- Chữ mới qua `tr()` với khóa mới trong `data/locale/strings.csv`; các khóa `hud.emg.commander_only` và `panel.fortress.prep_only` không còn dùng.

## Số khởi điểm
- Lượt: 3 (tối đa 3). Hồi chiêu: 60 s. Giá: 1 Mithril. Hồi: 20% máu tối đa (cộng thưởng meta shop). Bán kính vùng gần thành: 5 m. Các số này đã chốt (02/12); người làm vẫn có thể tinh chỉnh bằng chơi thử.
- Mockup dùng hồi chiêu 6 s cho dễ thử.

## Phần người khác
- Bố cục nút và panel: chủ tài liệu HUD.
- File trong `entities/commander/` (`emergency_repair.gd`, `mode_switch.gd`) và `ui/hud/parts/emergency_repair.*`: chủ file theo CONTRIBUTING mục 2; ghi rõ trong PR để tag.
- Mithril rơi và nguồn Mithril: người giữ WaveRewardTable (xem `weapon-durability`).

## File game bị ảnh hưởng
`entities/commander/emergency_repair.gd` (bỏ điều kiện Commander, thêm kiểm Mithril và vị trí, trừ Mithril khi dùng), `entities/commander/mode_switch.gd` (mở hàm kiểm vùng gần thành), `ui/hud/parts/emergency_repair.gd` và `.tscn` (bỏ khóa theo chế độ, thêm điều kiện Mithril và vị trí, bảng dòng thiếu), `ui/panels/fortress_panel.gd` và `.tscn` (bỏ khóa PREP, thêm dòng điều kiện, nút gọi hàm chung), `entities/fortress/fortress.gd` và `systems/build/build_service.gd` (gộp hai đường sửa, bỏ khóa PREP), `data/config/fortress_stats.tres` và `autoload/game_config.gd` (giá Mithril, hồi chiêu), `data/locale/strings.csv`.

## Xong khi
- Test: đủ ba điều kiện thì sửa thành công, lượt giảm 1, Mithril giảm đúng giá, máu thành tăng đúng lượng hồi, hồi chiêu bắt đầu.
- Thiếu từng điều kiện riêng (hết lượt, đang hồi chiêu, không Mithril, ở ngoài vùng) thì từ chối đúng lý do và không trừ gì; thiếu nhiều điều kiện thì trả đủ các lý do.
- Chế độ Commander sửa được dù Command Post nằm ngoài vùng 5 m; Tiền tuyến sửa được khi đứng trong vùng và bị từ chối khi ở ngoài; không còn khóa PREP hay khóa chế độ Commander.
- Pause, thành vỡ, thành đầy máu đều từ chối và không trừ gì.
- Nút R và nút trong panel Fortress cho cùng kết quả và cùng trạng thái hiển thị.
- Hạ boss ngoài map cộng 1 lượt ngay lúc boss chết, kẹp ở tối đa; hạ boss trong phòng Hazard không cộng.
- Test hiện có của Emergency repair, Fortress và panel Fortress (`test_emergency_repair_runner`, `test_fortress_runner`, `test_fortress_panel`) cập nhật theo luật mới và pass.

## Ảnh hưởng tới tài liệu yêu cầu
- Mục Emergency repair: bỏ "miễn phí" và "chỉ ở Commander", thêm điều kiện Mithril và vị trí; sửa danh sách điều kiện dùng.
- Mục Mithril: sửa "chỉ sửa Fortress ở PREP" thành sửa thành trong trận; mỗi lần sửa tốn lượt; giá và lượng hồi cân bằng lại.
- Mục chế độ điều khiển và bảng việc cho phép theo pha: bỏ hạn chế sửa thành theo PREP và theo chế độ.
- Mục HUD báo lý do từ chối: đổi theo ba dòng chữ mới.
- Mục tham số: thêm giá Mithril một lần sửa thành; hồi chiêu sửa thành.
- Gợi ý "sửa Fortress bằng Mithril ở PREP kế" khi thành dưới 30%: đổi, vì sửa thành không còn gắn với PREP.
- Test mới ở mục kiểm thử.

## Cần chốt
Không còn mục nào.
