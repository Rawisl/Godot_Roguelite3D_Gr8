# Thiết kế: modifier wave dạng thẻ nguyền rủa

Tài liệu này bổ sung plan luồng trận liền mạch (`core-update-rehearsal`) và thay phần modifier wave trong roadmap cũ. Chỗ nào lệch với roadmap cũ thì theo tài liệu này.

## 1. Mục đích

Thêm biến số cho nửa sau trận đấu mà không làm đứt nhịp: thỉnh thoảng một wave mang theo một "thẻ nguyền rủa" làm quân của wave đó khó chơi hơn. Thẻ nguyền rủa nằm chung trong bộ bài wave (các thẻ loại quái) nên người chơi thấy ngay wave này có gì khác.

**Đạt khi:** người chơi nhìn thẻ nguyền rủa là biết quân nào mang modifier và modifier làm gì; Hero vẫn là người xử lý quân mang modifier tốt nhất.

**Chưa đạt dù code chạy đúng:**
- Modifier áp lên quân của wave khác (wave cũ đang còn trên map bỗng nhanh hơn hoặc trâu hơn).
- Không nhận ra quân nào đang mang modifier.
- Bền bỉ làm trụ gần như vô dụng hoặc làm Hero khó kết liễu hơn trụ.

## 2. Hiện trạng (origin/main `a77fecc`)

- Chưa có modifier wave trong code.
- Quân nhận hệ số theo wave qua `apply_wave_scale` (`entities/enemy/enemy.gd`): `wave_hp_mult`, `wave_speed_mult`; tốc độ di chuyển nhân `speed_multiplier` và hệ số làm chậm.
- `take_damage` của quân nhận thông tin đòn đánh, trong đó có cờ đòn đến từ Commander (`is_from_commander()`), đang dùng cho vàng.
- Quân sinh ở `_spawn_enemy_at` (`systems/wave/wave_manager.gd`); EventBus có `wave_started(wave_index)` và `wave_preview_ready(wave_index, composition, is_boss)`.

## 3. Quyết định đã chốt

### 3.1. Thẻ nguyền rủa
- Bộ bài wave (`wave-card-deck`) gồm nhiều thẻ, mỗi thẻ là một loại quái của wave. Modifier là một **thẻ nguyền rủa**, nằm chung trong bộ bài đó như thêm một thẻ.
- Việc có dính modifier hay không được rút cùng lúc chốt thành phần và lối spawn của wave kế (wave w + 1 chốt khi wave w bắt đầu spawn; wave 1 chốt khi vào trận), bằng RNG của wave. Bộ bài vẫn chỉ lật thẻ khi wave đó bắt đầu: thẻ nguyền rủa được lật cùng các thẻ loại quái của wave, rồi nằm trong xấp bài trên HUD để xem lại, không báo trước.
- Thẻ nguyền rủa chỉ thuộc về wave đã rút ra nó, nên không gộp với thẻ nguyền rủa của wave khác (khác với thẻ loại quái, được gộp theo loại).
- Thẻ nguyền rủa rời xấp khi quân cuối cùng của wave đó chết (chốt 02/12).

### 3.2. Luật rút
- Chỉ từ **wave 21** trở đi (sau khi đã hạ boss wave 20).
- Mỗi wave thường có **10%** rút ra một thẻ nguyền rủa; tỉ lệ cố định, không tăng theo wave. Mỗi wave tối đa 1 thẻ.
- **Wave boss không có thẻ nguyền rủa.**
- Áp cho cả chế độ vô tận sau wave 30.

### 3.3. Danh sách modifier
| Thẻ nguyền rủa | Tên gốc | Tác dụng lên quân của wave đó |
| --- | --- | --- |
| Linh hoạt | Swift | Tốc độ di chuyển +25% |
| Bền bỉ | Armored | Nhận ít hơn 20% sát thương từ trụ (và mọi nguồn không phải Hero); nhận ít hơn 10% sát thương từ Hero |

- Tên hiển thị trong game là tên tiếng Việt ở cột đầu; id trong dữ liệu giữ `swift`, `armored`.
- Bỏ Horde. Fog chuyển sang thời tiết.

### 3.4. Phạm vi áp
- Chỉ áp lên **quân của wave rút được thẻ nguyền rủa**: quân được gắn modifier lúc spawn và giữ tới khi chết. Hai wave chồng nhau thì mỗi nhóm quân mang modifier của wave mình.
- Quân mang modifier có dấu hiệu nhìn thấy được trên map: hào quang dưới chân hoặc icon trên đầu, theo màu thẻ nguyền rủa (chốt 03/12). Không dùng viền, vì viền dành cho quân tồn đọng của wave cũ (`design_core_update_rehearsal.md`, mục 3.1a); một quân có thể vừa mang modifier vừa bị viền.
- Quân boss và quân hộ tống không bao giờ mang modifier, vì wave boss không rút thẻ nguyền rủa.

## 4. Cách làm: gắn modifier lên từng quân lúc spawn

- Mỗi modifier là một Resource `.tres` trong `data/waves/` (id, tên qua `tr()`, icon thẻ, hệ số tốc độ, hệ số sát thương nhận từ trụ, hệ số sát thương nhận từ Hero). Tỉ lệ rút `curse_chance` = 10% và wave bắt đầu `curse_min_wave` = 21 nằm trong `GameConfig`.
- Lúc chốt wave kế (cùng chỗ chốt thành phần và lối spawn): rút theo RNG của wave (cùng run seed thì cùng kết quả). Trúng thì chọn một thẻ trong danh sách, hai thẻ có cơ hội bằng nhau.
- Lúc spawn quân của wave đó: gắn modifier lên quân, cùng chỗ gắn nhãn wave của quân (plan core mục 3.1a). Linh hoạt nhân vào hệ số tốc độ theo wave; Bền bỉ nhân vào sát thương nhận trong `take_damage`, chọn hệ số theo việc đòn có đến từ Commander hay không.
- Phần nhận biết nguồn đòn (Commander hay trụ) dùng chung với vàng last-hit trong plan core.
- Gửi thông tin thẻ nguyền rủa kèm dữ liệu xem trước wave để bộ bài wave rút thẻ.
- Không dùng bảng hệ số chung cho cả run. Chỉ số thời tiết nằm ở `weather/design_weather.md`; tốc độ của quân nhân cả hệ số thẻ nguyền rủa lẫn hệ số thời tiết.

## 5. Hiển thị

- **Thẻ nguyền rủa:** cùng kích thước khung thẻ với các thẻ loại quái nhưng khung tím, có chip "Thẻ nguyền rủa", icon và một dòng tác dụng (mockup: "Tốc độ +25%" và "Trụ −20% · Hero −10%"); trong xấp bài ghi thêm wave của thẻ. Rút ra sau cùng, sau các thẻ loại quái, cùng luồng lật, trượt, bay vào xấp bài; không chặn thao tác trong trận. Mockup: tab "Bộ bài wave" trong `docs/update1/hud-rework/mockup_preview/hud_before_after_mockup.html` (có nút rút wave có Linh hoạt / Bền bỉ).
- **Xấp bài trên HUD:** rê chuột vào xem lại các thẻ loại quái và thẻ nguyền rủa của các wave đang có quân trên map.
- **Quân mang modifier:** hào quang dưới chân hoặc icon trên đầu theo màu thẻ nguyền rủa, đủ rõ ở cả góc nhìn từ trên xuống và vẫn phân biệt được khi quân đó đang bị viền tồn đọng. Màn hình có thể có tới 70 quân, nên hiệu ứng phải giữ được từ 50 fps trở lên.
- Không dùng toast cho thẻ nguyền rủa.

## 6. Để người làm tự quyết

- Màu, viền, icon của thẻ nguyền rủa; chọn hào quang hay icon cho dấu hiệu trên quân (màu ghi vào `art/palette.md`, đặt trong `art/materials/`). Mockup dùng icon khiên của game cho Bền bỉ và hai mũi tên nhanh vẽ tạm cho Linh hoạt.

## 7. Xong khi

- Runner kiểm: trước wave 21 không bao giờ rút; wave boss không bao giờ rút; tỉ lệ rút khoảng 10% trên nhiều seed; cùng seed cho cùng kết quả; quân của wave có thẻ nguyền rủa mang modifier, quân của wave khác không; Linh hoạt tăng đúng 25% tốc độ; Bền bỉ giảm đúng 20% sát thương từ trụ và 10% từ Hero.
- Trong game thấy thẻ nguyền rủa rút ra cùng các thẻ loại quái và quân mang modifier có dấu hiệu.
- Test hiện có của wave và quân vẫn pass.

## 8. Phụ thuộc

- Bộ bài wave (`wave-card-deck`) cần thêm loại thẻ nguyền rủa bên cạnh các thẻ loại quái (không gộp).
- Nguồn đòn kết liễu dùng chung với vàng last-hit của plan core.
