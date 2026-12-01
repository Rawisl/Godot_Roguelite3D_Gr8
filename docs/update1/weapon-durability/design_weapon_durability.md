# Độ bền vũ khí và sửa bằng Mithril

## Tóm tắt
Tài liệu thiết kế cho độ bền vũ khí, theo luồng trận liền mạch (không còn PREP). Mỗi vũ khí rơi từ boss có độ bền tối đa; mỗi quái Commander kết liễu bằng vũ khí đang cầm thì mất 1. Về 0 thì tự về kiếm thường, vũ khí vẫn nằm trong túi nhưng không cầm lại được cho tới khi sửa bằng Mithril. Chưa đưa vào Godot.

## Nội dung chính
- Mỗi cây trong 5 vũ khí có `max_durability`. Kiếm thường không có độ bền, không hao, không cần sửa, nên luôn có đường thắng.
- **Hao theo số quái diệt:** mỗi quái bị Commander kết liễu bằng vũ khí đang cầm thì trừ 1 độ bền. Quái do tower, barricade hay nguồn khác giết thì không trừ.
- Về 0 thì tự chuyển về kiếm thường ngay lúc đó; cây 0 độ bền vẫn thuộc về run nhưng không cầm lại được cho tới khi sửa.
- **Sửa bằng Mithril:** khởi điểm 1 Mithril hồi 10 độ bền (`weapon_repair_per_mithril` = 10, chỉnh được). Mithril dùng chung với việc sửa Fortress, người chơi tự chọn tiêu vào đâu.
- Đổi và sửa vũ khí làm được ngay trong trận.
- **Mithril rơi khi diệt quái:** chỉ một số loại quái có tỉ lệ rơi, tỉ lệ thấp và ngẫu nhiên; boss luôn rơi, và rơi nhiều hơn 1 Mithril.
- Có nguồn thu mới nên giá sửa thành bằng Mithril phải cân bằng lại: không còn 1 Mithril cho mỗi lần sửa.
- Trong Hazard Trial, Mithril rơi theo từng quái diệt.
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
| 6 | **Cùn.** Cây độ bền 0 nằm trong `owned_weapons`, `equip_weapon` từ chối. Hiệu ứng và `range_mult` mất vì không cầm cây đó |
| 7 | **Sửa.** Làm được bất cứ lúc nào trong trận. Mỗi lần sửa tốn 1 Mithril và cộng `weapon_repair_per_mithril` độ bền, kẹp ở `max_durability`. Sửa được cả cây đang cầm. Đầy độ bền thì từ chối, không trừ Mithril. Giao dịch nguyên tử như MTH-05 |
| 8 | **Đổi vũ khí.** Làm được bất cứ lúc nào trong trận (bỏ điều kiện PREP của `equip_weapon`), trừ cây 0 độ bền |
| 9 | **Hazard Trial.** Không hao, không sửa (phòng dùng bản sao chỉ số, HZT-06, HZT-10). Boss trong phòng vẫn không rơi vũ khí (HZT-04) |
| 10 | **Lưu.** Độ bền mất khi hết run như vũ khí (WPN-12). Run bị gián đoạn không khôi phục (RUN-01) |

## Số khởi điểm
- Tỷ giá sửa: 1 Mithril hồi 10 độ bền.
- `max_durability` của từng cây và tỉ lệ, lượng Mithril rơi do người làm cân bằng, đo bằng chơi thử: số quái Commander kết liễu mỗi wave khi cầm vũ khí, lượng Mithril nhận được, Mithril dùng cho Fortress.

## HUD (theo `docs/update1/hud-rework/design_main_hud_in_run.md`)
- Ô đổi vũ khí (hình thoi, phím F) hiện độ bền bằng **hiệu ứng progress chạy theo viền ô**, không hiện số.
- Vũ khí cùn: ô xám đi. Không thêm toast, theo hướng bớt toast của tài liệu HUD.
- Panel vũ khí (564, 261, 816×486) thêm trạng thái độ bền từng cây và nút sửa kèm giá Mithril. Nút xám khi `mithril = 0`.
- Hàng Gold · Mithril không đổi.

## Phần người khác
- Bố cục ô vũ khí và panel vũ khí: chủ tài liệu HUD.
- Số liệu `max_durability`: sheet vũ khí của bảng cân bằng.
- Mithril rơi trên map chính, trong Hazard Trial, và giá Mithril sửa Fortress: người giữ WaveRewardTable và phần Fortress.
- Nguồn đòn kết liễu (Commander hay tower): dùng chung với phần vàng last-hit.

## Xong khi
- Test: cây mới rơi có đủ độ bền; mỗi quái Commander kết liễu bằng cây đang cầm trừ đúng 1; quái do tower giết không trừ; kiếm thường không hao; độ bền 0 thì tự về kiếm thường và `weapon_equipped` phát ra; `equip_weapon` từ chối cây cùn; sửa tốn đúng 1 Mithril, cộng đúng tỷ giá và kẹp ở max; sửa khi đầy bị từ chối không trừ Mithril; đổi và sửa được khi đang trong trận; Hazard Trial không đổi độ bền.
- Test hiện có của vũ khí (WP) và Hazard Trial (HZ) vẫn pass.
- Viền ô vũ khí khớp độ bền trong RunState, ô xám khi cùn.

## Ảnh hưởng SRS
- 3.5.13: thêm các quy tắc độ bền (ID mới), sửa WPN-02 và WPN-03 (đổi vũ khí trong trận, ngoại lệ tự chuyển), WPN-12 (độ bền chỉ trong run).
- 3.9.3: mở rộng MTH-03 và MTH-06 (Mithril sửa cả vũ khí), thêm MTH mới cho sửa vũ khí và nguồn Mithril rơi trong trận (một số quái tỉ lệ thấp, boss luôn rơi nhiều hơn 1); cân bằng lại giá sửa Fortress.
- 2.8: sửa nguyên tắc "Sửa thành phải đổi bằng rủi ro" cho khớp.
- 6.3, 6.6, 6.9: tham số mới, WeaponData, tín hiệu độ bền (nếu thêm).
- 7.1: test mới.

## Cần chốt
- `max_durability` của từng cây.
- Loại quái nào có tỉ lệ rơi Mithril và tỉ lệ rơi; số Mithril boss rơi; lượng Mithril rơi trong Hazard Trial.
- Giá Mithril cho mỗi lần sửa Fortress (MTH-03 hiện là 1 Mithril hồi 20%).
