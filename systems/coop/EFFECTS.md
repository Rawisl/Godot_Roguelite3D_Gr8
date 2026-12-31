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
| Vật đổi hình liên tục theo server | `pack()`, `follow()`, thêm file vào `CoopThings.BY_STATE` | `dragon_links.gd` |
| Động tác, giọng, hiệu ứng treo lên boss rồi chỉnh tiếp | Dòng đầu gọi `CoopMode.act_out(self, &"<hàm>", [...])`, thêm tên vào `CoopScenery.LIMB_CALLS`. Gọi mỗi tick thì thêm vào `EACH_TICK` (hàm phải có ít nhất một tham số) | `centipede_flair.gd` |
| Trạng thái riêng của quái | `pack()`, `follow()`, `roll_along()` | `skeletal_centipede.gd`, `dragon_egg.gd` |
| Vùng báo, rung, tiếng qua `EventBus` | Thêm tín hiệu vào `CoopRelay.SIGNALS` | `camera_kick_requested` |
| Chiêu boss Hỏa Ngục | Server chỉ gửi tên chiêu, máy người chơi diễn lại với `is_copy`. Rẽ nhánh theo kết quả thì `_came_to`, số ngẫu nhiên ảnh hưởng vị trí thì `_dice` | `boss_stage.gd` |
| Lá bị động của người chơi | Thêm một mục vào `CoopCards.CARDS`; hàm nào vẽ thì dòng đầu gọi `tell(&"<hàm>", [<đủ tham số>])`; thứ đang tích thì `pack_state()`, `follow_state()`; tiếng qua `sound()`, dấu khắc chế qua `counter_foe()`, nối `EventBus` trong `listen()` | `kill_streak_passive.gd` |
| Đồ boss hang băng dựng quanh mình | Tạo bằng `CaveBoss.set_up()` | `cave_boss.gd` |
| Tác động lên người chơi (giữ, choáng, hút, mù) | Gọi hàm cùng tên trên tướng như chơi đơn; `CoopHeroProxy` chuyển sang máy người chơi | `coop_hero_proxy.gd` |

Vật chém được (đống xương, đầu đóng băng, cầu tuyết, lưới nhện): máy người chơi gửi hướng vung kiếm (`Ask.SWING`), server xét có trúng không rồi báo mọi máy cùng cắt bản sao. Vật mới cần có `take_swing()` và `cut()`.

Boss xoay, nghiêng, nhảy hay lặn bằng nút `Model` thì server tự gửi (`CoopServer._tell_bodies`), xích `chain_fx.gd` cũng vậy. Boss tạo clip trong lúc đánh thì khai báo `make_all_clips()`, vì clip gửi đi bằng số thứ tự.

Boss giữ người (Rết, Thiết Quyền): gọi `grab()`, `release_grab()` như chơi đơn. Server giữ vị trí người bị giữ, máy của họ đi theo và gửi mỗi lần bấm chém (`Ask.STRUGGLE`). Máy đó không xác nhận bị giữ trong khoảng một giây thì coi như đã thoát.

## Bẫy đã gặp

- Node tạo bằng code phải đặt `name`, không thì không chỉ tới được.
- `Callable`, vật liệu hay mesh tạo bằng code không gửi được; `INF` không gửi được qua `echo`.
- Quái vừa sinh chưa có mã trong tick đó: hoãn lời gọi bằng `call_deferred`.
- Hiệu ứng gọi từ hiệu ứng khác không gửi lần hai.
- Đặt thuộc tính sau khi gọi hàm thì người chơi không biết: đổi thành hàm có `refine`, hoặc đặt trước khi gọi.
- Bản sao không được làm ai bị thương: `BattleSide.foes` và `DemonStrike` trả về rỗng trên máy người chơi.

## Khi nào tăng `VERSION`

Đổi gói tin, hoặc thêm, bớt, đổi thứ tự `UNIT_SCENES`, `ECHOED`, `BY_FIELDS`, `BY_CALLS`, `BY_STATE`, `SIGNALS`, `PROPS`, `WORN`, `CoopCards.CARDS` (chúng gửi đi bằng số thứ tự). Mỗi PR tăng một lần. Server và người chơi phải cùng `VERSION`.

## Kiểm lại

- `test_coop_effects_declared_runner`: chạy mỗi khi thêm hiệu ứng.
- `test_coop_boss_runner` (đòn boss), `test_coop_field_runner` (vật và hiệu ứng, `--fixed-fps 60`), `test_coop_protocol_runner`.
- Tự hỏi: thấy vùng báo chưa, thấy hình chưa, nghe tiếng chưa, chiêu bị cắt thì tắt chưa, người vào giữa trận thấy gì, có ai bị thương vì bản sao không.

## Chưa gửi

- Xoay ngực của boss hang lúc đứng nghỉ: chỉ vài độ, không thuộc chiêu nào.
- Cổng và ụ đá của quái tinh anh (`demon_gate.gd`, `stone_mound.gd`): chưa làm.
- Cảnh vỡ giáp và chậm hình khi trúng: co-op không dừng trận.
- Mảnh giáp bay ra khi sóng kiếm Phá Giáp Trảm phá khiên hay kết giới (`guard_shatter`): tín hiệu `enemy_guard_broken` chỉ phát trên server, người mang lá cũng không thấy.
- Kiếm của đồng đội dùng đúng `SwordFx` như chỉ huy, suy từ clip và vũ khí đang cầm, nhưng những thứ gắn với đòn đánh thì chưa: rồng, sóng sét của nhát nện, mây giông, cột sét, tia sét lúc đổi dạng và sét quanh người khi đang tích (Lôi Kiếm); đất cháy sau nhát cuối (Xích Tiêu Kiếm); khối băng bọc quân bị đóng băng (Hàn Sương Trọng Kiếm); các cơn lốc (Song Đao); quân được gọi lên hay đổi phe (Ma Kiếm).
- Tiếng chiêu chém của đồng đội vẫn theo kiếm của người đang xem (`audio/skill_sfx.gd` hỏi chỉ huy của máy này).
