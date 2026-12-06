# Giải Pháp Cho Feedback Playtest: Quái & Boss

> **Người viết:** TV2 (@Ender-Via)
> **Nguồn:** feedback alpha v0.9
> **Phạm vi:** máu quái/boss, hitbox đòn đánh, quái "teleport", logic chọn mục tiêu
> **Ghi chú:** mọi số liệu trong file `.tres` sinh ra từ `balance/balance.xlsx` qua `tools/balance/generate.py`. Sửa bảng, không sửa `.tres`.

---

## Tóm tắt

| # | Feedback | Nguyên nhân gốc | Hướng xử lý | Độ khó |
| :-: | :--- | :--- | :--- | :-: |
| 1 | Quái giấy, boss wave 5 trâu | Boss nhân chung `hp_mult` với quái thường; quái nhẹ base HP thấp | Đường scale riêng cho boss, tăng nhẹ HP quái nhẹ | Thấp (chủ yếu sửa số) |
| 2 | Hitbox vô lý, đứng xa vẫn dính | Đòn cận chiến chỉ kiểm tra khoảng cách, không kiểm tra hướng, cộng dư 0.6m | Thêm kiểm tra cung đánh, đo tới mép hitbox, khóa xoay cuối windup, windup riêng từng loại | Trung bình |
| 3 | Quái và boss "teleport" | Cơ chế chống kẹt đổi vị trí tức thời, không có hiệu ứng | Gom về một hàm đổi vị trí có VFX; boss nhảy có animation; quái kẹt cho chết thay vì gửi về spawn | Trung bình |
| 4 | AI ngu: chỉ đánh lại khi bị chém | Đa số quái chỉ nhắm Fortress; commander chỉ thành mục tiêu khi khiêu khích | Theo luật 70/30 đã chốt: tung xúc xắc lúc phát hiện và lúc bị đánh, đuổi tối đa 10s rồi khóa | Trung bình |

Đề xuất thứ tự làm: **1 → 2 → 4 → 3**. Mục 1 chỉ là sửa số nên làm được ngay. Mục 2 nên xong trước mục 4, vì khi quái chủ động đánh commander nhiều hơn thì hitbox phải công bằng trước.

---

## 1. Máu quái & boss

### Hiện trạng (số thật trong game)

Commander: 100 HP, kiếm 20 dmg, nhịp 0.45s, nhát 3 ×1.5 → khoảng **45–50 DPS** nếu chém liên tục.

| Mục tiêu | Wave | HP | Ghi chú |
| :--- | :-: | :-: | :--- |
| Grunt | 5 | 40 × 1.368 ≈ **55** | 3 nhát kiếm là chết |
| Archer | 5 | 30 × 1.368 ≈ **41** | 2 nhát |
| Bulwark (boss) | 5 | (900 + 700) × 1.368 ≈ **2189** | Gấp **~40 lần** grunt, khoảng 45s chém liên tục |

Hệ số lấy từ `data/waves/wave_script.tres` (`hp_mult`). Boss tính HP ở `common/boss_data.gd:200` (`get_scaled_hp(hp_mult)`), dùng **cùng** `hp_mult` với quái thường.

**Kết luận:** quái thường ở đầu game chết quá nhanh, còn boss đầu thì quá trâu so với lượng tower người chơi có lúc đó.

### Giải pháp

**1a. Đường scale riêng cho boss**
- Thêm cột `boss_hp_mult` theo wave trong `balance.xlsx`, sinh ra `WaveScript` (hoặc `ScaleConfig`), và `BossData.get_scaled_hp()` đọc cột này thay vì `hp_mult`.
- Boss wave 5 khoảng **×0.6 so với hiện tại** (≈ 1300 HP: giáp ~740, lõi ~570). Các boss sau giữ gần đường cũ.
- Mục tiêu: người chơi trung bình (commander + 2–3 tower) hạ boss wave 5 trong **30–40s**.
- Cách rẻ hơn nếu không muốn thêm cột: giảm `armor_hp` / `core_hp` của Bulwark trong bảng. Nhược điểm là Bulwark xuất hiện lại ở wave 15 và 25 cũng bị yếu theo.

**1b. Tăng nhẹ HP quái nhẹ**

| Quái | `base_hp` cũ | Đề xuất | Wave 5 (số nhát kiếm) |
| :--- | :-: | :-: | :-: |
| Grunt | 40 | 55 | 75 HP (4 nhát) |
| Archer | 30 | 40 | 55 HP (3 nhát) |
| Assassin | 25 | 32 | |
| Sniper | 24 | 30 | |

Kiểm tra lại gold/kill sau khi tăng, vì quái lâu chết hơn thì tower DPS cũng phải đủ.

### File đụng tới
`balance/balance.xlsx`, `tools/balance/generate.py` (nếu thêm cột), `common/wave_script.gd`, `common/boss_data.gd`.

---

## 2. Hitbox đòn cận chiến

### Hiện trạng
Ở `entities/enemy/enemy.gd`, `_execute_melee_strike()`:

```gdscript
var diff := _get_attack_point(current_target) - global_position
var max_reach := (data.attack_range if data else 1.5) + 0.6
if dist > max_reach:
    return
current_target.take_damage(info)
```

- **Không kiểm tra hướng.** Quái đang quay lưng hoặc mình đã lách sang bên vẫn dính.
- **Đo tới tâm commander** (commander không có melee slot, nên `_get_attack_point()` trả về `global_position`), cộng dư **0.6m**. Grunt `attack_range = 1.5` → trúng trong **2.1m** tính từ tâm.
- Windup cố định **0.4s cho mọi loại quái** (`GameConfig.enemy_windup_time`). Trong lúc windup, quái vẫn xoay theo mình (`lerp_angle(..., 0.2)` trong state ATTACK), nên chạy vòng sang bên cũng không thoát.
- Damage tính ở khoảnh khắc hết windup. Dash có i-frame 0.3s, nhưng dash xong mà vẫn còn trong tầm là vẫn dính. Đây cũng là lý do người chơi thấy **dash vô nghĩa**.

### Giải pháp

**2a. Kiểm tra cung đánh**
- Thêm field `attack_arc_deg` vào `EnemyData` (mặc định 100°; brute 120°; assassin 80°).
- Khi mục tiêu là commander: chỉ gây damage nếu góc giữa hướng mặt của quái và hướng tới commander ≤ `attack_arc_deg / 2`.
- Tower, Barricade, Fortress giữ nguyên logic cũ (đứng ở melee slot, không cần kiểm tra cung).

**2b. Đo tới mép hitbox, bỏ khoản dư**
- Trúng khi khoảng cách tới tâm − bán kính capsule commander (0.4) ≤ `attack_range`. Bỏ khoản +0.6.
- Grunt: từ 2.1m xuống **1.9m** tính từ tâm, khớp hơn với độ dài vũ khí trên model.
- **Phải sửa cả `_melee_reach()`** (`enemy.gd:2024`). Hàm này cũng cộng 0.6 và được dùng để quyết định có vung đòn hay không: trong CHASE (đứng kẹt mà mục tiêu trong tầm thì đánh) và trong ATTACK (hết hồi đòn, mục tiêu còn trong tầm thì vung tiếp). Nếu chỉ bỏ 0.6 trong `_execute_melee_strike()` thì hai chỗ lệch nhau: quái vung đòn ở khoảng cách mà đòn không bao giờ trúng.
- Cách làm: `_execute_melee_strike()` và `_melee_reach()` dùng chung một hàm tính tầm (ví dụ `_in_melee_reach(target) -> bool`), để quyết định vung đòn và kiểm đòn trúng luôn khớp nhau.

**2c. Khóa xoay cuối windup**
- Trong 40% cuối windup, quái ngừng xoay theo mục tiêu. Mình đọc được đòn và lách sang bên là thoát.

**2d. Windup riêng từng loại + báo hiệu**
- Thêm field `attack_windup` vào `EnemyData`. Bằng 0 thì dùng `GameConfig.enemy_windup_time` như cũ.
- Gợi ý: grunt 0.35s, assassin 0.3s, brute 0.7s.
- Đòn ≥ 0.6s có báo hiệu: vũ khí lóe sáng hoặc vòng đỏ dưới chân (tái dùng `EventBus.telegraph_started` đang có cho Suicide Squad).

**2e. Công cụ debug**
- Một phím tắt bật vẽ cung và tầm đánh của quái, để chỉnh số khớp với animation thay vì đoán.

### File đụng tới
`common/enemy_data.gd`, `entities/enemy/enemy.gd` (`_execute_melee_strike`, `_melee_reach`, state CHASE và ATTACK), bảng balance.

### Kiểm thử
- Đứng sau lưng quái cận chiến lúc nó hết windup → không mất máu.
- Dash ngang lúc brute vung đòn → không mất máu.
- Quái đánh tower và Fortress vẫn bình thường (không bị cung đánh chặn).
- Không có lần nào quái vung đòn mà mục tiêu nằm ngoài tầm trúng (đứng ở mép tầm, xem quái có vung hụt liên tục không).

---

## 3. Quái & boss "teleport"

### Hiện trạng
Đây không phải bug mà là cơ chế chống kẹt, nhưng mọi lần đổi vị trí đều **tức thời, không có hiệu ứng**, nên người chơi thấy như bug.

| Nguồn | Vị trí | Khi nào | Đi đâu |
| :--- | :--- | :--- | :--- |
| `recycle()` | `enemy.gd` | Kẹt lâu (thang kẹt bậc 3), tối đa `recycle_max = 2` lần, sau đó bị xóa | Một điểm ngẫu nhiên trong vùng spawn |
| `_check_fall()` | `enemy.gd` | Rơi xuống dưới `FALL_HEIGHT` | Điểm navmesh lùi 1m; rơi lần 2 thì `recycle()` |
| `_snap_to_navmesh()` | `enemy.gd` | Sau khi bị đẩy lùi văng khỏi navmesh | Điểm navmesh gần nhất |
| `_resolve_stuck_tier_3()` | `boss_enemy.gd` | Boss kẹt 15s (`boss_stuck_time` + 2 × `boss_stuck_step_time`) | Nhảy 6m (`boss_hop_radius`) về phía mục tiêu |

### Giải pháp

**3a. Một hàm đổi vị trí duy nhất có hiệu ứng**
- Gom mọi lần gán `global_position` ở trên vào `_relocate(pos: Vector3, reason: StringName)`.
- Hiệu ứng: khói hoặc bụi ở chỗ cũ, model mờ đi trong 0.2s, hiện lại ở chỗ mới.
- Với `_snap_to_navmesh()` khi lệch dưới 1m: trượt qua vài frame thay vì nhảy.

**3b. Boss nhảy thật**
- Bậc 3 của boss: thay gán vị trí bằng một cú nhảy có animation (tween parabol 0.5s), tiếp đất có rung camera và bụi. Người chơi thấy là "boss nhảy qua chướng ngại", đọc như hành vi cố ý.

**3c. Quái kẹt thì cho chết thay vì gửi về spawn**
- Quái bị gửi về spawn là thứ người chơi thấy rõ nhất ("nó biến mất rồi xuất hiện ở đầu map"), lại làm wave kéo dài.
- Đề xuất `recycle_max = 0`: kẹt là bị xóa luôn qua `cull(&"STUCK")` kèm hiệu ứng chìm xuống đất. Wave đếm như đã xong, không có gold.
- Nếu team muốn giữ recycle: dùng hiệu ứng chìm xuống ở chỗ cũ và trồi lên ở spawn.

**3d. Sửa gốc: chỗ nào hay kẹt**
- `EventBus.stuck_event_logged` đã ghi lại vị trí mỗi lần kẹt. Lấy log từ vài lượt playtest, gom các điểm hay kẹt, sửa navmesh hoặc vật cản ở đó. Đây là cách giảm teleport tận gốc.

### File đụng tới
`entities/enemy/enemy.gd`, `entities/enemy/boss_enemy.gd`, `autoload/game_config.gd` (`recycle_max`), một scene VFX nhỏ.

---

## 4. Logic chọn mục tiêu của quái

### Hiện trạng
- Chỉ **archer, sniper** có `target_rules` gồm `PLAYER`. **Brute** chỉ nhắm `FORTRESS`. Mọi quái còn lại (grunt, knight, assassin, rider, captain, undead, suicide squad) **không có `target_rules`**, nên `_find_default_target()` → chỉ nhắm Fortress.
- Commander chỉ thành mục tiêu khi:
  - bị commander đánh trúng (`provoked_by_player`, trong `aggro_range` 10m, kéo dài `aggro_duration` 4s), hoặc
  - bị Battle Cry khiêu khích.
- Kết quả: đi ngang qua bầy quái không con nào để ý; chém một nhát thì cả đám quay lại; 4s sau lại bỏ đi. Đúng câu "thà ngu có kế hoạch".

### Giải pháp: theo luật 70/30

Phần này đi theo tài liệu thiết kế **"Quân nhắm mục tiêu: luật 70/30"** (đã chốt), không đề xuất riêng. Luật đó thay khiêu khích 4s bằng một máy trạng thái nhỏ, và giải quyết thẳng feedback "chỉ khi chém nó mới chém mình":

| Feedback | Luật 70/30 xử lý thế nào |
| :--- | :--- |
| Đi ngang bầy quái không con nào để ý | Hero vào `aggro_range` thì mỗi quân tung xúc xắc: **70% đuổi Hero**, 30% tiếp tục tiến thành. |
| Chém một nhát là cả đám quay lại | Bị Hero đánh trúng chỉ có **30%** chuyển sang đuổi, hai lần tung cách nhau ít nhất 2s. |
| Bị đánh xong 4s lại bỏ đi, hành vi thất thường | Đuổi tối đa **10s**, sau đó **khóa** (không tung lại) tới khi Hero ra khỏi tầm. Hero không kéo được cả bầy đi mãi. |
| Quái không có vai rõ | Assassin, Suicide Squad bỏ qua Hero, chỉ đánh thành. Brute lao gấp đôi từ lúc spawn. Archer, Sniper bắn tower WALL trước thành. |

Battle Cry vẫn là cách chắc chắn để gom quân: kéo mọi quân thường trong tầm, kể cả quân đang khóa và quân bỏ qua Hero.

Chi tiết quy tắc, số khởi điểm, file bị ảnh hưởng và tiêu chí xong nằm trong tài liệu 70/30.

### Liên quan tới các mục khác trong file này
- **Mục 2 (hitbox) nên xong trước hoặc cùng lúc.** Với 70/30, phần lớn quân sẽ chủ động đánh Hero, nên đòn trúng phải công bằng (có cung đánh, tầm khớp với `_melee_reach()`), nếu không thì cảm giác "bluetooth" còn nặng hơn.
- **Mục 3 (teleport):** quân đang đuổi Hero dễ bị kéo ra khỏi lane và kẹt hơn, nên thang xử lý kẹt và hiệu ứng đổi vị trí càng cần làm.

---

## Câu hỏi cần team chốt
1. Boss wave 5: thêm cột `boss_hp_mult` riêng hay chỉ hạ HP Bulwark?
2. Quái kẹt: xóa luôn (`recycle_max = 0`) hay giữ gửi về spawn kèm hiệu ứng?
