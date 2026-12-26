# Nhật ký cân bằng

Mỗi lần đổi tham số cân bằng ghi một mục: ngày, tham số (file, giá trị cũ -> mới), lý do, số liệu dùng để quyết.
Số liệu quân, kịch bản wave và thưởng theo wave sửa trong `balance.xlsx` rồi chạy `tools/balance/generate.py`;
`GameConfig`, `ScaleConfig`, `WaveTable`, `BossData` sửa tay (xem `tools/balance/README.md`).

Công cụ đo: bot tự chơi `tests/wave_bot.tscn` (chạy hàng loạt bằng `tests/run_wave_bot.ps1`, tóm tắt bằng
`tests/wave_bot_report.py`).

---

## 2026-11-24: lần 1, XP chỉ huy (Kiệt)

### Mục tiêu
- Người chơi chủ động (đánh ở Frontline) đạt cấp 4 ở wave 4 ± 1 và cấp 8 ở wave 8 ± 1.
- Chiến lược AFK (đứng Commander, để tower giết): ở wave 12 cấp chỉ huy ≤ 0.65 × cấp của người chơi Frontline
  cùng seed, nên không mở được bậc tower 3 (cần cấp 8) sớm như người chơi chủ động.

### Số liệu trước khi đổi
- Mô hình theo kịch bản wave hiện tại (XP gốc của quân × xp_mult của wave; cần 5 + 4 × (n − 1) XP cho cấp n):

| xp_commander_pct / xp_tower_only_pct | Frontline (70% kill có chỉ huy) cấp ở wave 4 / 8 / 12 | AFK cấp ở wave 12 | Tỉ lệ AFK / Frontline |
| --- | --- | --- | --- |
| 1.0 / 0.5 (cũ) | 3 / 7 / 11 | 8 | 0.73 |
| 1.25 / 0.4 (mới) | 4 / 8 / 11 | 7 | 0.64 |

- Bot soak AFK (3 seed, 20 wave): cấp 8 ở wave 12, cấp 13 ở wave 20.
- Bot soak Frontline có skill (2 seed, 20 wave): cấp 3 / 7 / 10 ở wave 4 / 8 / 12. Tỉ lệ AFK / Frontline ở wave 12 = 0.80.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| `xp_commander_pct` | `autoload/game_config.gd` | 1.0 | 1.25 |
| `xp_tower_only_pct` | `autoload/game_config.gd` | 0.5 | 0.4 |

### Số liệu sau khi đổi
Bot soak, 2 seed mỗi chế độ, wave 1-12 ở x3:

| Chế độ | Cấp ở wave 4 / 8 / 12 | Tower cao nhất ở wave 12 |
| --- | --- | --- |
| Frontline (có skill) | 3 / 7 / 11 | 36 (soak đủ gold) |
| AFK | 2 / 4 / 7 | 24 (dừng ở cổng bậc 3, cần cấp 8) |

Tỉ lệ AFK / Frontline ở wave 12 = 7 / 11 = 0.64 (giới hạn 0.65). Frontline đạt mục tiêu cấp 4 ± 1 ở wave 4 và
8 ± 1 ở wave 8 (ở mép dưới: bot giết bằng chỉ huy ít hơn người chơi thật).

### Chưa đổi, cần xem tiếp
- Cả bot AFK lẫn bot Frontline (không soak) đều thua ở wave 5: Bulwark phá Fortress khi chỉ có 2 trụ có sẵn và khoảng
  50-85 gold mỗi wave. Mục tiêu là người mới thua ở wave 8-12. Bot còn thô (không né, không đánh boss tốt) nên chưa đủ để
  kết luận; cần một lượt chơi tay ở wave 5 trước khi giảm máu Bulwark hay tăng gold đầu game. Để lại cho kịch bản wave
  (W11-MH11) và lần cân bằng sau.
- Cổng bậc tower (cấp 4 cho bậc 2, cấp 8 cho bậc 3), Aura (+20%, 12 m) và gold chỉ huy (×1.25) giữ nguyên: chưa có số liệu
  bot qua được wave 5 để đo ảnh hưởng.

## 2026-11-28: tăng trưởng chỉ huy và trần cấp

- Sheet `character` đặt HP gốc 100 ở cấp 0, 500 ở cấp 30 theo cấp số nhân, thêm 15 HP mỗi cấp sau mốc và làm tròn
  theo bội 5. Damage gốc kiếm và skill tăng tuyến tính 2% mỗi cấp. Thể lực và meta cộng HP sau bước làm tròn.
- Shop nâng trần mặc định 30 thêm một cấp mỗi lần. Giá lượt đầu 80 Danh vọng, tăng 40 mỗi lượt tiếp theo.
- Bot Frontline dùng gold thực trên seed 11/22/33 qua boss wave 5 ở 1/3 run trước thay đổi và 0/3 run sau thay đổi.
  AFK thua ở wave 5 ở cả hai phía. Thử ưu tiên Cannon vẫn thua. Phương án tăng HP và damage Cannon cấp 2–7 trong bộ
  nhớ cải thiện damage ở một số seed nhưng không cải thiện tỷ lệ qua wave 5, nên số liệu thử đó không được đưa vào bảng.
- Frontline soak đạt cấp 3/3/4 ở wave 4, cấp 7 ở wave 8 và cấp 10 ở wave 12 trên ba seed ở cả hai phiên bản. Bản mới
  hạ Bulwark wave 5 trong 73,5–88,5 giây game time. Soak cấp thêm gold và giữ Cáo cùng Fortress sống, nên các mốc này
  chỉ dùng để kiểm tiến trình. Chưa đo được tỷ lệ cấp AFK/Frontline ở wave 12 trong run thường.
- Soak wave 40, seed 11. Cả hai lượt đạt cấp 25 ở wave 30. Đến wave 40, trần 30 dừng ở cấp 30, còn trần 35 đạt cấp 33.
  Cả hai hoàn thành 40 wave, không cần bot kết liễu boss lúc Cuồng nộ.
- Mô phỏng kinh tế tower đạt cả M1–M6. Biểu đồ DPS thiếu HP Skeletal Centipede. Nghiệm thu độ khó còn thiếu playtest
  không hỗ trợ từ Bulwark wave 5 đến victory wave và phép so thời gian hạ boss có hoặc không có tower theo F14.

### Kiểm tra lại Bulwark wave 5

Ca kiểm tra bắt đầu tại wave 5 với chỉ huy cấp 4, Sword Wave và Firebomb cấp 1. So cùng seed ở hai bố cục,
một bên dọn hết tower, bên kia có Arrow cấp 1 và Cannon cấp 3. Bot dùng hành vi Frontline hiện có và dừng
ở tối đa hai lần thời lượng đồng hồ boss. Thời gian bên dưới là game time từ lúc bắt đầu combat đến khi thua.

| Seed | Không tower | Có tower | Sát thương từ tower trong wave |
| --- | --- | --- | ---: |
| 11 | Chỉ huy chết ở 10,5 s | Fortress sập ở 83,2 s | 431 |
| 22 | Chỉ huy chết ở 8,3 s | Chỉ huy chết ở 26,8 s | 499 |
| 33 | Chỉ huy chết ở 8,7 s | Fortress sập ở 75,1 s | 365 |

Cả hai bố cục đều hạ boss 0/3, nên chưa có thời gian hạ boss để so và F14 chưa đạt trong ca bot này.
Chưa xác nhận F13 trong run thường hoặc đường đi tới victory wave. Giữ số cân bằng hiện tại để đối chiếu với playtest có người chơi.

## 2026-11-29: lần 2, chỉ số quân và boss (Kiệt)

### Mục tiêu
- Bulwark ở wave 5 hạ được bởi người chơi chủ động với chỉ huy cấp 4 và hai trụ có sẵn, trước khi Cuồng nộ.
- Chỉ huy đầy máu sống qua trọn chuỗi Stomp x3 của Bulwark kể cả khi Cuồng nộ (TODO trong `common/boss_data.gd`).
- Sát thương quân tăng chậm hơn máu chỉ huy, vì từ lần cân bằng ngày 28/11 máu chỉ huy tăng theo cấp (100 ở cấp 0, 500 ở cấp 30).
- Đòn chém và đâm của Bulwark có wind-up đọc được theo BOSS-07.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| `hp_mult_linear` / `hp_mult_quadratic` | `data/config/scale_config.tres` | 0.10 / 0.004 | 0.08 / 0.003 |
| `dmg_mult_linear` / `dmg_mult_quadratic` | `data/config/scale_config.tres` | 0.06 / 0.002 | 0.045 / 0.0015 |
| `hp_mult`, `dmg_mult` wave 1-30 | `balance.xlsx` sheet `waves` | theo công thức cũ | theo công thức mới (khớp ScaleConfig ở wave 30) |
| `armor_hp` / `core_hp` | `data/bosses/bulwark_boss.tres` | 1200 / 900 | 900 / 700 |
| `stomp_damage` | `data/bosses/bulwark_boss.tres` | 45 | 30 |
| `normal_attack_damage` | `data/bosses/bulwark_boss.tres` | 18 | 14 |
| `combo_slash_damage` / `combo_stab_damage` | `data/bosses/bulwark_boss.tres` | 15 / 20 | 12 / 16 |
| Grunt / Archer `base_damage` | sheet `enemies` | 6 / 8 | 5 / 6 |
| Brute `base_hp` / `base_damage` / `impact_damage` | sheet `enemies` | 250 / 25 / 25 | 200 / 18 / 15 |
| Knight `base_hp` / `base_damage` | sheet `enemies` | 300 / 18 | 260 / 14 |
| Sniper / Assassin `base_damage` | sheet `enemies` | 14 / 12 | 11 / 9 |
| Suicide Squad / Captain `explode_damage` | sheet `enemies` | 60 / 80 | 40 / 50 |
| Bulwark trong sheet `enemies` (dùng cho XP) | sheet `enemies` | 2100 / 45 | 1600 / 30 |

Hệ số theo wave sau khi đổi: wave 5 ×1.37 máu / ×1.20 sát thương (cũ ×1.46 / ×1.27), wave 10 ×1.96 / ×1.53
(cũ ×2.22 / ×1.70), wave 30 ×5.84 / ×3.57 (cũ ×7.26 / ×4.42).

Stomp x3 cả chuỗi bằng 1.75 lần Stomp. Ở wave 15 (lần xuất hiện thứ hai, mở Stomp x3) chuỗi gây khoảng 102, khi Cuồng nộ khoảng 153;
chỉ huy cấp 11 có khoảng 180 HP nên sống được. Chưa đổi hệ số chuỗi nên chưa xóa TODO trong `boss_data.gd`.

Skeletal Centipede chỉ đổi theo đường cong wave, chưa sửa số riêng.

### Telegraph đòn chém và đâm
Trước đây chỉ Stomp và đòn đập trong Combo có vòng đỏ dưới đất; nhát chém (đánh thường và Combo) và nhát đâm chỉ có
animation. Thêm signal `EventBus.melee_telegraph_started` và hai hình mới trong `telegraph_ring.gdshader`: quạt 120°
tầm 3.2 m cho nhát chém, hộp 1.2 × 3.8 m cho nhát đâm, đúng hitbox, đầy dần tới khung chạm (0.55 s và 0.75 s ở pha 1,
nhanh hơn ở pha 2 và Cuồng nộ như animation).

### Số liệu
Bot Frontline, gold thật, seed 11/22/33, tối đa 12 wave ở x3. Trước khi đo phải chạy `--headless --import`: thiếu import
asset `ui/icons/wood/*.svg` sau khi pull làm `skill_bar.gd`, `camera_rig.gd` và `skill_fx_manager.gd` không nạp được và bot
không dùng skill nào.

| Seed | Trước | Sau |
| --- | --- | --- |
| 11 | Fortress sập ở wave 5, chỉ huy còn tối thiểu 35/145 | Fortress sập ở wave 5, chỉ huy còn tối thiểu 70/145, tower gây 1855 (cũ 1234) |
| 22 | Chỉ huy chết ở wave 5 | Qua wave 5, chỉ huy chết ở wave 10 (Skeletal Centipede) |
| 33 | Chỉ huy chết ở wave 5 | Fortress sập ở wave 5, chỉ huy còn tối thiểu 55/135 |

Qua wave 5: 0/3 trước, 1/3 sau. Không còn seed nào chỉ huy chết ở wave 5. Ở hai seed còn thua, bot rút về Commander mode khi
dưới nửa máu và không quay lại tới PREP sau, nên Bulwark đập Fortress một mình; bot cũng không Dodge, nên telegraph mới
không giúp gì cho bot. Cần playtest có người chơi để xem Bulwark wave 5 và Skeletal Centipede wave 10 đã vừa sức chưa.

## 2026-11-29: lần 3, chỉ huy và skill (Kiệt)

### Mục tiêu
- Skill chủ động đáng dùng hơn chém thường: một lần dùng skill trúng mỗi mục tiêu bằng khoảng 1.5 đến 2.5 nhát kiếm.
- Thẻ bị động và thẻ stat có tác dụng thấy được (Lifesteal cũ hồi 0.5 HP mỗi lần giết).
- Sát thương chỉ huy tăng theo cấp đủ để theo kịp máu quân (máu quân ở wave 30 nhân 5.84 sau lần 2).

### Thay đổi
| Tham số | Sheet | Cũ | Mới |
| --- | --- | --- | --- |
| `damage_growth_per_level` | `character` | 0.02 | 0.03 |
| Whirlwind `damage` cấp 1/2/3 | `skills` | 15 / 20 / 25 | 30 / 38 / 46 |
| Sword Wave `damage` cấp 1/2/3 | `skills` | 18 / 21 / 24 | 35 / 42 / 50 |
| Firebomb `dps` cấp 1/2/3 | `skills` | 6 / 8 / 10 | 12 / 15 / 18 |
| Armored `armor_pct` cấp 1/2/3 | `skills` | 0.05 / 0.10 / 0.15 | 0.08 / 0.15 / 0.22 |
| Lifesteal `lifesteal_pct` cấp 1/2/3 | `skills` | 0.005 / 0.01 / 0.015 | 0.015 / 0.025 / 0.035 |
| Vitality `commander_max_hp` cấp 1/2/3 | `skills` | 10 / 20 / 30 | 15 / 30 / 50 |
| Mastery `skill_damage` cấp 1/2/3 | `skills` | 0.05 / 0.10 / 0.15 | 0.12 / 0.24 / 0.36 |

Chém thường gây 20 mỗi nhát, nhát 3 gấp 1.5. Whirlwind cấp 1 giờ bằng khoảng 1.5 nhát lên mọi quân trong 3 m, Sword Wave
khoảng 1.75 nhát trên một đường. Cooldown giữ nguyên. Ở cấp 30, sát thương gốc nhân 1.9 (cũ 1.6).

Blade Tempest (sinh từ sheet `skills` như các skill khác) giữ nguyên `whirl_damage` 25 và `wave_damage` 24, có chủ ý.
Đây là skill gộp, kênh 3 s và đánh nhiều lần mỗi lượt: vòng xoay trúng mỗi quân 3 / 5 / 6 lần theo cấp (75 / 125 / 150),
còn sóng bắn lần lượt theo 5 hướng, mỗi hướng khoảng 3 / 4 / 5 sóng ở cấp 1/2/3. Một quân trong vòng xoay đã nhận nhiều
hơn Whirlwind mới (30 / 38 / 46 một lần) khoảng 2.5 đến 3.3 lần, chưa tính sóng, nên vẫn là skill mạnh nhất mà không cần tăng
theo lần này. Nếu playtest thấy Blade Tempest yếu so với hai skill gốc thì chỉnh `whirl_damage` trước.
`prep_heal_pct` giữ 0.35.

### Số liệu
Bot Frontline, gold thật, seed 11/22/33, tối đa 12 wave ở x3, trên nền lần 2:

| Seed | Lần 2 | Lần 3 |
| --- | --- | --- |
| 11 | Fortress sập ở wave 5 | Chỉ huy chết ở wave 5 (5 lần rút về Commander mode) |
| 22 | Chỉ huy chết ở wave 10 | Xong 12 wave, chỉ huy cấp 12, máu thấp nhất 138/220 |
| 33 | Fortress sập ở wave 5 | Chỉ huy chết ở wave 5 (4 lần rút về Commander mode) |

Seed qua được wave 5 giờ đi hết 12 wave mà không rút lần nào. Wave 5 vẫn chặn hai seed còn lại; phần thiếu là tower và gold
đầu game, để cho lần cân bằng tower và gold.

## 2026-11-29: lần 4, gold đầu game (Kiệt)

### Mục tiêu
Có đủ gold ở wave 1-4 để nâng tower trước Bulwark wave 5. Bot Frontline có 0 / 50 / 66 / 80 / 100 gold ở PREP wave 1-5
(seed 11), trong khi một lần nâng tower đầu game tốn 25-70 gold.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Grunt `gold_reward` | sheet `enemies` | 4 | 8 |
| Archer `gold_reward` | sheet `enemies` | 7 | 10 |

`starting_gold` giữ 0 theo SRS: hai tower dựng sẵn thay cho gold đầu game. Bản đầu của lần này đặt `starting_gold` 100 và
Grunt 6; review chặn vì trái SRS, nên phần gold đó chuyển sang Grunt. Grunt chiếm gần hết quân wave 1-4 (8 / 10 / 13 / 11
con), khoảng 56 lượt kill quy đổi sau hệ số wave và `frontline_gold_mult` trước wave 5, nên Grunt 6 -> 8 bù khoảng 110 gold,
gần bằng 100 gold đầu đã bỏ nhưng đến dần theo wave thay vì có ngay ở PREP wave 1. Từ wave 6 trở đi thu nhập chỉ đổi theo
số Grunt và Archer còn trong kịch bản. Không đổi số tower (giá, máu, sát thương).

### Số liệu
`tools/balance_simulator/simulate.py`, gold tích lũy kịch bản trung bình:

| Bản | w10 | w20 | w30 | M1 | M5 | M6 |
| --- | --- | --- | --- | --- | --- | --- |
| `starting_gold` 100, Grunt 6 | 2 195 | 6 734 | 15 602 | w7 | 1.41 | 1.02 |
| `starting_gold` 0, Grunt 8 | 2 327 | 7 130 | 16 398 | w6 | 1.34 | 1.07 |

M1-M6 đều PASS ở cả hai bản. Thu nhập cả run tăng khoảng 5% so với bản đầu.

Bot Frontline (seed 11/22/33, tối đa 12 wave ở x3) đo trên bản đầu (`starting_gold` 100, Grunt 6), chưa đo lại với bản này:

| Seed | Lần 3 | Bản đầu lần 4 |
| --- | --- | --- |
| 11 | Chỉ huy chết ở wave 5, tower cao nhất cấp 2 ở wave 3 | Chỉ huy chết ở wave 5, tower cao nhất cấp 3 từ wave 3 |
| 22 | Xong 12 wave, tower cao nhất cấp 5 | Xong 12 wave, tower cao nhất cấp 6, tower gây 1305 ở wave 12 (cũ 795) |
| 33 | Chỉ huy chết ở wave 5, tower cao nhất cấp 2 | Chỉ huy chết ở wave 5, tower cao nhất cấp 3 từ wave 3 |

Theo dõi sát thương lên chỉ huy ở wave 5 (seed 11): bot đứng trước Bulwark, không Dodge, không rút khi dưới nửa máu, nhận
đánh thường 17 mỗi khoảng 2.2 s và một Stomp 36, chết ở giây 25 khi tower mới gây 115 sát thương. Hai seed còn thua là do bot
đánh boss, không do gold hay tower. Cần playtest người chơi (có Dodge và telegraph) trước khi chỉnh thêm tower.

---

## 2026-12-09: wave boss, Assassin, hai skill kiếm

### Số liệu trước khi đổi
Báo cáo bot 20 run (seed 1-20, 30 wave) và 76 run người chơi từ bảng `balance_logs` (bản 3.0.0):
- Thời gian hạ boss (trung vị người chơi): wave 5 43.8 s (13/25 run quá 40 s), wave 10 44.5 s (14/17 run quá 40 s), wave 15 38.2 s, wave 20 34.3 s, wave 25 21.5 s, wave 30 28.2 s. Bot: 41.7 / 53.3 / 47.0 / 38.2 s.
- `boss_enraged` luôn 0: đồng hồ boss là 90 s (+3 s mỗi boss), boss chết trong 15-83 s nên chưa lần nào hết giờ.
- Damage vào thành theo loại quân: Assassin 70% ở bot, 38% ở người chơi; mọi run bot không treo đều mất thành ở wave 17-29.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| `boss_timer_base / _step / _max` | `autoload/game_config.gd` | 90 / 3 / 120 s | 30 / 0 / 30 s |
| `boss_escort_count` (mới) | `autoload/game_config.gd` | hộ tống theo nửa budget, boss ra sau nửa số quân | 4 hộ tống, ra cùng lúc, boss ra ngay sau |
| `hp_tune` (sheet mới `target_boss`) | `balance.xlsx` | 1 | wave 5 0.85, 10 0.8, 15 1.15, 20 1.25, 25 1.5, 30 1.4 |
| `boss_hp_scale` | `autoload/game_config.gd` | 0.579 / 0.5147 xen kẽ | 0.4922, 0.4118, 0.6659, 0.6434, 0.8686, 0.7206 |
| `max_hit_pct`, `commander_hp` (cột mới, sheet `target_boss`) | `balance.xlsx` | không có | 0.15 ở wave 5, 10, 15, 20; máu chỉ huy trung vị trong report bot 225 / 465 / 560 / 685 |
| `boss_dmg_scale` (mới) | `autoload/game_config.gd` | boss nhận đủ `dmg_mult` của wave | 0.647, 0.6666, 0.5283, 0.5619, 1, 1: đòn mạnh nhất wave 5/10/15/20 từ 51/104/159/182 xuống 33/69/84/102 |
| `structure_damage_mult` (cột mới) | `balance.xlsx` sheet `enemies` | 1 | Assassin 0.5, các quân khác 1 |
| Undead `revive_hp_pct` (cột mới) / `revive_dmg_mult` | `balance.xlsx` sheet `enemies` | hồi sinh đầy máu, damage ×1.5 | hồi sinh 50% máu, damage ×1 |
| `blade_rain.hit_interval` | `balance.xlsx` sheet `skills` | 0.3 s | 1 s |
| Toàn Phong Bạo | `systems/skill/blade_tempest_skill.gd` | mỗi luồng kiếm khí đánh riêng | các luồng của một vòng xoay chung danh sách trúng: một quân ăn tối đa một luồng mỗi vòng |

`xp_mult` và `gold_mult` của wave boss do `model.py` tính lại cho ít quân hơn; tổng XP và gold mỗi wave giữ đúng mục tiêu.

### Số liệu sau khi đổi
`check_targets.py`: all balance targets met. Chưa chạy lại bot.

## 2026-12-09: skill chủ động theo rank

### Mục tiêu
Cd cố định theo rank của thẻ (C 6 s, B 7 s, A 8 s, S 10 s, mọi cấp); damage mỗi giây và vùng đánh theo rank: C < B < A < S, cùng rank tương đương, rank C vùng đánh ít nhất 4 m.

### Số liệu trước khi đổi
Damage mỗi giây cấp 1 theo `tools/balance/skill_model.py` (cd cũ theo cấp): C 25-35, bản B của skill C 29-70 (Kiếm khí B 70), B 22-29, A 20-58, S 27-34. Bán kính: Toàn Phong Trảm 3, Bom lửa 2.5-3.5, Chấn Địa 4.5, Lốc Hút 6.5, Trọng Lực Cầu 10; bản high tier phóng to bằng hệ số cứng trong code (×1.3, ×1.5, ×1.6).

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Cd skill chủ động | `reward_config.tres` (`tier_cooldowns`, mới) | cột `cooldown` theo cấp, 5-20 s | theo rank C/B/A/S: 6 / 7 / 8 / 10 s; bỏ dòng `cooldown` trong sheet `skills` |
| Sheet mới `target_skills` | `balance.xlsx` | không có | dps cấp 1: C 32, B 40, A 50, S 62; cấp 2 ×1.3, cấp 3 ×1.6; bán kính C 4, B 5, A 6, S 8 m; vệt chém width / range C 3 / 4, B 4.5 / 5, A 5 / 6 |
| Số high tier | sheet `skills` (dòng `<khóa>_high`) | bằng số rank gốc, vùng nhân hệ số trong code | số riêng; code bỏ hệ số phóng to (Toàn Phong Trảm, Kiếm khí, Bom lửa, Toàn Phong Bạo, Tam Liên Đột) |
| Damage mọi skill chủ động | sheet `skills` | xem `git log` | `model.py` khớp dps theo rank, giữ tỉ lệ giữa các khóa damage của skill |
| Kiếm khí của Toàn Phong Bạo | `blade_tempest_skill.gd`, `sword_wave_skill.gd` | ra từ 0.5 m, đủ rộng ngay | ra từ 0.3 m, rộng 0.2 m, rộng dần tới đủ khi ra khỏi vòng whirlwind (hitbox và VFX) |
| Thi triển ngắn | sheet `character` (`skill_cast_time`, mới) | Toàn Phong Trảm, Kiếm khí, Bom lửa, Chấn Địa không khóa di chuyển | đứng yên 0.3 s, chỉ dodge ngắt, hiệu ứng giữ nguyên |
| Thi triển Kiếm Vũ, Lốc Hút, Trọng Lực Cầu | `commander.gd` | giữ chỉ huy 6.2 s (Kiếm Vũ, click phóng kiếm), 3 s, 3 s | tới khi đủ 12 kiếm (1.2 s, click không còn kết thúc chiêu), 0.5 s, tới khi quả cầu đủ cỡ (0.5 s) |
| Dodge | `commander.gd` | ngắt chiêu và mất hiệu ứng (gom gió, Toàn Phong Bạo, Kiếm Vũ) | ngắt phần thi triển, hiệu ứng chạy tiếp; riêng Tam Liên Đột và Thiên Đao Giáng vẫn mất |
| Lốc Hút | `vortex_pull_skill.gd` | vòng theo chỉ huy, giảm 90% sát thương nhận khi hút | vòng ở chỗ gọi, bỏ giảm sát thương |
| Bom lửa rank B | sheet `skills` (`burn_damage` 60 / 78 / 96, `burn_duration` 3) | chỉ có damage vùng cháy | thêm thiêu đốt mỗi nhịp, cháy tiếp 3 s sau khi rời vùng; damage vùng giữ nguyên |
| Chấn Địa rank B | `ground_pound_skill.gd`, sheet `skills` (`wave_damage` 90 / 115 / 145, mới) | một đòn `damage_high` rồi đẩy | đòn đập bằng damage bản C, rồi shockwave là đòn riêng trước khi đẩy; tổng vẫn khớp dps rank B |
| VFX quả cầu Trọng Lực Cầu | `skill_area_fx.gd` (`well_sphere_radius`, `well_height`) | 3 m, tâm cao 3.3 m | 1.8 m, tâm cao 2.1 m; vùng đánh không đổi |
| Shockwave skill | `skill_area_fx.gd` (`shockwave_linger` 0.35) | biến mất ngay khi tới mép vòng | đứng ở mép vòng rồi mờ dần |
| Tam Liên Đột rank A | `triple_dash_skill.gd`, sheet `skills` (`wave_damage`) | shockwave chỉ là hình, 6.6 m | 0.3 s sau cú xoay: đòn riêng (`wave_damage`) và đẩy ra mép tầm với, cỡ đúng tầm với |
| Lực hút (Trọng Lực Cầu, Lốc Hút) | `enemy.gd`, `timed_skill.gd` | quái vẫn tự bước trong lúc bị hút | quái bị hút không tự bước (vẫn chạy animation đi) |
| Kiếm Vũ | `skill_area_fx.gd`, `skill_model.py` | kiếm chỉ đuổi theo con trỏ | kiếm tự lao vào quái trong 3 m quanh con trỏ; rank S những 1.5 s cuối đánh quái gần cáo, đại kiếm cắm vào quái gần cáo nhất; model tính 3 nhát/s ở tốc độ đánh |
| Đổi skill | `skill_runner.gd` | skill mới chờ max(cd còn lại, cd đầy) | skill mới sẵn sàng ngay |
| Thẻ Hút máu | `reward_config.tres` | rank B | rank A |
| Skill lên giáp boss | `boss_data.gd` (`skill_armor_resist` 1.0), `damage_calc.gd` | skill theo bảng kháng của giáp (SLASH 0.6, MAGIC và PIERCE 0) | mọi skill ăn đủ 100% lên giáp, không còn miễn nhiễm; kiếm thường vẫn 0.6 |
| Rết: máu, damage | `skeletal_centipede_boss.tres`, `model.py` (`boss_size`) | giáp 1000 + lõi 800, đòn bằng Bulwark | giáp 800 + lõi 640 (0.9 Bulwark), các đòn ×1.1 (lăn 33); model rút thời gian hạ Rết theo tỉ lệ máu; `boss_hp_scale` 0.4922, 0.4632, 0.6659, 0.7238, 0.8686, 0.8107; `boss_dmg_scale` 0.647, 0.606, 0.5283, 0.5108, 1, 1 |
| Đồng hồ enrage | `boss_timer.gd` | đếm từ lúc vào BOSS_COMBAT | đếm từ lúc boss mất máu lần đầu |
| Tam Liên Đột | `triple_dash_skill.gd` (`DASH_GAP`) | lướt cách nhau 0.4 s, chỉ bất tử lúc lướt | 0.25 s, bất tử cả chiêu |
| Shockwave Toàn Phong Trảm (high tier) | `whirlwind_skill.gd` | 0.25 s sau khi dùng | sau khi vòng kiếm mờ hẳn (thi triển + 0.2 s), đòn riêng |
| Kiếm Vũ | sheet `skills` (`speed_ref` 22, `speed_mult_min` 0.6, `speed_mult_max` 1.5) | damage mỗi kiếm cố định | nhân tốc độ kiếm / 22 m/s, kẹp 0.6-1.5 (phóng kiếm 60 m/s: ×1.5) |

### Số liệu sau khi đổi
`check_targets.py`: all balance targets met (dps mỗi rank và cấp trong ±5%, vùng đánh đúng rank). Kiếm Vũ dùng ước lượng 2 lần trúng mỗi giây lúc đuổi; chưa đo trong game. Chưa chạy lại bot.

## Giảm damage quân wave 5-20, hero khi thi triển skill, thành khi hero chết hoặc trong thành, boss wave 5 và 10 không giáp
| Mục | Chỗ chỉnh | Giá trị |
| --- | --- | --- |
| Damage quân wave 5-20 | sheet `targets` (`damage_scale_from` 5, `damage_scale_to` 20, `damage_scale` 0.8) | nhân vào `dmg_mult` và `structure_dmg_mult`, không để wave sau thấp hơn wave trước nên wave 5-8 gần như phẳng; `boss_dmg_scale` wave 5 chỉnh lại để đòn boss vẫn dưới trần 15% |
| Thành bị đánh | `GameConfig.fortress_unmanned_damage_taken` | 0.4 khi chỉ huy đã chết hoặc đang trong thành, không áp cho TRUE |
| Hero thi triển skill | `GameConfig.skill_cast_damage_taken` | 0.5 mọi skill, mọi wave, không áp cho TRUE |
| Boss wave 5 và 10 | `GameConfig.armorless_boss_waves` | không pha giáp, không kháng; máu giáp (chia cho kháng chém 0.6) cộng vào máu lõi |

## Tam Liên Đột, Sky Blade rank B, Blade Rain rank S, nhóm quái
| Mục | Chỗ chỉnh | Giá trị |
| --- | --- | --- |
| Sky Blade rank B | sheet `skills` (`wave_damage` 3 cấp, `damage_high` chia lại theo model) | thêm đợt damage cột sáng 0.8 s sau khi lưỡi đầu chạm đất; hoạt ảnh nhanh gấp 1.25 (`clip_time` 1.2 trong `CAST_SKILLS`) |
| Blade Rain rank S | `art/vfx/skill_area_fx.gd` (`_mark_enemies`, `_pick_slant_target`) | mỗi tiểu kiếm chọn một kẻ địch trong vòng tròn ngay khi vòng mở, không tracking; kiếm chưa có mục tiêu chọn bừa một kẻ địch lúc cắm và cắm chéo |
| Wave thường | `WaveTable` (`group_*`, `group_spawn_delay_*`) | 2 + wave/5 nhóm, tối đa 8, mỗi nhóm tối thiểu 4 quân, cách nhau 0.2 s trong nhóm |

## 2026-12-11: máu boss wave 5 và 10, damage wave 21-30, gold boss, nhịp wave, hút máu, Endless (Kiệt)

### Lý do
- Bulwark hạ trong khoảng 33 s, mục tiêu 25 s; Rết wave 10 làm theo cùng tỉ lệ.
- Damage quân nhảy 4.84 -> 6.35 (+31%) từ wave 20 sang 21 vì khoảng làm mềm 0.8 kết thúc ở wave 20.
- Gold wave boss thấp hơn wave trước (wave 5: 211 so với 273 ở wave 4, wave 10: 316 so với 481 ở wave 9), rồi wave sau vọt lên (wave 11: 549).
- Ngân sách quân các wave 14, 18, 19, 23 lệch nhịp so với wave lân cận.
- Hút máu hồi quá nhiều; hạ số và đưa thẻ lên rank S.
- Endless chưa đủ khó.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| `hp_tune` wave 5 / 10 | `balance.xlsx` sheet `target_boss` | 0.85 / 0.80 | 0.64 / 0.61 |
| `boss_hp_scale` boss 1 / 2 | `autoload/game_config.gd` | 0.5505 / 0.5181 | 0.4145 / 0.395 |
| `damage_scale2_from/to`, `damage_scale2` | `balance.xlsx` sheet `targets` | không có | 21 / 30 / 0.75 |
| `boss_gold_factor` | `balance.xlsx` sheet `targets` | không có (1.0) | 1.3 |
| `budget` wave 11-14 | `balance.xlsx` sheet `target_levels` | 35 / 40 / 42 / 44 | 35 / 39 / 43 / 47 |
| `budget` wave 16-19 | như trên | 52 / 55 / 60 / 64 | 54 / 58 / 62 / 66 |
| `budget` wave 21-24 | như trên | 72 / 75 / 81 / 84 | 73 / 77 / 81 / 85 |
| `budget` wave 26-29 | như trên | 94 / 100 / 104 / 107 | 92 / 96 / 100 / 104 |
| `lifesteal_pct` cấp 1 / 2 / 3 | `balance.xlsx` sheet `skills` | 0.015 / 0.025 / 0.035 | 0.0025 / 0.005 / 0.01 |
| Thẻ Hút máu | `data/config/reward_config.tres` | rank A | rank S |
| `dmg_mult_linear` | `data/config/scale_config.tres` | 0.2103448276 | 0.1491379310 (khớp wave 30 mới, 5.325) |

`dmg_mult` wave 30: 7.10 -> 5.325; hệ số damage vào công trình giảm cùng tỉ lệ. `model.py` hỗ trợ khoảng làm mềm thứ hai và `boss_gold_factor`; `check_targets.py` cho phép wave boss trả `boss_gold_factor` lần mục tiêu và wave sau boss trả ít hơn.

Endless (wave 31 trở đi, sinh trong game): mỗi wave 1 loại C, 2 loại B, 1-2 loại A; ngân sách chia 10/45/45 theo C/B/A, quân C tối đa 4 con; máu và damage tăng mỗi wave từ hệ số wave 30; mỗi wave 30-50% quân tinh anh (x1.3 kích thước, x1.6 máu, x1.25 damage); mỗi wave thường dùng ít nhất 2 vị trí spawn; boss Bulwark hoặc Rết 50-50, 35% boss to (x1.25 kích thước, x1.5 máu). Số trong nhóm Endless của `ScaleConfig` và cột `tier`, `endless_weight` của `wave_table.tres`.

### Số liệu
- Trước: báo cáo bot 20 seed ngày 2026-12-10 (bot hạ Bulwark wave 5 trong 41.6 s, Rết wave 10 trong 53.3 s, median).
- Mô hình sau đổi: thời gian hạ boss của người chơi trung bình wave 5 = 24.0 s, wave 10 = 20.6 s; gold wave boss 5 / 10 / 15 / 20 / 25 / 30 = 257 / 403 / 869 / 914 / 1740 / 1740.
- Chưa chạy bot sau đổi: cần chạy `run_balance_report.ps1` rồi bổ sung số đo ở đây.


## 2026-12-11: chỉ còn hai loại sát thương Vật lý và Phép, kháng boss, Rết nhảy né từ lần đầu

### Lý do
- Sáu loại sát thương (Xuyên, Nổ, Chém, Phép, Bẫy, Chuẩn) khó đọc; chỉ có Chém và Nổ thật sự có nguồn, miễn nhiễm làm Tháp cung vô dụng trước boss.
- Kiếm và skill cần một lựa chọn rõ trước từng boss.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Loại sát thương | `common/enums.gd` | PIERCE, BLAST, SLASH, MAGIC, TRAP, TRUE | PHYSICAL, MAGIC; sát thương bỏ qua giáp và dodge (rơi khỏi map, phạt thành, cột Hazard) là cờ trên đòn, không phải loại |
| Loại của kiếm | `balance.xlsx` sheet `weapons` (dòng `damage_type`, mới) | mọi kiếm SLASH | Kiếm thường, Nộ Kiếm: PHYSICAL; Hàn Sương, Lôi, Xích Tiêu, Truy Phong: MAGIC (cả hiệu ứng) |
| Loại của skill | `data/skills/*.tres` | Bom lửa BLAST, Lốc Hút và Trọng Lực Cầu MAGIC, còn lại SLASH | Kiếm khí, Toàn Phong Trảm, Thiên Đao Giáng, Toàn Phong Bạo, Tam Liên Đột, Kiếm Vũ: PHYSICAL; Bom lửa, Lốc Hút, Trọng Lực Cầu, Chấn Địa: MAGIC |
| Loại đòn của quân | `balance.xlsx` sheet `enemies` | SLASH, PIERCE (Cung thủ, Xạ thủ), BLAST (Lính cảm tử) | PHYSICAL |
| Tower | `tower_data.gd`, đạn tower | Tháp cung PIERCE, Tháp pháo BLAST, bị bảng kháng chặn | không có loại, không bị kháng (vẫn bỏ qua Hiệp sĩ đang bất tử) |
| Kháng của boss | `boss_data.gd` (`resisted_types`, `armor_resist_reduction` 0.7, `resist_reduction` 0.2), `bulwark_boss.tres`, `skeletal_centipede_boss.tres` | bảng kháng pha giáp (Bulwark miễn PIERCE, MAGIC; Rết miễn PIERCE, TRAP; SLASH 0.6; skill 1.0 lên giáp); TRANSITION ×1.5, EXPOSED ×1.25 | Bulwark kháng MAGIC, Rết kháng PHYSICAL; loại bị kháng ×0.3 khi còn giáp, ×0.8 khi hết giáp; loại kia ×1.0 mọi pha; bỏ ×1.5 / ×1.25 sau giáp, không còn miễn nhiễm |
| Boss không giáp (`armorless_boss_waves`) | `boss_enemy.gd` | máu giáp chia cho kháng chém 0.6 rồi cộng vào lõi | máu giáp cộng thẳng vào lõi; loại bị kháng ×0.8 |
| `sword_arc_deg` | `balance.xlsx` sheet `character` | bảng 120, `.tres` 90 (lệch) | bảng 90, khớp game |
| Nhảy né của Rết | `common/centipede_boss_data.gd` (`dash_unlock_appearance`) | từ lần xuất hiện 2 | từ lần xuất hiện 1 |
| Máu Rết wave 10 | `balance.xlsx` sheet `target_boss` (`hp_tune`), `GameConfig.boss_hp_scale` boss 2 | 0.61 / 0.395: 961 máu (lõi, không giáp) | 0.7615 / 0.4932: 1200 máu (667 giáp cộng 533 lõi, dồn vào lõi) |

### Số liệu
- Chưa đo: lần balance lại sau đổi cần chạy bot và `check_targets.py`; thời gian hạ boss sẽ đổi nhiều (kiếm thường lên giáp Bulwark từ ×0.6 thành ×1.0, Rết bị kiếm thường đánh ×0.3, tower đánh boss còn giáp; sau giáp bỏ ×1.25).

## 2026-12-14: máu và damage boss, damage tinh anh, phạt phá cọc, Necromancer ở endless

### Lý do
- Boss cuối run ngã quá nhanh, đòn boss và tinh anh lại quá đau; tinh anh không nên phá thành nhanh hơn quân thường nhiều.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Máu boss wave 15, 20 | `balance.xlsx` sheet `target_boss` (`hp_tune`), `GameConfig.boss_hp_scale` | 1.15 / 1.25; 0.7448 / 0.8095 | x1.5: 1.725 / 1.875; 1.1171 / 1.2143 |
| Máu boss wave 25, 30 (boss endless theo hệ số wave 30) | như trên | 1.5 / 1.4; 0.9714 / 0.9067 | x2: 3.0 / 2.8; 1.9428 / 1.8133 |
| Máu Necromancer | `data/bosses/necromancer_boss.tres` (`core_hp`) | 1400 | 2100, cùng hệ số wave 30 x2 thành x3 |
| Damage mọi boss | cột mới `dmg_tune` ở `target_boss`, `GameConfig.boss_dmg_scale` | 0.7096 / 0.7575 / 0.6603 / 0.6386 / 1 / 1 | x0.9: 0.6386 / 0.6817 / 0.5942 / 0.5747 / 0.9 / 0.9 |
| Đại pháo Necromancer lên thành | `necromancer_boss.tres` (`big_laser_fortress_share`) | 0.25 | 0.225 |
| Damage tinh anh wave 1-30 lên chỉ huy và tower | `common/scale_config.gd` (`elite_damage_mult`) | 2.5 | 1.5 (endless giữ 1.25) |
| Damage tinh anh lên thành | `common/scale_config.gd` (`elite_fortress_damage_mult`, mới) | 2.5, endless 1.25 | 1.07 mọi wave |
| Gold và uy tín boss chết sau khi nổi giận | `GameConfig.enrage_reward_mult` | 0.5 | 1.0 (không giảm) |
| Phạt boss khi phá đủ cọc | `GameConfig.hazard_pillars_boss_hp_pct` | 40% máu tối đa | 30% máu còn lại |
| Necromancer ở endless | `common/scale_config.gd` (`endless_hidden_boss_chance`, `endless_hidden_boss_block`, mới) | không có | 25% mỗi wave boss, tối đa một lần mỗi 20 wave |

### Số liệu
- Mô hình sau đổi: người chơi trung bình hạ boss wave 15 / 20 / 25 / 30 trong 64.7 / 63.3 / 112.5 / 94.5 s (trước: 43.1 / 42.2 / 56.3 / 47.3 s).
- Chưa chạy bot sau đổi.

## 2026-12-23: chiêu của 10 loại quân map 1 và quân tinh anh

### Lý do
- Quân thường chỉ đi tới và đánh, tinh anh chỉ to và trâu hơn. Mỗi loại có cách đánh riêng, tinh anh có chiêu riêng.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Số của từng chiêu (tầm, thời gian báo, hồi chiêu, bội số damage) | `data/enemies/skills/*.tres`, mặc định trong `common/enemy_skills/` | không có | xem từng file; damage là bội số đòn thường của quân đó |
| Khoảng cách Sát thủ hiện hình | `data/enemies/assassin.tres` (`stealth_reveal_radius`) | luôn ẩn với tháp | hiện trong 6 m quanh Chỉ huy |
| Cỡ chiêu của tinh anh so với bản thường | `GameConfig.enemy_elite_skill_size` | không có | 1.3 (bán kính, chiều rộng, tầm chém) |
| Số quân cùng tung chiêu vào Chỉ huy | `GameConfig.enemy_skill_max_casters` | không có | 3 |

Chiêu mới chỉ trúng Chỉ huy, nên damage lên thành và tháp không đổi. Máu, damage và cột trong `balance.xlsx` không đổi.

### Số liệu
- Bot nhóm quái (`tests/run_group_bot.ps1`), 8 seed mỗi ô, tỉ lệ Chỉ huy chết trước -> sau: 5 quân có B 2/40 -> 2/40; 10 quân 27/48 -> 32/48 (mục tiêu 55-85%). 3 quân C 0/48 -> 0/48, đo trước khi nới vùng đánh.
- Cùng bot với một con tinh anh trong nhóm, 6 seed, đo trước khi nới vùng đánh và thêm hệ số cỡ 1.3: 3 quân C 0/36 -> 0/36; 5 quân có B 6/30 -> 4/30.
- Chưa đo riêng Lực sĩ và Hiệp sĩ tinh anh, và chưa có số của người chơi thật.

## 2026-12-24: skill trong run chỉ còn một cấp

### Lý do
- Mua thẻ là có ngay skill, không phải mua lại để lên cấp hay lên hạng.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Số cấp của skill chủ động và bị động | `GameConfig.skill_max_level` | 3 | 1 |
| Số liệu 32 skill chủ động, 10 skill bị động | sheet `skills` | ba cấp | một cấp, lấy đúng số của cấp 2 cũ |
| `dps` theo rank C / B / A / S | sheet `target_skills` | 32 / 40 / 50 / 62 (cấp 1) | 41.6 / 52 / 65 / 80.6 (×1.3, bằng cấp 2 cũ) |
| `skill_growth_level2`, `skill_growth_level3` | sheet `targets` | 1.3 / 1.6 | bỏ |
| Thẻ lên cấp, thẻ lên hạng | `reward_config.gd` (`weight_level_up`, `weight_new`, `weight_new_all_maxed`, `rank_up_chances`) | có | bỏ; skill đang giữ không ra lại ở hạng nào |

Thẻ chỉ số, thẻ hiệu ứng tháp và thẻ nâng tháp không đổi. Giá thẻ, độ hiếm và giá reroll không đổi.

### Số liệu
- So với trước: skill mới mua mạnh hơn khoảng 30%, so với skill cấp 3 cũ yếu hơn khoảng 19%.
- Chưa chạy bot sau đổi. Cần xem lại sức mạnh cuối run và lượng gold thừa.

## 2026-12-24: Sửa chữa toàn bộ một lần mỗi run

### Lý do
- Góp ý chơi thử: mỗi wave mua lại được thì thành hầu như không bao giờ nguy hiểm.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Số lần mua Sửa chữa toàn bộ ở cửa hàng trong thành | `entities/commander/town_supplies.gd` | 1 lần mỗi wave | 1 lần mỗi run (giá giữ nguyên) |

### Số liệu
- Chưa chạy bot sau đổi.

## 2026-12-24: Sát thủ đánh trúng là mất tàng hình, Kiếm Vũ tự nhắm trên điện thoại

### Lý do
- Góp ý chơi thử: Sát thủ đứng chém thành mà tháp vẫn không bắn được; Kiếm Vũ trên điện thoại đứng yên nếu không chạm sân.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Tàng hình của Sát thủ | `entities/enemy/enemy.gd` (`has_struck`) | luôn ẩn khi cách Chỉ huy hơn 6 m | mất hẳn từ đòn đầu tiên trúng Chỉ huy, tháp hoặc thành |
| Ngắm của Kiếm Vũ trên điện thoại | `art/vfx/skill_fx_manager.gd` (`_rain_aim`) | đứng yên tới khi chạm sân | tự tìm kẻ địch trong 12 m, ngón tay đặt trên sân thì theo ngón tay |

### Số liệu
- Chưa chạy bot sau đổi.

## 2026-12-24: Đòn cuối của Xích Tiêu Kiếm để lại vệt cháy

### Lý do
- Góp ý chơi thử: đòn bổ xuống đất cần to hơn và để lại vùng cháy gây sát thương trong 5 giây.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Tổng sát thương của vệt cháy lên một kẻ địch đứng trong vệt cả 5 giây | `balance.xlsx`, sheet `weapons`, `burn` / `ground_total_pct` | không có | 1.5 (150% sát thương cơ bản của kiếm, tức 30% mỗi giây; Bom lửa cấp 1 là 48% mỗi giây) |
| Thời gian cháy | `ground_duration` | không có | 5 s |
| Chiều dài, chiều rộng vệt | `ground_length`, `ground_width` | không có | 9 m, 2.4 m |

Vệt cháy đánh theo nhịp 0,5 giây, loại Phép, tính là hiệu ứng của vũ khí nên không đẩy lùi và không làm choáng. Nhiều vệt chồng lên nhau không cộng dồn: mỗi nhịp một kẻ địch chỉ trúng một lần. Cú chém cuối vẫn giữ sát thương và tầm cũ.

### Số liệu
- Chưa chạy bot sau đổi.

## 2026-12-24: Đòn cuối của Hàn Sương Kiếm đóng băng quanh người

### Lý do
- Góp ý chơi thử: đòn cuối cần đánh ra một vòng quanh Chỉ huy, kẻ địch trong vòng bị đóng băng.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Bán kính đóng băng | `balance.xlsx`, sheet `weapons`, `frost` / `freeze_radius` | không có | 4.5 m |
| Thời gian đóng băng | `freeze_duration` | không có | 2 s |

Đóng băng là choáng có sẵn (`Enemy.apply_freeze`): boss không bị, và sau khi tan băng kẻ địch miễn choáng 3 giây (`enemy_stun_immunity_time`) nên không giữ được mãi. Hơi lạnh không gây sát thương. Các nhát trúng vẫn làm chậm 20% trong 3 giây như cũ.

### Số liệu
- Chưa chạy bot sau đổi.

## 2026-12-24: Lôi Kiếm đánh lan mỗi nhát, đòn cuối gọi tám tia sét

### Lý do
- Góp ý chơi thử: đòn cuối cần giáng 7 đến 8 tia sét lớn trên một vùng rộng, và mỗi nhát chém lan sang kẻ địch đứng gần.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Sét lan khi chém thường | `balance.xlsx`, sheet `weapons`, `chain_lightning` / `chain_cooldown` (bỏ) | mỗi 5 s một lần | nhát nào trúng cũng lan một lần; kỹ năng không còn phóng sét lan (xem mục "Kỹ năng tách khỏi kiếm") |
| Số tia của đòn cuối | `bolt_count` | không có | 8 |
| Bán kính vùng sét | `bolt_area` | không có | 5 m |
| Bán kính trúng của một tia | `bolt_radius` | không có | 1.2 m |
| Sát thương của tia | `bolt_damage_pct` | không có | 0.8 (80% sát thương cơ bản của kiếm; 0 là chỉ còn hình) |

Mỗi tia ngả vào kẻ địch gần chỗ nó nhất trong 1,5 m. Một kẻ địch chỉ trúng một lần dù đứng giữa hai tia. Tia tính là hiệu ứng của vũ khí: không đẩy lùi, không choáng, không kéo thêm sét lan. Số lần lan tối đa (3 kẻ địch), tầm lan (2 m) và 20% sát thương giữ nguyên.

### Số liệu
- Chưa chạy bot sau đổi.

## 2026-12-25: Hàn Sương Kiếm thành trọng kiếm

### Lý do
- Góp ý chơi thử: kiếm băng cần nặng tay, chém chậm hơn kiếm thường nhưng rộng, xa và trúng nhiều kẻ địch; đòn cuối tới sớm hơn và rộng hơn; rút kiếm xong kẻ địch vẫn còn đóng băng.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Tầm chém | `balance.xlsx`, sheet `weapons`, `frost` / `range_mult` | 1 | 1.35 (2,97 m) |
| Tốc độ chém | `attack_speed_mult` | không có | 0.7 (0,56 s một nhát, kiếm thường 0,39 s) |
| Góc chém | `swing_arc_deg` | 90° như kiếm thường | 150° |
| Số kẻ địch một nhát | `swing_targets` | 3 như kiếm thường | 8 |
| Số nhát trước đòn cuối | `combo_swings` | 6 | 5 |
| Bán kính đóng băng | `freeze_radius` | 4.5 m | 6.5 m |

Sát thương một nhát giữ nguyên, nên đánh một mục tiêu yếu hơn kiếm thường khoảng 30%, bù lại khi đánh đám đông.

### Số liệu
- Chưa chạy bot sau đổi.

## 2026-12-25: Đòn cuối của Lôi Kiếm gọi rồng thay tám tia sét

### Lý do
- Góp ý chơi thử: đòn cuối gọi một con rồng sét tự săn mục tiêu, lượn vòng cung và trượt dài theo đà; ai chạm vào đầu hay thân rồng thì bị một cột sét giáng xuống.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| `bolt_count`, `bolt_area` | `balance.xlsx`, sheet `weapons`, `chain_lightning` | 8, 5 m | bỏ |
| Bán kính gây sát thương của một cột sét | `bolt_radius` | 1.2 m | 3 m (Bom lửa là 3,4 m) |
| Sát thương của một cột sét | `bolt_damage_pct` | 0.8 sát thương một nhát | giữ nguyên |
| Ở trong rồng bao lâu thì bị giáng thêm cột nữa | `bolt_again` | không có | 1 s |
| Thời gian rồng ở lại | `dragon_time` | không có | 15 s |
| Hồi chiêu, tính từ lúc rồng biến mất | `dragon_cooldown` | không có | 20 s |
| Tầm săn tính từ Chỉ huy | `dragon_range` | không có | 14 m |
| Độ bền mất khi gọi | `dragon_wear` | không có | 3 điểm |

Bản thân rồng không gây sát thương, chỉ gọi cột sét. Thân dài 17,2 m, chạm chỗ nào cũng tính. Ra khỏi rồng rồi chạm lại thì bị giáng tiếp. Hai cột sát nhau thì kẻ địch đứng ở phần chung chịu cả hai. Boss tính như quái thường. Mỗi Chỉ huy chỉ có một con rồng của mình. Đòn cuối đánh lúc rồng còn trên sân hoặc đang hồi thì chỉ chém, không mất độ bền.

### Số liệu
- Chưa chạy bot sau đổi.

## 2026-12-25: Truy Phong Kiếm thành Song Đao Phong Ba

### Lý do
- Góp ý chơi thử: đổi thành hai đao chém luân phiên, chạy nhanh hơn, hất xa hơn, đòn cuối gọi một cơn lốc lớn hất tung kẻ địch rồi tách thành bốn cơn nhỏ cuốn kẻ địch theo.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Tốc độ đánh | `balance.xlsx`, sheet `weapons`, `swift` / `swift_attack_speed_mult` | 1.5 | 1.3 |
| Số nhát trước đòn cuối | `combo_swings` | 6 | 5 |
| Tốc độ chạy khi cầm | `move_speed_mult` | không có | 1.3 |
| Lực hất của mỗi nhát | `knockback_mult` | không có | 1.8 |
| Góc của đòn cuối | `last_arc_deg` | 90° như kiếm thường | 360° |
| Số cơn lốc, góc lệch | `tornado_count`, `tornado_angle` | không có | 4, 45° (đi chéo; 0 là đi theo hình dấu cộng) |
| Lốc lớn: thời gian, bán kính, hất ra xa, hất cao | `storm_time`, `storm_radius`, `storm_push`, `storm_height` | không có | 0.6 s, 3.2 m, 3.6 m, 2.4 m |
| Lốc nhỏ hất cao | `tornado_height` | không có | 0.9 m |
| Choáng khi bị lốc lớn hất | `launch_stun` | không có | 1.5 s |
| Lốc nhỏ: thời gian, tốc độ, bán kính | `tornado_time`, `tornado_speed`, `tornado_radius` | không có | 1.9 s, 5.5 m/s, 1.6 m |

Lốc không gây sát thương và không cuốn boss.

### Số liệu
- Chưa chạy bot sau đổi.

## 2026-12-25: Nộ Kiếm thành Ma Kiếm

### Lý do
- Góp ý chơi thử: đổi hẳn cách chơi sang hút máu, biến quái về phe mình và gọi quân khi đầy thanh nộ.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| `rampage_hp_*`, `rampage_bonus_*` | `balance.xlsx`, sheet `weapons`, `rampage` | 80/50/30% máu: +10/25/50% sát thương | bỏ |
| Phần phép của mỗi nhát | `magic_share` | không có | 0.5 (nửa phép, nửa vật lý, tính kháng riêng) |
| Hút máu | `lifesteal` | không có | 0.03 sát thương gây ra |
| Tỉ lệ biến quái về phe mình | `turn_chance` | không có | 0.01 mỗi kẻ địch trúng, trừ boss |
| Tốc độ mòn | `wear_mult` | không có | 2 |
| Thanh nộ | `rage_max` | không có | 50 kẻ địch bị chém hoặc bị kỹ năng chủ động đánh trúng |
| Số quân gọi lên khi không có boss | `ally_count` | không có | 10, trong đó 3 đến 5 elite (`elite_min`, `elite_max`) |
| Tỉ lệ đợt gọi có boss | `boss_chance` | không có | 0.5, khi trong run đã hạ ít nhất một boss |
| Đợt có boss | `boss_units`, `boss_elite_max` | không có | 1 boss và 5 quái, nhiều nhất 1 elite |
| Thời gian quân ở lại | `ally_time` | không có | 10 s |
| Sát thương của quân | `ally_damage_mult` | không có | 2 lần, nhân thêm hệ số máu của wave |

Quân gọi lên chỉ lấy từ những loại quái, elite và boss đã hạ trong run này; chưa hạ loại nào thì không gọi được ai và thanh nộ giữ nguyên.

### Số liệu
- Chưa chạy bot sau đổi.

## 2026-12-25: Kỹ năng tách khỏi kiếm

### Lý do
- Góp ý chơi thử: kỹ năng không dùng hiệu ứng của kiếm đang cầm và không làm mòn kiếm.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Làm chậm, thiêu đốt, sét lan của kiếm khi kỹ năng trúng địch | `entities/commander/commander.gd` | có | không |
| Độ bền mất khi hạ địch bằng kỹ năng, kể cả bằng lửa kỹ năng để lại | `entities/commander/commander.gd` | 1 | 0 |
| Hồi giữa hai lần sét lan của kỹ năng, `chain_cooldown` | `balance.xlsx`, sheet `weapons`, `chain_lightning` | 5 s | bỏ |

Thẻ bị động cũng là kỹ năng: đòn của chúng theo cùng luật. Ngoại lệ duy nhất là thanh nộ của Ma Kiếm: mỗi lần kỹ năng chủ động đánh trúng một kẻ địch vẫn cộng 1 nộ.

### Số liệu
- Chưa chạy bot sau đổi.

## 2026-12-25: Lăn tới chậm hơn một chút

### Lý do
- Góp ý chơi thử: cú lăn của Chỉ huy hơi nhanh.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Thời gian lăn tới, cũng là thời gian miễn thương của cú lăn | `entities/commander/commander.gd` (`ROLL_TIME`) | 0.3 s | 0.351 s |

Quãng đường giữ nguyên 4 m. Né lùi và né sang bên vẫn 0.3 s.

### Số liệu
- Chưa chạy bot sau đổi.

## 2026-12-25: Quân của Ma Kiếm tự nổ khi hết giờ

### Lý do
- Góp ý chơi thử: quân gọi lên hết giờ thì gục xuống, nên cho tự bạo.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Bán kính vụ nổ, tính từ mép thân quái | `balance.xlsx`, sheet `weapons`, `rampage`, `ally_blast_radius` | không có | 2.5 m |
| Sát thương vụ nổ | `ally_blast_mult` | không có | 3 lần một đòn của chính con đó |

Quái bị Ma Kiếm biến về phe mình cũng nổ như vậy. Con nào bị hạ trước khi hết giờ thì không nổ. Vụ nổ không đẩy lùi, không trúng Chỉ huy, trụ và quân phe mình.

### Số liệu
- Chưa chạy bot sau đổi.

## 2026-12-25: Tháp cung và Pháo Laser về vai trò phụ trợ

### Lý do
- Ba Tháp cung cấp 3 không thẻ gây 125 DPS lên một mục tiêu, hơn hai lần kiếm của Chỉ huy cấp 10 (58); thêm Tên Sét, Cự Tiễn và Trọng Thương thì lên 194, trước 5 quân là 381. Mục tiêu là khoảng 30% sát thương từ tháp.
- Ba Tháp pháo có Pháo Laser cấp 3 gây 248 DPS lên quân trâu nhất, không giới hạn tầm, gấp 3.5 lần đạn thường (70).

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Tên Sét, đổi tên thành Lôi Tiễn (`tower_chain`) | sheet `skills` | sét lan 30% sát thương mũi tên | 10%; mỗi lần giật cộng một điện tích (4 s), đủ 5 thì choáng 1 s |
| Cự Tiễn (`tower_giant`) | sheet `skills`, `tower.gd` | 2 / 3 / 5 lần sát thương | sát thương thường; nhắm chỗ đông nhất, hất văng quân trong 2.5 / 3 / 3.5 m ra 3 / 3.5 / 4 m, choáng 0.4 / 0.6 / 0.8 s |
| Pháo Laser (`tower_laser`): tia | sheet `skills` | 200 / 250 / 300% | 120 / 135 / 150% |
| Pháo Laser: thiêu đốt | sheet `skills` | 80 / 90 / 100% trong 3 s | 50 / 65 / 80% trong 5 s |
| Pháo Laser: hố lửa | sheet `skills`, `laser_hole.gd` | mỗi phát, 1.5 / 1.75 / 2 m, 3 s | mỗi phát thứ ba, 2 / 2.5 / 3 m, 6 / 7 / 8 s, làm chậm 20 / 30 / 40% |
| Tên Chỉ Điểm (`tower_mark`): tốc bắn | sheet `skills` | +20% | +10% |
| Tên Chỉ Điểm: sát thương Chỉ huy cộng thêm | sheet `skills` | 30% mỗi mũi, tối đa 120% | 20% mỗi mũi, tối đa 80% |
| Đạn Khói (`tower_smoke`), thẻ mới hạng B cho Tháp pháo | sheet `skills`, `smoke_shot.gd` | không có | mỗi 6 s thay một phát bằng khói 3 m trong 4 s; quân trong khói gây ít hơn 25% sát thương (boss 12.5%) |
| Giảm hồi máu của quân, chỉ có ở thẻ Tháp pháo | sheet `skills` (`heal_cut`) | không có | hố lửa 50%, Băng giá 25% trong 2 s, Đạn Khói 25%; không cộng dồn, lấy mức cao nhất; không tính boss |

Sát thương gốc của Tháp cung và Tháp pháo không đổi, chỉ chỉnh thẻ.

Choáng của hai thẻ dùng chung luật miễn nhiễm 3 s sau mỗi lần choáng; boss không bị choáng hay đẩy.
