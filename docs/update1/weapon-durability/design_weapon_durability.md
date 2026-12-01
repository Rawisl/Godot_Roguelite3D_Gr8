# Độ bền vũ khí và sửa bằng Mithril (bản đề xuất)

## Tóm tắt
Tài liệu thiết kế cho độ bền vũ khí. Mỗi vũ khí rơi từ boss có N độ bền, mỗi wave bắt đầu mà đang cầm thì mất 1. Về 0 thì vẫn nằm trong túi nhưng không cầm được, sửa bằng Mithril. Mục đích chính là cho Mithril một chỗ tiêu luôn có ích để kéo người chơi vào Hazard Trial. Chưa chốt số, chưa đưa vào Godot.

## Nội dung chính
- Mỗi cây trong 5 vũ khí có `max_durability` (khởi điểm N = 4). Kiếm thường không có độ bền, không hao, không cần sửa, nên luôn có đường thắng.
- Đầu mỗi wave, nếu đang cầm một cây còn độ bền thì trừ 1. Cây hết độ bền (0) thì tự chuyển về kiếm thường trước khi wave sinh quân.
- Cây về 0 vẫn thuộc về run, không cầm được cho đến khi sửa. 1 Mithril sửa 1 độ bền (`weapon_repair_per_mithril` = 1, chỉnh được).
- Không có tiền sửa bằng gold, không có vật liệu hay chế tạo (vẫn nằm trong mục Won't của SRS).

## Vì sao cần
- Mithril hiện chỉ sửa Fortress (MTH-03, mỗi viên hồi 20% máu). Khi Fortress đầy, MTH-04 từ chối sửa nên Mithril không có tác dụng và người chơi không có lý do vào Hazard Trial.
- Hazard Trial thưởng 1 Mithril mỗi wave (bảng `mithril_reward`, toàn số 1 cho 30 wave) và mỗi đòn trong phòng bị kẹp 10% máu (HZT-05), nên trận kéo dài. Chết trong phòng chỉ mất phần Mithril của lượt đó. Đây là giả thuyết về lý do Trial kém hấp dẫn, chưa đo.
- Độ bền cho Mithril một chỗ tiêu không phụ thuộc Fortress đang hao hay không. Vũ khí là phần thưởng của boss nên người chơi có động lực giữ chúng.

## Hiện tại (đã kiểm trong code)
- `RunState` có `owned_weapons`, `equipped_weapon`; `equip_weapon` chỉ chạy ở PREP (`systems/run/run_state.gd`). Không có trường độ bền.
- `WeaponData.params` là Dictionary nên thêm tham số vũ khí không cần đổi schema (`common/weapon_data.gd`). Số liệu vũ khí sinh từ sheet vũ khí của `balance.xlsx` qua `tools/balance/generate.py`.
- Vũ khí rơi ở `systems/wave/wave_manager.gd` (quanh dòng 1064) theo `GameConfig.weapon_drop_waves` (5, 10, 15, 20, 25). Chưa kiểm hàm này chỉ chạy ở SUMMARY hay có đường khác.
- EventBus đã có `wave_started(wave_index)`, `wave_cleared(wave_index)`, `weapon_equipped`, `weapon_gained`, `mithril_changed`.
- Mithril nằm trong RunState, mất khi hết run, không ghi save (MTH-01, WPN-12).

## Quy tắc đề xuất
| # | Quy tắc |
| --- | --- |
| 1 | **Dữ liệu.** `max_durability` là tham số trong `params` của WeaponData (sheet vũ khí). `weapon_repair_per_mithril` nằm trong GameConfig. RunState giữ `weapon_durability: Dictionary[StringName, int]`, chỉ trong run, không ghi save |
| 2 | **Khởi tạo.** Cây mới rơi (WPN-11) có đủ `max_durability`. Kiếm thường bỏ qua mọi quy tắc độ bền |
| 3 | **Hao.** Khi `wave_started` phát: nếu đang cầm cây khác kiếm thường, độ bền = 0 thì tự chuyển về kiếm thường (không hao); độ bền > 0 thì trừ 1. Nghĩa là N độ bền cho đúng N wave có hiệu ứng |
| 4 | **Điểm móc.** Dùng `wave_started`, không dùng SUMMARY hay PREP, vì có thể không wave nào cũng có hai trạng thái đó (xem mục Phụ thuộc lịch PREP) |
| 5 | **Tự chuyển.** Là hành động của hệ thống, không đòi PREP (ngoại lệ có tên của WPN-03). Phát `weapon_equipped` với kiếm thường để Commander, HUD và VFX cập nhật |
| 6 | **Cùn.** Cây độ bền 0 nằm trong `owned_weapons`, `equip_weapon` từ chối, ô vũ khí hiện trạng thái cùn. Hiệu ứng và `range_mult` mất vì không cầm cây đó |
| 7 | **Sửa.** Trong cửa sổ đầu tư (hiện là PREP), mỗi lần bấm tốn 1 Mithril và cộng `weapon_repair_per_mithril` độ bền, kẹp ở `max_durability`. Sửa được cả cây đang cầm. Đầy độ bền thì từ chối, không trừ Mithril. Giao dịch nguyên tử như MTH-05 |
| 8 | **Hazard Trial.** Không hao, không sửa (phòng dùng bản sao chỉ số, HZT-06, HZT-10). Boss trong phòng vẫn không rơi vũ khí (HZT-04) |
| 9 | **Boss wave.** Hao như wave thường. Vũ khí rơi sau boss không đổi |
| 10 | **Lưu.** Độ bền mất khi hết run như vũ khí (WPN-12). Run bị gián đoạn không khôi phục (RUN-01) |

## Số khởi điểm
Tính tay, giả sử Trial thắng mọi wave, mỗi cây dùng nối tiếp vừa khít và chỉ tính từ wave 6 (cây đầu rơi sau boss wave 5) đến wave 30 (25 wave có thể cầm vũ khí):

| N | Wave có hiệu ứng miễn phí | Mithril cần để cầm vũ khí mọi wave (tỷ giá 1:1) |
| --- | --- | --- |
| 3 | 15 | 10 |
| 4 | 20 | 5 |
| 5 | 25 | 0 |

- Đề xuất **N = 4**, tỷ giá 1:1. N = 5 thì không cần Mithril trước wave 30, mất mục đích.
- Sau wave 30, giữ vũ khí mọi wave tốn 1 Mithril/wave, bằng đúng thu nhập tối đa, nên endless phải chọn giữa vũ khí và Fortress.
- Bảng chỉ là phép tính. Cần đo thực tế: số wave người chơi thật dùng vũ khí, tỉ lệ thắng Trial, Mithril dùng cho Fortress. Chưa kiểm wave bot (`tests/wave_bot.tscn`) có chạy được Hazard Trial hay không.

## Phụ thuộc lịch PREP và SUMMARY
Phản hồi gần đây muốn game theo kiểu Kingdom Rush: không wave nào cũng có PREP và không wave nào cũng có SUMMARY. Hai điểm ảnh hưởng tới tài liệu này:
- **Đơn vị hao và đơn vị thu nhập phải khớp.** Độ bền hao mỗi wave, nhưng Mithril chỉ kiếm trong Trial, mà Trial chỉ vào được ở PREP (HZT-01, một lần mỗi PREP). Nếu cứ vài wave mới có một PREP thì thu nhập thưa hơn hao mòn và bảng số ở trên không còn đúng. Hai hướng:
  - Cộng dồn: Trial trả tổng `mithril_reward` của các wave đã bỏ qua kể từ lần PREP trước (bảng đã theo từng wave nên gần như chỉ là dữ liệu). Mình nghiêng về hướng này.
  - Hao theo chặng: chỉ hao 1 lần cho mỗi khoảng giữa hai cửa sổ đầu tư.
- **Cửa sổ đầu tư.** Sửa vũ khí, đổi vũ khí, xây, sửa Fortress và vào Trial nên cùng dùng một khái niệm "cửa sổ đầu tư", để khi nhóm chốt lịch PREP thì mọi thứ đi theo, không phải sửa từng quy tắc.

## HUD (theo `docs/update1/hud-rework/design_main_hud_in_run.md`)
- Ô đổi vũ khí (hình thoi, phím F) hiện **chấm độ bền theo cung dưới ô**, cùng kiểu với số lượt Sửa khẩn cấp. Chấm đặc là còn, chấm rỗng là đã hao. Với N = 4 hoặc 5 kiểu chấm vừa vặn; N lớn thì không dùng được.
- Vũ khí cùn: ô xám đi, chấm rỗng nháy một lần. Không thêm toast, theo hướng bớt toast của tài liệu HUD.
- Panel vũ khí (564, 261, 816×486) thêm trạng thái độ bền từng cây và nút sửa kèm giá Mithril. Nút xám khi `mithril = 0`, kèm gợi ý "thắng Hazard Trial để nhận" như HUD-05.
- Hàng Gold · Mithril không đổi.

## Phần người khác
- Bố cục ô vũ khí và panel vũ khí: Mạnh (HUD).
- Số liệu `max_durability`: sheet vũ khí của bảng cân bằng.
- Bảng `mithril_reward` (và có thể thưởng cao hơn ở PREP của boss wave, vì Trial ở đó có boss và 4 quân hộ tống): người giữ WaveRewardTable.
- Lịch PREP và SUMMARY: nhóm chốt chung.

## Xong khi
- Test: cây mới rơi có đủ độ bền; mỗi `wave_started` trừ đúng 1 với cây đang cầm; kiếm thường không hao; độ bền 0 thì tự về kiếm thường và `weapon_equipped` phát ra; `equip_weapon` từ chối cây cùn; sửa tốn đúng 1 Mithril và kẹp ở max; sửa khi đầy bị từ chối không trừ Mithril; Hazard Trial không đổi độ bền.
- Test hiện có của vũ khí (WP) và Hazard Trial (HZ) vẫn pass.
- HUD hiện chấm độ bền khớp RunState, ô xám khi cùn.

## Ảnh hưởng SRS
- 3.5.13: thêm các quy tắc độ bền (ID mới), sửa WPN-02 và WPN-03 (ngoại lệ tự chuyển), WPN-12 (độ bền chỉ trong run).
- 3.9.3: mở rộng MTH-03 và MTH-06 (Mithril sửa cả vũ khí), thêm MTH mới cho sửa vũ khí.
- 2.8: sửa nguyên tắc "Sửa thành phải đổi bằng rủi ro" cho khớp.
- 6.3, 6.6, 6.9: tham số mới, WeaponData, tín hiệu độ bền (nếu thêm).
- 7.1: test mới.

## Cần chốt
- N (đề xuất 4) và tỷ giá `weapon_repair_per_mithril` (đề xuất 1).
- Thu nhập Mithril khi PREP thưa: cộng dồn hay hao theo chặng.
- Cây đang cầm có sửa được ngay trong cửa sổ đầu tư không (đề xuất có).
- Có tăng `mithril_reward` ở PREP của boss wave không.
- Lúc nào cho phép đổi và sửa vũ khí khi một số wave không có PREP.
