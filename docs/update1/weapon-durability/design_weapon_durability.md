# Độ bền vũ khí và sửa bằng Mithril

## Tóm tắt
Tài liệu thiết kế cho độ bền vũ khí, theo luồng trận liền mạch (PREP không còn bắt buộc và không khóa việc gì). Mỗi vũ khí rơi từ boss có độ bền tối đa (khởi điểm 40); mỗi quái Commander kết liễu bằng vũ khí đang cầm thì mất 1. Về 0 thì tự về kiếm thường, vũ khí vẫn nằm trong túi nhưng không cầm lại được cho tới khi sửa bằng Mithril. Chưa đưa vào Godot.

## Nội dung chính
- Mỗi cây trong 5 vũ khí có `max_durability`, khởi điểm 40 cho mọi cây (chốt 03/12). Kiếm thường không có độ bền, không hao, không cần sửa, nên luôn có đường thắng.
- **Hao theo số quái diệt:** mỗi quái bị Commander kết liễu bằng vũ khí đang cầm thì trừ 1 độ bền. Quái do tower, barricade hay nguồn khác giết thì không trừ.
- Về 0 thì tự chuyển về kiếm thường ngay lúc đó; cây 0 độ bền vẫn thuộc về run nhưng không cầm lại được cho tới khi sửa.
- **Sửa bằng Mithril:** khởi điểm 1 Mithril hồi 10 độ bền (`weapon_repair_per_mithril` = 10, chỉnh được). Mithril dùng chung với việc sửa Fortress, người chơi tự chọn tiêu vào đâu.
- Đổi và sửa vũ khí làm được ngay trong trận.
- **Mithril rơi khi diệt quái** (chốt 03/12): boss ngoài map luôn rơi 5 Mithril. Quân thường rơi 1 Mithril theo tỉ lệ đặt trong `GameConfig`: Grunt và Archer 1%, các loại còn lại 2%; quân hộ tống của wave boss tính như quân thường. Rơi bất kể ai kết liễu; quân tự nổ, bị cull hay bị dọn không rơi.
- Sửa thành tốn 1 Mithril mỗi lần; lượt sửa, hồi chiêu và việc phải đứng gần thành là giới hạn chính (xem `docs/update1/fortress-repair/design_fortress_repair.md`).
- Trong Hazard Trial, tỉ lệ rơi của quân thường nhân với hệ số thưởng của wave (x2 đến x5). Ở wave boss, boss trong phòng không rơi Mithril và không rơi vũ khí.
- Theo bảng wave hiện tại (548 quân ở wave 1 tới 30), quân thường cho trung bình khoảng 8 Mithril mỗi run và 6 boss cho 30, chưa tính Hazard.
- Không có tiền sửa bằng gold, không có vật liệu hay chế tạo (vẫn nằm trong mục Won't của SRS).

## Vì sao cần
- Mithril hiện chỉ sửa Fortress (MTH-03, mỗi viên hồi 20% máu). Khi Fortress đầy, MTH-04 từ chối sửa nên Mithril không có tác dụng.
- Độ bền cho Mithril một chỗ tiêu không phụ thuộc Fortress đang hao hay không. Vũ khí là phần thưởng của boss nên người chơi có động lực giữ chúng.
- Hao theo số quái diệt gắn độ bền với việc Commander tự tay kết liễu (cũng là cách nhận đủ vàng), nên dùng vũ khí mạnh nhiều thì mòn nhanh, có lý do tiêu Mithril.

## Hiện tại (đã kiểm trong code)
- `RunState` có `owned_weapons`, `equipped_weapon`; `equip_weapon` chỉ chạy ở PREP (`systems/run/run_state.gd`). Không có trường độ bền.
- `WeaponData.params` là Dictionary nên thêm tham số vũ khí không cần đổi schema (`common/weapon_data.gd`). Số liệu vũ khí sinh từ sheet vũ khí của `balance.xlsx` qua `tools/balance/generate.py`.
- Vũ khí rơi ở `systems/wave/wave_manager.gd` (quanh dòng 1064) theo `GameConfig.weapon_drop_waves` (5, 10, 15, 20, 25).
- EventBus đã có `wave_started(wave_index)`, `wave_cleared(wave_index)`, `weapon_equipped`, `weapon_gained`, `mithril_changed`.
- Mithril nằm trong RunState, mất khi hết run, không ghi save (MTH-01, WPN-12).

## Quy tắc
| # | Quy tắc |
| --- | --- |
| 1 | **Dữ liệu.** `max_durability` là tham số trong `params` của WeaponData (sheet vũ khí). `weapon_repair_per_mithril` nằm trong GameConfig. RunState giữ `weapon_durability: Dictionary[StringName, int]`, chỉ trong run, không ghi save |
| 2 | **Khởi tạo.** Cây mới rơi (WPN-11) có đủ `max_durability`. Kiếm thường bỏ qua mọi quy tắc độ bền |
| 3 | **Hao.** Mỗi quái chết mà đòn kết liễu đến từ Commander khi đang cầm cây khác kiếm thường thì cây đó trừ 1. Đòn kết liễu từ tower, barricade hay nguồn khác không trừ |
| 4 | **Điểm móc.** Dùng sự kiện quái chết có nguồn đòn cuối (cùng chỗ tính vàng last-hit), không dùng `wave_started`, SUMMARY hay PREP |
| 5 | **Tự chuyển.** Độ bền về 0 thì tự chuyển về kiếm thường ngay, là hành động của hệ thống. Phát `weapon_equipped` với kiếm thường để Commander, HUD và VFX cập nhật |
| 6 | **Hư hỏng.** Cây độ bền 0 nằm trong `owned_weapons`, `equip_weapon` từ chối. Hiệu ứng và `range_mult` mất vì không cầm cây đó |
| 7 | **Sửa.** Làm được bất cứ lúc nào trong trận. Mỗi lần sửa tốn 1 Mithril và cộng `weapon_repair_per_mithril` độ bền, kẹp ở `max_durability`. Sửa được cả cây đang cầm. Đầy độ bền thì từ chối, không trừ Mithril. Giao dịch nguyên tử như MTH-05 |
| 8 | **Đổi vũ khí.** Làm được bất cứ lúc nào trong trận (bỏ điều kiện PREP của `equip_weapon`), trừ cây 0 độ bền. Có **hồi chiêu 30 s** sau mỗi lần đổi (khởi điểm, nằm trong GameConfig, tính bằng `TimeManager`); đang hồi thì `equip_weapon` từ chối. Tự chuyển về kiếm thường khi hư hỏng (quy tắc 5) và nhận vũ khí mới từ boss không tính là đổi, không kích hoạt hồi chiêu; vũ khí mới nhận từ boss được tự cầm ngay (chốt 02/12) |
| 9 | **Hazard Trial.** Không hao, không sửa (phòng dùng bản sao chỉ số, HZT-06, HZT-10). Boss trong phòng ở wave boss không rơi vũ khí (HZT-04) và không rơi Mithril |
| 10 | **Lưu.** Độ bền mất khi hết run như vũ khí (WPN-12). Run bị gián đoạn không khôi phục (RUN-01) |

## Số khởi điểm
- `max_durability`: 40 cho mọi cây.
- Tỷ giá sửa: 1 Mithril hồi 10 độ bền.
- Hồi chiêu đổi vũ khí: 30 s.
- Mithril rơi: boss ngoài map 5, boss trong phòng 0; Grunt, Archer 1%; loại khác 2%; Hazard nhân tỉ lệ với hệ số của wave.
- Các số trên tinh chỉnh bằng chơi thử: số quái Commander kết liễu mỗi wave khi cầm vũ khí, lượng Mithril nhận được, Mithril dùng cho Fortress.

## HUD (theo `docs/update1/hud-rework/design_main_hud_in_run.md`)
- Ô đổi vũ khí (hình thoi, phím F) hiện độ bền bằng **hiệu ứng progress chạy theo viền ô**, không hiện số.
- Bấm F chuyển sang vũ khí kế tiếp (bỏ qua cây hư hỏng); giữ F mở vòng chọn vũ khí chia theo số vũ khí đang có, mỗi ô có thanh progress độ bền theo mép ngoài. Vòng và hồi chiêu 30 s mô tả ở `docs/update1/hud-rework/design_main_hud_in_run.md`, mục Ô đổi vũ khí.
- Tên và icon vũ khí theo game: Kiếm thường, Xích Tiêu Kiếm (`burn`), Hàn Sương Kiếm (`frost`), Lôi Kiếm (`chain_lightning`), Nộ Kiếm (`rampage`), Truy Phong Kiếm (`swift`); icon trong `art/icons/weapons/`.
- Vũ khí hư hỏng: ô mờ đi, có icon ổ khóa trong vòng chọn; ô đổi vũ khí xám đi. Không thêm toast, theo hướng bớt toast của tài liệu HUD.
- Nhận vũ khí từ boss: thẻ vũ khí tan thành đốm sáng neon bay vào ô đổi vũ khí, vũ khí mới được cầm ngay và icon trên ô trượt sang vũ khí đó (xem tài liệu HUD, mục Thanh máu boss và thẻ thưởng).
- Panel vũ khí (vẫn 816×486 ở 564, 261) hiện độ bền bằng số ngay dưới icon từng cây (không có thanh progress) và thêm nút sửa (chỉ có icon búa và đe, +10 độ bền, tốn 1 Mithril; bấm thì hiện số đỏ nổi "-1 Mithril"). Nút xám khi `mithril = 0`, khi độ bền đã đầy và khi đang ở Hazard Trial (quy tắc 9); cây hư hỏng hiện tag "Hư hỏng", mờ, có ổ khóa. Mockup và bố cục chi tiết: `docs/update1/hud-rework/design_main_hud_in_run.md`, mục Panel vũ khí.
- Trang bị từ panel cũng chịu hồi chiêu 30 s của quy tắc 8.
- Hàng Gold · Mithril không đổi.

## Phần người khác
- Bố cục ô vũ khí và panel vũ khí: chủ tài liệu HUD.
- Số liệu `max_durability`: sheet vũ khí của bảng cân bằng.
- Mithril rơi trên map chính, trong Hazard Trial, và giá Mithril sửa Fortress: người giữ WaveRewardTable và phần Fortress.
- Nguồn đòn kết liễu (Commander hay tower): dùng chung với phần vàng last-hit.

## Xong khi
- Test: cây mới rơi có đủ độ bền; mỗi quái Commander kết liễu bằng cây đang cầm trừ đúng 1; quái do tower giết không trừ; kiếm thường không hao; độ bền 0 thì tự về kiếm thường và `weapon_equipped` phát ra; `equip_weapon` từ chối cây hư hỏng và từ chối khi đang hồi chiêu 30 s (hết hồi thì đổi được, tự chuyển về kiếm thường khi hư hỏng không kích hoạt hồi chiêu; nhận vũ khí mới từ boss thì cầm ngay, không kích hoạt hồi chiêu); sửa tốn đúng 1 Mithril, cộng đúng tỷ giá và kẹp ở max; sửa khi đầy bị từ chối không trừ Mithril; đổi và sửa được khi đang trong trận; Hazard Trial không đổi độ bền.
- Test hiện có của vũ khí (WP) và Hazard Trial (HZ) vẫn pass.
- Viền ô vũ khí khớp độ bền trong RunState, ô xám khi hư hỏng.

## Ảnh hưởng SRS
- 3.5.13: thêm các quy tắc độ bền (ID mới), sửa WPN-02 và WPN-03 (đổi vũ khí trong trận, ngoại lệ tự chuyển), WPN-12 (độ bền chỉ trong run).
- 3.9.3: mở rộng MTH-03 và MTH-06 (Mithril sửa cả vũ khí), thêm MTH mới cho sửa vũ khí và nguồn Mithril rơi trong trận (một số quái tỉ lệ thấp, boss luôn rơi nhiều hơn 1); cân bằng lại giá sửa Fortress; sửa Fortress thành hành động ba điều kiện (xem `docs/update1/fortress-repair/design_fortress_repair.md`).
- 2.8: sửa nguyên tắc "Sửa thành phải đổi bằng rủi ro" cho khớp.
- 6.3, 6.6, 6.9: tham số mới, WeaponData, tín hiệu độ bền (nếu thêm).
- 7.1: test mới.

## Cần chốt
Không còn mục nào.
