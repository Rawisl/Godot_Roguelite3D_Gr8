# Hiệu ứng trạng thái: Slow, Stun và chậm bắn trụ

## Tóm tắt
Tài liệu thiết kế cho hiệu ứng trạng thái trong run: gom Slow, Stun và chậm bắn trụ vào một component nhỏ dùng chung, thêm icon trạng thái trên HUD. Số liệu lấy từ SRS (3.5.7, 3.7.3), không đặt số mới. Chưa đưa vào Godot.

## Nội dung chính
- Một component hiệu ứng nhỏ: mỗi hiệu ứng có id, cường độ, thời lượng, luật làm mới (không cộng dồn) và thời gian miễn sau khi kết thúc (chỉ Stun). Mỗi chủ thể chỉ đăng ký hiệu ứng nó nhận, không phải ma trận đầy đủ.
- Commander nhận Slow (−40%, tối đa 3 s) và Stun (tối đa 1.5 s rồi miễn 3 s).
- Tower nhận một hiệu ứng: giảm tốc bắn 30% trong 5 s, từ Sniper; chỉ Tháp cung và Tháp pháo bị chậm bắn, Barricade và Trạm hồi phục chỉ mất HP.
- **Không làm quân Debuffer trong Update 1** (chốt 03/12): Debuffer giữ mức [Should]. Nguồn chậm bắn trụ chuyển sang Sniper, quân đã có.
- **Không có Weaken trong Update 1:** Weaken chỉ có nguồn là Debuffer, nên chưa làm. Sniper không gây Weaken.
- Tín hiệu EventBus để HUD hiện icon trạng thái.
- Làm theo hai bước, không cần quân mới hay art quân.

## Hiện tại (đã kiểm trong code)
- `Enemy.apply_slow` và `apply_burn` (`entities/enemy/enemy.gd`, quanh dòng 1064 và 1082) chạy tốt cho Frost và Burn, kể cả boss. `apply_slow` ghi đè `slow_pct` khi trúng lại, nên nguồn yếu có thể đè nguồn mạnh.
- Commander chỉ có Stun: `apply_stun` (`entities/commander/commander.gd`, dòng 1170), giới hạn bởi `max_stun_duration` (1.5) và `stun_immunity_duration` (3) trong `CharacterStats`. Chỉ Bulwark Stomp gọi nó. Slow của Commander chưa có.
- Commander đã có `StatBlock` (`get_stat(&"move_speed")`, `get_mul_total(&"sword_damage")`). Chưa đọc `common/stat_block.gd` để biết có hỗ trợ modifier có thời hạn không.
- Tower đặt hồi bắn bằng `_cooldown = 1.0 / _lv.fire_rate` (`entities/tower/tower.gd`, quanh dòng 362 và 367).
- Vũng độc của Centipede (`entities/enemy/poison_pool.gd`) chỉ trừ máu theo tick, chưa có hiệu ứng trạng thái.
- Sniper là quân tầm xa, tầm lớn hơn tầm Arrow cấp 1, chọn mục tiêu như Archer: ưu tiên tower trước, rồi người chơi (chỉ Frontline), Barricade, Fortress. Theo kịch bản wave hiện tại, Sniper có ở wave 10, 15, 18, 19, 20, 22, 25, 27, 28.
- `hazard_trial_state.gd` (dòng 8) liệt kê các trường chép vào phòng Hazard Trial, trong đó có `is_stunned`, `_stun_timer`, `_stun_immunity_timer`.
- HUD: chưa có chỗ nào cho icon trạng thái.

## Ma trận chủ thể và hiệu ứng
| | Slow | Stun | Chậm bắn −30% |
| --- | --- | --- | --- |
| Quân | Có (Frost, đã chạy) | Không (AI-05, Brute miễn) | Không |
| Commander | −40%, 3 s | 1.5 s rồi miễn 3 s (đã có) | Không |
| Tháp cung, Tháp pháo | Không | Không | −30%, 5 s |
| Boss | Miễn (BOSS-01), trừ Frost theo WPN-05 | Miễn | Không |

## Component (đề xuất)
- Vị trí gợi ý: `common/status_effects.gd`, gắn như node con của chủ thể. Tên và chỗ đặt do người làm chốt.
- Chạy theo game time (tôn trọng tua x1/x2/x3 và Pause).
- **Không cộng dồn, chỉ làm mới.** Khi hai nguồn cùng hiệu ứng khác cường độ, giữ cường độ mạnh nhất; thời gian làm mới về thời lượng mới nếu nó lớn hơn thời gian còn lại; luôn kẹp ở tối đa của hiệu ứng.
- **Stun.** Giữ đúng luật hiện có: tối đa 1.5 s, hết rồi miễn 3 s. Cần test chốt thời điểm bắt đầu miễn (hiện chưa kiểm trong code).
- Dodge không xóa hiệu ứng (SRS 3.5.7). Trạm hồi phục cũng không xóa hiệu ứng (chốt 03/12).
- **Không refactor quân vội.** Giữ `Enemy.apply_slow` cho tới khi component ổn, vì Frost đang chạy và có test. Chỉ chuyển quân sang component ở bước sau nếu cần.
- Commander: nếu `StatBlock` hỗ trợ modifier có hạn thì Slow cắm vào đó; nếu không thì component trả hệ số để `commander.gd` nhân.
- Tower: component trả hệ số tốc bắn để nhân vào chỗ đặt `_cooldown`.
- **Ghép với thời tiết và thẻ nguyền rủa:** Commander chỉ nhận Slow từ vũng độc, còn thời tiết và thẻ nguyền rủa chỉ đổi chỉ số của quân và tầm trụ, nên Commander không cần sàn tốc độ. Tốc độ của quân nhân các hệ số Frost, thời tiết và thẻ nguyền rủa với nhau. Tầm trụ bị thời tiết giảm và tốc bắn bị Sniper giảm là hai hệ số riêng, cùng áp được.

## Nguồn hiệu ứng
| Bước | Nguồn | Hiệu ứng | Ghi chú |
| --- | --- | --- | --- |
| 1 | Bulwark Stomp (đã có) | Stun | Chuyển sang component, giữ nguyên số |
| 1 | Vũng độc Centipede | Slow lên Commander khi đứng trong vũng | Dùng `contains_point` có sẵn; làm mới theo tick. Là nguồn thử đầu tiên |
| 2 | Sniper bắn trúng tower | Chậm bắn tower 30%, 5 s | Cần component trên tower. Trúng lại chỉ làm mới thời gian. Chỉ Tháp cung và Tháp pháo bị chậm; Sniper bắn Commander, Barricade, Trạm hồi phục hay Fortress thì chỉ gây sát thương, không gây hiệu ứng |

## Hazard Trial
- Trong phòng chỉ có Commander (HZT-14) nên Sniper không có tower để gây chậm bắn; Sniper trong phòng bắn Commander như hiện tại, không gây hiệu ứng.
- Stun và Slow vẫn có tác dụng trong phòng và nằm trên bản sao chỉ số của Commander.
- Mọi timer mới (Slow) phải thêm vào danh sách trường chép ở `hazard_trial_state.gd`, nếu không hiệu ứng rò ra ngoài phòng hoặc mất khi rời.
- Thời tiết và chỉ số thời tiết tắt trong phòng (tài liệu weather); hiệu ứng từ quân thì giữ.

## HUD
- Tài liệu HUD chính (`docs/update1/hud-rework/design_main_hud_in_run.md`) chưa có chỗ cho icon trạng thái. Đề xuất một hàng icon nhỏ gần hai thanh HP, mỗi icon có lớp tối hình quạt đếm ngược như ô skill. Cần xác nhận vị trí trên màn 1920×1080 và kiểm chỗ trống giữa thanh HP và hàng Gold · Mithril.
- Cần 2 icon cho Commander (Slow, Stun). Tower bị chậm bắn hiện bằng một icon nhỏ hoặc hiệu ứng trên tower. Phần hình ảnh HUD nằm ở tài liệu riêng.
- Tín hiệu đề xuất: `status_effect_changed(target, effect_id, active, duration)` (tên và payload do người làm chốt, ghi vào mục 6.9 SRS).
- Không dùng toast cho trạng thái, theo hướng bớt toast của tài liệu HUD.

## Phần người khác
- HUD và vị trí icon, modifier wave: theo tài liệu HUD và tài liệu modifier wave.
- Thời tiết: `weather`, gồm cả chỉ số của từng kiểu.
- Sniper và EnemyData: sheet quân của bảng cân bằng (thêm tham số chậm bắn nếu cần).
- File của chủ module khác (commander, tower, enemy) cần tag chủ file khi sửa (CONTRIBUTING mục 2).

## Tùy chọn, làm sau
- Quân Debuffer (Slow hoặc Weaken lên Commander, chậm bắn tower), cùng Weaken của Commander. Chỉ số khởi điểm theo SRS 3.7.1: HP 35, damage 5, nhịp 2.0 s, tầm 9 m, tốc độ 2.8 m/s, cost 3. Khi làm cần: dòng trong sheet quân, vị trí trong kịch bản wave, model (tái dùng Archer đổi màu như cách Sniper làm), dòng "đặc điểm" trên lá bài bộ bài wave, icon Weaken.
- Thẻ stat "Kiên định" giảm thời lượng debuff. Có `data/skills/stat_cards.tres` và `systems/skill/stat_card_applier.gd`; chưa đọc kỹ để biết thêm thẻ chỉ là thêm dữ liệu hay phải sửa code.

## Xong khi
- Runner kiểm: thời lượng đúng và bị kẹp ở tối đa; hiệu ứng không cộng dồn, trúng lại chỉ làm mới; hai nguồn khác cường độ giữ mạnh nhất; Stun xong thì miễn đủ 3 s và Stun trong lúc miễn bị từ chối; Dodge và trạm hồi phục không xóa hiệu ứng.
- Sniper bắn trúng tower thì tower chậm bắn 30% trong 5 s; trúng lại chỉ làm mới; Sniper bắn mục tiêu khác không gây hiệu ứng.
- Vũng độc làm Commander chậm 40% khi đứng trong vũng và hết sau tối đa 3 s khi rời.
- Hiệu ứng không rò ra khỏi Hazard Trial.
- HUD hiện đúng icon và đếm ngược; test Frost, Burn, Stun hiện có vẫn pass.

## Ảnh hưởng SRS
- 3.5.7 và 2.7: nâng Slow lên [MVP]; ghi nguồn và luật giữ mạnh nhất. Weaken giữ nguyên mức hiện có.
- EN-19 (Sniper): thêm hiệu ứng chậm bắn khi trúng tower.
- 3.6.5: thêm hiệu ứng chậm bắn lên tower, nguồn là Sniper.
- Debuffer giữ [Should].
- 4.1.3 và HUD: icon trạng thái.
- 6.9: tín hiệu mới. 7.1: test mới.

## Cần chốt
- Vị trí icon trạng thái trên HUD mới.
