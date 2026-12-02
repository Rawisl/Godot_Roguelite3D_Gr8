# Hiệu ứng trạng thái: Slow, Stun, Weaken và Debuffer (bản đề xuất)

## Tóm tắt
Tài liệu thiết kế cho hiệu ứng trạng thái trong run: gom Slow, Stun, Weaken vào một component nhỏ dùng chung, thêm quân Debuffer và icon trạng thái trên HUD. Số liệu lấy từ SRS (3.5.7, 3.7.3), không đặt số mới. Chưa đưa vào Godot.

## Nội dung chính
- Một component hiệu ứng nhỏ: mỗi hiệu ứng có id, cường độ, thời lượng, luật làm mới (không cộng dồn) và thời gian miễn sau khi kết thúc (chỉ Stun). Mỗi chủ thể chỉ đăng ký hiệu ứng nó nhận, không phải ma trận đầy đủ.
- Commander nhận Slow (−40%, tối đa 3 s), Stun (tối đa 1.5 s rồi miễn 3 s) và Weaken (−25% sát thương gây ra, tối đa 5 s).
- Tower nhận một hiệu ứng: giảm tốc bắn 30% trong 5 s, từ Debuffer.
- Quân Debuffer mới (đang là [Should] trong SRS) gây các hiệu ứng trên.
- Tín hiệu EventBus để HUD hiện icon trạng thái.
- Làm theo ba bước, bước 1 không cần quân mới hay art quân.

## Hiện tại (đã kiểm trong code)
- `Enemy.apply_slow` và `apply_burn` (`entities/enemy/enemy.gd`, quanh dòng 1064 và 1082) chạy tốt cho Frost và Burn, kể cả boss. `apply_slow` ghi đè `slow_pct` khi trúng lại, nên nguồn yếu có thể đè nguồn mạnh.
- Commander chỉ có Stun: `apply_stun` (`entities/commander/commander.gd`, dòng 1170), giới hạn bởi `max_stun_duration` (1.5) và `stun_immunity_duration` (3) trong `CharacterStats`. Chỉ Bulwark Stomp gọi nó. Slow và Weaken của Commander chưa có.
- Commander đã có `StatBlock` (`get_stat(&"move_speed")`, `get_mul_total(&"sword_damage")`). Chưa đọc `common/stat_block.gd` để biết có hỗ trợ modifier có thời hạn không.
- Tower đặt hồi bắn bằng `_cooldown = 1.0 / _lv.fire_rate` (`entities/tower/tower.gd`, quanh dòng 362 và 367).
- Vũng độc của Centipede (`entities/enemy/poison_pool.gd`) chỉ trừ máu theo tick, chưa có hiệu ứng trạng thái.
- 10 loại quân hiện có, chưa có Healer, Debuffer, Shaman.
- `hazard_trial_state.gd` (dòng 8) liệt kê các trường chép vào phòng Hazard Trial, trong đó có `is_stunned`, `_stun_timer`, `_stun_immunity_timer`.
- HUD: chưa có chỗ nào cho icon trạng thái.

## Ma trận chủ thể và hiệu ứng
| | Slow | Stun | Weaken | Chậm bắn −30% |
| --- | --- | --- | --- | --- |
| Quân | Có (Frost, đã chạy) | Không (AI-05, Brute miễn) | Không | Không |
| Commander | −40%, 3 s | 1.5 s rồi miễn 3 s (đã có) | −25% sát thương, 5 s | Không |
| Tower | Không | Không | Không | −30%, 5 s |
| Boss | Miễn (BOSS-01), trừ Frost theo WPN-05 | Miễn | Miễn | Không |

## Component (đề xuất)
- Vị trí gợi ý: `common/status_effects.gd`, gắn như node con của chủ thể. Tên và chỗ đặt do người làm chốt.
- Chạy theo game time (tôn trọng tua x1/x2/x3 và Pause).
- **Không cộng dồn, chỉ làm mới.** Khi hai nguồn cùng hiệu ứng khác cường độ, giữ cường độ mạnh nhất; thời gian làm mới về thời lượng mới nếu nó lớn hơn thời gian còn lại; luôn kẹp ở tối đa của hiệu ứng.
- **Stun.** Giữ đúng luật hiện có: tối đa 1.5 s, hết rồi miễn 3 s. Cần test chốt thời điểm bắt đầu miễn (hiện chưa kiểm trong code).
- Dodge không xóa hiệu ứng (SRS 3.5.7).
- **Không refactor quân vội.** Giữ `Enemy.apply_slow` cho tới khi component ổn, vì Frost đang chạy và có test. Chỉ chuyển quân sang component ở bước sau nếu cần.
- Commander: nếu `StatBlock` hỗ trợ modifier có hạn thì Slow và Weaken cắm vào đó; nếu không thì component trả hệ số để `commander.gd` nhân.
- Tower: component trả hệ số tốc bắn để nhân vào chỗ đặt `_cooldown`.
- Nguồn từ modifier wave hoặc thời tiết (phần chỉ số tầm, tốc do modifier wave giữ): đi qua cùng component, nhân với debuff, và có một sàn tốc độ để Slow cộng modifier không làm Commander đứng yên. Chưa có số sàn, cần thử.

## Nguồn hiệu ứng
| Bước | Nguồn | Hiệu ứng | Ghi chú |
| --- | --- | --- | --- |
| 1 | Bulwark Stomp (đã có) | Stun | Chuyển sang component, giữ nguyên số |
| 1 | Vũng độc Centipede | Slow lên Commander khi đứng trong vũng | Dùng `contains_point` có sẵn; làm mới theo tick. Là nguồn thử đầu tiên |
| 1 | Sniper (tùy chọn) | Weaken | Chốt có dùng không, vì Debuffer cũng gây Weaken |
| 2 | Debuffer | Chậm bắn tower 30%, 5 s | Cần component trên tower |
| 3 | Debuffer | Slow hoặc Weaken lên Commander | Theo SRS 3.7.3 |

## Quân Debuffer (bước 3)
- Chỉ số khởi điểm theo SRS 3.7.1: HP 35, damage 5, nhịp 2.0 s, tầm 9 m, tốc độ 2.8 m/s, cost 3. Thưởng 9 gold, 3 uy tín, XP 3 (tạm).
- Mục tiêu theo SRS 3.7.3: 1. Tower (giảm tốc bắn 30%, 5 s). 2. Commander (Slow hoặc Weaken). Không cộng dồn.
- Trong Hazard Trial chỉ có Commander (HZT-14), nên Debuffer ở đó rơi xuống mục tiêu Commander; cần ghi thêm vào SRS.
- Cần thêm: dòng trong sheet quân của bảng cân bằng (sinh EnemyData), vị trí trong kịch bản wave, model (tái dùng Archer đổi màu như cách Sniper làm), dòng "đặc điểm" trên lá bài đợt quái và xem trước wave (`wave-card-deck`, HUD-25).
- Lưu ý cho phần map: nếu multi-spawn có lối phụ gần cổng hơn lối chính (43 m so với 55 m), Debuffer ra từ lối phụ sẽ vào tầm tower sớm hơn. Cần chạy thử.

## HUD
- Tài liệu HUD chính (`docs/update1/hud-rework/design_main_hud_in_run.md`) chưa có chỗ cho icon trạng thái. Đề xuất một hàng icon nhỏ gần hai thanh HP, mỗi icon có lớp tối hình quạt đếm ngược như ô skill. Cần xác nhận vị trí trên màn 1920×1080 và kiểm chỗ trống giữa thanh HP và hàng Gold · Mithril.
- Cần 4 icon: Slow, Stun, Weaken, chậm bắn tower. Người vẽ icon chưa xác định; phần hình ảnh HUD nằm ở tài liệu riêng.
- Tower bị chậm bắn: một icon nhỏ hoặc hiệu ứng trên tower (chưa chốt).
- Tín hiệu đề xuất: `status_effect_changed(target, effect_id, active, duration)` (tên và payload do người làm chốt, ghi vào mục 6.9 SRS).
- Không dùng toast cho trạng thái, theo hướng bớt toast của tài liệu HUD.

## Hazard Trial
- Debuff vẫn có tác dụng trong phòng và nằm trên bản sao chỉ số của Commander.
- Mọi timer mới (Slow, Weaken, thời gian miễn nếu có) phải thêm vào danh sách trường chép ở `hazard_trial_state.gd`, nếu không hiệu ứng rò ra ngoài phòng hoặc mất khi rời.
- Thời tiết tắt trong phòng (tài liệu weather); debuff từ quân thì giữ.

## Phần người khác
- HUD và vị trí icon, modifier wave: theo tài liệu HUD và tài liệu modifier wave.
- Thời tiết (hình, âm): `weather`. Chỉ số của từng kiểu qua modifier.
- Kịch bản wave và EnemyData: sheet quân của bảng cân bằng.
- File của chủ module khác (commander, tower, enemy) cần tag chủ file khi sửa (CONTRIBUTING mục 2).

## Tùy chọn, làm sau
- Trạm hồi phục xóa Slow và Weaken khi đang hồi (đã đòi chỉ huy đứng yên và giữ E). Phải sửa SRS (HLT); hiện chỉ có "Dodge không xóa".
- Thẻ stat "Kiên định" giảm thời lượng debuff. Có `data/skills/stat_cards.tres` và `systems/skill/stat_card_applier.gd`; chưa đọc kỹ để biết thêm thẻ chỉ là thêm dữ liệu hay phải sửa code.

## Xong khi
- Runner kiểm: thời lượng đúng và bị kẹp ở tối đa; hiệu ứng không cộng dồn, trúng lại chỉ làm mới; hai nguồn khác cường độ giữ mạnh nhất; Stun xong thì miễn đủ 3 s và Stun trong lúc miễn bị từ chối; Dodge không xóa hiệu ứng.
- Debuffer làm chậm tower trong tầm, và tower ngoài tầm không bị.
- Vũng độc làm Commander chậm 40% khi đứng trong vũng và hết sau tối đa 3 s khi rời.
- Hiệu ứng không rò ra khỏi Hazard Trial.
- HUD hiện đúng icon và đếm ngược; test Frost, Burn, Stun hiện có vẫn pass.

## Ảnh hưởng SRS
- 3.5.7 và 2.7: nâng Slow và Weaken lên [MVP]; ghi nguồn và luật giữ mạnh nhất.
- 3.7.1, 3.7.3, 3.7.5 (nếu có): Debuffer từ [Should] lên [MVP]; HZT-14 thêm ca Debuffer.
- 3.6.5: thêm hiệu ứng chậm bắn lên tower.
- 4.1.3 và HUD: icon trạng thái.
- 6.9: tín hiệu mới. 7.1: test mới.

## Cần chốt
- Có làm Debuffer trong đợt Update 1 hay để [Should] và chỉ làm bước 1 và 2.
- Sniper có gây Weaken không, hay chỉ Debuffer.
- Luật ghép Slow với modifier wave và thời tiết, và sàn tốc độ.
- Trạm hồi có xóa debuff không.
- Vị trí icon trên HUD và người vẽ 4 icon.
