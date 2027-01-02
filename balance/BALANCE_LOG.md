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

## 2026-12-25: map còn 18 wave, tối đa 30 quân mỗi wave, boss giữa run ngẫu nhiên

### Lý do
- Người chơi mất khoảng 20 phút (tốc độ x1) để xong một map; mục tiêu là 12 phút, vẫn giữ đường cấp và độ khó tăng dần.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Số wave của map | `GameConfig.victory_wave` | 30 | 18 |
| Boss giữa run | `systems/wave/boss_schedule.gd`, `GameConfig.mid_boss_*`, `boss_min_gap` | 5 boss, wave 5/10/15/20/25 | 2-4 boss, bốc theo seed ở wave 3-15, cách nhau ít nhất 3 wave, mỗi con tối đa một lần |
| Boss cuối | `GameModeData.final_boss` | wave 30 | wave 18, vẫn boss cũ |
| Số quân mỗi wave | `GameConfig.wave_max_units` | tới 53 | tối đa 30, cả endless |
| Wave cũ -> wave mới | mọi sheet `target_*`, `waves`, `wave_rewards` | w | w x 0.6 |
| XP, gold của wave boss | `WaveManager` | tính riêng cho wave boss | bằng wave thường cùng chỗ, gold x1.3; boss trả 60% |
| `boss_hp_scale`, `boss_dmg_scale` | `GameConfig` | theo thứ tự boss | theo wave |
| Máu boss Vực Băng | `cave.tres` | 0.75 / 0.63 / 0.9 / 1.05 / 1.28 / 1.45 theo thứ tự | theo wave: 0.7 ở wave 3, 0.55 ở wave 9, 0.7 ở wave 12, 1.45 ở wave 18 |
| Giờ của một vòng | `cycle_flag_seconds`, `cycle_boss_seconds` | 4 mốc cố định, boss ở giây 300 | mỗi đợt 65 s, boss 105 s sau đợt cuối |
| Danh vọng mỗi wave | `wave_prestige_base`, `wave_prestige_step` | 2 + wave/5 | 5 + wave/3 (tổng cả map vẫn 141) |
| Mithril mỗi wave | sheet `wave_rewards` | 1 | 2, 2, 1 (tổng vẫn 30) |
| Endless | `endless_wave_offset`, `endless_rank_waves` | từ wave 31, hạng ở 30/35/40/50/60 | từ wave 19 mạnh như wave 31 cũ, hạng ở 18/23/28/38/48 |

### Số liệu
- Bot, luật thật, 4 seed mỗi chế độ, tốc độ x1: campaign 8.5-9.8 phút, endless tới wave 18 10.5-11.6, Vực Băng 10.2-11.6. Trước đổi: 15.4-16.2, 18-20, 17-20. Người chơi campaign chậm hơn bot khoảng 1.17 lần, campaign còn thêm boss ẩn khoảng 1.8 phút.
- Cấp ở 1/3, 2/3 và cuối map: 26-27 / 36-38 / 42-43 (campaign, endless), trước đổi 26-27 / 37-38 / 44.
- Điểm hắc ám: bot mất thành ở wave 11-13, tức 60-70% map; trước đổi trung bình 58% map (6 seed).
- Chưa có số của người chơi thật.

## 2026-12-25: chỉ số Tấn công của chỉ huy

### Thay đổi
- Chỉ huy có chỉ số **Tấn công** (`attack`, sheet `character`, 20 ở cấp 0, thêm 3% mỗi cấp). Đánh thường, skill, thẻ bị động và hiệu ứng vũ khí đều gây damage theo % của số này.

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Damage gốc | `commander_stats.tres` | `sword_damage` = 20 | `attack` = 20 |
| Nhát 1, nhát 2, nhát kết thúc | `commander_stats.tres` | 1 / 1 / `combo_hit3_mult` = 1.5 | `attack_pct_hit1..3` = 100 / 100 / 150 (%) |
| Thẻ Sắc bén | `sharpness.tres` | +8% damage kiếm và +8% damage skill | +8% Tấn công |

- Các phần trăm thưởng vẫn cộng với nhau như trước (Tấn công + riêng đánh thường hoặc skill + vũ khí), nên damage mỗi đòn không đổi.
- Cộng thẳng vào Tấn công (`StatBlock.set_add(&"attack", ...)`) giờ tăng cả skill; trước đây chỉ tăng kiếm. Hiện chưa có thẻ hay vật phẩm nào dùng cách này.

### Số liệu
- Bot campaign 3 seed: thắng cả 3, 8.8-9.9 phút, cấp 42-43 (trước đổi 8.5-10.2 phút, cấp 42-43). Đánh thường chiếm 39-57% damage của chỉ huy, skill phần còn lại.

## 2026-12-25: campaign map 1 về chỉ số gốc

### Lý do
- Campaign đang có quân yếu hơn và nhiều gold hơn các chế độ khác; bot gần như không mất máu thành (còn 94-95% cuối map).

### Thay đổi (`data/config/game_modes/campaign.tres`)
| Tham số | Cũ | Mới |
| --- | --- | --- |
| `gold_mult` | 1.4 | 1 (bỏ dòng, dùng mặc định) |
| `enemy_hp_mult` | 0.7 | 1 |
| `damage_to_commander_mult`, `damage_to_fortress_mult` | 0.5 / 0.5 | 1 / 1 |
| `grunt_speed_mult` | 0.9 | 1 |
| `speed_cap_over_grunt` | 1.1 | 0 (không giới hạn) |

- Giữ nguyên `prestige_mult` = 0.4 và `commander_fall_cost_pct` = 0.05.

### Số liệu
- Bot, chơi tới wave 18, trước 3 seed, sau 6 seed:

| | Trước | Sau | Mục tiêu |
| --- | --- | --- | --- |
| Số phút (x1) | 8.8-9.9 | 10.4-11.1 | 12 cho người chơi |
| Máu thành sau wave 6 | 100% | 93-95% | 85-100% |
| Máu thành sau wave 12 | 95% | 73-88% | 65-90% |
| Máu thành cuối map | 94-95% | 54-86%, trung vị 60% | 40-75% |
| Gold cả map | 28000-31000 | 19800-21300 | |
| Cấp cuối map | 42-43 | 42-43 | |

- Bot vẫn thắng cả 6 run. Bot chơi gần tối đa nên tỉ lệ thắng của người chơi sẽ thấp hơn; chưa có số của người chơi thật.

## 2026-12-25: đường XP, gold, độ khó nhấp nhô đi lên; wave boss đông quân; cuối wave không còn quân lẻ

### Mục tiêu
- XP, gold và độ khó mỗi wave được nhấp nhô nhưng luôn đi lên: không wave nào thấp hơn wave trước quá 10%, ba wave nào cũng hơn ba wave trước đó.
- Quân đi cùng boss quấy người chơi và tạo sức ép lên thành, nhưng gần như không cho gold.
- Wave nối nhau liên tục, không còn cảnh đi tìm 1-3 con cuối.

### Lý do
- Trước đây XP dồn vào waves 3-6 (tới 125 mỗi wave) rồi tụt còn 65 ở wave 7 và 45 ở waves 13-17. Gold đứng yên trong khối 6 wave.
- Độ khó tụt 13-14% ở wave 3, 21% ở wave 17, 29% ở wave 18. Boss ở wave 8-9 khó gấp đôi wave bên cạnh, boss ở wave 5-6 lại dễ hơn 24-42%.
- Wave sau chỉ được gọi khi đã chết 90% quân, nên wave nào cũng phải còn 1-3 con mới đi tiếp.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| XP mỗi wave | `target_levels.xp` | tính từ đường cấp | 45 48 50 53 58 56 61 67 63 69 73 76 77 83 78 85 92 84 (tổng 1218) |
| Gold mỗi wave | `target_levels.gold` | số reroll và thẻ theo khối 6 wave | 300 390 400 520 660 650 810 990 980 1160 1390 1360 1580 1870 1800 2060 2390 2270 (tổng 21580, cũ 21617) |
| Cấp cuối wave | `target_levels.level_end` | 5 10 15 19 24 28 30 31 33 35 37 39 40 41 42 43 44 45 | 6 10 13 16 19 21 23 26 28 30 32 34 36 38 40 42 44 45 |
| Ngân sách quân | `target_levels.budget` | 9 14 18 22 27 32 38 44 50 57 63 70 76 82 88 95 101 104 | 9 12 23 31 34 43 48 55 58 58 59 60 72 74 75 77 97 104 |
| Quân đi cùng boss | `boss_escort_count` | 4, ra cùng lúc | 29, từng tốp 3 con cách nhau 8 giây, tối đa 8 con sống |
| Loại bỏ qua chỉ huy | `boss_escort_ignore_max`, `boss_ignore_from_group` | | 1 con mỗi loại, từ tốp thứ tư |
| Gọi quân cạnh boss | `boss_call_chance`, `boss_call_cooldown` | | 10% mỗi lần có quân chết, chờ 16 giây |
| Boss chết | `WaveManager` | chỉ boss cuối dọn quân còn lại | boss nào cũng vậy, quân tan biến, không trả thưởng |
| Gold wave boss | `boss_gold_share`, `boss_reward_share` | 1.3 / 0.6 | 0.95 / 0.8 |
| XP boss | `boss_xp_share` (mới) | 0.6 | 0.7 |
| Máu boss theo wave | `boss_hp_scale` | 0.41 đến 1.94 | 0.44 đến 1.48, thêm số thứ 19 (1.8133) để boss endless giữ nguyên |
| Máu riêng từng boss | `boss_hp_by_look` (mới) | | Đồ Tể 0.85, Thiết Bích 1.15 |
| Đòn mạnh nhất của boss | `target_boss.max_hit_pct` | trần 15% tới wave 12 | thêm 16% / 17.5% / 19% cho wave 13-15 |
| Gọi wave sau | `cycle_clear_ratio` -> `cycle_call_left` | chết 90% | còn 5 con (Điểm hắc ám 3); trước boss phải hết quân bỏ qua chỉ huy |
| Chờ trước wave gọi sớm | `cycle_early_warning` | 6 giây | 3 giây |
| Dòng quân nhả lẻ | `cycle_trickle_chance` | 0.2 | 0 |

- Boss ở waves 7-15 ít máu hơn trước khoảng một nửa. Đó là cái giá của luật 10%: thêm quân mà giữ máu cũ thì wave boss khó gấp 2-3 lần wave bên cạnh.
- `boss_hp_scale` dùng chung cho campaign, endless (waves 1-18), nightmare và Điểm hắc ám; Vực Băng có danh sách riêng, không đổi.
- `check_targets.py` kiểm thêm XP, gold, độ khó theo `swing_max`; report của bot có thêm biểu đồ độ khó và bảng `boss_waves.csv`.

### Số liệu
Bot campaign. Cột "sau" là 48 run: 24 run ngay trước lần chỉnh máu boss wave 8, 14 và XP wave 11, 12, 18, và 24 run sau đó. Gold wave 17-18 chỉnh thêm 1-2% sau 48 run này; 6 run nữa trên bản cuối thắng 5.

| | Trước (6 run) | Sau (48 run) | Mục tiêu |
| --- | --- | --- | --- |
| Thắng | 6/6 | 42/48 | 60-75% cho người chơi |
| Máu thành sau wave 6 / 12 / 18 | 95 / 82 / 60% | 95 / 82 / 52% | 85-100 / 65-90 / 40-75% |
| Phút (x1) | 10.8 | 10.1 | 12 cho người chơi |
| Gold cả map | 21.0k | 19.2k | |

- Độ khó trung bình mỗi wave: 49 72 79 79 80 82 85 85 93 100 118 120 135 125 162 171 171 193. Không wave nào thấp hơn wave trước quá 10%; XP và gold cũng vậy.
- Wave có boss so với wave thường ngay trước: từ -15% đến +32%; wave thường ngay sau boss: thấp nhất -8%. Năm boss chỉ còn chênh nhau 0.88-1.13 lần (trước khi bù 0.8-1.4).
- Một run lẻ vẫn có chỗ tụt quá 10%, vì cùng một wave mỗi run khác nhau 14-31%. Luật 10% đúng cho mục tiêu và cho trung bình nhiều run.
- Quân lẻ cuối wave, bot chơi kiểu chờ đồng hồ (`--no-early`, 6 run): 5.5 giây cả run, trước đổi 3.5 giây mỗi wave thường.
- 6 run thua: 5 ở boss cuối, 1 ở wave 17. Muốn dễ hơn thì hạ `hp_tune` wave 18 trong `target_boss`.
- Chưa có số của người chơi thật, các chế độ khác chỉ chạy thử 3 run mỗi chế độ: Vực Băng và endless tới wave 18 thắng cả 3, nightmare mất thành ở wave 13-14, Điểm hắc ám ở wave 9-14 (trước đổi 11-16). Vực Băng và Điểm hắc ám dùng chung bảng thưởng nên XP và gold ở đó vẫn nhấp nhô quá 10%.

## 2026-12-25: chỉnh sức mạnh 15 skill chủ động

### Mục tiêu
- Giảm sức mạnh Trọng Lực Cầu, Kiếm Vũ S, Toàn Phong Bạo A, Thiên Đao Giáng và sát thương Lốc Hút; tăng tầm, sát thương hoặc nhịp của các skill còn lại trong bảng.

### Thay đổi
| Skill | Tham số | Cũ | Mới |
| --- | --- | --- | --- |
| Trọng Lực Cầu A / S | `damage` | 695 / 1025 | 415 / 615 (x0.6) |
| Kiếm Vũ S | `damage_high`, `crack_damage`, `big_damage` | 31 / 63 / 315 | 22 / 44 / 220 (x0.7) |
| Kiếm Vũ A, S | gia tốc lúc truy đuổi (`rain_accel` trong `skill_area_fx.gd`) | 35 | 52.5 (đạt tốc độ tối đa nhanh hơn 1.5 lần) |
| Toàn Phong Bạo A | `whirl_damage_high`, `wave_damage_high` | 140 / 135 | 110 / 110 (x0.8) |
| Lốc Hút B / A | `damage` | 520 / 715 | 470 / 645 (x0.9) |
| Lốc Hút B / A | `radius` | 5 / 6 | 6 / 7.2 (x1.2) |
| Thiên Đao Giáng C / B | `radius` | 3.5 / 4.5 | 3.15 / 4.05 (x0.9) |
| Kiếm Khí C / B | `width` | 3.6 / 5.1 | 5.4 / 7.65 (x1.5) |
| Toàn Phong Trảm C / B | `radius` | 4 / 5 | 5.2 / 6.5 (x1.3) |
| Tam Liên Đột B | `reach` | 5 | 6 (x1.2) |
| Linh Phù | `damage`, `push`, `radius` (bùa đỏ) | 72 / 1 / 2.5 | 108 / 2 / 3.75 |
| Tinh Vũ | `damage` | 17 | 20 (x1.2) |
| Huyết Khế | `damage` | 390 | 545 (x1.4) |
| Xích Lôi | lần đánh dồn vào mục tiêu cuối | nửa sát thương | đủ sát thương |
| Xích Lôi | `jump_range` | 7 | 9.1 (x1.3) |
| Linh Hồ Phân Thân | `radius` | 6 | 7.2 (x1.2) |
| Linh Hồ Phân Thân | số nhát chém trong 5 giây | 4 | 7 |
| Phong Bộ | niệm | 0.5 giây | không (`instant`) |
| Tàn Ảnh | `radius` | 4 | 5.2 (x1.3) |
| Tàn Ảnh | chờ sau khi lướt (`DASH_RECOVERY`) | 0.1 giây | 0.05 giây |

- `dps` lên một quân theo `skill_model.py`: Xích Lôi 52 -> 99 (đánh một mình một quân), Huyết Khế 64 -> 90, Linh Phù 52 -> 79, Tinh Vũ 64 -> 75, Linh Hồ Phân Thân 52 -> 70; Trọng Lực Cầu 65 -> 39 (A) và 81 -> 48 (S), Kiếm Vũ S 81 -> 57, Toàn Phong Bạo A 65 -> 52, Lốc Hút 52 -> 47 (B) và 65 -> 59 (A).

### Số liệu
- Chưa đo bằng bot và chưa chơi thử.

## 2026-12-25: damage quân từ wave 10, máu boss wave 6-18, Kiếm Khí dài và hẹp hơn

### Mục tiêu
- Từ wave 10 quân đánh thành nhẹ hơn hẳn và đánh chỉ huy nhẹ hơn một chút; boss từ wave 6 trâu hơn.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Damage lên thành từ wave 10 | `targets.late_damage_from`, `late_damage_fortress` (mới) | | x0.6 (`structure_dmg_mult` wave 10-18: 1.64-2.68 -> 0.98-1.61) |
| Damage lên chỉ huy từ wave 10 | `targets.late_damage_commander` (mới) | | x0.9 (`dmg_mult` wave 10-18: 3.6-5.33 -> 3.24-4.79) |
| Đòn mạnh nhất của boss wave 10-15 | `target_boss.max_hit_pct` | 15 / 16 / 17.5 / 19% | x0.9 |
| Máu boss wave 6-11 | `target_boss.hp_tune`, `boss_hp_scale` | 0.53-0.63 | 0.79-0.95 (x1.5) |
| Máu boss wave 12-18 | `target_boss.hp_tune`, `boss_hp_scale` | 0.63-1.48 | 1.14-2.66 (x1.8) |
| Wave sau boss được dễ hơn tối đa | `targets.boss_drop_max` (mới) | 30% (`boss_swing_max`) | 50% |
| Kiếm Khí C / B | `width` | 5.4 / 7.65 | 4.86 / 6.885 (x0.9) |
| Kiếm Khí C / B | `range` | 4 / 5 | 5.3 / 6.5 (quãng bay 6.5 / 7.5 m -> 7.8 / 9 m, x1.2) |

- Wave 12 nằm ở cả hai khoảng máu boss và lấy mức x1.8.
- Damage áp cho cả boss và quân tinh anh, và giữ ở các wave endless. Trụ dùng chung đường damage với thành nên cũng nhận x0.6.
- Số mới dùng cho campaign, endless và nightmare trên map 1. Vực Băng có số riêng; Điểm hắc ám có `boss_hp_scale` riêng bằng số cũ.
- Boss ẩn và boss endless giữ hệ số 1.8133, thấp hơn boss wave 18 (2.6578).

### Số liệu
- Theo `model.py`, độ khó wave có boss lên 127-288 (wave thường 86-154). Wave ngay sau boss dễ hơn 38-45% khi boss ra ở wave 9, 12-15, vượt luật 30% cũ.
- Boss nổi điên sau 30 giây đánh; máu nhiều hơn nên phần lớn trận đánh boss sẽ ở trạng thái nổi điên.
- Chưa đo bằng bot và chưa chơi thử.

## 2026-12-25: giá bình máu và sửa chữa toàn bộ ở cửa hàng trong thành

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Giá bình máu | `GameConfig.potion_price` | 60 | 200 |
| Giá sửa chữa toàn bộ | `GameConfig.full_repair_price` | 800 | 1500 |
| Số lần sửa chữa toàn bộ | `TownSupplies.repair_used` | 1 lần mỗi wave | 1 lần mỗi lượt chơi |
| Gold phát ở bài hướng dẫn sửa thành | `beginner_run.tres` `full_repair_gold` | 800 | 1500 |

### Số liệu
- Chưa đo bằng bot và chưa chơi thử.

## 2026-12-25: số đường quân ra theo wave

### Thay đổi (`ScaleConfig.wave_lanes`, thay `multi_lane_from_wave` và `wave_min_lanes`)
| Wave | Cũ | Mới |
| --- | --- | --- |
| 1-2 | 1 đường chính | 1 đường chính |
| 3-4 | 2-3 đường | 1 đường |
| 5-8 | 2-3 đường | 1-2 đường |
| 9-14 | 2-3 đường | 2 đường |
| 15-18 | 2-3 đường | 1-3 đường |
| Wave boss | 1 đường chính | theo khoảng wave ở trên, luôn có đường chính |

- Wave nhiều đường thì các tốp đầu đi mỗi đường một tốp, sau đó mới ngẫu nhiên.
- Áp cho campaign, endless (wave 1-18) và nightmare trên map 1. Vực Băng chỉ có một đường; Điểm hắc ám theo cụm đường riêng.

### Số liệu
- Chưa đo bằng bot và chưa chơi thử.

## 2026-12-25: bỏ gọi quân ra cạnh boss

- Bỏ cơ chế 10% mỗi lần có quân chết thì con kế tiếp trong hàng chờ hiện cạnh boss (`boss_call_chance`, `boss_call_cooldown`, `boss_call_distance`, `boss_call_hero_gap`). Quân đi cùng boss chỉ còn ra từ lane theo tốp.
- Chưa đo bằng bot và chưa chơi thử.

## 2026-12-25: pha lê của Kẻ Trồng Pha Lê (Vực Băng) tự vỡ sau 30 giây

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Thời gian pha lê đứng | `CaveAnchorData.crystal_seconds` (mới) | tới khi bị phá | 30 giây |

- Pha lê tự vỡ thì khiên của boss tan, trụ được thả và không trả thưởng. Boss cắm lượt mới sau `plant_cooldown` (16 giây), tính từ lúc hết pha lê, như khi bị phá.
- Chưa đo bằng bot và chưa chơi thử.

## 2026-12-25: trụ chỉ gây 30% damage lên boss

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Damage trụ lên boss | `GameConfig.tower_boss_damage_mult` (mới) | 1 | 0.3 |
| Damage trụ lên boss Vực Băng từ wave 9 | `CaveBossData.tower_shy_from_wave`, `tower_taken_mult` | 0.6 | bỏ, dùng chung 0.3 |

- Áp cho mọi boss ở mọi bản đồ và chế độ, kể cả boss ẩn và boss trong phòng Hazard. Quân đi cùng boss, pha lê và kén không đổi.
- Chưa đo bằng bot và chưa chơi thử.

## 2026-12-26: Từ boss thứ hai, boss nào cũng rơi một kiếm, trừ boss cuối

### Lý do
- Góp ý chơi thử: kiếm phải chắc chắn có và đến sớm hơn. Chiến dịch chỉ có một cây, từ boss cuối cùng trước wave thắng. Các chế độ khác chỉ có 50% mỗi boss.
- Kiếm giờ đến nhiều hơn nên ngoài chiến dịch mỗi cây chỉ còn một nửa độ bền.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Boss để lại kiếm, mọi chế độ | `common/game_mode_data.gd`, `first_sword_boss` | chiến dịch: một cây, từ boss cuối cùng trước wave thắng; chế độ khác: 50% mỗi boss trước boss cuối | 2: boss thứ hai bị hạ trong run và mọi boss sau nó chắc chắn để lại một cây chưa có, đến khi đủ năm cây; boss ở wave thắng (`GameConfig.victory_wave`) không để lại kiếm |
| Độ bền tối đa của năm kiếm boss | `balance.xlsx`, sheet `weapons`, `max_durability` | 40 | 20 |
| Độ bền kiếm trong bài học lò rèn | `data/config/beginner_run.tres`, `weapon_durability` | 20 | 10 |

Loại kiếm vẫn bốc đều theo seed của run trong các cây chưa có. Kiếm của chiến dịch vẫn không mòn. Boss ẩn sau boss cuối cũng không để lại kiếm. Boss của chế độ vô tận sau wave thắng vẫn để lại.

### Số liệu
- 1000 seed mỗi chế độ: run nào cũng gặp boss thứ hai trước boss cuối, mỗi loại kiếm ra trong 15% đến 25% số run.
- Chưa chạy bot sau đổi.

## 2026-12-26: Rồng của Lôi Kiếm có sóng xung kích, song đao đánh dồn hơn, vòng quay thập cẩm

### Lý do
- Góp ý chơi thử: rồng sét gây ít sát thương; song đao phải đánh năm nhát mới tới đòn cuối.
- Mỗi run có nhiều hơn hai boss, mà từ boss thứ ba không còn vòng quay.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Sát thương mỗi cột sét của rồng | `balance.xlsx`, sheet `weapons`, `chain_lightning`, `bolt_damage_pct` | 0.8 | 1.2 |
| Giây giữa hai sóng xung kích của rồng | như trên, `shock_every` | không có | 1 |
| Bán kính sóng (m), bằng nửa chiều dài con rồng | như trên, `shock_radius` | không có | 8.6 |
| Sát thương sóng, gấp đôi cột sét | như trên, `shock_damage_pct` | không có | 2.4 |
| Số chuỗi sét lan mỗi sóng mở ra | như trên, `shock_chains` | không có | 3 |
| Số nhát thường trước đòn cuối của song đao | như trên, `swift`, `combo_swings` | 5 | 3 |
| Hệ số sát thương đòn cuối gọi lốc của song đao | như trên, `swift`, `last_blow_mult` | 1 | 1.5 |
| Vòng quay từ boss thứ ba | `data/config/boss_wheel_config.tres`, `mixed_s_chance` | không có | 11 thẻ A và 3 thẻ S, 30% ra S, 70% ra A |
| Vòng quay của boss ở wave thắng và boss ẩn | `systems/reward/boss_wheel_service.gd` | có nếu là boss thứ nhất hoặc thứ hai | không có |
| Kỹ năng quay được | như trên, `_on_wheel_closed`; `systems/reward/reward_service.gd`, `take_won` | làm mới ba thẻ, có thẻ đó với giá thường | vào ngay ô trống, miễn phí; đủ ba kỹ năng thì chọn một để thay hoặc không thay; không làm mới ba thẻ nữa |

Kỹ năng quay được không tính là một lượt mua. Không thay thì thẻ chỉ vào nhóm thẻ của run, lần làm mới nào bốc trúng thì mới mua được. Đang cầm đúng kỹ năng đó ở hạng thấp hơn thì thẻ mới thay luôn vào ô của nó; hạng bằng hoặc cao hơn thì giữ nguyên. Thay được cả kỹ năng đang có hiệu ứng trên sân, hiệu ứng cũ chạy nốt.

Vòng thập cẩm dùng lại đúng các thẻ S của vòng thứ hai, nên thẻ S bị loại ở đó cũng không có ở đây. Trong mỗi hạng, các thẻ ra đều nhau. Sóng và cột sét không đẩy lùi, không làm khựng quái. Lốc của song đao không tự gây sát thương, nên hệ số 1.5 nằm ở đòn gọi lốc.

### Số liệu
- Mỗi sóng gây 240% Tấn công cho mọi quái trong 8.6 m. Một lần gọi rồng 15 giây có 14 sóng, rồi kiếm nghỉ 20 giây.
- 10000 seed: vòng thập cẩm ra thẻ S khoảng 30% số lần.
- Chưa chạy bot sau đổi.

## 2026-12-26: Combo đánh thường giữ lâu gấp đôi, băng kiếm ra đòn cuối sớm hơn

### Lý do
- Góp ý chơi thử: ngừng tay một chút để né hay đổi mục tiêu là chuỗi đánh thường về lại nhát đầu.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Giây giữ chuỗi sau khi một nhát kết thúc | `balance.xlsx`, sheet `character`, `combo_window` | 0.75 | 1.5 |
| Số nhát thường trước đòn cuối của băng kiếm | như trên, sheet `weapons`, `frost`, `combo_swings` | 5 | 4 |

Thời gian giữ chuỗi áp dụng cho mọi kiếm. Né vẫn cho lại đủ thời gian giữ chuỗi như trước.

### Số liệu
- Chưa chạy bot sau đổi.

## 2026-12-26: Skill của quân thường dễ né hơn, wave boss ít quân cùng lúc

### Lý do
- Góp ý chơi thử: cú lướt của Sát thủ và cú húc, chém quạt của Kỵ binh quá rộng; quân dùng skill quá dày; quân đi cùng boss quá đông.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Bề rộng cú lướt của Sát thủ | `data/enemies/skills/assassin.tres`, `dash_width` | 3.2 m | 2.2 m |
| Bề rộng đường húc của Kỵ binh | `data/enemies/skills/rider.tres`, `charge_width` | 3.1 m | 2.6 m |
| Góc chém quạt của Kỵ binh | như trên, `slash_arc_deg` | 170° | 140° |
| Tầm chém quạt của Kỵ binh | như trên, `slash_reach` | 4.8 m | 3.8 m |
| Tỉ lệ dùng skill lên Chỉ huy | `autoload/game_config.gd`, `enemy_skill_chance` (mới) | luôn dùng | 70% |
| Giây chờ trước khi xét lại nếu không dùng | như trên, `enemy_skill_scan_interval` (mới) | | 2 |
| Quân đi cùng boss còn sống cùng lúc | như trên, `boss_escort_max_alive` | 8 | 3 |

Tinh anh vẫn to gấp 1.3 lần. Tỉ lệ 70% áp cho mười loại quân thường khi đánh Chỉ huy; khiên của Hiệp sĩ, cú nhảy vào công trình của Lính cảm tử, quái riêng của Vực Băng và boss không đổi.

### Số liệu
- Chưa chạy bot sau đổi. `model.py` tính độ khó wave boss theo nhịp 8 giây một tốp, chưa tính giới hạn 3 con, nên wave boss thật dễ hơn số của bảng.

## 2026-12-26: Sát thủ, Kỵ binh và Đội trưởng cảm tử đánh Chỉ huy nhẹ hơn

### Lý do
- Ba loại này đánh Chỉ huy quá đau, nhất là Sát thủ: một đòn 12% máu ở wave 18, đánh mỗi 0.8 giây.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Trần damage của Sát thủ | `balance.xlsx`, sheet `target_groups`, `damage_cap_pct` | 0.2 (damage gốc 18) | 0.134 (12) |
| Trần damage của Kỵ binh, Đội trưởng cảm tử | như trên | 0.1 (9) | 0.078 (7, cả cú nổ của Đội trưởng) |
| Damage của Sát thủ vào công trình | sheet `enemies`, `structure_damage_mult` | 0.5 | 0.75 |
| Damage của Kỵ binh, Đội trưởng vào công trình | như trên | 1 | 1.2857 |

Cột công trình tăng đúng phần damage gốc giảm, nên damage vào thành và tháp giữ như cũ (lệch nhiều nhất 1 do làm tròn). Skill của ba loại này tính theo damage gốc nên cũng nhẹ đi.

### Số liệu
- Độ khó theo model giảm nhiều nhất 8% một wave (wave 11: 109 -> 100); `check_targets.py` vẫn đạt mọi mục tiêu.
- Chưa chạy bot sau đổi.

## 2026-12-26: Song đao chém thêm một nhát trước đòn cuối

### Lý do
- Yêu cầu khi chơi thử: thêm một nhát trước đòn cuối gọi lốc.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Số nhát thường trước đòn cuối của song đao | `balance.xlsx`, sheet `weapons`, `swift`, `combo_swings` | 3 | 4 |

Đòn cuối là nhát thứ năm. Sát thương đòn cuối giữ nguyên hệ số 1.5.

### Số liệu
- Chưa chạy bot sau đổi.

## 2026-12-26: Kiếm lửa ra đòn cuối sau bốn nhát

### Lý do
- Yêu cầu khi chơi thử: đòn cuối của kiếm lửa phải chém sáu nhát mới tới.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Số nhát thường trước đòn cuối của kiếm lửa | `balance.xlsx`, sheet `weapons`, `burn`, `combo_swings` | không có (dùng chuỗi chung, 6) | 4 |

Bốn nhát là bốn nhát đầu của chuỗi chung. Sát thương các nhát và vệt lửa giữ nguyên.

### Số liệu
- Chưa chạy bot sau đổi.

## 2026-12-26: Lửa của Xích Tiêu Kiếm đốt bằng nửa cú chém

### Lý do
- Góp ý chơi thử: chém 53 mà lửa đốt chỉ 7. Mỗi nhịp đốt phải bằng một nửa cú chém thường.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Tổng thiêu đốt trên kẻ địch trúng chém (5 nhịp trong 5 s) | `balance.xlsx`, sheet `weapons`, `burn` / `burn_total_pct` | 0.5 (10% Tấn công mỗi nhịp) | 2.5 (50% mỗi nhịp) |
| Tổng sát thương của vệt cháy lên kẻ địch đứng trong vệt cả 5 s (10 nhịp) | `ground_total_pct` | 1.5 (15% mỗi nhịp) | 5 (50% mỗi nhịp) |

Thời gian cháy, nhịp đốt và luật không cộng dồn giữ nguyên. Kẻ địch vừa cháy vừa đứng trong vệt chịu 150% Tấn công mỗi giây.

### Số liệu
- Chưa chạy bot sau đổi.

## 2026-12-26: Đòn cuối của Xích Tiêu Kiếm chém ra ba đường

### Lý do
- Yêu cầu khi chơi thử: đòn cuối chém thêm một đường bên trái và một đường bên phải, cùng một gốc.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Số đường lửa của đòn cuối | `balance.xlsx`, sheet `weapons`, `burn` / `ground_arms` | 1 | 3 |
| Góc giữa hai đường cạnh nhau | `ground_arm_deg` | không có | 30 độ |

Mỗi đường dài, rộng, cháy và gây sát thương như đường cũ. Chỗ ba đường giao nhau ở gốc không cộng dồn: mỗi nhịp một kẻ địch chỉ trúng một lần.

### Số liệu
- Chưa chạy bot sau đổi.

## 2026-12-26: Chiến dịch rơi kiếm từ boss đầu tiên

### Lý do
- Yêu cầu khi chơi thử: ở bản đồ đầu, kiếm phải đến từ boss thứ nhất thay vì boss thứ hai.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Boss đầu tiên để lại kiếm, riêng chiến dịch | `data/config/game_modes/campaign.tres`, `first_sword_boss` | 2 | 1 |

Các chế độ khác vẫn từ boss thứ hai. Boss cuối vẫn không để lại kiếm. Run hướng dẫn có lại bài học đổi kiếm sau boss wave 5.

### Số liệu
- Chưa chạy bot sau đổi.

## 2026-12-26: Đòn cuối của Hàn Sương Trọng Kiếm nhảy tới và để lại sàn băng

### Lý do
- Yêu cầu khi chơi thử: cáo nhảy cao một đoạn ngắn tới trước, né sát thương, cắm kiếm đóng băng rồi để lại sàn băng làm chậm.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Quãng nhảy tới trước | `balance.xlsx`, sheet `weapons`, `frost` / `leap_distance` | không có (đòn cuối lao tới kẻ địch) | 1.8 m, không đổi theo khoảng cách tới kẻ địch |
| Sàn băng nằm lại sau khi lan hết | `floor_duration` | không có | 2 s |
| Từ lúc vung tới lúc kiếm chạm đất, ở tốc đánh gốc | `tools/anim/bake_sword_blows.gd`, `PLANT_FLOOR` | 0.43 s | 0.80 s |
| Bất tử trong đòn | `commander.gd`, `_is_leaping()` | không | từ lúc vung tới lúc kiếm chạm đất |

Sàn băng dùng đúng mức chậm của đòn chém (20% trong 3 giây), làm mới mỗi 0.25 giây, tác dụng lên cả boss. Sàn không gây sát thương và không đóng băng thêm. Combo dài hơn khoảng 0.4 giây.

### Số liệu
- Chưa chạy bot sau đổi.

## 2026-12-26: Damage lên thành tăng chậm lại từ wave 12, boss đánh thành nhẹ hơn

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Nhịp tăng damage vào công trình sau wave 12 | `balance.xlsx`, sheet `targets`, `structure_slow_from` 12, `structure_slow_share` 0.5 (mới) | tăng đủ | tăng một nửa (`structure_dmg_mult` wave 18: 1.6058 -> 1.3726) |
| Đòn của boss lên thành | `autoload/game_config.gd`, `boss_fortress_damage_mult` (mới) | 1 | 0.7 |

- Đường damage vào công trình dùng chung cho thành và tháp, và áp cho campaign, endless, nightmare; endless giữ tỉ lệ của wave 18. Vực Băng và Điểm hắc ám có kịch bản wave riêng nên không đổi phần này.
- Hệ số boss chỉ áp lên thành, ở mọi bản đồ; Chỉ huy và tháp vẫn nhận đủ. Đại pháo của Necromancer lấy phần trăm máu thành (`big_laser_fortress_share`) nên không đổi.

### Số liệu
- Độ khó theo model giảm nhiều nhất 2 điểm một wave (wave 18: 163 -> 161); `check_targets.py` vẫn đạt mọi mục tiêu. `boss_siege` (3% máu thành mỗi boss) là số đo cũ, chưa giảm theo.
- Chưa chạy bot sau đổi.

## 2026-12-26: Năm kiếm của boss chém mạnh hơn kiếm thường

### Nguyên tắc
- Mỗi nhát ít nhất 1.5 lần kiếm thường, đòn cuối ít nhất 2.5 lần đòn cuối của kiếm thường.
- Nhịp chém càng ngắn thì mỗi nhát càng nhẹ.
- Lôi Kiếm và Xích Tiêu Kiếm có cùng sát thương mỗi giây; Hàn Sương Trọng Kiếm, Ma Kiếm và Song Đao Phong Ba bằng 0.8 lần.
- Chỉ tính nhát chém lên một kẻ địch, không tính hiệu ứng của kiếm. Số của hiệu ứng giữ nguyên, trừ thời gian đốt của Xích Tiêu Kiếm.

### Thay đổi
`balance.xlsx`, sheet `weapons`, `swing_mult` (mới) và `last_blow_mult`, so với nhát thường 100% và đòn cuối 150% của kiếm thường.

| Kiếm | `swing_mult` | `last_blow_mult` | Nhát thường | Đòn cuối | % Tấn công mỗi giây |
| --- | --- | --- | --- | --- | --- |
| Kiếm thường | 1 | 1 | 100% | 150% | 210 |
| Song Đao Phong Ba | 1.5 | 1.5 -> 2.5 | 150% | 375% | 400 |
| Ma Kiếm | 1.64 | 3 | 164% | 450% | 400 |
| Hàn Sương Trọng Kiếm | 2.3 | 4.3 | 230% | 645% | 398 |
| Lôi Kiếm | 2.05 | 3.7 | 205% | 555% | 499 |
| Xích Tiêu Kiếm | 2.05 | 3.7 | 205% | 555% | 499 |

Riêng Xích Tiêu Kiếm: thời gian đốt của mỗi nhát trúng (`burn_duration`) 5 -> 3 giây, tổng giữ 250%, nên mỗi giây đốt 83% thay vì 50%. Vệt lửa của đòn cuối không đổi.

Nhịp đo trong game khi giữ nút chém: nhát thường 0.41 giây (Song Đao 0.33, Hàn Sương 0.58), đòn cuối 1.12 giây (Song Đao 1.13, Hàn Sương 1.62). Đổi nhịp chém hay số nhát thì phải tính lại hai hệ số này.

### Số liệu
- Máu quân và boss vẫn tính theo kiếm thường, nên cầm kiếm của boss hạ địch nhanh gần gấp đôi trở lên.
- Chưa chạy bot sau đổi.

## 2026-12-26: Chiến dịch luôn có boss ở wave 6-10, boss wave 18 cũng để lại kiếm

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Các wave chắc chắn có boss | `data/config/game_modes/campaign.tres`, `sure_boss_from`, `sure_boss_to` (mới) | không có | 6 và 10 |
| Kiếm của boss wave cuối | như trên, `last_boss_sword` (mới) | không | có |

Lượt rút không có boss nào ở wave 6-10 thì rút lại chỗ đặt boss; số boss của run và boss nào ra vẫn như đã rút. Boss ẩn sau wave 18 không để lại kiếm.

## 2026-12-26: Necromancer gọi quái thường xuyên hơn

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Hồi chiêu gọi quái | `data/bosses/necromancer_boss.tres`, `summon_cooldown` | 60 giây | 30 giây |

Mỗi lần gọi vẫn tối đa 4 con và không quá 8 con sống cùng lúc.

## 2026-12-26: Hồ Hỏa ra ngay khi bấm

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Thời gian thi triển | `data/skills/fox_fire.tres`, `instant` | Chỉ huy đứng yên 0.5 giây | bấm là ra, vẫn chạy và chém được |
| Quả cầu đầu bay đi | `systems/skill/fox_fire_skill.gd` | sau 0.5 giây | ngay lập tức |

Bốn quả vẫn bay cách nhau 0.3 giây, sát thương và hồi chiêu không đổi.

## 2026-12-26: Chiến dịch chỉ còn hai kiếm mỗi run

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Boss để lại kiếm | `data/config/game_modes/campaign.tres`, `sure_boss_sword` (mới) thay cho `first_sword_boss` 1 | mọi boss từ con đầu tiên | boss xa nhất trong wave 6-10 |

Boss wave 18 vẫn để lại một kiếm nữa. Các chế độ khác giữ luật cũ, từ boss thứ hai trở đi. Run hướng dẫn không còn kiếm ở wave 5, bài học đổi kiếm chờ tới lần rút kiếm đầu tiên.

## 2026-12-26: máu boss wave 12-18 thêm x1.6

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Máu boss wave 12-18 | `target_boss.hp_tune`, `GameConfig.boss_hp_scale` | 1.14-2.66 | 1.83-4.25 (x1.6) |
| Wave sau boss được dễ hơn tối đa | `targets.boss_drop_max` | 50% | 65% |

- Dùng cho campaign, endless và nightmare trên map 1. Vực Băng, Điểm hắc ám, boss ẩn và boss endless sau wave 18 giữ số cũ.
- Theo `model.py`, người chơi trung bình cầm kiếm thường hạ boss wave 12-15 trong 106-167 giây (cũ 66-105) và boss wave 18 trong 246 giây (cũ 154). Số này chưa tính kỹ năng và kiếm của boss.
- Chưa đo bằng bot và chưa chơi thử.

## 2026-12-26: gold nửa sau map ít lại, vòng quay có thẻ B/A/S theo wave

### Lý do
- Từ wave 8 gold tăng nhanh hơn giá thẻ: gold một wave mua được 3 thẻ ở wave 1 nhưng 8 thẻ ở wave 18. Bot chỉ mua khoảng 2 thẻ mỗi wave, phần còn lại đổ vào đổi thẻ, tới 11 lần ở một wave.
- Vòng quay của boss thứ hai ra thẻ S 37.5% (mọi thẻ đều nhau), còn từ boss thứ ba chỉ 30%. Vòng quay cũng hay ra thẻ đã có trong bộ bài hoặc đã trúng ở boss trước.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Gold wave 8-18 | `target_levels.gold`, `wave_rewards.tres` | 990 980 1160 1390 1360 1580 1870 1800 2060 2390 2270 | 910 900 1030 1170 1140 1270 1390 1320 1640 1760 1680 |
| Trần gold cả map | `targets.gold_total_max` | 21600 | 18000 (tổng 17940, cũ 21580) |
| Thẻ thưởng từ cấp 40, C / B / A / S | `reward_config.tres`, `rarity_weights` | 30 / 45 / 20 / 5 | 25 / 45 / 20 / 10 |
| Từ cấp 45 | như trên | 25 / 43 / 25 / 7 | 17 / 43 / 25 / 15 |
| Từ cấp 50 | như trên | 18 / 40 / 30 / 12 | 10 / 40 / 30 / 20 |
| Từ cấp 55 | như trên | 12 / 38 / 35 / 15 | 2 / 38 / 35 / 25 |
| Từ cấp 60 | như trên | 5 / 25 / 40 / 30 | 0 / 20 / 40 / 40 |
| Thẻ trên vòng quay | `boss_wheel_config.tres`, `min_tier` (thay `cards_by_boss`) | danh sách A và S viết tay | mọi thẻ B, A, S không có trong bộ bài của run |
| Tỉ lệ hạng của vòng quay | như trên, `tier_chances` (thay `mixed_s_chance`) | theo thứ tự boss | theo wave của boss, bảng dưới |
| Thẻ chạy qua khi quay | như trên, `tier_shown` (mới) | mọi thẻ đều nhau | theo wave của boss, bảng dưới |
| Trúng thẻ tài khoản chưa có | như trên, `unowned_chance` (mới) | không xét | 70%, thẻ đã có 30% |
| Vòng quay của boss wave 18 | `boss_wheel_service.gd` | không có | có, trước bảng chiến thắng và boss ẩn; boss ẩn không có |
| Mảnh thẻ của vòng quay | như trên, `shards` (bỏ) | 1 | không có |

| Wave của boss | Trúng B / A / S | Thẻ chạy qua B / A / S |
| --- | --- | --- |
| 3-5 | 100 / 0 / 0 | 84 / 15 / 1 |
| 6-10 | 30 / 70 / 0 | 40 / 50 / 10 |
| 11-14 | 0 / 60 / 40 | 10 / 50 / 40 |
| 15 trở đi | 0 / 1 / 99 | 5 / 25 / 70 |

- Hạng được bốc trước, rồi mới tới thẻ chưa có hay đã có. Hạng chỉ còn một loại thì lấy loại đó.
- Thẻ trúng vào bộ bài của run nên không ra lại ở boss sau. Hạng nào đã nằm hết trong bộ bài thì tỉ lệ của nó chia cho các hạng còn lại có tỉ lệ trên 0.
- Thẻ chưa có vẫn được mở khóa cho tài khoản.
- Gold wave 1-7, giá thẻ, giá đổi thẻ, giá đồ trong thành không đổi. Trong mỗi hạng các thẻ vẫn ra đều nhau.
- Sức mua mỗi wave giờ quanh 5-6 thẻ từ wave 5 tới wave 18.
- Bảng gold dùng chung cho các chế độ khác ở wave 1-18, nên chúng cũng nhận ít hơn. Endless sau wave 18 dùng công thức riêng, không đổi.
- Bot giờ tự nhận kỹ năng của vòng quay (trước đây đứng lại ở vòng quay đầu tiên).

### Số liệu
Bot chiến dịch, cùng 6 seed trước và sau, đều đã có máu boss x1.6. Lượt "sau" chạy với đường gold tổng 17890, lệch đường cuối tối đa 5% mỗi wave, và với vòng quay theo thứ tự boss (0 / 20 / 30 / 40% ra S), chưa có luật ở trên và tỉ lệ thẻ thưởng mới từ cấp 40.

| | Trước | Sau |
| --- | --- | --- |
| Thắng | 5/6 | 6/6 |
| Gold cả map | 19.8k | 16.9k |
| Thẻ mua | 33 | 30 |
| Lần đổi thẻ | 65 | 49 |

- 6 run mỗi bên quá ít để kết luận về tỉ lệ thắng. Chưa chơi thử.

## 2026-12-27: thẻ kỹ năng đắt gấp đôi

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Giá thẻ kỹ năng chủ động và bị động, C / B / A / S | `data/config/reward_config.tres`, `skill_card_prices` (mới) | 100 / 250 / 500 / 1000 | 200 / 500 / 1000 / 2000 |

- Thẻ chỉ số và thẻ tower giữ giá cũ ở `card_prices`: 100 / 250 / 500 / 1000. Giá đổi thẻ không đổi.
- Bài học mua thẻ của run hướng dẫn vẫn ra khi có 100 gold (`beginner_run.tres`, `cards_at_gold`, mới); các bộ thẻ trong bài miễn phí.
- Theo `model.py`, gold một wave mua được 1.5 thẻ kỹ năng ở wave 1 và 2.4-3 thẻ từ wave 5 tới wave 18 (giá cũ: 3 và 4.7-6).
- Chưa đo bằng bot và chưa chơi thử.

## 2026-12-27: thẻ trúng vòng quay không vào pool của run

- Thẻ trúng ở vòng quay sau boss không vào pool thẻ của run đang chơi (cũ: có). Bỏ kỹ năng đó rồi thì nó không ra lại ở thẻ thưởng trong run.
- Thẻ đó vẫn không ra lại ở vòng quay sau của cùng run. Tài khoản vẫn mở khóa thẻ và thêm vào bộ thẻ khi còn chỗ, dùng từ run sau.

## 2026-12-27: Chỉnh skill theo góp ý khi chơi

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Tinh Vũ bị lướt cắt | `entities/commander/commander.gd`, `DODGE_TAKES_EFFECT` | lướt làm ngừng gọi sao | sao vẫn rơi đủ |
| Đóng băng của đòn cuối Hàn Sương Trọng Kiếm | `entities/commander/frost_nova.gd` | chờ hồi choáng chung | không chờ hồi nào, đòn cuối nào cũng đóng băng; bị chém không tan băng sớm |
| Hồ Linh Săn Mồi, số hồ linh | `data/skills/kill_streak.tres`, `foxes` (mới) | 1 | 3 |
| Hồ Linh Săn Mồi, nhịp vồ | như trên, `hunt_time` | 5 giây | 0.5 giây một con |
| Hồ Linh Săn Mồi, hồi của từng con | như trên, `fox_rest` (mới) | không có | 1.5 giây |
| Phản Nhịp, miễn đòn sau khi đỡ | `data/skills/perfect_rhythm.tres`, `parry_iframe` (mới) | không có | 0.2 giây |
| Hồ Linh Săn Mồi, sát thương mỗi cú vồ | như trên, `bite_damage` | 220% | 150% |
| Hồ Linh Săn Mồi, choáng | như trên, `stun` | 1.5 giây | bỏ |
| Phá Giáp Trảm, chiều rộng | `data/skills/fourth_edge.tres`, `width` | 5 m | 6 m |
| Phá Giáp Trảm, đẩy lùi | như trên, `knockback` (mới) | không có | 0.5 m |
| Nguyên Tố Cộng Hưởng, nổ lan | `data/skills/elemental_resonance.tres`, `echo_gap` (mới) | không có | mỗi quân dính nổ lại nổ tại chỗ, 3 giây một lần; mỗi nhát chỉ gây sát thương một lần lên mỗi quân |

Sát thương mỗi vụ nổ (90%) không đổi. Với một mục tiêu, ba hồ linh gây tối đa khoảng 300% sát thương kiếm mỗi giây (trước là 44%).

## 2026-12-27: máu boss Điểm hắc ám bằng 1.4 lần boss map 1

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Máu boss theo wave | `data/config/game_modes/dark_point.tres`, `boss_hp_scale` | 0.44-1.48 | 0.76-7.33 |
| Máu Demon Lord ở WAVE ???, mỗi thanh | như trên, hệ số cuối | 5890 | 12368 |

- Mốc là Bulwark (1600 máu gốc) cùng wave, nhân 1.4. Boss 1300 máu gốc đúng 1.4 lần; boss 1200 và 1400 thấp và cao hơn 8%. Demon Lord lấy mốc Necromancer, cả hai đều hồi đầy một lần.
- Đây là bản chép: khi `GameConfig.boss_hp_scale` đổi thì phải tính lại, hệ số = `GameConfig.boss_hp_scale` x 1.4 x 1600 / 1300, chia thêm 0.9 ở wave 1-8 và nhân 1.2 ở wave 3-8, 1.21 từ wave 9 (xem các mục dưới).
- Trước khi đổi, bot (6 run, thành và chỉ huy được giữ sống) hạ boss trong 24-29 giây ở mọi wave.

## 2026-12-27: quái Điểm hắc ám nhẹ tay hơn

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Damage lên thành của Thiên thạch quỷ, Kẻ hút năng lượng, Lò lửa sống, Quỷ bẻ vũ khí | `data/enemies/*.tres`, `fortress_damage_mult` (mới) | 1 | 0.6 |
| Damage lên chỉ huy của Thiên thạch quỷ | `base_damage` | 14 | 10 (x0.7) |
| Damage lên chỉ huy của Quỷ bẻ vũ khí | `base_damage` | 11 | 10 (x0.9) |
| Damage lên trụ và thành của Quỷ bắn tỉa đỉnh cột | `structure_damage_mult` | 1 | 0.7 |
| Máu mọi quân wave 1-8 | `tools/dark_point/gen_waves.py`, `EARLY_HP` (mới) | 1 | 0.9 |
| Máu gốc Lò lửa sống | `base_hp` | 260 | 195 (x0.75) |
| Máu gốc Quỷ xác khổng lồ | `base_hp` | 340 | 306 (x0.9) |

- Thiên thạch quỷ và Quỷ bẻ vũ khí có `structure_damage_mult` 1.4 và 1.1 để damage lên trụ giữ như cũ sau khi hạ `base_damage`.
- Máu boss không đổi: `boss_hp_scale` wave 1-8 chia 0.9 để bù.
- Lý do: bot (24 run, HP boss cũ và mới) mất thành chủ yếu vì quân thường; Thiên thạch quỷ chiếm 29-38% damage vào thành.

## 2026-12-27: hồn đăng mạnh hơn, trụ sống lại bằng linh hồn, trụ bắn vào bóng tối (Điểm hắc ám)

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Giây cháy mỗi linh hồn / đèn đầy | `common/darkness_data.gd`, `spot_burn`, `lamp_most` | 4 / 32 (8 linh hồn) | 3.75 / 60 (16 linh hồn, cháy cả cặp đèn) |
| Tầm sáng khi đầy, mỗi đèn | như trên, `lamp_light` | 24 m | 20 m |
| Linh hồn mang tối đa | như trên, `carry_most` | 15 | 16 |
| Số đèn | `levels/dark_point/build_dark_point.gd` | 3 đèn ở khoảng trống giữa hai đường | 4 cặp, mỗi đường một cặp ở giữa đường, hai bên |
| Lửa tối thiểu để bùng, lửa Kẻ hút năng lượng uống | như trên, `burst_least`, `leech_drink` | 12 / 6 | 22.5 / 11.25 (vẫn cùng phần của đèn đầy) |
| Ánh đèn đang cháy làm chậm quái, trừ boss | như trên, `lamp_slow` (mới) | không có | 15% |
| Bùng sáng, choáng | như trên, `burst_stun` | 2 giây | 4 giây (vượt trần 3 giây của choáng thường) |
| Bùng sáng, damage theo máu tối đa, trừ boss | như trên, `burst_burn_share` (mới, thay `burst_share` và `burst_burn_part`) | 21% ngay + 14% cháy | 30% cháy trong 3 giây |
| Bùng sáng phá khiên | `systems/darkness/soul_lamp.gd` | không | có, trừ boss |
| Trụ đổ sống lại, giữ cấp, đầy máu | `revive_souls` (mới) | không có | 32 linh hồn |
| Tầm bắn của trụ | `entities/tower/tower.gd` | tối đa 11 m, chỉ trong ánh sáng của nó | Cung 14 / 16 / 20 m, Pháo 12 / 14 / 16 m theo cấp (`common/darkness_data.gd`, `tower_ranges`), bắn cả vào bóng tối; các map khác không đổi |
| Số đường wave 1-6 | `data/config/game_modes/dark_point.tres`, `single_lane_last_wave` (mới) | 1-2 | 1 |

- Một cặp đèn dùng chung lửa: nạp một đèn thì cả hai cháy, tốn như một; bùng sáng cả hai cùng lúc, mỗi quái chỉ dính một lần.
- Damage của bùng sáng giảm theo lửa còn lại trong đèn, như trước. Boss vẫn mất 3%.
- Chưa đo bằng bot và chưa chơi thử.

## 2026-12-27: máu boss Điểm hắc ám wave 3-8 thêm x1.2, từ wave 9 thêm x1.21

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Máu boss wave 3-8 | `data/config/game_modes/dark_point.tres`, `boss_hp_scale` | 1.4 lần boss map 1 | 1.68 lần (x1.2) |
| Máu boss từ wave 9, cả WAVE ??? | như trên | 1.4 lần boss map 1 | 1.69 lần (x1.21) |

- Lý do: chơi thử thấy boss nửa đầu map còn hơi yếu. Từ wave 9 tăng hai lần x1.1, nên boss wave 9 trâu hơn boss wave 8 khoảng 10%.
- Chưa đo bằng bot.

## 2026-12-27: Chúa quỷ gọi quái, boss chỉ còn 1-2 chiêu rung camera

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Chúa quỷ gọi quái | `DemonLordData`, `call_every`, `call_count`, `call_most` (mới) | không có | 3 quái mỗi 30 giây, tối đa 9 con còn sống |
| Chiêu rung camera của mỗi boss | `data/bosses/demon/*_feel.tres`, `shaking` (mới); mã của boss map 1 và 2 | gần như mọi chiêu | 1-2 chiêu, cùng lúc đổi giai đoạn, nổi điên và chết |

- Quái Chúa quỷ gọi không cho vàng hay XP, và phải dọn hết mới thắng.
- Chưa đo bằng bot và chưa chơi thử.

## 2026-12-27: máu boss Điểm hắc ám từ wave 9 tăng đều

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Máu boss wave 9-18 (boss 1300 máu gốc) | `data/config/game_modes/dark_point.tres`, `boss_hp_scale` | 3937 -> 26740, wave 13 và 15 thấp hơn wave trước | 4300 / 5300 / 6500 / 8000 / 9050 / 10250 / 11600 / 13100 / 14800 / 16700 |
| Máu Demon Lord ở WAVE ???, mỗi thanh | như trên, hệ số cuối | 14965 | 12000 |

- Mốc: wave 12 là 8000, không boss nào quá 18000 ở wave 18 (boss 1400 máu gốc: 17985). Từ đây đường máu không còn chép theo map 1 ở wave 9 trở đi.
- Wave 3-8 giữ nguyên.

## 2026-12-29: đòn của Chúa quỷ vào chỉ huy gây dư chấn lên kết giới

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Đòn chạm kết giới khi chỉ huy ở ngoài | `DemonLordData`, `aftershock_share` (mới) | giai đoạn 1 trừ damage thường, giai đoạn 2 và 3 không trừ | 2% máu tối đa, một lần mỗi chiêu |
| Tận thế đen, Mắt vực thẳm | như trên, `aftershock_shares` (mới) | 0 | 5%, 0% |
| Máu kết giới mà dư chấn không lấy được | như trên, `aftershock_floor` (mới) | không có | 10% |

- Khi chỉ huy ở trong kết giới hoặc đã gục, đòn của Chúa quỷ vào kết giới vẫn như cũ.
- Chưa đo bằng bot và chưa chơi thử.

## 2026-12-28: màn 2 và 3 khó hơn màn 1, danh vọng tăng theo độ khó

### Lý do
- Màn 2 và 3 dễ hơn màn 1 ở damage lên chỉ huy (khoảng 0.83 và 0.74 lần), boss màn 2 ít máu hơn hẳn ở nửa sau, và cả hai nhiều gold hơn (+14%, +12%).
- Danh vọng cả màn: 104 / 224 / 136. Màn 1 cần khoảng 170-200, màn khó hơn cho nhiều hơn.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| `prestige_mult` màn 1 / 2 / 3 | `campaign.tres`, `cave.tres`, `inferno.tres` | 0.4 / 1 / 1 | 0.7 / 1.05 / 2.1 |
| `prestige_mult` màn 4 | `dark_point.tres` | 1 | 1.65 (khoảng 200 thành 335 Danh vọng, trên màn 3) |
| `gold_mult` màn 2 / 3 | `cave.tres`, `inferno.tres` | 0.9 / 1.1 | 0.75 / 0.9 |
| `damage_to_commander_mult` màn 2 / 3 | | 1 / 1 | 1.25 / 1.3 |
| `damage_to_fortress_mult` màn 2 / 3 | | 1 / 1 | 1.1 / 1.15 |
| `boss_hp_scale` màn 2, wave 6-18 | `cave.tres` | 0.55-1.45 | 0.92 lần của campaign (0.72-3.91) |
| `base_damage` 13 quân Hỏa Ngục | `data/enemies/` | 4-15 | khoảng x1.2 (5-18) |

### Số liệu (tính từ dữ liệu wave, chưa chạy bot, chưa chơi thử)
| So với màn 1 | Màn 2 | Màn 3 |
| --- | --- | --- |
| Damage quân lên chỉ huy | 1.03 | 1.15 |
| Damage quân lên thành | 1.14 | 1.19 |
| Máu boss | 1.06 | 1.20 |
| Gold | 0.95 | 0.91 |
| Danh vọng khi thắng (4 boss) | khoảng 235 | khoảng 285 |

- Màn 1 khoảng 180-190 Danh vọng. Damage đòn của boss màn 2 và 3 cũng tăng theo hệ số chỉ huy, khoảng 1.4-1.5 lần màn 1 ở wave cuối: cần chơi thử.

## 2026-12-28: quân arena chờ một nhịp ngẫu nhiên rồi mới tung chiêu

### Lý do
- Góp ý chơi thử: Sát thủ tinh anh lướt ngay khi người chơi vào tầm, không kịp phản ứng và lần nào cũng như nhau.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Nhịp chờ trước khi xét dùng chiêu lên Chỉ huy | `autoload/game_config.gd`, `enemy_skill_hesitation` (mới) | không có | ngẫu nhiên 0.3-1.0 giây |

- Giữ nguyên `enemy_skill_chance` 70%. Áp cho quân arena có chiêu (map 1, endless, nightmare); quái map 2, 3 không đổi.
- Chưa chơi thử.

## 2026-12-28: nghỉ giữa wave 6 giây, màn 4 có Hazard Trial

### Lý do
- Giữa hai wave thường chỉ có 3 giây, không kịp thở.
- Phòng Hazard tím hợp với màn 4; màn 1 có diện mạo phòng riêng.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Chờ trước wave gọi sớm | `autoload/game_config.gd`, `cycle_early_warning` | 3 giây | 6 giây |
| Hazard Trial ở màn 4 | `data/config/game_modes/dark_point.tres`, `has_hazard_trial` | tắt | bật |

- Chờ trước boss giữ 5 giây (`cycle_boss_warning`).
- Màn 4 thêm một phần thử thách nữa nên có thể khó hơn mức đã cân. Chưa chơi thử.

## 2026-12-29: chỉnh sau lượt chơi thử map 2 và 3

### Lý do
- Boss map 2 quá trâu; boss hang còn có giáp ẩn.
- Quái nhỏ Inferno đánh giống nhau và đi bộ là né được; golem và boss chưa nguy hiểm.
- Giữa game Inferno chưa kịch tính; trận rồng hơi đông; máy bắn đá còn dư dả lúc đầu.
- Cổng thành khoá 5 giây không báo gì nên trông như lỗi.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Hệ số máu boss map 2 từ wave 6 | `data/config/game_modes/cave.tres`, `boss_hp_scale` | 0.733 … 3.912 | 0.69 … 1.667 |
| Khoá cổng sau khi ra | `autoload/game_config.gd`, `town_gate_cooldown` | 5 giây | 1 giây |
| Slime lửa bắt đầu hợp | `levels/inferno/enemies/slime.gd`, `SHY` | 9 giây | 7,5 giây |
| Đạn máy bắn đá tới wave 12 | `levels/inferno/siege_catapult.gd` | 3 | 2 (wave 13 trở đi vẫn 3) |
| Slime đánh thường | `data/enemies/fire_slime.tres` | hình quạt, tầm 1,4 | vòng tròn tầm 1,4, để lại vũng cháy nhỏ |
| Nhện đánh thường | `data/enemies/cinder_spider.tres` | sát thương 6 | 7, phóng 1,6 m theo cung 50° |
| Bọ đánh thường | `data/enemies/cinder_beetle.tres` | sát thương 8 | 10, bước 0,8 m, quét 180°, hất lùi 5 |
| Nấm đánh thường | `data/enemies/spore_fiend.tres` | hình quạt, tầm 1,5 | vòng tròn tầm 1,5, để lại đám bào tử làm chậm |
| Đòn golem | `levels/inferno/enemies/*golem.gd` | đi bộ né được | khoá muộn, đón đầu, rộng hơn: phải dash |
| Nhịp 5 boss mặt đất | `levels/inferno/bosses/boss_moves.gd`, `PACE` | 1,0 | 1,2, xoay đón đầu 0,3 giây |
| Nghỉ giữa hai chiêu boss | `levels/inferno/bosses/inferno_boss.gd`, `GAP_SHARE` | 1,0 | 0,7 |
| Máu quái wave 8–13 | `tools/inferno/gen_waves.py` | | tăng 15–33% (cùng số con) |
| Quái phụ trận rồng | `dragon_fight_moves.gd` | tối đa 5, mỗi 7 giây | tối đa 4, mỗi 9 giây |

- Chưa chơi thử bằng tay. Các số né đòn tính theo tốc độ đi 6 m/s, dash 4 m.

## 2026-12-29: số rương rơi theo từng map và mảnh của thẻ trùng

### Lý do
- Mỗi map có rương riêng nhưng boss nào cũng rơi 1 rương. Map 1 và 4 có boss ẩn nên một ván thắng được nhiều rương hơn map 2 và 3, dù map 2 và 3 khó hơn map 1 và rương của chúng có nhiều thẻ mới hơn.
- Nâng cấp thẻ quá lâu: hơn 200 ván thắng một map mới đưa hết thẻ C/B của rương lên cấp 4 và A/S lên cấp 2.

### Số đo (mô phỏng mở rương từ tài khoản mới, trung bình, ván thắng có 3 boss giữa đường, mỗi map tính riêng)
| Map | Rương mỗi ván thắng, cũ | Mới | Rương cần để đủ thẻ | Số ván để đủ thẻ, cũ | Mới | Số ván để C/B cấp 4 và A/S cấp 2, cũ | Mới | Như trên, A/S cấp 3, cũ | Mới |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 5 | 16 | 62 | 12,4 | 3,9 | 206 | 22 | 237 | 27 |
| 2 | 4 | 18 | 88 | 22,4 | 4,9 | 260 | 20 | 297 | 24 |
| 3 | 4 | 20 | 87 | 21,5 | 4,3 | 260 | 18 | 297 | 22 |
| 4 | 5 | 24 | 63 | 13,0 | 2,6 | 207 | 15 | 233 | 18 |

### Thay đổi
| Chế độ | File (`data/config/game_modes/`) | Boss trước wave 18 | Boss wave 18 | Boss ẩn |
| --- | --- | --- | --- | --- |
| Map 1 | `campaign.tres` | 1 thành 2 | 1 thành 4 | 1 thành 6 |
| Map 2 | `cave.tres` | 1 thành 4 | 1 thành 6 | không có |
| Map 3 | `inferno.tres` | 1 thành 4 | 1 thành 8 | không có |
| Map 4 | `dark_point.tres` | 1 thành 4 | 1 thành 6 | 1 thành 6 |
| Ác mộng | `nightmare.tres` | 1 thành 2 | 1 thành 2 | 1 thành 2 |
| Vô tận | `endless.tres` | 1 thành 2 | 3 thành 6, sau đó thêm 1 mỗi 10 wave thành mỗi 5 wave | như boss wave 18 |

- Khóa: `boss_chests_base`, `boss_chests_from_wave`, `boss_chests_first`, `boss_chests_step_waves`, `hidden_boss_chests` (mới: số rương của boss ẩn, để trống thì bằng boss wave 18).
- Mảnh mỗi thẻ trùng: `shards_per_duplicate` trong 4 file ở `data/config/chests/`, 1 thành 4. Tỉ lệ thẻ giữ nguyên.
- `tests/cheat_profile.gd` cập nhật theo: 16 rương map 1 và 18 rương map 2.
- Chưa chơi thử.

## 2026-12-29: Cửu Vĩ, giữa game map 2 và chiêu gọi của hai boss hang

### Lý do
- Cửu Vĩ gây sát thương một mục tiêu khoảng 2,3 lần các chiêu S tự đánh khác.
- Map 2 còn dễ ở giữa game, tới khoảng 2/3 map mới bắt đầu ép.
- Kén của Chủ Tế và tinh thể của Tinh Thạch quay lại quá nhanh, trong khi hai boss vốn nhiều máu.

### Số đo (`tests/dps_bench.tscn`, chỉ huy cấp 20, phần sát thương ngoài đòn kiếm)
| Chiêu S | 1 mục tiêu | 5 quân chụm lại |
| --- | --- | --- |
| Cửu Vĩ (trước khi sửa) | 44,6 | 135 |
| Nhật Thực / Thiên Liệt / Đèn Hồn / Tinh Đồ | 19 / 26 / 15 / 18 | 107 / 136 / 79 / 90 |

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Cửu Vĩ, sát thương mỗi quả cầu | `balance.xlsx` (`skills`), `TARGET_SHARE` 2,0 thành 1,3 | 52 | 34 |
| Quân map 2, wave 6, 7, 9-12 | `tools/cave/gen_waves.py` | | đổi bớt thợ mỏ lấy quân nặng |
| Máu quái thường map 2, wave 6-12 | `cave.tres`, `unit_hp_by_wave` (mới) | 1,0 | 1,1 (boss và gold không đổi) |
| Hồi chiêu gọi kén (tính từ lúc hết kén) | `cave_priest_boss_data.gd`, `call_cooldown` | 18 giây | 26 giây |
| Hồi chiêu cắm tinh thể (tính từ lúc hết tinh thể) | `cave_crystal_boss_data.gd`, `plant_cooldown` | 16 giây | 24 giây |
| Đòn thường slime, nhện, bọ, nấm (map 3) | `levels/inferno/enemies/` | cộng cả tầm đón đầu, tới khoảng 6 m | bỏ đón đầu; slime và nấm vòng tròn khoảng 2,3 m, nhện 3,6 m, bọ 2,8 m |

- `gen_waves.py` của map 2 giờ giữ hệ số máu và sát thương riêng của nó; trước đây chạy lại sẽ chép hệ số campaign đã làm mềm.
- Danh vọng thắng map 2 (4 boss) lên khoảng 251; `tests/cheat_profile.gd` cập nhật theo.
- Chưa chơi thử.

## 2026-12-29: màn 1 nhẹ đòn hơn

### Lý do
- Màn đầu của campaign còn nặng tay với người mới: quân và boss đánh đau, boss Cuồng nộ sớm.

### Thay đổi
Tất cả nằm trong `data/config/game_modes/campaign.tres`, chỉ có tác dụng ở màn 1. Các màn khác, Vô tận và Ác mộng giữ nguyên.

| Tham số | Khóa | Cũ | Mới |
| --- | --- | --- | --- |
| Thẻ nguyền rủa (Linh hoạt, Bền bỉ) | `curse_flat_chance` | theo `GameConfig` | 0 (không ra thẻ) |
| Damage quân thường lên thành | `unit_damage_to_fortress_mult` (mới) | 1 | 0.6 |
| Damage lên chỉ huy của Assassin, Archer, Sniper, Rider, Knight, Brute, Captain, Undead | `softer_units`, `softer_units_mult` (mới) | 1 | 0.6 |
| Damage boss lên chỉ huy khi chưa Cuồng nộ, trừ Necromancer | `calm_boss_damage_mult`, `calm_boss_exempt` (mới) | 1 | 0.7 |
| Thời gian tới lúc boss Cuồng nộ | `enrage_time` (mới) | 30 giây | 45 giây |

- Damage lên trụ, damage boss lên thành và đòn của boss sau Cuồng nộ giữ nguyên.
- Chưa chơi thử.

## 2026-12-30: xếp lại quân 18 wave của màn 1

### Lý do
- Đầu màn ít quái, giữa màn wave nào cũng năm loại lẫn vào nhau. Xếp tay lại để mỗi wave có vài loại chính.

### Thay đổi
Số quân thật ra trận (sau `enemy_count_mult` 1.4), wave không có boss:

| Wave | Cũ | Mới |
| --- | --- | --- |
| 1 | 13 Lính bộ | 20 Lính bộ |
| 2 | 11 Lính bộ, 3 Cung thủ | 25 Lính bộ, 10 Cung thủ |
| 3 | 13 Lính bộ, 6 Cung thủ, 3 Lính cảm tử | 15 Lính bộ, 10 Cung thủ, 4 Lính cảm tử |
| 4 | 13 Lính bộ, 6 Cung thủ, 3 Lính cảm tử, 3 Xác sống | 15 Cung thủ, 10 Xác sống, 10 Lính cảm tử |
| 5 | 14 Lính bộ, 7 Cung thủ, 3 Lính cảm tử, 3 Xác sống | 20 Xác sống, 15 Cung thủ |
| 6 | 11 Cung thủ, 10 Lính bộ, 6 Lính cảm tử, 3 Xác sống | 11 Lính cảm tử, 8 Xác sống, 6 Cung thủ, 4 Lính bộ |
| 7 | 10 Cung thủ, 7 Lính bộ, 6 Sát thủ, 4 Lính cảm tử, 3 Xác sống | 10 Xác sống, 10 Cung thủ, 6 Sát thủ, 4 Lính cảm tử |
| 8 | 10 Cung thủ, 7 Sát thủ, 6 Lính cảm tử, 4 Xác sống, 3 Lính bộ | 10 Cung thủ, 7 Sát thủ, 7 Xác sống, 6 Lính cảm tử |
| 9 | 7 Cung thủ, 7 Sát thủ, 7 Lính cảm tử, 6 Xác sống, 3 Lính bộ | 15 Sát thủ, 7 Cung thủ, 7 Lính cảm tử |
| 10 | 11 Cung thủ, 6 Sát thủ, 6 Lính cảm tử, 4 Xác sống, 3 Kỵ binh | 10 Sát thủ, 8 Kỵ binh, 6 Cung thủ, 6 Lính cảm tử |
| 11 | 7 Cung thủ, 7 Lính cảm tử, 6 Sát thủ, 6 Kỵ binh, 3 Đội trưởng cảm tử | 13 Kỵ binh, 13 Sát thủ, 3 Đội trưởng cảm tử |
| 12 | 6 Sát thủ, 6 Kỵ binh, 4 Đội trưởng cảm tử, 4 Lính cảm tử, 4 Xác sống | 14 Kỵ binh, 6 Sát thủ, 4 Đội trưởng cảm tử |
| 13 | 8 Sát thủ, 8 Kỵ binh, 6 Xạ thủ, 4 Cung thủ, 4 Lực sĩ | 8 Lực sĩ, 8 Sát thủ, 8 Kỵ binh, 6 Xạ thủ |
| 14 | 10 Xạ thủ, 7 Cung thủ, 6 Xác sống, 4 Đội trưởng cảm tử, 3 Lực sĩ | 10 Xạ thủ, 6 Xác sống, 6 Kỵ binh, 4 Đội trưởng cảm tử, 4 Lực sĩ |
| 15 | 8 Sát thủ, 7 Kỵ binh, 7 Xạ thủ, 4 Đội trưởng cảm tử, 4 Xác sống | 7 Kỵ binh, 7 Xạ thủ, 7 Lực sĩ, 4 Sát thủ, 4 Đội trưởng cảm tử |
| 16 | 8 Xạ thủ, 7 Sát thủ, 7 Kỵ binh, 4 Đội trưởng cảm tử, 3 Hiệp sĩ | 8 Lực sĩ, 7 Sát thủ, 7 Kỵ binh, 4 Đội trưởng cảm tử, 3 Hiệp sĩ |
| 17 | 11 Xác sống, 10 Hiệp sĩ, 3 Cung thủ, 3 Sát thủ, 3 Xạ thủ | 11 Sát thủ, 10 Hiệp sĩ, 8 Lực sĩ |
| 18 | 11 Đội trưởng cảm tử, 8 Hiệp sĩ, 4 Xác sống, 3 Cung thủ, 3 Kỵ binh | 7 Kỵ binh, 7 Đội trưởng cảm tử, 7 Lực sĩ, 6 Hiệp sĩ |

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Số quân tối đa mỗi wave | `GameConfig.wave_max_units` | 30 | 35 (wave 2, 4, 5 dùng hết) |
| Số quân từng wave | `balance.xlsx`, sheet `target_units` (mới) | model tự xếp | đặt tay |
| Phần thưởng mỗi quân trả | `gold_share`, `xp_share` trong `wave_script.tres` (mới) | 1 | 0.38-1.14 tùy wave |

- Tổng XP, gold, Danh vọng của mỗi wave giữ nguyên, nên đường cấp, máu quân và máu boss không đổi.
- Vô tận và Ác mộng dùng chung danh sách wave 1-18 nên cũng đổi theo; Vô tận từ wave 19 có thể đông tới 35 con. Vực Băng, Hỏa Ngục và Điểm hắc ám giữ nguyên.
- Độ khó model ước lượng không còn tăng đều: wave 4-5 (109, 137) khó hơn wave 6-10 (91-109).
- Chưa chơi thử, chưa chạy lại bot.

## 2026-12-27: Hồ Linh Săn Mồi lên hạng A

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Hạng thẻ | `data/config/reward_config.tres`, `card_tiers` | C | A |
| Sát thương mỗi cú vồ | `data/skills/kill_streak.tres`, `bite_damage` | 150% | 130% |
| Hồi của từng con | như trên, `fox_rest` | 1.5 giây | 2 giây |
| Số hồ linh | như trên, `foxes` | 3 | 2 |

- Hai con vẫn thay nhau vồ, cách nhau 0.5 giây. Với một mục tiêu, sát thương tối đa còn khoảng 130% sát thương kiếm mỗi giây (cũ: 300%), chưa tính phần hồi rút ngắn khi hạ quân.
- Thẻ hạng A nên ra ít hơn và đắt hơn trong run. Run hướng dẫn vẫn tặng thẻ này ở lượt chọn thứ hai.
- Chưa đo bằng bot và chưa chơi thử.

## 2026-12-27: Rồng của Lôi Kiếm hiện theo từng nhát chém sau đòn cuối

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Đòn cuối của Lôi Kiếm | `entities/commander/dragon_swings.gd` | thả một con rồng tự săn mục tiêu | tung ra một con rồng lao tới táp phía trước, rồi mở 15 giây mà mỗi nhát chém tung ra một con rồng chạy theo đường kiếm rồi tan |
| `dragon_time` | `balance.xlsx`, sheet `weapons`, `chain_lightning` | 15 s rồng ở lại | 15 s các nhát chém ra rồng |
| Lúc phóng sóng điện | như trên, `shock_every` | mỗi giây khi rồng còn trên sân | bỏ, mỗi con rồng phóng một sóng ngay lúc hiện |
| Ở trong rồng bao lâu thì bị giáng thêm cột nữa | như trên, `bolt_again` | 1 s | bỏ, mỗi con rồng gọi cột sét một lần lên mỗi quân |
| Tầm săn | như trên, `dragon_range` | 14 m | bỏ, rồng quét theo đường kiếm, khoảng 3.5 m quanh Chỉ huy; ở đòn cuối táp thẳng tới trước, tới khoảng 8 m |

- Hồi 20 giây, tốn 3 độ bền, sát thương và bán kính của cột sét (120%, 3 m) và của sóng (240%, 8.6 m, 3 chuỗi sét) không đổi.
- Đòn cuối mở 15 giây đó cũng có rồng và một sóng. Đòn cuối đánh lúc đang hồi thì không có.
- Chém liên tục thì 15 giây có khoảng 34 nhát, tức 34 sóng, thêm một sóng của đòn cuối mở đầu (cũ: 14). Ước tính với một mục tiêu đứng cạnh Chỉ huy, rồng và sóng gây khoảng 350% Tấn công mỗi giây tính cả lúc hồi (cũ: khoảng 130%). Ngừng chém thì không có thêm.
- Chưa đo bằng bot và chưa chơi thử.

## 2026-12-30: trả độ bền kiếm boss về 40

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Độ bền tối đa của năm kiếm boss | `balance.xlsx`, sheet `weapons`, `max_durability` | 20 | 40 |
| Độ bền kiếm trong bài học lò rèn | `data/config/beginner_run.tres`, `weapon_durability` | 10 | 20 |

- Bỏ lần giảm một nửa ngày 26/12, vì nó cũng làm tiền sửa đầy một cây kiếm giảm một nửa.
- Giá sửa không đổi: 1 Mithril cho 10 độ bền. Sửa đầy một cây kiếm hỏng giờ lại tốn 4 Mithril (cũ: 2).
- Chiến dịch không bị ảnh hưởng, kiếm ở đó không mòn.

## 2026-12-30: Hồ Linh Săn Mồi đánh theo Chỉ huy và vồ nhanh hơn

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Hồi của mỗi con | `data/skills/kill_streak.tres`, `fox_rest` | 2 s | 1 s |
| Hai con cách nhau ít nhất | như trên, `hunt_time` | 0.5 s | 0.35 s |
| Sát thương mỗi cú vồ | như trên, `bite_damage` | 130% | 125% |
| Thời gian đánh theo | như trên, `rouse_time` (mới) | luôn tự săn | 3 giây sau lần cuối Chỉ huy đánh trúng quân |

- Vẫn 2 con, hạng A. Cú vồ bay nhanh hơn (32 m/s, cũ 24), lấy đà ngắn hơn.
- Đòn kiếm và kỹ năng chủ động trúng quân mới tính. Sát thương cháy theo giây và đòn của thẻ bị động thì không, để hồ linh không tự kéo dài lượt của mình.
- Ngoài lúc đó hồ linh chỉ chạy vòng quanh, nhưng vẫn hồi. Vồ xong hồ linh tan đi, hồi xong mới hiện lại; đây chỉ là hình ảnh.
- Chỉ huy đánh liên tục thì tối đa khoảng 2 cú mỗi giây, 250% sát thương kiếm mỗi giây (cũ: 130%), chưa tính phần hồi rút ngắn khi hạ quân.
- Chưa đo bằng bot và chưa chơi thử.

## 2026-12-30: đòn cuối của Lôi Kiếm không còn hồi chiêu

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Hồi chiêu sau 15 giây chém ra rồng | `balance.xlsx`, sheet `weapons`, `dragon_cooldown` | 20 s | bỏ |

- Hết 15 giây thì đòn cuối kế tiếp gọi lại được ngay. Mỗi lần gọi vẫn tốn 3 độ bền, đòn cuối trong lúc 15 giây còn chạy thì không tốn thêm và không cộng giờ.
- Chém liên tục thì gần như lúc nào cũng có rồng. Ước tính với một mục tiêu đứng cạnh Chỉ huy, rồng và sóng gây khoảng 700% đến 800% Tấn công mỗi giây (cũ: khoảng 350%, vì hơn nửa thời gian là hồi).
- Chưa đo bằng bot và chưa chơi thử.

## 2026-12-30: đòn cuối của Lôi Kiếm hóa kiếm thành trọng kiếm

Lôi Kiếm vẫn là kiếm dài với sáu nhát và đòn cuối như cũ. Đòn cuối đó hóa nó thành trọng kiếm (`data/weapons/thunder_greatsword.tres`, sheet `weapons`) thay cho 15 giây các nhát chém ra rồng.

| Tham số | Kiếm dài khi có rồng (cũ) | Trọng kiếm (mới) |
| --- | --- | --- |
| Thời gian (`dragon_time` của `chain_lightning`) | 15 s | 22 s |
| Tốc độ đánh (`attack_speed_mult`) | 1 | 0.7 |
| Tầm đánh (`range_mult`), góc chém, số quân mỗi nhát | 1, như kiếm thường | 1.35, 150 độ, 8 (như Hàn Sương) |
| Nhát 1, 2, 4, 5 (`swing_mult`) | 2.05 | 2.3 (như Hàn Sương), kèm rồng, cột sét và sóng 8.6 m, 240% như cũ |
| Nhát 3, 6 (`slam_mult`, `slam_radius`, `slam_damage_pct`) | 2.05, sóng 8.6 m, 240% | 5.5, sóng 11 m, 600%, không có rồng |
| Đòn cuối (`last_blow_mult`, `heaven_radius`, `heaven_damage_pct`) | 3.7, sóng 8.6 m, 240% | 9, sóng 14 m, 1200%, cột sét 120% lên tối đa 10 quân trong vùng |

- Một combo trọng kiếm mất khoảng 8 giây, nên 22 giây đủ hai combo và còn dư khoảng 6 giây.
- Từ lúc bắt đầu tụ lực 1 giây tới lúc kiếm chạm đất, Chỉ huy không trúng đòn, không bị choáng hay đẩy lùi, nên không mất đòn này. Bấm lướt trong lúc đó không ngắt đòn.
- Đòn cuối kéo mây giông tới, camera lùi ra; Chỉ huy treo trên không gần 0.8 giây (vẫn không trúng đòn) cho rồng chui ra khỏi mây rồi cùng rơi. Rồng chui thẳng xuống đất, để lại hố nứt; sát thương vẫn do sóng và cột sét gây.
- Từ đòn cuối thứ hai đánh trúng đất trong cùng một lần hóa kiếm: hai con rồng, một bên trái một bên phải (con thứ hai chỉ là hình), và 10 tia sét lớn (`storm_bolts`), mỗi tia 250% Tấn công (`storm_bolt_damage_pct`) lên mọi quân trong 3.5 m (`storm_bolt_radius`). Các tia chia đều cho quân trong 14 m, một quân đứng một mình nhận đủ 10 tia (2500%). Đòn bị ngắt giữa chừng không được tính. Trước khi có phần này đo được 958 và 5480.
- Đo 21 giây chém liên tục trong cảnh thử, quân đứng yên, tính theo % Tấn công mỗi giây:

| | Một quân | Mười quân |
| --- | --- | --- |
| Kiếm dài, không rồng | 624 | 1843 |
| Kiếm dài khi có rồng (cũ) | 1276 | 6574 |
| Trọng kiếm (mới) | 1077 | 5790 |
| Hàn Sương Trọng Kiếm | 405 | 811 |

- Trọng kiếm mạnh hơn hẳn từng nhát, nhưng chém chậm nên mỗi giây thấp hơn bản có rồng cũ khoảng 12% đến 16%. Bù lại thời gian dài hơn 7 giây.
- Chưa đo bằng bot và chưa chơi thử.

## 2026-12-30: Lôi Kiếm phải sạc hai lần, hạ sát thương trọng kiếm

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Số nhát trước đòn cuối của kiếm dài | `balance.xlsx`, sheet `weapons`, `chain_lightning`, `combo_swings` | 6 | 4 |
| Số đòn cuối để hóa trọng kiếm | như trên, `dragon_charges` (mới) | 1 | 2 |
| Tia sét giáng xuống Chỉ huy lúc hóa kiếm | như trên, `turn_damage_pct`, `turn_radius` (mới) | không có | 300% Tấn công, 3.5 m |
| Sóng của nhát 1, 2, 4, 5 trọng kiếm | `thunder_greatsword`, `shock_damage_pct` | 240% | 120% |
| Sóng của nhát 3, 6 | như trên, `slam_damage_pct` | 600% | 300% |
| Sóng của đòn cuối, một rồng | như trên, `heaven_damage_pct` | 1200% | 900% |
| Sóng của đòn cuối, hai rồng | như trên, `twin_damage_pct`, `twin_radius` (mới) | một sóng 1200% | mỗi con một sóng 1000%, 14 m |

- Sóng của đòn cuối kiếm dài giữ 240%.
- Đòn cuối nào cũng sạc, kể cả khi không trúng quân nào. Đang là trọng kiếm thì không sạc thêm; hết giờ phải sạc lại từ đầu. Đổi sang kiếm khác thì phần đã sạc còn nguyên.
- Lúc sét giáng xuống có 0.5 giây biến hình: không nhận phím, không trúng đòn, không bị choáng. 22 giây chỉ bắt đầu chạy từ lúc sét đánh. Độ bền vẫn mất 3 cho mỗi lần hóa kiếm, đòn chỉ để sạc thì không mất.
- Đo 21 giây chém liên tục bằng trọng kiếm trong cảnh thử, quân đứng yên, tính theo % Tấn công mỗi giây: một quân 962 (trước khi hạ: 1077), mười quân 4549 (trước khi hạ: 5790). Số trước khi hạ có cả hai rồng và 10 tia sét.
- Chưa đo bằng bot và chưa chơi thử.

## 2026-12-31: Kiếm Vũ trên điện thoại luôn tự nhắm và bay lâu hơn (Khang)

- Góp ý chơi thử: trong run trên điện thoại, triệu hồi xong thì kiếm đứng yên rồi mất. Nguyên nhân là một ngón tay đặt ở chỗ trống trên sân (lệch
  cần di chuyển một chút, kéo góc nhìn) tắt phần tự nhắm suốt chiêu.

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Ngắm trên điện thoại | `art/vfx/skill_fx_manager.gd` (`_rain_aim`) | ngón tay trên sân luôn thắng, không có quân thì đứng ở chỗ triệu hồi | tự nhắm quân trong 12 m; ngón tay chỉ dẫn kiếm khi có quân trong 3 m quanh nó; không có quân thì theo Chỉ huy |
| `CHASE_TIME` (rank A) | `systems/skill/blade_rain_skill.gd` | 5 s | 8 s |
| `HIGH_CHASE_TIME` (rank S) | `systems/skill/blade_rain_skill.gd` | 8 s | 11 s |

- Thời gian mới tính cho cả PC. Mô hình (`skill_model.py`, hồi chiêu chạy sau khi kiếm hết bay): rank A 65.6 lên 76.1 dps, rank S 57.0 lên 62.1 dps.
- Trên màn chơi thật giả lập điện thoại, một ngón để yên cạnh cần di chuyển suốt chiêu: kiếm rank A trúng 311 lần.

## 2026-12-31: run hướng dẫn tặng Dư Chấn thay Hồ Linh Săn Mồi (Khang)

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Thẻ bị động tặng ở lượt chọn thứ hai | `data/config/beginner_run.tres`, `card_offers` | `kill_streak` | `aftershock` |

- Hồ Linh Săn Mồi đã lên rank A, run thường chỉ ra từ cấp chỉ huy 20. Dư Chấn là thẻ bị động rank C, đúng với thứ người chơi gặp ở đầu run.

## 2026-12-31: hạ sát thương đám đông của Lôi Trọng Kiếm, Ma Kiếm không tích nộ bằng kỹ năng (Khang)

- Đo cả sáu kiếm trong cảnh thử: Lôi Kiếm đánh mười quân dồn trước mặt gấp khoảng 2.4 lần kiếm đứng thứ hai. Mục tiêu là 4500 đến 4800% Tấn công mỗi giây.

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Số quân mỗi nhát | `balance.xlsx`, sheet `weapons`, `thunder_greatsword`, `swing_targets` | 8 | 5 |
| Sóng của nhát 1, 2, 4, 5 | như trên, `shock_damage_pct` | 120% | 80% |
| Cột sét của rồng | như trên, `bolt_damage_pct` | 120% | 60% |
| Sóng của nhát 3, 6 | như trên, `slam_damage_pct` | 300% | 150% |
| Sóng của đòn cuối, một rồng | như trên, `heaven_damage_pct` | 900% | 600% |
| Sóng của đòn cuối, hai rồng (mỗi con) | như trên, `twin_damage_pct` | 1000% | 600% |
| Mỗi tia sét lớn của đòn hai rồng | như trên, `storm_bolt_damage_pct` | 250% | 100% |
| Nộ của Ma Kiếm | `entities/commander/commander.gd` | 1 cho mỗi quân trúng đòn đánh thường hoặc kỹ năng chủ động | 1 cho mỗi quân trúng đòn đánh thường, thêm 1 nếu đòn đó hạ nó; kỹ năng không cho nộ |

- Kiếm dài, thời gian 22 giây, cách sạc và sát thương từng nhát chém không đổi.

Đo 58 giây chém liên tục, quân đứng yên, tính cả lúc sạc, theo % Tấn công mỗi giây:

| Lôi Kiếm | Một quân | Mười quân dồn trước mặt | Mười quân đứng quanh |
| --- | --- | --- | --- |
| Trước | 920 | 7772 | 4202 |
| Sau | 713 | 4743 | 2888 |

- Các kiếm khác, mười quân dồn trước mặt: Hàn Sương 3238, Ma Kiếm 3051, Xích Tiêu 2375, Song Đao 1210, kiếm thường 636.
- Chưa đo bằng bot và chưa chơi thử.

## 2026-12-31: Lôi Trọng Kiếm mạnh lại một phần, hóa kiếm không tốn độ bền (Khang)

- Mức 4743 ở mục trên hơi thấp. Mục tiêu mới là 5300 đến 5500% Tấn công mỗi giây với mười quân dồn trước mặt.

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Số quân mỗi nhát | `balance.xlsx`, sheet `weapons`, `thunder_greatsword`, `swing_targets` | 5 | 6 |
| Sóng của nhát 3, 6 | như trên, `slam_damage_pct` | 150% | 200% |
| Sóng của đòn cuối, hai rồng (mỗi con) | như trên, `twin_damage_pct` | 600% | 800% |
| Độ bền mất mỗi lần hóa kiếm | như trên, `chain_lightning`, `dragon_wear` | 3 | bỏ |

- Đo như mục trên: một quân 744, mười quân dồn trước mặt 5378.
- Lôi Kiếm giờ chỉ mòn khi hạ quân, như các kiếm khác. Bot chơi endless wave 4 đến 14 (3 seed, kiếm ở mức 4743) hạ khoảng 17 quân mỗi wave bằng Lôi Kiếm, nên 40 độ bền dùng được khoảng 2.3 wave (khi còn tốn 3 mỗi lần hóa kiếm: 1.9 wave).
- Độ bền hao mỗi wave của các kiếm khác, cùng cách đo: Ma Kiếm 19.8, Xích Tiêu 13.3, Hàn Sương 11.5, Song Đao 8.4.

## 2026-12-31: Xếp lại sát thương năm kiếm của boss theo đơn mục tiêu (Khang)

### Nguyên tắc
- Chỉ xét một kẻ địch. Cao: Lôi Kiếm ngang Xích Tiêu Kiếm. Vừa: Hàn Sương Trọng Kiếm ngang Song Đao Phong Ba. Thấp: Ma Kiếm.
- Lôi Kiếm dồn sát thương vào nhát chém, giảm mạnh phần của hiệu ứng.
- Độ bền không đổi. Mục này thay nguyên tắc "mỗi nhát ít nhất 1.5 lần kiếm thường" của 2026-12-26 cho riêng Ma Kiếm, và thay mục tiêu 5300 đến 5500% của mục trên.

### Thay đổi
`balance.xlsx`, sheet `weapons`:

| Kiếm | Tham số | Cũ | Mới |
| --- | --- | --- | --- |
| Lôi Trọng Kiếm (`thunder_greatsword`) | Nhát 1, 2, 4, 5 (`swing_mult`) | 2.3 | 2.7 |
| | Nhát 3, 6 (`slam_mult`) | 5.5 | 6.2 |
| | Đòn cuối (`last_blow_mult`) | 9 | 10.5 |
| | Sóng của nhát 1, 2, 4, 5 (`shock_damage_pct`) | 80% | 25% |
| | Cột sét của rồng (`bolt_damage_pct`) | 60% | 20% |
| | Sóng của nhát 3, 6 (`slam_damage_pct`) | 200% | 60% |
| | Sóng của đòn cuối, một rồng (`heaven_damage_pct`) | 600% | 200% |
| | Sóng của đòn cuối, hai rồng, mỗi con (`twin_damage_pct`) | 800% | 250% |
| | Mỗi tia sét lớn (`storm_bolt_damage_pct`) | 100% | 25% |
| Lôi Kiếm (`chain_lightning`) | Sóng của đòn cuối (`shock_damage_pct`) | 240% | 60% |
| | Tia sét giáng xuống Chỉ huy (`turn_damage_pct`) | 300% | 100% |
| Hàn Sương Trọng Kiếm (`frost`) | Hơi lạnh lúc đóng băng (`freeze_damage_pct`, mới), trúng cả boss | không có | 100% |
| Song Đao Phong Ba (`swift`) | `swing_mult` | 1.5 | 1.65 |
| | `last_blow_mult` | 2.5 | 2.6 |
| Ma Kiếm (`rampage`) | `swing_mult` | 1.64 | 1.1 |
| | `last_blow_mult` | 3 | 2.5 |
| | Sát thương quân gọi lên và quân đổi phe (`ally_damage_mult`) | 2 | 1 |

### Số liệu
Đo như mục trên, % Tấn công mỗi giây, trước -> sau:

| Kiếm | Một quân | Mười quân dồn trước mặt |
| --- | --- | --- |
| Lôi Kiếm | 744 -> 594 | 5378 -> 3683 |
| Xích Tiêu Kiếm | 588 | 2375 |
| Song Đao Phong Ba | 403 -> 434 | 1210 -> 1303 |
| Hàn Sương Trọng Kiếm | 405 -> 431 | 3238 -> 3491 |
| Ma Kiếm | 593 -> 368 | 3051 -> 1760 |
| Kiếm thường | 212 | 636 |

- Quân trong cảnh đo không kháng phép. Boss kháng phép vẫn giảm sát thương của mọi kiếm trừ kiếm thường và nửa vật lý của Ma Kiếm.
- Chưa chạy bot sau đổi.

## 2027-01-01: máu quái theo số người chơi co-op

| Tham số | File | Cũ (1 / 2 / 3 / 4 / 5 người) | Mới |
| --- | --- | --- | --- |
| Máu quái | `coop_scaling.tres` (`enemy_hp`) | 1 / 1.15 / 1.45 / 1.75 / 2.05 | 1 / 2 / 3.25 / 4.5 / 6 |
| Máu boss | `coop_scaling.tres` (`boss_hp`, đã bỏ) | 1 / 1.6 / 2.2 / 2.8 / 3.4 | dùng chung `enemy_hp` |

- Máu chia cho số người: 1 / 1 / 1.08 / 1.13 / 1.2, nên cả nhóm cùng đánh thì hạ một con lâu bằng hoặc hơn chơi đơn một chút.
- Số lượng quái, sát thương của quái và giá mỗi lần gục giữ nguyên. Sát thương trụ không tăng theo số người.
- Chưa chơi thử.

## 2027-01-02: Mithril và vàng của lính ở wave boss

### Lý do
- Mithril phải đủ để người chơi chọn giữa sửa thành và sửa kiếm ở cả 4 màn. Màn 1 và Điểm hắc ám đang cho quá nhiều.
- Lính ở wave boss trả vàng ít hơn hẳn lính cùng loại ở wave thường. Giờ trả bằng nhau; vàng của boss, XP, Danh vọng và tỉ lệ rơi Mithril của lính giữ nguyên.

### Thay đổi

| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| Mithril mỗi boss, màn 1 | `game_modes/campaign.tres` | mặc định 5 | 1 |
| Mithril mỗi boss, Điểm hắc ám | `game_modes/dark_point.tres` | mặc định 5 | 2 |
| Vàng của lính ở wave boss | `wave_manager.gd` | phần boss chừa lại (20%) chia cho cả tốp | như lính cùng loại ở wave thường |

Mithril trung bình một run (4000 lịch boss ngẫu nhiên; tiêu được không tính boss cuối; nhu cầu sửa kiếm giả định 45% (60%) quái bị hạ bằng kiếm boss, hai cây kiếm 40 độ bền). Màn 2, 3, 4 tính theo đội hình mới ở mục dưới:

| Màn | Rơi từ quái | Boss: trước -> sau (mỗi con) | Tiêu được: trước -> sau | Sửa thành tối đa | Sửa kiếm | Tổng nhu cầu |
| --- | --- | --- | --- | --- | --- | --- |
| 1 `campaign` | 4,3 | 5 -> 1 | 19,3 -> 7,3 | 6 | 0 | 6 |
| 2 `cave` | 4,3 | 2 -> 2 | 10,3 -> 10,3 | 6 | 1,5 (4,7) | 7,5 (10,7) |
| 3 `inferno` | 5,4 | 2 -> 2 | 11,4 -> 11,4 | 6 | 0,9 (3,9) | 6,9 (9,9) |
| 4 `dark_point` | 5,6 | 5 -> 2 | 20,6 -> 11,6 | 6 | 1,7 (4,9) | 7,7 (10,9) |

- Kiếm 40 độ bền làm nhu cầu sửa giảm khoảng 4 viên so với lúc còn 20, nên người ít dùng kiếm boss sẽ dư vài viên. Bot đo 8 đến 20 độ bền mỗi wave, cao hơn giả định ở trên, nên người chém liên tục vẫn thiếu. Giữ 2 viên mỗi boss, xem lại sau khi chơi thử.

Vàng mỗi run ở màn 1 (hệ số vàng 1):

| Lính đi cùng boss bị hạ | Trước | Sau |
| --- | --- | --- |
| 0% | 16.870 | 16.870 |
| 50% | 17.292 | 19.102 (+10%) |
| 100% | 17.717 | 21.329 (+20%) |

- Chưa chơi thử.

## 2027-01-02: Màn 2, 3, 4 chia khối quân theo kiểu

Mỗi màn chia 6 khối 3 wave, mỗi khối một kiểu quân chủ đạo có điểm yếu rõ, khối sau đổi kiểu. Vàng và XP mỗi wave giữ nguyên nhờ `gold_share`, `xp_share` trong wave script của ba màn.

| Wave | Màn 2 | Màn 3 | Màn 4 |
| --- | --- | --- | --- |
| 1-3 | đông | đông | đông |
| 4-6 | lao nhanh | lao nhanh | lao nhanh |
| 7-9 | bắn xa | giáp | bắn xa |
| 10-12 | hại khi chết | bắn xa | hại khi chết |
| 13-15 | giáp | lao nhanh | giáp |
| 16-18 | to, nhiều máu | to, nhiều máu | tổng hợp |

- Màn 2 đặt `DENSITY` 1.3 thành 1.0 (số viết ra đã tính đủ), trần Cung thủ băng 4 thành 6.
- Thẻ bị động ghi Khắc cho quân Hỏa Ngục.
- Hệ số độ khó của ba màn giữ nguyên. Chưa có số bot, chưa chơi thử.
