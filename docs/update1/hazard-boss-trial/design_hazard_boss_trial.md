# Kế hoạch: Hazard Trial mới (sự kiện boss + cọc laser)

Ngày lập: 07/12/2026. Dựa trên `origin/build/16-active-skill` (đã fetch mới nhất).
Nguồn thiết kế: đề xuất "sự kiện hazard ở wave boss" (bỏ phần đá rơi) + đề xuất 5 cọc laser của Karth.

---

## 1. Tóm tắt thiết kế

Hazard Trial **không còn là phòng tùy chọn mỗi wave** (cổng E, nhóm 5-10 quân, hệ số x2-x5). Nó thành **một sự kiện của wave boss**:

1. Mỗi wave boss rút ngẫu nhiên **20%** (2/10) có sự kiện Hazard.
2. Khi sự kiện có, lúc Hero (Frontline) **áp sát đánh boss một lúc** thì cả Hero và boss **rơi xuống hố**, chuyển cảnh sang phòng Hazard (map hiện tại của Kim, không làm lại map).
3. **Trên arena:** không còn Hero, không còn boss. Quân thường của wave boss vẫn ở lại. **Thời gian arena chạy bằng 1/5** bình thường.
4. **Trong phòng:** Hero và boss **giữ nguyên % máu** lúc rơi. Boss **mạnh hơn** lúc ở arena.
5. **5 cọc laser** trên 5 bệ quanh phòng (5 vòng tròn nhỏ trong hình vẽ):
   - Mỗi lần vào, 5 cọc được gán **số thứ tự ngẫu nhiên 1-5**. Người chơi phân biệt thứ tự bằng **độ cao** của cọc (cọc 1 thấp nhất, cọc 5 cao nhất), không có số hiện trên cọc.
   - Các cọc lần lượt theo thứ tự 1→5 **nạp năng lượng rồi bắn 1 tia** vào Hero. Vòng 1: mỗi cọc nạp 3 s. Vòng 2: 2 s. Vòng 3 trở đi: 1 s.
   - Tốc độ được căn sao cho người chơi **buộc phải né (Dodge) hoặc tận dụng iframe của skill**.
   - Mỗi tia trúng Hero mất **10% máu tối đa**.
   - Mỗi cọc **1 chém là vỡ**, nhưng phải phá **đúng thứ tự** 1→5.
   - Phá đủ 5 cọc: boss **mất 30% máu còn lại** và **choáng 5 s**.
6. **Kết thúc chỉ khi một bên chết:**
   - **Boss chết:** Hero dịch chuyển về đúng chỗ đứng trên arena trước khi rơi. Boss tính là bị hạ như ở arena.
   - **Hero chết:** đi qua luồng hồi sinh có sẵn (`CommanderRevive`). Boss quay về arena với **đúng lượng máu đã bị đánh mất** trong phòng.

Phần **đá rơi bị bỏ**.

---

## 2. Các quyết định cần chốt (đã điền mặc định đề xuất)

Mặc định chọn sao cho dễ làm và dễ test. Cột "Mặc định" là giá trị code dùng nếu không ai phản đối.

| # | Câu hỏi | Mặc định đề xuất |
| --- | --- | --- |
| Q1 | "Lại gần đánh boss một lúc" đo thế nào? (**Đã chốt:** trận trong phòng kéo tới khi một trong hai chết; điều kiện kích giữ mặc định) | Hero ở Frontline, cách boss ≤ `hazard_trigger_range` (8 m), và đã đánh trúng boss **đủ `hazard_trigger_hits` (6) đòn** kể từ khi boss ra. Chỉ kích **một lần** mỗi wave. Không kích lúc intro boss, Pause, Hero đang chết hoặc đang trong vòng chọn/panel. |
| Q2 | Rút 20% lúc nào, RNG nào? | Lúc wave boss bắt đầu spawn, RNG `hash(run_seed, "hazard", wave)` (giữ luồng RNG riêng của wave như SRS, đảm bảo tái lập). Áp cho mọi wave boss kể cả endless. |
| Q3 | Boss "mạnh hơn" bao nhiêu? | Sát thương ×`hazard_boss_damage_mult` (1.3), khoảng nghỉ giữa đòn ×`hazard_boss_attack_interval_mult` (0.8), quay nhanh theo `hazard_turn_rate_mult` đã có. **Không** đổi máu (giữ % máu). |
| Q4 | 30% máu là 30% của gì? Có giết được boss không? | 30% **máu còn lại** của boss (giáp + lõi). Không phải sát thương: bỏ qua kháng, miễn nhiễm theo pha. Trừ vào giáp trước rồi tràn sang lõi; nếu giáp về 0 thì chạy chuyển pha như thường. **Không giết được** boss, vì luôn còn 70% máu đang có. |
| Q5 | Choáng 5 s với boss (boss đang miễn choáng) | Dùng đường riêng `apply_hazard_stun(5.0)`, không qua `apply_stun()` (hàm này chặn boss và kẹp `enemy_stun_max_time`). |
| Q6 | Sau khi phá 5 cọc và boss hết choáng thì sao? | **Đã chốt (07/12):** cọc **không mọc lại** trong lượt đó; trận tiếp tục chỉ còn Hero và boss tới khi một bên chết. Lượt Hazard sau (wave boss khác) mới có 5 cọc mới, thứ tự mới. |
| Q7 | Chém nhầm thứ tự thì sao? | Không vỡ, cọc nháy đỏ + âm "sai". Không phạt, không reset tiến độ. |
| Q8 | Tia laser nhắm thế nào? | Lúc nạp: vẽ tia ngắm mờ bám theo Hero. **0.35 s cuối khóa hướng** (tia đổi màu) rồi bắn. Tia là đoạn thẳng dài tới tường, trúng nếu Hero ở trong tia lúc bắn. Né bằng chạy ngang hoặc Dodge/iframe. |
| Q9 | Loại sát thương của tia | 10% `max_hp` cố định, **không qua armor**, nhưng **không** dùng `DamageType.TRUE` (vì `commander.gd` cho TRUE xuyên iframe). Iframe của Dodge và skill (`_cast_iframe`) phải chặn được tia. |
| Q10 | Cọc đang nạp thì có bị phá không? | Có. Cọc đã vỡ thì bỏ qua lượt bắn của nó. |
| Q11 | Thưởng trong phòng | Không có thưởng riêng. Boss chết thì thưởng boss như ở arena (vàng boss, XP, rơi vũ khí, lượt sửa thành). Cần xác nhận có muốn thêm thưởng riêng cho sự kiện hay không. |
| Q12 | Đổi vũ khí, chọn thẻ, skill trong phòng | Giữ như SRS 3.15 hiện tại: được đổi vũ khí, chọn thẻ, dùng skill; không xây, sửa, Tab. |
| Q13 | Hero ra khỏi phòng chủ động được không? | **Không** (không còn nút rời). Esc vẫn mở Pause; Abandon/Quit chốt run như thường. |
| Q14 | Quân thường của wave boss trong lúc Hero ở phòng | Ở lại arena, chạy chậm 1/5, vẫn đánh thành và tháp. Wave boss vẫn chưa clear (boss chưa chết). |

---

## 3. Ảnh hưởng tới hệ thống hiện có

### 3.1 Bỏ / thay

- Đã chốt 07/12: các câu Q2–Q14 giữ mặc định.
- Bỏ cơ chế offer mỗi wave: `hazard_mult_*`, `hazard_group_*`, `hazard_hp_mult_step`, `hazard_damage_mult_step`, `build_group()`, `_spawn_group()`, thưởng theo từng quân, Mithril trong phòng.
- Bỏ **bản sao chỉ số** (`HazardTrialState`) và **phạt máu 30%** khi ra: thiết kế mới dùng máu thật ("cả 2 giữ nguyên lượng máu"), chết trong phòng là chết thật rồi hồi sinh.
- Bỏ billboard cổng `HazardGate` và action `hazard_enter`. (Cổng đã bị gỡ khỏi map ở commit `98a9922d`.)
- Giữ lại: phòng `HazardRoom` (map của Kim), camera bám vai, hiệu ứng rơi/chuyển cảnh (`hazard_trial_crossing_started`, rim, sun), cheat "Trigger Hazard Trial".

### 3.2 Thời gian arena 1/5 (rủi ro kỹ thuật lớn nhất)

`TimeManager` hiện chỉ có **một** đồng hồ toàn cục (`Engine.time_scale`). Không thể làm arena chậm mà phòng vẫn nhanh bằng `Engine.time_scale`.

**Cách làm đề xuất:** thêm hệ số riêng cho arena.

- `TimeManager.arena_scale: float` (1.0 bình thường, `hazard_arena_time_scale` = 0.2 khi sự kiện đang chạy) và helper `TimeManager.arena_delta(delta) -> float`.
- Mọi thứ **thuộc arena** nhân `delta` của mình với `arena_scale`:
  - `WaveManager._physics_process` (đồng hồ wave, spawner, PREP), `BossTimer`.
  - `Enemy`: `_physics_process`, `_move_speed()` (velocity vì `move_and_slide` tự dùng physics delta), tốc độ animation (`_update_anim_speed`), timer đòn đánh, status effect. Trừ quân có `in_hazard_room = true`.
  - `Tower`: hồi đòn, projectile (đã có `apply_fire_slow` để tham khảo), Barricade, Trạm hồi phục, Fortress (hồi máu, sửa).
  - Thời tiết arena (hạt mưa có thể để nguyên, chỉ chậm phần chỉ số).
- Thứ **không** nhân: chỉ huy, boss trong phòng, cọc, tia laser, UI, camera.
- `game_time` toàn cục vẫn chạy bình thường. Các chỗ đọc `TimeManager.game_time` để hẹn giờ trên arena cần đổi sang một `arena_time` riêng (đồng hồ cộng `arena_delta`).
- Pause và tua x1/x2/x3 vẫn áp lên cả hai như trước.

Ước lượng: khoảng 14 file có `_process`/`_physics_process` ở `systems/wave`, `entities/enemy`, `entities/tower`, projectile. Nên làm thành một PR riêng có test (xem mục 5, bước 2).

### 3.3 Boss khi vắng mặt khỏi arena

Không di chuyển node boss thật vào phòng (boss có navmesh agent lớn, thanh tên, `BossTimer`, chỗ đứng trên arena). Thay vào đó:

- Boss arena: ẩn, tắt va chạm, `can_be_targeted() = false`, đứng yên (`process_mode` disabled hoặc cờ `away_in_hazard`), `BossTimer` dừng (boss không có mặt thì không đếm Cuồng nộ).
- Boss phòng: spawn bản boss cùng loại ở phòng với `in_hazard_trial = true`, chép **máu giáp, máu lõi, pha hiện tại** từ boss arena, nhân sát thương theo Q3.
- Ra phòng:
  - **Boss chết** → gọi đường chết của boss arena (`_on_died` thật, ở vị trí cũ) để mọi thứ ăn theo: rơi vũ khí, `boss_defeated`, `run_bosses_defeated`, luật wave boss "boss chết + map sạch → PREP 30 s".
  - **Hero chết** → chép ngược máu giáp/lõi/pha từ boss phòng về boss arena, hiện lại boss arena, `BossTimer` chạy tiếp.

### 3.4 Hero

- Vào: lưu `global_transform` (đã có `_commander_return`), dịch tới `CommanderSpawn` của phòng.
- Boss chết: dịch về `_commander_return`.
- Hero chết: **không** dùng DEAD-13 cũ. Dùng luồng chết thật → `CommanderRevive` (Fortress trả giá, chọn buff, đáp ở khu thành). Kiểm `commander.die()` (hiện ghi là "dùng sau khi Hazard đưa chỉ huy ra") cho đúng thứ tự: dọn phòng → đưa Hero ra arena → rồi mới chết/hồi sinh, để camera và khu thành không ở trong phòng.

---

## 4. Thiết kế kỹ thuật phần mới

### 4.1 File mới / sửa

| File | Việc | Phụ trách |
| --- | --- | --- |
| `systems/hazard/hazard_trial.gd` | Viết lại thành bộ điều khiển sự kiện: rút 20%, theo dõi điều kiện kích (Q1), vào phòng, kết thúc (BOSS_DIED / HERO_DIED), dọn dẹp | TV2 |
| `systems/hazard/pillar_sequence.gd` *(mới)* | Gán thứ tự ngẫu nhiên, vòng bắn 3/2/1 s, kiểm phá đúng thứ tự, khi đủ 5 thì phạt boss 30% máu còn lại + choáng 5 s, mọc lại cọc | TV2 |
| `entities/hazard/hazard_pillar.gd` + `.tscn` *(mới)* | Cọc: độ cao theo số thứ tự, hurtbox nhận 1 đòn chém của Hero, trạng thái IDLE / CHARGING / FIRING / BROKEN, phản hồi chém sai | TV2 (logic) + art |
| `entities/hazard/hazard_laser.gd` *(mới)* | Tia ngắm, khóa hướng, bắn, kiểm trúng bằng raycast/shape cast, gây 10% max HP (Q9) | TV2 |
| `entities/enemy/boss_enemy.gd` | `apply_hazard_stun()`, `lose_max_hp_pct()`, `copy_hp_from()/to()`, hệ số sát thương và tốc đòn khi `in_hazard_trial`, cờ "vắng mặt khỏi arena" | TV2 |
| `entities/enemy/enemy.gd`, `systems/wave/*`, `entities/tower/*` | Nhân `arena_scale` (mục 3.2) | TV2 (enemy, wave) + chủ tower |
| `autoload/time_manager.gd` | `arena_scale`, `arena_time`, `arena_delta()` | TV1 / người giữ TimeManager |
| `autoload/game_config.gd` | Thêm tham số mục 4.3, xóa tham số cũ | TV2 |
| `autoload/event_bus.gd` | Signal mới (mục 4.2), bỏ `hazard_trial_offered`, `hazard_enter_requested`, `hazard_leave_requested`, `hazard_trial_progress` | TV2, báo team |
| `levels/corridor/hazard_room.gd/.tscn` | Marker chỗ đặt cọc (dùng lại 5 bệ S1..S5), marker chỗ boss đứng (giữa sàn) | Kim |
| `entities/commander/hazard_trial_state.gd` | Bỏ bản sao, bỏ phạt máu | TV1 (Ngọc) |
| `ui/hud/...` | Bỏ `HazardGate`, thêm thanh máu boss trong phòng, chỉ báo cọc kế tiếp phải chém (tùy chọn, xem Q7), toast vào/ra | TV4 (Khang) |
| `tests/cheat_panel.gd` | Nút "Ép sự kiện Hazard ở wave boss kế" và "Vào Hazard ngay với boss hiện tại" | TV2 |

### 4.2 Signal (EventBus)

- `hazard_event_rolled(wave: int, active: bool)`: kết quả rút lúc wave boss bắt đầu (tỉ lệ cộng dồn).
- `hazard_trial_entered(wave_index, enemy_types)`: **giữ nguyên chữ ký** (hơn 15 chỗ đang nghe); `enemy_types` = `[id boss]`.
- `hazard_trial_exited(reason, kills, gold, xp, mithril)`: **giữ nguyên chữ ký**; `reason` ∈ `BOSS_DIED`, `HERO_DIED`, `RUN_ENDED`; các số còn lại luôn 0.
- `hazard_pillar_charging(order: int, charge_time: float)`, `hazard_pillar_fired(order: int, hit: bool)`, `hazard_pillar_broken(order: int)`, `hazard_pillar_wrong_hit(order: int)`.
- `hazard_pillars_cleared()`: khi đủ 5 (boss mất 30% máu còn lại, choáng).

### 4.3 Tham số (GameConfig, giá trị khởi điểm)

| Tham số | Giá trị | Ghi chú |
| --- | --- | --- |
| `hazard_event_chance` | 0.3 (khởi đầu) | Q2 |
| `hazard_event_step_min` / `_max` | 0.15 / 0.25 | Q2 |
| `hazard_event_max_misses` | 3 | Q2 |
| `hazard_pull_hp_min` / `_max` | 0.4 / 0.75 | Q1 |
| `hazard_trigger_range` | 8.0 m | Q1 |
| `hazard_trigger_hits` | 6 | Q1 |
| `hazard_arena_time_scale` | 0.2 | Mục 3.2 |
| `hazard_boss_damage_mult` | 1.3 | Q3 |
| `hazard_boss_attack_interval_mult` | 0.8 | Q3 |
| `hazard_pillar_count` | 5 | |
| `hazard_pillar_charge_times` | [3.0, 2.0, 1.0] | Vòng 3 trở đi dùng phần tử cuối |
| `hazard_laser_lock_time` | 0.6 s | Q8, trải dải cảnh báo trên sàn và khóa hướng trước khi bắn (playtest 08/12: 0.2 s quá nhanh để phản xạ) |
| `hazard_pillar_rise_stagger`, `hazard_pillar_rise_time`, `hazard_pillar_rise_hold` | 0.35 s, 0.55 s, 0.4 s | Cọc trồi lên theo thứ tự sau khi phòng hiện xong; boss đứng yên tới lúc đó (playtest 08/12) |
| `hazard_laser_damage_pct` | 0.10 | 10% max HP Hero |
| `hazard_laser_width` | 2.0 m | Căn cùng tốc chạy và Dodge; 1.0 m chạy bộ vẫn né được (playtest Karth) |
| `hazard_pillar_height_min`, `hazard_pillar_height_step` | 2.0 m, 1.2 m | Cọc k cao `min + (k−1)·step`, chênh đủ rõ để nhìn |
| `hazard_pillars_boss_hp_pct` | 0.30 | Q4, tính trên máu còn lại của boss |
| `hazard_pillars_boss_stun` | 5.0 s | Q5 |

### 4.4 Căn tốc độ laser (phải né được)

- Vòng 3 (1 s/cọc): trong 1 s Hero phải thấy cọc nào đang nạp và ra khỏi tia. Với `lock_time` 0.35 s, Hero có khoảng 0.35 s sau khi tia khóa: cần **tốc chạy × 0.35 ≥ bề rộng tia** hoặc dùng Dodge (iframe mặc định 0.3 s, `stats.dodge_iframe`). Cần đo tốc chạy thực của Hero trong phòng rồi chỉnh `hazard_laser_width` và `lock_time`; ghi lại số đo vào PR.
- Boss vẫn đánh trong lúc cọc bắn, nên vòng 3 sẽ rất gắt. Nếu playtest thấy quá khó: giới hạn vòng nhanh nhất là 1.5 s, hoặc cọc không bắn khi boss đang ra đòn lớn.

---

## 5. Thứ tự làm (theo PR nhỏ)

1. **PR 1 – Hợp đồng chung:** signal mới, tham số GameConfig, cập nhật SRS mục 3.15 (viết lại theo bản này, lên v3.1). Báo TV1, TV4, Kim trước khi merge vì đổi tham số `hazard_trial_entered/exited`.
2. **PR 2 – Đồng hồ arena 1/5:** `TimeManager.arena_scale` + nhân vào wave, enemy, tower, projectile, boss timer. Test: đặt scale 0.2, đo đồng hồ wave, quãng đường quân đi, nhịp bắn của tháp đều bằng 1/5 so với scale 1.
3. **PR 3 – Sự kiện và chuyển boss:** rút 20%, điều kiện kích, vào phòng, ẩn boss arena, spawn boss phòng với máu chép sang, hai đường kết thúc (BOSS_DIED, HERO_DIED + hồi sinh), chép máu ngược. Cheat panel. Chưa có cọc.
4. **PR 4 – Cọc và laser:** `HazardPillar`, `HazardLaser`, `PillarSequence`, phạt 30% máu còn lại + choáng 5 s, mọc lại. Art tạm bằng primitive.
5. **PR 5 – UI và phản hồi:** thanh máu boss trong phòng, toast vào/ra, âm nạp/bắn/vỡ/sai (Khang + audio).
6. **PR 6 – Cân bằng:** chỉnh tốc laser, độ rộng tia, hệ số boss sau playtest.

---

## 6. Test cần có

- Rút 20%: cùng `run_seed` thì cùng kết quả; khoảng 20% trên 1000 seed.
- Điều kiện kích: không kích ở Commander mode, lúc Pause, lúc intro boss, khi Hero chết; kích đúng một lần.
- Máu: % máu Hero và boss (giáp, lõi, pha) giống nhau trước và sau khi vào.
- Arena 1/5: đồng hồ wave, quân, tháp chạy 1/5; phòng chạy đủ tốc; tua x2/x3 áp cả hai; Pause dừng cả hai.
- Cọc: chém sai thứ tự không vỡ; chém đúng 1→5 thì boss mất đúng 30% máu còn lại và choáng 5 s; cọc mọc lại với thứ tự mới; vòng nạp 3 → 2 → 1 s.
- Laser: trúng trừ đúng 10% max HP; Dodge và skill có `iframe` chặn được; không gây Stun/knockback ngoài ý muốn.
- Boss chết trong phòng: Hero về đúng chỗ cũ, boss tính là bị hạ, rơi vũ khí, wave boss đi tiếp như bình thường.
- Hero chết trong phòng: hồi sinh qua `CommanderRevive`, boss về arena đúng máu, `BossTimer` chạy tiếp, arena về tốc 1.0.
- Thành vỡ khi đang ở phòng: thua run như thường, phòng được dọn.
- Cả hai boss hiện có (`bulwark_boss`, `skeletal_centipede_boss`) đều vừa phòng (Centipede dùng navmesh agent lớn; phòng bán kính 15 m).

---

## 7. Rủi ro

- **Arena 1/5** đụng nhiều file của nhiều người (tower, projectile). Nên làm sớm, PR riêng, test kỹ.
- **Đổi tham số signal Hazard** làm gãy mọi nơi đang nghe; phải grep hết (`hazard_trial_entered`, `hazard_trial_exited`) trong cùng PR.
- **Centipede trong phòng 30 m** có thể kẹt hoặc che camera; cần thử sớm bằng cheat.
- **SRS v3.0 mục 3.15** đang mô tả thiết kế cũ; phải sửa đồng bộ để reviewer không đối chiếu nhầm.
- Các nhánh `build/*` đã đi trước `main` 36+ commit phần Hazard (bỏ cổng, `request_entry`, cheat). Nên rẽ nhánh từ `build/16-active-skill` mới nhất hoặc đợi các thay đổi đó lên `main`.
