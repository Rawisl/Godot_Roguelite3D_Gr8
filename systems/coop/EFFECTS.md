# Cho máy người chơi thấy hiệu ứng

## Nguyên tắc

Server không vẽ gì. Thứ gì server không nói thì người chơi không thấy. Thêm hay sửa hiệu ứng, động tác, tiếng của quái hay boss thì làm luôn phần co-op trong cùng PR. Thêm quái mới vào map: thêm scene vào `CoopProtocol.UNIT_SCENES`.

## Chọn cách khai báo

| Loại | Làm gì | Ví dụ |
| --- | --- | --- |
| Hiệu ứng vẽ bằng hàm `static` | Dòng đầu gọi `CoopMode.echo(&"<tên>", &"<hàm>", [<đủ tham số>])`, thêm file vào `CoopScenery.ECHOED` | `dragon_sear.gd` |
| Hiệu ứng đó còn hàm nối thêm, còn sửa về sau, hoặc boss giữ để hủy | Thêm `CoopMode.track(vật)` trước `return`; dòng đầu mỗi hàm sửa gọi `CoopMode.refine(self, &"<hàm>", [...])`. Hàm gọi mỗi tick thêm vào `REFINED_EACH_TICK` | `abyss_rupture.gd` |
| Vật tự dựng từ biến trong `_ready` | Thêm file vào `CoopThings.BY_FIELDS` | `frost_shard.gd` |
| Vật dựng bằng một hàm | Dòng đầu hàm gọi `CoopMode.repeat(self, &"<hàm>", [...])`, thêm file vào `CoopThings.BY_CALLS` | `rite_ring.gd` |
| Vật dựng bằng hàm, đứng lâu trên sân và đụng tới người chơi | Như dòng trên, thêm vào `CoopThings.STANDING`, vật có `age()` và `catch_up()`. Người vào sau và người nối lại nhận một gói `things_standing` | `demon_gate.gd`, `stone_mound.gd` |
| Vật đổi hình liên tục theo server | `pack()`, `follow()`, thêm file vào `CoopThings.BY_STATE` | `dragon_links.gd` |
| Động tác, giọng, hiệu ứng treo lên boss rồi chỉnh tiếp | Dòng đầu gọi `CoopMode.act_out(self, &"<hàm>", [...])`, thêm tên vào `CoopScenery.LIMB_CALLS`. Gọi mỗi tick thì thêm vào `EACH_TICK` (hàm phải có ít nhất một tham số) | `centipede_flair.gd` |
| Trạng thái riêng của quái | `pack()`, `follow()`, `roll_along()` | `skeletal_centipede.gd`, `dragon_egg.gd` |
| Vùng báo, rung, tiếng qua `EventBus` | Thêm tín hiệu vào `CoopRelay.SIGNALS` | `camera_kick_requested` |
| Chiêu boss Hỏa Ngục | Server chỉ gửi tên chiêu, máy người chơi diễn lại với `is_copy`. Rẽ nhánh theo kết quả thì `_came_to`, số ngẫu nhiên ảnh hưởng vị trí thì `_dice` | `boss_stage.gd` |
| Lá bị động của người chơi | Thêm một mục vào `CoopCards.CARDS`; hàm nào vẽ thì dòng đầu gọi `tell(&"<hàm>", [<đủ tham số>])`; thứ đang tích thì `pack_state()`, `follow_state()`; tiếng qua `sound()`, dấu khắc chế qua `counter_foe()`, nối `EventBus` trong `listen()` | `kill_streak_passive.gd` |
| Hiệu ứng của kiếm | Cáo đồng đội dùng đúng node của chỉ huy (`CoopAllySword`). Thứ suy được từ clip và vũ khí thì không gửi gì. Thứ đang tích thì thêm vào `CoopCards.SWORDS` (`state`), chủ đóng gói trong `Commander.shown_sword_rows`. Thứ nằm lại trên sân thì thêm `moves` và `lies`, chủ gọi `CoopMode.tell_card`. Chỗ nào đụng tới quân thì chặn bằng `SkillActor.is_shown_only`, tiếng thì qua `SkillActor.is_heard`. Số mới của kiếm (`get_param`) khai trong `SWORD_PARAMS` của runner | `dragon_swings.gd`, `burning_ground.gd` |
| Quân Ma Kiếm gọi lên | Chủ kể ai lên (`come` trong `CoopCards.SWORDS`) rồi vị trí 10 lần một giây (`CoopHostShare`, gói `HOST`); máy khác dựng bản chiếu `CoopHostCopies` với `HeroAlly` chỉ vẽ. Loại quân mới phải có trong `UNIT_SCENES` | `coop_host_copies.gd` |
| Nguy hiểm của thời tiết | Server chọn chỗ và lúc, tính sát thương lên quái, kể bằng `CoopMode.tell` (`BOLT`, `TORNADO`). Máy người chơi vẽ và tự xét chỉ huy của mình (`show_bolt`, `show_tornado`). Sương mù và hào quang trăng máu do từng máy tự tính | `weather_hazards.gd` |
| Đồ boss hang băng dựng quanh mình | Tạo bằng `CaveBoss.set_up()` | `cave_boss.gd` |
| Tác động lên người chơi (giữ, choáng, hút, mù) | Gọi hàm cùng tên trên tướng như chơi đơn; `CoopHeroProxy` chuyển sang máy người chơi | `coop_hero_proxy.gd` |
| Đòn trúng Fortress và trụ | Không phải khai báo gì: `CoopBlows` ở server gộp các đòn của quái và những lần thành rung, máy người chơi phát lại `damaged` và `jarred` để tự vẽ. Máu vẫn theo world state | `coop_blows.gd` |

Vật chém được (đống xương, đầu đóng băng, cầu tuyết, lưới nhện): máy người chơi gửi hướng vung kiếm (`Ask.SWING`), server xét có trúng không rồi báo mọi máy cùng cắt bản sao. Vật mới cần có `take_swing()` và `cut()`.

### Hình ở Hỏa Ngục và Điểm Tối

Thứ máy người chơi tự suy ra được thì không gửi thêm. Phần còn lại:

| Gói hay khóa | Server gửi khi nào | Máy người chơi làm gì |
| --- | --- | --- |
| `given` | Một con tự hiến, hay tế đàn sống hết wave | `show_given()`: chép hình cho tan vào tế đàn hay xuống đất, ẩn `Model` của bản sao |
| `taken` | Tế đàn sống nhận một con | `draw_in()`: vòng chữ bừng sáng, xác tan vào giữa |
| `hop` | Quái ra khỏi xe công thành | `SiegeDirector.show_hop()` |
| `wagons_due` (world state) | Mọi lần | Dựng và gỡ vòng báo xe cho khớp |
| `seals` (world state) | Mọi lần, máy người chơi chỉ đọc lần đầu | Đặt số Dark Seal; sau đó theo tín hiệu |

Một con chưa có mã thì không gửi gói về nó (`CoopMode.word_of_unit`). Server không tự vẽ cú nổ đèn hồn hay cột lửa dựng lại trụ: máy người chơi vẽ theo gói `lamp` và lúc trụ đứng lại, vẽ thêm lời `echo` của server thì thành hai lần.

Boss xoay, nghiêng, nhảy hay lặn bằng nút `Model` thì server tự gửi (`CoopServer._tell_bodies`), xích `chain_fx.gd` cũng vậy. Boss tạo clip trong lúc đánh thì khai báo `make_all_clips()`, vì clip gửi đi bằng số thứ tự.

Boss giữ người (Rết, Thiết Quyền): gọi `grab()`, `release_grab()` như chơi đơn. Server giữ vị trí người bị giữ, máy của họ đi theo và gửi mỗi lần bấm chém (`Ask.STRUGGLE`). Máy đó không xác nhận bị giữ trong khoảng một giây thì coi như đã thoát.

## Bẫy đã gặp

- Node tạo bằng code phải đặt `name`, không thì không chỉ tới được.
- `Callable`, vật liệu hay mesh tạo bằng code không gửi được; `INF` không gửi được qua `echo`.
- Quái vừa sinh chưa có mã trong tick đó: hoãn lời gọi bằng `call_deferred`.
- Hiệu ứng gọi từ hiệu ứng khác không gửi lần hai.
- Đặt thuộc tính sau khi gọi hàm thì người chơi không biết: đổi thành hàm có `refine`, hoặc đặt trước khi gọi.
- Bản sao không được làm ai bị thương: `BattleSide.foes` và `DemonStrike` trả về rỗng trên máy người chơi.
- Gọi `apply_*` lên bản sao (`net_link != null`) là gửi lên server như kỹ năng của người chơi. Trụ và vật của trụ phải chặn, không thì mỗi người chơi thêm một lần tác động của trụ.

## Cảnh dừng trận (boss ra sân, boss đổi thế trận)

Server đứng đúng bằng độ dài cảnh và không vẽ, không rung, không phát tiếng gì của cảnh: nó chỉ gửi `boss_break` (quái nào, bao lâu, điều đã định sẵn) rồi đặt boss vào đúng chỗ cảnh kết thúc. Máy người chơi tự quay cảnh như chơi đơn, nên hiệu ứng của cảnh không cần khai báo và server không được gửi chúng. Hiệu ứng mới trong cảnh chỉ cần chạy được ở chơi đơn. Cảnh đổi chỗ, hướng hay hình của boss thì phải có phần server làm được mà không quay (`finish_unseen`, và với Viêm Long là `plan`, `leave`).

## Khi nào tăng `VERSION`

Đổi gói tin, hoặc thêm, bớt, đổi thứ tự `UNIT_SCENES`, `ECHOED`, `BY_FIELDS`, `BY_CALLS`, `BY_STATE`, `SIGNALS`, `PROPS`, `WORN`, `CoopCards.CARDS`, `CoopCards.SWORDS` (chúng gửi đi bằng số thứ tự). Mỗi PR tăng một lần. Server và người chơi phải cùng `VERSION`.

## Kiểm lại

- `test_coop_effects_declared_runner`: chạy mỗi khi thêm hiệu ứng.
- `test_coop_boss_runner` (đòn boss), `test_coop_field_runner` (vật và hiệu ứng, `--fixed-fps 60`), `test_coop_protocol_runner`.
- Tự hỏi: thấy vùng báo chưa, thấy hình chưa, nghe tiếng chưa, chiêu bị cắt thì tắt chưa, người vào giữa trận thấy gì, có ai bị thương vì bản sao không.

## Chưa gửi

- Xoay ngực của boss hang lúc đứng nghỉ: chỉ vài độ, không thuộc chiêu nào.
- Chậm hình khi trúng: co-op không đổi tốc độ trận.
- Mảnh giáp bay ra khi sóng kiếm Phá Giáp Trảm phá khiên hay kết giới (`guard_shatter`): tín hiệu `enemy_guard_broken` chỉ phát trên server, người mang lá cũng không thấy.
- Ma Kiếm: mũi tên, đạn và hiệu ứng chiêu của quân gọi lên (kể cả boss) chỉ người cầm kiếm thấy; máy khác chỉ thấy động tác.
- Boss hang băng được gọi lại (Vực Thẳm, Cai Ngục, Tư Tế) xoay cả model khi ra đòn: máy khác không thấy phần xoay.
- Vũ Kiếm: tiếng của nó bám theo các thanh kiếm của một người, máy khác không nghe phần của đồng đội.
- Mặt đất đóng băng sau nhát cuối của Hàn Sương Trọng Kiếm (vẽ theo clip): người vào sau không thấy phần còn lại, nhiều nhất khoảng 2,5 giây.
