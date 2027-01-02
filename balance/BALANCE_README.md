# Cân bằng: cách làm và công cụ

Số cân bằng không gõ tay từng ô. Mục tiêu (XP, gold và độ khó theo wave, số nhát kiếm để hạ quân, % máu chỉ huy mỗi đòn, thời gian hạ boss) nằm trong `balance.xlsx`. `tools/balance/model.py` tính số từ mục tiêu, `tools/balance/generate.py` ghi ra `.tres`, `tools/balance/check_targets.py` kiểm lại trên file game nạp. Bot chơi thay người để đo phần model không tính được, và log của người chơi thật được vẽ cạnh bot để so.

Mỗi lần đổi số, ghi một mục vào `BALANCE_LOG.md`.

## 1. Mục tiêu

Sheet trong `balance.xlsx` (`generate.py` không đọc các sheet này):

| Sheet | Nội dung |
| --- | --- |
| `targets` | Các số của người chơi mẫu và các khoảng chấp nhận của bộ kiểm (bảng dưới) |
| `target_levels` | Mỗi wave: `xp` và `gold` người chơi mẫu nhận, `level_end` là cấp cuối wave mà tổng `xp` tới đó cho ra, `budget` là tổng `spawn_cost` quân |
| `target_groups` | Nhóm C/B/A của từng quân, vị trí trong nhóm (`hp_factor`), trần damage một đòn theo % máu chỉ huy; `blows`, `siege`, `boss_siege` là số đòn một con đánh trúng chỉ huy, trúng thành ở wave thường, trúng thành ở wave boss (đo từ bot) |
| `target_roster` | Quân của từng khối 3 wave và wave quân mới ra lần đầu |
| `target_units` | Số quân từng loại của wave đặt tay (`wave`, `enemy_id`, `count` trước khi nhân `enemy_count_mult`). Wave có dòng ở đây không dùng `budget` và `target_roster` để xếp quân, và không bị kiểm theo `swing_max` về độ khó. Hiện là cả 18 wave |
| `target_boss` | Hệ số `hp_tune` nhân vào máu boss model tính cho từng wave boss, đặt theo thời gian hạ boss đo được ở người chơi thật (thiếu dòng thì là 1); `max_hit_pct` là trần đòn mạnh nhất của boss theo phần `commander_hp`, máu tối đa của chỉ huy đo trong report bot ở wave đó (trung vị `commander_max_hp`); để trống `max_hit_pct` thì không giới hạn, để trống `commander_hp` thì dùng máu model tính ở cấp đầu wave; `dmg_tune` nhân vào damage boss sau khi đã hạ theo trần (thiếu thì là 1); `hit_rate` là damage mỗi giây bot gây lên boss, tính bằng số nhát kiếm trần |
| `target_skills` | Mỗi rank C, B, A, S một dòng: `cooldown` của skill chủ động giữ ở rank đó, `dps`, cỡ vùng đánh `radius` (hoặc `width`, `range` cho vệt chém) |

Khóa chính trong `targets`:

| Khóa | Giá trị | Nghĩa |
| --- | --- | --- |
| `kill_share_commander` | 1.0 | Phần quân chỉ huy đánh trúng (nhận XP ×`xp_commander_pct`) và kết liễu (nhận đủ gold). 1.0 là người chơi tự tay đánh gần hết quân, đúng như bot đo |
| `hit_uptime` | 0.6 | Phần thời gian người chơi trung bình chém trúng boss |
| `boss_avg_seconds` | 37.5 | Thời gian người chơi trung bình hạ boss trước `hp_tune`; người mạnh khoảng 30 s, người yếu khoảng 60 s. Boss nổi giận sau 30 s đánh (`GameConfig.boss_timer_base`, mọi wave boss như nhau; màn 1 là 45 s, `enrage_time` trong `campaign.tres`), gold boss vẫn trả đủ (`enrage_reward_mult` 1.0) |
| `group_center_C/B/A` | 3 / 5 / 7.5 | Máu tâm nhóm tính theo damage một nhát kiếm trần ở cấp đầu wave: chết ở nhát 3 / 5 / 7 của combo |
| `damage_fill_C/B/A` | 1.0 / 0.9 / 0.9 | Damage một đòn đặt bằng bao nhiêu phần trần của nhóm (C 4%, B 10%, A 6% máu chỉ huy; Suicide Squad 10%, Assassin 20%) |
| `structure_dmg_linear/quadratic` | 0.0768 / 0.00437 | Đường damage quân đánh Fortress và tower, riêng với đường đánh chỉ huy |
| `swing_max` | 0.10 | XP, gold và độ khó được nhấp nhô, nhưng không wave nào thấp hơn wave trước quá 10%, và ba wave nào cũng hơn ba wave trước đó |
| `boss_swing_max` | 0.30 | Như trên cho độ khó của wave có boss, nới hơn vì mỗi boss một kiểu và model chỉ ước lượng thô; số đo của bot mới quyết định |
| `gold_tolerance`, `gold_total_max` | 0.02 / 18000 | Sai số gold mỗi wave và trần gold cả map |
| `difficulty_second/health/fortress` | 1.5 / 100 / 300 | Điểm độ khó của một wave: mỗi giây 1.5, mỗi thanh máu chỉ huy mất 100, mỗi thanh máu thành mất 300 |
| `wave_seconds`, `wave_seconds_hit` | 20 / 0.184 | Ước lượng số giây một wave thường: 20 giây cộng 0.184 giây mỗi nhát kiếm cần |
| `boss_blows_second`, `boss_siege` | 0.05 / 0.03 | Boss đánh trúng 0.05 đòn mỗi giây và lấy 3% máu thành |
| `boss_hp_scale_endless` | 1.8133 | Số cuối của `boss_hp_scale`, cho mọi boss endless |
| `damage_scale_from/to`, `damage_scale` | 3 / 12 / 0.8 | Waves 3-12 nhân damage quân (lên chỉ huy và công trình) với hệ số này |
| `damage_scale2_from/to`, `damage_scale2` | 13 / 18 / 0.75 | Khoảng thứ hai, thay khoảng đầu ở waves 13-18; không để damage nhảy vọt khi khoảng đầu hết. Damage không bao giờ thấp hơn wave trước |
| `level_cap_default` | 50 | Trần cấp mặc định (`data/config/meta_shop/cmd_level_cap.tres`) |
| `reroll_price_max` | 200 | Không mốc giá reroll nào vượt số này |

Đường cấp: wave 3 cấp 13, wave 6 cấp 21, wave 9 cấp 28, wave 12 cấp 34, wave 15 cấp 40, wave 18 cấp 45.

Những số không đi qua `generate.py` thì sửa tay và `check_targets.py` vẫn kiểm: `GameConfig.boss_hp_scale` và `GameConfig.boss_dmg_scale` (model in ra khi chạy), độ hiếm thẻ và giá reroll trong `data/config/reward_config.tres`, trần cấp trong `cmd_level_cap.tres`.

## 2. Model

`model.py` tính theo cấp đầu wave của đường mục tiêu:

- Máu quân: tâm nhóm × `hp_factor` × damage một nhát ở cấp 0; `hp_mult` của wave bám damage kiếm theo cấp, nên số nhát giữ nguyên suốt run.
- Damage quân: trần nhóm × `damage_fill`; `dmg_mult` bám máu chỉ huy theo cấp, nên % máu mỗi đòn giữ nguyên.
- Damage vào Fortress và tower: `structure_dmg_mult`, đường riêng; `common/structure_damage.gd` đổi đòn của quân sang đường này khi trúng công trình. Sau wave `structure_slow_from` (12) đường này chỉ tăng `structure_slow_share` (0.5) phần. Boss đánh thành còn nhân `GameConfig.boss_fortress_damage_mult` (0.7).
- Roster: giữ tổng `spawn_cost` mỗi wave như kịch bản cũ, quân mới ra 2 con ở wave đầu, các loại khác xoay vòng trong khối, tối đa 5 loại mỗi wave.
- Thưởng của wave đặt tay: `xp_mult`, `gold_mult` dùng chung cho mọi map nên model giữ nguyên, và ghi `xp_share`, `gold_share` của wave vào sheet `waves` (`WaveScript`): phần thưởng mỗi con trả, sao cho cả wave vẫn đúng cột `xp`, `gold`. Danh vọng và tỉ lệ rơi Mithril đi theo `xp_share`.
- XP và gold mỗi wave khác: `xp_mult`, `gold_mult` sao cho người chơi mẫu nhận đúng cột `xp`, `gold` của `target_levels`. Dòng quân nhả lẻ giữa các đợt đang tắt (`cycle_trickle_chance` = 0); bật lên thì model tính thêm 1 con mỗi `cycle_trickle_interval` giây trong `spawn_duration` cho phần wave có dòng này. Thưởng dọn sớm (tối đa 200 gold và 3 Mithril mỗi chu kỳ, không XP) cố ý không tính.
- Máu boss: `boss_hp_scale` có một số cho mỗi wave, dùng cho boss nào ra ở wave đó, sao cho người chơi trung bình hạ boss trong `boss_avg_seconds` nhân `hp_tune` của wave. Boss khác cỡ (giáp + lõi) thì nhanh hay chậm hơn theo đúng tỉ lệ cỡ. Con nào đánh thực tế khó hay dễ hơn hẳn những con khác thì bù bằng `boss_hp_by_look` trong `GameConfig` (Đồ Tể 0.85, Thiết Bích 1.15, tới wave 18; boss endless không dùng).
- Damage boss: `boss_dmg_scale` cũng có một số cho mỗi wave: hạ đòn mạnh nhất của boss đánh đau nhất (sau khi nhân `dmg_mult` của wave, chưa tính enrage) xuống dưới `max_hit_pct` của `commander_hp`, làm tròn xuống số nguyên; wave không có trần giữ 1. Hiện là 15% cho wave 3-12, rồi 16%, 17.5%, 19% cho wave 13-15 để đòn mạnh nhất tăng đều. Sau đó nhân `dmg_tune` của wave trong `target_boss` (hiện 0.9). Hazard Trial nhân thêm hệ số này trước `hazard_boss_damage_mult`.
- Số quân: mỗi wave gửi tối đa `GameConfig.wave_max_units` (35) quân; ba map còn lại xếp tối đa 30 (`MOST_UNITS` trong `tools/cave/gen_waves.py`), tính cả `enemy_count_mult` và dòng quân nhả nền. Wave vượt mức thì `model.fit_units` bỏ bớt quân rẻ và dồn phần dư vào quân mạnh hơn, mỗi loại giữ ít nhất 2 con. Quân tách ra hoặc được gọi thêm (slime con, quân boss gọi) không tính.
- Boss: sheet `waves` không ghi boss. Mỗi run tự bốc lịch boss từ seed (`systems/wave/boss_schedule.gd`): 2-4 boss giữa run (`mid_boss_min/max`) ở wave 3-15, cách nhau ít nhất 3 wave, mỗi con tối đa một lần, lấy từ `boss_pool` của chế độ; wave cuối luôn là `final_boss`. Endless sau đó cứ 5 wave một boss. Quân đi cùng boss: xem mục dưới. Boss trả `boss_gold_share` x `boss_reward_share` (0.95 x 0.8) gold của wave và 70% XP của wave (`boss_xp_share`). Quân đi cùng trả gold như quân cùng loại ở wave thường cùng vị trí và chia phần XP còn lại; con nào không bị giết thì không trả. Boss ra wave nào thì run cũng nhận gần cùng XP, còn gold nhiều hơn khi hạ được nhiều quân đi cùng.
- Độ khó: `model.difficulty` ước lượng điểm độ khó của từng wave từ số nhát kiếm cần và số đòn quân đánh trúng, `check_targets.py` kiểm theo `swing_max`. `tests/wave_bot_export.py` tính cùng công thức đó trên số bot đo được, nên hai bên so được với nhau. Thẻ người chơi đang cầm không nằm trong điểm này, nên đổi đường gold thì phải chạy lại bot.
- Skill chủ động: mỗi skill có hai rank theo thẻ (rank gốc trong `reward_config.tres` và rank trên nó). Cd lấy theo rank (`tier_cooldowns` trong `reward_config.tres`, khớp cột `cooldown` của `target_skills`). Trong run mỗi skill chủ động và bị động chỉ có một cấp, nên mỗi khóa trong sheet `skills` có một dòng (cấp 1); thẻ chỉ số vẫn ba cấp. Rank trên đọc dòng `<khóa>_high` trong sheet `skills` khi có. `tools/balance/skill_model.py` tính damage một lần dùng lên một quân đứng trong vùng, chia cho chu kỳ (cd cộng thời gian hiệu ứng giữ cd lại), rồi nhân các khóa damage của từng rank cho khớp `dps` của rank đó (sai số `skill_dps_tolerance`), giữ tỉ lệ giữa các khóa. Vùng đánh bằng cỡ của rank. Skill cố ý mạnh hay yếu hơn rank của nó thì khai trong `skill_model.py`, theo skill hoặc theo từng rank: `TARGET_SHARE` là phần `dps` của rank mà skill phải đạt, `AREA_SCALE` là hệ số nhân vùng đánh (sau khi cộng `AREA_SHIFT`). Chỉ sửa số trong sheet `skills` mà không khai ở đó thì `model.py` sẽ kéo số về lại mức của rank. Chấn Địa rank B dùng chung dòng `damage` với bản C cho cú đập, `wave_damage` của shockwave bù phần còn lại (`SHARED_KEYS` trong `skill_model.py`). Thiêu đốt của Bom lửa rank B (`burn_damage` trong `burn_duration` giây mỗi nhịp cháy) là phần cộng thêm, không tính vào dps chuẩn. Kiếm Vũ là ước lượng: 2 lần trúng mỗi giây lúc đuổi, 3 kiếm trúng khi phóng, 2 vết nứt ở đòn kết; damage mỗi kiếm nhân theo tốc độ bay (`speed_ref`, kẹp `speed_mult_min` đến `speed_mult_max`).
- Damage vào công trình: ngoài đường `structure_dmg_mult` của wave, mỗi quân có `structure_damage_mult` riêng (cột trong sheet `enemies`, mặc định 1). Assassin là 0.5 vì nó bỏ qua chỉ huy và đi thẳng vào thành.

### Trong game, ngoài `model.py` (wave 1-18)

Các luật này chạy trong game, hai luật đầu và luật về đường đọc `ScaleConfig` (`data/config/scale_config.tres`), hai luật sau đọc `GameConfig`:

- Số quân: wave thường gửi `enemy_count_mult` (1.4) lần số quân của `wave_script.tres`, làm tròn. Mỗi con của flag chỉ trả một phần thưởng (gold, XP, Danh vọng, tỉ lệ rơi Mithril) sao cho tổng thưởng cả wave bằng lúc 1x, nên các cột `xp_mult`, `gold_mult` của model vẫn đúng. Dòng quân nhả nền không đổi.
- Tinh anh: mỗi wave thường có `elite_per_wave_min`-`elite_per_wave_max` (1-2) con tinh anh, nằm trong `elite_tail_share` (25%) quân cuối wave. Máu x`elite_hp_mult` (2.5), damage lên chỉ huy và tower x`elite_damage_mult` (1.5), damage lên thành x`elite_fortress_damage_mult` (1.07, cả endless), to x`elite_size` (1.5), có cột sáng tím. Wave boss không có.
- Đường: số điểm spawn của một wave theo `wave_lanes` (từ wave, ít nhất, nhiều nhất), kể cả wave boss: wave 1-4 một đường, wave 5-8 một hoặc hai, wave 9-14 hai, wave 15-18 một tới ba. Wave 1-2 luôn là đường chính; wave boss luôn có đường chính vì boss ra ở đó. Bản đồ có ít đường hơn thì dùng hết số đang có; Điểm hắc ám theo `lane_clusters` của chế độ.
- Quân đi cùng boss: bằng số quân của wave ấy khi không có boss, tối đa `boss_escort_count` (29), ít hơn wave thường một loại. Ra từng tốp `boss_group_size` (3) con cách nhau `boss_group_interval` (8 giây), tốp đầu ra cùng boss, và chỉ ra khi còn đủ chỗ dưới `boss_escort_max_alive` (3) con sống, tức là tốp trước chết hết thì tốp sau mới ra. Mỗi loại bỏ qua chỉ huy (Sát thủ, Lính cảm tử) nhiều nhất `boss_escort_ignore_max` (1) con, từ tốp thứ tư trở đi (`boss_ignore_from_group`). Boss chết thì hàng chờ bị xóa và mọi quân còn lại tan biến, không trả thưởng.
- Gọi wave sau: khi wave đang đánh ra hết quân và còn `cycle_call_left` (5) con, wave sau tới sau `cycle_early_warning` (3 giây), nên mấy con cuối đánh chung với tốp đầu của wave sau. Trước wave boss thì phải hết quân bỏ qua chỉ huy mới gọi, để không con nào đứng phá thành một mình lúc đang đánh boss. Chế độ nào cần số khác thì đặt `GameModeData.cycle_call_left` (Điểm hắc ám là 3).

### Endless (wave 19 trở đi)

Không đi qua `model.py`; sinh trong game bằng `ScaleConfig` (`data/config/scale_config.tres`, nhóm Endless) và cột `tier`, `endless_weight` của `data/waves/wave_table.tres`:

- Các công thức theo số wave (ngân sách, thời lượng, tốc độ, loại quân được ra) đọc wave cộng `endless_wave_offset` (12), nên wave 19 mạnh bằng wave 31 của map 30 wave cũ.
- Mỗi wave thường có 1 loại quân C, 2 loại B, 1-2 loại A (tối đa 5 loại), ngân sách chia theo `endless_share_a/b/c`; quân C tối đa `endless_c_max_units` con nên Grunt và Suicide Squad hiếm. Ngân sách là công thức thường nhân `endless_budget_mult`.
- Máu và damage không theo luật số nhát: bắt đầu từ hệ số wave 18 rồi tăng mỗi wave theo `endless_hp_*`, `endless_dmg_*`.
- Mỗi wave tự chọn 30-50% quân tinh anh (to hơn, máu và damage cao hơn: `endless_elite_*`).
- Wave boss chọn Bulwark hoặc Centipede 50-50, một phần boss to hơn và nhiều máu hơn (`endless_boss_big_*`). Mỗi wave boss có `endless_hidden_boss_chance` (25%) ra Necromancer thay boss đó, tối đa một lần trong mỗi `endless_hidden_boss_block` (20) wave: 19-38, 39-58...; Necromancer không có bản to, không có giờ nổi giận và không kéo vào Hazard Trial.

## 3. Lệnh

Chạy từ gốc repo. Cần Python 3.13 và `openpyxl`.

```
python tools/balance/model.py --dry-run      # in số model sẽ ghi, không ghi gì
python tools/balance/model.py                # ghi sheet enemies, waves, wave_rewards, skills
python tools/balance/skill_model.py          # in dps và vùng đánh của mọi skill theo rank
python tools/balance/generate.py             # sinh .tres
python tools/cave/gen_waves.py               # script wave của Vực Băng, sau khi đổi script chính
python tools/dark_point/gen_waves.py         # script wave của Điểm hắc ám, sau khi đổi script chính
python tools/balance/check_targets.py        # kiểm mọi mục tiêu trên file game nạp
python -m unittest discover -s tools/balance -p "test_*.py"
```

`model.py` in kèm `GameConfig.boss_hp_scale` và `GameConfig.boss_dmg_scale` để chép vào `autoload/game_config.gd`. `check_targets.py` in mỗi mục tiêu trượt một dòng và thoát mã 1.

## 4. Bot chơi cả run: `tests/wave_bot.tscn`

Bot chơi `main.tscn` như người chơi chủ động và ghi một dòng JSON mỗi run. Không có gì vào save, cloud hay bảng xếp hạng.

```powershell
$godot = "D:\Godot\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe"
& $godot --headless --path . res://tests/wave_bot.tscn -- --seed=1 --waves=30 --out="$env:TEMP\wave_bot.jsonl"
```

Tham số: `--seed=N`, `--waves=N`, `--mode=frontline|afk`, `--speed=1..3`, `--no-early` (không gọi wave sớm), `--soak`, `--keep-alive`, `--cap-upgrades=N`, `--game-mode=endless|campaign|nightmare|cave|dark_point`, `--bosses=3:gatebreaker,9:iron_wall,18:night_blade` (ép boss ra đúng wave, để so wave boss với wave bên cạnh), `--out=PATH`. Bỏ `--headless` để xem bot chơi: bấm sang cửa sổ khác thì bot vẫn chạy, bấm Esc để dừng. Biến môi trường: `BOT_TRACE=1` in vết quyết định của bot; `BOT_FORTRESS_HP=N@W` đặt máu thành còn N khi wave W bắt đầu, để thử phần sửa thành.

Bot chơi thế nào:
- Chọn mục tiêu theo thứ tự: boss đang nhắm thành hoặc tower, quân sát thành (12 m), quân đã vượt qua chỉ huy trong 35 m quanh thành, boss đang nhắm chỉ huy, quân gần nhất. Đi tới điểm gần nhất trên hitbox, đi theo navmesh.
- Né đòn có telegraph (vòng nổ, vòng dậm, nhát chém), 0.2 s trước đòn.
- Mua thẻ mỗi 2 s game: thẻ bị động trước, rồi thẻ chủ động cho tới khi đủ ô, rồi thẻ nâng tower, cuối cùng thẻ chỉ số. Skill chỉ có một cấp và skill đang giữ không ra lại, nên khi đủ ô (chủ động hoặc bị động) bot thay skill hạng thấp nhất của nhóm đó bằng thẻ hạng cao hơn trên bàn. Trong lúc chờ đủ gold để thay, bot chỉ mua thẻ bị động còn ô trống. Reroll khi bàn không có thẻ nào đáng mua dù đủ tiền.
- Giữ đủ 3 bình máu, uống khi máu dưới 40%. Thành dưới 50% thì về sửa khẩn cấp; trong thành mà thành dưới 60% thì mua sửa toàn bộ.
- Luôn gọi wave sớm khi nút hiện.

Chế độ chơi (`--game-mode`, mặc định `endless`) quyết định luật, wave và map: `campaign`, `endless`, `nightmare` ở map thành trì, `cave` ở map hang băng, `inferno` ở map Hỏa Ngục, `dark_point` ở map Điểm hắc ám. Campaign, nightmare, cave, inferno và dark_point dừng ở wave 18 dù `--waves` lớn hơn, không đánh boss ẩn sau đó; endless chơi tiếp. Bot không vào Hazard Trial và không chơi thử thách sinh tồn sau campaign. Ở dark_point bot vẫn đánh quân đứng trong tối và không hiến máu ở bệ tế sống. Tên chế độ sai thì bot thoát với mã 2. Dòng kết quả có đúng các field của log người chơi (mục 6), với `source` là `wave_bot`. Tham số của bot và số chỉ bot đo (cách đánh, `DONE` hay `WAVE_HUNG`, `idle_s`, quân kẹt...) nằm riêng trong field `bot`. Wave treo thì log in danh sách quân còn trên map (`[bot] HANG`).

Luật riêng của bot, không phải luật game: chỉ huy chết không làm thành mất máu (trừ campaign, vẫn mất phần máu mà chế độ quy định), hồi sinh ngay, và nếu 1.5 s đi không được (kẹt ngoài navmesh hoặc trên mảnh navmesh không nối tới đích) thì được đặt lại về chỗ đi tiếp được (ghi trong `unsticks`).

Chạy nhiều seed và xuất báo cáo: `tests/run_balance_report.ps1` (mục 9). `tests/run_wave_bot.ps1` là bộ chạy cũ, cố định một tổ hợp soak, AFK và Frontline 15 wave; không dùng cho báo cáo theo wave. Mỗi tiến trình Godot chiếm khoảng một nhân CPU.

## 5. Bot nhóm quái: `tests/group_bot.tscn`

Chỉ huy ở cấp đầu một khối wave, chỉ có kiếm và né, đánh một nhóm quân (3 quân C, 5 quân có 1 B, hoặc 10 quân 6 C + 3 B + 1 A) bị taunt vào mình. Đo tỉ lệ chỉ huy chết theo nhóm và khối.

```powershell
.\tests\run_group_bot.ps1 -Godot $godot -Parallel 6 -Out "$env:TEMP\group.jsonl"
```

Tham số: `-Groups`, `-Blocks`, `-Seeds`, `-DamageMult`, `-StrongDamageMult` (chỉ nhân damage quân B và A, để thử trước khi sửa bảng), `-FixedFps` (như mục 9 bước 4). Mục tiêu: 3 quân C chết ≤ 5%, 5 quân có B không chết dễ (≤ 30%), 10 quân 55–85%.

## 6. Log của người chơi thật

`systems/economy/run_stats_recorder.gd` ghi số của mọi trận. Người chơi và bot dùng chung hàm `build_run`, nên hai bên luôn cùng field; thêm field mới thì thêm ở đó. Dòng wave nào cũng có đủ các số đếm, không có gì xảy ra thì ghi 0. Hết run, nó gửi run (một dòng JSON) lên server; game không giữ bản sao `runs.jsonl` trên máy nữa, chỉ có hàng đợi gửi `balance_logs/pending.jsonl` trong thư mục dữ liệu của game (tối đa 20 run, run gửi xong thì xóa). Dòng có phiên bản game, seed, kết quả và số theo wave; không có tên hay tài khoản. Scene cheat và scene bot chặn ghi save nên không ghi log.

Run còn được gửi ngầm lên bảng `balance_logs` của Supabase (`systems/economy/balance_log_upload.gd`, `backend/008_balance_logs.sql`, `backend/009_guest_balance_logs.sql`, `docs/REQUEST_BALANCE_LOG_UPLOAD.md`). Bảng giữ 100 run chung cho mọi người chơi, chia ba nhóm theo số wave đã qua. Người chơi đã đăng nhập gửi theo tài khoản; khách gửi không tài khoản, chỉ kèm mã ngẫu nhiên của bản cài (cột `install_id`, `is_guest` là true). Trong editor, run của khách chỉ được gửi khi mở game bằng F5 (main scene); chạy riêng một scene (F6), runner và headless thì không gửi.

Lấy log từ Supabase: Table Editor, mở bảng `balance_logs`, bấm Export → Export as CSV (hoặc chạy `select * from public.balance_logs order by created_at` trong SQL Editor rồi Export → Download CSV). `wave_bot_export.py` đọc thẳng file `.csv` này, lấy cột `run`.

Khách cũng gửi lên bảng này nên không cần gom file từ người test; `runs.jsonl` của bản cũ vẫn đọc được nếu có. Gom và vẽ (trộn được `.jsonl` và `.csv`):

```powershell
python tests/wave_bot_export.py "$env:TEMP\wave_bot.jsonl" --players balance_logs_rows.csv player1_runs.jsonl --out "$env:TEMP\bot_report"
```

## 7. Báo cáo: `tests/wave_bot_export.py`

Đọc một hay nhiều file `.jsonl` của bot (và `--players` nếu có), ghi `wave_bot_report.csv` và `wave_bot_report.html`. Mỗi cột theo wave có trung vị và phân vị 25/75%; trang HTML vẽ đường bot (xanh dương), người chơi (xanh lá) và mục tiêu model (cam nét đứt, dải là khoảng gold).

`bot_balance_logs_rows.csv` là các run của bot theo đúng dạng file xuất từ bảng `balance_logs`: cùng 11 cột, cùng thứ tự, cột `run` cùng field. Bot không có tài khoản hay bản cài nên `user_id` và `install_id` để trống, `is_guest` là true. Đọc lại được bằng `wave_bot_export.py`; đưa nhầm vào `--players` thì các run này bị bỏ qua. Kết quả ghi như người chơi: `VICTORY`, `FORTRESS_DESTROYED`, còn run dừng trước khi hết map là `ABANDONED`. File `.jsonl` của bot bản cũ vẫn vẽ được báo cáo nhưng không ra file này.

Trong `wave_bot_report.csv`, mỗi số có `_p25`, `_median`, `_p75` của bot và `_player_p25`, `_player_median`, `_player_p75` của người chơi; `runs` và `player_runs` là số run tới wave đó.

Cột theo wave:

| Nhóm | Cột |
| --- | --- |
| Tiến độ | `commander_level`, `xp_gained`, `top_tower_level`, `clear_s`, `boss_alive_s`, `boss_enraged` |
| Gold | `gold_earned`, `gold_spent`, `card_gold` (gold trả cho thẻ) |
| Máu thành | `fortress_hp_min` (thấp nhất trong wave), `fortress_hp_end` (cuối wave), `fortress_max_hp` |
| Damage nhận | `fortress_taken`, `towers_taken`, `hero_taken`, `commander_hp_min`, `commander_max_hp`, `deaths` |
| Damage gây ra, quân | `hero_damage` (gồm `basic_attack_damage` và `skill_damage`), `tower_damage`, `hero_kills`, `tower_kills`, `spawned`, `stuck_culls`, `hard_cap_culls` |
| Thẻ | `cards_bought`, `cards_active`, `cards_passive`, `cards_stat`, `cards_tower`, `rerolls`, `swaps` |
| Hành động | `skill_casts`, `dodges`, `potions_bought`, `potions_used`, `repairs`, `full_repairs` |

Damage gây ra, số kết liễu và số quân ra được tính vào wave quân đó xuất hiện. `basic_attack_damage` là đánh thường cùng hiệu ứng vũ khí (cháy, sét lan), `skill_damage` là skill chủ động và thẻ bị động; hai số cộng lại bằng `hero_damage`. Mỗi dòng log người chơi có thêm `fortress_taken_by` và `hero_taken_by`: damage thành và chỉ huy nhận theo từng loại quân trong cả run. Số của một wave là những gì xảy ra từ lúc nó bắt đầu tới lúc wave sau bắt đầu, vì các wave chồng lên nhau.

Mỗi dòng wave còn có `held` (thẻ trong ô, ghi kèm hạng: `sky_blade:B`), `fortress_by` và `hero_by` (damage nhận theo nguồn). Nguồn là id quân, `commander_fall` là phần máu thành mất khi chỉ huy chết, `other` là đòn không rõ nguồn. Mỗi run có `run_seconds` (giây thật, không tính lúc pause), `game_seconds` (quy về tốc độ x1), `cards_offered`, `cards_picked`, `damage_by`, `casts_by`. Run quá dài so với giới hạn 64 KB của server thì bỏ `held`, `fortress_by`, `hero_by`.

Bốn bảng dưới biểu đồ, mỗi bảng một file CSV:

- `difficulty.csv`: tỉ lệ thắng (bỏ run chưa qua wave nào), máu thành còn lại ở 1/3, 2/3 và cuối map, số phút của run thắng, so với mục tiêu trong `balance/difficulty_targets.json`. Mỗi chế độ một dòng. Mục tiêu tỉ lệ thắng là cho người chơi; bot chơi gần tối đa nên cao hơn.
- `boss_waves.csv`: độ khó mỗi wave khi không có boss và khi có boss, và chênh bao nhiêu so với wave trước, wave sau.
- `cards.csv`: mỗi thẻ ra bao nhiêu lần, được chọn bao nhiêu lần, chiếm bao nhiêu phần trăm damage của chỉ huy, damage mỗi lần dùng.
- `damage_sources.csv`: ai gây damage lên thành và chỉ huy, theo từng phần ba map.

Bản của người chơi có đuôi `_players`. Run bị gửi trùng trong bảng `balance_logs` chỉ được tính một lần.

Hai số thời gian, tính bằng giây game:
- `clear_s`: thời gian dọn wave, từ lúc wave bắt đầu tới lúc nó được tính là dọn xong (bot ghi tên `combat_s`). Chưa có mục tiêu trong model.
- `boss_alive_s`: thời gian hạ boss, từ lúc boss xuất hiện tới lúc chết. Mục tiêu là `boss_avg_seconds` (37.5 s), vạch cam ở các wave boss; boss nổi giận sau 30 s đánh. `boss_enraged` là 1 khi boss chết sau lúc nổi giận.

## 8. Đọc số cho đúng

- Bot là người chơi chủ động gần tối đa: đánh trúng khoảng 90% quân, không bỏ chạy. Người chơi thật thường thấp cấp hơn bot và mất máu thành nhiều hơn.
- Gold wave cuối mỗi chu kỳ (4, 9, ...) cao hơn mục tiêu vì có thưởng dọn sớm.
- Cùng một seed chạy hai lần có thể ra kết quả khác; đọc xu hướng trên nhiều seed (20 trở lên), không đọc một run.

## 9. Quy trình lập báo cáo

Chạy từ gốc repo, trong PowerShell. Tắt Godot editor đang mở repo này hoặc reload scene trước.

```powershell
$godot = "D:\Godot\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe"
```

1. Sau khi pull hoặc đổi nhánh, import một lần: `& $godot --headless --path . --import`.
2. Nếu đổi mục tiêu hay số: sửa sheet `target_*` hoặc `GameConfig`, rồi chạy `model.py`, `generate.py`, `check_targets.py` và test Python (mục 3). `check_targets.py` phải in `all balance targets met`.
3. Chạy runner liên quan và main scene không có lỗi đỏ.
4. Chạy bot và xuất báo cáo:

   ```powershell
   .\tests\run_balance_report.ps1 -Godot $godot -Runs 20 -Waves 30 -Parallel 6 -Out "$env:TEMP\balance_report"
   ```

   20 run để xem nhanh, 100 run để chốt số. `-FirstSeed` đổi dải seed. Script mặc định chạy `-FixedFps 60`: Godot bước đủ 60 khung hình cho mỗi giây trong game mà không chờ đồng hồ thật, nên một run nhanh hơn khoảng 5 lần (seed 1, 5 wave: 62 s còn 12 s) mà bot vẫn chơi như cũ. `-FixedFps 0` chạy theo thời gian thật như trước. Kết quả: `wave_bot.jsonl`, `bot_balance_logs_rows.csv`, `wave_bot_report.html`, `wave_bot_report.csv` và log từng seed trong thư mục `-Out`.
   `-GameModes` chọn chế độ: một tên, nhiều tên cách nhau dấu phẩy, hoặc `all`. Chạy nhiều chế độ thì mỗi chế độ có thư mục riêng trong `-Out` (`campaign`, `cave`, `dark_point`, `endless`, `nightmare`), mỗi thư mục một báo cáo; `-Runs` là số run của từng chế độ. Vạch mục tiêu của model chỉ vẽ cho campaign và endless, hai chế độ chơi đúng số của model. `-Players` chỉ lấy run người chơi cùng chế độ.

   ```powershell
   .\tests\run_balance_report.ps1 -Godot $godot -Runs 20 -GameModes all -Parallel 8 -Out "$env:TEMP\balance_report"
   ```

5. Nếu cần đo nhóm quái: `.\tests\run_group_bot.ps1` (mục 5).
6. Thêm số người chơi: xuất bảng `balance_logs` ra CSV (mục 6), rồi xuất lại báo cáo mà không chạy lại bot:

   ```powershell
   .\tests\run_balance_report.ps1 -Godot $godot -Out "$env:TEMP\balance_report" -SkipBot -Players balance_logs_rows.csv player1_runs.jsonl
   ```

7. Mở `wave_bot_report.html`, đọc theo mục 8: cấp, gold, thời gian hạ boss so với mục tiêu; damage vào thành theo loại quân; wave sập thành.
8. Ghi một mục vào `BALANCE_LOG.md`: số đã đổi (file, cũ, mới), lý do, số đo trước và sau (số run, seed, kết quả chính).
