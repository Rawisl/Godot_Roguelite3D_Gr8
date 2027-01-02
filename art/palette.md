# Palette – Endless War

Bộ màu dùng chung cho map, nhân vật, VFX và UI. Màu môi trường, công trình và nhân vật hút từ texture thật trong `contents/assets/` (KayKit, gói fortress và tower, gói bush và stone). Màu hiển thị trong game còn chịu ảnh hưởng của `art/shaders/toon.gdshader` và ánh sáng trong `levels/corridor/level.tscn`.

Nguyên tắc:
- Nền nhạt, ít bão hòa; nhân vật và công trình nổi hơn nền. Kiểm tra: chụp màn hình, chuyển đen trắng vẫn phân biệt được.
- **Đỏ cảnh báo chỉ dùng cho telegraph và nguy hiểm** (FBK-06). Không dùng cho trang trí.
- Thông tin quan trọng luôn có kênh thứ hai ngoài màu: họa tiết, icon, chữ (UI-05, ACC-01).
- Không nhấp nháy quá 3 lần/giây (ACC-06).

## Môi trường

| Tên | Hex | Dùng cho | Nguồn |
|---|---|---|---|
| env_grass | `#7FA05A` | Sàn cỏ hành lang | Chọn tay, nhạt hơn cỏ asset để làm nền |
| env_grass_dark | `#2B6020` | Bụi cây, cỏ trang trí | `T_Grass.png`, `T_Bush_temp_climate.png` |
| env_bark | `#602B0B` | Thân bụi cây | `T_Bush_temp_climate.png` |
| env_rock | `#757575` | Đá trang trí | `T_Stone.png` |
| env_dirt | `#A88D63` | Đường đất, làn đi | Chọn tay, cùng tông với struct_stone |

## Công trình (Fortress, tower, barricade)

Hai texture `Texture_MAp_ELfs.png` (fortress) và `Texture_MAp_fortress_elves.png` (tower) dùng chung bộ màu.

| Tên | Hex | Dùng cho |
|---|---|---|
| struct_stone_light | `#FFEAD5` | Thân tường, thân tháp (mảng sáng nhất) |
| struct_stone | `#BF9F75` | Đá ốp, chân tường |
| struct_stone_dark | `#6A604A` | Mạch đá, bóng tường |
| struct_slate | `#6A6A80` | Đá xám xanh, viền mái |
| struct_gray | `#959595` | Đá xám, kim loại |
| struct_wood | `#95806A` | Cửa gỗ, khung |
| struct_roof | `#607555` | Mái xanh |
| struct_roof_dark | `#4A6040` | Mái xanh tối, sọc trang trí |
| struct_trim | `#0B0B0B` | Ô cửa, khe tối |
| struct_wall_tier1 | `#7C6D5F` | Thân tường tower bậc 1 (thay struct_stone_light trong `tower_tier1_wood.png`) |
| struct_wall_tier1_light | `#8D7D6F` | Mảng sáng trên tường tower bậc 1 (thay `#FFF1CA`) |

### Đống đổ nát (tower bị phá)

Màu phẳng theo từng mặt đá của `contents/assets/environment/rubble/tower_rubble.glb`, mỗi màu một file trong `contents/assets/environment/rubble/materials/`. Tối và ít tương phản hơn màu tháp để đống đổ nát không lấn át tower và quân; mảnh ngói xanh lấy từ `struct_roof` làm tối đi.

| Tên | Hex | Dùng cho |
|---|---|---|
| rubble_stone_light | `#8F877F` | Mặt đá sáng nhất |
| rubble_stone | `#494545` | Đá |
| rubble_stone_dark | `#2E2A27` | Đá tối, khe |
| rubble_wood | `#75655C` | Gỗ gãy |
| rubble_char | `#2A2522` | Mảng cháy sém |
| rubble_roof | `#3D4C36` | Mảnh ngói xanh, mặt trên |
| rubble_roof_dark | `#2B3625` | Mảnh ngói xanh, mặt bên và mặt dưới |

### Hư hại Fortress

Lửa, khói, bụi và đá vỡ khi Fortress mất máu và khi cổng bị phá (`art/vfx/fortress_damage_fx.gd`, `art/vfx/outer_defences.gd`, `art/vfx/fortress_fx_parts.gd`, `ui/screens/defeat_outro.gd`). Lửa và khói là chuỗi màu chạy theo đời hạt, từ trái sang phải.

| Tên | Hex | Dùng cho |
|---|---|---|
| fortress_flame | `#FFE673`, `#FF851A`, `#B82B0D` 85% alpha, `#330F08` 0% alpha | Ngọn lửa trên tường, nhà và khu phố (`FLAME_COLORS`) |
| fortress_smoke | `#332B26` 0% alpha, `#332E2B` 72% alpha, `#5C5754` 0% alpha | Khói theo lửa (`SMOKE_COLORS`) |
| fortress_dust_fall | `#9E8C73` 60% alpha tan dần | Bụi khi đá rơi khỏi tường (`DUST_COLORS`) |
| fortress_stone | `#787366` | Khối đá rơi dưới chân tường và mảnh đá của cổng vỡ (`FortressFxParts.STONE`) |
| fortress_gate_timber | `#5C3B21` | Mảnh gỗ cổng vỡ (`GATE_TIMBER`) |
| fortress_gate_dust | `#A89175` 42% alpha | Bụi khi cổng bị húc và vỡ (`GATE_DUST`) |
| fortress_field_dust | `#A38761` 45% alpha | Bụi khi hàng rào và khung chông đổ (`FIELD_DUST`) |
| fortress_stake_tip | `#C2A880` | Mũi nhọn của hàng rào và khung chông (`TIP_COLOR`) |
| fortress_stake_char | `#29211C` | Gỗ hàng rào cháy sém (`CHAR_COLOR`) |

### Vòng thẻ tower

Vòng sáng trên đất quanh mỗi tower có thẻ bị động (`art/vfx/tower_buff_fx_manager.gd`, shader `aura_ring.gdshader`).

| Tên | Hex | Dùng cho | File |
|---|---|---|---|
| tower_buff_wound | `#A8579E` 85% alpha | Vòng thẻ Trọng thương, trên Tháp cung | `tower_buff_wound.tres` |
| tower_buff_frost | `#7FD0F0` 85% alpha | Vòng thẻ Băng giá, trên Tháp pháo | `tower_buff_frost.tres` |
| tower_buff_chain | `#8C80FF` 85% alpha | Vòng thẻ Lôi Tiễn, trên Tháp cung | `tower_buff_chain.tres` |
| tower_buff_laser | `#FF6B2E` 85% alpha | Vòng thẻ Pháo Laser, trên Tháp pháo | `tower_buff_laser.tres` |
| tower_laser_beam | `#FF5A1F`, lõi `#FFF2D6` | Tia của Pháo Laser | `tower_laser_beam.tres` |
| tower_laser_hole | `#FF7A26`, đáy `#140805` | Hố lửa Pháo Laser để lại | `tower_laser_hole.tres` |
| tower_buff_mark | `#FFC740` 85% alpha | Vòng thẻ Tên Chỉ Điểm, trên Tháp cung | `tower_buff_mark.tres` |
| tower_buff_giant | `#4DE6B0` 85% alpha | Vòng thẻ Cự Tiễn, trên Tháp cung | `tower_buff_giant.tres` |
| tower_mark_ring | `#FFC740` | Vòng dưới chân quân bị chỉ điểm, mỗi nấc là một tầng | `tower_mark_ring.tres` |
| tower_buff_gravity | `#9E5CFF` 85% alpha | Vòng thẻ Pháo Trọng Trường, trên Tháp pháo | `tower_buff_gravity.tres` |
| tower_gravity_field | `#9E5CFF`, đáy `#0F0524`, viền `#DBBDFF` | Vùng hút của đạn trọng trường | `tower_gravity_field.tres` |
| tower_gravity_ball | `#B87AFF`, lõi `#0D051F` | Quả đạn trọng trường | `tower_gravity_ball.tres` |
| tower_buff_smoke | `#C7C2D6` 85% alpha | Vòng thẻ Đạn Khói, trên Tháp pháo | `tower_buff_smoke.tres` |
| tower_smoke_field | `#3B3845` | Mặt đất dưới đám khói, tan dần ra mép | `tower_smoke_field.tres` |
| tower_smoke_puff | `#4D4A59` tới `#B8B3C4` | Cụm khói của Đạn Khói | `tower_smoke_puff.tres` |
| tower_smoke_ball | `#45424F` | Quả đạn khói lúc bay | `tower_smoke_ball.tres` |

### Hazard Trial (tháp và phòng)

Phòng (`levels/corridor/hazard_room.tscn`) là một đảo tròn lơ lửng: sàn `env_grass`, tường `struct_stone`, mặt dưới đảo và đá trôi `env_rock`. Tím chỉ dùng cho Hazard Trial để tháp và hốc sinh quái không lẫn với màu phe địch hay telegraph đỏ.

Quanh đảo là bầu trời vẽ sẵn (`contents/assets/environment/hazard_room/hazard_backdrop.png`, tạo bằng ChatGPT, nhìn xoáy mây từ trên xuống) dán lên một quả cầu luôn bao quanh camera, qua `art/materials/hazard_sky.tres`. Shader `art/shaders/hazard_sky.gdshader` đặt tâm ảnh thẳng dưới camera, chân trời rơi vào vòng mây ngoài của ảnh (`rim_angle`); nửa trên là ảnh phản chiếu qua chân trời, mờ dần trong `cloud_band_height` độ, rồi chuyển từ `hazard_sky_horizon` lên `hazard_sky_zenith` (đậm hẳn ở `zenith_angle` độ); `brightness` giảm sáng cả bầu trời. Khi chỉ huy ở trong phòng, `hazard_room.gd` chuyển nắng sang `#D9C2FF` trong 0.5 s; ra phòng thì trả lại.

| Tên | Hex | Dùng cho | File |
|---|---|---|---|
| hazard_glow | `#9B6BFF` | Vòng sáng trên hốc sinh quái, vòng và tinh thể trên tháp, đèn tháp | `art/materials/hazard_glow.tres` |
| hazard_pad | `#6A6A80` | Nền đá của hốc sinh quái, bệ và nắp tháp (cùng `struct_slate`) | `art/materials/hazard_pad.tres` |
| hazard_sky_horizon | `#564CB8` | Màu chân trời phía trên dải mây và ngoài mép ảnh (trung bình vòng ngoài của ảnh) | `hazard_sky.tres` (`horizon_color`) |
| hazard_sky_zenith | `#2A1660` | Tím đậm ở đỉnh bầu trời phòng Hazard Trial | `hazard_sky.tres` (`zenith_color`) |
| hazard_crosshair | `#FFFFFF` (alpha 0.85) | Crosshair giữa màn hình trong phòng Hazard Trial khi chuột bị khóa | `CameraRig.crosshair_color` (`systems/camera/camera_rig.gd`) |
| hazard_sun | `#D9C2FF` | Màu nắng trong phòng | `hazard_room.gd` (`sun_color`) |
| env_dirt | `#A88D63` | Vòng đất chỗ chỉ huy xuất hiện | `art/materials/env_dirt.tres` |
| env_rock | `#757575` | Mặt dưới đảo, đá trôi, móng tháp | `art/materials/env_rock.tres` |

## Nhân vật

| Tên | Hex | Dùng cho | Nguồn |
|---|---|---|---|
| ally_steel | `#AAB5BF` | Giáp chỉ huy | `knight_texture.png` |
| ally_steel_dark | `#556060` | Giáp tối, mũ | `knight_texture.png` |
| ally_cape | `#CC2929` | Áo choàng chỉ huy | `knight_texture.png` (đã chốt giữ, xem mục Xung đột) |
| ally_trim | `#CC9629` | Viền vàng giáp, chuôi kiếm | `knight_texture.png` |
| enemy_bone | `#F4F4F4` | Xương skeleton | `skeleton_texture_A/B.png` |
| enemy_cloth | `#991F47` | Mũ trùm, khăn, áo choàng quân địch | `skeleton_texture_A/B.png` |
| enemy_cloth_dark | `#66293D` | Vải tối | `skeleton_texture_A/B.png` |
| enemy_leather | `#995C3D` | Đai, bao tay da | `skeleton_texture_A/B.png` |
| enemy_glow_a | `#99FFDD` | Mắt phát sáng, texture A (boss) | `skeleton_texture_A.png` |
| enemy_glow_b | `#FFBB33` | Mắt phát sáng, texture B (quân thường) | `skeleton_texture_B.png` |

Bước chân của quân cận chiến khi tung đòn vào chỉ huy (`entities/enemy/enemy_lunge_step.gd`, vẽ chồng lên clip đánh). Không phải màu; chỉnh bằng `@export` của script đó.

| Tên | Giá trị | Dùng cho |
|---|---|---|
| lunge_front_thigh | 32° | Đùi chân phải vung lên trước ở đỉnh bước (`front_thigh_deg`) |
| lunge_front_knee | 38° | Gối chân phải co ở đỉnh bước (`front_knee_deg`) |
| lunge_back_thigh | 14° | Đùi chân trái đạp ra sau (`back_thigh_deg`) |
| lunge_hips_drop | 0,05 m | Hông hạ xuống ở đỉnh bước (`hips_drop`) |
| lunge_lean | 6° | Thân nghiêng tới trước ở đỉnh bước (`lean_deg`) |

## Phe ta và phe địch (UI, viền, aura)

Không trùng màu với model để vòng chọn, thanh máu, aura luôn tách khỏi nhân vật.

| Tên | Hex | Dùng cho |
|---|---|---|
| ally_primary | `#3F7FD0` | Vòng chọn chỉ huy, thanh máu phe ta, cờ Fortress |
| ally_accent | `#E8C25A` | Điểm nhấn phe ta, vòng aura Frontline quanh chỉ huy (`aura_ring.tres`) và icon aura trên tháp |
| guard_ring_calm | `#3399FF` | Vòng dưới chân chỉ huy khi thành yên ổn (`art/vfx/guard_ring.gd`, `calm_color`) |
| guard_ring_alarm | `#FF3D33` | Vòng đó và mũi tên chỉ về thành khi thành vừa mất máu (`alarm_color`, giữ `alarm_time` giây) |
| enemy_primary | `#7A4FA0` | Viền, aura, thanh máu quân địch |
| enemy_boss | `#B0402E` | Điểm nhấn boss (không trùng telegraph) |

## Dấu hiệu luật mới trên quân và tower (W12-KT16)

Viền tồn đọng dùng `art/shaders/unit_outline.gdshader` (vỏ ngược, gắn bằng `material_overlay`, một material dùng chung cho mỗi mức nên 70 quân không tạo thêm bản sao). Đỏ của mức 3 ngả sẫm hơn đỏ telegraph để không lẫn với cảnh báo; viền luôn bám theo hình quân, telegraph luôn là vùng trên mặt đất.

| Tên | Hex | Dùng cho | Material |
|---|---|---|---|
| straggler_age_1 | `#F2C94C` | Viền quân cũ hơn 1 wave (WAVE-24, EN-31, FBK-16) | `art/materials/straggler_outline_1.tres` |
| straggler_age_2 | `#F2994A` | Viền quân cũ hơn 2 wave | `art/materials/straggler_outline_2.tres` |
| straggler_age_3 | `#D9483B` | Viền quân cũ từ 3 wave trở lên | `art/materials/straggler_outline_3.tres` |
| poise_break | `#9BE7FF` | Dấu vỡ thế trên đầu quân trong 1 s (poise về 0) | `art/materials/poise_break_icon.tres` |
| curse_swift | `#56CCF2` | Hào quang dưới chân quân mang thẻ Linh hoạt (MOD-05, FBK-17) | `art/materials/curse_aura.tres`, màu từ `data/waves/curse_swift.tres` |
| curse_armored | `#9B6BE3` | Hào quang dưới chân quân mang thẻ Bền bỉ | `art/materials/curse_aura.tres`, màu từ `data/waves/curse_armored.tres` |
| tower_fire_slow | `#56CCF2` | Vòng trên nóc tower bị Sniper bắn chậm (TWR-19, CMB-17) | `entities/tower/fire_slow_mark.tscn` |

Hào quang là vòng dưới chân, không phải viền, nên quân vừa tồn đọng vừa mang thẻ vẫn đọc được cả hai. Boss không có viền và không mang thẻ.

## Tín hiệu gameplay

| Tên | Hex | Dùng cho |
|---|---|---|
| danger | `#FF2D2D` | Telegraph Stomp, Shell, Overload (vòng đỏ viền đậm + họa tiết). `art/materials/telegraph_ring.tres` vẽ ở `render_priority` 0: trên các lớp sương (âm), dưới vệt chém và VFX trên không (từ 1) để vòng trên đất không đè lên chúng |
| danger_fill | `#FF2D2D` 35% alpha | Phần nền bên trong telegraph |
| danger_swing | `#FF2D2D` viền 55%, nền 16% alpha | Hình quạt báo đòn chém thường của quân địch nhắm vào chỉ huy, khi thời gian vung dưới 0.6 s. Nhạt hơn `danger` vì có tới 8 quạt chồng nhau quanh chỉ huy; đòn nặng (từ 0.6 s) và đòn boss vẫn dùng `telegraph_ring.tres` (`art/materials/telegraph_swing.tres`) |
| battle_cry_ring | `#FF2D2D` 90% alpha | Vòng Khiêu khích quanh chỉ huy: lớn từ 20% lên đủ bán kính trong 0.3 s, giữ 2 s rồi mờ (`art/materials/battle_cry_ring.tres`, thời gian ở `@export` của `entities/commander/battle_cry_zone.gd`). Vùng nguy hiểm khi Rết lăn dùng `telegraph_ring.tres` (hình hộp), chỉnh dài và thời gian mờ ở `@export` `roll_zone_*` của `skeletal_centipede.gd` |
| action_icons | cáo chỉ huy chụp từ model, viền ngoài `#140B06`; Lướt: bóng mờ `#96E1FA` và `#5ABEEB`, vệt gió `#FFF0CE`; Khiêu khích: vầng nổ tiếng hét `#EC3E22`, lòng `#FFB048` | Icon nút Lướt và Khiêu khích trên PC, điện thoại và lúc hướng dẫn tặng chiêu | `art/icons/dash_icon.png`, `art/icons/battle_cry_icon.png` |
| safe_zone | `#4FE0C0` | Retreat Zone, ReturnZone |
| lord_compass | `#409EFF` vòng, `#0F338C` dải, `#FF7329` mũi chỉ | Vòng dưới chân Quỷ vương ở phase giáp: cung sáng là phía cần đứng để đánh. Xanh lam để không lẫn với `danger`. Phần nằm sau boss hoặc đá bị che khuất. Chỉnh ở `art/materials/demon_lord_compass.tres`; bán kính, góc cung và thời gian mở ở `data/bosses/demon/demon_lord.tres` (nhóm Armour) |
| lord_sun | trong `#FF2924`, ngoài `#9E3DFF`, nghỉ `#6B3D99` | Quầng của mặt trời đen trên đầu Quỷ vương ở phase 2: đỏ là sắp cháy vùng gần, tím là sắp cháy vùng xa. Vùng cháy trên đất vẫn dùng `danger`. `art/materials/demon_lord_sun.tres` |
| lord_shelter | `#73D9FF` viền, `#0D2957` 85% nền | Dải an toàn sau cột đá khi boss tung đòn cột chặn được. Cùng họ xanh lam với `lord_compass`: xanh là chỗ nên đứng. `art/materials/demon_lord_shelter.tres` |
| build_ring | `#FFFFFF` 60% alpha | Vòng build slot ở PREP |
| ruined | `#4A4038` | Tông chung của đống đổ nát, chưa file nào dùng trực tiếp. Model dùng bộ `rubble_*` ở mục Công trình |
| ruined_ring | `#A8876B` 80% alpha | Vòng slot RUINED trên sàn (sáng hơn `ruined` để đọc được trên cỏ) |
| slot_ring_near | `#FFFFFF` 80% alpha | Vòng slot trong tầm mở vòng chọn ở Frontline, cả ô đã có tháp | `art/materials/slot_ring.tres` (`near_color`) |
| slot_ring_focus | `#EBA847` | Ô mà vòng chọn sẽ mở (dày và phát sáng), cùng màu ô đang chọn để xây | `art/materials/slot_ring.tres` (`selected_color`) |
| slot_beam | `#EBA847`, cộng màu, đậm 55% ở chân rồi mờ hết ở đỉnh 4 m | Cột sáng trên ô tường còn trống, hiện cùng vòng ô khi còn lượt xây ở PREP đầu, thở nhẹ 0,45 nhịp/giây (đứng yên khi Reduced motion). Cùng màu `slot_ring_focus` để đọc là "chỗ xây" | `art/materials/slot_beam.tres` (`beam_color`) |
| start_wave_unused_note | chữ `#FFFFFF`, nền `#000000` 82% | Ghi chú giữa màn hình khi bấm vào wave mà còn lượt xây chưa dùng: mỗi ý một dòng, tắt khi bấm chỗ khác hoặc sau 3 giây | `ui/hud/parts/start_wave_button.tscn` (`Note`, `Note/Text`) |
| weapon_slot_rim | `#FFFFFF`, rê chuột hoặc bấm thì `#E8C25A` (vẫn đứt nét), nét 2,5 px, vạch 9 px | Viền đứt nét quanh ô vũ khí trong bảng nhân vật (PC và điện thoại), mờ đi rồi sáng lại mỗi 1 giây, để người chơi thấy có thể bấm vào đổi kiếm | `ui/panels/character_panel.gd` (`weapon_rim_*`) |
| training_yard_line | `#FFC83D` 85% | Viền ô vuông giới hạn người chơi trong phòng tập | `levels/training/training_room.tscn` (`yard_line`) |
| training_damage_panel | nền `#0D0F13` 78%, viền `#F7E4BF` 45%, chữ `#F2EFE6` | Bảng "Sát thương lên bia" trong phòng tập | `ui/training/training_hud.tscn` (`meter`), `training_hud.gd` (`row_color`) |
| training_board | nền `#3F342C` 97%, viền `#F7E4BF` | Bảng chọn kỹ năng và hộp chọn ô trong phòng tập; nút dùng tấm vàng của `stall_button.tscn` | `ui/training/training_hud.tscn` (`window`) |
| training_focus | `#F2EFE6` | Viền focus bàn phím trên nút kỹ năng và nút chọn ô của phòng tập | `ui/training/training_hud.gd` (`focus_color`) |
| training_icon_ring | `#D92B2B` (đỏ), dải 0,74 – 0,96 bán kính icon | Vòng vẽ đè lên icon kỹ năng (bản không viền) trên nút kỹ năng và nút chọn ô của phòng tập | `ui/training/training_hud.gd` (`icon_ring_color`, `icon_ring_inner`, `icon_ring_outer`) |
| training_unlocked_dialog | cùng khung `wood_card` và nút `wood_buy` | Hộp thoại "Đã mở Phòng tập" sau hướng dẫn đầu tiên | `ui/hud/parts/training_unlocked_dialog.tscn` |
| credits_team_card | nền `#1A120B` 55%, mép trên `#C9502F`, chữ vai trò `#E8C25A` | Thẻ thành viên (vai trò trên tên) trong màn Ghi công | `ui/screens/credits.gd` (`card_color`, `card_edge`, `role_color`) |
| min_range_zone | `#FF9A2E` 25% alpha | Đĩa tô mờ trong vùng cấm `min_range` của tháp (Cannon), hiện cùng vòng tầm khi xem trước lúc xây và khi chọn tháp. Cam cảnh báo (cùng `ui_alert_t2`), không dùng đỏ vì đỏ chỉ dành cho telegraph | `art/materials/min_range_zone.tres` |
| min_range_edge | `#FF9A2E` 80% alpha | Vành ở bán kính `min_range` | `art/materials/min_range_edge.tres` |
| gold | `#FFC83D` | Gold, phần thưởng |
| enemy_route | `#B07FE0` 80% alpha | Đường quái của wave vừa bắt đầu, một đường cho mỗi điểm spawn, vạch đứt bò dần về Fortress, hiện 5 giây đầu wave (`color`, `show_time` ở `ui/world/enemy_route.gd`, nạp `range_ring.tres`). Tím nhạt cùng họ `enemy_primary` để đọc là của phe địch |
| spawn_arrow | `#E0302A` | Tam giác nhỏ ở mép màn hình chỉ về từng điểm spawn của wave vừa bắt đầu khi điểm đó ngoài khung hình, không chữ, hiện 5 giây đầu wave (`spawn_color`, `spawn_arrow_scale`, `spawn_show_time` ở `ui/hud/parts/offscreen_indicators.gd`) |
| skill_aim_ready | `#00E5FF` | Vòng ngắm skill (vòng tầm và đĩa có họa tiết của skill ném, làn mũi tên của skill bay thẳng, đĩa quanh chỉ huy) khi skill sẵn sàng (`ready_color` ở `ui/world/skill_aim_marker.gd`). Nền đậm ở viền, mờ dần vào tâm (`rim_alpha`, `center_alpha`, `falloff`) và họa tiết chỉnh ở `art/materials/skill_aim_disc.tres`, `skill_aim_lane.tres` |
| skill_aim_cooldown | `#FF2D2D` | Cả bộ vòng ngắm khi skill đang hồi chiêu (`cooldown_color`). Nền trơn, không vạch chéo, và chỉ hiện khi đang giữ nút skill nên không lẫn với telegraph của boss |
| skill_aim_cancel | `#9A9A9A` 55% alpha | Cả bộ vòng ngắm khi thả tay sẽ không dùng skill vì lý do khác: ngón tay đặt lên nút hủy, không có quân trong tầm, hoặc chỉ huy bị choáng (`cancel_color`) |
| skill_zone_placeholder | `#80B8FF` 80% alpha | Đĩa phẳng tạm của các skill một bậc (Lôi Giáng, Hồ Hỏa, Phong Bộ, Thác Thiên, Linh Hồ Phân Thân, Linh Hồ Thuẫn) cho tới khi có VFX riêng: vòng và nền nhạt đúng bằng vùng trúng, không sọc chéo, không nhấp nháy (`art/materials/skill_zone_placeholder.tres`) |

## Skill chỉ huy (VFX)

Skill có một bộ màu riêng, thép bạc trung tính, ở `art/materials/palettes/skill_palette.tres`. Riêng các skill chém (Toàn Phong Trảm, Kiếm khí, Thiên Đao Giáng, Tam Liên Đột, Toàn Phong Bạo, Kiếm Vũ, Ảnh Liên Trảm và thẻ Phá Giáp Trảm) đổi theo kiếm nguyên tố đang cầm: vệt chém dùng đúng material vệt chém của kiếm (`SkillRing`, `SkillWave` trong `art/vfx/sword_fx/`), phần còn lại lấy bộ màu của kiếm (`skill_palette` trong scene `*_fx.tscn` của kiếm). Cầm kiếm thường thì về bộ bạc. Các bộ theo từng kiếm bên dưới (`skill_palette_<kiếm>.tres`) cũng tô vệt chém của đòn đánh thường; cột "Dùng cho" trong các bảng đó ghi vai trò của từng ô màu theo hình của Whirlwind và Sword Wave. `skill_whirlwind.tres` và `skill_sword_wave.tres` giữ bộ Frost làm mặc định khi xem trong editor. Firebomb dùng hổ phách có họa tiết lửa, không gạch chéo, để không nhầm với telegraph đỏ của boss.

Nhịp 3 của Sky Blade high tier là 2 vòm sáng dựng đứng trên 2 vết chém trong sàn (giao nhau thành chữ X), mọc từ vết chém lên, cũng lấy bộ màu của skill: `core` là lõi trắng nằm sát vết chém, `rim` là viền và quầng ngay trên lõi, `band`/`mid`/`tail` là lớp mờ phủ vòm (đậm ở dưới, nhạt và tối dần lên đỉnh), `shard` là mảnh vụn hình thoi bay lên. Độ sáng lõi (`intensity`), quầng, độ mờ, độ cong vòm và mảnh vụn chỉnh trong `art/materials/skill_sky_cross.tres` (shader `art/shaders/skill_sky_cross.gdshader`); chiều cao và thời gian mọc lên, giữ, tắt trong nhóm export `Sky Blade cross` của `art/vfx/skill_fx_manager.gd`.

### Kiếm thường (`art/materials/palettes/skill_palette_sword_base.tres`)

| Tên | Hex | Dùng cho |
|---|---|---|
| skill_base_core | `#F4F6F8` | Phần trắng giữa lưỡi Sword Wave và đầu vệt quét Whirlwind |
| skill_base_rim | `#C9D1D9` | Viền lưỡi Sword Wave và viền ngoài vệt quét Whirlwind |
| skill_base_band | `#8A97A6` | Quầng sáng trước lưỡi Sword Wave, ngoài viền Whirlwind; thân vệt đoạn gần lưỡi |
| skill_base_shard | `#B4BEC9` | Thân vệt (Sword Wave và Whirlwind), đoạn sát lưỡi kiếm |
| skill_base_mid | `#5B6673` | Thân vệt, đoạn giữa đuôi |
| skill_base_tail | `#2E343C` | Thân vệt, đoạn cuối đuôi |
| skill_base_spark | `#E6EBF0` | Tia bay từ lưỡi Sword Wave về sau theo sóng và tia sáng bay vào tâm của Whirlwind |

### Hàn Sương (`art/materials/palettes/skill_palette_frost.tres`)

| Tên | Hex | Dùng cho |
|---|---|---|
| skill_frost_core | `#E9FCFF` | Phần trắng giữa lưỡi Sword Wave và đầu vệt quét Whirlwind |
| skill_frost_rim | `#A9E9F7` | Viền lưỡi Sword Wave và viền ngoài vệt quét Whirlwind |
| skill_frost_band | `#29B9E8` | Quầng sáng trước lưỡi Sword Wave, ngoài viền Whirlwind; thân vệt đoạn gần lưỡi |
| skill_frost_shard | `#85DBF2` | Thân vệt (Sword Wave và Whirlwind), đoạn sát lưỡi kiếm |
| skill_frost_mid | `#24799D` | Thân vệt, đoạn giữa đuôi |
| skill_frost_tail | `#17394E` | Thân vệt, đoạn cuối đuôi |
| skill_frost_spark | `#C6F5FF` | Tia bay từ lưỡi Sword Wave về sau theo sóng và tia sáng bay vào tâm của Whirlwind |

### Lôi Kiếm (`art/materials/palettes/skill_palette_chain_lightning.tres`)

| Tên | Hex | Dùng cho |
|---|---|---|
| skill_lightning_core | `#FBF2FF` | Phần trắng giữa lưỡi Sword Wave và đầu vệt quét Whirlwind |
| skill_lightning_rim | `#DCC2FF` | Viền lưỡi Sword Wave và viền ngoài vệt quét Whirlwind |
| skill_lightning_band | `#9A5CFF` | Quầng sáng trước lưỡi Sword Wave, ngoài viền Whirlwind; thân vệt đoạn gần lưỡi |
| skill_lightning_shard | `#C3A2FF` | Thân vệt (Sword Wave và Whirlwind), đoạn sát lưỡi kiếm |
| skill_lightning_mid | `#5B33A8` | Thân vệt, đoạn giữa đuôi |
| skill_lightning_tail | `#2A1A4F` | Thân vệt, đoạn cuối đuôi |
| skill_lightning_spark | `#F0E0FF` | Tia bay từ lưỡi Sword Wave về sau theo sóng và tia sáng bay vào tâm của Whirlwind |

### Xích Tiêu (`art/materials/palettes/skill_palette_burn.tres`)

| Tên | Hex | Dùng cho |
|---|---|---|
| skill_burn_core | `#FFF6DC` | Phần trắng giữa lưỡi Sword Wave và đầu vệt quét Whirlwind |
| skill_burn_rim | `#FFD48A` | Viền lưỡi Sword Wave và viền ngoài vệt quét Whirlwind |
| skill_burn_band | `#FF7A1F` | Quầng sáng trước lưỡi Sword Wave, ngoài viền Whirlwind; thân vệt đoạn gần lưỡi |
| skill_burn_shard | `#FFB45C` | Thân vệt (Sword Wave và Whirlwind), đoạn sát lưỡi kiếm |
| skill_burn_mid | `#B8360F` | Thân vệt, đoạn giữa đuôi |
| skill_burn_tail | `#4F1A0A` | Thân vệt, đoạn cuối đuôi |
| skill_burn_spark | `#FFE0A0` | Tia bay từ lưỡi Sword Wave về sau theo sóng và tia sáng bay vào tâm của Whirlwind |

#### Lửa trên lưỡi và các đòn chém của Xích Tiêu Kiếm (`art/vfx/fire_sword/`)

Mọi lớp lửa dùng chung dải màu này, đi từ nóng tới nguội. Màu nằm ở `art/shaders/fire_sword.gdshaderinc`, sửa một chỗ là đổi hết. Bản Compatibility không có HDR nên `brightness` giữ thấp: sáng hơn thì cam bị ngả vàng chanh rồi trắng.

| Token | Hex | Dùng cho | Nằm ở |
|---|---|---|---|
| fire_sword_core | `#FFEEA8` (nhân `core_gain` 1.7) | Lõi trắng vàng trên lưỡi, mép vệt chém, mũi lưỡi lửa chạm đất, lõi ngọn lửa trên đất | `core_color` |
| fire_sword_hot | `#FF9B1D` | Lửa nóng sát lõi | `hot_color` |
| fire_sword_flame | `#FF5308` | Thân lửa, thân vệt chém | `flame_color` |
| fire_sword_deep | `#961605` | Đuôi vệt đang nguội, viền vòng lửa lúc cầm kiếm, vết nứt trên vệt cháy | `deep_color` |
| fire_sword_soot | `#170805` | Muội ở đuôi vệt, đất cháy sém của vệt cháy 5 giây, hòn than | `soot_color` |
| fire_sword_cool | `#5C38FF` | Vài sợi xanh tím trong đòn bổ xuống đất (`cool_share`) | `cool_color` |
| fire_sword_steel | `#FF590F` (`glow_energy` 0,5) | Thép nung đỏ dưới lớp lửa mỏng, để vẫn thấy dáng lưỡi kiếm | `contents/assets/weapons/materials/wpn_burn_blade.tres` (`glow`) |
| fire_sword_light | `#FF8A33` | Đèn hắt lên đất và nhân vật khi chém, tắt trên điện thoại và mức hạt thấp nhất | `art/vfx/fire_sword/fire_sword_fx.tscn` (`light_color`) |

#### Băng của Hàn Sương Trọng Kiếm (`art/vfx/frost_sword/`)

Mọi lớp băng dùng chung dải màu này, đi từ sáng tới tối. Màu nằm ở `art/shaders/frost_sword.gdshaderinc`, sửa một chỗ là đổi hết, trừ lớp băng phủ trên quái có màu riêng.

| Tên màu | Mã màu | Dùng ở đâu | Tham số |
|---|---|---|---|
| frost_sword_white | `#EDFAFF` (nhân `white_gain` 1.5) | Mép vệt chém sát lưỡi, cạnh tinh thể, cạnh và vết nứt của khối băng, điểm sáng khi tụ gió | `white_color` |
| frost_sword_pale | `#9FD8FF` | Sợi sáng trong vệt chém, mặt hướng sáng của tinh thể và của lớp băng trên lưỡi | `pale_color` |
| frost_sword_ice | `#3E99F1` | Thân tinh thể, thân khối băng bọc quái, mảnh băng văng | `ice_color` |
| frost_sword_deep | `#113B8F` | Mặt khuất của tinh thể, mảng đậm của lớp băng trên lưỡi, vòng gió xanh đậm trước đòn bổ | `deep_color` |
| frost_sword_mist | `#80B2F2` | Sương quanh lưỡi, đuôi vệt đang tan, bụi lạnh trên đất | `mist_color` |
| frost_sword_light | `#73B8FF` | Đèn hắt khi chém, tắt trên điện thoại và mức hạt thấp nhất | `art/vfx/frost_sword/frost_sword_fx.tscn` (`light_color`) |
| frost_sword_groove | `#0E1321` | Rãnh đất mũi trọng kiếm cày ra khi kéo lê; hai mép đóng băng bằng dải màu ở trên | `art/shaders/frost_sword_groove.gdshader` (`earth_color`) |
| frost_cover_rim | `#EDFAFF` | Cạnh sáng của lớp băng trong phủ trên quái bị làm chậm | `art/shaders/weapon_frost_cover.gdshader` (`rim_color`) |
| frost_cover_ice | `#52A9FF` | Thân lớp băng đó | `ice_color` |
| frost_cover_hollow | `#0E3AB2` | Khoảng lõm xanh đậm của lớp băng đó | `hollow_color` |
| wpn_frost (thép, ngọc) | `#202A42`; `#9EE6FF`, phát sáng `#73CCFF` | Thép tối của trọng kiếm và viên ngọc ở chắn tay | `contents/assets/weapons/materials/wpn_frost.tres` (dải màu) |
| wpn_frost_blade | `#336BD9`, phát sáng `#1A459E` | Lưỡi thép dưới lớp băng, tối hơn băng để lớp băng nổi lên | `contents/assets/weapons/materials/wpn_frost_blade.tres` |

Lớp băng trên lưỡi (`frost_sword_crust`) chia đậm nhạt theo từng mặt bằng `contrast`, độ sáng chung là `level`. Khối băng bọc quái (`frost_sword_block`) trong hay đục là do `clear_alpha`.

#### Sét của Lôi Kiếm (`art/vfx/thunder_sword/`)

Màu nằm ở `art/shaders/thunder_sword.gdshaderinc`. Lõi luôn mảnh và gần trắng, tím chỉ ở viền, để không lẫn với vệt băng.

| Tên màu | Mã màu | Dùng ở đâu | Tham số |
|---|---|---|---|
| thunder_sword_core | `#F6F6FF` (nhân `core_gain` 1.8) | Lõi nét điện, lõi tia sét gọi từ trời, lõi cột sét rồng giáng xuống, khe vảy rồng lúc điện chạy qua, lõi tia sét nhảy giữa các quái, lõi hàng rào điện của sóng xung kích | `core_color` |
| thunder_sword_bolt | `#8A84FF` | Phần sát lõi | `bolt_color` |
| thunder_sword_rim | `#552EF4` | Viền tím của nét điện, vân tím trên vết cháy lúc còn nóng | `rim_color` |
| thunder_sword_deep | `#220E65` | Quầng tối quanh nét điện, để nét điện nổi trên nền sáng | `deep_color` |
| thunder_sword_scorch | `#09060F` | Vết cháy nứt trên đất chỗ kiếm bổ xuống và dưới chân mỗi cột sét | `art/shaders/thunder_sword_ground.gdshader` (`scorch_color`) |
| thunder_sword_light | `#8575FF` | Đèn hắt khi chém, tắt trên điện thoại và mức hạt thấp nhất | `art/vfx/thunder_sword/thunder_sword_fx.tscn` (`light_color`) |
| thunder_dragon_shade | `#1A064A` | Mặt khuất, sống lưng và kẽ vảy của rồng sét | `art/shaders/thunder_sword_dragon.gdshaderinc` (`shade_color`) |
| thunder_dragon_body | `#541CC2` | Da rồng | `body_color` |
| thunder_dragon_light | `#A166FF` | Mặt hướng sáng, viền quanh thân, ngọn bờm và vây | `light_color` |
| thunder_dragon_belly | `#B88FFF` | Vảy bụng | `art/shaders/thunder_sword_dragon_body.gdshader` (`belly_color`) |
| thunder_dragon_haze | `#4C14B8` | Quầng tối quanh các dây điện quấn thân rồng | `art/shaders/thunder_sword_wake.gdshader` (`haze_color`) |
| thunder_storm_cloud | bụng `#13111D`, đỉnh `#66627D` | Mây giông tụ lại ở đòn cuối của Lôi Trọng Kiếm, chớp trong mây lấy `bolt_color` | `art/shaders/thunder_storm_cloud.gdshader` (`belly_color`, `top_color`) |
| thunder_storm_dusk | ngoài `#6B66A8`, quanh Chỉ huy `#D6D1FF` | Trời sẫm xuống khi có mây giông, nhân lên màu của cảnh; tia sét, vòng báo và giao diện không bị tối | `art/shaders/thunder_storm_dusk.gdshader` (`dusk_color`, `lit_color`) |
| thunder_sword_hole | vách `#33212B`, mép `#6B6185` | Hố rồng chui xuống đất ở đòn cuối của Lôi Trọng Kiếm; vết nứt sáng `bolt_color` rồi đen lại | `art/shaders/thunder_sword_hole.gdshader` (`wall_color`, `lip_color`) |
| thunder_body_aura | viền `#541CC2`, lửa `#A166FF`, lúc bùng `#E6CCFF` | Hào quang bùng lên quanh Chỉ huy lúc Lôi Kiếm hóa trọng kiếm và lúc tuột về | `art/shaders/thunder_body_aura.gdshader` (`edge_color`, `aura_color`, `hot_color`) |
| thunder_body_arc | như `thunder_sword_core`, `thunder_sword_bolt`, `thunder_sword_rim` | Tia sét nhảy trên người khi đã sạc một nấc, quấn quanh người khi là trọng kiếm | `art/materials/thunder_body_arc.tres` |
| wpn_chain_blade | `#5738C7`, phát sáng `#331F85` | Lưỡi thép dưới các tia sét, tối hơn tia để thấy tia chạy quanh lưỡi | `contents/assets/weapons/materials/wpn_chain_blade.tres` |
| wpn_thunder (thép, chuôi, lưỡi, vân sét) | `#21184A`; `#61554B`; `#5738C7`; `#D6CFFF`, phát sáng `#8A85FF` | Trọng kiếm mà Lôi Kiếm hóa thành sau đòn cuối: thân thép tối, mép lưỡi tím, vân sét sáng ở giữa | `contents/assets/weapons/materials/wpn_thunder.tres` (dải màu) |

### Ma Kiếm (`art/materials/palettes/skill_palette_rampage.tres`)

| Tên | Hex | Dùng cho |
|---|---|---|
| skill_rampage_core | `#EFFFF8` | Phần trắng giữa lưỡi Sword Wave và đầu vệt quét Whirlwind |
| skill_rampage_rim | `#A9FADA` | Viền lưỡi Sword Wave và viền ngoài vệt quét Whirlwind |
| skill_rampage_band | `#3FD39C` | Quầng sáng trước lưỡi Sword Wave, ngoài viền Whirlwind; thân vệt đoạn gần lưỡi |
| skill_rampage_shard | `#83F7C0` | Thân vệt (Sword Wave và Whirlwind), đoạn sát lưỡi kiếm |
| skill_rampage_mid | `#14614A` | Thân vệt, đoạn giữa đuôi |
| skill_rampage_tail | `#07100E` | Thân vệt, đoạn cuối đuôi |
| skill_rampage_spark | `#C9FFE8` | Tia bay từ lưỡi Sword Wave về sau theo sóng và tia sáng bay vào tâm của Whirlwind |

#### Mực và ánh ngọc của Ma Kiếm (`art/vfx/demon_sword/`)

Vệt chém là một nét bút: giữa gần trắng, rồi bạc hà, ngọc, ngoài cùng là viền mực đen. Ánh sáng tắt trước, nét mực ở lại rồi mới vụn ra. Màu nằm ở `art/shaders/rampage_sword.gdshaderinc`.

| Tên màu | Mã màu | Dùng ở đâu | Tham số |
|---|---|---|---|
| demon_sword_white | `#EFFFF8` | Phần nóng nhất giữa vệt chém | `white_color` |
| demon_sword_mint | `#83F7C0` | Sợi sáng trong vệt, khe nứt trên đất lúc gọi quân | `mint_color` |
| demon_sword_jade | `#1F9F74` | Thân vệt chém | `jade_color` |
| demon_sword_deep | `#0A3D30` | Đuôi vệt đang tắt | `deep_color` |
| demon_sword_ink | `#07080B` | Viền mực của vệt, luồng khí đen quanh lưỡi, vũng mực trên đất | `ink_color` |
| demon_sword_light | `#73FFC2` | Đèn hắt khi chém, tắt trên điện thoại và mức hạt thấp nhất | `art/vfx/demon_sword/demon_sword_fx.tscn` (`light_color`) |
| wpn_demon_blade | `#33333C`, bóng `#4D5273` | Lưỡi thép ngả đen, dáng như kiếm thường | `contents/assets/weapons/materials/wpn_demon_blade.tres` |

Quái phe mình mang màu xanh lá đen để không lẫn với quái địch:

| Tên màu | Mã màu | Dùng ở đâu | Tham số |
|---|---|---|---|
| enemy_ally_ink | `#030F07` (phủ `ink_cover` 0,84) | Lớp phủ kín thân quái phe mình | `art/shaders/enemy_ally.gdshader` (`ink_color`) |
| enemy_ally_light | `#38F25C` | Viền sáng quanh thân quái phe mình | `light_color` |
| rampage_ally_pool | `#DBFFCC`, `#5CF566`, `#1A9E33`, `#083D14`, `#030D06` | Vũng dưới chân lúc quái phe mình trồi lên, cùng shader với vết trên đất của Ma Kiếm; cũng là vết nổ khi quân hết giờ | `art/materials/rampage_ally_pool.tres` |
| rampage_ally_bit | cùng năm màu với rampage_ally_pool | Tia sáng, khói và mảnh mực văng ra khi quân tự nổ | `art/materials/rampage_ally_bit.tres` |

### Song Đao Phong Ba (`art/materials/palettes/skill_palette_swift.tres`)

| Tên | Hex | Dùng cho |
|---|---|---|
| skill_swift_core | `#F0F3FF` | Phần trắng giữa lưỡi Sword Wave và đầu vệt quét Whirlwind |
| skill_swift_rim | `#B5C0FF` | Viền lưỡi Sword Wave và viền ngoài vệt quét Whirlwind |
| skill_swift_band | `#5B6EFF` | Quầng sáng trước lưỡi Sword Wave, ngoài viền Whirlwind; thân vệt đoạn gần lưỡi |
| skill_swift_shard | `#8C9AFF` | Thân vệt (Sword Wave và Whirlwind), đoạn sát lưỡi kiếm |
| skill_swift_mid | `#2C33A3` | Thân vệt, đoạn giữa đuôi |
| skill_swift_tail | `#14184A` | Thân vệt, đoạn cuối đuôi |
| skill_swift_spark | `#D6DDFF` | Tia bay từ lưỡi Sword Wave về sau theo sóng và tia sáng bay vào tâm của Whirlwind |

#### Gió của Song Đao Phong Ba (`art/vfx/twin_blades/`)

Vệt chém, ánh lưỡi và mảnh văng dùng shader của Hàn Sương Trọng Kiếm với màu xanh tím riêng, đặt trong `art/materials/twin_blade_*.tres`. Bốn cơn lốc có dải màu riêng ở `art/shaders/twin_tornado.gdshaderinc`.

| Tên màu | Mã màu | Dùng ở đâu | Tham số |
|---|---|---|---|
| twin_blade_white | `#F2F5FF` | Mép vệt chém sát lưỡi, cạnh mảnh văng | `twin_blade_*.tres` (`white_color`) |
| twin_blade_pale | `#B8C4FF` | Sợi sáng trong vệt chém | `pale_color` |
| twin_blade_body | `#5A6BF7` | Thân vệt chém | `ice_color` |
| twin_blade_deep | `#1B2078` | Mảng đậm của vệt chém | `deep_color` |
| twin_blade_mist | `#8F9BDB` | Đuôi vệt đang tan | `mist_color` |
| twin_blade_light | `#7587FF` | Đèn hắt khi chém, tắt trên điện thoại và mức hạt thấp nhất | `art/vfx/twin_blades/twin_blades_fx.tscn` (`light_color`) |
| twin_tornado_white | `#F4F6FF` | Sợi nóng nhất của cơn lốc, cú nổ lúc tan | `white_color` |
| twin_tornado_rim | `#B3ADFF` | Mép sáng của các dải lốc | `rim_color` |
| twin_tornado_light | `#6B7DFF` | Dải lốc sáng, quầng sáng giữa lốc | `light_color` |
| twin_tornado_body | `#2F38B8` | Thân lốc | `body_color` |
| twin_tornado_blue | `#1F4DF2` | Dải xanh lẫn trong thân lốc | `blue_color` |
| twin_tornado_hollow | `#0D1038` | Khoảng tối giữa các dải | `hollow_color` |
| twin_tornado_wind | `#9CA6D1` | Gió nhạt quanh chân lốc và bụi trên đất | `wind_color` |
| wpn_twin (thép) | `#D9DEE8`, `#332E41` | Thép sáng và phần thép tối của hai đao | `contents/assets/weapons/materials/wpn_twin.tres` (dải màu) |
| wpn_twin (lưỡi) | `#9BA9FF`, phát sáng `#4D60FF` | Lưỡi đao | như trên |
| wpn_twin (chuôi) | `#7A3E32` | Dây quấn chuôi | như trên |

### Firebomb

| Tên | Hex | Dùng cho |
|---|---|---|
| skill_fire_core | `#FFB347` | Vùng cháy Firebomb, quả bom, tàn lửa (`skill_fire_zone.tres`, `skill_firebomb.tres`) |
| skill_fire_rim | `#FFD46B` | Viền vùng cháy |
| skill_fire_dark | `#C7541F` | Mảng lửa tối trong vùng cháy |

Bậc B không nổ; vùng cháy rộng gấp 1,5 lần bậc C (`firebomb_high_radius_scale` trong `art/vfx/skill_fx_manager.gd`), cùng màu.

### Chấn Địa, Lốc Hút

Lấy bộ màu của skill (`skill_palette.tres`) như Whirlwind. Chấn Địa dùng lại slam của Bulwark, tô lại trên bản sao material: chớp tâm `core`, dải áp lực và vệt khí `rim`; vết nứt lấy nâu đất cố định (như khối đất bên dưới), viền tối hơn 55%, quầng 70%, lõi 88% (`crack_edge_dark`, `crack_halo_dark`, `crack_core_dark` trong `art/vfx/skill_area_fx.gd`); bụi xám kéo 35% về `mid` (`dust_tint` trong `art/vfx/boss_slam.gd`). Không có đá văng: thay bằng 40 khối đất (`art/materials/skill_ground_block.tres`, màu theo đỉnh) màu nâu đất cố định `#8A6640` (`ground_color` trong `art/vfx/skill_area_fx.gd`, dùng chung cho mọi skill có đất đá: vết nứt, vết chém, đá văng của Kiếm Vũ, bụi nổ của Trọng Lực Cầu), ba sắc tối 30%, gốc, sáng 15%. Lốc Hút cũng lấy bộ màu kiếm: đĩa dưới đất (`art/materials/skill_pull_circle.tres`) viền đậm `rim`, quầng ngoài viền `band`, ruột đen `#000000` đặc ở tâm (alpha 1) nhạt dần ra viền (alpha 0,3, chỉnh `centre_alpha` / `edge_alpha`); trường bán cầu (`art/materials/skill_pull_dome.tres`) viền `rim`, nền `mid`, dải chạy lên `band`; vệt gió (`art/materials/skill_wind_streak.tres`, màu theo hạt) `spark`. Không dùng đỏ cố định như ảnh tham khảo, để không trùng cảnh báo của boss. Slam của boss giữ màu cũ.

### Trọng Lực Cầu (Điểm Kỳ Dị Huyền Bí)

Màu tím riêng, không theo bộ màu của skill. Lõi đen thật (`art/materials/skill_gravity_core.tres`, viết depth để đĩa và vòng đi ra sau lõi), viền chân trời sự kiện trắng tím (`skill_singularity_horizon.tres`) kèm quầng và lớp chớp trắng tím lúc nổ dùng chung shader đó. Đĩa dưới đất dùng chung `skill_pull_circle.tres` với Lốc Hút, tô tím bằng `well_circle_rim` / `well_circle_glow`; vụ nổ và sóng áp lực của slam lấy `art/vfx/styles/singularity_palette.tres`. Không có đá vụn bay; bụi lúc nổ là nâu đất `ground_color` sáng thêm 25%.

| Tên | Hex | Dùng cho |
|---|---|---|
| gravity_core_body | `#000000` | Thân cầu đen (`art/materials/skill_gravity_core.tres`, `body_color`); viền mỏng `#9E4DFF` |
| horizon_inner / horizon_outer | `#FFEBFF` / `#9933FF` | Mép trắng nóng và vùng tím của viền chân trời (`skill_singularity_horizon.tres`) |
| disk_hot / disk_mid / disk_cold | `#FFEDFF` / `#FF40D9` | Đĩa bồi tụ: mép trong trắng, giữa magenta (`skill_singularity_disk.tres`); ngoài rìa tím sâu `#4D12B8` |
| ring colours | `#D980FF` `#FF66E6` `#9980FF`(tím xanh) `#FFD9FF` `#BF59FF` | Năm vòng quỹ đạo, tô theo từng vòng (`ring_colors` trong `art/vfx/singularity_fx.gd`; shader `skill_singularity_ring.tres`) |
| ribbon_head / ribbon_tail | `#FFB3FF` / `#731FF2` | Dải năng lượng xoắn (`skill_singularity_ribbon.tres`) |
| rune ring / glyph / glow | `#F299FF` / `#BF61FF` / `#591AD1` | Ba vòng rune lơ lửng (`skill_singularity_rune.tres`, dùng shader `skill_rune_circle.gdshader`) |
| glyph_color / glow | `#F2A6FF` / `#731FF2` | Rune nhỏ rời khỏi vòng bị hút vào (`skill_singularity_glyph.tres`) |
| shard body / edge / tip | `#240857` / `#D980FF` / `#FFEBFF` | Tinh thể bay quanh (`skill_singularity_shard.tres`) |
| bolt core / glow | `#FFF2FF` / `#A640FF` | Tia điện nhỏ giữa các vòng (`skill_singularity_bolt.tres`) |
| wave front / trail | `#FFEDFF` / `#9E2EFF` | Các vòng sóng xung kích lúc nổ (`skill_singularity_wave.tres`) |
| mote ramp | `#8026FF` → `#FF73F2` → `#FFF2FF` | Hạt sáng bị hút vào, tia lửa và hạt tản (màu theo ramp hạt trong `art/vfx/singularity_fx.gd`; material `skill_singularity_mote.tres`) |
| impact_screen | `#FFFFFF` | Màn trắng của impact frame của Kiếm Vũ (`art/materials/skill_impact_screen.tres`, `screen_color`) |
| impact_silhouette | `#000000` | Bóng đen của hình và nhân vật trong impact frame (`art/materials/skill_impact_silhouette.tres`, `shape_color`; phần nằm dưới mặt đất chỗ nhân vật đứng không vẽ) |

### Thiên Đao Giáng, Tam Liên Đột, Kiếm Vũ

Lấy bộ màu của skill (`skill_palette.tres`), hoặc của kiếm nguyên tố đang cầm. Với kiếm nguyên tố, kiếm hồn, hào quang, vòng chữ và ống neon của Kiếm Vũ dùng bộ màu đậm hơn một nấc (`SkillPalette.deep()`: `core` thành `rim`, `rim` thành `band`) và bớt sáng (`rain_held_sword`, `rain_held_aura` trong `art/vfx/skill_area_fx.gd`) để màu kiếm không bị cháy thành trắng. Lưỡi rơi dùng `skill_sword_wave.tres`, các đòn quét của Tam Liên Đột dùng `skill_whirlwind.tres`, vệt thân của Tam Liên Đột và trail kiếm Kiếm Vũ đều là ống dẹt neon (`art/materials/skill_neon_trail.tres`: viền `rim`, lõi `core`); trong impact frame kiếm hồn đổi sang bóng đen đúng hình kiếm (`art/materials/skill_sword_ink.tres`, `#000000`). Vết chém của Thiên Đao Giáng (`art/materials/skill_slash_scar.tres`) lấy nâu đất `ground_color` tối 85% ở lõi, 45% ở viền (`sky_scar_core_dark`, `sky_scar_halo_dark` trong `art/vfx/skill_area_fx.gd`).

| Tên | Hex | Dùng cho |
|---|---|---|
| (bộ màu skill) `mid` / `rim` | theo `skill_palette.tres` | Bóng ảnh của cáo khi lướt: thân trong suốt `mid`, viền `rim` (`art/materials/skill_ghost.tres`) |
| (bộ màu skill) `mid` / `rim` / `core` | theo `skill_palette.tres` | Kiếm hồn của Kiếm Vũ: thân `mid`, viền `rim`, rãnh giữa lưỡi `core` (`art/materials/skill_ghost_sword.tres`) |
| (bộ màu skill) `rim` / `band` / `mid` | theo `skill_palette.tres` | Vòng chữ cổ bậc S của Kiếm Vũ: hai vòng viền `rim`, chữ `band`, quầng trong `mid` (`art/materials/skill_rune_circle.tres`) |
| (bộ màu skill) `rim` / `core` / `mid` | theo `skill_palette.tres` | Cổng triệu hồi, tia chớp phóng kiếm, hạt tụ năng lượng và mảnh vỡ của Kiếm Vũ: vòng cổng và tia `rim`, lõi và hạt `core`, mảnh vỡ `rim` / `mid` (`art/materials/skill_blade_fx.tres`, độ sáng `brightness`); năng lượng chạy dọc lưỡi và mép vỡ lấy `core` (`art/materials/skill_ghost_sword.tres`, `charge_gain`)
| (bộ màu skill) `rim` / `core` | theo `skill_palette.tres` | Hào quang quanh kiếm Kiếm Vũ: viền sáng ngoài lưỡi `rim`, vệt năng lượng chạy dọc lưỡi `core` (`art/materials/skill_blade_aura.tres`, `halo_strength`, `flow_strength`); hai bóng mờ sau kiếm bay nhanh dùng màu của kiếm hồn, độ đục `rain_after_alpha` trong `skill_area_fx.gd`

## Thẻ bị động (VFX)

Hiệu ứng ngắn của các thẻ bị động (`systems/skill/passive/`): vật thể quanh Chỉ huy do `art/vfx/passive_props.gd` giữ, mỗi loại một file: mảnh băng `passive_shards.gd`, hồn `passive_souls.gd`, kiếm phép `passive_blades.gd`, hai cầu nguyên tố và hào quang `passive_orbs.gd`, linh kiếm cắm trên quân `passive_stuck_swords.gd`, đá bay quanh người `passive_stones.gd` (đều ở `art/vfx/`); hồ linh ở `art/vfx/spirit_fox.gd`. Kiếm khí của Phá Giáp Trảm là hai sóng Sword Wave của skill chủ động nối nhau (`play_sword_wave` trong `art/vfx/skill_fx_manager.gd`), không có màu riêng. Material `StandardMaterial3D` không đổ bóng, cộng sáng; chỉnh màu ở `albedo_color` của từng file.

Lớp buff, kích hoạt và trúng của cả 10 thẻ nằm ở `art/vfx/passive_card_fx.gd` (`PassiveCardFx`). Màu là `@export` trong nhóm Colours của script đó; hạt dùng chung pool `SkillSprites`.

| Tên | Màu | Dùng cho | Chỉnh ở |
|---|---|---|---|
| edge_color | `#FFEDB3` | Nấc trên HUD của Phá Giáp Trảm; kiếm khí, ánh kiếm và lúc trúng lấy màu của kiếm đang cầm (`slash_palette`) | `passive_card_fx.gd` |
| quake_color | `#D98038` | Ánh cạnh kiếm, vết nứt, vòng sóng và chớp dưới chân của Dư Chấn | `passive_card_fx.gd` |
| quake_dust_color | `#6B4D2E` | Bụi đất thấp của Dư Chấn | `passive_card_fx.gd` |
| rhythm_color | `#FFCC40` | Lưỡi kiếm, vòng báo nhịp, vòng ngực và vòng xung kích của Phản Nhịp | `passive_card_fx.gd` |
| rhythm_hot_color | `#FFF7D9` | Chớp trúng mạnh của Phản Nhịp | `passive_card_fx.gd` |
| frost_color | `#8CD9FF` | Ánh lạnh trên kiếm, vệt chém, tinh thể băng và vụ vỡ băng của Vòng Sương | `passive_card_fx.gd` |
| corpse_color | `#2673FF` | Hồ hỏa trên kiếm, vệt chém, vòng nổ và khói của Tịnh Hỏa | `passive_card_fx.gd` |
| corpse_hot_color | `#8CE0FF` | Tia chạy lên lưỡi kiếm, dấu ấn, năng lượng tụ lại và tâm nổ của Tịnh Hỏa | `passive_card_fx.gd` |
| streak_color | `#66CCFF` | Cú cắn của Hồ Linh Săn Mồi | `passive_card_fx.gd` |
| counter_color | `#FFEB99` | Dấu vỡ trên đầu quân bị khắc chế, chung cho các thẻ trừ Phản Nhịp | `passive_card_fx.gd` |
| soul_color | `#4DF2D1` | Vệt bay và vòng thu của Đoạt Hồn | `passive_card_fx.gd` |
| soul_core_color | `#D9FFFA` | Chớp khi thu linh hồn | `passive_card_fx.gd` |
| spell_color | `#B880FF` | Ánh kiếm, dấu lượt quanh chuôi, lõi lưỡi phép và chớp trúng của Đoạt Chú | `passive_card_fx.gd` |
| spell_deep_color | `#6B2ED9` | Viền lưỡi phép và tia khi trúng của Đoạt Chú | `passive_card_fx.gd` |
| charge_color | `#73B8FF` | Ánh kiếm, dấu nấc, đốm bay về chuôi, vòng đầy và đợt xả của Linh Kiếm Ấn | `passive_card_fx.gd` |
| resonance_physical_color | `#FFA640` | Ánh kiếm và vòng mở đầu của Nguyên Tố Cộng Hưởng (vật lý) | `passive_card_fx.gd` |
| resonance_magic_color | `#F266D9` | Ánh kiếm khi tung skill, vòng nổ cộng hưởng (phép) | `passive_card_fx.gd` |
| resonance_core_color | `#FFE0F5` | Lõi vụ nổ và ánh kiếm khi đang Cộng Hưởng | `passive_card_fx.gd` |
| cut_flash_color | `#8CFFE6` (sáng quá 1) | Ô skill trên HUD lóe khi Đoạt Hồn giảm hồi chiêu | `ui/hud/parts/skill_cell.gd` |

Shader dùng chung, chỉnh tham số trong material: `art/materials/passive_blade_glow.tres` (ánh sáng trên lưỡi kiếm), `passive_crack.tres` (vết nứt đất), `passive_cue_ring.tres` (vòng báo nhịp). Hit-stop và rung theo ba cấp ở `hit_stops`, `shakes`, `impact_gap` của `PassiveCardFx`.

Vật thể và lúc bung, mỗi material một shader cùng nhóm; texture chất liệu là `art/textures/passive_matter.png` (lửa, băng, tơ) và `passive_marks.png` (đá nứt, bụi sao, rune), sinh bằng `tools/vfx/make_passive_textures.py`:

| Material | Màu | Dùng cho | Shader |
|---|---|---|---|
| `passive_ice_shard` | `#1B5FA8` / `#7CCBF5` / `#F2FCFF` | Mảnh băng quanh người, tinh thể đếm lớp lạnh quanh quân và băng dựng dưới chân quân bị đóng băng của Vòng Sương | `passive_gem.gdshader` |
| `passive_magic_sword` | `#32108F` / `#9A55FF` / `#F1E2FF` | Ba kiếm phép của Đoạt Chú, cả lúc bay | `passive_gem.gdshader` |
| `passive_spirit_sword` | `#11408F` / `#5AA8FF` / `#EAF6FF` | Linh kiếm cắm trên quân của Linh Kiếm Ấn | `passive_gem.gdshader` |
| `passive_spirit_fox` | lông tối (phần khuất sáng, gốc đuôi) `#0C2C82`, lông `#2E8CFF`, lông sáng (hàm, má, ngực, bụng, trong tai, chóp đuôi) `#D8F4FF`, lông sẫm (chân, chóp tai, mí mắt, mũi) `#0A1955`, mắt `#FFDB6B`, viền `#9EE6FF` | Hồ linh một đuôi lớn, thân đặc, sáng dần khi sắp vồ, vồ xong cháy tan với mép màu lông sáng | `spirit_fox.gdshader` |
| `passive_soul_body` | `#04584A` / `#22D9AE` / `#E2FFF6` | Hồn của Đoạt Hồn | `passive_spirit.gdshader` |
| `passive_orb_physical` | `#5E1C04` / `#FF8A1F` / `#FFEDC2` | Cầu vật lý của Nguyên Tố Cộng Hưởng | `passive_orb.gdshader` |
| `passive_orb_magic` | `#3A0C6B` / `#C44DFF` / `#FBE4FF` | Cầu phép của Nguyên Tố Cộng Hưởng | `passive_orb.gdshader` |
| `passive_halo` | `#FF9A38` / `#D060FF` / `#FFEBF2` | Hào quang hai màu lúc Cộng Hưởng | `passive_halo.gdshader` |
| `passive_frost_ring` | `#E4F8FF` / `#4FB4F2` | Vòng tầm trên đất của Vòng Sương | `passive_ring.gdshader` |
| `passive_soul_ring` | `#C9FFEF` / `#1FC79E` | Vòng tầm trên đất của Đoạt Hồn | `passive_ring.gdshader` |
| `passive_parry_ring` | `#FFF6D0` / `#FFB52E` | Vòng sáng co lại trước đòn sắp chạm của Phản Nhịp | `passive_ring.gdshader` |
| `passive_shock` | Màu của từng thẻ | Sóng xung kích trên đất, chung cho mọi thẻ | `passive_ring.gdshader` |
| `passive_petal` | `#0D2FC4` / `#2F97FF` / `#DDF8FF` | Hoa lửa của Tịnh Hỏa | `passive_petal.gdshader` |
| `passive_parry_cut` | `#FFFDF0` / `#FFC23D` / `#B24A06` | Vết chém trả đòn của Phản Nhịp | `passive_cut.gdshader` |
| `passive_fox_cut` | `#F2FCFF` / `#4FAEFF` / `#1238A8` | Vết cắn của hồ linh | `passive_cut.gdshader` |
| `passive_parry_spark` | `#FFF7D1` / `#FFB833` / `#FF4208` | Tia lửa kim loại khi đỡ đòn của Phản Nhịp | `passive_parry_spark.gdshader` |
| `passive_spirit_cut` | `#EAF6FF` / `#5AA8FF` / `#11408F` | Vết chém chéo khi linh kiếm nổ của Linh Kiếm Ấn | `passive_cut.gdshader` |
| `passive_rock` | `#45362D` / `#77604B` / `#FF6312` / `#FFDB78` | Phiến đá nứt dung nham, đá vụn và đá bay quanh người của Dư Chấn | `passive_rock.gdshader` |
| `passive_trail_*` | Theo thẻ | Vệt sau hồ linh và hồn | `passive_trail.gdshader` |

## Số nổi (FBK-01)

| Tên | Hex | Dùng cho |
|---|---|---|
| dmg_normal | `#FFFFFF` → `#FFD64A` → `#FF8A1F` → `#FF3B1F` | Sát thương lên quân, đổi dần theo tổng đã gộp. Màu ở `art/materials/damage_number_ramp.tres`; sàn là một đòn đánh thường của Chỉ huy, đỏ hẳn ở 1600% đòn đó; trần, cỡ, độ phình và khoảng cách gộp là `@export` trong `art/vfx/damage_number_layer.gd` |
| dmg_resist | `#A0A0A0` | RESIST, IMMUNE |
| dmg_player | `#FF4A4A` | Chỉ huy nhận sát thương |
| heal | `#5BE37A` | Hồi máu |

## UI

| Tên | Hex | Dùng cho |
|---|---|---|
| ui_bg | `#1C1F26` | Nền panel tối, chữ trên nền sáng (nút, tab đang chọn, khung nội dung) |
| ui_bg_alt | `#2A2F3A` | Nền phụ, nền thanh tiến trình |
| ui_text | `#F2EFE6` | Chữ chính trên nền tối |
| ui_text_dim | `#A9A79F` | Chữ phụ trên nền tối, tab không được chọn |
| ui_accent | `#E8C25A` | Điểm nhấn (tiêu đề, số liệu nổi bật). Theme hiện chưa dùng |
| ui_alert_t1 | `#FF2D2D` | Cảnh báo T1 |
| ui_alert_t2 | `#FF9A2E` | Cảnh báo T2 |
| ui_alert_t3 | `#E8E05A` | Cảnh báo T3 |
| ui_error | `#FF6B57` | Chữ báo lỗi trong form (không dùng `ui_alert_t2`, màu đó dành cho cảnh báo T2) |
| ui_border | `#474D5A` | Viền mảnh của khung Vàng/Mithril, khung thanh boss và ô slot màn chọn thưởng |
| ui_badge_hover | `#FFDC73` | Nút "Sửa thành" trên HUD khi rê chuột (nền thường dùng `gold`) |
| ui_badge_pressed | `#DAA32B` | Nút "Sửa thành" trên HUD khi bấm |
| wood_words | `#F6EAD0`, tiêu đề nhóm `#F0B95A`, chữ phụ `#BDAA8B`; trên ván gỗ `#FFF3D6` viền `#1D100A` 7 px, tab đang chọn `#FFE08A` | Chữ màn Cài đặt trên bảng gỗ tối (`ui/screens/rough_wood_theme.tres`) |
| wood_controls | công tắc và thanh trượt đang bật `#D9973A`, rãnh `#0E0906`, núm sắt `#8E857B` | Công tắc và thanh trượt màn Cài đặt (`art/ui/chest/switch_*.svg`, `knob*.svg`, `rough_wood_theme.tres`) |
| wood_line | `#8A6540` 70% | Đường kẻ giữa các dòng Cài đặt |
| wheel_dim | `#090604` 80% | Nền tối sau vòng quay kỹ năng (`ui/hud/parts/boss_wheel.tscn`) |
| swap_dim | `#090604` 90% | Nền tối khi mua kỹ năng lúc đã đầy ô (`ui/hud/parts/skill_swap_screen.tscn`) |
| wheel_tongue | `#D9A441`, đinh `#A39A90` | Kim đồng chỉ thẻ của vòng quay (`boss_wheel_pointer.gd`) |
| wheel_line | giữa `#FFEDAD`, mép `#FFCC5C` mờ về 0 | Vạch sáng giữa dải thẻ của vòng quay (`boss_wheel.tscn`) |
| wheel_card_wood | `#6B6159` | Màu phủ lên gỗ của thẻ trên dải; viền là ảnh xám `art/ui/chest/wheel_rim.png` nhân màu bậc (`TierRing.color`), thanh dưới cùng màu (`boss_wheel_card.gd`) |
| wheel_swap_title | `#FFE196`, viền `#0E0906`; tên kỹ năng `#E8D8B7` | Câu hỏi thay kỹ năng, dòng hướng dẫn và tên dưới các icon, sau vòng quay và khi mua thẻ (`boss_wheel_swap.tscn`, `boss_wheel_swap.gd`) |
| gold_choice_ring | vàng `#D9941F`, vệt sáng `#FFF6C8`, viền sậm `#241205` | Viền vàng chạy quanh icon kỹ năng đang chờ bấm (`art/materials/gold_choice_ring.tres`) |
| wheel_words | `#FFE196`, dòng phụ `#E8D8B7`, viền `#0E0906` | Chữ dưới thẻ trúng (`boss_wheel.tscn`) |
| risen_shine | `#FFF5D1` 60% | Vệt sáng quét qua thẻ khi vừa xoay xong (`ui/screens/risen_cards.gd`) |
| card_tag_damage | `#9C3B22`, chữ trắng | Nhãn tag nhóm sát thương trên thẻ thưởng (`RewardTagDamage` trong `main_theme.tres`) |
| card_tag_control | `#2B5A8C`, chữ trắng | Nhãn tag nhóm khống chế (`RewardTagControl`) |
| card_tag_defence | `#2F6B45`, chữ trắng | Nhãn tag nhóm phòng thủ và Cường hóa (`RewardTagDefence`) |
| card_tag_support | `#6A4590`, chữ trắng | Nhãn tag nhóm hỗ trợ (`RewardTagSupport`) |
| card_damage_kind | Vật lý `#8A4A12`, Phép `#2F4F9E` | Chữ và icon loại sát thương dưới tên skill trên thẻ thưởng (`RewardDamagePhysical`, `RewardDamageMagic`) |
| ui_title_gold_light | `#FFEDB8` | Màu sáng của tiêu đề Cài đặt (`stone_light` trong `settings.tscn`) |

Nút và vùng nội dung dùng màu đá `struct_stone`, `struct_stone_light`, `env_dirt`, `struct_stone_dark` (mục Công trình, Môi trường) để đồng bộ với tường và tháp.

### Áp dụng trong theme

`ui/theme/main_theme.tres` là theme chung của project. `ui/theme/light_panel_theme.tres` gắn vào node cha của vùng nền sáng để chữ bên trong chuyển sang tối.

| Thành phần | Nền | Viền | Chữ |
|---|---|---|---|
| Nút thường (Button, OptionButton) | `struct_stone` | | `ui_bg` |
| Nút rê chuột | `struct_stone_light` | `struct_stone` | `ui_bg` |
| Nút nhấn | `env_dirt` | `struct_stone_dark` | `ui_bg` |
| Nút focus | | `ui_bg`, 3 px | `ui_bg` |
| Nút bị khóa | `struct_stone` 35% alpha | | `struct_stone_dark` |
| Tab đang chọn | `struct_stone` | | `ui_bg` |
| Tab không chọn | `ui_bg` | | `ui_text_dim` |
| Tab rê chuột | `struct_stone` 45% alpha | | `ui_text` |
| Khung nội dung tab | `struct_stone_light` | `struct_stone`, 4 px | `ui_bg` (qua `light_panel_theme`) |
| Label | | | `ui_text`; trong vùng sáng là `ui_bg` |
| PanelContainer | `ui_bg` 90% alpha | | |
| DialogPanel | `ui_bg` | `ui_bg_alt` | |
| ProgressBar | `ui_bg_alt`, phần đầy `ally_primary` | | `ui_text` |

Biến thể (Theme Type Variation) cho TV4 dùng khi cần:

| Biến thể | Kiểu gốc | Màu |
|---|---|---|
| EnemyBar | ProgressBar | phần đầy `enemy_primary` |
| BossBar | ProgressBar | phần đầy `enemy_boss` |
| AlertT1 | PanelContainer | nền `ui_bg` 92%, viền 3 px `ui_alert_t1` |
| AlertT2, AlertT3 | PanelContainer | tấm ván sồi `plank_normal.svg` (cùng ván nút của hộp Bỏ cuộc): T2 nhuộm `toast_plank_t2`, T3 nhuộm `toast_plank_t3` |
| DrawerPanel | PanelContainer | nền `env_bark`, viền `enemy_leather` |
| DimLabel | Label | `ui_text_dim`; trong vùng sáng là `struct_stone_dark` |
| ErrorLabel | Label | `ui_error` |
| FormCaption | Label | `ui_text_dim`, cỡ 22 (nhãn ô nhập trong form) |
| HudLabel | Label | `ui_text`, cỡ 20 |
| HudHint | Label | `ui_text_dim`, cỡ 16 (chữ phụ trên HUD) |
| Keycap | PanelContainer | nền `ui_bg_alt`, viền 2 px `ui_text`, bo 6 px (ô phím như [E]) |
| KeycapLabel | Label | `ui_text`, cỡ 20 (chữ trong Keycap) |
| SpeedToggle | Button | khi bật (`toggle_mode` pressed): nền `ui_accent`, viền 3 px `ui_text`, chữ `ui_bg` |
| RewardCard | Button | thẻ REWARD_PICK, bo 12 px, có bóng. Thường `#F1DEC3`, rê chuột `struct_stone_light` (bóng lớn hơn), nhấn `#E2C9A6`, xám (khóa) `#807A73`, đã chọn (`picked`) `struct_stone_light` với quầng `ui_accent` |
| RewardCard `@export` (khóa) | RewardCard | `lock_icon_size` 64x64, `lock_margin` 10 từ mép phải, 62 từ mép trên, `lock_tint` xám tro `#5E5A56` (icon `art/icons/lock_icon.png` bên phải, dưới dải tên loại, khi vàng chưa đủ) |
| RewardCardTitle, RewardCardLevel, RewardCardText | Label | `ui_bg`, cỡ 32 / 24 / 22 (tên, cấp, mô tả trên thẻ) |
| RewardFrameActive, RewardFramePassive, RewardFrameStat, RewardFrameMerge | Panel | chỉ viền 8 px theo loại thẻ: chủ động đỏ `#C72924`, bị động xanh lá `#2A7A3A`, chỉ số đen `#121214`, ghép `ui_card_merge` |
| RewardKindActive, RewardKindPassive, RewardKindStat, RewardKindMerge | PanelContainer | dải nhãn loại thẻ, chỉ ghi tên loại, bo 8 px, nền cùng màu viền khung thẻ (đỏ / xanh lá / đen), chữ `ui_text` |
| RewardKindLabel, RewardKindLabelLight | Label | chữ trên dải: `ui_bg` (dải vàng), `ui_text` (dải tím, xanh dương, xanh lá), cỡ 20; trên thẻ thưởng cỡ 28 |
| Viền icon skill theo bậc (thẻ thưởng, ô skill HUD, ô swap) | `art/materials/tier_ring.tres` (shader `art/shaders/tier_ring.gdshader`, gắn bằng `ui/tier_ring.gd`) | C xanh lam `#3F86E8`, B tím `#9A55D8`, A vàng `#E7B52C`, S cam `#F07A22`; vòng liền như vành nổi: sáng về phía trên phải x1.3 (`light_gain`, `light_dir`), trên x1.15 xuống dưới x0.72 (`top_gain`, `bottom_gain`), ngang vành tối x0.6 ở mép trong, sáng x1.25 ở giữa, x0.85 ở mép ngoài; bóng vành đổ lên hình bên trong 45% (`cast_*`); bóng đổ dưới vành đen 45% lệch xuống 0.03 (`shadow_*`); bề dày theo tỉ lệ kích thước icon (`inner_radius` 0.772, `outer_radius` 0.955, khung vuông `square_band` 0.225) |
| Hình thoi bậc bên phải icon thẻ thưởng | `ui/screens/tier_badge.gd` (`@export`), gradient viền và chữ `art/materials/tier_letter.tres`; cỡ ở `badge_ratio` của `RewardCard` | nền `#1C1F26` phủ trắng 16% ở đỉnh nhạt dần về đáy; viền và chữ cùng gradient từ màu bậc pha trắng 45% xuống màu bậc tối 40%; mọi bậc rộng 58% cạnh icon; viền dày 7% bề rộng; chữ lớn nhất còn nằm gọn trong viền, nghiêng 0.32; ánh trắng 50% loang 5% chiều cao chữ; quầng màu bậc quanh ô loang 5% / 12% / 20% / 28% bề rộng, đậm 15% / 30% / 45% / 60% cho C / B / A / S; bậc A và S có vệt trắng 50% quét chéo qua ô mỗi 2.5 s trong 0.6 s, tắt khi Reduced motion |
| Viên giá dưới thẻ thưởng | `@export` nhóm Price pill của `RewardCard` | nền `#1F140F` 92%, viền `#C99450`, giá đủ vàng `#FFD76A`, thiếu vàng `#FF8F80`, chữ cỡ 28, đồng vàng 32x32, cao 38; lóe x1.9 trong 0.4 s khi vừa đủ vàng |
| Thẻ thưởng chưa đủ vàng | `art/materials/card_grayscale.tres` (shader `card_grayscale.gdshader`) | cả thẻ chuyển đen trắng theo độ sáng từng phần (trọng số 0.2126 / 0.7152 / 0.0722), cắt theo góc bo 12 px; mặt thẻ giữ màu thường thay cho nền xám khóa |
| Neon tab ngăn kéo thưởng (đủ vàng mua một lá) | `@export` `neon_*` (`ui/screens/reward_drawer.gd`) | viền tab `#C99450` và mũi tên `#FFDB8A` phát sáng bằng chính màu của chúng: quầng 16 px, đậm 35% đến 80% theo nhịp 1.6 s, nét luôn pha trắng 25% và lên tới 75% ở đỉnh nhịp; Reduced motion thì đứng ở giữa nhịp |
| Bóng tối quanh viền tab ngăn kéo thưởng | `@export` `tab_shadow_*` (`ui/screens/reward_drawer.gd`) | đen 50% chia 3 lớp, rộng 14 px thu dần về 5.6 px, dưới viền và mũi tên tab, luôn có để tab tách khỏi nền đất |
| Chấm than đỏ cạnh mũi tên tab ngăn kéo thưởng (đủ vàng mua cả ba lá) | `@export` `alert_color`, `alert_mark_color`, `alert_center`, `alert_radius`, `alert_beat_*`, `alert_wave_*` (`ui/screens/reward_drawer.gd`) | nền `#D8262B`, dấu `#FFFFFF`, tâm (182, 24), bán kính 12; đập nhịp 1.2 s phồng tới x1.25 kèm vòng sóng cùng màu loang tới x2.3 rồi mờ; Reduced motion thì đứng yên |
| round_icon.tres (`art/materials/`) | ShaderMaterial | icon gợi ý công thức trên thẻ cắt tròn có viền: `ring_color` = `ui_text`, `ring_width` 0.08 (tỉ lệ bán kính); chỉnh ở material |
| skill_ring_progress.tres (`art/materials/`) | ShaderMaterial | ba cung tiến trình phủ lên icon skill ở thẻ ghép: nền trắng, viền đen, viền ngoài trắng; `fill_color` `#E8501A` (đỏ cam, hợp viền lửa của icon Bão Kiếm: #3A0814, #8E161E, #D2371A, #F06E14, #FAA822, #FCE67A) là màu duy nhất cho đốm và cung đã đầy; `glow_strength` 0.35 và `glow_width` 0.05 là quầng nhẹ quanh cung đã đầy; `ring_center` 0.881, `ring_width` 0.168, `gap_deg` 10, `outline_width` 0.02 (khớp viền icon 256 px) |
| RewardCard `@export` (gợi ý) | RewardCard | `hint_icon_size` 48x48 (icon tròn), `tip_icon_size` 48x48, `tip_dot_radius` 4, `tip_dot_gap` 6, `tip_dot_color` trắng (chấm trong tooltip), `merge_result_size` 104x104 (icon kết quả trên thẻ ghép), `merge_ingredient_size` 36x36 (giới hạn trên, tự thu nhỏ để hai nguyên liệu và dấu + vừa chiều cao icon lớn) |
| RewardCard `@export` (hiệu ứng ghép) | RewardCard | thời lượng (giây): `merge_shrink_time` 0.32, `merge_gather_time` 0.36, `merge_pop_time` 0.22, `merge_arrow_fade_time` 0.18, `merge_fly_time` 0.38, `merge_flash_time` 0.26, `merge_arc_time` 0.26 mỗi cung, `merge_hold_time` 0.12, `merge_blink_time` 0.52, `merge_settle_time` 0.38; cỡ và độ sáng: `merge_shrink_scale` 0.25, `merge_pop_scale` 2.3, `merge_dot_scale` 1.7, `merge_dot_radius` 7, `merge_dot_core_color` `#FCE67A` (lõi sáng của đốm), `merge_dot_core_scale` 0.55, `merge_dot_glow_scale` 2.6 (quầng, bội số bán kính), `merge_dot_glow_alpha` 0.55, `merge_dot_glow_steps` 8, `merge_fly_end_scale` 0.9, `merge_flash_brightness` 2.2, `merge_blink_count` 2, `merge_blink_alpha` 0.25, `merge_settle_scale` 1.18 |

Màu loại thẻ (khung, dải nhãn; chủ động và bị động trùng màu nhóm ô slot trên cùng màn):

| Tên | Hex | Dùng cho |
|---|---|---|
| ui_card_active | `#FFC83D` | Kỹ năng chủ động |
| ui_card_passive | `#7A4FA0` | Kỹ năng bị động |
| ui_card_stat | `#2F6FA8` | Chỉ số |
| ui_card_merge | `#276B43` | Thẻ ghép skill (chữ `ui_text` trên nền này tương phản khoảng 5.5) |

Ô nhập (LineEdit) dùng chung trong theme, không cần biến thể: nền `ui_bg_alt`, viền 2 px `ui_text_dim`, focus viền `ui_accent`, chữ `ui_text` cỡ 26, gợi ý (placeholder) `ui_text_dim` 60%.

## Xung đột màu

- **Áo choàng chỉ huy đỏ** (`ally_cape #CC2929`) gần với `danger #FF2D2D`, trái nguyên tắc "đỏ chỉ dùng cho telegraph". Hướng xử lý: đổi texture áo choàng sang xanh `ally_primary`, hoặc chấp nhận vì telegraph luôn có viền đậm và họa tiết (FBK-06). **Đã chốt (15/10): giữ áo choàng đỏ.**
- **Mắt quân thường vàng** (`enemy_glow_b #FFBB33`) gần với `gold #FFC83D`. Mắt rất nhỏ trên màn hình nên ít khả năng gây nhầm, chỉ cần để ý khi làm VFX rơi gold.
- **Vải quân địch đỏ thẫm** (`enemy_cloth #991F47`) khác hẳn `enemy_primary #7A4FA0`. Giữ `enemy_primary` tím cho aura và thanh máu để không lẫn với telegraph đỏ.

## Việc còn lại

- [x] Hút màu môi trường, công trình, nhân vật từ asset thật
- [x] Chốt xung đột áo choàng đỏ của chỉ huy
- [ ] Kiểm tra bằng ảnh đen trắng và công cụ giả lập mù màu
- [x] Đưa màu UI vào `ui/theme/` (xem mục Áp dụng trong theme)

## Số sát thương nổi

| Tên | Hex | Dùng cho |
|---|---|---|
| fbk_normal | `#FFFFFF` | Sát thương thường lên quân địch |
| fbk_resist | `#C8C8C8` | Kèm chữ RESIST hoặc IMMUNE (xám sáng để đọc được trên nền cỏ) |
| fbk_commander | `#E04545` | Sát thương chỉ huy nhận |
| fbk_heal | `#9CFF6A` | Số hồi máu "+n" |

## Boss Skeletal Centipede (VFX)

Đòn chém lưỡi liềm vẽ kiểu mực trắng đen: thân trắng, dải xám ở mép trong, viền mực đen. Màu đặt trong uniform của shader, chỉnh ở material.

| Tên | Hex | Dùng cho |
|---|---|---|
| boss_slash_core | `#FFFFFF` | Lớp sáng trên lưỡi, hạt sao `*` (`boss_blade_glow_core.tres`, `boss_star_particle.tres`) |
| boss_slash_band | `#B8B8B8` | Dải xám ở mép trong của vệt chém |
| boss_slash_ink | `#050505` | Viền mực của vệt, vết nứt, viền lớp sáng trên lưỡi (`boss_blade_glow_ink.tres`) và viền hạt sao |
| boss_roll_eye | `#FF2A2A` (alpha 0,45, cộng sáng) | Mắt sáng đỏ khi boss cuộn lại (`boss_roll_eye_glow.tres`), không viền |
| boss_roll_eye_halo | `#FF8C1F` (alpha 0,8, cộng sáng) | Quầng cam sáng sau mỗi mắt khi boss gầm, luôn quay về camera, hiện xuyên đầu để thấy được ở camera game (`boss_roll_eye_halo.tres`, chỉnh `falloff` cho độ mềm, kích thước ở `Halo` trong `centipede_fx.tscn`) |
| boss_roll_eye_spark | `#8C0005` | Hạt đỏ đậm bay ra từ mắt khi mắt sáng (`boss_roll_eye_particle.tres`) |
| boss_roll_body | `#A040FF` (`veil` và `rim` 0,12) | Lớp sáng tím trong suốt phủ cả thân khi boss bung ra (`boss_roll_body_glow.tres`), không viền. Hiện không dùng: lệch màu với các ngoại hình mới |
| commander_dodge_lines | `#FFFFFF` (alpha 0,8, cùng `boss_roll_speed_lines.tres`) | Nét tốc độ sau lưng chỉ huy từ chân tới đầu khi dodge hồi chiêu (`dodge_trail.gd`) |
| commander_foot_dust | `#ECD5A7` (`env_dirt` sáng hơn để nổi trên nền đất, alpha 0,8) | Bụi nhẹ dưới chân chỉ huy khi di chuyển (`foot_dust.gd`, `dust_color`) |
| boss_roll_line | `#FFFFFF` (alpha 0,8) | Nét tốc độ phía sau boss khi lăn (`boss_roll_speed_lines.tres`), không viền |
| boss_spit_core_hot | `#E4FF8A` | Ánh sáng nhạt ở đầu luồng phun độc (đầu color ramp lõi, `hot_color` trong `boss_spit_*.tres`) |
| boss_spit_core | `#3DCC1F` → `#1F8C14` | Lõi axit của luồng phun độc (color ramp node `Head/SpitEmitter/Core` trong `art/vfx/centipede_fx.tscn`), có ánh `#8CFF2E` ngay sau miệng |
| boss_spit_drop | `#5BD62A` | Giọt độc văng ra (color ramp node `Drops`) |
| boss_spit_smoke | `#2FB7A0` → `#1F6F5C` | Khói xanh ngọc bám theo luồng (color ramp node `Smoke`) |
| boss_spit_pool_core | `#1F8C14` (alpha 0,85) | Thân bãi độc trên sàn (`boss_spit_pool.tres`) |
| boss_spit_pool_rim | `#8CFF2E` (alpha 0,95) | Mép sáng quanh mỗi vũng độc |
| boss_spit_pool_bubble | `#E4FF8A` | Bọt sủi trong bãi độc |
| boss_core_neon | `#A040FF` | Lõi pha lê gắn trước xương ức khi giáp vỡ, nhịp sáng chậm (`neon_color` trong `boss_centipede_core.tres`) |
| boss_core_hot | `#EBD6FF` | Viền và mặt cạnh sáng của lõi khi bật sáng (`hot_color`) |
| boss_core_dull | `#3A2448` | Lõi tối xỉn khi giáp còn nguyên, có ánh tím rất nhẹ (`dull_color`, độ đậm ở `dull_inner`) |
| boss_core_enraged | `#FF2D2D` | Lõi khi boss nổi giận, sáng hơn (`enraged_color`) |
| boss_core_enraged_hot | `#FFC9B8` | Viền sáng của lõi khi nổi giận (`enraged_hot_color`) |

## Fox Commander (VFX)

Vết chém của 4 đòn combo (`art/vfx/fox_commander/fox_slash_trails.tscn`) là một dải hình trăng khuyết nằm phẳng trên vùng trúng đòn của kiếm, cao `MARK_HEIGHT` 0,5 m: một cung lùi vào `EDGE_INSET` 0,3 m so với mép tầm đánh (`sword_range`, mặc định 2,2 m, đổi theo kiếm), quét hết góc của đòn (90 độ cho cả ba đòn chém; cả vòng cho đòn xoay) theo chiều lưỡi kiếm đi, nên nhìn từ hướng nào cũng như nhau và khớp chỗ chém trúng. Phần thân sáng dày `body_depth` 0,95 m vào phía cáo, sau đó là đuôi mờ nhẹ (`tail_alpha` 0,35) kéo tới `band_depth` 1,6 m rồi tan dần, quầng sáng ngoài mép `glow_margin` 0,15 m, nhọn hai đầu theo `tip_power`. Vẽ như Sword Wave và lấy bộ màu của kiếm đang cầm (cùng palette `art/materials/palettes/` với Whirlwind và Sword Wave, `core`, `rim`, `band`, `shard`, `mid`, `tail`). Từng điểm sáng lên đúng lúc lưỡi kiếm (theo ribbon Blender) quét qua hướng đó; khi lưỡi kiếm qua hết, vệt mờ dần trong `trail_duration` 0,4 giây (`fox_slash_trails.gd`), kể cả khi đòn kế tiếp bắt đầu. Vệt nằm lại ngoài thế giới từ lúc bắt đầu chém, không chạy theo cáo. Hình dạng đặt trong `art/materials/fox_slash_trail.tres`. Khi bật "Giảm nhấp nháy", vệt bị ẩn hẳn (độ đục về 0 qua `fox_slash_trails.gd`), không đổi màu.

| Tên | Hex | Dùng cho |
|---|---|---|
| fox_trail_rim | `#4D6B8C` | Mép trong và đuôi vệt (`color_rim`) |
| fox_trail_mid | `#9EC7E6` | Thân vệt (`color_mid`) |
| fox_trail_bright | `#E0F2FF` | Phần sáng gần mép lưỡi (`color_bright`) |
| fox_trail_core | `#FFFFFF` | Lõi trắng ngay sau lưỡi kiếm (`color_core`) |

Khi tường đẩy camera góc thứ ba sát chỉ huy, model chỉ huy mờ dần bằng dither (shader `toon_dither.gdshader` trên `fox_material.tres` và `commander_material.tres`, độ đục ghi bằng `ChaseCameraFade`). Không phải màu; chỉnh ở `data/config/corridor_chase_camera.tres` (hành lang) và `data/config/hazard_chase_camera.tres` (phòng Hazard).

| Tên | Giá trị | Dùng cho |
|---|---|---|
| fox_fade_start_distance | 2,0 m | Khoảng cách camera tới tâm xoay từ đó chỉ huy bắt đầu mờ |
| fox_fade_end_distance | 1,0 m | Khoảng cách mà chỉ huy xuống độ đục tối thiểu |
| fox_fade_hide_distance | 0,6 m | Gần hơn khoảng này chỉ huy ẩn hẳn (từ độ đục tối thiểu ở 1,0 m xuống 0) |
| fox_fade_min_alpha | 0,3 | Độ đục khi mờ hết cỡ |
| fox_fade_time | 0,15 s | Thời gian đi từ rõ hẳn tới ẩn hẳn |
| camera_free_screen_offset | 0,6 | Chỉ huy được lệch trái tâm màn hình tối đa bao nhiêu phần nửa chiều rộng khi không có tường (rộng, camera bám như cũ; `free_screen_offset`) |
| camera_max_screen_offset | 0,15 | Mức lệch tối đa khi tường đã kéo camera sát (vị trí tự nhiên khoảng 0,13); mức cho phép co theo khoảng thoáng của camera nên camera bị kéo hết cỡ thì chỉ huy về giữa màn hình (`max_screen_offset`) |
| camera_shoulder_pull_power | 2,0 | Vai camera co theo `khoảng thoáng ^ số mũ` khi tường kéo camera sát, nên chỉ huy nhích đều về giữa màn hình (`shoulder_pull_power`) |
| camera_screen_offset_blend | 0,2 | Phần đầu của khoảng thoáng (từ 1 trở xuống) dùng để chuyển mượt từ mức rộng sang mức chặt (`screen_offset_blend`) |

## Bảng Update Log (main menu)

Màu chữ và nền của bảng nằm trong `ui/screens/update_log.tscn` (Inspector của node gốc `UpdateLog` và các StyleBox con); nút mở bảng nằm trong `ui/screens/main_menu.tscn`.

| Tên | Giá trị | Dùng cho |
|---|---|---|
| new_color | #3F7A2A | Tên mục New Feature và số in đậm trong mục (`UpdateLog.new_color`) |
| qol_color | #2F6585 | Tên mục QoL và số in đậm (`UpdateLog.qol_color`) |
| bug_color | #A2402A | Tên mục Bugs Fix và số in đậm (`UpdateLog.bug_color`) |
| gfx_color | #7E4C98 | Tên mục Graphic Quality và số in đậm (`UpdateLog.gfx_color`) |
| sub_text_color | #3A3528 | Chữ dòng ý phụ "+" (`UpdateLog.sub_text_color`) |
| band_style | #7A5232, độ đục 0,26 | Dải nền sau tên mục (`StyleBoxFlat_band`) |
| box_style | #7A5232, độ đục 0,10 | Ô nền chứa các ý của một mục (`StyleBoxFlat_box`) |
| dot_on / dot_off | #602B0B / #BF9F75 | Chấm trang đang xem / trang khác (`StyleBoxFlat_dot_on`, `StyleBoxFlat_dot_off`) |
| update_log_dim | #0C0D10, độ đục 0,66 | Nền tối sau bảng (node `Dim`) |
| update_log_foot | #FFF3D6, viền #120A06 dày 8 | Chữ đậm cỡ 28 trên đà gỗ dưới cùng (node `Skip`, `EscHint`) |
| update_button_bg | #1C1F26, độ đục 0,40 (rê chuột 0,60) | Nền trong mờ của nút UPDATE ở góc trên phải menu (`StyleBoxFlat_update_*` trong `main_menu.tscn`) |
| update_button_border | #F2EFE6, độ đục 0,35 (rê chuột 0,70) | Viền nút UPDATE |
| update_button_dot | #7FA05A | Chấm xanh trước chữ UPDATE |

## Nổ quân địch (Enemy Explosion VFX)

Hiệu ứng nổ cho Suicide Squad và Captain (`art/shaders/enemy_explosion.gdshader`, `art/materials/enemy_explosion.tres`, `art/materials/enemy_explosion_ember.tres`). Không dùng đỏ sau khi ngòi nổ kết thúc; bật "Giảm nhấp nháy" sẽ thay lõi trắng bằng `explosion_body`. Độ sáng chung chỉnh ở `brightness`, độ sáng khói tro (giữ khói sáng hơn sàn) ở `ash_brightness` trong `enemy_explosion.tres`.

| Tên | Hex | Dùng cho | File |
|---|---|---|---|
| explosion_core | `#FFFBE6` | Lõi sáng trắng ngà của tia chớp và khối nổ | `enemy_explosion.tres` (`core_color`) |
| explosion_body | `#FFE89A` | Thân khối nổ vàng nhạt (và màu thay thế khi bật Giảm nhấp nháy) | `enemy_explosion.tres` (`body_color`) |
| explosion_rim | `#FFD34D` | Viền sáng quanh mỗi khối nổ | `enemy_explosion.tres` (`rim_color`) |
| explosion_halo | `#FFB02E` | Quầng sáng hổ phách và hạt tàn lửa tròn | `enemy_explosion.tres` (`halo_color`), `enemy_explosion.tscn` (`Embers`) |
| explosion_ash | `#B7AA8A` | Khói tro nguội dần ở giai đoạn tan | `enemy_explosion.tres` (`ash_color`) |

## Dậm đất Bulwark (Boss Slam VFX)

Hiệu ứng dậm đất của Bulwark (`art/shaders/boss_slam.gdshader`, `art/materials/boss_slam.tres`, `art/materials/boss_slam_rock.tres`, khói 3D bằng `art/shaders/boss_slam_dust.gdshader` + `art/materials/boss_slam_dust.tres`; màu khói đặt trong gradient của nút `Dust`, không có màu trong material khói). Không dùng đỏ cảnh báo (vòng cảnh báo đỏ do game tự vẽ); mọi thứ trên sàn nằm trong bán kính R. Khi bật "Giảm nhấp nháy" hoặc vượt quá 3 tia lóe trắng mỗi giây thực, lõi sáng ở tâm chuyển sang `slam_crack_rim`.

| Tên | Hex | Dùng cho | File |
|---|---|---|---|
| slam_core | `#FFFBE6` | Ánh sáng ấm nhạt ngắn ở tâm va chạm (150 ms đầu) | `art/materials/boss_slam.tres` (`core_color`) |
| slam_crack_rim | `#3A3A3E` | Viền xám đậm của vết nứt (và màu thay thế khi giảm nhấp nháy) | `art/materials/boss_slam.tres` (`crack_rim_color`) |
| slam_crack_halo | `#0E0E10` | Quầng tối mờ quanh vết nứt | `art/materials/boss_slam.tres` (`crack_halo_color`) |
| slam_shockwave | `#EEF0F2` | Dải áp lực rộng trắng xám mờ và vệt gió | `art/materials/boss_slam.tres` (`shockwave_color`) |
| slam_dust | `#8E8C88` | Khói tro xám mới nổ lên (màu hạt đầu vòng đời, alpha vào - giữ - ra) | `art/vfx/boss_slam.tscn` (nút `Dust`, `color_ramp`, mốc đầu) |
| slam_dust_cool | `#6F6D6A` | Khói tro nguội dần (màu hạt cuối vòng đời) | `art/vfx/boss_slam.tscn` (nút `Dust`, `color_ramp`, mốc cuối) |
| slam_crack_stone | `#1A1A1C` | Lõi vết nứt đen than | `art/materials/boss_slam.tres` (`crack_stone_color`) |
| slam_rock | `#8F897B` | Mảnh đá văng không đổ bóng | `art/materials/boss_slam_rock.tres` (`rock_color`) |
## Màn hình menu (vẽ bằng code)

Màu vẽ tay trong các script menu, shop, pause và update log. Mỗi màu là một biến `@export` trong nhóm **Colours** của script, chỉnh được trong Inspector của node dùng script đó; riêng `pause_board_art.gd` chỉ có hàm static nên màu là `const` ở đầu file. Màu có độ đục tính lúc chạy (biển shop) chỉ lưu phần RGB.

| Script | Tên | Hex | Dùng cho |
|---|---|---|---|
| `castle_frame.gd` | beam_shadow | #281C18 | Dark outer band of the wooden beam |
| `castle_frame.gd` | beam_wood | #62432E | Main face of the wooden beam |
| `castle_frame.gd` | beam_highlight | #906747 | Lit top strip of the beam |
| `castle_frame.gd` | beam_lowlight | #493023 | Shaded bottom strip of the beam |
| `castle_frame.gd` | beam_grain | #543824 | Grain lines on the beam |
| `castle_frame.gd` | bracket_iron | #424044 | Iron bracket plate at the beam ends |
| `castle_frame.gd` | bracket_edge | #706962 | Lit lower edge of the iron bracket |
| `castle_frame.gd` | bolt_shadow | #252227 | Dark ring of the bracket bolts |
| `castle_frame.gd` | bolt_head | #988877 | Bracket bolt heads |
| `castle_frame.gd` | focus_border | #E2BF86 | Focus outline on the plank buttons |
| `pause_board_art.gd` | BORE_SOCKET | #2C211A | Dark socket ring around the chain hole |
| `pause_board_art.gd` | BORE_RIM | #756C59 | Worn iron rim of the chain hole |
| `pause_board_art.gd` | BORE_HOLE | #161615 | Black inside of the chain hole |
| `pause_board_art.gd` | CHAIN_SHADOW | #211E1B | Dark outline under the hanging chain |
| `pause_board_art.gd` | CHAIN_LINK | #756E63 | Iron body of the hanging chain |
| `pause_board_art.gd` | CHAIN_SHINE | #B8AFA1 | Light glint on the lower chain links |
| `pause_board_art.gd` | BORE_SHINE | #8B7963 | Lit lower edge of the chain hole |
| `pause_board_art.gd` | PLANK_SIDE | #1D110A | Dark side face of a plaque plank |
| `pause_board_art.gd` | INK | #120A06 | Gaps, outlines and shaded edges of a plank |
| `pause_board_art.gd` | EDGE_LIGHT | #FFE6C4 | Plank edges towards the light |
| `pause_board_art.gd` | LAMP | #FFC56B | Light behind the chosen plank |
| `pause_plank_button.gd` | wood / wood_lit | #C7BDB3 / sáng 125% | Wood of a plank at rest and when chosen |
| `pause_plank_button.gd` | metal / metal_lit | #867E76 / #D9A548 | Iron bands at rest and when chosen |
| `pause_plank_button.gd` | play_ink | #FFF6CF | Caption colour on the play plank |
| `pause_plank_button.gd` | caption_ink | #FFFDF6 | Caption colour on the other planks |
| `pause_plank_button.gd` | stamp_ink | #211810 | Burnt-in symbol stamp |
| `pause_plank_button.gd` | caption_shadow | #201710, độ đục 0,72 | Soft shadow outline under the caption |
| `pause_plank_button.gd` | caption_outline | #201710 | Outline around the caption |
| `update_log_paper.gd` | ink | #543A27 | Title ink; the update log sets it per entry type |
| `update_log_paper.gd` | sheet_shadow | #291B16, độ đục 0,67 | Shadow under the paper sheet |
| `update_log_paper.gd` | paper_read | #B5AA94 | Paper colour once the entry has been read |
| `update_log_paper.gd` | paper_unread | #E4C697 | Paper colour while the entry is unread |
| `update_log_paper.gd` | paper_border | #A18760 | Thin inner border on the paper |
| `update_log_paper.gd` | highlight_border | #7E592F | Thicker border while the paper is highlighted |
| `update_log_paper.gd` | ink_read | #504942 | Title ink once the entry has been read |
| `update_log_paper.gd` | rule_line | #A68B63 | Rule line under the title |
| `update_log_paper.gd` | body_ink | #473C31 | Description text |
| `update_log_paper.gd` | seal_wax | #875541 | Wax seal disc |
| `update_log_paper.gd` | seal_ring | #CD9970 | Ring pressed into the wax seal |
| `update_log_paper.gd` | seal_text | #F0C39A | Stamp letters on the wax seal |
| `update_log_paper.gd` | pin_shadow | #725437 | Dark base of the pin holding the paper |
| `update_log_paper.gd` | pin_head | #CEB37D | Brass head of the pin |
| `update_log_paper.gd` | unread_badge | #BD3133 | Red unread badge |
| `update_log_notices.gd` | ink | #4D3428 | Ink for notice headings, portraits and route lines |
| `update_log_notices.gd` | plank_tint | #9E8F82 | Colour over the rough planks of the board |
| `update_log_notices.gd` | plank_gap | #120A06 | Dark gaps between the planks |
| `update_log_notices.gd` | rivet | #615A53 | Iron rivets at both ends of each plank |
| `update_log_notices.gd` | paper_shadow | #301E16, độ đục 0,67 | Shadow under each notice |
| `update_log_notices.gd` | wanted_paper | #D9B985 | Wanted poster paper and its tape strips |
| `update_log_notices.gd` | patrol_paper | #E3CDA5 | Patrol notice paper |
| `update_log_notices.gd` | paper_border | #957345 | Inner border on each notice |
| `update_log_notices.gd` | portrait_frame | #AE9872 | Frame around the wanted portrait |
| `update_log_notices.gd` | text_lines | #92734F | Scribbled text lines at the bottom of a notice |
| `update_log_notices.gd` | seal_wax | #884D38 | Wax seal disc |
| `update_log_notices.gd` | seal_ring | #B47A51 | Ring pressed into the wax seal |
| `update_log_notices.gd` | pin_shadow | #514335 | Dark base of the pin at the top |
| `update_log_notices.gd` | pin_head | #BBA17D | Head of the pin at the top |
| `update_log_button.gd` | gold_active | #FFE1A3 | Icon colour when hovered or focused |
| `update_log_button.gd` | gold_idle | #DFBD7F | Icon colour when idle |
| `update_log_button.gd` | badge_rim | #6B201C | Dark ring around the unread badge |
| `update_log_button.gd` | badge_fill | #C63335 | Red unread badge |
| `shop_table.gd` | plank_seam | #493020 | Seams between table planks |
| `shop_table.gd` | table_shadow | #2C1C16, độ đục 0,69 | Shadow under the table front |
| `shop_table.gd` | front_board | #AE855F | Tint of the table front board |
| `shop_table.gd` | lip_highlight | #D3A16F | Lit front lip of the table top |
| `shop_table.gd` | base_edge | #41281B | Dark bottom edge of the table front |
| `shop_table.gd` | strap_iron | #554940 | Iron straps on the table front |
| `shop_table.gd` | strap_edge | #9E8870 | Lit edge of the iron straps |
| `shop_table.gd` | rivet_shadow | #302722 | Dark base of strap rivets |
| `shop_table.gd` | rivet_head | #B8A38A | Strap rivet heads |
| `shop_counter_sign.gd` | rim_tint | #80614A | Tint over the oak texture on the sign rim |
| `shop_counter_sign.gd` | rim_outline | #3B2414 | Dark outer outline of the sign rim |
| `shop_counter_sign.gd` | rim_highlight | #C99E5E | Light inner line of the sign rim |
| `shop_counter_sign.gd` | hanger_wire | #423326 | Wire from the hook to the sign eye |
| `shop_counter_sign.gd` | hanger_eye | #C2965C | Brass eye the sign hangs from |
| `shop_counter_sign.gd` | hook_shank | #948A7D | Iron hook shank |
| `shop_counter_sign.gd` | hook_head_shadow | #2E2926 | Dark base of the hook head |
| `shop_counter_sign.gd` | hook_head | #BFB59C | Hook head |
| `shop_page_arrow.gd` | edge_color | #463021 | Dark outline of the arrow |
| `shop_page_arrow.gd` | brass_idle | #C9934D | Arrow body when idle |
| `shop_page_arrow.gd` | bevel_idle | #FFE2A1 | Arrow bevel highlight when idle |
| `shop_page_arrow.gd` | brass_disabled | #88684A | Arrow body when disabled |
| `shop_page_arrow.gd` | bevel_disabled | #A68A67 | Arrow bevel when disabled |
| `shop_page_arrow.gd` | brass_hover | #E4AC59 | Arrow body when hovered or focused |
| `shop_page_arrow.gd` | bevel_hover | #FFF1C8 | Arrow bevel when hovered or focused |
| `shop_crate_preview.gd` | crate_wood | #BB9468 | Main crate planks |
| `shop_crate_preview.gd` | crate_rim | #FFDDA3 | Light rim planks of the crate |
| `shop_crate_preview.gd` | crate_dark | #86613E | Dark inner planks of the crate |
| `shop_crate_preview.gd` | label_text | #FFF1CB | Item name labels |
| `shop_crate_preview.gd` | button_fill | #543B2A | Page button background |
| `shop_crate_preview.gd` | button_border | #C5A470 | Page button border |
| `shop_crate_preview.gd` | coin_metal | #B67E32 | Metal of the coin models |
| `shop_close_button.gd` | drop_shadow | #211711 | Drop shadow under the button |
| `shop_close_button.gd` | rim_active | #C7A06A | Outer ring when hovered or focused |
| `shop_close_button.gd` | rim_idle | #92714D | Outer ring when idle |
| `shop_close_button.gd` | face_active | #735243 | Inner disc when hovered or focused |
| `shop_close_button.gd` | face_idle | #483B33 | Inner disc when idle |
| `shop_close_button.gd` | cross_mark | #FFEBBC | The X mark |
| `shop_mystery_traveller.gd` | ground_shadow | #211916, độ đục 0,53 | Shadow on the ground under the traveller |
| `shop_mystery_traveller.gd` | cloak_color | #171518 | Traveller cloak |
| `shop_mystery_traveller.gd` | hood_shadow | #09090B | Dark inside of the hood |
| `shop_mystery_traveller.gd` | hood_fold | #3A3031 | Fold line on the hood |
| `shop_mystery_traveller.gd` | cloak_fold | #2D272A | Fold line on the cloak |
| `market_stall_button.gd` | focus_outline | #795018 | Dark outer focus outline |
| `market_stall_button.gd` | focus_glow | #FFDA60 | Bright inner focus outline |
| `main_menu.gd` | room_ambient | #A1A6B4 | Ambient light in the menu room behind the main menu |
| `menu_room_text_button.gd` | caption_outline | #0B0906, độ đục 0,75 | Outline around the 3D caption |
| `menu_room_text_button.gd` | selected_tint | #FFCC55 | Caption tint while selected |
| `loading_spinner.gd` | dot_color | #4A443D | Dots of the run handoff spinner (same value in `export_templates/game_web.html`) |

## Vật liệu hiệu ứng dựng bằng code (nạp từ `.tres` để warm-up shader trên Web vẽ đúng tổ hợp)

Mỗi file là một `StandardMaterial3D`; màu động (theo `@export`, cài đặt Reduce flashing hay từng đơn vị) vẫn do code gán lên bản sao. Chỉ chỉnh ở đây các thuộc tính cố định (không bóng, trong suốt, cộng màu, billboard).

| Tên | Dùng cho | File |
|---|---|---|
| bomb_glow | Quầng đỏ trên quả bom của Suicide Squad / Captain khi ngòi cháy (màu `glow_color` ở `bomb_model.gd`) | `art/materials/bomb_glow.tres` |
| knight_glow | Quầng vàng (cộng màu) trên giáp Knight khi bất khả xâm phạm (màu `glow_color` ở `knight_model.gd`) | `art/materials/knight_glow.tres` |
| undead_bone | Xương xanh quay quanh Undead lúc chờ hồi sinh (màu `bone_color` ở `undead_model.gd`) | `art/materials/undead_bone.tres` |
| undead_ring | Vòng xanh trên đất dưới Undead lúc chờ hồi sinh (màu `ring_color`) | `art/materials/undead_ring.tres` |
| boss_core_sphere | Quả cầu lõi của boss khi không có lõi riêng (màu phát sáng do `boss_fx_manager.gd` gán) | `art/materials/boss_core_sphere.tres` |
| boss_armor_plate | Mảnh giáp văng ra khi boss vỡ giáp: màu `#6E6A64`, kim loại 0,6, nhám 0,5 | `art/materials/boss_armor_plate.tres` |
| boss_steam_puff | Hơi nước của boss (hạt billboard, cắt dither; ảnh khói vẽ bằng code) | `art/materials/boss_steam_puff.tres` |
| energy_orb_spark | Tia lửa nhỏ quanh quả cầu trạm hồi máu (cộng màu, billboard) | `art/materials/energy_orb_spark.tres` |
| skill_fx_particle | Hạt và tia lửa của kỹ năng (màu theo hạt) | `art/materials/skill_fx_particle.tres` |
| thunder_sword_chain | Tia sét Chain Lightning nhảy từ quái này sang quái kia (màu `thunder_sword_*`) | `art/materials/thunder_sword_chain.tres` |
| thunder_sword_shock | Sóng xung kích rồng sét phóng ra ở mỗi nhát chém (màu `thunder_sword_*`) | `art/materials/thunder_sword_shock.tres` |
| weapon_frost_tint | Lớp băng trong phủ trên đơn vị bị Frost làm chậm (shader `weapon_frost_cover`, màu `frost_cover_*`) | `art/materials/weapon_frost_tint.tres` |
| weapon_heat_tint | `#FF330F` 40% alpha, lớp phủ đỏ trên đơn vị bị hố lửa của Pháo Laser làm chậm | `art/materials/weapon_heat_tint.tres` |
| weapon_particle_alpha | Sương Frost (hạt billboard tròn mép mềm, pha màu thường) | `art/materials/weapon_particle_alpha.tres` |
| weapon_particle_add | Lửa Burn (hạt billboard, cộng màu) | `art/materials/weapon_particle_add.tres` |
| projectile_fallback | Hộp đỏ `#E64D33` thay thế khi đạn không có model | `art/materials/projectile_fallback.tres` |
| range_ring | Vòng tầm bắn của tháp, vẽ xuyên tường (màu `color` / `blocked_color` ở `range_ring.gd`) | `art/materials/range_ring.tres` |
| range_ring_ghost | Bóng mờ của tháp sắp xây (màu `ghost_color` / `ghost_blocked_color`) | `art/materials/range_ring_ghost.tres` |
| all_range_ring | Vòng tầm của mọi tháp khi giữ phím hiện tầm (Shift), `#FFFFFF` 45% alpha, nhạt hơn vòng hover vì nhiều vòng chồng nhau (`ring_color` ở `all_range_rings.gd`) | `art/materials/range_ring.tres` |

## Thẻ bài wave

Màu của thẻ trong bộ bài wave (`art/cards/looks/*.tres`, dùng ở `art/cards/flip_card.gd`). Họa tiết vẽ bằng `art/shaders/card_pattern.gdshader` theo màu nét và màu nhấn.

| Thẻ | Nền | Viền, bảng tên | Nét họa tiết | Nhấn | Chữ tên | Chữ số lượng, hiệu ứng |
|---|---|---|---|---|---|---|
| Quân thường | `#EDDBB2` | `#6B4526` | `#6B4526` (80%) | `#B88038` | `#332114` | `#99261A` |
| Boss | `#E6CCA8` | `#801714` | `#2E292B` (90%) | `#A81A1A` | `#400F0D` | `#A81A1A` |
| Nguyền rủa | `#2B1A38` | `#6B3899` | `#8C59BF` (80%) | `#C78CFF` | `#EBD9FF` | `#D9A6FF` |
| Mặt sau | `#38241A` | `#C7994C` | `#C7994C` (70%) | `#D1A152` | | |

Xấp bài wave trên HUD (`ui/hud/parts/wave_deck.gd`, nhóm `Colours` trong Inspector). Lá úp trong xấp và viền danh sách dùng màu mặt sau ở trên; hàng trong danh sách dùng màu của loại thẻ.

| Tên | Hex | Dùng cho |
|---|---|---|
| wave_deck_dot | `#6FF2FF` | Đốm sáng neon bay từ thẻ vào xấp, và màu nháy của xấp khi nhận thẻ (lõi đốm trắng) |
| wave_deck_count | `#D1A152` | Số thẻ trên xấp (cùng màu nhấn của mặt sau) |
| wave_deck_count_outline | `#1A0F0A` | Viền chữ của số trên xấp |
| wave_deck_title | `#F2E2C2` | Chữ "Wave N" phía trên hàng thẻ khi rút |
| wave_deck_title_outline | `#140D0A` | Viền chữ "Wave N" |
| wave_deck_list | `#21170F` (94%) | Nền danh sách thả xuống khi rê chuột vào xấp |

## Thời tiết

Màu nền của từng kiểu thời tiết (`docs/update1/weather/design_weather.md`). Ánh sáng, sương và màu trời của từng kiểu nằm trong `art/weather/profiles/*.tres`, lấy theo các màu này. Đỏ trăng máu là màu nền; telegraph vẫn phải nổi hơn.

| Kiểu | Hex | Dùng cho |
|---|---|---|
| weather_rain | `#7D8A99` | Ánh sáng xanh xám, sương và vệt mưa |
| weather_tornado | `#C79C5E` | Lốc cát, `art/weather/hazards/tornado_sand_*.tres` |
| weather_blood_aura | viền `#FF0A1A`, giữa `#4D0008`, lõi `#050003` | Lửa đỏ đen sau lưng quân và vòng lửa dưới chân dưới trăng máu: `art/weather/hazards/blood_aura.tres` và `blood_aura_ring.tres` (màu, độ sáng `glow`, cỡ `size_mult`) |
| weather_fog | `#C9CED1` | Ánh sáng trắng sữa, màu sương |
| weather_sandstorm | `#B8925A` | Cảnh vàng nâu, bụi bay |
| weather_blood_moon | `#9E2B2B` | Đèn đỏ, trăng và trời |

## HUD trong run (Update 1)

Màu của HUD chính. Màu theme chỉnh trong `ui/theme/main_theme.tres`; màu còn lại là `@export` trên script của từng phần (`ui/hud/parts/`).

| Tên | Hex | Dùng cho | Chỉnh ở |
|---|---|---|---|
| lvup_neon | `#FFD76A` | Vòng sáng quanh avatar khi lên cấp | theme `HudAvatar` |
| pulse_glow | `#FFD76A` | Quầng nháy của khối số wave | theme `HudWave` |
| wave_skull_normal | `#FFFFFF` | Đầu lâu wave thường | `wave_counter.gd` |
| wave_skull_boss | `#E5484D` trong script, `.tscn` đè thành `#FFFFFF` | Đầu lâu ở wave boss (icon đã có màu riêng) | `wave_counter.tscn` |
| wave_progress | vạch `#FCE3BC`, lòng `#1F1815`, phần đầy `#E8C25A` (nửa trên sáng hơn 25%) | Thanh tiến độ của màn chiến dịch, thay số wave | `wave_progress.gd` |
| wave_progress_boss | `#E5484D` | Thanh tiến độ sau khi bị nhiễu, lúc boss ẩn xuất hiện | `wave_progress.gd` |
| wave_progress_noise | `#8CFFE6` | Mảnh nhiễu trên thanh tiến độ lúc boss ẩn tới | `wave_progress.gd` |
| wave_clock_combat | `#FFFFFF` | Đồng hồ wave lúc chiến đấu | `wave_clock.gd` |
| wave_clock_prep | `#E8C25A` | Đồng hồ wave trong PREP | `wave_clock.gd` |
| wave_clock_warning | `#E5484D` | Đồng hồ wave trong khoảng cảnh báo, cùng màu viền đỏ | `wave_clock.gd` |
| wave_clock_icon | theo màu đồng hồ | Icon đồng hồ (ảnh trắng, tô bằng ba màu trên) | `wave_clock.gd` |
| commander_hp | `#B3261E` | Màu dự phòng của thanh HP chỉ huy khi không có texture (đang lấy từ texture) | `hp_bar.gd` |
| fortress_hp | texture | Thanh HP Thành (màu nằm trong texture) | `fortress_bar.tscn` |
| hp_trail | `#FFFFFF`, độ đục 0,4 | Lớp trắng trượt khi mất máu | hai thanh HP |
| hp_end_icon | `#FFFFFF` | Icon dấu cộng và icon thành ở cuối hai thanh HP, luôn trắng | `ui/hud/parts/hp_icon_white.gdshader` (`icon_color`) |
| hp_low_border | `#E5484D` | Viền thanh khi thấp máu | hai thanh HP |
| low_hp_vignette | `#E50505`, độ đục 0,8 (nháy xuống 0,15, chu kỳ 0,7 s) | Quầng đỏ quanh mép màn hình khi chỉ huy thấp máu, phủ từ 60% bán kính | `low_hp_vignette.gd` (`edge_color`, `inner`, `outer`, `faint_alpha`, `blink_period`) |
| hud_gold_frame | `#C99A3D` | Khung vàng của avatar, ô level, ô skill | các phần HUD |
| hud_xp | `#E8B04A` | Màu dự phòng của vòng XP khi không có texture (đang lấy từ texture) | `xp_bar.gd` |
| hud_back | `#0D0F13`, độ đục 0,77 | Nền các khối HUD | các phần HUD |
| toast_orange | `#F59A3F` | Viền và dấu của banner nhắc việc (prompt) | `alert_layer.gd` |
| toast_plank_t2 | nhân `(0.62, 0.34, 0.27)` lên ván sồi | Ván toast cần chú ý (T2), nhuộm đỏ sẫm để chữ kem nổi (tương phản khoảng 8:1) | `alert_layer.tscn` (`toast_orange`) |
| toast_plank_t3 | nhân `(0.42, 0.34, 0.29)` lên ván sồi | Ván toast tin thường (T3), sồi sẫm (tương phản khoảng 10:1) | `alert_layer.tscn` (`toast_yellow`) |
| toast_mark | `#FFF7D5` | Dấu cảnh báo / dấu tin trên ván toast | `AlertLayer.toast_mark` |
| wheel_back | `#1C1F26`, độ đục 0,86; ô hỏng 0,55; hub `#12141A` | Nền vòng chọn vũ khí (cùng màu vòng chọn slot) | `weapon_wheel.gd` |
| wheel_hover | `#453821`; viền ô đang rê `#E8C25A`, viền vòng `#474D5A` | Ô đang rê trong vòng chọn | `weapon_wheel.gd` |
| slot_wheel_cell_locked | `#121419` 62%; rê chuột `#2B2E38` 75% | Ô khóa trong vòng chọn slot | `SlotWheel.cell_locked`, `cell_locked_hover` (`ui/world/slot_wheel.gd`) |
| slot_wheel_reason | `#F2B89E` 90% | Dòng lý do khóa dưới ổ khóa | `SlotWheel.reason_colour` |
| slot_wheel_prompt_outline | `#14171C` | Viền chữ của nhãn phím vòng chọn slot | `SlotWheelPrompt.outline_colour` |
| wheel_durability | `#F2EFE6`, còn ≤ 30% đổi `#E5484D`, rãnh đen độ đục 0,55 | Thanh độ bền trong vòng chọn vũ khí | `weapon_wheel.gd` (`bar_*`) |
| tower_hp | `#4CBB40`, rãnh `#2A2F3A` | Thanh HP trên đầu trụ | `TowerBarLayer.fill_color`, `back_color`, `bar_size`, `head_height` (`ui/hud/parts/tower_bar_layer.gd`) |
| skill_wedge | `#0D0F13`, độ đục 0,72 | Quạt hồi chiêu trên ô skill và ô đổi vũ khí | `cooldown_sweep.gd` |
| skill_cell_name | `#FFFFFF`, viền `#000000` độ đục 0,85 dày 4, cỡ 11 | Tên skill đè lên ô skill khi skill chưa có icon | `SkillCell.name_color`, `name_outline_color`, `name_outline_size`, `name_font_size` (`ui/hud/parts/skill_cell.gd`) |
| wheel_text | `#F2EFE6`, viền `#1C1F26` | Chữ trong vòng chọn | `weapon_wheel.gd` |
| toast_text | `#FFFBE8` Be Vietnam Pro SemiBold, viền `#170A04` dày 6 (dòng phụ 5) | Chữ trên ván toast | `alert_layer.tscn` |
| toast_banner | `#E5484D` | Viền và dấu của banner, trên nền nâu wave plate (chữ phụ `#FA8C8C`) | `alert_layer.tscn` |
| emg_dot | `#F2EFE6`, viền `#0F1116` | Chấm lượt sửa dưới nút sửa thành | `emergency_repair.gd` (`dot_color`, `dot_outline_color`) |
| emg_fan | `#000000`, độ đục 0,65 | Quạt hồi chiêu của nút sửa thành | `emergency_repair.gd` (`fan_color`) |
| emg_flash | `#E8C25A` | Vòng lóe khi được thêm lượt hoặc hồi xong | `emergency_repair.gd` (`flash_color`) |
| emg_spent | `#E5484D` | Số Mithril đã tốn bay lên | `emergency_repair.gd` (`spent_color`) |
| speed_text | `#F2EFE6` (rê `#FFFFFF`, khóa độ đục 0,5), viền `#0F1116` | Ký hiệu trên nút tua | `speed_buttons.tscn` |
| boss_bar_groove | `#0D0F13`, độ đục 0,92 | Rãnh thanh máu boss | `boss_bar.tscn` |
| boss_bar_armor | `#A9A79F` | Lớp giáp phủ thanh máu boss | `boss_bar.tscn` |
| boss_bar_frame | viền `#0D0D0F`; cuồng nộ viền `#9E1C24`, sáng `#E6292E` | Khung bo góc của thanh máu boss | `boss_bar.tscn` (`calm`, `enraged`) |
| boss_bar_core | `#C8282E` | Lõi máu của boss | `boss_bar.tscn` (`core`) |
| hp_bar_border | `#0D0D0F`, dày 1,5 px | Viền đen của thanh HP hero và Fortress | `hp_bar.gd` (`border_color`) |
| hud_plate | `#3F342C` nền, `#F7E4BF` viền | Nền ô nút tua, nút thoát Hazard (kiểu ô wave) | `hud_plate.png` |
| status_plate | `#3F342C` nền độ đục 0,92, `#F7E4BF` viền | Tấm nền góc trên trái (avatar, HP, tiền, sửa thành) | `status_plate.gd` (`fill_color`, `rim_color`) |
| status_guard | nền `#3F342C` 92%, viền và chữ `#F7E4BF` (cùng `status_plate`) | Ô buff khi chỉ huy ở trong thành: thành nhận ít sát thương hơn | `ui/hud/parts/status_row.tscn` (`chip`, `GuardText`) |
| ally_portrait | nền `#3F342C` độ đục 0,92, viền `#F7E4BF` (cùng `status_plate`), máu `#4FD07A`, máu thấp `#FF4A3D`, rãnh `#0B2816`, tim `#FF5A5A`, viền cấp `#E2B56A`, gục xám `#59595F` | Tấm đồng minh dưới tấm của Cáo | `@export` của `ui/hud/parts/ally_portrait.gd` |
| ally_button | Giữ vị trí nền `#18120E`, Tự động nền `#FFC83D`, Nghỉ nền `#6BC799`; vòng giữ avatar `#FFC83D` | Nút trạng thái trên tấm đồng minh | `StyleBoxFlat` và `mode_styles` trong `ui/hud/parts/ally_portrait.tscn`, `mode_words`, `hold_color` của `ally_portrait.gd` |
| ally_plate | máu `#82F09E` xuống `#299E52`, rãnh `#0B2816`, viền cấp `#E2B56A`, nền cấp `#12111A` | Thanh máu và cấp trên đầu đồng minh | `ui/hud/parts/plate/ally_plate.tscn` (`Hp`), `@export` của `ally_plate.gd` |
| ally_gain | số tăng `#8DFF9E`; ô mở kỹ năng nền `#FFC83D`, viền `#FFF3C4`, chữ `#1D100A` | Dòng nâng cấp ở Sạp Đồng minh | `TownStallRow.gain_color`, `StyleBoxFlat` `unlock` trong `town_stall_row.tscn` |
| ally_zone | `#73F299` đục 70%, chỗ không đứng được `#FF2D2D` | Vòng vùng đứng, vòng nhỏ và mũi tên chỗ đặt chân khi chọn vị trí đồng minh; vòng dưới chân đồng minh cùng màu | `AllySquad.zone_color` (`systems/ally/ally_squad.gd`), `blocked_color` của `ui/world/foot_marker.gd`, `calm_color` của `GuardRing` trong `entities/ally/ally_hero.tscn` |
| ally_tavern | ánh sáng khi hero hiện ra và biến mất `#FFAD3D`, vòng lan `#FFB342`, đèn `#FFCC6B`; thiếu tiền `#FF6A57`; sáng quanh bảng chiêu mộ `#FFB847`, biển tên nền `#FFC83D`, ô danh vọng nền `#3F342C` | Hero đứng trong quán, bảng chiêu mộ và ô danh vọng | `art/materials/hero_arrival_beam.tres`, `hero_arrival.tres`; `levels/menu_room/hero_arrival.tscn`; `short_color` của `ui/screens/ally_screen.gd`; `art/materials/recruit_board_glow.tres`, `StyleBoxFlat` `board_tag`, `purse` trong `ally_screen.tscn` |
| ally_list | bảng nền `#3F342C`, viền `#F7E4BF`; mục đang mở viền `#FFC83D`, thẻ Trong đội `#FFC83D`; ngũ giác chỉ số nền `#1C1612`, hình `#E2B56A` đục 50%, viền `#FFC83D` | Danh sách và bảng thông tin đồng minh ở quán rượu | `ui/screens/parts/ally_row.tscn`, `ally_info.tscn`, `ally_skill_row.tscn`, `@export` của `stat_pentagon.gd` |
| ally_poster | giấy `#D6B880`, viền `#603E22`, bóng `#140E0E`, dấu hỏi `#FFCE5C`; mép cháy `#FF8C1F`, chỗ xém `#120905`, lửa `#FFDB73` tới `#CC290A`, đèn lửa `#FF9940` | Tờ giấy Cáo gỡ và đốt khi chiêu mộ | `art/textures/hero_poster.png`, `art/materials/hero_poster.tres`; `Heat` và `Light` trong `levels/menu_room/hero_poster.tscn` |
| ally_track | đã đạt `#FFC83D`, chưa đạt `#6B5642`, cấp kế `#8DFF9E` | Thước cấp ở Sạp Đồng minh | `@export` của `ui/hud/parts/level_track.gd` |
| ally_bolt | Pháp Sư `#6B8CFF`, Trị Liệu Sư `#73F299` | Đạn phép của đồng minh | `art/materials/ally_bolt_mage.tres`, `ally_bolt_healer.tres` |
| ally_heal | `#5BE37A` (cùng `heal`) | Vòng hồi máu của Trị Liệu Sư | `art/materials/ally_heal_ring.tres` |
| ally_blessing | `#FF9F3A`, `#FFE9B8` | Vòng Chiến Ý của Trị Liệu Sư | `art/materials/ally_blessing_ring.tres`, `blessing_skill.gd` |
| ally_undying_light | `#FFE27A`, `#FFF8DC` | Thánh Quang Bất Diệt của Trị Liệu Sư | `art/materials/ally_undying_ring.tres`, `undying_light_skill.gd` |
| ally_maelstrom | `#FF9A3C`, `#FFE9C4`, lòng xoáy `#290F05` | Vực Xoáy của Hộ Vệ | `art/materials/ally_maelstrom_field.tres`, `maelstrom_skill.gd` |
| ally_mage_skills | bão `#6BCCFF`, tuyết `#F2FBFF`, băng `#8AD4FF`; cầu lửa `#FF6A1A` ruột `#FFE58C`; cầu băng `#6CCBFF` ruột `#EAFBFF` | Bão Tuyết, Cầu Nguyên Tố, Thiên Thạch của Pháp Sư | `art/materials/ally_blizzard_ring.tres`, `ally_fire_ball.tres`, `ally_frost_ball.tres`, `ally_meteor_ring.tres`; `blizzard_skill.gd`, `LOOKS` và `ICE` trong `thrown_bomb_skill.gd` |
| ally_archer_skills | vòng mưa và tên xuyên `#FFC73D`, tia `#FFF3C4`; Mắt Ưng `#2FE0C4`, `#E2FFF8` | Mưa Tên, Tên Xuyên Phá, Mắt Ưng của Cung Thủ | `art/materials/ally_arrow_rain_ring.tres`, `ally_hawk_eye_ring.tres`; `pierce_arrow_skill.gd`, `hawk_eye_skill.gd` |
| ally_stall_cloth | `#45266B` | Mái Sạp Đồng minh ở Vùng Tối; map khác giữ màu gốc của model | `art/materials/ally_stall_dark_cloth.tres` (`AllyStall.canopy_material`) |
| repair_plate | `#000000` độ đục 0,45, hình tròn, không viền | Khung sau nút sửa thành | `emergency_repair.tscn` (`Plate`) |
| repair_hint | nền `#3F342C`, viền `#F7E4BF`, dấu X `#E5484D` | Bảng nhỏ của nút sửa thành | `emergency_repair.tscn` (`StyleBoxFlat_hint`), `spent_color` |
| xp_ring_gold | `#E8B04A` | Vòng kinh nghiệm quanh avatar, bắt đầu ở 6 giờ | `xp_bar.gd` (`xp_color`) |
| mode_box | không nền, không viền | Hộp chế độ Tiền tuyến / Chỉ huy | `mode_indicator.tscn` |
| aura_badge | không nền, không viền | Biểu tượng buff tháp | `mode_indicator.tscn` |

## HUD quanh chỉ huy và icon kiếm

| Tên | Mã | Dùng cho | Chỗ chỉnh |
| --- | --- | --- | --- |
| Cung thi triển bên phải người chỉ huy (HUD) | `@export` `back_color`, `rim_color`, `fill_color`, `kept_color`, `mark_color`, `cut_color` của `ui/hud/parts/cast_bar.gd` | nền `#14110F` 90%, viền `#FFF4E2`, đang niệm cam `#FF8C1A`, qua mốc giữ hiệu ứng xanh `#33D94D`, vạch mốc trắng, bị ngắt đỏ `#E62626` |
| Thanh máu trên đầu chỉ huy (HUD) | `@export` nhóm Colours của `ui/hud/parts/plate/plate_hp_bar.gd` | đỏ `#FF6A57` xuống `#C5141F`, viền `#FFF4EC`, mép `#1A0608`, ô trống `#3A0D12`, vạch ô trống `#7A2A30`, khúc vừa mất trắng `#FFFFFF` rồi vỡ thành mảnh `#FF4A3D`, máu thấp `#FF3B30` |
| Thanh đòn cuối trên đầu chỉ huy (HUD) | `@export` của `ui/hud/parts/plate/plate_slashes.gd` | vạch trống `#0F1116` 78%, mép `#F4F1EA` 55%; vạch đầy lấy `band`, `rim` trong bộ màu của kiếm đang cầm |
| Hàng nấc thẻ bị động trên đầu chỉ huy (HUD) | `@export` của `ui/hud/parts/plate/plate_steps.gd` | ô trống `#0F1116` 80%, mép `#F4F1EA` 50%; ô đầy lấy màu của thẻ |
| Hàng Chuỗi Hạ Gục trên đầu chỉ huy (HUD) | `loud_colors` của `ui/hud/parts/plate/commander_plate.gd`; ô và viền ở `plate_steps.gd` | ô đầy hồng `#FF1F8F` để nổi trên đất vàng, chớp trắng `#FFFFFF` khi hạ một con |
| Hình thoi cấp độ ở đầu thanh máu trên đầu chỉ huy (HUD) | `@export` của `ui/hud/parts/plate/plate_level.gd` | kinh nghiệm `#FFC83D`, chưa có `#6E4A14`, viền `#E2B56A` và ruột `#12111A` như viên thoi ở bảng kết quả (`run_board.gd`), chớp `#FFF3C4`, mép `#140B0D` |
| Nền icon kiếm | `SHOTS` của `tools/weapons/icon_studio.gd` | giữa sáng, rìa tối: Kiếm thường `#7B8496`/`#2B2F3A`, Xích Tiêu Kiếm `#7A2F1C`/`#25100F`, Hàn Sương Trọng Kiếm `#3767A8`/`#12213F`, Lôi Kiếm `#5A3F9C`/`#1C1438`, Ma Kiếm `#E8543F`/`#5A0F1C`, Song Đao Phong Ba `#2F8F7F`/`#0F2F30`; khung vàng `#B58328`, `#EFCE4A`, `#7D5316` |
| Vòng quân Ma Kiếm trên đầu chỉ huy (HUD) | `@export` của `ui/hud/parts/plate/plate_call.gd`, chỉnh từng vòng trong `commander_plate.tscn` | quân Ma Kiếm `#59ECAE`, sắp hết giờ `#FF5A4D`, đang hồi `#8D93A3`, nền `#12131A`, rãnh `#F4F1EA` 28% |
| Thanh nộ của Ma Kiếm (HUD) | `@export` `count_colour`, `full_colour` của `ui/hud/parts/rage_bar.gd`; ảnh ở `art/ui/hud/rage_bar/`, vẽ bằng `tools/ui/make_rage_bar.py` | số `#F3F0E8`, đầy thì `#83F7C0`; khung đá `#21212A` tới `#6A6A76`, gai và sọ xương `#F3F0E8`, rãnh `#92929E`, ánh ngọc `#14805F`, `#2BD39A`, `#83F7C0`, `#E8FFF4` |
| Thanh sạc của Lôi Kiếm (HUD) | `@export` `cold_tint` của `ui/hud/parts/thunder_bar.gd`; ảnh ở `art/ui/hud/thunder_bar/`, vẽ bằng `tools/ui/make_thunder_bar.py` | rồng lúc chưa sạc `#6B6088`; sét khi còn 25% `#C41A1E`, `#FF5446`, `#FFAA8C`, `#FFF4EC`; khung thép `#1A1430` tới `#7666B2`, sừng `#ECE4FF`, rãnh `#3A3062`, sét `#552EF4`, `#8A6CFF`, `#C4B0FF`, `#F6F6FF` |

## Màn kết thúc run, bảng quầy và chọn buff hồi sinh

Nền bảng dùng lại `status_plate` (`#3F342C`, viền `#F7E4BF`); nút chính dùng `gold` với viền nâu `#5A3A10`. Màu mới:

| Tên | Hex | Dùng cho | Chỗ chỉnh |
| --- | --- | --- | --- |
| end_ribbon_defeat | `#5E1A16` | Dải tiêu đề màn thua | `run_end.gd` (`DEFEAT_RIBBON`) |
| end_ribbon_survived | `#24492D` | Dải tiêu đề khi sống sót qua wave chiến thắng | `run_end.gd` (`SURVIVED_RIBBON`) |
| end_ribbon_victory | `#6B4A12` | Dải tiêu đề màn chiến thắng | `victory_screen.tscn` (`ribbon`) |
| end_prestige_strip | `#E8C25A` độ đục 0,10, viền 0,45 | Dải danh vọng nhận được | `run_end.tscn` (`gold_strip`) |
| revive_card | nền `#1E1840`, rê chuột và đã chọn `#272052`, viền `#D67E28` / `#FFB534` | Thẻ buff hồi sinh | `revive_card.tscn` |
| revive_shade | xám 85%, sáng 55%, mép `#0A0406` độ đục 0,85 | Lớp làm xám thế giới khi chỉ huy gục | `revive_shade.gdshader` |
| boot_status_text | `#A8A8A8`, cỡ 28 | Dòng trạng thái dưới thanh tải màn boot (cùng giá trị trong `export_templates/game_web.html`) | `boot.tscn` (`StatusLabel`) |

## Bảng Hướng dẫn, thẻ bài học và bàn tay chỉ

Thẻ bài học dùng lại `status_plate` (`#3F342C`), viền vàng `#C99A3D` (rê chuột `#FFEDB8`), chữ số bài `#E8C25A`, chữ mô tả `#F2EFE6`. Hộp xác nhận dùng lại hộp gỗ của thông báo mở phòng tập. Màu mới:

| Tên | Hex | Dùng cho | Chỗ chỉnh |
| --- | --- | --- | --- |
| lesson_required_tag | `#C4302B`, chữ `#FFF7E6` | Nhãn "Bắt buộc" trên thẻ bài 1 | `lesson_card.tscn` (`tag`) |
| lesson_learned | `#8FCF6E` | Dòng "✓ Đã học" trên thẻ | `lesson_card.gd` (`learned_color`) |
| lesson_waiting | `#A9A79F` | Dòng "Chưa học" trên thẻ | `lesson_card.gd` (`waiting_color`) |
| lesson_key_box | nền `#E8C25A` 14%, viền `#E8C25A` 75%; ô phím viền `#E8C25A`, chữ phím và chữ mô tả `#FFEDB8` | Dòng phím tắt dưới bước hướng dẫn, nổi hơn chữ hướng dẫn để người chơi thấy phím trước | `tutorial_hint.tscn` (`StyleBoxFlat_inset`, `StyleBoxFlat_key`, `CapText`, `KeyText`) |
| lesson_key_ring | `#FFC83D`, nét 3 px, thở giữa 55% và 100% | Vòng quanh ô phím tắt của bước hướng dẫn (PC), kèm bàn tay nhỏ chạm ô phím đầu | `tutorial_hint.gd` (`key_ring_color`, `key_ring_width`) |
| hand_pointer | thân `#FFF6E2`, viền `#2A1D14` | Bàn tay chỉ chỗ cần bấm trong bài học và ở menu | `ui/icons/hand_pointer.svg` |

## Vòng chạm sạp trên điện thoại

| Tên | Hex | Dùng cho | Chỗ chỉnh |
| --- | --- | --- | --- |
| stall_tap_ring | `#FFC83D` (dùng lại `gold`), quầng trong 22% | Vòng vàng nằm dưới đất quanh cửa hàng / lò rèn khi đứng đủ gần trên điện thoại, cứ nở ra rồi thu lại (nhịp 3.4), báo là chạm vào sạp để mở | `ui/hud/parts/town_markers.gd` (`TAP_RING_SHADER`, `TAP_RING_MARGIN`) |

## Boss ẩn Necromancer (WAVE ???)

Tông tím than của pháp sư, không dùng đỏ cảnh báo của boss cũ (trừ chữ WAVE ??? và lớp nhiễu sóng, cố ý báo động). Vùng cảnh báo nguy hiểm của mọi chiêu dùng chung telegraph đỏ của game (`art/materials/telegraph_ring.tres`), không có màu riêng. Mọi màu chỉnh trong `.tres`; các node phép tự dựng mesh bằng code và nạp material qua `@export` của `entities/enemy/necromancer/necromancer.gd`.

| Tên | Hex | Dùng cho | Chỗ chỉnh |
| --- | --- | --- | --- |
| necro_beam_fire | `#AD6BFF` (glow_color của shader laser trụ Hazard) | Trụ sáng của laser gậy và laser lớn, bắn ngang và dài dần ra, kèm quả cầu nổ ở gốc | `art/materials/necro_beam_fire.tres` |
| necro_telegraph | `#8C1ACC` độ đục 0,28 | Vòng dội lan ra khi cột laser chạm đất | `art/materials/necro_telegraph.tres` |
| necro_rock | `#401F59`, phát sáng `#E65926` | Thiên thạch rơi | `art/materials/necro_rock.tres` |
| necro_star | `#D9BFFF`, phát sáng ×4 | Quả cầu lớn trên đầu boss và các tiểu cầu đuổi | `art/materials/necro_star.tres` |
| necro_shield | `#7340F2` độ đục 0,35 | Quả cầu khiên bọc quanh boss | `art/materials/necro_shield.tres` |
| necro_black_hole | `#0D0014` độ đục 0,85, phát sáng `#590D80` | Hố đen, vòng từ trường, cổng đĩa đứng của thiên thạch | `art/materials/necro_black_hole.tres` |
| necro_column | `#D19EFF` độ đục 0,85, phát sáng ×3,5 | Cột laser rơi khi boss sang phase 2 | `art/materials/necro_column.tres` |
| necro_wave | `#B07AFF` độ đục 0,75 | Các vòng sóng nổ lan ra trên mặt đất khi khiên cuối (50% máu phase 2) hết | `art/materials/necro_wave.tres` |
| necro_cloud | `#8C52E6` độ đục 0,8 nhân texture nhiễu mây, phát sáng `#662EBF` | Các lớp mây của đòn đám mây độc (cao 4 m) và giọt độc rơi | `art/materials/necro_cloud.tres` |
| necro_poison_trail | texture nhiễu `#6B2ECC` → `#D19EFF`, độ đục 0,78, phát sáng `#7333D9` | Vệt độc gộp một mesh dưới đường mây đi | `art/materials/necro_poison_trail.tres` |
| necro_poison_smoke | `#9961F2` độ đục 0,35 | Khói tím bốc lên từ vệt độc | `art/materials/necro_poison_smoke.tres` |
| necro_phantom | `#8C59FF` độ đục 0,55, phát sáng `#7340F2` | Ảo ảnh Centipede và Bulwark (độ đục nhân theo mờ dần) | `art/materials/necro_phantom.tres` |
| hidden_wave_text | `#D91F1F` | Chữ WAVE ??? | `ui/hud/parts/wave_counter.gd` (`hidden_wave_color`) |
| screen_glitch_tint | `#D9141A` | Lớp nhiễu sóng toàn màn hình | `art/materials/screen_glitch.tres` (`tint`) |

## Chỉ dẫn của run tân thủ

| Tên | Hex | Dùng cho | Chỗ chỉnh |
| --- | --- | --- | --- |
| beginner_guide | `#12DEFF` | Mũi tên chỉ đường (ra cổng, về lò rèn, tới quầy trong bài thực hành giao thương), mũi tên ở nút mua và ở icon thời tiết, vòng tròn chỗ đứng sửa thành, vệt tam giác trên mặt đất dẫn ra khỏi thành (nhấp nháy mỗi 1 giây, mờ xuống 35%); tương phản với nền cát | `beginner_pointer.gd` (`guide_color`), `town_stall_prompt.gd` (`guide_color`), `art/materials/beginner_mark.tres`, `systems/tutorial/beginner_marks.gd` (`TRAIL_COLOR`) |
| beginner_caption | chữ `#FFE8AC`, viền chữ `#20130B` 10 px | Dòng chữ cạnh mũi tên ở bài chém đầu tiên, bài xem thời tiết, bài gọi sớm wave và bài dùng kỹ năng sau Khiêu khích | `ui/hud/parts/beginner_pointer.gd` (`CAPTION_COLOR`, `CAPTION_OUTLINE`) |
| beginner_light | `#FFC83D`, nền tối 74% | Viền sáng quanh mục cần bấm, phần còn lại tối đi | `beginner_light.gdshader` (`line_color`, `dim`) |
| beginner_gift_disc | nền `#3F342C`, viền và quầng `#FFC83D` (quầng 40%) | Đĩa tròn giữa màn hình khi nhận Lướt, Khiêu khích, Mithril, bình máu, rồi bay về chỗ của nó; vòng tỏa ra ở chỗ đó dùng `beginner_light` | `ui/hud/parts/beginner_gift.tscn` (`disc`), `beginner_gift.gd` (`ring_color`) |
| beginner_gift_dim | `#0D0F13`, độ đục 0,62 | Nền tối sau đĩa nhận đồ, trừ đồ vào túi (bình máu, cuộn biến về, Mithril): màn hình giữ nguyên độ sáng | `beginner_gift.tscn` (node `Dim`) |
| beginner_gift_smithy_word | chữ `#FF6B5E` (cùng `beginner_kind_active`), viền chữ `#1A120B` 10 px | Chữ "lò rèn" trong dòng "Về lò rèn trong thành để sửa kiếm" của thẻ kiếm hỏng; phần còn lại của dòng `#FFEDB8` | `beginner_gift.gd` (`smithy_word_color`), `beginner_gift.tscn` (node `Note`) |
| beginner_gift_continue | chữ `#FFEDB8`, viền chữ `#1A120B` 8 px, thở từ 45% đến 100% mỗi 1,2 giây | Dòng "Ấn nút bất kỳ để tiếp tục" (điện thoại: "Chạm bất kỳ đâu để tiếp tục") dưới tên đồ được tặng | `beginner_gift.tscn` (node `Continue`), `beginner_gift.gd` (`breath_time`, `breath_low`) |
| beginner_zoom_dim | `#0D0F13`, độ đục 0,7 | Nền tối khi thanh máu thành hoặc thanh máu chỉ huy được phóng to giữa màn hình; vòng thở quanh thanh không phóng to dùng `beginner_light` | `ui/hud/parts/beginner_zoom.tscn` (node `Dim`), `beginner_zoom.gd` (`ring_color`) |
| beginner_kind_active | `#FF6B5E` | Chữ "Kỹ năng chủ động" trên thẻ loại thẻ, sáng hơn dải đỏ `#C72924` của thẻ để đọc được trên nền nâu | `ui/hud/parts/beginner_card_kinds.tscn` (`Active/Kind`) |
| boss_armor_hot | `#FF6B5E` (cùng `beginner_kind_active`) | Tiêu đề "Boss kháng phép", "Boss kháng vật lý" và chữ "phá giáp", "Tháp", "luôn" trong hai thông báo boss kháng; phần còn lại `#FFEDB8`, viền chữ `#1A120B` 10 px, nền tối và viền sáng quanh thanh giáp và biểu tượng kháng dùng `beginner_light` | `ui/hud/parts/boss_armor_intro.gd` (`hot_color`) |
| beginner_kind_passive | `#6BD475` | Chữ "Kỹ năng bị động", sáng hơn dải xanh lá `#2A7A3A` của thẻ | `beginner_card_kinds.tscn` (`Passive/Kind`) |
| beginner_kind_stat | `#121214`, viền chữ `#FFFFFF` 9 px | Chữ "Chỉ số", đen như khung thẻ chỉ số, viền trắng để đọc được trên nền nâu | `beginner_card_kinds.tscn` (`Stat/Kind`) |
| beginner_move_keys | phím nhả: nền `#1C1F26` 92%, viền `#E8C25A` (đáy dày 5 px), chữ `#FFEDB8`, bóng đen 35%; phím đang giữ: nền `#FFC83D`, viền `#FFEDB8`, chữ `#1C1F26`, quầng `#FFC83D` 45% | Cụm phím W A S D bên trái chỉ huy ở bước đi lại đầu run (PC), lần lượt từng phím được nhấn xuống; trên điện thoại cần điều khiển được làm sáng bằng `beginner_light` | `ui/hud/parts/beginner_move_keys.tscn` (`cap`, `lit`), `beginner_move_keys.gd` (`cap_text`, `lit_text`) |
| beginner_mouse_hint | thân chuột: nền `#1C1F26` 92%, viền `#E8C25A`, bóng đen 35%; nút trái khi nhấn: nền `#FFC83D`, viền `#FFEDB8`; điện thoại: vòng `#FFC83D` dày 6 px quanh nút chém | Con chuột bên cạnh chỉ huy ở bước đánh thường đầu run (PC), nút trái nháy liên tục trong 2 giây, cùng màu với cụm phím W A S D; trên điện thoại vòng sáng nháy quanh nút chém | `ui/hud/parts/beginner_mouse_hint.gd` (`body_color`, `edge_color`, `lit_color`, `lit_edge`) |
| beginner_broken | icon vũ khí nhuộm `#666666`, vết nứt `#1A120B` dày 7 px | Vũ khí vừa hỏng hiện giữa màn hình trên đĩa `beginner_gift_disc` rồi bay về ô vũ khí | `ui/hud/parts/beginner_gift.gd` (`broken_tint`), `beginner_gift.tscn` (node `Disc/Crack`) |
| beginner_hold_key | chữ `#FFEDB8`, viền chữ `#1A120B` 10 px | Dòng "Giữ F" (điện thoại: "Nhấn giữ") trên ô vũ khí ở bài đổi vũ khí | `ui/hud/parts/beginner_pointer.tscn` (node `HoldKey`) |
| beginner_view_toast | nền `#3F342C` 96%, viền và chữ `#F7E4BF`, phím `#FF4444` | Toast "Muốn chuyển đổi góc nhìn?" ở wave 3, cùng nền nâu với toast thường | `ui/hud/parts/beginner_view_toast.tscn`, `beginner_view_toast.gd` (`key_color`) |

## Phim mở đầu

Bóng người là một màu phẳng cho mỗi phe, có chút sáng từ trên xuống và viền sáng. Đỏ ở đây là quân địch trong phim, không phải cảnh báo.

| Tên | Hex | Dùng cho | Chỗ chỉnh |
| --- | --- | --- | --- |
| film_people | `#DFE8FF` | Bố mẹ, trẻ con, dân làng | `levels/intro_film/intro_film.gd` (`people_color`) |
| film_enemy | `#FF1A14` | Quân địch và boss | `intro_film.gd` (`enemy_color`) |
| film_guard | `#35D862` | Vệ binh đỡ kiếm Kỵ binh | `intro_film.gd` (`guard_color`) |
| film_family | `#A7ABB3` | Hai mẹ con | `intro_film.gd` (`family_color`) |
| film_foxes | `#D8581C` → `#FF9A3A` | Bóng Cáo của các vòng trước | `intro_film.gd` (`fox_colors`) |
| film_figure | `#F7FAFF`, viền `#CFE8FF` | Người dẫn đường ở cuối, quầng sáng quanh người | `art/shaders/intro_film_shadow.gdshader` (`glow_body`, `glow_rim`), `art/materials/intro_film_glow.tres` |
| film_soul | `#FFF7D9` → `#FF9940` | Đốm lửa linh hồn | `art/materials/intro_film_flame.tres` |
| film_spirit | `#FF9440`, viền `#FFCF82` | Cáo hóa hình từ lửa | `art/materials/intro_film_spirit.tres` |
| film_ink, film_gold | `#D9D6CB`, `#F2C14E` | Đồng hồ và dãy số; số 0 cuối và các chữ số vừa đổi khi hết trận | `levels/intro_film/loop_number.gd` (`ink`, `gold`), dùng chung cho `ui/screens/run_outro.tscn`, `art/materials/intro_film_clock*.tres` |
| run_outro_light | `#F2C14E` | Ánh sáng của dãy số trên nền đen khi hết trận | `art/materials/run_outro.tres` (`light_color`, `haze`, `lit`; độ tối: `rest`) |
| film_farewell | `#FF3B30` | Ba chữ của lời chào | `intro_film_overlay.gd` (`farewell_red`) |
| film_portal | `#AD6E30` → `#FFDB9E`, tâm `#FFFAED` | Cổng ra và ánh sáng trên đất | `art/materials/intro_film_portal.tres`, `intro_film_ground.tres` (`portal_light`) |
| film_ground | `#0E0F14` | Mặt đất tối, vòng gợn sóng | `art/materials/intro_film_ground.tres` |
| skill_feel_lightning | `#CFE3FF` | Chớp sáng tại điểm Lôi Giáng trúng | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_lightning_bolt | lõi `#FFFFFF`, quầng `#8CB8FF` | Các tia sét của Lôi Giáng | `art/materials/skill_lightning_bolt.tres` (`core_color`, `glow_color`) |
| skill_lightning_sparks | lõi `#FFFFFF`, quầng `#8CB8FF` | Tia xẹt ngang mặt đất khi Lôi Giáng chạm đất | `art/materials/skill_lightning_sparks.tres` (`core_color`, `glow_color`) |
| skill_feel_fire | `#FF9E40` | Chớp nhỏ mỗi khi quả cầu Hồ Hỏa chạm quân | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_fire_orb, skill_fire_tail | lõi `#FFE68C`, rìa `#FF661A` | Quả cầu lửa Hồ Hỏa và vệt lửa phía sau | `art/materials/skill_fire_orb.tres`, `skill_fire_tail.tres` (`core_color`, `rim_color`) |
| skill_wind_trail, skill_wind_spin | lõi `#EBFFF2`, quầng `#80E6BF` | Vệt tăng tốc sau lưng và vòng cánh gió xoay ở rìa tầm của Phong Bộ | `art/materials/skill_wind_trail.tres`, `skill_wind_spin.tres` (`core_color`, `glow_color`) |
| skill_feel_water | `#80BFFF` | Chớp xanh tại điểm cột nước của Thác Thiên rơi xuống | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_water_column, skill_water_surge, skill_water_ripple, skill_water_pool | nước sâu `#0D45A8`, nước `#4D9EFF`, bọt trắng `#E0F5FF` | Cột nước đặc đổ từ trời xuống, chân tóe bọt rồi cạn dần từ ngọn; nước tràn ra mặt đất khi chạm, gợn sóng và vũng nước có vân sáng của Thác Thiên | `art/materials/skill_water_{column,surge,ripple,pool}.tres` (`core_color`, `glow_color`) |
| skill_feel_mirror | `#BFA6FF` | Chớp sáng khi ảnh ảo của Linh Hồ Phân Thân nổ | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_mirror_decoy | lõi `#F7F0FF`, quầng `#9E80FF` | Thân kính của ảnh ảo Linh Hồ Phân Thân, và màu vòng cánh gió quay quanh nó mỗi nhịp | `art/materials/skill_mirror_decoy.tres` (`core_color`, `glow_color`) |
| skill_mirror_zone | `#9E80FF` | Vòng tầm đứng yên quanh ảnh ảo của Linh Hồ Phân Thân (như vòng Battle Cry) | `art/materials/skill_mirror_zone.tres` (`ring_color`) |
| skill_feel_shield | `#FFD166` | Chớp nhỏ mỗi đòn khiên Linh Hồ Thuẫn chặn, chớp lúc khiên vỡ | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_feel_echo | `#80E3FF` | Chớp nhỏ mỗi nhát chém lại của ảnh Ảnh Liên Trảm | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_echo_ghost | lõi `#DEFAFF`, quầng `#4FD6FF` | Bóng mờ lớn gấp rưỡi Chỉ huy của Ảnh Liên Trảm và các hạt sáng khi nó tan | `art/materials/skill_echo_ghost.tres` (`core_color`, `glow_color`); cầm kiếm nguyên tố thì lấy `rim` và `band` của kiếm |
| skill_echo_aura | lõi `#DEFAFF`, quầng `#4FD6FF` | Vòng ma pháp mảnh với rune quay dưới chân Commander suốt thời gian buff của Ảnh Liên Trảm (dùng chung shader vòng ma pháp của Thiên Không Liệt Kích) | `art/materials/skill_echo_aura.tres` (`core_color`, `glow_color`); cầm kiếm nguyên tố thì lấy `rim` và `band` của kiếm |
| skill_feel_lance | `#B38CFF` | Chớp nhỏ mỗi lần mũi thương của Thương Ma Lực xuyên trúng một kẻ địch | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_lance_spear, skill_lance_charge, skill_lance_burst | lõi `#F2E8FF`, quầng `#8C5CFF` | Mũi thương bay kèm vệt dài, các hạt ma lực tụ lại lúc niệm, vụ nổ khi trúng và các mảnh sáng khi thương tan của Thương Ma Lực | `art/materials/skill_lance_{spear,charge,burst}.tres` (`core_color`, `glow_color`) |
| skill_feel_rupture | `#FFD680` | Chớp sáng lúc cột năng lượng của Thiên Không Liệt Kích giáng xuống | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_rupture_circle, skill_rupture_column, skill_rupture_wave | lõi `#FFF2D1`, quầng `#FFB84D` | Các tầng vòng ma pháp xếp chồng (dùng chung một material), cột năng lượng và sóng xung kích của Thiên Không Liệt Kích | `art/materials/skill_rupture_{circle,column,wave}.tres` (`core_color`, `glow_color`) |
| skill_rupture_cracks | lõi `#FFEBB3`, quầng `#FF7A1A` | Vết nứt năng lượng nóng rồi nguội trên mặt đất sau đòn giáng | `art/materials/skill_rupture_cracks.tres` (`core_color`, `glow_color`) |
| skill_shield_shell | lõi `#FFF2BF`, quầng `#FFB847` | Vỏ khiên Linh Hồ Thuẫn, chỗ sáng khi chặn, vết nứt, và màu vòng nổ khi khiên vỡ | `art/materials/skill_shield_shell.tres` (`core_color`, `glow_color`) |
| skill_feel_talisman | `#FFDB80` | Chớp sáng ở lá bùa cuối cùng của Linh Phù khi nổ | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_talisman | giấy `#EDEDED`, viền `#A8A8AD`, chữ rune `#38333D`, lõi `#FFF5CC`, lửa cháy `#FF851F`; bốn màu bùa đỏ/vàng son/xanh dương/trắng ngà ở `kind_tints` của `spirit_talisman_fx.gd` | Các lá bùa giấy của Linh Phù (hiện ra, lơ lửng, bay, cháy tàn); quạt chờ tối hơn lúc bay (`waiting_light`), độ cong giấy ở `rest_bend` / `curl_bend` | `art/materials/skill_talisman.tres` |
| skill_talisman_burst | lõi `#FFF2C7`, viền theo màu bùa | Vòng rune và vòng nổ trên mặt đất khi bùa Linh Phù chạm, rộng đúng bằng vùng sát thương | `art/materials/skill_talisman_burst.tres` (`core_color`) |
| skill_feel_nine_tails | `#BFE0FF` | Chớp sáng ở đuôi thứ chín của Cửu Vĩ khi quét | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_nine_tails | gốc đuôi `#D9380A`, ngọn `#FFA824`, lõi `#FFED9E` | Chín đuôi lửa của Cửu Vĩ (một dải cong dùng chung): lửa chạy từ gốc lên ngọn, ngọn sáng khi đang tụ cầu lửa | `art/materials/skill_nine_tails.tres` |
| skill_nine_tails_ball | lõi `#FFF5BF`, lửa `#FF8014`, viền `#BF2405` | Cầu lửa của Cửu Vĩ (một MultiMesh hướng về camera, có đuôi lửa) | `art/materials/skill_nine_tails_ball.tres` |
| skill_sprite (Linh Hồ Thuẫn, Thương Huyền Bí, Lốc Hút, Lôi Giáng, Thác Thiên, Huyễn Ảnh) | theo skill | Hạt, mảnh vỡ, vòng sàn, chữ cổ và quầng sáng dùng chung một multimesh (`art/materials/skill_sprite.tres`, độ sáng `brightness`): màu từng hạt lấy từ quầng và lõi của skill (Linh Hồ Thuẫn vàng, Thương Huyền Bí tím, Lôi Giáng xanh nhạt, Thác Thiên xanh nước, Huyễn Ảnh xanh lam) hoặc `rim`, `spark`, `core` của bộ màu skill (Lốc Hút) |
| skill_feel_soul_lantern | `#9EFFE0` | Chớp sáng ở chỗ đèn của Hồn Đăng nổ | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_soul_lantern | giấy `#F5E094`, ma trơi `#5CF2C7`, gân `#6B4D24`, lõi `#FFFFFF` | Đèn lồng giấy của Hồn Đăng: thân giấy sáng từ trong, tám vạch hồn sáng dần, tối hơn lúc chờ (`waiting_light`) so với lúc nổ; hạt mảnh giấy và tia lấy màu từ đây | `art/materials/skill_soul_lantern.tres` (`paper_color`, `glow_color`, `rib_color`, `core_color`, `waiting_light`) |
| skill_soul_wisp | ma trơi `#5CF2C7`, lõi `#FFFFFF` | Các đốm hồn bay vào đèn, quay quanh đèn, lao qua kẻ địch và bay lên trời khi đèn vỡ | `art/materials/skill_soul_wisp.tres` (`glow_color`, `core_color`, `brightness`) |
| skill_feel_blood_pact | `#FFD666` | Chớp sáng ở tâm khi gai của Huyết Khế bung | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_blood_pact | nâu đồng `#2E1705`, hổ phách `#B86E14`, vàng kim `#FFC23D`, lõi trắng vàng `#FFF2BD` | Gai tinh thể của Huyết Ấn: thân hổ phách tối dần ra mép, mạch sáng chạy trong thân, máu càng thấp gai càng cao, lõi càng sáng và thêm nhánh ở gốc | `art/materials/skill_blood_pact.tres` |
| skill_blood_pact_seal | nâu đồng `#241405`, đồng `#8C541A`, vàng kim `#FFB833`, lõi `#FFF2BD` | Ấn thuật dưới chân Huyết Ấn: vòng đồng tâm, hai dải rune quay ngược chiều, hình sáu cạnh, sợi chạy về tâm và vết nứt đất | `art/materials/skill_blood_pact_seal.tres` |
| skill_feel_eclipse | `#FFE69E` | Chớp sáng ở tâm khi vành Nguyệt Thực bung ra | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_eclipse | vàng nhật hoa `#F5BD45`, lõi trắng vàng `#FFF2BF`, nền tối đen tím `#140824` | Mặt đất của Nguyệt Thực trong một lớp: vành sáng sắc nét (mép ngoài nằm đúng bán kính trúng), phần tối nhẹ bên trong vành (tối đa 25%, `dim_max` ở hiệu ứng) và nhật thực nhỏ dưới chân lúc vành khép; vẽ trước mọi vùng cảnh báo đòn địch (`render_priority` -2, nằm thấp hơn chúng); hạt, sóng và lưỡi lửa nhật hoa lấy màu từ đây | `art/materials/skill_eclipse.tres` (`ring_color`, `core_color`, `dark_color`, `band`, `glow_width`) |
| skill_eclipse_curtain | vàng nhật hoa `#F5BD45`, lõi trắng vàng `#FFF2BF` | Rèm sáng thấp 0,6 m dựng trên vành của Nguyệt Thực để vẫn thấy vành sau lưng quân; sáng nhất ở chân, mờ dần lên đỉnh | `art/materials/skill_eclipse_curtain.tres` (`light_color`, `core_color`, `curtain_height`, `strength`) |
| skill_eclipse_wave | vàng `#FFA82E`, cam lửa `#FF5C0D`, lõi `#FFF2BF` | Sóng bung của Nhật Thực: vành dày, gợn phụ, tia kéo dài và vệt sáng còn lại trên đất; mép đúng bán kính trúng | `art/materials/skill_eclipse_wave.tres` |
| skill_eclipse_shield | vàng `#FFA82E`, lõi `#FFF2BF` | Lá chắn quanh Chỉ huy của Nhật Thực: trong ở giữa, sáng ở viền, càng đầy năng lượng càng sáng | `art/materials/skill_eclipse_shield.tres` |
| skill_eclipse_ward_bar | xanh dương `#5AB8FF`, nền xanh đen `#0D1424` (alpha 0.75) | Thanh điểm khiên còn lại của Nhật Thực trên đầu Chỉ huy | `art/vfx/eclipse_fx.gd` (`ward_bar_fill`, `ward_bar_back`, `ward_bar_size`, `ward_bar_height`) |
| damage_number_shield | xanh dương `#5AB8FF` | Số damage khiên của skill (Nhật Thực) đỡ hộ Chỉ huy | `art/vfx/damage_number_layer.gd` (`shield_color`) |
| skill_eclipse_blade | trắng vàng `#FFF8D9`, vàng cam `#FFB52E` | Tia nhọn và mảnh vỡ của vụ nổ Nhật Thực | `art/materials/skill_eclipse_blade.tres` |
| skill_eclipse_hoop, skill_eclipse_orb, skill_eclipse_mark, skill_eclipse_streak, skill_eclipse_warp | trắng vàng `#FFF8D9`, vàng cam `#FFB52E`, đen nâu `#21140F` | Vòng năng lượng 3D, quả cầu tích tụ, dấu mặt trời đen trên địch, vệt năng lượng và đĩa bẻ cong mặt đất của Nhật Thực | `art/materials/skill_eclipse_*.tres` |
| skill_feel_spirit_line | `#9EFFC7` | Chớp sáng giữa tia khi hai trụ của Linh Tuyến nối | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_spirit_line | xanh ngọc `#40D999`, lõi trắng xanh `#E6FFF2` | Dải sáng căng giữa hai trụ của Linh Tuyến: lõi trắng xanh mảnh trong quầng xanh ngọc, hoa văn nét xiên chạy dọc từ trụ của cáo sang trụ kia, đứt từ giữa ra hai trụ lúc hết giờ; hạt tia lóe, bụi và vòng dưới chân lấy màu từ đây | `art/materials/skill_spirit_line.tres` (`light_color`, `core_color`, `dash_density`, `dash_speed`) |
| skill_spirit_line_crystal | xanh đậm `#0D2452`, lam `#33BFFF`, lõi `#E0F7FF` | Chân trụ, lõi rune trên đỉnh và mảnh tinh thể quanh trụ của Linh Tuyến | `art/materials/skill_spirit_line_crystal.tres` |
| skill_spirit_line_circle | lam `#33BFFF`, lõi `#E0F7FF` | Vòng rune dưới mỗi trụ của Linh Tuyến | `art/materials/skill_spirit_line_circle.tres` |
| skill_spirit_line_ground | nền xanh lục đậm `#0A3D2B`, viền xanh ngọc `#40D999`, lõi `#E6FFF2` | Vệt mờ dưới đất của Linh Tuyến, dài bằng khoảng cách hai trụ và rộng đúng bề rộng tia trúng; hai viền sáng mảnh, nền xanh đậm mờ, vẽ trước mọi vùng cảnh báo đòn địch (`render_priority` -2). Không dùng đỏ | `art/materials/skill_spirit_line_ground.tres` (`band_color`, `edge_color`, `core_color`, `fill_alpha`, `edge_m`) |
| skill_spirit_line_post | thân xanh lục đậm `#082B1F`, rune xanh ngọc `#40D999`, lõi `#E6FFF2` | Hai trụ rune cao 1,8 m của Linh Tuyến (một MultiMesh): thân xanh đậm, sáu hàng rune sáng tắt dần từ hàng trên xuống khi thời gian còn lại giảm | `art/materials/skill_spirit_line_post.tres` (`body_color`, `rune_color`, `core_color`, `rows`) |
| skill_feel_mirror_array | `#DBCCFF` | Chớp sáng ở tấm gương đầu tiên vỡ của Kính Trận | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_mirror_array | khung bạc `#D6DBEB`, kính tím hồng `#C98CF5` (trên) và tím sẫm `#3B296B` (chân), lõi trắng `#FFFFFF` | Năm tấm gương cao 1,6 m của Kính Trận (một MultiMesh): khung bạc mảnh, mặt kính chuyển màu giả phản chiếu kèm dải sáng mềm, chớp trắng trên kính mỗi lần tia nảy tới, trắng dần rồi mất khi vỡ; mảnh kính rơi lấy màu khung bạc và tím hồng | `art/materials/skill_mirror_array.tres` (`frame_color`, `glass_high_color`, `glass_low_color`, `core_color`) |
| skill_mirror_array_beam | tím hồng `#C98CF5`, lõi trắng `#FFFFFF` | Dải tia thẳng đứng ở độ cao thân của Kính Trận, vẽ từng đoạn rồi mờ dần thành đường zigzag, lượt về sáng hơn lượt đi | `art/materials/skill_mirror_array_beam.tres` (`light_color`, `core_color`) |
| skill_mirror_array_floor | tím hồng `#C98CF5`, lõi trắng `#FFFFFF` | Dải mờ dưới đất của Kính Trận theo từng đoạn tia, rộng đúng bề rộng tia trúng (mép dải là mép vùng trúng), vẽ trước vòng báo địch | `art/materials/skill_mirror_array_floor.tres` (`light_color`, `core_color`) |
| skill_feel_ice_lotus | `#B3EBFF` | Chớp sáng ở nụ sen lúc Băng Liên vỡ | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_ice_lotus_bud | xanh lam đậm `#144799`, xanh băng `#80D1FF` (trên), viền sáng `#E0FAFF`, lõi trắng `#FFFFFF` | Nụ sen băng cao 1,2 m của Băng Liên: mặt cắt phẳng, trong mờ, viền sáng ở mép, lõi trắng mờ dần theo thời gian chờ | `art/materials/skill_ice_lotus_bud.tres` (`deep_color`, `ice_color`, `rim_color`, `core_color`) |
| skill_ice_lotus_wave | xanh băng `#80D1FF`, lõi `#E0FAFF` | Sóng lạnh viền hình cánh hoa và sương mỏng khi Băng Liên nổ, đầu cánh đúng bằng bán kính nổ | `art/materials/skill_ice_lotus_wave.tres` |
| skill_ice_lotus_petal | xanh lam đậm `#144799`, xanh băng `#80D1FF` (ngọn), viền sáng `#E0FAFF` | Các cánh sen băng của Băng Liên (một MultiMesh, 8 cánh mỗi lớp): cánh nhọn có bụng, mặt cắt phẳng, trong hơn nụ, ngọn cánh nằm đúng ở bán kính của lớp | `art/materials/skill_ice_lotus_petal.tres` (`deep_color`, `ice_color`, `rim_color`) |
| skill_ice_lotus_ring | xanh băng `#80D1FF`, lõi `#E0FAFF` | Hai vòng mảnh dưới đất của Băng Liên: vòng kích hoạt (mờ, chỉ hiện khi bẫy chờ) và vòng phạm vi nổ (chỉ hiện khi bẫy bị dẫm) (`armed_alpha` trong `ice_lotus_fx.gd`) | `art/materials/skill_ice_lotus_ring.tres` (`ring_color`, `core_color`) |
| skill_ice_lotus_warning | xanh băng `#80D1FF`, viền `#14336E` | Vòng cảnh báo đầy dần từ tâm ra bán kính nổ khi bẫy Băng Liên bị dẫm | `art/materials/skill_ice_lotus_warning.tres` (`danger_color`, `outline_color`, `fill_alpha`) |
| skill_charge_sweep | trắng mờ `#FFFFFF` 28% | Vòng hồi chiêu của skill còn lần dùng tích sẵn (Băng Liên, Tàn Ảnh): vẫn bấm được, không hiện số | `ui/hud/parts/cooldown_sweep.gd` (`faint_color`) |
| enemy_freeze | xanh băng `#8CD1FF`, viền `#EBFAFF` | Lớp băng phủ lên kẻ địch bị đóng băng (material_overlay trên mọi mesh của nó) | `art/materials/enemy_freeze.tres` (`ice_color`, `rim_color`, `wash`, `rim_strength`) |
| skill_feel_chain_bolt | `#9E8CFF` | Chớp sáng ở quân cuối khi Xích Lôi kết thúc | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_chain_bolt | lam tím `#8C80FF`, tím đậm `#4D1AA6`, lõi trắng xanh `#DBF0FF` | Các đoạn tia của Xích Lôi (một MultiMesh): đường gấp khúc góc nhọn có nhánh phụ, đoạn sau dày, sáng và nhiều nhánh hơn (`first_width`, `last_width`, `first_gain`, `last_gain` của `chain_bolt_fx.gd`); đòn cuối có tia lớn và tia bò trên đất; các đoạn tắt lần lượt từ cuối về đầu; `flicker` 0 giữ tia đứng yên và hạ lõi xuống `calm_core` | `art/materials/skill_chain_bolt.tres` (`light_color`, `deep_color`, `core_color`, `calm_core`) |
| skill_feel_star_shower | `#FFDB73` | Chớp sáng ở chỗ sao cuối của Tinh Vũ rơi | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_star_shower | vàng sao `#FFD157`, lam đêm `#1A296B`, lõi trắng `#FFFFFF` | Các ngôi sao rơi của Tinh Vũ (một MultiMesh 9 sao nhỏ, sao cuối là mesh riêng lớn gấp ba): thoi dài mặt cắt phẳng, đầu trắng sáng, đuôi chuyển vàng rồi lam đêm và mờ dần, tất cả rơi chéo cùng một hướng | `art/materials/skill_star_shower.tres` (`core_color`, `star_color`, `night_color`, `head_alpha`, `tail_alpha`, `core_share`) |
| skill_star_shower_band, skill_star_shower_burst, skill_star_shower_circle | xanh thiên thanh `#73BFFF`, tím đêm `#6B4DF2`, lõi trắng | Dải năng lượng quanh đuôi sao, vụ nổ hình sao và pháp trận dưới chân của Tinh Vũ (sao, vòng và đuôi đổi từ vàng sang xanh) | `art/materials/skill_star_shower*.tres` |
| skill_mirror_array_circle, skill_mirror_array_shard | tím pha lê `#B899FF`, chàm `#4D2E8C`, lõi trắng | Vòng rune dưới gương và mảnh kính lớn của Kính Trận | `art/materials/skill_mirror_array_circle.tres`, `skill_mirror_array_shard.tres` |
| skill_star_shower_mark | vàng sao `#FFD157`, lam đêm `#1A296B`, lõi trắng `#FFFFFF` | Vòng mảnh dưới đất ở mỗi điểm rơi của Tinh Vũ, mép ngoài vòng đúng bán kính của sao đó; đĩa bên trong đầy dần từ tâm ra mép tới lúc sao chạm đất, rồi âm ỉ 0,5 giây và tắt theo thứ tự; không đỏ, không gạch | `art/materials/skill_star_shower_mark.tres` (`line_color`, `core_color`, `night_color`, `line_m`, `fill_alpha`) |
| skill_feel_after_image | lam ngọc `#73E6E0` | Chớp sáng ở chỗ ảnh đầu tiên trúng quân vỡ ra của Tàn Ảnh | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_after_image | lam ngọc `#33D1C7`, chàm `#1A1F73`, lõi trắng `#FFFFFF` | Ảnh đông cứng của Chỉ huy mà Tàn Ảnh để lại (bản sao mô hình ở tư thế lúc lướt, một vật liệu cho cả ảnh): thân trong mờ chuyển từ chàm ở chân sang lam ngọc ở đầu, viền sáng ở mép nhìn nghiêng, một vệt sáng quét từ chân lên đầu, vết nứt sáng lan từ giữa thân ra trong 0,5 s rồi cùng lóe (`scan`, `flash`) | `art/materials/skill_after_image.tres` (`jade_color`, `indigo_color`, `core_color`) |
| skill_after_image_ring | lam ngọc `#40D9D1`, lõi `#FFFFFF` | Vòng mảnh dưới đất quanh mỗi ảnh của Tàn Ảnh, mép ngoài vòng đúng bán kính nổ (sáng dần tới lúc nổ), vòng sóng trong mờ chạy ra đúng tới bán kính khi ảnh vỡ rồi tách thành các vạch ngắn | `art/materials/skill_after_image_ring.tres` (`ring_color`, `core_color`) |
| skill_after_image_shard | lam ngọc `#33D1C7`, chàm `#1A1F73`, cạnh trắng `#FFFFFF` | Mảnh vỡ của ảnh Tàn Ảnh (một MultiMesh tối đa 96 khối tinh thể nhọn, bắt đầu từ vị trí xương để giữ đường nét cơ thể): thân lam ngọc, ba cạnh trắng, mờ dần ở nửa sau đời mảnh | `art/materials/skill_after_image_shard.tres` (`jade_color`, `indigo_color`, `core_color`) |
| skill_feel_moon_beat | tím nhạt `#D1C2FF` | Chớp sáng ở tâm khi sóng đúng nhịp thứ ba của Nhịp Nguyệt nổ | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_moon_beat | tím nhạt `#C7B3FF`, lõi trắng `#FFFFFF`, vạch đích bạc `#B8BFDB`, chấm chờ bạc tối `#99A1BF`, chấm đúng nhịp trắng tím `#F2EBFF`, chấm trượt tím xám `#574D80` | Mặt đất của Nhịp Nguyệt trong một lớp: vòng sáng co (mép ngoài đúng khoảng cách vòng tại thời điểm đó, sáng nhất, lõi trắng, vệt sáng kéo vào trong), vạch đích mờ hơn hẳn đứng yên ở 1 m (`line_strength`) và dày lên, sáng hơn một chút, đúng lúc lần bấm còn được tính (`line_band_thick`, `line_strength_thick`), ba chấm nhỏ trước chân Chỉ huy cho từng nhịp (`pending_color`, `hit_color`, `miss_color`). Sóng hai lớp (lớp sau sáng hơn), sóng trượt một lớp mờ, tia trúng đòn và bụi bạc lấy màu sáng từ đây | `art/materials/skill_moon_beat.tres` (`ring_color`, `core_color`, `line_color`, `pending_color`, `hit_color`, `miss_color`, `line_strength`, `line_strength_thick`, `line_band`, `line_band_thick`, `pip_distance`, `pip_spread`, `pip_radius`) |
| skill_moon_beat_wave | bạc `#E0E6FF`, tím nhạt `#9E7AFF` | Sóng của Nhịp Nguyệt trên mặt đất: đúng nhịp có vòng bạc mỏng đi trước và lớp tím dày đi sau, trượt chỉ một lớp mờ (`miss_strength`); mép đúng bằng bán kính | `art/materials/skill_moon_beat_wave.tres` |
| skill_feel_star_chart | lam nhạt `#ADC7FF` | Chớp sáng ở tâm vùng khi Tinh Đồ nổ | `data/config/skill_feel.tres` (`flash_colors`) |
| skill_star_chart | lam sao `#6B9EFF`, chàm `#292175`, lõi trắng vàng `#FFF5B8` | Mặt đất của Tinh Đồ trong một mặt phẳng: dải sáng mảnh chạy dọc viền vùng trúng (mép ngoài nằm đúng trên đa giác trúng), phần trong mờ với họa tiết chòm sao (tối đa 30% độ đục, `fill_alpha`) và ánh sáng chạy từ viền, đỉnh trước, vào tâm trước nhịp nổ; vẽ trước mọi vùng cảnh báo đòn địch (`render_priority` -2, nằm thấp hơn chúng); hạt, bụi sao và đốm sáng ở đỉnh lấy màu từ đây | `art/materials/skill_star_chart.tres` (`star_color`, `indigo_color`, `core_color`, `fill_alpha`, `cell_m`) |
| skill_star_chart_thread | lam sao `#6B9EFF`, lõi trắng vàng `#FFF5B8` | Đường nối chạy từ Chỉ huy qua từng sao rồi về lại, đứt từng đoạn sau nhịp nổ (`piece_m` mét một đoạn) | `art/materials/skill_star_chart_thread.tres` (`thread_color`, `core_color`, `alpha_scale`, `piece_m`) |
| skill_star_chart_mote | lam sao `#6B9EFF`, lõi trắng vàng `#FFF5B8` | Đốm sao chờ, nhỏ và tối, nhấp nháy chậm cách đất 0,3 m, mờ dần ở 2 giây cuối; không có vòng hay dấu dưới đất để không lẫn với vùng cảnh báo | `art/materials/skill_star_chart_mote.tres` (`star_color`, `core_color`, `brightness`) |
| skill_star_chart_sigil | lam sao `#6B9EFF`, lõi trắng vàng `#FFF5B8` | Ký hiệu hình học của Tinh Đồ: sao tám cạnh trên đất nơi lướt, dấu ở góc mạng lưới và dấu sáu cạnh dưới địch bị choáng | `art/materials/skill_star_chart_sigil.tres` |
| hud_skill_charge | lam sao `#99C7FF` (chấm đầy), chàm tối `#1A1F33` (chấm rỗng), viền `#0D0F1F` | Bốn chấm nhỏ trên ô skill cho số điện tích đang có sẵn (số sao của Tinh Đồ trong tầm 15 m) | `ui/hud/parts/skill_cell.gd` (`charge_full_color`, `charge_empty_color`, `charge_rim_color`) |

### Đòn skill trúng quân (`art/vfx/skill_hit_fx.gd`)

Skill chém (sát thương vật lý) trúng quân lấy màu của kiếm đang cầm (`skill_palette_<kiếm>.tres`: `core`, `shard`, `band`; vết chém thứ hai `rim`), kèm tia và tiếng của chính thanh kiếm; cầm kiếm thường thì là màu thép bên dưới. Các skill khác luôn có màu của skill. Mỗi kiểu là một file `SkillHitStyle` trong `art/vfx/styles/`; skill nào dùng kiểu nào nằm ở `styles` của `skill_hit_fx.gd`. Thứ tự màu: lõi, sáng, ngoài.

| Token | Hex | Dùng cho | Nằm ở |
| --- | --- | --- | --- |
| skill_hit_steel | `#F4F6F8`, `#C9D1D9`, `#8A97A6` | Hai vết chém chéo và tia thép của các skill kiếm (Whirlwind, Sword Wave, Thiên Đao Giáng, Tam Liên Đột, Blade Tempest, Kiếm Vũ) khi cầm kiếm thường | `skill_hit_steel.tres` |
| skill_hit_crush | như trên | Mảnh vỡ to của Chấn Địa, không có vết chém | `skill_hit_crush.tres` |
| skill_hit_fire | `#FFEEA8`, `#FF9B1D`, `#FF5308` | Firebomb (tàn lửa mỗi nhịp cháy), Hồ Hỏa, Cửu Vĩ | `skill_hit_fire.tres` |
| skill_hit_ice | `#EDFAFF`, `#9FD8FF`, `#3E99F1` | Mảnh băng của Băng Liên | `skill_hit_ice.tres` |
| skill_hit_thunder | `#F6F6FF`, `#8A84FF`, `#552EF4` | Lôi Giáng, Xích Lôi | `skill_hit_thunder.tres` |
| kill_burst | màu của đòn kết liễu: kiếm đang cầm, skill, hoặc thép | Nổ sáng, vòng dưới đất và mảnh văng khi Chỉ huy tự tay giết quân (không phải trụ, không phải cháy) | `kill_burst.tres` |
| skill_hit_magic | màu riêng của skill (`flash_colors` trong `skill_feel.tres`) | Các skill còn lại | `skill_hit_magic.tres` (`own_color`) |

## Rương và bộ sưu tập kỹ năng

Màn Rương dựng bằng node trong scene, màn Bộ sưu tập vẽ bằng code, cả hai trên giao diện gỗ. Ảnh gỗ dùng chung (`plank_*`, `beam_*`, `post_*`, `face.png` trong `art/ui/chest/`) có màu trung bình khoảng `#844F2F`; muốn mọi bảng gỗ sáng hay tối đi cùng lúc thì chỉnh các ảnh này, các màu nhân bên dưới giữ nguyên. Màu chỉnh ở `@export` của từng script hoặc ở `.tres` của rương, không có trong code logic.

| Tên | Màu | Dùng ở | Chỗ chỉnh |
| --- | --- | --- | --- |
| chest_ash | `#A3A3AD` | Màu rương Màn 1 (Trấn Môn Quan): cột sáng khi rương rơi trong trận | `data/config/chests/ash.tres` (`color`) |
| chest_cave | `#73CCFF`; gỗ nhân (0.62, 0.95, 1.7), kim loại nhân (0.8, 1.25, 1.55) | Rương Màn 2 (Vực Băng): cột sáng, và màu nhân lên gỗ và kim loại của model rương thường | `data/config/chests/cave.tres` (`color`, `wood_tint`, `metal_tint`) |
| chest_inferno | `#FF4D1F`; gỗ nhân (0.75, 0.4, 0.4), kim loại nhân (1.3, 0.5, 0.2) | Rương Màn 3 (Hỏa Ngục), dùng như trên | `data/config/chests/inferno.tres` |
| chest_dark_point | `#9E4DFF`; gỗ nhân (0.4, 0.42, 1.3), kim loại nhân (0.85, 0.45, 1.25) | Rương Màn 4 (Điểm hắc ám), dùng như trên | `data/config/chests/dark_point.tres` |
| chest_icon | thân `#6B421F`, nắp `#85572B`, viền kim loại `#A3A3AD` (Màn 1); viền `#7CC4EA` (Màn 2), `#E5532B` (Màn 3), `#8A4FD6` (Màn 4) trên gỗ cùng tông | Icon các loại rương trên màn Rương (vẽ bằng SVG) | `ui/icons/chests/chest_common.svg`, `chest_cave.svg`, `chest_inferno.svg`, `chest_dark_point.svg`, gắn ở `icon` của `data/config/chests/*.tres` |
| chest_stage | rương 3D theo loại (`ChestData.model`): cả bốn dùng chung gỗ nâu và thép xám bạc (`art/models/chests/chest_common.glb`), nhân `wood_tint` và `metal_tint` của từng rương; ánh sáng bên trong, vũng sáng trên miệng rương, các chùm tia neon rộng (`shaft_*`), tia mảnh và hạt sáng đúng màu bậc `TierRing.color(tier)` (`tier_mix` 1; hạ xuống để pha vàng ấm `warm_color`) | Rương trên trang lật thẻ: lắc, lấy đà, bật nắp, ánh sáng lọt khe nắp, tia sáng, hạt sáng bay lên, đóng nắp | `ui/screens/chest_stage.gd` (`warm_color`, `tier_mix`, nhóm Timeline, Shake, Lid, Light, `ray_*`, `floater_*`, `glow_*`, `ring_*`) |
| chest_card_back | mặt sau thẻ: màu bậc tối đi 70% | Thẻ kết quả khi còn úp, trước khi lật | `ui/screens/chest_result_card.gd` (`back_darken`, `flip_time`) |
| wood_frame | khung to là đà gỗ gồ ghề (`art/ui/chest/post_*.png`) nhân `#B8ADA3`, sắt góc `#615A53`, bên trong là tường đá của phòng nhân `#7D7366`, sậm dần vào mép; biển tên màn là ván treo xích | Khung màn Cài đặt và Ghi công | `ui/screens/wood_theme_vi.tres` (`ChestFrame`, `ChestSign`), vẽ bằng `ui/screens/parts/chest_board.gd` |
| wood_card | khung đà gỗ 34 px nhân `#B8ADA3`, sắt góc `#615A53`, bên trong là tường đá nhân `#7D7366`; tên bảng `#FFD954` viền `#160903` trên ván treo xích; chữ `#F6EAD0`, chữ phụ `#D0BC97`, lỗi `#FF8F7A`, tất cả viền `#1D100A` | Hộp thông báo và xác nhận, bảng đăng nhập, lò rèn và cửa hàng trong run | `ui/screens/wood_theme_vi.tres` (`ChestCard`, `ChestTitle`, `ChestSignBox`, `ChestWords`, `ChestDim`, `ChestError`), `ui/screens/confirm_dialog.tscn`, `ui/screens/login.tscn`, `ui/hud/parts/town_stall_panel.tscn` |
| wood_danger | ván gỗ nhân `#FF6B5C`, rê chuột sáng hơn, đai sắt `#867E76` | Nút xác nhận của hộp hỏi (Bỏ cuộc, Thoát...); thông báo một nút dùng gỗ thường | `ui/screens/wood_theme_vi.tres` (`ChestDanger`) |
| wood_field | hốc `#0E0906` xuống `#20140C`, viền sắt `#867E76`; đang nhập: viền và con trỏ `#FFC45C` | Ô nhập và nút hình (đóng, quay lại, mắt) của bảng đăng nhập | `ui/screens/wood_theme_vi.tres` (`ChestField`, `ChestFieldEye`, `ChestIcon`, `ChestEye`) |
| wood_stall_row | mặt gỗ nhân `#6B625C`, viền sắt; rê chuột: gỗ `#8F8278`, viền `#FFC45C`; ô hình viền đồng `#B48642`; phím `#EDDAB3` viền `#8A7354`; thiếu tiền `#FF9B8B` | Một dòng hàng hoặc vũ khí ở cửa hàng và lò rèn | `ui/hud/parts/town_stall_row.tscn` |
| wood_buy | ván sáng đai đồng `#B48642`, chữ `#FFF3D6`; chưa bấm được: ván xám, chữ `#B8B1A9`, giá thiếu tiền `#FF8A7B` | Nút mua và nút sửa | `ui/hud/parts/wood_stall_button.tscn` |
| pool_panel | cả màn hình: khung `ChestFrame`, biển gỗ treo `ChestSign`, thẻ nằm thẳng trên tường đá, không có viền trong; tiêu đề Kho `#F0B95A` viền chữ `#120A06`; ô lọc viền theo màu bậc, đang bật thì tô màu bậc tối đi 60-72% | Màn Bộ thẻ kỹ năng | `ui/screens/skill_collection_screen.tscn`, `skill_collection_screen.gd` (`heading_color`, `heading_outline_color`) |
| pool_card | mặt gỗ (`art/ui/chest/face.png`) nhân `#5C544F`, viền sắt đập búa 4 px theo màu bậc `TierRing.color(tier)` (chưa có thẻ thì tối đi 50%) | Thẻ kỹ năng trong bộ bài và kho | `ui/screens/pool_card.gd` (`wood`, `rim_width`), vẽ bằng `ui/screens/parts/chest_tile.gd` |
| chest_board | khung là đà gỗ gồ ghề (`beam_lying.png`, `beam_upright.png`) nhân `#B8ADA3`; sắt góc là sắt đập búa (`iron.png`) và xích, màu `#867E76` (cùng sắt với rương, không đổi theo loại rương); lòng bảng `#2A1B11` xuống `#462D1D`, vạch ngăn `#6B4526` | Bảng tỉ lệ và bảng ba nút mở của màn Rương, treo xích nối tiếp dưới nút Quay lại. Không dùng xanh đen ở màn này | `ui/screens/parts/chest_board.gd`, `ui/screens/chest_screen.tscn` (`sign`, `sign_open`, `groove`) |
| chest_signpost | vật 3D thật trong phòng: ván gỗ của phòng (`mat_wood`) nhân màu để lên hình ra nâu cùng khung; khung gỗ sậm còn 36% độ sáng, ván tiêu đề 50%; sắt góc `#454B56`, đinh `#868B94`; độ gồ ghề của gỗ và sắt đập búa dùng chung với nút (`art/ui/chest/wood_relief.png`, `iron.png`); khung và sắt tự sáng nhẹ `#6E4A2C`, `#555C68` nhân với vân của chúng; đá vỡ dùng đá sàn (`mat_floor`), khe nứt `#050403`; đèn riêng `#FFEBD1` chỉ rọi biển. Chữ tiêu đề `#FFF6DE`, số thẻ đã có `#FFD766`, cùng viền chữ `#120A05` | Bảng gỗ chứa danh sách thẻ có thể nhận, xoay nhẹ sang trái, cắm từ trên xuống làm vỡ sàn đá khi vào màn Rương | `ui/screens/chest_signpost.gd` (`wood_tint`, `frame_tone`, `title_tone`, `iron_color`, `nail_color`, `frame_glow`, `iron_glow`, `crack_color`, `lamp_color`), `ui/screens/chest_screen.tscn` (`List`) |
| chest_tab | cùng ván gỗ và đai như `chest_button`: đai sắt, treo xích cùng màu đai; chưa chọn: gỗ còn 60%, đai 70%, chữ 78%; đang chọn: gỗ sáng 115%, ánh `#FFCF5C` ở khe quanh ván và quầng đèn `#FFC56B` quanh biển; số rương còn `#FFCF5C` | Bốn ô chọn loại rương phía trên rương, xếp 2x2 | `ui/screens/wood_theme_vi.tres` (`ChestTabSilver`), `ui/screens/chest_screen.gd` |
| chest_button | mặt nút là ván gồ ghề nứt mép trên đà gỗ sậm (`art/ui/chest/plank_*.png`, làm từ vân gỗ của phòng `wood_column_face.png`, sáng từ góc trên trái) nhân `#FFF2E6`, nút phụ còn 72%; hai đai sắt đập búa (`band.png`, `nail.png`) sắt `#867E76` trên màn Rương (bản đồng `#B48642` dùng ở vòng quay boss và sạp trong thành); rê chuột: gỗ sáng 125%, ánh `#FFCF5C` ở khe; khóa: gỗ ngả xám; viền và khe `#140B06`; chữ `#FFF3D6`, rê chuột `#FFFFFF` (sắt), `#FFE08A` (đồng), viền chữ `#1D100A` | Các nút của màn Rương | `ui/screens/parts/chest_plate.gd`, `ui/screens/wood_theme_vi.tres` (`ChestOpen*`, `ChestPlain*`) |
| wood_title_sign | chữ đá vàng tươi `#FFF08A` xuống `#FFC21F`, nứt nhẹ, viền dày `#160903`, ván treo xích `ChestSign` | Biển tên dùng chung của Cài đặt, Xếp hạng và Bộ thẻ kỹ năng | `ui/screens/parts/wood_title_sign.tscn` (`stone_light`, `crack_cut`) |
| wood_back | ván như `chest_button` phụ; rê chuột hoặc chọn bằng bàn phím: gỗ sáng `#FFFFFF` x1,3, đai sắt chuyển đồng `#D9A548`, ánh `#FFCF5C` ở khe và quầng `#FFC56B` thở 1,6 s, nút lớn thêm 5%; chữ `#FFE08A` | Nút Quay lại dùng chung của mọi màn, luôn ở góc dưới trái (cách mép 68 px) | `ui/screens/parts/wood_back_button.tscn` (`lit_wood`, `lit_metal`, `grow`, `breath_time`) |
| wood_table | bảng `ChestBoard` lòng tối; dòng: mặt gỗ `#5C544F` viền sắt `#615A53` 2 px, dòng của mình gỗ `#A8998C` viền `#FFC45C` 3 px, nhãn Bạn `#FFCF5C`; tiêu đề cột `#F0B95A`, chữ `#F6EAD0` | Bảng xếp hạng | `ui/screens/leaderboard.tscn`, `leaderboard_row.tscn` |
| wood_lesson_card | khung đà gỗ `#B8ADA3`, sắt góc `#867E76`; rê chuột: gỗ sáng, góc đồng `#D9A548`, lòng `#2B1A0D` xuống `#543317`; khóa: gỗ `#5C5C5E`, sắt `#504B47`; ô hình viền đồng `#B48642` | Thẻ bài học của màn Hướng dẫn | `ui/screens/lesson_card.tscn` |
| wood_parchment | khung đà gỗ, giấy da `#EDD9B0` xuống `#DEC494` | Nội dung một mục của nhật ký cập nhật; chấm trang đang xem `#FFCF5C`, còn lại `#80694F` | `ui/screens/update_log.tscn` (`parchment`, `StyleBoxFlat_dot_*`) |
| chest_text | `#FAEDCC` | Chữ trên bảng tối của hai màn trên | `ui/screens/chest_screen.tscn`, `chest_result_card.tscn`, `pool_card.gd`, `skill_detail_panel.gd` (`text_color`, `info_color`) |
| chest_card_frame | nền `#1D120B`, viền và quầng theo màu bậc `TierRing.color(tier)` | Thẻ vừa mở ra từ rương; bậc cao quầng to hơn | `ui/screens/chest_result_card.gd` (`glow_size`, `glow_per_tier`, `glow_alpha`) |
| chest_scroll | rãnh `#0E0906`, tay nắm `#8F6633`, đang rê hoặc kéo `#B48642` | Thanh cuộn danh sách thẻ khi mở nhiều rương | `ui/screens/wood_theme_vi.tres` (`ChestScrollBar`) |
| chest_name | chữ `#FFFCED`, viền `#29170A` | Tên rương nổi phía trên rương sau khi cổng đóng, nghiêng theo rương | `ui/screens/chest_screen.gd` (`title_color`, `title_outline`), `ui/screens/chest_stage.gd` (nhóm Name: `name_height`, `name_turn`, `name_lean`, `name_pixel_size`) |
| chest_portal | lõi tím sẫm `#33128C`, vành và vệt xoáy tím nhạt `#D9B3FF`, đèn tím theo cổng | Cổng trên không phía trên chỗ đặt rương, rương rơi ra từ đây | `ui/screens/chest_portal.gd` (`core_color`, `rim_color`, `brightness`, `spin_speed`, `light_energy`), `chest_portal.gdshader` |
| chest_spot | camera trượt tới chỗ đặt rương, đèn ấm `#FFD18C` rọi sàn | Cảnh quán trọ khi mở màn Rương | `levels/menu_room/menu_room.gd` (nhóm Chests: `chest_spot`, `chest_camera_position`, `chest_camera_rotation_degrees`, `chest_light_*`) |
| chest_world | màu model rương nhân 0,5 khi đứng trong quán trọ (phòng sáng hơn khung riêng); rương quay mặt về camera | Rương trong cảnh quán trọ | `ui/screens/chest_stage.gd` (`world_tint`, `world_yaw`, `world_scale`, nhóm Drop: `drop_height`, `drop_time`, `land_squash`) |
| chest_tile | ô lõm trên ván: lòng `#2C1B10`, viền `#6E4A2B`; thẻ chưa có: lòng `#0D0805`, viền `#2F2015`, icon xám; màu bậc chỉ ở vòng icon; thanh mảnh nền `#0E0906`, đang gom `#8F6633`, đủ mảnh cam `#F0A33B` chữ `#1C1F26` | Ô thẻ trên biển gỗ bên phải màn Rương; thanh mảnh trên thẻ vừa mở cùng màu | `ui/screens/chest_card_tile.gd` (`panel_color`, `edge_color`, `locked_*`, `ready_bar_color`), `wood_theme_vi.tres` (`ChestBar`) |
| menu_chest_dot | chấm `#D9363A`, viền `#6B201C`, dấu `!` trắng, vòng nổi `#FF5A5A`; nhấp nháy 1,3 s | Chấm đỏ cạnh mục Rương ở menu chính khi còn rương chưa mở, và cạnh mục Thẻ Bài, Nâng cấp thẻ bài khi có thẻ đủ mảnh | `levels/menu_room/menu_room_text_button.gd` (`badge_fill`, `badge_rim`, `badge_ring`, `badge_radius`, `badge_period`, `badge_offset`) |
| detail_highlight | `#FFC747`, chữ đậm | Phần đánh dấu `**...**` trong mô tả, giải thích và bậc cao của bảng chi tiết thẻ kỹ năng | `ui/screens/skill_detail_panel.gd` (`highlight_color`) |
| chest_new_tag | nền `#FFD23F`, chữ `#1C1F26` | Nhãn MỚI ở góc thẻ vừa mở khóa; dòng thẻ cho gì (mảnh, danh vọng) cùng màu vàng | `ui/screens/chest_result_card.tscn` (`new_tag`), `chest_result_card.gd` (`gain_color`) |
| collection_locked | `#6B6661` | Thẻ chưa mở khóa trong Bộ sưu tập | `ui/screens/pool_card.gd` (`locked_tint`) |
| pool_counter | thiếu `#E05749`, đủ `#7BD48A`, đầy `#F0A43A` | Số thẻ của bộ bài trên màn Bộ sưu tập (dưới mức tối thiểu, trong khoảng, đủ mức tối đa) | `ui/screens/skill_collection_screen.gd` (`count_low_color`, `count_ok_color`, `count_full_color`) |
| pool_slot | lòng `#120A06`, viền `#4A3A2C`, ô còn thiếu `#9C3B30` | Ô trống của lưới bộ bài 8 x 3; ô nằm trong mức tối thiểu viền đỏ; số thẻ ở đầu bộ bài đổi màu theo ba mức | `ui/screens/skill_collection_screen.gd` (`slot_color`, `slot_needed_color`, `slot_size`, `deck_columns`, `slide_time` cho thời gian thẻ trượt giữa kho và bộ bài) |
| pool_tier_chip | ô lõm tối, chữ và viền màu bậc (TierRing); bậc thiếu thì chữ sáng, viền và lòng `#E05749` | Ô số thẻ theo bậc bên trái biển tên màn, chữ 28 ("C 5/5"), đỏ khi bậc dưới mức tối thiểu | `ui/screens/skill_collection_screen.gd` (`count_low_color`, `tier_chip_font_size`) |
| pool_card_size | thẻ bộ bài cao 144, rộng chia đều theo màn hình (ít nhất 144), thẻ trong kho 172 x 206 | Cỡ hai kiểu thẻ; thẻ phóng 1,06 lần và khung sáng lên 1,35 lần khi rê chuột; thẻ không chuyển được thì lắc nghiêng 0,07 rad và nháy đỏ `#FF7366` | `ui/screens/skill_collection_screen.gd` (`slot_size`), `ui/screens/pool_card.gd` (`shelf_size`, `deck_icon`, `shelf_icon`, `hover_scale`, `hover_glow`, `shake_angle`, `refuse_color`, `refuse_time`) |
| upgrade_card | mặt gỗ `face.png` nhân `#85786E`, rê chuột `#DBC7B3`, viền sắt 6 px theo màu bậc; chữ `#FAEDCC`, cấp `#FFD478`, viền chữ `#120A06`; thanh đủ mảnh `#F0A33B` chữ `#1C1F26`, chưa đủ thì chữ trắng | Thẻ của màn Nâng cấp thẻ bài, năm thẻ một hàng, điện thoại to gấp 1,28 | `ui/screens/upgrade_card.gd`, `upgrade_card.tscn` |
| menu_corner_icons | vàng `#DFBD7F`, vàng đậm `#B48642`, nâu `#8F6633` và `#755333`, viền `#422E21` | Icon bảng xếp hạng (cúp) và ghi công (bắt tay) ở góc phải trên menu chính, cùng kiểu với quyển sách | `ui/icons/trophy.svg`, `ui/icons/handshake.svg` |
| upgrade_ping | `#FFE894` | Đĩa mũi tên ở góc thẻ đủ mảnh trên màn Nâng cấp: rung nhẹ và tỏa vòng neon vàng nhạt từ viền nút, to dần 1,9 lần rồi mờ, mỗi 1,8 giây một lần | `ui/screens/upgrade_ping.gd` (`ring_color`, `period`, `ring_time`, `ring_grow`, `ring_width`, `glow_width`, `glow_alpha`, `shake_angle`, `shake_turns`, `shake_time`) |
| pool_slide | bước cuộn 140 px, tăng 12% mỗi nhịp (tối đa 3,5 lần), co dãn ở hai đầu | Kho trượt ngang: kéo, ném, cuộn chuột có gia tốc | `ui/screens/slide_rail.gd` (`wheel_step`, `wheel_boost_step`, `wheel_boost_max`, `wheel_edge_give`, `drag_edge_give`, `ease_rate`, `rebound_rate`, `friction`) |
| detail_panel | giá trị `#FFD478`, mức kế `#7BD48A`, thanh mảnh `#F0A43A`; sắt góc là `#867E76` pha 55% màu bậc rồi tối đi 20%, viền các ô `#867E76` | Bảng chi tiết của thẻ: số liệu, số của cấp kế tiếp và thanh mảnh nâng cấp, nút Nâng cấp ngay trên số mảnh | `ui/screens/skill_detail_panel.gd` (`rim_color`, `corner_tint`, `value_color`, `gain_color`, `bar_color`, `panel_size`, `phone_size`, `clip_size`, `phone_clip_size`) |

## Rương trong trận

| Tên | Màu | Dùng ở | Chỗ chỉnh |
| --- | --- | --- | --- |
| chest_pickup_beam | màu của rương (`chest_ash`, `chest_cave`, `chest_inferno`, `chest_dark_point`) | Cột sáng neon cao 2 m trên mỗi rương nằm trên đất (dùng shader của `slot_beam`) | `data/config/chests/*.tres` (`color`), `systems/reward/chest_pickup.gd` (`beam_height`, `beam_radius`, `beam_strength`) |
| sword_drop_beam | lõi `#FFFAEB`, quầng là màu của kiếm (`skill_palette_<kiếm>`, `band`) | Cột sáng từ trời xuống chỗ kiếm của boss rơi: bật ngay khi kiếm bay ra, mảnh lại khi kiếm đã cắm, tắt khi rút kiếm | `art/materials/sword_drop_beam.tres`, `systems/reward/planted_sword.gd` (`beam_strength`, `beam_rest_strength`, `beam_rest_width`) |
| chest_pickup_wood | thân `#6B421F`, viền `#D9A83F` | Thân và viền hòm rương dựng bằng code | `systems/reward/chest_pickup.gd` (`wood_color`, `trim_color`) |
| chest_counter | thân `#6B421F`, nắp `#85572B`, viền `#E8C25A` | Icon rương phía trên thanh máu, góc phải khung nhân vật trên HUD | `ui/hud/parts/chest_counter.gd` (`wood_color`, `lid_color`, `trim_color`) |
| run_end_chests | `#FFD166` | Dòng rương trên màn kết thúc run | `ui/screens/run_end.gd` (`chests_color`) |

## Map Điểm hắc ám

| Tên | Màu | Dùng ở | Chỗ chỉnh |
| --- | --- | --- | --- |
| darkness | tối `#05030B` phủ 56%, mép sáng 1,6 m, tối góc màn hình 0,12 | Lớp tối phủ ngoài các vùng sáng | `art/materials/darkness.tres` (`dark_color`, `edge_m`, `vignette`); bán kính sáng ở `data/config/darkness.tres` |
| dark_eyes | quầng đỏ `#FF140D`, lõi cam nhạt `#FFB880` | Cặp mắt của quái đứng trong tối, mọi loại như nhau | `art/materials/dark_eyes.tres` (`glow_color`, `core_color`, `spread`, `tilt`); cỡ ở `levels/dark_point/build_dark_point.gd` (`eyes.size`) |
| dark_silhouette | tím `#8029D9`, đục 85% | Bóng của boss trong tối, trước khi mất dấu | `art/materials/dark_silhouette.tres` (`albedo_color`) |
| dark_point_shell | khói `#0A0514`, viền tím `#5C3394`, dày 72% | Vỏ bóng quanh quỷ, tan khi bị đánh hết hoặc vào ánh hồn đăng | `art/materials/dark_point_shell.tres` (`smoke_color`, `rim_color`, `thickness`, `drift`) |
| demon_look_soul_lamp | lõi `#EDFFFF`, thân `#40CFFF`, viền tối `#051F33`, bụi `#33475C` | Sóng sáng, cột lửa, tàn lửa khi hồn đăng bùng; đốm lửa bay quanh đèn tắt và ngọn lửa mang theo | `art/vfx/demon/looks/soul_lamp.tres` (`core`, `glow`, `ink`, `dust`) |
| dark_point_lamp_model | mạch sáng `#40CFFF`, lớp than `#17548C`; đá cùng màu bộ đá của map | Trụ hồn đăng: mạch nứt trên thân và lớp than trong bát | màu nằm trong đỉnh của `contents/assets/environment/dark_point/soul_lamp.glb`, độ sáng ở `art/materials/dark_point_stone.tres` (`shine`) |
| dark_point_lamp_call | `#40CFFF`, độ sáng 0.5 | Vòng đất quanh hồn đăng chưa thắp, sáng hơn khi đang mang linh hồn | `art/materials/dark_point_lamp_call.tres` (`color`, `strength`, `pace`, `dashes`); mức gọi ở `systems/darkness/soul_lamp.tscn` (`call_idle`, `call_ready`) |
| dark_point_lamp_flame | lõi `#EDFFFF`, mép `#40CFFF`, quầng `#2980BF` | Lửa của hồn đăng, chập chờn khi sắp hết; cũng là đốm lửa quỷ chết để lại, lửa cháy trên quỷ khi đèn bùng và ngọn lửa mang theo bên chỉ huy (cỡ ở `systems/darkness/carried_flame.tscn`: `least`, `most`) | `art/materials/dark_point_lamp_flame.tres` (`core_color`, `edge_color`, `halo_color`, `strength`); cỡ lửa ở `systems/darkness/soul_lamp.tscn` (`flame_rest`, `flame_most`) |
| dark_point_crystal | gốc `#123488` tới ngọn `#ADEFFF`, cạnh vát `#DDFBFF`; quầng sáng bên trong `#ABEDFF`, vết nứt `#CCF7FF` | Lõi tinh thể giữa kết giới và các mảnh lơ lửng quanh nó | màu mặt cắt nằm trong đỉnh của `contents/assets/environment/dark_point/crystal_core.glb`; phần sáng ở `art/materials/dark_point_crystal.tres` (`brightness`, `light_color`, `light_width`, `light_strength`, `breath`, `crack_color`, `crack_strength`) |
| dark_point_barrier | vòm `#599EFF`, vạch chân `#BFE6FF` | Kết giới bán cầu quanh lõi: sáng ở viền và chân, gần trong suốt ở giữa | `art/materials/dark_point_barrier.tres` (`wall_color`, `line_color`, `rim_power`, `clear_light`, `band_light`) |
| dark_point_barrier_hit | `#B8EBFF` | Gợn sáng và tia trên vòm ở chỗ bị đánh | `art/materials/dark_point_barrier.tres` (`hit_color`, `hit_light`, `ring_speed`, `ring_width`); mạnh yếu ở node `Blockout` của `levels/dark_point/barrier.tscn` (`full_blow`, `great_blow`) |
| dark_point_barrier_worn | nứt `#66CCFF` lõi trắng, lúc sắp vỡ `#FF6B24` | Vết nứt và mảnh rơi khi máu kết giới còn 75 / 50 / 25% | `art/materials/dark_point_barrier.tres` (`crack_color`, `crack_light`, `last_crack_color`, `worn_light`, `worn_flicker`); mốc máu, độ dài vết nứt, số mảnh ở node `Blockout` của `levels/dark_point/barrier.tscn` (`lines`, `crack_reach`, `holes`) |
| dark_point_barrier_shut | màn `#FF1A0F`, vạch chân `#FF3D1F`, mép lan đỏ `#FFB866`, mép lan xanh `#CCF2FF` | Kết giới lúc chặn chỉ huy sau khi đi ra: đỏ lan hai phía từ chỗ đi ra, hết chặn thì xanh lan lại | `art/materials/dark_point_barrier.tres` (`shut_wall_color`, `shut_line_color`, `shut_crest_color`, `open_crest_color`, `crest_width`, `shut_pulse`); thời gian lan ở `levels/dark_point/ring_gate.gd` (`shut_seconds`, `open_seconds`) |
| dark_point_ground | xám lạnh, thấy dưới ánh sáng tím của map; sàn từ `#171816` tới `#55594F`, vùng quanh kết giới `#21221F` tới `#52554C` | Mặt đất phẳng, vết loang và vết nứt chỉ là hình vẽ | `art/materials/dark_point_floor.tres` (`ground_dark`, `ground_light`, `ground_size`); texture `art/textures/dark_point_floor.png` |
| dark_point_cracks | lòng khe tối 6%, nét nứt trong texture mờ 92%, tro `#70746B`, mảng cháy `#0F100F` | Khe nứt có chiều sâu giả, mảng tro và mảng cháy trên sàn; mặt đất vẫn phẳng | `crack_depth`, `relief`, `crack_shade`, `crack_fade`, `ash`, `scorch`, `ash_amount`, `scorch_amount` ở `art/materials/dark_point_floor.tres` và `dark_point_road.tres` (chỉnh bằng ground lab); depth map `art/textures/dark_point_*_relief.png` |
| dark_point_marks | đá lát cổ `#1C1D1A` tới `#707465`, rãnh cào `#121311` tới `#5F6358`, máu khô `#26100D` | Vết cào, sàn đá cổ và vệt máu kéo về bệ tế, nằm sát mặt sàn | `mark_dark`, `mark_light`, `stain`, `depth_share` ở `art/materials/dark_point_claws.tres`, `dark_point_paving.tres`, `dark_point_drag.tres` (chỉnh bằng ground lab); vị trí ở `levels/dark_point/build_dark_point.gd` (`CLAWS`, `PAVING`, `DRAGS`) |
| dark_point_spawn | đất cháy `#160D17` tới `#6B406B`, gân `#5C1462` | Nền vùng spawn của bốn lane | `spawn_dark`, `spawn_light`, `spawn_vein`, `spawn_size` ở `art/materials/dark_point_floor.tres` và `dark_point_road.tres` (chỉnh bằng ground lab); texture `art/textures/dark_point_spawn.png` |
| dark_point_road | từ `#1A1A18` tới `#52554C`, mép hòa vào màu sàn | Vệt đất xói mòn của lane và vùng đất mòn quanh kết giới, chìm vào sàn khi không có quái | `art/materials/dark_point_road.tres` (`track_dark`, `track_light`, `track_start`, `track_end`; mọi thông số `ground_*`, `hub*`, `spawn*` giữ giống `dark_point_floor.tres`). Chỉnh bằng scene `tests/dark_point_ground_lab.tscn` (F6), nó ghi cả hai file; texture `art/textures/dark_point_lane_track.png`, `dark_point_hub.png` |
| dark_point_lane_awake | tím `#B60BFF`, rune lúc ngủ `#6B5C85` | Lane đã có quái: crystal trên cọc đá bén lửa từng cái từ vùng spawn vào, vết nứt sáng theo | `art/materials/dark_point_lane_glow.tres`, `dark_point_lane_rune.tres`, `dark_point_lane_flame.tres` (`core_color` `#F2D9FF`, `edge_color`, `flare`, `catch_speed`); khoảng cách cọc và cỡ lửa ở `levels/dark_point/lane_guide.gd` |
| dark_point_stone | đá `#302F34`, mặt trên `#4D4B51`, tro `#65626A`, cột `#2A292F`, đá đẽo `#69656A`, rễ `#29262A`, xương `#7C7468`; tinh thể `#40CFFF`, khe bệ tế `#931A30` | Mọi model của map: màu nằm ở đỉnh mesh, dùng chung một vật liệu | màu từng loại ở file Blender của map; độ sáng chung ở `brightness`, `tint`, `shine` trong `art/materials/dark_point_stone.tres` (`tint` `#FAFFE0` bớt ánh tím) |
| dark_point_light | nền trời, ánh sáng nền và đèn hướng tím nhạt | Ánh sáng chung của map | `levels/dark_point/build_dark_point.gd` (`_build_look`), chạy lại builder để ghi vào level |

## Quân quỷ của Điểm hắc ám

| Tên | Màu | Dùng ở | Chỗ chỉnh |
| --- | --- | --- | --- |
| demon_body | da đỏ sẫm `#6B2126`, da tím đen `#332445`, xương `#CCB894`, sắt `#454A59`, đá `#4D4057` | Thân các boss quỷ dựng bằng khối, bệ tế, khung cổng | `art/materials/demon_skin.tres`, `demon_hide.tres`, `demon_bone.tres`, `demon_iron.tres`, `demon_stone.tres` |
| demon_flesh | da tím xám `#3A3149` tới `#675B73`, xương `#8F8998`, nội tạng `#622339`, màu nằm sẵn ở đỉnh lưới của từng model | Da, xương và nội tạng của Bệ hiến tế sống và 7 boss map 3 | `art/materials/demon_flesh.tres` (`albedo_color` nhuộm hoặc làm tối cả đàn; viền sáng `#B847FF` chỉnh ở `rim_color`, `rim_strength`, `rim_width`, `rim_below`), vân ở `art/textures/demon_flesh.png` |
| boss_hide | Long hậu: da `#4F2B40`, xương `#CCB58F`, vải và cánh `#851726`; Xích long: da `#383028`, xương `#6E604A`, vải và cánh `#661F17`; Kiếm khách: da `#252B3E`, xương `#9EADBF`, vải và cánh `#5C0D17`; Tư tế: da `#544A37`, xương `#D1BF99`, vải và cánh `#800A0F`; Quỷ vương: da `#2B212E`, xương `#9E7861`, vải và cánh `#4F0A12` | Màu riêng và lớp chi tiết gần (mảng da dày, nếp gân, vệt mài) của 5 boss map 3 | `skin_color`, `bone_color`, `cloth_color`, `recolor` (0 giữ màu đỉnh của model), `hide_contrast`, `hide_relief`, `hide_shine`, `plate_share`, `rim_strength` ở `art/materials/brood_queen_hide.tres`, `chained_dragon_hide.tres`, `abyss_duelist_hide.tres`, `hierophant_body.tres` (cùng `hierophant_flesh.tres`, `hierophant_hide.tres`), `demon_lord_hide.tres` (cùng `demon_lord_cape.tres`, `demon_lord_wing.tres`); lúc chết: `brood_queen_burn.tres`, `demon_lord_ash.tres`; texture vẽ bằng `tools/textures/make_boss_hide.py` |
| demon_sinew | mỗi quỷ một màu, nằm sẵn ở đỉnh lưới: Kẻ hiến thân `#8C877F`, Kẻ hút năng lượng `#34507E`, Kẻ đổi mạng `#8E5F6A`, Quỷ bắn tỉa `#28272F`, Thiên thạch quỷ `#7A6A48`, Kẻ mở cổng `#573A80`, Quỷ miễn nhiễm `#3A695F`, Xác chồng `#656637`, Quỷ xác khổng lồ `#6B4A36`, Lò lửa sống `#4E2422`, Quỷ bẻ vũ khí `#4A4056`; xương `#665E5C` tới `#A89D8D` | Da, cơ, xương và nội tạng của 10 quân quỷ và Quỷ xác khổng lồ | `art/materials/demon_sinew.tres` (`albedo_color` nhuộm hoặc làm tối cả đàn, `grain_depth` độ nổi của vân; viền sáng `#B847FF` chỉnh ở `rim_color`, `rim_strength`, `rim_width`, `rim_below`), vân da và xương ở `art/textures/demon_sinew.png` |
| demon_boss_glow | máu `#7C0F27`, vết nứt mai `#B3203F`, trứng nở `#5B4590` | Chậu máu và tim máu của Huyết tế sư, vết nứt của Chúa quỷ ở pha 2, ổ trứng mở của Long hậu | `art/materials/demon_gore.tres`, `demon_crack.tres`, `demon_sac.tres` (`emission_energy_multiplier`) |
| demon_eye | `#FF315D` | Mắt của các quân quỷ | `art/materials/demon_eye.tres` (`emission_energy_multiplier`) |
| demon_glow | cam `#FF6B14` (rồng non, trứng, thiên thạch), tím `#B840FF` (cổng, gai), tím lạnh `#9274D6` (thiên thạch, hút năng lượng), đỏ `#F21F40` (hiến tế), xanh ngọc `#4DA88A` (miễn nhiễm), đỏ tím `#6B1238` (dịch tiêu hóa) | Mắt, chi tiết phát sáng và gai bắn lên từ đòn, mỗi màu một nhóm cơ chế | `art/materials/demon_ember.tres`, `demon_void.tres`, `demon_magic.tres`, `demon_blood.tres`, `demon_ward.tres`, `demon_bile.tres` |
| demon_bile_ring | viền `#9E2457`, nền `#52082B` mờ 18% | Vòng hơi độc quanh Lò lửa sống, hiện cả trong tối | `art/materials/demon_bile_ring.tres` (`rim_color`, `fill_color`, `rim_width`, `tongues`, `speed`) |
| demon_bile_pool | viền `#B32E66`, nền `#4D0829` mờ 62% | Vũng dịch tiêu hóa hình nón Lò lửa sống phun ra | `art/materials/demon_bile_pool.tres` |
| demon_gore_ring | viền `#9E1A38`, nền `#59081F` mờ 45% | Vũng máu thịt của Xác chồng, làm chậm chỉ huy | `art/materials/demon_gore_ring.tres` |
| demon_ward_ring | viền `#73E6BF`, nền mờ 7% | Vòng quanh Chúa quỷ | `art/materials/demon_ward_ring.tres` |
| demon_altar_ring | viền `#F2264D`, nền mờ 20% | Vòng rune trên bệ tế cố định | `art/materials/demon_altar_ring.tres` |
| demon_cast_bar | đầy `#F259FF`, nền `#0D0514` | Thanh gồng trên đầu quân quỷ, hiện cả trong tối | `art/materials/demon_cast_bar.tres` (`fill_color`, `back_color`) |
| blind_veil | phủ `#0A0314` 45% | Màn nhòe khi chỉ huy bị mù | `art/materials/blind_veil.tres` (`reach`, `tint`, `dim`) |
| black_dragon_fire | `#4D0F6B` | Gai lửa đen bật lên khi Xích long ra đòn | `art/materials/black_dragon_fire.tres` |
| black_dragon_fire_pool | viền `#9E57F2`, nền `#330847` mờ 72% | Vùng cháy lửa đen của Xích long | `art/materials/black_dragon_fire_pool.tres` |
| black_dragon_ground | mép cháy `#B857FF`, khe lửa `#8C1FB8`, vỏ đá `#21082E` 86% | Đất cháy và dải đất đang bị phun của Hắc long: vỏ đá cháy nứt, mép rách còn đỏ lửa | `art/materials/black_dragon_ground.tres` (`rim_color`, `fire_color`, `fill_color`, `rim_width`, `torn`) |
| black_dragon_vein | lấy từ look `dragon_claw`, họng lấy từ look của chiêu | Ánh sáng chạy dọc cánh, gai lưng, móng và họng Hắc long | `art/materials/black_dragon_vein.tres` (`pulses`, `pace`, `ember`) |
| brood_queen_ward | vỏ `#59FFCC` mờ 16%, đường nối `#59FFCC`, chỗ bị đánh `#E0FFF5` | Vòm vảy che rồng non của Long hậu | `art/materials/brood_queen_ward.tres` |
| brood_queen_ward_mote | `#80E3C7` (từ `ward.tres`) | Mảnh sáng bay quanh vòm vảy che rồng non | `art/materials/brood_queen_ward_mote.tres` |
| brood_queen_guard_ring | viền `#59FFCC`, nền mờ 35% | Vòng dưới rồng non đang được che | `art/materials/brood_queen_guard_ring.tres` |
| brood_queen_prey_ring | viền `#FF33BF`, nền mờ 35% | Vòng quanh con quỷ Long hậu sắp ăn | `art/materials/brood_queen_prey_ring.tres` |
| abyss_duelist_seal | viền `#BF33FF` 80%, nền `#4D0880` 22%, lúc nổ `#F5DBFF` | Dấu ấn của Lùi bẫy | `art/materials/abyss_duelist_seal.tres` |
| abyss_duelist_ring | viền `#FF9E1F`, nền `#470D05` 28%, sáng `#FFF2C7`; khi chỉ huy ra ngoài `#FF2914` | Mặt đất vòng Thách đấu: mép cháy, dấu kiếm xoay, hai kiếm chéo | `art/materials/abyss_duelist_ring.tres` |
| abyss_duelist_fence | lấy từ look của vòng, lúc nổi giận lấy từ look `abyss` | Màn lửa và kiếm cắm quanh vòng Thách đấu, dây lửa giữ người ra ngoài | `art/materials/abyss_duelist_fence.tres` (`calm_height`, `wrath_height`, `strength`), `abyss_duelist_ring_sword.tres`, `entities/enemy/demon/boss/abyss_duelist/duel_look.tres` |
| abyss_duelist_echo | thân `#1F053D`, viền `#CC66FF` | Ảnh kiếm | `art/materials/abyss_duelist_echo.tres` |
| demon_lord_plate | `#262133` | Giáp của Chúa quỷ | `art/materials/demon_lord_plate.tres` |
| demon_lord_spirit | thân `#17052B` 72%, viền `#B847FF` | Dư ảnh của Chúa quỷ | `art/materials/demon_lord_spirit.tres` (`wind`, `bends`, `wind_speed`) |
| demon_lord_fire | khe lửa `#B81252`, tim lửa `#FFC2DB`, đất cháy `#0D030A` 66% | Mặt đất cháy do kiếm Chúa quỷ | `art/materials/demon_lord_fire.tres` (`rim_width`, `detail`) |
| demon_lord_wing_fire | khe lửa `#9E33FF`, tim lửa `#F5DBFF`, đất cháy `#09030F` 66% | Mặt đất cháy do cánh và bóng rồng | `art/materials/demon_lord_wing_fire.tres` (`rim_width`, `detail`) |
| demon_lord_shadow | viền `#9429F2`, nền `#05000A` 72% | Bóng đổ khi Chúa quỷ nhảy lên, và khi nó lẩn trong bóng tới sát cáo | `art/materials/demon_lord_shadow.tres` |
| shadow_dragon_hide | da tím xám, viền sáng `#B847FF`, chỗ tan `#05030D` | Thân Ảnh long, chỗ thân chìm vào bóng và vỡ thành mảnh | `art/materials/shadow_dragon_hide.tres` (`rim_strength`, `edge_strength`, `splinters`, `dark_height`) |
| shadow_dragon_light | lấy từ look `shadow` | Sáng gai lưng, móng, cổ họng, viền cánh | `art/materials/shadow_dragon_light.tres` (`strength`); `spine_light` trong `shadow_dragon_model.tscn` |
| shadow_dragon_stain | viền `#9940FF`, lõi viền `#DBBDFF`, nền `#05030D` 93% | Vệt bóng chỗ Ảnh long lặn, trồi, tách, đổi chỗ, đốm tay bóng | `art/materials/shadow_dragon_stain.tres` (`swirl`, `vein_light`, `uneven`, `fog`, `fog_height`) |
| shadow_dragon_night | viền `#B847FF`, nền `#05030D` mờ 62% | Màn đêm | `art/materials/shadow_dragon_night.tres` |
| shadow_dragon_eclipse | viền `#B880FF`, lõi `#DBBDFF` | Vòng báo trước Nhật thực, chỗ trồi, hai đầu Đổi chỗ | `art/materials/shadow_dragon_eclipse.tres` (`pieces`) |
| shadow_dragon_halo | viền `#9E6BF2`, lõi `#DBBDFF`, nền `#6B578C` mờ 7% | Mép vùng sáng còn lại khi Nhật thực | `art/materials/shadow_dragon_halo.tres` |
| shadow_dragon_spike | chân `#05030D`, thân `#6B24DB`, cạnh `#B840FF` | Gai bóng từ đất | `art/materials/shadow_dragon_spike.tres` |
| shadow_dragon_tear | lấy từ look `shadow` | Đường rách không gian, vết cắt đứng, vết nứt trước khi trồi | `art/materials/shadow_dragon_tear.tres` (`rim_share`, `glow_strength`) |
| umbra_smoke | texture nhiễu (đỏ: cuộn khói, lục: sợi, lam: vết nứt), màu lấy từ look | Khói bóng, sóng mặt đất, vệt đớp và cào, mảnh bóng của Ảnh long | `art/textures/umbra_smoke.png` (vẽ bằng `tools/textures/make_umbra_smoke.py`), `art/materials/umbra_{smoke,wave,slash,scrap,thread}.tres` (`density`, `edge_light`) |
| dragon_stream_sign | đỏ `#FF2D2D` như `telegraph_ring`, nền mờ 14% | Dải đỏ di động dưới luồng phun của rồng | `art/materials/dragon_stream_sign.tres` (`fill_alpha`) |
| shadow_dragon_fall | lấy từ look `shadow_mist` | Cột hơi khi bay lên phun xuống | `art/materials/shadow_dragon_fall.tres` (`body_radius`, `foot_radius`, `density`) |
| shadow_dragon_rush | lấy từ look `shadow` | Dải ribbon Lao bóng | `art/materials/shadow_dragon_rush.tres` |
| shadow_dragon_shade | viền `#9940FF` 75%, nền `#05030D` 92% | Bóng đầu rồng chạy trước khi Lao bóng | `art/materials/shadow_dragon_shade.tres` |
| shadow_dragon_trail | viền `#9940FF`, nền `#05030D` mờ 82% | Vệt Lao bóng | `art/materials/shadow_dragon_trail.tres` |
| sacrifice_hierophant_ring | viền `#8C081A` 60%, nền mờ 5% | Vòng tế mang theo | `art/materials/sacrifice_hierophant_ring.tres` |
| sacrifice_hierophant_mark | viền `#FF598C`, nền mờ 14% | Vòng dưới con quỷ bị chọn, Huyết ấn tử | `art/materials/sacrifice_hierophant_mark.tres` |
| sacrifice_hierophant_leash | viền `#FF4073` | Độ dài Xích máu | `art/materials/sacrifice_hierophant_leash.tres` |
| sacrifice_hierophant_shield | lõi `#FFB8BD`, thân `#DB0F2B`, tối `#4D030F` | Khiên máu quấn thành dòng khi bệ còn đứng, lõm chỗ bị đánh | `art/materials/sacrifice_hierophant_shield.tres` (`body_alpha`, `stream_alpha`, `dent`) |
| chained_dragon_iron | `#804224` | Vòng cổ, cùm và xích | `art/materials/chained_dragon_iron.tres` |
| chained_dragon_bond | `#0D0814`, ánh `#6B1AB8` | Xích đen nối với quỷ | `art/materials/chained_dragon_bond.tres` |
| demon_look_blood | lõi `#FFB8BD`, thân `#C70F29`, viền tối `#29030A`, bụi `#4C292E` | Mọi hiệu ứng đòn của Kẻ đổi mạng, Xác chồng, Quỷ bắn tỉa, Huyết tế sư | `art/vfx/demon/looks/blood.tres` (`core`, `glow`, `ink`, `dust`) |
| demon_look_void | lõi `#F5DBFF`, thân `#9E33FF`, viền tối `#140524`, bụi `#453857` | Mọi hiệu ứng đòn của Kẻ mở cổng, Thiên thạch quỷ, Kẻ hút năng lượng, cánh Chúa quỷ | `art/vfx/demon/looks/void.tres` (`core`, `glow`, `ink`, `dust`) |
| demon_look_offering | lõi `#FFB2DB`, thân `#991A6B`, viền tối `#1A031A`, bụi `#402942` | Mọi hiệu ứng đòn của Kẻ hiến thân, Bệ hiến tế sống | `art/vfx/demon/looks/offering.tres` (`core`, `glow`, `ink`, `dust`) |
| demon_look_bile | lõi `#FF9E4C`, thân `#B81F57`, viền tối `#2B0521`, bụi `#4A2B3D` | Mọi hiệu ứng đòn của Lò lửa sống | `art/vfx/demon/looks/bile.tres` (`core`, `glow`, `ink`, `dust`) |
| demon_look_bone | lõi `#FFFAE6`, thân `#E6D1A8`, viền tối `#2B211A`, bụi `#736657` | Mọi hiệu ứng đòn của Quỷ xác khổng lồ | `art/vfx/demon/looks/bone.tres` (`core`, `glow`, `ink`, `dust`) |
| demon_look_ward | lõi `#E0FFF5`, thân `#40D1A8`, viền tối `#052621`, bụi `#405C57` | Mọi hiệu ứng đòn của Quỷ miễn nhiễm, khiên che con của Long hậu | `art/vfx/demon/looks/ward.tres` (`core`, `glow`, `ink`, `dust`) |
| demon_look_iron | lõi `#F5FAFF`, thân `#99A6BD`, viền tối `#171A21`, bụi `#54545C` | Mọi hiệu ứng đòn của Quỷ bẻ vũ khí | `art/vfx/demon/looks/iron.tres` (`core`, `glow`, `ink`, `dust`) |
| demon_look_dragonfire | lõi `#FF9938`, thân `#8C1FB8`, viền tối `#170521`, bụi `#382B42` | Mọi hiệu ứng đòn của Hắc long | `art/vfx/demon/looks/dragonfire.tres` (`core`, `glow`, `ink`, `dust`) |
| demon_look_dragon_claw | lõi `#C870FF`, thân `#8C1FB8`, viền tối `#170521`, bụi `#382B42` | Cào, đớp, quét đuôi, đập cánh, dậm đất và hào quang của Hắc long: tím, không có cam | `art/vfx/demon/looks/dragon_claw.tres` (`core`, `glow`, `ink`, `dust`) |
| demon_look_dragon_void | lõi `#A884FF`, thân `#6B24DB`, viền tối `#170521`, bụi `#241C38` | Gầm tối của Hắc long, không có cam | `art/vfx/demon/looks/dragon_void.tres` (`core`, `glow`, `ink`, `dust`) |
| dragon_fx | lấy từ look của Hắc long, giữa lửa là tím sáng `#B847FF` | Luồng phun, ngọn lửa, khói, quầng sáng, vệt chém, sợi năng lượng, luồng gió, vòng gầm, không khí méo; vân lấy từ `art/textures/dragon_noise.png` | `art/materials/dragon_breath.tres`, `dragon_flame.tres`, `dragon_blaze.tres`, `dragon_ring.tres`, `dragon_slash.tres` (`bright_color`), `dragon_smoke.tres` (`thick`), `dragon_halo.tres`, `dragon_stream.tres`, `dragon_gust.tres`, `dragon_haze.tres` |
| dragon_trail | báo trước `#FF263E`, còn lại như `black_dragon_ground` | Vệt cháy nối liền của Lướt đuổi và Phun lửa bám theo | `art/materials/dragon_trail.tres` |
| dragon_meteor_rock | đá `#1A0D1F`, khe nứt lấy từ look | Lõi thiên thạch của Hắc long | `art/materials/dragon_meteor_rock.tres` (`slag_color`) |
| black_dragon_hide | viền `#B847FF`, còn lại là màu vẽ sẵn trên model | Da, vảy và màng cánh Hắc long | `art/materials/black_dragon_hide.tres` (`relief`, `shine`, `rim_strength`, `rim_on_wings`) |
| dragon_portal | lấy từ look `dragonfire`, viền tím sáng `#B847FF` | Cổng trên không bắn ra thiên thạch của Bay vòng rải lửa | `art/materials/dragon_portal.tres` (`bright_color`) |
| black_dragon_burn | mép cháy `#C770FF`, đốm nóng `#FF9938`, than `#0D0512` | Da Hắc long cháy rụi khi chết | `art/materials/black_dragon_burn.tres` (`edge_color`, `heat_color`, `char_color`, `edge`, `flakes`) |
| dragon_omen | đỏ `#FF263E`, nền `#59000F` | Vòng cảnh báo dưới thiên thạch và chỗ Hắc long đáp | `art/materials/dragon_omen.tres` (`red`, `deep`, `marks`) |
| demon_look_brood | lõi `#F7E3FF`, thân `#B536FF`, viền tối `#1F0538`, bụi `#4D3D61` | Mọi hiệu ứng đòn của Long hậu, rồng non | `art/vfx/demon/looks/brood.tres` (`core`, `glow`, `ink`, `dust`) |
| demon_look_abyss | lõi `#FFCCC7`, thân `#B20D2E`, viền tối `#17031A`, bụi `#402B3B` | Mọi hiệu ứng đòn của Kiếm quỷ vực sâu | `art/vfx/demon/looks/abyss.tres` (`core`, `glow`, `ink`, `dust`) |
| demon_look_shadow | lõi `#DBBDFF`, thân `#6B24DB`, viền tối `#05030D`, bụi `#211A33` | Mọi hiệu ứng đòn của Ảnh long | `art/vfx/demon/looks/shadow.tres` (`core`, `glow`, `ink`, `dust`) |
| demon_look_shadow_mist | lõi `#9961EB`, thân `#33126B`, viền tối `#05030D` | Sương của chiêu Phun hơi khóa kỹ năng | `art/vfx/demon/looks/shadow_mist.tres` (`core`, `glow`, `ink`) |
| demon_look_chain | lõi `#FFC766`, thân `#F2420F`, viền tối `#1A0D0A`, bụi `#54453D` | Mọi hiệu ứng đòn của Xích long | `art/vfx/demon/looks/chain.tres` (`core`, `glow`, `ink`, `dust`) |
| demon_look_lord | lõi `#FFC2DB`, thân `#A80F4C`, viền tối `#0F0317`, bụi `#38293D` | Mọi hiệu ứng đòn của Chúa quỷ | `art/vfx/demon/looks/lord.tres` (`core`, `glow`, `ink`, `dust`) |
| demon_fx | lấy từ look của từng con | Va chạm, năng lượng tụ, sợi nối, vệt chém, bụi, luồng phun dùng chung | `art/materials/demon_impact.tres`, `art/materials/demon_charge.tres`, `art/materials/demon_beam.tres`, `art/materials/demon_sweep.tres`, `art/materials/demon_dust.tres`, `art/materials/demon_breath.tres`, `art/materials/demon_mist.tres` |
| demon_ground_sign | lấy từ look của từng con | Mạch, vết xước, vết nứt, khe đất, vòng hút và hơi phun của nhóm đánh mặt đất | `art/materials/demon_life_trader_vein.tres`, `art/materials/demon_mana_leech_vein.tres`, `art/materials/demon_mana_leech_drain.tres`, `art/materials/demon_blade_breaker_scratch.tres`, `art/materials/demon_pile_giant_crack.tres`, `art/materials/demon_corpse_pile_vein.tres`, `art/materials/demon_corpse_pile_rift.tres`, `art/materials/demon_living_furnace_inhale.tres`, `art/materials/demon_living_furnace_breath.tres` |
| brood_queen_egg_shell | vỏ `#D1C2DB`, vết nứt `#C24DFF` | Trứng rồng | `art/materials/brood_queen_egg_shell.tres` |
| brood_queen_egg_ring | viền `#C766FF`, nền `#6B1AB8` | Vòng dưới trứng đã đẻ | `art/materials/brood_queen_egg_ring.tres` |
| brood_queen_portal | màu lửa của `brood_queen_flame` | Lòng cổng gọi con | `art/materials/brood_queen_portal.tres` |
| brood_queen_fire | `#6B1FB3`, ánh `#9E33FF` | Gai lửa của Long hậu, đốm trên trứng và rồng non | `art/materials/brood_queen_fire.tres` |
| brood_queen_fire_pool | màu lửa của `brood_queen_flame`, vỏ cháy sém từ `#1F0538` | Vùng cháy của Long hậu | `art/materials/brood_queen_fire_pool.tres` |
| brood_queen_feeding | lõi `#FFD1F0`, thân `#FF33BF` | Sợi nối và ánh hồi máu khi Ăn quỷ | `entities/enemy/demon/boss/brood_queen/feeding_look.tres` |
| brood_queen_ribbon, brood_queen_link | lõi `#F7E3FF`, thân `#B536FF`, viền `#1F0538` (từ `brood.tres`) | Vệt cào, cung quật đuôi, vệt bay, cánh xoáy của cổng; đường nối trứng, vệt trứng bay | `art/materials/brood_queen_ribbon.tres`, `art/materials/brood_queen_link.tres` |
| brood_queen_veil | như trên, mờ 42% | Sóng đẩy của Quật đuôi | `art/materials/brood_queen_veil.tres` |
| brood_queen_breath | như trên, nhạt ở miệng tới gần đen ở cuối luồng | Luồng lửa Long hậu và rồng non | `art/materials/brood_queen_breath.tres` |
| brood_queen_flame | lõi `#F7E3FF`, thân `#B536FF`, khói `#1F0538` | Lửa quanh ổ, trên vũng cháy, cột lửa, cầu lửa | `art/materials/brood_queen_flame.tres` |
| brood_queen_glow | lõi `#F7E3FF`, quầng `#B536FF` | Quầng sáng quanh lửa, cú đánh, cổng | `art/materials/brood_queen_glow.tres` |
| brood_queen_burn | da như `demon_flesh`, mép cháy `#B536FF` | Thân Long hậu cháy tan khi chết | `art/materials/brood_queen_burn.tres` |
| brood_queen_light | màu theo chiêu: lửa, xanh ngọc khi Che con, hồng khi Ăn quỷ | Ánh sáng trên cánh, gai đuôi, móng, họng, viền ổ | `art/materials/brood_queen_light.tres` |
| brood_queen_egg_piece | `#D1C2DB`, ánh `#C24DFF` | Mảnh vỏ trứng khi nở | `art/materials/brood_queen_egg_piece.tres` |
| shadow_dragon_rim | thân `#05030D`, viền `#9940FF` | Tay bóng, mảnh bóng, dải trói | `art/materials/shadow_dragon_rim.tres`, `art/materials/shadow_dragon_shroud.tres` |
| shadow_dragon_double | gai `#4D406B`, viền thân `#6B5494` mờ, gai đất `#3D2E5C`; look riêng tối hơn bản thật | Phân thân Ảnh long | `art/materials/shadow_dragon_double_hide.tres`, `art/materials/shadow_dragon_double_spine.tres`, `art/materials/shadow_dragon_double_spike.tres`, `entities/enemy/demon/boss/shadow_dragon/shadow_double_look.tres` |
| chained_dragon_links | sắt `#804224`, nóng `#FF4D0F` | Xích vẽ trong chiêu, mắt xích văng | `art/materials/chained_dragon_links.tres` |
| chained_dragon_fire_chains | `#FF8C29` 85% | Xích dưới lửa Hơi trói | `art/materials/chained_dragon_fire_chains.tres` |
| chained_dragon_post | viền `#FF9933`, nền `#1A0D0A` | Điểm cắm Cọc xích | `art/materials/chained_dragon_post.tres` |
| chained_dragon_hide | lấy từ màu đỉnh của model, nhân `#BDC29E`; viền `#B847FF`; lúc chết than `#120B0A`, rìa `#F2420F` | Da tím xám của Xích long, hóa than và vỡ vụn khi chết | `art/materials/chained_dragon_hide.tres` |
| chained_dragon_irons | sắt `#804224`, mặt sáng `#E6AD80`, nóng `#FF4D0F`, lõi `#FFC766` | Vòng cổ, cùm, chùy đuôi, xích cánh; cọc của lồng dùng `chained_dragon_stake` | `art/materials/chained_dragon_irons.tres`, `art/materials/chained_dragon_stake.tres` |
| chained_dragon_cracks | lấy từ look `chain` | Vết nứt trên mặt, thân và hơi nóng trên sừng | `art/materials/chained_dragon_cracks.tres` |
| chained_dragon_scorch | muội `#1A0D0A`, nứt `#FF6B1A`, viền `#8C1F0A`, xích `#FF4D0F` | Đất cháy của Hơi trói | `art/materials/chained_dragon_scorch.tres` |
| chained_dragon_stone | đá `#453B38`, mặt sáng `#85736B` | Đất và đá bật lên | `art/materials/chained_dragon_stone.tres` |
| iron_fx | lấy từ look `chain`; khói ngả về xám đất `#45454D` | Khói, lửa, chớp, sóng đất, vệt xích, khe nứt, quả lửa tụ và luồng hơi, đều vỡ theo texture nhiễu `art/textures/iron_noise.png` | `art/materials/iron_smoke.tres`, `art/materials/iron_smoke_hot.tres`, `art/materials/iron_plume.tres`, `art/materials/iron_flash.tres`, `art/materials/iron_wave.tres`, `art/materials/iron_trail.tres`, `art/materials/iron_streak.tres`, `art/materials/iron_rift.tres`, `art/materials/iron_charge.tres`, `art/materials/iron_breath.tres` |
| iron_spike | sắt `#331F14`, mặt sáng `#8C4D2B` | Gai sắt trồi lên, ăn sáng thật | `art/materials/iron_spike.tres` |
| chained_dragon_bond_ring | viền `#990D1F`, nền `#08030A` | Vòng dưới quỷ bị nối và chỉ huy bị móc | `art/materials/chained_dragon_bond_ring.tres` |
| chained_dragon_dive_shadow | `#050305` | Bóng dưới Bổ nhào | `art/materials/chained_dragon_dive_shadow.tres` |
| abyss_duelist_fx | lấy từ look `abyss` | Gợn phản đòn; sóng kiếm của Chúa quỷ | `art/materials/abyss_duelist_ripple.tres`, `art/materials/abyss_duelist_wave.tres` |
| abyss_blade | lấy từ look của chiêu | Lưỡi chém khối 3D: lõi, thân, sống tối, mép rách | `art/materials/abyss_blade.tres` (`heat`, `core_width`, `ink_from`, `torn`) |
| abyss_trail | lấy từ look của kiếm | Vệt để lại đúng đường lưỡi kiếm đi qua | `art/materials/abyss_trail.tres` (`strength`) |
| abyss_ground | lấy từ look của chiêu | Vết nứt và ánh sáng trào lên từ khe | `art/materials/abyss_rift.tres` (`hot_width`), `art/materials/abyss_gush.tres` (`strength`, `rise_time`, `sink_time`) |
| abyss_scar | muội `#080509`, than lấy từ look của chiêu | Vết cháy sém mà đòn chém để lại trên đất | `art/materials/abyss_scar.tres` (`soot`, `hot_width`, `grains`) |
| abyss_stone | đá `#211C26`, mặt sáng `#6B5C7A` | Đất bật và đá văng | `art/materials/abyss_stone.tres` (`foot_heat`) |
| abyss_crystal | thân `#0D040A`, mặt sáng `#381424`, ánh lấy từ look | Gai tinh thể, kiếm nhỏ bay trên ấn bẫy | `art/materials/abyss_crystal.tres` (`crystal`, `foot_heat`) |
| abyss_fire | lấy từ look của chiêu | Lửa thành từng lưỡi khối: cột lửa, lửa bám kiếm, vòng lửa Thách đấu | `art/materials/abyss_fire.tres`, `art/materials/abyss_blade_fire.tres`, `art/materials/abyss_duelist_fence.tres` (`pace`, `bend`, `whip`, `white_to`, `black_from`) |
| abyss_aura | lấy từ look `abyss` | Vết nứt sáng trên lưỡi kiếm lúc nén lửa, trên giáp lúc thủ thế | `art/materials/abyss_aura_blade.tres`, `art/materials/abyss_aura_armour.tres` (`crack_width`, `vein_strength`, `rim_strength`) |
| abyss_stream | lấy từ look của chiêu | Dòng năng lượng xoắn ở Đấu cuối, dây lửa của Thách đấu | `art/materials/abyss_stream.tres` (`twist`, `apart`, `strand_width`) |
| abyss_bits | lấy từ look của chiêu | Tàn lửa, mảnh vỡ, sóng đất thấp | `art/materials/abyss_ember.tres`, `art/materials/abyss_chip.tres` (`brightness`), `art/materials/abyss_shock.tres` |
| abyss_duelist_ash | thân `#120308`, viền cháy `#FF383D` | Mảnh thân và thanh kiếm cháy thành tro khi Kiếm quỷ vực sâu chết | `art/materials/abyss_duelist_ash.tres` (`flakes`, `burn`) |
| abyss_duelist_ghost | thân `#21030D`, viền `#FF3847` | Bóng để lại khi lao, nhảy, lùi | `art/materials/abyss_duelist_ghost.tres` |
| demon_lord_fx | lấy từ look của chiêu | Ấn dưới chân lúc làm lễ, ngọn lửa, màn tối của Mắt vực thẳm | `art/materials/demon_lord_seal.tres`, `art/materials/demon_lord_dark.tres` |
| lord (look) | lõi `#FFC2DB`, thân `#A80F4D`, mép `#0F0317` | Đòn đánh và sát thương của Chúa quỷ | `art/vfx/demon/looks/lord.tres` |
| lord_magic (look) | thân `#B847FF` | Cổng, ấn và phép của Chúa quỷ | `art/vfx/demon/looks/lord_magic.tres` |
| lord_spikes (look) | thân `#D15CFF` | Gai tinh thể Chúa quỷ đẩy lên | `art/vfx/demon/looks/lord_spikes.tres` |
| demon_lord_cape | vải nhân `#9E4D66`, viền `#800D33` 0,35 | Áo choàng Chúa quỷ | `art/materials/demon_lord_cape.tres` (`rim_strength`) |
| demon_lord_wing | nhân `#CC9ECC`, viền `#9E33FF` 0,6 | Cánh Chúa quỷ | `art/materials/demon_lord_wing.tres` (`rim_strength`) |
| demon_lord_armour_cracks | lấy từ look `lord` | Vết nứt sáng trên giáp lúc giáp sắp vỡ | `art/materials/demon_lord_armour_cracks.tres` (`cracks`, `crack_width`, `vein_strength`) |
| demon_lord_links | sắt `#333040`, ánh lấy từ look | Mắt xích của Chúa quỷ | `art/materials/demon_lord_links.tres` (`spacing`, `pace`, `ember`) |
| demon_lord_eye | lòng `#1C0526`, mống `#A80F4D`, con ngươi `#FFC2DB` | Mắt vực thẳm | `art/materials/demon_lord_eye_ball.tres`, `demon_lord_eye_iris.tres`, `demon_lord_eye_core.tres` |
| demon_lord_warp | rìa `#A80F4D` | Méo hình khi trúng Mắt vực thẳm | `art/materials/demon_lord_warp.tres` (`strength`) |
| demon_lord_soul | lấy từ look `void` | Linh hồn bị hút | `art/materials/demon_lord_soul.tres` (`size`) |
| abyss_blaze | lấy từ look của chiêu | Lửa đứng trên đất: vệt chém, vòng lửa, vệt lướt | `art/materials/abyss_blaze.tres` (`pace`, `white_to`, `black_from`) |
| abyss_portal | lấy từ look của chiêu | Khe nứt không gian | `art/materials/abyss_portal.tres` (`widest`, `ragged`) |
| demon_lord_ash | vết nứt và mép cháy `#A80F4D`, tim lửa `#FFC2DB` | Thân Chúa quỷ khi chết, cháy thành tro | `art/materials/demon_lord_ash.tres` (`detail`, `edge_width`) |
| abyss_soft | lấy từ look của chiêu (look có bật `soft`) | Lửa, khói, vệt chém, sóng, vết nứt, tia dạng mềm của Chúa quỷ | `art/materials/abyss_soft_*.tres`, màu theo nhiệt ở `art/shaders/abyss_vapour.gdshaderinc` |
| abyss_soft_stone | đá `#1A161F`, ánh `#4D4259` | Đá bật lên quanh đòn của Chúa quỷ | `art/materials/abyss_soft_stone.tres` (`veins`, `foot_heat`) |
| abyss_soft_crystal | lõi `#09030B`, ánh `#2B1A36` | Gai tinh thể của Chúa quỷ | `art/materials/abyss_soft_crystal.tres` (`veins`, `foot_heat`) |
| blood_palette | máu khô `#7C0F27`, phép `#C70F29`, lõi `#FFB8BD`, máu đông `#29030A`, con mồi `#FF598C`, hư không `#B8146B` | Vai trò từng màu của Huyết tế sư: máu thường sẫm và ít sáng, máu phép tươi và có lõi hồng, máu đông gần đen, xương và thịt không phát sáng | `art/vfx/demon/looks/blood.tres`, `art/vfx/demon/looks/void_blood.tres` |
| blood_surface | không có màu riêng | Bề mặt gồ ghề và ánh ướt của mọi hiệu ứng máu, tia máu bắn và sương | `art/textures/blood_flow.png`, `art/textures/blood_burst.png`, `art/textures/blood_crown.png`, `art/textures/blood_wisp.png` (tạo bằng `tools/vfx/make_blood_textures.py`); `rough_flow`, `gloss` trong từng material |
| blood_splash | lấy từ look của chiêu | Tia máu bắn từng khung: nổ ra mọi phía, tóe lên từ đất | `art/materials/blood_splash_burst.tres`, `art/materials/blood_splash_crown.tres` |
| blood_bits | lấy từ look của chiêu | Giọt máu có đuôi, mảnh máu đông, sương máu, vệt sau giọt và cầu máu | `art/materials/blood_liquid.tres`, `art/materials/blood_clot.tres`, `art/materials/blood_mist.tres`, `art/materials/blood_tail.tres` (`inner`, `wobble`, `lit`, `density`) |
| blood_thread | lấy từ look của chiêu | Sợi máu: một sợi chính có cục máu chạy, hai sợi mảnh quấn quanh | `art/materials/blood_thread.tres` (`sag_metres`, `bead_gap`, `twist`, `thin`) |
| blood_slash | lấy từ look của chiêu | Cung chém của lưỡi hái: lõi hồng ở mép, thân đỏ, lưng đen đông đặc | `art/materials/blood_slash.tres` (`core_width`, `ink_from`) |
| blood_ground | lấy từ look của chiêu | Gai máu đông mọc lên rồi tan, vũng máu, bốn kiểu vành (mảnh, có gai, có ký hiệu, sương), tường máu thấp | `art/materials/blood_spike.tres`, `art/materials/blood_puddle.tres`, `art/materials/blood_wave_thin.tres`, `art/materials/blood_wave_thorn.tres`, `art/materials/blood_wave_signs.tres`, `art/materials/blood_wave_mist.tres`, `art/materials/blood_surge.tres` (`rise_time`, `stand_time`, `sink_time`, `thick`, `tongues`) |
| blood_shapes | lấy từ look của chiêu | Thân cầu máu, mây máu Đổi mạng, cột máu Vòng tế, mạch sáng dưới da | `art/materials/blood_orb.tres`, `art/materials/blood_cloud.tres`, `art/materials/blood_column.tres`, `art/materials/blood_veins.tres` (`per_metre`, `vein_width`) |
| blood_portal | miệng `#B8146B`, mép sáng `#FF8CCC`, lòng `#030005` | Đốm đen mở ra như vết thương | `art/materials/blood_portal.tres` |
| blood_void | thân `#0D0516`, mặt sáng `#3B1F54`, mạch `#B8146B` | Bàn tay từ đốm đen | `art/materials/blood_void.tres` |
| hierophant_body | máu `#C70F29`, tối `#33050F` | Máu trong chậu ngực, dòng máu trên thân, ba giọt quay quanh, mạch trên lưỡi hái, đống xác mềm bên dưới, tấm da ở lưng (viền tím giảm còn 0.35) | `art/materials/hierophant_basin.tres`, `art/materials/hierophant_spill.tres`, `art/materials/hierophant_drop.tres`, `art/materials/hierophant_scythe_veins.tres`, `art/materials/hierophant_flesh.tres`, `art/materials/hierophant_hide.tres` |
| hierophant_circles | viền `#E6142E` và `#B80A24` | Vòng ấn trên không của Mưa máu, rễ mạch dưới chỗ Dựng bệ | `art/materials/hierophant_sky_circle.tres`, `art/materials/hierophant_roots.tres` |
| demon_hierophant_drain | viền `#FF1F33`, mạch `#D90A24`, nền `#73000F` 30% | Vòng tế lúc hút máu | `art/materials/demon_hierophant_drain.tres` |
| demon_hierophant_victim | viền `#FF598C`, mạch `#F21F59`, nền `#CC001F` 42% | Dưới con quỷ bị chọn, hai chỗ Đổi mạng | `art/materials/demon_hierophant_victim.tres` |
| demon_hierophant_seal | `#F21A38`, nền `#38000F` 40% | Ấn tử | `art/materials/demon_hierophant_seal.tres` |
| demon_hierophant_circle | viền `#B80A24`, nền `#33000A` 35% | Dưới bệ và kẻ hiến tế trồi lên | `art/materials/demon_hierophant_circle.tres` |
| demon_hierophant_band | mép `#FF1A33`, lõi `#29000A` 50%, chỗ đã qua `#9E0517` 62%; vành vừa nổ `#CC0A21` | Vành của Tự hiến cuối | `art/materials/demon_hierophant_band.tres`, `art/materials/demon_hierophant_struck.tres` |
| demon_hierophant_blood | `#E61433`, lõi `#FFC7CC` | Vòng xoáy quanh cầu máu, xích quấn chỉ huy | `art/materials/demon_hierophant_whirl.tres`, `art/materials/demon_hierophant_coil.tres` |
| demon_rite | lấy từ look của từng con | Vòng tế, vệt dẫn, vòng ký hiệu, khe nứt, thành sáng và xác tan của nhóm nghi lễ, đánh xa | `art/materials/demon_offerling_rite.tres`, `art/materials/demon_offerling_trail.tres`, `art/materials/demon_altar_runes.tres`, `art/materials/demon_altar_wake.tres`, `art/materials/demon_altar_wall.tres`, `art/materials/demon_husk.tres`, `art/materials/demon_warden_rite.tres`, `art/materials/demon_warden_rift.tres`, `art/materials/demon_warden_snare.tres`, `art/materials/demon_warden_snap.tres`, `art/materials/demon_ward_runes.tres`, `art/materials/demon_ward_fist.tres`, `art/materials/demon_ward_wall.tres`, `art/materials/demon_meteor_omen.tres`, `art/materials/demon_stalker_perch.tres`, `art/materials/demon_stalker_lock.tres` |
| demon_warden_rift | lấy từ look `void`: lõi `#F5DBFF`, vệt xoáy `#9E33FF`, lòng `#140524` | Khe lúc niệm và cổng của Kẻ mở cổng, dùng chung một hình | `art/materials/demon_warden_rift.tres` (`open_width`, `open_height`, `ragged`, `speed`); cỡ và chỗ đứng ở `systems/demon/demon_portal.tscn` |
| demon_elite_wave | lấy từ look của từng con | Vòng sóng có khe hở của lõi Lò lửa sống | `art/materials/demon_elite_wave.tres` (`crest`, `wake`, `strength`) |
| ward_totem | look `blood` | Cột ấn đỏ của Quỷ miễn nhiễm và vòng của nó | `entities/enemy/demon/elite/ward_totem.tscn` (`look`) |
| demon_stalker_trail | vệt `#FF1F42` 60%, lõi `#FFC7CC` 95% | Vệt sau gai của Quỷ bắn tỉa | `art/materials/demon_stalker_trail.tres`, `demon_stalker_trail_core.tres`; dài và rộng ở `entities/enemy/demon/thorn.tscn` |
| seal_counter | rune `#DB406B`, vòng `#593366` | Bộ đếm Hắc ấn dưới khung trạng thái | `ui/hud/parts/seal_counter.gd` (`rune_color`, `ring_color`, `plate_offset`) |

## Chiêu của quân thường (map 1)

| Tên | Màu | Dùng ở | Chỗ chỉnh |
| --- | --- | --- | --- |
| enemy_arrow_rain | `#EDDBB8` | Mũi tên rơi của mưa tên (Cung thủ tinh anh) | `art/materials/enemy_arrow_rain.tres` |
| enemy_arrow_rain_zone | `#FF2D2D` đục 18% | Đĩa đỏ mờ dưới vùng mưa tên | `art/materials/enemy_arrow_rain_zone.tres` |
| enemy_shot_tracer | `#FFD98C` đục 95% | Vệt đạn khi Xạ thủ tinh anh bắn | `art/materials/enemy_shot_tracer.tres` |
| assassin_smear | không màu | Viền nhòe của Sát thủ khi tàng hình và thời gian hiện, ẩn | `art/characters/stealth_model.gd` (`hidden_smear`, `fade_seconds`) |
| enemy_fire_pool | lõi `#F23814`, viền `#FF5229`, tối `#6B0505` | Vùng cháy của Lính cảm tử tinh anh và Đội trưởng, đỏ hơn Bom lửa của Chỉ huy | `art/materials/enemy_fire_pool.tres` |
| enemy_bomb | thân `#240A0A`, phát sáng `#FF3814` | Ngòi cháy của bom lửa Đội trưởng | `art/materials/enemy_bomb.tres` |
| enemy_scythe_trail | `#99FF8C` đục 45% | Vệt xoáy quanh lưỡi hái đang bay | `art/materials/enemy_scythe_trail.tres` |
| enemy_guard_shield | `#FFF7D9` / `#FAB340` / `#8C470D` | Khiên nửa vòng của Lực sĩ tinh anh | `art/materials/enemy_guard_shield.tres` |
| enemy_guard_crack | `#805C33` / `#4D3017` | Vết nứt đất còn lại sau đòn phản, không sáng | `art/materials/enemy_guard_crack.tres` |
| enemy_guard_dust | `#D1AD73` | Bụi đòn phản và chớp khi khiên vỡ | `art/materials/enemy_guard_dust.tres` |
| enemy_holy_ring | `#FFD459` đục 40% | Vòng đất thánh quanh Hiệp sĩ | `art/materials/enemy_holy_ring.tres` |
| enemy_holy_cue | `#BFF266` đục 70% | Đốm sáng trên đồng minh được hồi máu | `art/materials/enemy_holy_cue.tres` |
| enemy_ward_shell | `#FFFAE0` / `#FFD973` / `#996B1A` | Vỏ khiên một đòn của Hiệp sĩ tinh anh | `art/materials/enemy_ward_shell.tres` |
| enemy_ward_burst | `#FFE68C` đục 85% | Chớp khi khiên một đòn vỡ | `art/materials/enemy_ward_burst.tres` |
| enemy_slash_grunt | lõi `#5C6978`, mép `#FFF5DE`, viền tinh anh `#B35CFF` | Cung chém và mũi đâm của Lính bộ | `art/materials/enemy_slash_grunt.tres` |
| enemy_slash_rider | lõi `#5C4029`, mép `#FFEDCC`, viền tinh anh `#B35CFF` | Quạt chém của Kỵ binh | `art/materials/enemy_slash_rider.tres` |
| enemy_cut_assassin | lõi `#331C5C`, mép `#B8173D`, viền tinh anh `#B35CFF` | Vệt cắt của Sát thủ | `art/materials/enemy_cut_assassin.tres` |
| enemy_shade_assassin | thân `#2B1C4D`, viền `#992452` | Tàn ảnh khi Sát thủ lướt | `art/materials/enemy_shade_assassin.tres` |
| enemy_smoke_assassin | `#3B2661` | Khói dồn dưới chân Sát thủ | `art/materials/enemy_smoke_assassin.tres` |
| enemy_spark | `#FFF5DE` | Tia chữ thập lúc trúng, ánh chạy dọc kiếm Lính bộ, chớp cú húc | `art/materials/enemy_spark.tres` |
| enemy_spark_wine | `#F2335C` | Đường cắt lóe trên Chỉ huy khi Sát thủ chém trúng | `art/materials/enemy_spark_wine.tres` |
| enemy_dust_earth | `#8F7354` | Bụi khối của Kỵ binh | `art/materials/enemy_dust_earth.tres` |
| enemy_breath | `#DBD9D1` | Hơi thở của ngựa | `art/materials/enemy_breath.tres` |
| enemy_scar | `#17120F` đục 50% | Vết xước và dấu vó tối trên đất, không còn gây sát thương | `art/materials/enemy_scar.tres` |
| enemy_shade_phantom | thân `#401A6B`, viền `#C77AFF` | Bóng ma kỵ sĩ của Kỵ binh tinh anh | `art/materials/enemy_shade_phantom.tres` |
| enemy_vanish | thân tro `#756E7A`, viền than hồng `#ED9E4D` | Quân tan thành tro khi boss của wave chết | `art/materials/enemy_vanish.tres` |
| enemy_wind_rider | mũi `#FFFAEB`, vệt gió `#F2F2EB`, vệt tinh anh `#B35CFF` | Luồng gió bị xé quanh Kỵ binh khi húc | `art/materials/enemy_wind_rider.tres` |
| enemy_wind_phantom | mũi `#DBADFF`, vệt gió `#9952F2` | Luồng gió của bóng ma kỵ sĩ | `art/materials/enemy_wind_phantom.tres` |
| enemy_blast | lõi `#DB4D12`, mép `#FFCC59`, viền tinh anh `#B35CFF` | Quầng nổ chạy tới đúng bán kính vùng trúng: Lính cảm tử, Đội trưởng, bom; tia văng bom con | `art/materials/enemy_blast.tres` |
| enemy_bomb_shell | `#211C1F` | Vỏ bom của Đội trưởng và mảnh vỏ khi vỡ | `art/materials/enemy_bomb_shell.tres` |
| enemy_bomb_seed | `#FFEDBD` | Hạt sáng trên bom hột nhãn và bom con | `art/materials/enemy_bomb_seed.tres` |
| enemy_flame | `#FF801F` | Đuôi lửa và lửa văng của bom lửa | `art/materials/enemy_flame.tres` |
| enemy_arrow_dust | lõi `#998061` đục 12%, mép `#DBC299` đục 50% | Vòng bụi mỗi đợt mưa tên chạm đất | `art/materials/enemy_arrow_dust.tres` |
| enemy_rock | `#735945` | Phiến đá trồi lên của đòn phản | `art/materials/enemy_rock.tres` |
| cave_mana_link | dây `#336BFF` đục 90%, hạt sáng `#DBFAFF` | Đường truyền mana từ pha lê tới khiên của Kẻ Trồng Pha Lê | `levels/cave/enemies/fx/cave_mana_link.tres` (`cord_color`, `bead_color`, `energy`, `bead_width`) |
| cave_lock_beam | `#66E6FF` đục 20% | Tia pha lê khóa trụ | `cave_anchor.gd` (`LOCK_BEAM`) |
