# Thiết kế: modifier wave dạng lá bài bẫy

Tài liệu này bổ sung plan luồng trận liền mạch (`core-update-rehearsal`) và thay phần modifier wave trong roadmap cũ. Chỗ nào lệch với roadmap cũ thì theo tài liệu này.

## 1. Mục đích

Thêm biến số cho nửa sau trận đấu mà không làm đứt nhịp: thỉnh thoảng một wave mang theo một "lá bài bẫy" làm quân của wave đó khó chơi hơn. Lá bẫy nằm chung trong bộ bài đợt quái (các lá loại quái) nên người chơi thấy ngay wave này có gì khác.

**Đạt khi:** người chơi nhìn lá bẫy là biết quân nào mang modifier và modifier làm gì; Hero vẫn là người xử lý quân mang modifier tốt nhất.

**Chưa đạt dù code chạy đúng:**
- Modifier áp lên quân của wave khác (wave cũ đang còn trên map bỗng nhanh hơn hoặc trâu hơn).
- Không nhận ra quân nào đang mang modifier.
- Armored làm trụ gần như vô dụng hoặc làm Hero khó kết liễu hơn trụ.

## 2. Hiện trạng (origin/main `a77fecc`)

- Chưa có modifier wave trong code.
- Quân nhận hệ số theo wave qua `apply_wave_scale` (`entities/enemy/enemy.gd`): `wave_hp_mult`, `wave_speed_mult`; tốc độ di chuyển nhân `speed_multiplier` và hệ số làm chậm.
- `take_damage` của quân nhận thông tin đòn đánh, trong đó có cờ đòn đến từ Commander (`is_from_commander()`), đang dùng cho vàng.
- Quân sinh ở `_spawn_enemy_at` (`systems/wave/wave_manager.gd`); EventBus có `wave_started(wave_index)` và `wave_preview_ready(wave_index, composition, is_boss)`.

## 3. Quyết định đã chốt

### 3.1. Lá bài bẫy
- Bộ bài đợt quái (`wave-card-deck`) gồm nhiều lá, mỗi lá là một loại quái của wave. Modifier là một **lá bài bẫy**, nằm chung trong bộ bài đó như thêm một lá.
- Khi wave bắt đầu mà wave đó dính modifier, lá bẫy được rút ra cùng các lá loại quái của wave, rồi nằm trong xấp bài trên HUD để xem lại.

### 3.2. Luật rút
- Chỉ từ **wave 21** trở đi (sau khi đã hạ boss wave 20).
- Mỗi wave thường có **10%** rút ra một lá bẫy; tỉ lệ cố định, không tăng theo wave. Mỗi wave tối đa 1 lá.
- **Wave boss không có lá bẫy.**
- Áp cho cả chế độ vô tận sau wave 30.

### 3.3. Danh sách modifier
| Lá bẫy | Tác dụng lên quân của wave đó |
| --- | --- |
| Swift | Tốc độ di chuyển +25% |
| Armored | Nhận ít hơn 20% sát thương từ trụ (và mọi nguồn không phải Hero); nhận ít hơn 10% sát thương từ Hero |

- Bỏ Horde. Fog chuyển sang thời tiết.

### 3.4. Phạm vi áp
- Chỉ áp lên **quân của wave rút được lá bẫy**: quân được gắn modifier lúc spawn và giữ tới khi chết. Hai wave chồng nhau thì mỗi nhóm quân mang modifier của wave mình.
- Quân mang modifier có dấu hiệu nhìn thấy được trên map (ví dụ viền hoặc hào quang theo màu lá bẫy).

## 4. Cách làm: gắn modifier lên từng quân lúc spawn

- Mỗi modifier là một Resource `.tres` trong `data/waves/` (id, tên qua `tr()`, icon lá bẫy, hệ số tốc độ, hệ số sát thương nhận từ trụ, hệ số sát thương nhận từ Hero). Tỉ lệ rút 10% và wave bắt đầu (21) nằm trong `GameConfig`.
- Lúc wave bắt đầu: rút theo RNG của wave (cùng run seed thì cùng kết quả). Trúng thì chọn một lá trong danh sách.
- Lúc spawn quân của wave đó: gắn modifier lên quân. Swift nhân vào hệ số tốc độ theo wave; Armored nhân vào sát thương nhận trong `take_damage`, chọn hệ số theo việc đòn có đến từ Commander hay không.
- Phần nhận biết nguồn đòn (Commander hay trụ) dùng chung với vàng last-hit trong plan core.
- Gửi thông tin lá bẫy kèm dữ liệu xem trước wave để bộ bài đợt quái rút lá bẫy.
- Không dùng bảng hệ số chung cho cả run; hệ số thời tiết làm riêng trong phần thời tiết.

## 5. Hiển thị

- **Lá bẫy:** cùng khung lá bài với các lá loại quái, viền và màu khác hẳn (dễ nhận ra là bẫy), có icon và một dòng tác dụng. Rút ra sau cùng, sau các lá loại quái, cùng luồng lật, trượt, bay vào xấp bài; không chặn thao tác trong trận.
- **Xấp bài trên HUD:** rê chuột vào xem lại các lá loại quái và lá bẫy của các wave đang có quân trên map.
- **Quân mang modifier:** dấu hiệu trên thân quân theo màu lá bẫy, đủ rõ ở cả góc nhìn từ trên xuống.
- Không dùng toast cho lá bẫy.

## 6. Để người làm tự quyết

- Màu, viền, icon của lá bẫy và dấu hiệu trên quân (màu ghi vào `art/palette.md`, đặt trong `art/materials/`).
- Cách chọn lá khi trúng (đều nhau hay có trọng số).
- Quân boss hoặc quân đặc biệt có miễn modifier hay không, theo luật miễn hiện có của boss.
- Lá bẫy nằm trong xấp bài tới khi nào (tới khi quân cuối của wave đó chết, hoặc giữ cả run).

## 7. Xong khi

- Runner kiểm: trước wave 21 không bao giờ rút; wave boss không bao giờ rút; tỉ lệ rút khoảng 10% trên nhiều seed; cùng seed cho cùng kết quả; quân của wave có lá bẫy mang modifier, quân của wave khác không; Swift tăng đúng 25% tốc độ; Armored giảm đúng 20% sát thương từ trụ và 10% từ Hero.
- Trong game thấy lá bẫy rút ra cùng các lá loại quái và quân mang modifier có dấu hiệu.
- Test hiện có của wave và quân vẫn pass.

## 8. Phụ thuộc

- Bộ bài đợt quái (`wave-card-deck`) cần thêm loại lá bẫy bên cạnh các lá loại quái.
- Nguồn đòn kết liễu dùng chung với vàng last-hit của plan core.
