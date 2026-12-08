# Cân bằng: cách làm và công cụ

Số cân bằng không gõ tay từng ô. Mục tiêu (cấp theo wave, số nhát kiếm để hạ quân, % máu chỉ huy mỗi đòn, thời gian hạ boss, gold cho reroll và thẻ) nằm trong `balance.xlsx`. `tools/balance/model.py` tính số từ mục tiêu, `tools/balance/generate.py` ghi ra `.tres`, `tools/balance/check_targets.py` kiểm lại trên file game nạp. Bot chơi thay người để đo phần model không tính được, và log của người chơi thật được vẽ cạnh bot để so.

Mỗi lần đổi số, ghi một mục vào `BALANCE_LOG.md`.

## 1. Mục tiêu

Sheet trong `balance.xlsx` (`generate.py` không đọc các sheet này):

| Sheet | Nội dung |
| --- | --- |
| `targets` | Các số của người chơi mẫu và các khoảng chấp nhận của bộ kiểm (bảng dưới) |
| `target_levels` | Cấp chỉ huy cuối mỗi wave và tổng `spawn_cost` quân mỗi wave |
| `target_groups` | Nhóm C/B/A của từng quân, vị trí trong nhóm (`hp_factor`), trần damage một đòn theo % máu chỉ huy |
| `target_roster` | Quân của từng khối 5 wave và wave quân mới ra lần đầu |
| `target_gold` | Số reroll và số thẻ gold một wave phải đủ mua, kèm khoảng chấp nhận |

Khóa chính trong `targets`:

| Khóa | Giá trị | Nghĩa |
| --- | --- | --- |
| `kill_share_commander` | 1.0 | Phần quân chỉ huy đánh trúng (nhận XP ×`xp_commander_pct`) và kết liễu (nhận đủ gold). 1.0 là người chơi tự tay đánh gần hết quân, đúng như bot đo |
| `hit_uptime` | 0.6 | Phần thời gian người chơi trung bình chém trúng boss |
| `boss_avg_seconds` | 37.5 | Thời gian người chơi trung bình hạ boss; người mạnh khoảng 30 s, người yếu khoảng 60 s. Boss nổi giận ở giây 40 và gold boss còn ×0.5 |
| `group_center_C/B/A` | 3 / 5 / 7.5 | Máu tâm nhóm tính theo damage một nhát kiếm trần ở cấp đầu wave: chết ở nhát 3 / 5 / 7 của combo |
| `damage_fill_C/B/A` | 1.0 / 0.9 / 0.9 | Damage một đòn đặt bằng bao nhiêu phần trần của nhóm (C 4%, B 10%, A 6% máu chỉ huy; Suicide Squad 10%, Assassin 20%) |
| `structure_dmg_linear/quadratic` | 0.045 / 0.0015 | Đường damage quân đánh Fortress và tower, riêng với đường đánh chỉ huy |
| `xp_smooth_from/to` | 21 / 29 | Khối wave rải XP đều để wave "+0 cấp" vẫn có XP |
| `level_cap_default` | 50 | Trần cấp mặc định (`data/config/meta_shop/cmd_level_cap.tres`) |
| `reroll_price_max` | 200 | Không mốc giá reroll nào vượt số này |

Đường cấp cuối mỗi khối: wave 5 cấp 15, wave 10 cấp 28, wave 15 cấp 33, wave 20 cấp 39, wave 25 cấp 42, wave 30 cấp 45.

Những số không đi qua `generate.py` thì sửa tay và `check_targets.py` vẫn kiểm: `GameConfig.boss_hp_scale` (model in ra khi chạy), độ hiếm thẻ và giá reroll trong `data/config/reward_config.tres`, trần cấp trong `cmd_level_cap.tres`.

## 2. Model

`model.py` tính theo cấp đầu wave của đường mục tiêu:

- Máu quân: tâm nhóm × `hp_factor` × damage một nhát ở cấp 0; `hp_mult` của wave bám damage kiếm theo cấp, nên số nhát giữ nguyên suốt run.
- Damage quân: trần nhóm × `damage_fill`; `dmg_mult` bám máu chỉ huy theo cấp, nên % máu mỗi đòn giữ nguyên.
- Damage vào Fortress và tower: `structure_dmg_mult`, đường riêng; `common/structure_damage.gd` đổi đòn của quân sang đường này khi trúng công trình.
- Roster: giữ tổng `spawn_cost` mỗi wave như kịch bản cũ, quân mới ra 2 con ở wave đầu, các loại khác xoay vòng trong khối, tối đa 5 loại mỗi wave.
- XP và gold mỗi wave: `xp_mult`, `gold_mult` sao cho người chơi mẫu đi đúng đường cấp và đủ gold cho số reroll và thẻ của `target_gold`. Wave thường tính thêm dòng quân nhả nền của chu kỳ wave: 1 con mỗi `cycle_trickle_interval` giây trong `spawn_duration` của wave. Thưởng dọn sớm (tối đa 200 gold và 3 Mithril mỗi chu kỳ, không XP) cố ý không tính.
- Máu boss: `boss_hp_scale` sao cho người chơi trung bình hạ boss trong `boss_avg_seconds`.

## 3. Lệnh

Chạy từ gốc repo. Cần Python 3.13 và `openpyxl`.

```
python tools/balance/model.py --dry-run      # in số model sẽ ghi, không ghi gì
python tools/balance/model.py                # ghi sheet enemies, waves, wave_rewards
python tools/balance/generate.py             # sinh .tres
python tools/balance/check_targets.py        # kiểm mọi mục tiêu trên file game nạp
python -m unittest discover -s tools/balance -p "test_*.py"
```

`model.py` in kèm `GameConfig.boss_hp_scale` để chép vào `autoload/game_config.gd`. `check_targets.py` in mỗi mục tiêu trượt một dòng và thoát mã 1.

## 4. Bot chơi cả run: `tests/wave_bot.tscn`

Bot chơi `main.tscn` như người chơi chủ động và ghi một dòng JSON mỗi run. Không có gì vào save, cloud hay bảng xếp hạng.

```powershell
$godot = "D:\Godot\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe"
& $godot --headless --path . res://tests/wave_bot.tscn -- --seed=1 --waves=30 --out="$env:TEMP\wave_bot.jsonl"
```

Tham số: `--seed=N`, `--waves=N`, `--mode=frontline|afk`, `--speed=1..3`, `--no-early` (không gọi wave sớm), `--soak`, `--keep-alive`, `--cap-upgrades=N`, `--out=PATH`. Bỏ `--headless` để xem bot chơi. Biến môi trường: `BOT_TRACE=1` in vết quyết định của bot; `BOT_FORTRESS_HP=N@W` đặt máu thành còn N khi wave W bắt đầu, để thử phần sửa thành.

Bot chơi thế nào:
- Chọn mục tiêu theo thứ tự: boss đang nhắm thành hoặc tower, quân sát thành (12 m), quân đã vượt qua chỉ huy trong 35 m quanh thành, boss đang nhắm chỉ huy, quân gần nhất. Đi tới điểm gần nhất trên hitbox, đi theo navmesh.
- Né đòn có telegraph (vòng nổ, vòng dậm, nhát chém), 0.2 s trước đòn.
- Mua thẻ mỗi 2 s game: thẻ bị động trước, rồi thẻ chủ động cho tới khi đủ ô, rồi thẻ nâng tower, cuối cùng thẻ chỉ số. Khi ô chủ động đầy và bàn có thẻ chủ động hạng cao hơn, chỉ mua thẻ bị động và giữ gold để swap. Reroll khi bàn không có thẻ nào đáng mua dù đủ tiền.
- Giữ đủ 3 bình máu, uống khi máu dưới 40%. Thành dưới 50% thì về sửa khẩn cấp; trong thành mà thành dưới 60% thì mua sửa toàn bộ.
- Luôn gọi wave sớm khi nút hiện.

Luật riêng của bot, không phải luật game: chỉ huy chết không làm thành mất máu, hồi sinh ngay, và nếu 1.5 s đi không được (kẹt ngoài navmesh hoặc trên mảnh navmesh không nối tới đích) thì được đặt lại về chỗ đi tiếp được (ghi trong `unsticks`).

Chạy nhiều seed cùng lúc: `tests/run_wave_bot.ps1 -Godot $godot -Parallel 4 -Out ...`. Mỗi tiến trình Godot chiếm khoảng một nhân CPU.

## 5. Bot nhóm quái: `tests/group_bot.tscn`

Chỉ huy ở cấp đầu một khối wave, chỉ có kiếm và né, đánh một nhóm quân (3 quân C, 5 quân có 1 B, hoặc 10 quân 6 C + 3 B + 1 A) bị taunt vào mình. Đo tỉ lệ chỉ huy chết theo nhóm và khối.

```powershell
.\tests\run_group_bot.ps1 -Godot $godot -Parallel 6 -Out "$env:TEMP\group.jsonl"
```

Tham số: `-Groups`, `-Blocks`, `-Seeds`, `-DamageMult`, `-StrongDamageMult` (chỉ nhân damage quân B và A, để thử trước khi sửa bảng). Mục tiêu: 3 quân C chết ≤ 5%, 5 quân có B không chết dễ (≤ 30%), 10 quân 55–85%.

## 6. Log của người chơi thật

`systems/economy/run_stats_recorder.gd` ghi cùng các cột như bot trong mọi trận. Hết run, nó thêm một dòng JSON vào `balance_logs/runs.jsonl` trong thư mục dữ liệu của game; trên Windows là `%APPDATA%\Godot\app_userdata\EndlessWar\balance_logs\runs.jsonl`. Dòng có phiên bản game, seed, kết quả và số theo wave; không có tên hay tài khoản. Scene cheat và scene bot chặn ghi save nên không ghi log.

Người chơi đã đăng nhập còn được gửi run lên bảng `balance_logs` của Supabase (`systems/economy/balance_log_upload.gd`, `backend/008_balance_logs.sql`, `docs/REQUEST_BALANCE_LOG_UPLOAD.md`). Bảng giữ 100 run chung cho mọi người chơi, chia ba nhóm theo số wave đã qua. Khách không gửi.

Người test chưa đăng nhập gửi file `runs.jsonl` của mình về. Gom và vẽ:

```powershell
python tests/wave_bot_export.py "$env:TEMP\wave_bot.jsonl" --players player1_runs.jsonl player2_runs.jsonl --out "$env:TEMP\bot_report"
```

## 7. Báo cáo: `tests/wave_bot_export.py`

Đọc một hay nhiều file `.jsonl` của bot (và `--players` nếu có), ghi `wave_bot_report.csv` và `wave_bot_report.html`. Mỗi cột theo wave có trung vị và phân vị 25/75%; trang HTML vẽ đường bot (xanh dương), người chơi (xanh lá) và mục tiêu model (cam nét đứt, dải là khoảng gold).

Cột theo wave:

| Nhóm | Cột |
| --- | --- |
| Tiến độ | `commander_level`, `xp_gained`, `top_tower_level`, `clear_s`, `boss_alive_s`, `boss_enraged` |
| Gold | `gold_earned`, `gold_spent`, `card_gold` (gold trả cho thẻ) |
| Damage nhận | `fortress_taken`, `towers_taken`, `hero_taken`, `commander_hp_min`, `commander_max_hp`, `deaths` |
| Damage gây ra, quân | `hero_damage`, `tower_damage`, `hero_kills`, `tower_kills`, `spawned`, `stuck_culls`, `hard_cap_culls` |
| Thẻ | `cards_bought`, `cards_active`, `cards_passive`, `cards_stat`, `cards_tower`, `rerolls`, `swaps` |
| Hành động | `skill_casts`, `dodges`, `potions_bought`, `potions_used`, `repairs`, `full_repairs` |

Damage gây ra, số kết liễu và số quân ra được tính vào wave quân đó xuất hiện. Mỗi dòng log người chơi có thêm `fortress_taken_by` và `hero_taken_by`: damage thành và chỉ huy nhận theo từng loại quân trong cả run. Số của một wave là những gì xảy ra từ lúc nó bắt đầu tới lúc wave sau bắt đầu, vì các wave chồng lên nhau.

Hai số thời gian, tính bằng giây game:
- `clear_s`: thời gian dọn wave, từ lúc wave bắt đầu tới lúc nó được tính là dọn xong (bot ghi tên `combat_s`). Chưa có mục tiêu trong model.
- `boss_alive_s`: thời gian hạ boss, từ lúc boss xuất hiện tới lúc chết. Mục tiêu là `boss_avg_seconds` (37.5 s), vạch cam ở các wave boss; boss nổi giận ở giây 40. `boss_enraged` là 1 khi boss chết sau lúc nổi giận.

## 8. Đọc số cho đúng

- Bot là người chơi chủ động gần tối đa: đánh trúng khoảng 90% quân, không bỏ chạy. Người chơi thật thường thấp cấp hơn bot và mất máu thành nhiều hơn.
- Gold wave cuối mỗi chu kỳ (4, 9, ...) cao hơn mục tiêu vì có thưởng dọn sớm.
- Cùng một seed chạy hai lần có thể ra kết quả khác; đọc xu hướng trên nhiều seed (20 trở lên), không đọc một run.
