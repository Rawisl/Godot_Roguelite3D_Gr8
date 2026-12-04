# PHÂN CÔNG VÀ KẾ HOẠCH TASK: SRS v3.0 (tuần 8 bổ sung đến tuần 13)

File này dành cho cả người lẫn agent. Bản bảng tính của nhóm là `Bang_phan_cong_v2.0.xlsx`; file này là bản chữ cùng nội dung, chia nhỏ theo task để đọc từng phần. **Từ tuần 12 (Update 1), file này và SRS là bản đúng;** Excel chưa cập nhật, đừng làm theo Excel cho task W12 trở đi. Với tuần 11 trở về trước, hai bản lệch nhau thì theo Excel và báo để sửa lại file này.

Yêu cầu chức năng nằm ở `SRS_Endless_War_v3.0.md` (tìm theo ID như `HZT-05`, `GRID-07`). Task Update 1 của tuần 12 dùng mã của SRS v3.0. Các task cũ hơn viết theo SRS v2.0: mã đã bỏ ở v3.0 (ví dụ `WAVE-11`, `HZT-01`, `WPN-03`) tra Phụ lục E của SRS v3.0 để biết mã thay thế. Quy tắc viết code, Git và cấu trúc thư mục nằm ở `CONTRIBUTING.md`.

## Cách agent dùng file này

1. Tìm task theo mã (ví dụ `W10-KT5`) trong mục 4. Mỗi task có đủ: người làm, giờ, việc, nghiệm thu, tệp liên quan, task phải xong trước, ID SRS.
2. Trước khi làm, kiểm tra các task trong 'Cần xong trước' đã có trong `main` chưa (xem `git log`). Chưa có thì báo, không tự làm thay trừ khi được giao.
3. Chỉ sửa trong thư mục sở hữu của người làm (mục 2). Cần sửa tệp của người khác thì làm trong cùng PR và ghi tên người sở hữu vào mô tả PR.
4. Làm xong đổi dòng `Trạng thái` của task thành `Xong` trong cùng PR.
5. Task có Nguồn CŨ giữ nguyên nghĩa của bảng phân công v3 (W6 đến W8 đã xong); chi tiết đặc tả nằm ở SRS theo mục ID SRS.

## 1. Quy tắc chung cho mọi task (Definition of Done)

- Chạy đúng ở tua x1, x2, x3; không lỗi đỏ trong Output của Godot; F5 chạy `main.tscn` và F6 chạy scene vừa sửa đều ổn.
- Mọi giá trị cân bằng nằm trong Resource hoặc trong `balance/balance.xlsx` (nhóm dữ liệu ở SRS mục 6.10). Tệp `.tres` do công cụ dịch sinh ra thì **không sửa tay**, sửa bảng rồi chạy lại công cụ.
- Mọi chuỗi hiển thị qua `tr("khoa")` và khai báo trong `data/locale/strings.csv`; không viết cứng tiếng Việt.
- Mọi nguồn sát thương đi qua `HealthComponent` với `DamageInfo` (có `damage_type`, `source`); giao tiếp giữa hệ thống qua `EventBus`; RNG gameplay dùng `run_seed`; timer gameplay dùng game time qua `TimeManager`.
- Giao dịch xây, nâng, bán, sửa, đổi vũ khí là nguyên tử (kiểm lại state lúc xác nhận).
- Có test (GUT hoặc runner trong `tests/`) cho phần logic mới; sửa test hỏng ngay trong PR gây ra thay đổi.
- Nhánh theo dạng `week<n>/chu-de`; một PR một chủ đề.

## 2. Người, vai và thư mục sở hữu

| Người | Vai | Phụ trách | Thư mục và tệp sở hữu |
| --- | --- | --- | --- |
| Ngọc | TV1 Player & Combat | Chỉ huy, chiến đấu, vũ khí và hiệu ứng, DMG-06, SkillRunner/StatBlock, TimeManager, heal_channel, phía chỉ huy của Hazard Trial, backend (Supabase), công cụ dịch bảng cân bằng, thắng/endless (logic), save/đồng bộ phía lưu và nộp điểm | `entities/commander/`, `systems/skill/`, `systems/time/`, `data/skills/`, `data/weapons/`, `common/stat_block.gd`, `common/weapon_data.gd`, `autoload/time_manager.gd`, `backend/`, `tools/balance/` |
| Kiệt | TV2 Enemy & Wave | Quân địch (10 loại), boss, wave FSM, spawner, WaveScript, scale, RunConfig/RunState, kết thúc Run, XpTracker, thang kẹt NAV, Hazard Trial phía wave và AI trong phòng, `autoload/game_config.gd` | `entities/enemy/`, `systems/wave/`, `systems/run/`, `systems/xp/`, `systems/nav/`, `systems/hazard/`, `data/enemies/`, `data/bosses/`, `data/waves/` (WaveScript), `common/enemy_data.gd`, `common/boss_data.gd`, `common/wave_*.gd`, `common/scale_config.gd`, `autoload/game_config.gd` |
| Mạnh | TV3 Tower & Build | Tower 36 cấp và 3 bậc model, Fortress và Mithril, Slot/GroundGrid/GRID-07, trụ có sẵn, kinh tế (WaveRewardTable), save, MetaShop backend, bảng cân bằng (`balance.xlsx`) | `entities/tower/`, `entities/fortress/`, `entities/projectile/`, `systems/build/`, `systems/economy/`, `systems/reward/`, `systems/save/`, `data/towers/`, `data/config/`, `balance/`, `common/tower_*.gd`, `common/fortress_stats.gd`, `levels/corridor/slots_layout.tscn`, `autoload/save_manager.gd` |
| Khang | TV4 UI/UX & Meta | HUD, panel, màn hình (gồm màn thắng, RunEnd), nút wave kế tiếp, UI Hazard/vũ khí/Mithril, tutorial, MetaShop UI, Settings, Login/Leaderboard, SyncService, ngôn ngữ | `ui/` (trừ tab của Kim và `ui/theme/`), `systems/sync/`, `systems/tutorial/`, `data/locale/`, `autoload/game_state.gd`, `autoload/screen_manager.*` |
| Kim | TV5 Art/Level/Audio | Map và GridData, camera, model, animation, VFX, shader, âm thanh, accessibility, playtest | `contents/`, `art/`, `audio/`, `levels/corridor/` (trừ `slots_layout.tscn`), `systems/camera/`, `autoload/audio_manager.*`, `default_bus_layout.tres`, `ui/screens/tab_audio.*`, `tab_graphics.*`, `tab_accessibility.*`, `ui/theme/` |

Ranh giới: Ngọc nhận thêm một phần việc của Mạnh (xem cột Nguồn 'ĐỔI NGƯỜI'). Tutorial thuộc Khang (đổi từ Ngọc). Thư mục cấp cao mới `balance/` và `tools/balance/` được tạo theo bảng phân công này cho bảng cân bằng.

Tuần 12 chia lại một số việc khác bảng này, xem đầu mục Tuần 12.

## 3. Mốc tích hợp cuối mỗi tuần

Mốc tuần 8 đến 11 viết theo luật trước Update 1, chỉ còn giá trị lịch sử.

Cuối mỗi tuần cả nhóm chơi thử một lượt theo mô tả bên dưới trên `main`. Mốc không đạt nghĩa là các phần chưa ghép được với nhau, ưu tiên sửa trước khi mở task mới.

| Tuần | Ngày | Mốc | Lượt chơi kiểm | Task tạo nên mốc |
| --- | --- | --- | --- | --- |
| 8 | 8/11 | PREP mới chạy được | Vào run với 0 gold, PREP không đếm ngược, bấm 'Bắt đầu wave', đánh wave 1 trên hành lang 23.5 m, sang SUMMARY rồi PREP wave 2. | W8B-KT1, W8B-KT2, W8B-KH1, W8B-MH2, W8B-KM1, W8B-NG1 |
| 9 | 15/11 | Mốc B1 trên map và luật xây mới | Chơi đến hết Bulwark wave 5 (pha giáp, Cuồng nộ), nhặt 3 skill chủ động ở REWARD_PICK; xây trên 3 slot WALL và 3 ô grid, ô chặn kín đường bị từ chối; sửa Fortress bằng Mithril (cấp bằng debug); công cụ dịch sinh được CharacterStats, SkillData, TowerData, EnemyData từ xlsx; quân không còn va chạm nhau. | W9-KT2, W9-KH2, W9-MH4b, W9-MH5, W9-MH2, W9-NG7, W9-KT5, W9-KM7 |
| 10 | 22/11 | Mốc B2 và vòng Hazard Trial | Từ PREP bấm E vào Hazard Trial, đánh 5 quái, thắng nhận Mithril rồi sửa Fortress; run mới có sẵn Arrow và Cannon; tower nâng tới cấp 36 và đổi model ở 13, 25; vũ khí đổi được và có Swift, Rampage; RunLoading -> RunEnd -> save; MetaShop 4 mục; bảng xếp hạng nối backend. | W10-KT5, W10-NG10, W10-KH7, W10-MH9, W10-MH10, W10-NG9, W10-KT2, W10-NG6 |
| 11 | 29/11 | Đóng băng gameplay: một run trọn vẹn | Từ MainMenu: tutorial lần đầu -> wave 1-30 theo kịch bản với 10 loại quân -> mỗi PREP có Hazard -> boss wave 5..25 rơi vũ khí có hiệu ứng -> wave 30 màn thắng -> endless -> RunEnd (SURVIVED) -> nộp điểm lên bảng xếp hạng; bot chạy hết 30 wave ở x3. | W11-NG1, W11-KT9, W11-KT7, W11-KT8, W11-NG7, W11-MH9, W11-NG9, W11-KH6, W11-KH4, W11-NG4 |
| 12 | 6/12 | Update 1 vào `main`, đóng băng tính năng | Từ MainMenu: đặt trụ trong 30 s đầu -> wave nối nhau không màn dừng -> chọn thẻ khi đang đánh -> xây, bán giữa trận -> boss ra giữa wave có giới thiệu -> vào Hazard Trial -> đổi và sửa vũ khí -> RunEnd; bản build Windows chạy được | W12-MH17, W12-MH18, W12-KM9, W12-KT14, W12-NG9, W12-KM13, W12-MH13, W12-NG12 |
| 13 | 14/12 | Nộp bài | Chỉ báo cáo, video, đệm sửa lỗi; 17/12 diễn tập. | W12-KM1, W12-KH3 |

**Chuỗi phụ thuộc găng** (trễ một mắt thì dồn tuần sau): `W8B-KM1` hành lang -> `W9-KM6` -> `W9-KM7` GridData -> `W9-MH5` GRID-07 -> `W10-MH10` trụ có sẵn -> `W11-NG1` tutorial. Và `W8B-NG1` DMG-06 -> `W9-NG5` Slow/DoT -> `W11-NG7` hiệu ứng vũ khí. Và `W10-KT7` trait quân -> `W11-KT7`, `W11-KT8` -> `W11-KT9` spawner theo WaveScript. Và `W8B-KT1` RunState -> mọi task dùng Mithril, vũ khí, thắng/endless.

## Độ phủ MVP của v2.0

**Bảng lịch sử, theo luật trước Update 1** (tuần 8 đến 11). Không dùng để làm task mới: luật hiện hành ở SRS, việc hiện hành ở mục Tuần 12.

Tính năng và task bảo đảm nó (logic, giao diện, art, test):

| Tính năng | Task |
| --- | --- |
| Bảng cân bằng Excel và công cụ dịch (BAL) | W8B-MH1, W9-NG7, W10-NG8, W11-NG10, W11-MH11, W10-MH8, W12-MH5 |
| PREP không đếm ngược, nút Bắt đầu wave (WAVE-11, HUD-19) | W8B-KT2, W8B-KH1, W9-KT6 |
| Hazard Trial (HZT-01..16) | W10-KT4, W10-KT5, W10-KT6, W10-NG10, W10-KM8, W10-KM9, W10-KM4, W10-KH7, W12-NG5 (test HZ1-12) |
| Mithril (MTH-01..07) | W8B-KT1, W9-MH2, W9-KH3, W9-KH4, W10-KT5 (nguồn Mithril) |
| Vũ khí (WPN-01..12) | W9-NG5, W9-NG6, W10-NG9, W10-KH9, W11-NG7, W11-MH9, W11-KM8, W11-KH8, W12-NG5 (test WP1-8) |
| Quân mới và va chạm (EN-16..27) | W9-KT5, W10-KT7, W10-KT8, W11-NG8 (Brute), W11-KT7, W11-KT8, W10-KM11, W11-KM9, W11-KH7, W12-KT3 (test NE1-8) |
| Kịch bản wave 1-30 và scale từ wave 31 (SPN-13..15, SCL-06) | W10-KT7, W11-KT9, W11-MH11, W10-MH7 |
| Thưởng theo wave (gold_mult, xp_mult, mithril_reward) | W10-MH7, W10-MH3 |
| Thắng ở wave 30 và endless (END-07..10, WAVE-13, SCR-20, SCR-21) | W11-NG9, W11-KH6, W11-KH1, W9-KH3, W11-KM2, W10-KT2 |
| run_elapsed và bảng xếp hạng (RUN-02, LBD-06, AC9) | W8B-KT1, W10-KT2, W10-NG6, W11-KT9 (SPN-15), W11-MH6, W12-NG3 |
| Trụ có sẵn và tutorial một lần theo tài khoản | W10-MH10, W11-NG1, W10-NG5, W11-KH4 |
| Hành lang 23.5 m, 3 WALL + 3 ô grid, GRID-07, GRID-08 | W8B-KM1, W8B-MH2, W9-KM6, W9-KM7, W9-MH5, W10-KH8, W11-KT5, W11-MH10 |
| Tower 36 cấp, 3 bậc model, cổng bậc 13 và 25, Trạm hồi phục 36 cấp | W8B-MH2, W10-MH8, W10-MH9, W10-KH2, W10-KM10, W11-KM10, W11-MH8 |
| Sửa Fortress bằng Mithril (bỏ sửa bằng gold) | W9-MH2, W9-KH4 |
| Hạ tầng sát thương (DMG-06, Slow, DoT) dùng chung cho vũ khí và Hazard | W8B-NG1, W9-NG5 |

## Tổng giờ ước tính

| Tuần | Ngọc | Kiệt | Mạnh | Khang | Kim | Sức chứa bảng cũ mỗi người |
| --- | --- | --- | --- | --- | --- | --- |
| 8 | 8 | 10 | 9 | 7 | 8 | một phiên (bổ sung) |
| 9 | 30 | 28 | 28 | 21 | 25 | 12h |
| 10 | 45 | 48 | 38 | 34 | 31.5 | 18h |
| 11 | 47 | 43 | 31 | 38 | 36.5 | 18h |
| 12 | 32 | 33 | 68 | 29 | 34 | 18h |
| 13 | 25 | 21 | 27 | 27 | 24 | 12h |

Giờ là ước lượng. Tuần 12 gồm cả giờ của task đã xong trong tuần; giờ task mới xem ở đầu mục Tuần 12. Tuần 9 đến 11 đang vượt sức chứa của bảng cũ; nếu trễ thì cắt theo thứ tự: bậc model 2 và 3 của tower dùng chung model bậc 1 chỉ đổi màu; công cụ dịch chỉ sinh nhóm dữ liệu nhiều số nhất trước; phòng Hazard dùng lại một góc map; sau đó theo Phụ lục C mục 17 của SRS (Firebomb, edge-pan camera, HLT-12, bảng xếp hạng, đồng bộ tài khoản).

## 4. Danh sách task

Quy ước nhãn Nguồn: **CŨ** (không đổi), **CŨ-SỬA** (task cũ đổi nội dung theo v2.0), **DỜI** (đã dời trong bảng cũ), **SỬA** (sửa mã có sẵn), **MỚI** (tính năng mới của v2.0), **ĐỔI NGƯỜI** (đổi người so với bảng cũ).

### Mục lục nhanh

| Mã | Người | Tuần | Giờ | Nguồn | Việc (rút gọn) |
| --- | --- | --- | --- | --- | --- |
| W8B-NG1 | Ngọc | 8 | 8 | MỚI | Công thức sát thương chung DMG-06 |
| W8B-KT1 | Kiệt | 8 | 6 | MỚI (kéo sớm từ W10-KT1) | RunConfig và RunState khung |
| W8B-KT2 | Kiệt | 8 | 4 | SỬA | Bỏ đếm ngược PREP và gọi wave sớm phía wave |
| W8B-MH1 | Mạnh | 8 | 6 | MỚI | Dựng balance/balance.xlsx khung |
| W8B-MH2 | Mạnh | 8 | 3 | SỬA | Đổi hằng số nền |
| W8B-KH1 | Khang | 8 | 7 | MỚI + SỬA | Nút 'Bắt đầu wave' (HUD-19) thay nút gọi wave sớm |
| W8B-KM1 | Kim | 8 | 8 | SỬA | Mở rộng hành lang 16 m lên 23.5 m, phần 1 |
| W9-MH4a | Ngọc | 9 | 2 | CŨ + ĐỔI NGƯỜI (Mạnh sang Ngọc) | apply_pick: ghi vào RunSkillState, gọi StatBlock, phát skill_slots_changed |
| W9-NG1 | Ngọc | 9 | 3 | CŨ | Skill Sword Wave (SKL-11) |
| W9-NG2 | Ngọc | 9 | 3 | CŨ | Skill Firebomb (SKL-12), vùng cháy tick BLAST |
| W9-NG3 | Ngọc | 9 | 3 | CŨ | Hệ kháng boss DMG-01..05, miễn taunt/knockback (AI-06, BOSS-01), hiển thị IMMUNE và RESIST |
| W9-NG4 | Ngọc | 9 | 3 | CŨ | Khóa input BOSS_INTRO (BOSS-18), test đơn vị skill |
| W9-NG5 | Ngọc | 9 | 5 | MỚI | Trạng thái Slow và DoT trên Enemy và Bulwark (Frost áp được lên boss, ngoại lệ BOSS-01; Bu... |
| W9-NG6 | Ngọc | 9 | 4 | MỚI | WeaponData và trạng thái vũ khí |
| W9-NG7 | Ngọc | 9 | 7 | MỚI | Công cụ dịch bảng cân bằng, phần lõi |
| W9-KT1 | Kiệt | 9 | 4 | CŨ | Pha giáp Bulwark (BOSS-09..14) |
| W9-KT2 | Kiệt | 9 | 4 | CŨ-SỬA | BOSS_INTRO và BOSS_COMBAT, spawn boss và hộ tống (SPN-09..12, BOSS-02, 05, 17..21) |
| W9-KT3 | Kiệt | 9 | 2 | CŨ-SỬA | Thêm state REWARD_PICK vào Wave FSM (RWP-01, 06) |
| W9-KT4 | Kiệt | 9 | 2 | CŨ-SỬA | Thang kẹt boss BOSS-04 rút gọn theo v2.0 (bậc 1 tính lại đường, bậc 2 phá Barricade hoặc t... |
| W9-KT5 | Kiệt | 9 | 8 | SỬA | Tắt va chạm giữa quân (kể cả boss và Brute) |
| W9-KT6 | Kiệt | 9 | 3 | MỚI + SỬA | Gom thay đổi dùng chung vào một PR |
| W9-KT7 | Kiệt | 9 | 5 | SỬA | Sửa các test hỏng do bỏ đếm ngược PREP, gọi sớm và va chạm giữa quân |
| W9-MH1 | Mạnh | 9 | 3 | CŨ | Đồng hồ boss và Cuồng nộ (BTM-01..04, ENR-01..06, EVB-17, BOSS-43, BOSS-27, 28) |
| W9-MH2 | Mạnh | 9 | 7 | CŨ-SỬA | Sửa Fortress bằng Mithril thay cho sửa bằng gold (MTH-01, 03..06, REP-07) |
| W9-MH3 | Mạnh | 9 | 2 | CŨ | Gold chỉ huy FRT-02 (hit_by_commander x1.25) và TGT-04 lọc miễn nhiễm |
| W9-MH4b | Mạnh | 9 | 2 | CŨ-SỬA | Nối REWARD_PICK end-to-end với màn của Khang (lượt chọn sinh tuần tự |
| W9-MH5 | Mạnh | 9 | 10 | MỚI | GRID-07 chặn kín đường |
| W9-MH6 | Mạnh | 9 | 4 | SỬA | Sửa các test hỏng do bỏ sửa Fortress bằng gold, còn 3 slot WALL, trần 3 công trình grid |
| W9-KH1 | Khang | 9 | 6 | CŨ | BossIntro SCR-10, HUD-02 thanh HP boss, HUD-04 đồng hồ Cuồng nộ |
| W9-KH2 | Khang | 9 | 6 | CŨ | Màn REWARD_PICK SCR-17 (3 thẻ, tooltip, Skip xác nhận, Esc chỉ mở Pause RWP-08; cắt Reroll... |
| W9-KH3 | Khang | 9 | 4 | MỚI | HUD theo v2.0 |
| W9-KH4 | Khang | 9 | 3 | SỬA | Panel Fortress viết lại (PNL-04, PNL-13) |
| W9-KH5 | Khang | 9 | 2 | SỬA | Sửa test giao diện hỏng do đổi HUD và panel Fortress (test_hud, test_hud_speed_heal, test_... |
| W9-KM1 | Kim | 9 | 3 | CŨ | Khung thẻ và hiệu ứng thẻ (SCR-17) |
| W9-KM2 | Kim | 9 | 3.5 | CŨ | VFX Whirlwind, Sword Wave, vùng cháy Firebomb |
| W9-KM3 | Kim | 9 | 3 | CŨ | Nhạc boss một bản, AUD-07 cue Cuồng nộ, FBK-07 chuyển pha |
| W9-KM4 | Kim | 9 | 2 | CŨ | VFX Cuồng nộ FBK-11 (lõi đỏ, hơi nước) |
| W9-KM5 | Kim | 9 | 1.5 | CŨ | Camera BOSS_INTRO tự lia tới boss trong 4 s game time, khóa dịch tay, hết intro về khung c... |
| W9-KM6 | Kim | 9 | 5 | SỬA | Hành lang 23.5 m phần 2 |
| W9-KM7 | Kim | 9 | 7 | SỬA + MỚI | GridData của map |
| W10-MH5 | Ngọc | 10 | 4 | CŨ + ĐỔI NGƯỜI (Mạnh sang Ngọc) | Trạm hồi phục phần 2 |
| W10-MH6 | Ngọc | 10 | 2 | CŨ + ĐỔI NGƯỜI (Mạnh sang Ngọc) | save.json thêm revision, updated_at, device_id (ACCT-04) |
| W10-NG1 | Ngọc | 10 | 5 | CŨ | Bị động và thẻ stat qua StatBlock |
| W10-NG10 | Ngọc | 10 | 8 | MỚI | Hazard Trial phía chỉ huy |
| W10-NG2 | Ngọc | 10 | 2 | CŨ | Kiểm skill với boss (kháng, cờ hit_by_commander) |
| W10-NG5 | Ngọc | 10 | 4 | CŨ-SỬA | Backend 2 |
| W10-NG6 | Ngọc | 10 | 7 | CŨ-SỬA | Backend 3 |
| W10-NG7 | Ngọc | 10 | 2 | CŨ | Nối lõi hồi máu với Trạm hồi phục thật (thay trạm giả), test HT1..HT5 và test input camera ... |
| W10-NG8 | Ngọc | 10 | 6 | MỚI | Công cụ dịch phần 2 |
| W10-NG9 | Ngọc | 10 | 5 | MỚI | Vũ khí qua StatBlock |
| W10-KT1 | Kiệt | 10 | 3 | CŨ-SỬA | RunLoading 8 bước (RUN-01, APL-01..04) trên RunState có sẵn; áp meta; gọi bước đặt trụ có ... |
| W10-KT2 | Kiệt | 10 | 4 | CŨ-SỬA | Kết thúc Run END-01..06, dữ liệu RunEnd (Cấp Chỉ huy, run_commander_kills, run_elapsed the... |
| W10-KT3 | Kiệt | 10 | 3 | CŨ | FRENZY, marker, giới hạn cứng (EN-01..03, WAVE-05, NAV-13, NAV-12) |
| W10-KT4 | Kiệt | 10 | 3 | MỚI | State HAZARD_TRIAL trong Wave FSM (PREP -> HAZARD_TRIAL -> PREP cùng wave, không hồi 35% v... |
| W10-KT5 | Kiệt | 10 | 8 | MỚI | Hazard Trial phía wave |
| W10-KT6 | Kiệt | 10 | 4 | MỚI | Hazard Trial AI trong phòng |
| W10-KT7 | Kiệt | 10 | 6 | MỚI | EnemyData thêm trait (is_stealth, explode_*, invuln_*, is_charger/impact_*, revive_*) và W... |
| W10-KT8 | Kiệt | 10 | 3 | MỚI | Sniper và Rider |
| W10-KT9 | Kiệt | 10 | 8 | MỚI | Bộ đòn Bulwark (Đánh thường, Stomp x3, Combo) và AI chọn hành động bằng điểm số |
| W10-NG3 | Kiệt | 10 | 4 | CŨ-SỬA | Thang kẹt MVP (NAV-01..06, 08, 09, 14 log) theo v2.0 (không ally_phase; thêm NAV-15 bị chặ... |
| W10-NG4 | Kiệt | 10 | 2 | CŨ | TIME-06 tự hạ x2 + ALR-10 |
| W10-MH1 | Mạnh | 10 | 4 | CŨ | Save atomic + checksum + .bak (SAV-01..06, 10..14, 19; FLOW-01, 02, 07) |
| W10-MH10 | Mạnh | 10 | 6 | MỚI | Trụ có sẵn |
| W10-MH11 | Mạnh | 10 | 3 | MỚI (ngoài bảng Excel) | Scene cheat chạy thử (PageUp) |
| W10-MH2 | Mạnh | 10 | 2 | CŨ-SỬA | SAV-04 nối SUMMARY, RunEnd, shop (và nối khi tutorial_done bật) |
| W10-MH3 | Mạnh | 10 | 3 | CŨ-SỬA | Thưởng boss BRW-01, 02, 04, 06, 07 theo WaveRewardTable (boss_gold = 100 x gold_mult(w), k... |
| W10-MH4 | Mạnh | 10 | 3 | CŨ-SỬA | MetaShop backend (SHP-05..09, 4 mục |
| W10-MH7 | Mạnh | 10 | 6 | MỚI + SỬA | Resource WaveRewardTable và sheet wave_rewards |
| W10-MH8 | Mạnh | 10 | 4 | MỚI | Soạn số liệu 36 cấp cho 4 loại tower trong sheet towers (giá, chỉ số, HP, kho Trạm hồi phục... |
| W10-MH9 | Mạnh | 10 | 10 | MỚI + SỬA | Tower cấp 1-36 cho cả 4 loại |
| W10-KH1 | Khang | 10 | 6 | CŨ-SỬA | HUD skill bar 3+3 ô (HUD-16), thanh XP và lượt chờ (HUD-15), biểu tượng Aura (HUD-17), XP-... |
| W10-KH2 | Khang | 10 | 3 | CŨ-SỬA | Nút nâng cấp xám 'Cần Chỉ huy cấp N' (UPG-06) áp ở cấp 13 và 25; panel Tower hiển thị cấp ... |
| W10-KH3 | Khang | 10 | 3 | CŨ | MetaShop SCR-04 (4 mục, SHP-05..09 UI) |
| W10-KH4 | Khang | 10 | 2 | CŨ-SỬA | Toast cảnh báo tối thiểu ALR-13..15, ALR-17, ALR-18; thêm ALR-19 (nhận vũ khí) và ALR-20 (... |
| W10-KH5 | Khang | 10 | 2 | CŨ | Màn Leaderboard SCR-19 |
| W10-KH6 | Khang | 10 | 2 | CŨ | Mục Tài khoản trong Settings và biểu tượng trạng thái đồng bộ ở MainMenu (GUEST, SYNCED, S... |
| W10-KH7 | Khang | 10 | 8 | MỚI | Hazard Trial |
| W10-KH8 | Khang | 10 | 3 | MỚI | UI chặn kín đường |
| W10-KH9 | Khang | 10 | 5 | MỚI | Panel vũ khí PNL-15 và ô vũ khí HUD-21 hoàn chỉnh |
| W10-KM10 | Kim | 10 | 5 | MỚI | Model 3 bậc cho tower, phần 1 (Arrow và Cannon, bậc 2 và 3) |
| W10-KM11 | Kim | 10 | 6 | MỚI | Model quân mới, phần 1 (Sniper, Rider, Assassin) |
| W10-KM3 | Kim | 10 | 2 | CŨ | Logic tab Âm thanh và Đồ họa (SET-01..04) |
| W10-KM4 | Kim | 10 | 2 | CŨ-SỬA | Nhạc theo state (COMBAT một lớp, sting SUMMARY, RunEnd); HAZARD_TRIAL dùng nhạc COMBAT (nh... |
| W10-KM6 | Kim | 10 | 3 | CŨ | VFX và SFX Trạm hồi phục |
| W10-KM8 | Kim | 10 | 6 | MỚI | Level |
| W10-KM9 | Kim | 10 | 3 | MỚI | Camera frame HAZARD_TRIAL (CAM-16) |
| W13-KM1 | Kim | 10 | 2 | DỜI | FBK-04, 05 (flash, đóng băng riêng thực thể) [dời từ tuần 13] |
| W13-KM3 | Kim | 10 | 2.5 | DỜI | FBK-08 tower bị phá (khói, mảnh vỡ, đống đổ nát) [dời từ tuần 13] |
| W11-MH5 | Ngọc | 11 | 2 | CŨ + ĐỔI NGƯỜI (Mạnh sang Ngọc) | Chính sách xung đột đơn giản |
| W11-MH6 | Ngọc | 11 | 2 | CŨ-SỬA + ĐỔI NGƯỜI (Mạnh sang Ngọc) | Tích hợp và hồi quy hook nộp điểm với RunEnd hoàn chỉnh |
| W11-MH7 | Ngọc | 11 | 3 | CŨ-SỬA + ĐỔI NGƯỜI (Mạnh sang Ngọc) | Hồi quy Trạm hồi phục: HT6..HT12, SELL-05, giới hạn 2 trạm, nâng cấp tới cấp 36 |
| W11-NG10 | Ngọc | 11 | 4 | MỚI | Runner BAL tests/test_balance_config_runner.tscn (BAL-05, BL3, BL4) |
| W11-NG2 | Ngọc | 11 | 3 | CŨ-SỬA | Kiểm thử time scale toàn hệ thống x1/x2/x3 (gồm Hazard Trial và hiệu ứng vũ khí) |
| W11-NG3 | Ngọc | 11 | 5 | CŨ | Chạy lại test Combat, Skill, Boss (7.1, F1..F15, CM1..CM8, HT1..HT14); sửa lỗi |
| W11-NG5 | Ngọc | 11 | 4 | CŨ | Backend ổn định |
| W11-NG6 | Ngọc | 11 | 2 | CŨ | Hỗ trợ tích hợp client của Khang và Mạnh, sửa lỗi API trong ngày |
| W11-NG7 | Ngọc | 11 | 8 | MỚI | Hiệu ứng vũ khí |
| W11-NG8 | Ngọc | 11 | 6 | SỬA | Brute sửa |
| W11-NG9 | Ngọc | 11 | 8 | MỚI | Thắng ở victory_wave và endless |
| W11-KT1 | Kiệt | 11 | 4 | CŨ-SỬA | Cân bằng lần 1: XP, cổng bậc tower, Aura, gold chỉ huy (SCL-04, FRT) |
| W11-KT2 | Kiệt | 11 | 3 | CŨ | Edge case EN-05..15 (ưu tiên ca hay gặp) |
| W11-KT3 | Kiệt | 11 | 2 | CŨ | Hồi quy wave 1-20 có skill |
| W11-KT4 | Kiệt | 11 | 2 | CŨ-SỬA | Chỉnh Resource theo log cân bằng, ghi lại tham số (chỉnh trong balance.xlsx rồi chạy công ... |
| W11-KT5 | Kiệt | 11 | 3 | CŨ-SỬA | Boss điều hướng agent lớn (BOSS-03), đứng tại boss_melee_point đánh Stomp vào Fortress (BO... |
| W11-KT6 | Kiệt | 11 | 2 | CŨ | Hồi quy Trạm hồi phục: quân nhắm trạm theo ETG, slot đánh, cân bằng sơ bộ (HLT-09, HLT-10) |
| W11-KT7 | Kiệt | 11 | 9 | MỚI | Assassin (tower không chọn làm mục tiêu và không tính là 'quân trong tầm', nổ Cannon vẫn t... |
| W11-KT8 | Kiệt | 11 | 8 | MỚI | Suicide Squad và Captain |
| W11-KT9 | Kiệt | 11 | 8 | MỚI + SỬA | Spawner đọc WaveScript wave 1-30 (thành phần cố định, hộ tống, hp/dmg/speed_mult và spawn_... |
| W11-NG4 | Kiệt | 11 | 2 | CŨ-SỬA | Script hoặc bot 20 wave ở x3 nhiều seed (NAV-14); bot AFK vs bot Frontline cho F13; mở rộn... |
| W11-MH1 | Mạnh | 11 | 4 | CŨ | Khôi phục run gián đoạn (3.12.4, PRS-05, FLOW-03) |
| W11-MH10 | Mạnh | 11 | 4 | MỚI | Tua lại sheet towers/economy sau chạy thử wave 1-30 |
| W11-MH11 | Mạnh | 11 | 7 | MỚI | Kịch bản wave 1-30 trong sheet waves (loại quân, số lượng, hộ tống, spawn_duration, hệ số)... |
| W11-MH2 | Mạnh | 11 | 1 | CŨ | SAV-09 (cắt tab Dữ liệu và Xóa tiến trình SAV-16, đưa vào backlog) |
| W11-MH3 | Mạnh | 11 | 3 | CŨ | Test ACP-05 (rò rỉ), ACP-06 (save < 50 ms), hồi quy economy và save |
| W11-MH4 | Mạnh | 11 | 3 | CŨ-SỬA | Hồi quy tower (cổng bậc, Aura, xây lại, 36 cấp, trụ có sẵn) |
| W11-MH8 | Mạnh | 11 | 5 | MỚI | Tower 3 bậc model trong code (TWR-17) |
| W11-MH9 | Mạnh | 11 | 4 | MỚI | Rơi vũ khí từ boss wave 5/10/15/20/25 (RNG riêng hash(run_seed,'weapon',wave), không trùng... |
| W11-KH1 | Khang | 11 | 4 | CŨ-SỬA | RunEnd SCR-11 (PRS-06) và RunEnd endless SCR-21 ('Sống sót đến wave N') |
| W11-KH2 | Khang | 11 | 2 | CŨ | PauseMenu hoàn chỉnh (FLOW-04, 05) |
| W11-KH3 | Khang | 11 | 3 | CŨ | Settings tabs |
| W11-KH4 | Khang | 11 | 6 | CŨ-SỬA | SyncService thật |
| W11-KH6 | Khang | 11 | 3 | MỚI | Màn thắng SCR-20 (một nút 'Chơi tiếp', không đếm ngược, game dừng) |
| W11-KH7 | Khang | 11 | 5 | MỚI | Biểu tượng trait quân (tàng hình, tự nổ, bất tử một lần, hồi sinh, ủi thẳng) kèm chữ trong... |
| W11-KH8 | Khang | 11 | 2 | SỬA | SummaryPanel |
| W11-NG1 | Khang | 11 | 10 | CŨ-SỬA + MỚI + ĐỔI NGƯỜI (Ngọc sang Khang) | Tutorial một lần theo tài khoản (đổi người |
| W13-KH1 | Khang | 11 | 3 | DỜI | Kích hoạt cảnh báo T1/T2 (ALR-01..04, 07, 09, 11) [dời từ tuần 13; ALR-08 đã bỏ ở v2.0] |
| W11-KM1 | Kim | 11 | 2 | CŨ | Accessibility ACC-05, 06 và kiểm UI-05 (gồm biểu tượng trait quân) |
| W11-KM10 | Kim | 11 | 4 | MỚI | Model 3 bậc cho tower, phần 2 (Barricade và Trạm hồi phục, bậc 2 và 3) |
| W11-KM2 | Kim | 11 | 3 | CŨ-SỬA | Âm thanh hoàn chỉnh (AUD-06..09, -14 LUFS nhạc, -12 LUFS SFX); sting thắng và sting RunEnd... |
| W11-KM4 | Kim | 11 | 3 | CŨ | Tổ chức playtest >= 5 người ngoài nhóm trên bản có Hazard, vũ khí, quân mới, biểu mẫu thu ... |
| W11-KM5 | Kim | 11 | 2 | CŨ | Sửa lỗi Art/Audio từ playtest |
| W11-KM6 | Kim | 11 | 1.5 | CŨ-SỬA | Kiểm navmesh agent lớn và boss_melee_point trên hành lang mới với 3 công trình grid |
| W11-KM7 | Kim | 11 | 3 | CŨ | Chỉnh camera cùng Level trên map thật |
| W11-KM8 | Kim | 11 | 8 | MỚI | Model vũ khí và VFX |
| W11-KM9 | Kim | 11 | 6 | MỚI | Model quân mới, phần 2 (Suicide Squad, Captain, Knight, Undead) và hiệu ứng FBK-14 (giáp s... |
| W13-KM2 | Kim | 11 | 2 | DỜI | Vòng sáng slot ở PREP, tắt ở COMBAT (SLOT-06) [dời từ tuần 13] |
| W13-KM4 | Kim | 11 | 2 | DỜI | Preset hạt FBK-09 [dời từ tuần 13] |
| W12-NG6 | Ngọc | 12 | 5 | MỚI | Hợp đồng chung, làm trước mọi task khác |
| W12-NG7 | Ngọc | 12 | 2 | Nháp tuần 12 | Đưa vào main các phần đã làm |
| W12-NG8 | Ngọc | 12 | 5 | Nháp tuần 12 | Component trạng thái dùng chung |
| W12-NG9 | Ngọc | 12 | 8 | Nháp tuần 12 | Độ bền và đổi vũ khí trong trận |
| W12-NG10 | Ngọc | 12 | 6 | MỚI | Phần hệ thống của luồng liền mạch |
| W12-NG11 | Ngọc | 12 | 3 | MỚI | Công cụ dịch bảng cân bằng theo luật mới |
| W12-NG12 | Ngọc | 12 | 3 | CŨ-SỬA | Ngày 6/12 |
| W12-MH17 | Mạnh | 12 | 11 | MỚI | Luồng wave liền mạch |
| W12-MH18 | Mạnh | 12 | 4 | MỚI | Wave boss mới |
| W12-KT9 | Kiệt | 12 | 4 | Nháp tuần 12 | Logic ba lối spawn |
| W12-KM13 | Kim | 12 | 8 | MỚI | Hazard Trial luật mới |
| W12-KT11 | Kiệt | 12 | 3 | Nháp tuần 12 | Nội dung lore, quân, boss cho bách khoa |
| W12-MH11 | Mạnh | 12 | 6 | MỚI | Ba phần UI đi kèm rework |
| W12-MH12 | Mạnh | 12 | 4 | Nháp tuần 12 | Thẻ nguyền rủa |
| W12-MH13 | Mạnh | 12 | 10 | Nháp tuần 12 | HUD chính trong trận theo bản chốt |
| W12-KT12 | Kiệt | 12 | 5 | MỚI | Kinh tế mới |
| W12-KT13 | Kiệt | 12 | 3 | MỚI | Một hành động sửa Fortress duy nhất, ba điều kiện |
| W12-KT14 | Kiệt | 12 | 7 | MỚI | Xây, nâng, bán, thu hồi giữa trận |
| W12-KT15 | Kiệt | 12 | 5 | MỚI | Một lượt cân bằng 70% chỉ huy / 30% tower sau khi kinh tế mới vào |
| W12-KH7 | Khang | 12 | 8 | Nháp tuần 12 | Một panel chung cho xây, nâng, sửa, bán, có nút sửa nhanh hoặc nâng nhanh |
| W12-KH8 | Khang | 12 | 8 | Nháp tuần 12 | Hoàn thiện bách khoa từ PR #280 |
| W12-KH9 | Khang | 12 | 5 | Nháp tuần 12 | Mở đúng trang bách khoa khi người chơi gặp cơ chế lần đầu |
| W12-KH10 | Khang | 12 | 2 | Nháp tuần 12 | Làm lại màn credit |
| W12-KH11 | Khang | 12 | 4 | MỚI | Màn thắng, màn thua, màn hết endless theo bản chốt |
| W12-KH12 | Khang | 12 | 2 | MỚI | Nhạc theo luồng mới |
| W12-KM7 | Kim | 12 | 5 | Nháp tuần 12 | Dựng hai lối spawn phụ trên map arena (SpawnNorth, SpawnSouth hiện chưa có… |
| W12-KM8 | Kim | 12 | 6 | Nháp tuần 12 | Xấp bài wave |
| W12-KM9 | Kim | 12 | 6 | Nháp tuần 12 | Ba lá bài ở giữa đáy màn hình, không dừng game, chọn bằng click, lượt chờ nối… |
| W12-KM10 | Kim | 12 | 5 | Nháp tuần 12 | Merge PR #288 |
| W12-KT16 | Kiệt | 12 | 3 | MỚI | Dấu hiệu của luật mới trên thế giới 3D |
| W12-KT17 | Kiệt | 12 | 3 | MỚI | Camera theo luồng mới |
| W12-KM12 | Kim | 12 | 2 | Nháp tuần 12 | Chốt background cửa hàng (đã merge qua PR #282, kiểm xem còn thiếu gì) và merge… |
| W12-NG1 | Ngọc | 13 | 6 | CŨ-SỬA | Build Windows; đo ACP-01..04 trên máy yếu nhất (70 quân, 6 tower, 200 projectile) |
| W12-NG3 | Ngọc | 13 | 4 | CŨ-SỬA | Kiểm thử online AC1..AC8 cùng Khang, Kiệt, Mạnh; AC9 (lượt chơi thật nhanh nhất không bị t... |
| W12-NG4 | Ngọc | 13 | 3 | CŨ | Dự phòng demo: sao lưu backend, bản demo offline, kiểm tra backend trước ngày diễn tập |
| W12-KT1 | Kiệt | 13 | 6 | CŨ-SỬA | Cân bằng cuối trong balance.xlsx |
| W12-KT5 | Kiệt | 13 | 3 | CŨ | Kiểm thử AC6..AC8: thứ tự xếp hạng, luật nộp điểm, kiểm tra ở máy chủ |
| W12-MH1 | Mạnh | 13 | 6 | CŨ-SỬA | Hồi quy tower, economy, save; cân bằng kinh tế cuối trong balance.xlsx (nhịp danh vọng 3.9... |
| W12-MH4 | Mạnh | 13 | 7 | CŨ-SỬA | Kiểm thử AC3, AC4 và hồi quy Trạm hồi phục, SELL-05; chạy BL1..BL4, VC1..VC6, TU1..TU4 |
| W12-MH5 | Mạnh | 13 | 2 | MỚI | Chạy lại runner BAL sau mọi lần chỉnh bảng cuối; chốt balance.xlsx và bộ .tres sinh ra |
| W12-MH6 | Mạnh | 12 | 6 | MỚI | Camera góc nhìn thứ ba ở hành lang, bật tắt bằng T ở Frontline và Commander (CAM-20) |
| W12-MH7 | Mạnh | 12 | 8 | MỚI | Ghép skill ở màn chọn thẻ: công thức Blade Tempest (Whirlwind + Sword Wave), gợi ý công thức trên thẻ, hiệu ứng ghép, icon Blade Tempest |
| W12-MH8 | Mạnh | 12 | 3 | MỚI | Skeletal Centipede đáp trả khi Commander đánh vào lưng thay vì bỏ đi đẩy công trình |
| W12-MH9 | Mạnh | 12 | 6 | MỚI | Lõi tinh thể cho boss Skeletal Centipede: lõi gắn trước xương ức ở ngực, phase 1 đục, phase 2 nhô ra và sáng neon tím (FBK-07, ENR-05) |
| W12-MH10 | Mạnh | 12 | 10 | MỚI | Sửa nóng v0.8 cho bản Web: vật thể hiện đủ, bảng xếp hạng và đồng bộ chạy, làm nóng shader sau màn hình trắng, spinner khi vào trận, wave bắt đầu ở góc nhìn thứ ba, skill vùng trúng boss lớn |
| W12-KH1 | Khang | 13 | 4 | CŨ-SỬA | QA giao diện tiếng Việt (dấu, tràn khung, LOC-03) gồm chuỗi v2.0; đo UI < 10% frame (ACP-0... |
| W12-KH5 | Khang | 13 | 7 | CŨ | Hoàn thiện Leaderboard và Login, chạy AC tests phía giao diện, QA chữ tiếng Việt màn mới, ... |
| W12-KH6 | Khang | 13 | 2 | MỚI | Kiểm toàn bộ luồng người chơi mới |
| W13-KH2 | Khang | 13 | 2 | DỜI | Slow motion 0.2x cuối run trên hoạt cảnh RunEnd (FBK-10) [dời từ tuần 13] |
| W12-KM2 | Kim | 12 | 2 | CŨ | Ghi credit và license mọi asset ngoài (gồm model dùng lại) |
| W12-KM3 | Kim | 13 | 7 | DỜI | Skin UI (menu, shop, RunEnd, màn thắng), màn Splash và Loading, skin Login và Leaderboard ... |
| W12-KM5 | Kim | 13 | 5 | CŨ | Playtest vòng 2 có online, ghi số liệu |
| W13-NG1 | Ngọc | 13 | 4 | CŨ | Báo cáo phần Player & Combat |
| W13-NG2 | Ngọc | 13 | 4 | CŨ | Đệm sửa lỗi Combat, Skill, hiệu năng |
| W13-NG3 | Ngọc | 13 | 4 | CŨ | Hồi quy online và chạy thử toàn bộ demo từ máy sạch |
| W12-KT4 | Kiệt | 13 | 4 | DỜI | Báo cáo phần Enemy và Wave [dời] |
| W13-KT1 | Kiệt | 13 | 4 | CŨ | Đệm sửa lỗi Enemy, Boss, cân bằng theo playtest lần cuối |
| W13-KT2 | Kiệt | 13 | 4 | CŨ | Chạy lại checklist 7.1 nhóm Enemy, Boss |
| W12-MH2 | Mạnh | 13 | 4 | DỜI | Báo cáo phần Tower, Economy, Save [dời] |
| W13-MH1 | Mạnh | 13 | 4 | CŨ | Đệm sửa lỗi Tower, Economy, Save; hồi quy lần cuối |
| W13-MH2 | Mạnh | 13 | 4 | CŨ | Hồi quy cuối online và kinh tế |
| W12-KH3 | Khang | 13 | 4 | DỜI | Tổng hợp báo cáo (5 người) [dời] |
| W12-KH4 | Khang | 13 | 2 | DỜI | Báo cáo phần UI/Meta [dời] |
| W13-KH3 | Khang | 13 | 3 | CŨ | Đệm sửa lỗi UI |
| W13-KH4 | Khang | 13 | 3 | CŨ | QA giao diện lần cuối sau đóng băng |
| W12-KM1 | Kim | 13 | 6 | DỜI | Quay video demo, ảnh chụp (có Hazard Trial, vũ khí, thắng và endless) [dời] |
| W12-KM4 | Kim | 13 | 3 | DỜI | Báo cáo phần Art/Audio [dời] |
| W13-KM5 | Kim | 13 | 3 | CŨ | Đệm sửa lỗi Art/Audio |

### Tuần 8 bổ sung (6-8/11)

#### Ngọc (Player & Combat), tuần 8, 8h

##### W8B-NG1
- Người: Ngọc
- Tuần: 8 | Giờ ước tính: 8 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Công thức sát thương chung DMG-06: dealt_mult cộng dồn, taken_mult nhân, làm tròn gần nhất, dot_remainder, resist; gom mọi nguồn sát thương của chỉ huy và tower vào một hàm; chừa hook trần sát thương theo nguồn (cho Hazard Trial)
- Nghiệm thu: Test GUT: dealt +20% và +10% ra x1.3; taken nhân; tick DoT 5 lần cộng đúng tổng nhờ dot_remainder; kháng 0 ra IMMUNE; hook trần có thể bật/tắt
- Tệp liên quan: common/damage_info.gd, common/health_component.gd, entities/commander/commander.gd (_execute_sword_strike), entities/enemy/enemy.gd, entities/tower/tower.gd
- ID SRS: DMG-06, HZT-05 (hook)
- Cần xong trước: không
- Ghi chú bàn giao: DamageCalc resolves additive dealt modifiers, multiplicative taken modifiers, resistance, rounding and DoT remainder. Its final cap hook also applies to TRUE damage while preserving TRUE damage's raw-only formula. Verified by the damage formula and Hazard commander runners.

#### Kiệt (Enemy & Wave), tuần 8, 10h

##### W8B-KT1
- Người: Kiệt
- Tuần: 8 | Giờ ước tính: 6 | Nguồn: MỚI (kéo sớm từ W10-KT1)
- Trạng thái: Xong
- Việc: RunConfig và RunState khung: lớp RunState với wave_index, gold, mithril, owned_weapons, equipped_weapon, chain_cd, hazard_used, hazard_session, victory_reached, run_elapsed (RUN-02), is_starter theo slot; không ghi đĩa; WaveManager và GoldManager đọc ghi qua RunState
- Nghiệm thu: Mọi trường có giá trị mặc định đúng mục 3.2.2; không trường nào được ghi xuống đĩa (RUN-01); các task tuần 9-11 cắm vào RunState thay vì tự giữ biến
- Tệp liên quan: mới: systems/run/run_state.gd, run_config.gd; systems/wave/wave_manager.gd, systems/economy/gold_manager.gd; autoload/game_state.gd (abandon_run TODO)
- ID SRS: 3.2.2, RUN-01, RUN-02
- Cần xong trước: không

##### W8B-KT2
- Người: Kiệt
- Tuần: 8 | Giờ ước tính: 4 | Nguồn: SỬA
- Trạng thái: Xong
- Việc: Bỏ đếm ngược PREP và gọi wave sớm phía wave: xóa prep_timer, get_prep_time, prep_timer_changed, call_early, early_call_bonus, tham số prep_time_* và early_call_*; PREP chỉ kết thúc khi nhận wave_start_requested; bỏ early_call_bonus khỏi summary_data
- Nghiệm thu: PREP không tự kết thúc dù để yên 10 phút; phím G không làm gì; wave_cleared/summary_data không còn early_call_bonus
- Tệp liên quan: systems/wave/wave_manager.gd (prep_timer, call_early, _early_call_bonus), autoload/game_config.gd (prep_time_*, early_call_*), autoload/event_bus.gd (prep_timer_changed, early_call_requested)
- ID SRS: WAVE-11, WAVE-07 (Phụ lục E)
- Cần xong trước: W8B-KH1 (cùng PR hoặc liền kề)

#### Mạnh (Tower & Build), tuần 8, 9h

##### W8B-MH1
- Người: Mạnh
- Tuần: 8 | Giờ ước tính: 6 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Dựng balance/balance.xlsx khung: 7 sheet (character, skills, towers, weapons, enemies, waves, wave_rewards) với tên cột cố định; điền số khởi điểm lấy từ các .tres v1.9, tower 36 cấp theo công thức tăng đơn giản, wave 1-30 bằng công thức scale v1.9
- Nghiệm thu: Mở bằng Excel được; mỗi sheet đủ cột theo mục 6.10; towers đủ 4 loại x 36 dòng; waves đủ 30 dòng; không ô trống
- Tệp liên quan: mới: balance/balance.xlsx; nguồn số: data/config/commander_stats.tres, data/skills/*, data/towers/*, data/enemies/*, data/config/scale_config.tres
- ID SRS: BAL-01, DAT-06
- Cần xong trước: không

##### W8B-MH2
- Người: Mạnh
- Tuần: 8 | Giờ ước tính: 3 | Nguồn: SỬA
- Trạng thái: Xong
- Việc: Đổi hằng số nền: starting_gold 150 sang 0, max_ground_buildings 8 sang 3, thêm grid_cell_gap 0.5, thêm tower_max_level 36 và tower_tier2/3_level 13/25, đổi tower_gate_lv2/3 sang tower_gate_tier2/3 áp ở cấp 13 và 25; sửa các test dựa vào giá trị cũ
- Nghiệm thu: Run mới bắt đầu 0 gold; xây công trình thứ 4 trên grid bị từ chối với lý do 'Đã đủ 3 công trình'; nâng lên cấp 13 cần Chỉ huy cấp 4
- Tệp liên quan: autoload/game_config.gd (starting_gold, max_ground_buildings, tower_gate_lv2/lv3), systems/build/build_service.gd (get_upgrade_required_level), levels/corridor/grid_data.gd (cell_position)
- ID SRS: GLD-06, GRID-04, BLD-08, FRT-03, UPG-06
- Cần xong trước: không

#### Khang (UI/UX & Meta), tuần 8, 7h

##### W8B-KH1
- Người: Khang
- Tuần: 8 | Giờ ước tính: 7 | Nguồn: MỚI + SỬA
- Trạng thái: Xong
- Việc: Nút 'Bắt đầu wave' (HUD-19) thay nút gọi wave sớm: phát wave_start_requested, ghi 'Bắt đầu wave boss' ở wave boss, xám khi Pause hoặc có hộp thoại giao dịch; dọn UI cũ: call_wave_button, EarlyRow ở SummaryPanel, đồng hồ đếm ngược ở wave_counter, action call_wave, chuỗi hud.call_wave*
- Nghiệm thu: Bấm nút thì sang COMBAT hoặc BOSS_INTRO; không có phím tắt; không còn chuỗi hoặc node gọi wave sớm; SummaryPanel không còn dòng thưởng gọi sớm
- Tệp liên quan: ui/hud/parts/call_wave_button.*, ui/hud/hud.tscn, ui/hud/parts/wave_counter.*, ui/screens/summary_panel.gd (EarlyRow), ui/panels/panel_host.gd:41, project.godot (call_wave), data/locale/strings.csv
- ID SRS: WAVE-11, HUD-19, EVB-38
- Cần xong trước: W8B-KT2

#### Kim (Art/Level/Audio), tuần 8, 8h

##### W8B-KM1
- Người: Kim
- Tuần: 8 | Giờ ước tính: 8 | Nguồn: SỬA
- Trạng thái: Xong
- Việc: Mở rộng hành lang 16 m lên 23.5 m, phần 1: sàn và tường, spawn_zone, return_zone, lane_curve, command_post, navmesh thường và agent lớn (bake lại)
- Nghiệm thu: Quân đi từ spawn tới cổng không kẹt trên hành lang mới; chỉ huy đi được trọn bề ngang; wave 1 chơi được trên map mới
- Tệp liên quan: levels/corridor/level.tscn (Floor, WallBack/Front, SpawnZone, ReturnZone, LaneCurve, CommandPost, NavigationRegion3D x2)
- ID SRS: Phụ lục C #61
- Cần xong trước: không
- Ghi chú bàn giao: Done earlier, status updated now. `levels/corridor/level.tscn` has the 23.5 m corridor (Floor 12 x 23.5), walls, SpawnZone, Markers/ReturnZone, Markers/CommandPost, LaneCurve and both navigation regions (normal and the 1.6 m large agent), baked from the nav_source group. Covered by `test_corridor_layout`.

### Tuần 9 (9-15/11)

#### Ngọc (Player & Combat), tuần 9, 30h

##### W9-NG1
- Người: Ngọc
- Tuần: 9 | Giờ ước tính: 3 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Skill Sword Wave (SKL-11)
- Nghiệm thu: 18 SLASH, rộng 3 m, trúng mọi quân; đi qua pipeline sát thương DMG-06
- Cần xong trước: W8-NG1, W8B-NG1

##### W9-NG2
- Người: Ngọc
- Tuần: 9 | Giờ ước tính: 3 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Skill Firebomb (SKL-12), vùng cháy tick BLAST
- Nghiệm thu: 6/s, 2.5 m, 4 s; tick bật cờ hit_by_commander; tick đi qua pipeline DMG-06 (sau này kích hoạt hiệu ứng vũ khí và chịu trần Hazard)
- Cần xong trước: W8-KT2, W8B-NG1

##### W9-NG3
- Người: Ngọc
- Tuần: 9 | Giờ ước tính: 3 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Hệ kháng boss DMG-01..05, miễn taunt/knockback (AI-06, BOSS-01), hiển thị IMMUNE và RESIST
- Nghiệm thu: Bulwark pha 1: Arrow không bắn, Cannon 100%, kiếm 60%
- Cần xong trước: W8-NG2, W8B-NG1

##### W9-NG4
- Người: Ngọc
- Tuần: 9 | Giờ ước tính: 3 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Khóa input BOSS_INTRO (BOSS-18), test đơn vị skill
- Nghiệm thu: Test GUT cho Whirlwind, Sword Wave, Firebomb
- Cần xong trước: W9-NG1, W9-NG2

##### W9-NG5
- Người: Ngọc
- Tuần: 9 | Giờ ước tính: 5 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Trạng thái Slow và DoT trên Enemy và Bulwark (Frost áp được lên boss, ngoại lệ BOSS-01; Burn tick qua dot_remainder)
- Nghiệm thu: Slow 20% 3 s làm mới không cộng dồn; DoT 5 tick đúng tổng; Bulwark nhận Slow nhưng vẫn miễn taunt/knockback
- Tệp liên quan: entities/enemy/enemy.gd, entities/enemy/bulwark.gd, common/health_component.gd
- ID SRS: WPN-05, WPN-06, WPN-08, BOSS-01
- Cần xong trước: W8B-NG1, W9-NG3

##### W9-NG6
- Người: Ngọc
- Tuần: 9 | Giờ ước tính: 4 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: WeaponData và trạng thái vũ khí: Resource WeaponData (range_mult, effect_id, tham số), owned_weapons và equipped_weapon trong RunState (kiếm thường mặc định), tín hiệu weapon_equipped, đổi vũ khí chỉ ở PREP
- Nghiệm thu: Đầu run chỉ có kiếm thường; trao thử vũ khí bằng debug thì equip được ở PREP, bị từ chối ở COMBAT và HAZARD_TRIAL
- Tệp liên quan: mới: common/weapon_data.gd, data/weapons/; entities/commander/commander.gd; common/run_skill_state.gd (nơi lưu trạng thái run)
- ID SRS: WPN-01, WPN-02, WPN-03, EVB-43
- Cần xong trước: W8B-KT1

##### W9-NG7
- Người: Ngọc
- Tuần: 9 | Giờ ước tính: 7 | Nguồn: MỚI
- Trạng thái: Xong
- Ghi chú: sau khi W9-NG1/NG2 (sword_wave, firebomb) và W9-NG6 (data/weapons) vào main, chạy lại `python tools/balance/generate.py` để sinh các .tres đó từ bảng
- Việc: Công cụ dịch bảng cân bằng, phần lõi: script Python (openpyxl) đọc balance.xlsx, sinh CharacterStats, SkillData, TowerData và TowerLevelData x36, EnemyData; dòng chú thích 'sinh tự động', thứ tự khóa ổn định
- Nghiệm thu: Chạy hai lần cho bộ .tres giống hệt; game nạp được các .tres sinh ra; diff git gọn; XpTracker đọc xp_base và xp_step từ CharacterStats (hiện nằm ở GameConfig)
- Tệp liên quan: mới: tools/balance/*.py; common/csv_loader.gd (không dùng, có thể xóa); data/enemies/enemies.csv; autoload/game_config.gd (xp_base, xp_step)
- ID SRS: BAL-02, BAL-03, DAT-07, BL1
- Cần xong trước: W8B-MH1, W9-KT5

##### W9-MH4a
- Người: Ngọc
- Tuần: 9 | Giờ ước tính: 2 | Nguồn: CŨ + ĐỔI NGƯỜI (Mạnh sang Ngọc)
- Trạng thái: Xong
- Việc: apply_pick: ghi vào RunSkillState, gọi StatBlock, phát skill_slots_changed
- Nghiệm thu: Chọn thẻ vào đúng ô, level tăng đúng
- Cần xong trước: W9-KT3

#### Kiệt (Enemy & Wave), tuần 9, 28h

##### W9-KT1
- Người: Kiệt
- Tuần: 9 | Giờ ước tính: 4 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Pha giáp Bulwark (BOSS-09..14)
- Nghiệm thu: Chuyển pha đúng một lần, sát thương dư bị bỏ
- Cần xong trước: W9-NG3, W8-KT2

##### W9-KT2
- Người: Kiệt
- Tuần: 9 | Giờ ước tính: 4 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: BOSS_INTRO và BOSS_COMBAT, spawn boss và hộ tống (SPN-09..12, BOSS-02, 05, 17..21)
- Nghiệm thu: Boss spawn ở giây 0 BOSS_COMBAT; hộ tống 0.5 x budget; mỗi wave boss có ít nhất 1 hộ tống
- Cần xong trước: W8-KT3

##### W9-KT3
- Người: Kiệt
- Tuần: 9 | Giờ ước tính: 2 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: Thêm state REWARD_PICK vào Wave FSM (RWP-01, 06)
- Nghiệm thu: Vào REWARD_PICK khi pending_picks > 0, bỏ qua khi 0; chừa chỗ cho bước màn thắng (WAVE-13)
- Cần xong trước: W9-NG3, W8-KT3

##### W9-KT4
- Người: Kiệt
- Tuần: 9 | Giờ ước tính: 2 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: Thang kẹt boss BOSS-04 rút gọn theo v2.0 (bậc 1 tính lại đường, bậc 2 phá Barricade hoặc tower trên grid, bậc 3 hop; bỏ bậc xuyên hộ tống)
- Nghiệm thu: Boss không bao giờ bị recycle hoặc cull
- ID SRS: BOSS-04
- Cần xong trước: W9-KT2

##### W9-KT5
- Người: Kiệt
- Tuần: 9 | Giờ ước tính: 8 | Nguồn: SỬA
- Trạng thái: Xong
- Việc: Tắt va chạm giữa quân (kể cả boss và Brute): bỏ avoidance và _apply_avoidance, đổi collision layer/mask giữa quân, tách bán kính agent khỏi avoid_radius, xóa avoid_radius/avoid_priority khỏi EnemyData, BossData và bảng; bỏ ally_phase ở NAV-06
- Nghiệm thu: 20 Grunt đi qua cùng một điểm không đẩy nhau; vẫn chỉ 12 con đánh Fortress (slot đánh giữ nguyên); không lỗi console
- Tệp liên quan: entities/enemy/enemy.gd (nav.avoidance_enabled, _apply_avoidance, nav.radius = avoid_radius), enemy.tscn, common/enemy_data.gd, common/boss_data.gd, data/enemies/*, data/bosses/bulwark_boss.tres, autoload/game_config.gd (ally_phase_time)
- ID SRS: EN-16, NAV-02, NAV-06
- Cần xong trước: W9-KT2

##### W9-KT6
- Người: Kiệt
- Tuần: 9 | Giờ ước tính: 3 | Nguồn: MỚI + SỬA
- Trạng thái: Xong
- Việc: Gom thay đổi dùng chung vào một PR: GameConfig (victory_wave, starter_*_slot, starter_sell_unlock_wave, wave_max_enemy_types, weapon_drop_waves, hazard_*, path_check_min_width, boss_point_clear_radius, lbd_elapsed_tolerance), EventBus (EVB-35, EVB-38..46; bỏ tín hiệu cũ), InputMap (thêm hazard_enter, bỏ call_wave)
- Nghiệm thu: Mọi tham số và tín hiệu v2.0 có sẵn để các task sau cắm vào; không còn tham chiếu tới tín hiệu đã bỏ
- Tệp liên quan: autoload/game_config.gd, autoload/event_bus.gd, project.godot (InputMap), data/locale/strings.csv
- ID SRS: 6.3, 6.9, INP-01
- Cần xong trước: W8B-KT2

##### W9-KT7
- Người: Kiệt
- Tuần: 9 | Giờ ước tính: 5 | Nguồn: SỬA
- Trạng thái: Xong
- Việc: Sửa các test hỏng do bỏ đếm ngược PREP, gọi sớm và va chạm giữa quân: test_wave_fsm_runner, test_wave_rewards_runner, test_combat_runner, test_summary_panel, test_hud, test_playtest_arrow/barricade/bulwark_and_crowd/cannon/wave, test_attack_slot_runner, test_barricade_runner, test_bulwark_and_crd_runner, test_phase1_phase2_runner
- Nghiệm thu: Toàn bộ runner liệt kê chạy lại đạt trên hành vi mới; không còn test nào chờ prep_timer hay early_call
- Tệp liên quan: tests/ (liệt kê trong mô tả task)
- ID SRS: mục 7.1 (test 9, 8)
- Cần xong trước: W9-KT5, W8B-KT2

#### Mạnh (Tower & Build), tuần 9, 28h

##### W9-MH1
- Người: Mạnh
- Tuần: 9 | Giờ ước tính: 3 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Đồng hồ boss và Cuồng nộ (BTM-01..04, ENR-01..06, EVB-17, BOSS-43, BOSS-27, 28)
- Nghiệm thu: Hết giờ thì boss_enraged một lần, x1.3, x1.3, x1.5; boss chết cùng frame T=0 không Cuồng nộ
- Cần xong trước: W9-KT2, W8-MH3

##### W9-MH2
- Người: Mạnh
- Tuần: 9 | Giờ ước tính: 7 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: Sửa Fortress bằng Mithril thay cho sửa bằng gold (MTH-01, 03..06, REP-07): bỏ Fortress.quote_repair/repair, BuildService.repair, repair_gold_per_pct và repair_step_*; thêm mithril_repair_pct 0.20; nguồn fortress_repaired đổi sang MITHRIL; uy tín PRS-01..04
- Nghiệm thu: Mỗi viên Mithril hồi 20% max hiệu dụng, kẹp max, từ chối khi đầy máu; mithril = 0 thì từ chối; giao dịch nguyên tử; Emergency repair không đổi; cấp Mithril bằng debug để thử
- Tệp liên quan: entities/fortress/fortress.gd (quote_repair, repair), systems/build/build_service.gd (repair, _min_repair_cost), common/fortress_stats.gd, data/config/fortress_stats.tres
- ID SRS: MTH-01..06, REP-07, PRS-01..04
- Cần xong trước: W8B-KT1, W9-MH1

##### W9-MH3
- Người: Mạnh
- Tuần: 9 | Giờ ước tính: 2 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Gold chỉ huy FRT-02 (hit_by_commander x1.25) và TGT-04 lọc miễn nhiễm
- Nghiệm thu: Grunt wave 1 có cờ cho 5 gold base, không cờ 4
- Cần xong trước: W8-MH3

##### W9-MH4b
- Người: Mạnh
- Tuần: 9 | Giờ ước tính: 2 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: Nối REWARD_PICK end-to-end với màn của Khang (lượt chọn sinh tuần tự: lượt sau chỉ sinh sau khi lượt trước đã phát reward_picked)
- Nghiệm thu: Nhặt được 3 skill chủ động từ XP thật
- ID SRS: RWP-01
- Cần xong trước: W9-KH2, W9-MH4a

##### W9-MH5
- Người: Mạnh
- Tuần: 9 | Giờ ước tính: 10 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: GRID-07 chặn kín đường: hàm thuần trên lưới GridData (ô OCCUPIED, RUINED và ô định xây là vật cản; đường rộng >= 3.2 m; kiểm cả đường tới cổng Fortress và tới boss_melee_point), BuildService từ chối BLOCKS_PATH không trừ gold, kiểm lại lúc xác nhận
- Nghiệm thu: Bố cục thử mất đường tới cổng hoặc tới boss_melee_point thì bị từ chối, gold không đổi; xây lại cùng chỗ không bị kiểm; ô khác vẫn xây được
- Tệp liên quan: levels/corridor/grid_data.gd, systems/build/build_service.gd (_do_build), systems/build/slot_manager.gd
- ID SRS: GRID-07, BLD-10, BOSS-03
- Cần xong trước: W9-KM7

##### W9-MH6
- Người: Mạnh
- Tuần: 9 | Giờ ước tính: 4 | Nguồn: SỬA
- Trạng thái: Xong
- Việc: Sửa các test hỏng do bỏ sửa Fortress bằng gold, còn 3 slot WALL, trần 3 công trình grid: test_build_flow, test_fortress_repair_runner, test_fortress_runner, test_fortress_panel, test_build_service_runner, test_perf_slice, test_slot_zone_runner, test_targeting_runner
- Nghiệm thu: Các runner liệt kê chạy lại đạt; test sửa Fortress đổi sang Mithril; test slot dùng W1-W3
- Tệp liên quan: tests/ (liệt kê trong mô tả task)
- ID SRS: mục 7.1 (test Fortress, tower)
- Cần xong trước: W9-MH2, W9-KM6

#### Khang (UI/UX & Meta), tuần 9, 21h

##### W9-KH1
- Người: Khang
- Tuần: 9 | Giờ ước tính: 6 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: BossIntro SCR-10, HUD-02 thanh HP boss, HUD-04 đồng hồ Cuồng nộ
- Nghiệm thu: Thanh hai đoạn, nhãn CUỒNG NỘ có biểu tượng
- Cần xong trước: W9-KT2, W9-MH1

##### W9-KH2
- Người: Khang
- Tuần: 9 | Giờ ước tính: 6 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Màn REWARD_PICK SCR-17 (3 thẻ, tooltip, Skip xác nhận, Esc chỉ mở Pause RWP-08; cắt Reroll, dòng giải thích tĩnh)
- Nghiệm thu: Chọn bằng chuột; Skip hỏi xác nhận
- Cần xong trước: W9-KT3, W8-MH1

##### W9-KH3
- Người: Khang
- Tuần: 9 | Giờ ước tính: 4 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: HUD theo v2.0: wave_counter bỏ đếm ngược, thêm khóa state HAZARD_TRIAL, hiển thị 'Đợt N / 30' và nhãn 'Endless'; ô Mithril cạnh gold (HUD-20) kèm gợi ý khi Fortress thiếu máu
- Nghiệm thu: Nhận Mithril thì ô viền sáng 0.3 s; không dùng màu làm kênh duy nhất (UI-05)
- Tệp liên quan: ui/hud/parts/wave_counter.gd, ui/hud/parts/gold_label.*, ui/hud/hud.tscn
- ID SRS: HUD-20, 4.1.3
- Cần xong trước: W9-MH2, W8B-KT1

##### W9-KH4
- Người: Khang
- Tuần: 9 | Giờ ước tính: 3 | Nguồn: SỬA
- Trạng thái: Xong
- Việc: Panel Fortress viết lại (PNL-04, PNL-13): một nút 'Sửa bằng Mithril (+20%)', tooltip 'Hồi thừa', xám kèm lý do khi đầy máu hoặc mithril = 0; bỏ nút +10%, +25%, đầy; sửa chuỗi panel.fortress.*
- Nghiệm thu: Nút xám đúng lý do; trạng thái Emergency repair n/3 vẫn hiển thị; panel dùng được ở cả hai chế độ ở PREP (CMD-05)
- Tệp liên quan: ui/panels/fortress_panel.*, data/locale/strings.csv (panel.fortress.*)
- ID SRS: PNL-04, PNL-13
- Cần xong trước: W9-MH2

##### W9-KH5
- Người: Khang
- Tuần: 9 | Giờ ước tính: 2 | Nguồn: SỬA
- Trạng thái: Xong
- Việc: Sửa test giao diện hỏng do đổi HUD và panel Fortress (test_hud, test_hud_speed_heal, test_summary_panel, test_fortress_panel) và thêm test cho nút Bắt đầu wave
- Nghiệm thu: Test HUD chạy lại đạt; nút Bắt đầu wave xám đúng ba lý do
- Tệp liên quan: tests/test_hud*.gd, tests/test_summary_panel.gd, tests/test_fortress_panel.gd
- ID SRS: HUD-19
- Cần xong trước: W9-KH3, W9-KH4

#### Kim (Art/Level/Audio), tuần 9, 25h

##### W9-KM1
- Người: Kim
- Tuần: 9 | Giờ ước tính: 3 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Khung thẻ và hiệu ứng thẻ (SCR-17)
- Nghiệm thu: Thẻ đọc được ở 1280x720
- Cần xong trước: W9-KH2
- Ghi chú bàn giao: Done earlier in commit 02c4efa, status updated now. `ui/screens/reward_card.gd` styles each card by kind (ACTIVE, PASSIVE, STAT frame, band and label variations from the theme) and adds the hover grow, press dip and picked glow.

##### W9-KM2
- Người: Kim
- Tuần: 9 | Giờ ước tính: 3.5 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: VFX Whirlwind, Sword Wave, vùng cháy Firebomb
- Nghiệm thu: VFX đúng bán kính và theo time_scale
- Cần xong trước: W8-NG2, W9-NG1
- Ghi chú bàn giao: Done earlier, status updated now. `art/vfx/skill_fx_manager.gd` plays Whirlwind, Sword Wave and the Firebomb fire zone at the skill's radius, following time_scale; covered by `test_skill_fx`.

##### W9-KM3
- Người: Kim
- Tuần: 9 | Giờ ước tính: 3 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Nhạc boss một bản, AUD-07 cue Cuồng nộ, FBK-07 chuyển pha
- Nghiệm thu: Nhạc boss không bị time_scale
- Cần xong trước: W9-KT1, W9-MH1
- Ghi chú bàn giao: Done earlier, status updated now. The boss track is `MusicLibrary.boss` for BOSS_INTRO and BOSS_COMBAT (no pitch or speed change with time_scale); AudioManager plays the boss_enraged cue as a T1 and dips the music on the phase change; BossFxManager shows the armour break. Covered by `test_audio_manager` and `test_boss_fx`.

##### W9-KM4
- Người: Kim
- Tuần: 9 | Giờ ước tính: 2 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: VFX Cuồng nộ FBK-11 (lõi đỏ, hơi nước)
- Nghiệm thu: Không dùng blend khi che; giảm nhấp nháy tôn trọng ACC-06
- Cần xong trước: W9-MH1
- Ghi chú bàn giao: Done earlier, status updated now. `art/vfx/boss_fx_manager.gd`: on enrage the core turns red and brighter and steam vents from the shoulders; the pulse holds steady with Reduce flashing and stays under 3 a second. Covered by `test_boss_fx`.

##### W9-KM5
- Người: Kim
- Tuần: 9 | Giờ ước tính: 1.5 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Camera BOSS_INTRO tự lia tới boss trong 4 s game time, khóa dịch tay, hết intro về khung của state kế (CAM-11, BOSS-17)
- Nghiệm thu: Camera lia mượt tới boss rồi về khung đúng state kế
- Cần xong trước: W9-KT2
- Ghi chú bàn giao: Done earlier, status updated now. `systems/camera/camera_rig.gd` glides to the boss during BOSS_INTRO (4 s game time), blocks manual panning, then frames the next state. Covered by `test_camera_flow`.

##### W9-KM6
- Người: Kim
- Tuần: 9 | Giờ ước tính: 5 | Nguồn: SỬA
- Trạng thái: Xong
- Việc: Hành lang 23.5 m phần 2: đặt lại 3 slot WALL W1-W3 trên mặt tường (xóa W4-W6), camera_bounds và size camera nhìn trọn bề ngang, boss_melee_point (cách mặt tường 1.6-2.0 m), kiểm command_post
- Nghiệm thu: Chỉ còn W1-W3; camera Frontline và overview thấy trọn bề ngang; Bulwark tới được boss_melee_point
- Tệp liên quan: levels/corridor/slots_layout.tscn, levels/corridor/level.tscn (Markers/BossMeleePoint), systems/camera/camera_bounds.gd
- ID SRS: SLOT-05, BOSS-40, CAM-04
- Cần xong trước: W8B-KM1
- Ghi chú bàn giao: Done earlier, status updated now. `levels/corridor/slots_layout.tscn` has only W1-W3 on the wall; Markers/BossMeleePoint is in the level and the boss reaches it (`test_nav_rebake_runner`, `test_large_agent_layouts`); the camera bounds and sizes show the whole width (checked again in W11-KM7).

##### W9-KM7
- Người: Kim
- Tuần: 9 | Giờ ước tính: 7 | Nguồn: SỬA + MỚI
- Trạng thái: Xong
- Việc: GridData của map: 9 hàng (tâm 0, +-2.5, +-5, +-7.5, +-10), corridor_width 23.5, bỏ hẳn no_build_lane và GRID-03 cũ, thêm GRID-08 vùng cấm quanh boss_melee_point (boss_point_clear_radius 3.2 m), kiểm starter_arrow_slot và starter_cannon_slot (SLOT-05)
- Nghiệm thu: Số ô sinh ra đúng GridData; không ô nào trong spawn_zone, return_zone hay vùng cấm boss; hai ô tham chiếu hợp lệ; test_grid_data, test_ground_grid, test_ground_grid_view chạy lại đạt với lưới mới
- Tệp liên quan: levels/corridor/grid_data.gd, grid_data.tres, ground_grid.gd; tests/test_grid_data.gd, test_ground_grid*.gd
- ID SRS: GRID-01..05, GRID-08, SLOT-05
- Cần xong trước: W9-KM6
- Ghi chú bàn giao: Done earlier, status updated now. `levels/corridor/grid_data.gd` and `grid_data.tres`: corridor_width 23.5, the row offsets, no no_build_lane, the GRID-08 clear zone around the boss point (GameConfig.boss_point_clear_radius) and the starter slot checks. Covered by `test_grid_data` and `test_ground_grid`.

### Tuần 10 (16-22/11)

#### Ngọc (Player & Combat), tuần 10, 45h

##### W10-NG1
- Người: Ngọc
- Tuần: 10 | Giờ ước tính: 5 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Bị động và thẻ stat qua StatBlock: Sharpness, Armored, Lifesteal, Trạm hồi phục (SKL-26); thẻ stat Thể lực, Tinh thông (SKL-13..15); cắt Lightstep, Focus, Bền thành
- Nghiệm thu: Sharpness L3 +24%; Armored L3 22%; Lifesteal L3 3.5% (số sau cân bằng tuần 12, ban đầu 15% và 1.5%); SKL-26 hồi 15, 20, 25 HP/s ở level 1, 2, 3 qua StatBlock
- Cần xong trước: W9-MH4b, W9-NG3

##### W10-NG2
- Người: Ngọc
- Tuần: 10 | Giờ ước tính: 2 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Kiểm skill với boss (kháng, cờ hit_by_commander)
- Nghiệm thu: Firebomb 100% lên Bulwark pha 1
- Cần xong trước: W10-NG1

##### W10-NG5
- Người: Ngọc
- Tuần: 10 | Giờ ước tính: 4 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: Backend 2: bảng saves có revision, API đọc/ghi profile và meta, kiểm tra revision và device_id (ACCT-04, 06)
- Nghiệm thu: Ghi và đọc đúng, revision tăng một mỗi lần ghi, tài khoản khác không đọc được; flags (gồm tutorial_done) nằm trong dữ liệu đồng bộ
- ID SRS: ACCT-04
- Cần xong trước: W9-MH4b
- Ghi chú bàn giao: Added `006_saves.sql` with own-row RLS, restricted column grants, server timestamps and stale-revision rejection. `AccountApi.pull_save() -> {ok, revision, device_id, updated_at, data}`; `push_save(revision, device_id, data) -> {ok, conflict, revision}`; `data_for_sync()` deep-copies profile/meta/flags, including flags.tutorial_done, and excludes run_flag. Khang (@WhoKeng) owns revision comparison, save.conflict.bak, retry and sync UI states in week 11; CloudSaveRepository TODO remains for that work. Uses save envelope metadata from PR #187. Migration 007 adds server validation for save objects, payload size, integer counts, meta caps and nonnegative revisions. Expanded live suite: dev 90 passed and demo 86 passed, both temporary accounts deleted on each project. Offline submit/account runner: 51 passed; save hooks: 72 passed; save repository: 68 passed without teardown leaks. Migrations 005–007 confirmed on both projects.

##### W10-NG6
- Người: Ngọc
- Tuần: 10 | Giờ ước tính: 7 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: Backend 3: nộp điểm, một dòng tốt nhất mỗi tài khoản, kiểm tra hợp lý (LBD-06), lọc theo game_version, top 50 và hạng của tôi (LBD-01..08); migration 005 nới ràng buộc thành run_elapsed + 1 >= 15 x waves_cleared
- Nghiệm thu: Từ chối điểm vô lý (40 wave trong 100 s); lượt thật chạy nhanh nhất vẫn được nhận (AC9); xếp đúng LBD-04
- Tệp liên quan: backend/001_init.sql:76-77 (leaderboard_min_time), mới: backend/005_*.sql, backend/README.md
- ID SRS: LBD-01..08, LBD-06, AC9
- Cần xong trước: W6-NG8
- Ghi chú bàn giao: Added `005_leaderboard_tolerance.sql`, bounded top/own-rank RPCs, AuthService.fetch_leaderboard()/submit_score() and a save-gated in-memory retry queue. All three ending types qualify only for signed-in wave-1 runs; interrupted/recovered runs are excluded. Kiệt (@kiezroth): GameConfig.game_version defaults to 1.0.0. Khang (@WhoKeng): existing leaderboard UI contract is implemented; only its completed TODO was removed. Other heal/weapon UI TODOs remain outside scope. Migration 007 rejects negative/nonfinite elapsed time. Expanded live suite: dev 90 passed and demo 86 passed, including direct submit_score(), invalid data and RLS. Offline submit/account runner: 51 passed without BOOT warning; leaderboard/account UI: 17 passed; headless main starts without errors. SaveManager correlates successful writes with the exact RunEnd summary, unaffected by later save failures. RunState.start_run() supplies the missing production start signal. W11-MH6 now owns full-flow integration verification rather than another hook. This branch depends on PR #187 and includes current main's save hooks without creating a commit.

##### W10-NG7
- Người: Ngọc
- Tuần: 10 | Giờ ước tính: 2 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Nối lõi hồi máu với Trạm hồi phục thật (thay trạm giả), test HT1..HT5 và test input camera (CM4)
- Nghiệm thu: HT1..HT5 đạt với trạm thật; CM4 đạt
- Cần xong trước: W8-MH5
- Ghi chú bàn giao: HUD nhận trạng thái, lý do khóa, countdown, tốc độ hồi và số trạm thật qua EventBus. Playtest F6: `tests/test_playtest_heal_channel.tscn`; có preset, cấp bị động 0..3, pause và hộp thoại; dùng save trong bộ nhớ và tắt backend. Runner `test_heal_status_runner`, `test_heal_channel` và `test_camera_flow` đạt; walkthrough có render đã kiểm tra HUD và chuyển ngữ cảnh.

##### W10-NG8
- Người: Ngọc
- Tuần: 10 | Giờ ước tính: 6 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Công cụ dịch phần 2: hoàn thiện sinh WaveScript, WaveRewardTable và kiểm lỗi bảng (báo dòng và cột, không ghi file nào khi lỗi); chuyển .tres wave sang sinh từ bảng. WeaponData đã sinh từ phần trước; enemies.csv và CsvLoader đã xóa ở tuần 9
- Nghiệm thu: Xóa một ô trong sheet towers hoặc ghi số âm thì công cụ báo đúng dòng, cột và không ghi file nào (BL2); .tres cũ được thay bằng bản sinh tự động
- Tệp liên quan: tools/balance/*.py; data/weapons/, data/waves/wave_script.tres, data/waves/wave_rewards.tres
- ID SRS: BAL-02, BAL-04, BAL-06, BL2
- Cần xong trước: W9-NG7, W10-KT7, W10-MH9
- Ghi chú bàn giao: Kiệt (`endervia`): `common/wave_script.gd` dùng mảng entry phẳng vì parser không hỗ trợ `[sub_resource]`; không đổi sang `Array[WaveScriptEntry]`. `get_wave(w)` trả `{enemy_type, count, is_escort}` độc lập với mảng thời lượng; thời lượng/hệ số dùng index `w - 1`, thiếu thì dùng `GameConfig.lbd_min_seconds_per_wave`/1.0. `EnemyData` đã thêm 15 export trait và sinh lại bốn resource quân hiện có; xử lý AI còn TODO(endervia), chưa hoàn tất hành vi trait. Wave rewards chỉ thêm AUTO-GENERATED; workbook, wave_table.tres và scale_config.tres giữ nguyên. Generator --check: 0 files would change, không còn cảnh báo bỏ cột trait; 52 test Python đạt, gồm main ghi file thật trong bản sao tạm. Đã kiểm header/khóa dòng trùng cho mọi generator, miền enum số và đủ cấp tower; alias tương thích nằm ở tools/balance/aliases.json. Runner BAL đã mở rộng đủ tower/EnemyData/số âm và kiểm resource khác (771 PASS); còn BL4 về lựa chọn nguồn gameplay chờ Kiệt tích hợp spawner. Tài khoản bàn giao: Mạnh kieroth, Kim kimvux, Khang whokeng, Kiệt endervia

##### W10-NG9
- Người: Ngọc
- Tuần: 10 | Giờ ước tính: 5 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Vũ khí qua StatBlock: range_mult nhân sword_range, Swift (tốc độ đánh x1.5, tầm x0.7, combo_window giữ nguyên), Rampage (+10%/+25%/+50% dealt_mult theo tỷ lệ máu); đổi vũ khí đổi model trên tay
- Nghiệm thu: WP6, WP7 đạt; đổi vũ khí ở PREP có hiệu lực ngay
- Tệp liên quan: entities/commander/commander.gd, common/stat_block.gd, common/character_stats.gd
- ID SRS: WPN-09, WPN-10
- Cần xong trước: W9-NG6, W8B-NG1
- Ghi chú bàn giao: Swift and Rampage retain their existing behavior. Weapon changes now replace the mounted model and restore the default sword for empty model fields. @kimvux: add weapon_mount to the right forearm attachment and weapon_default_model to FoxSword in contents/assets/characters/fox_commander/fox_commander_model.tscn; populate WeaponData.model later. Missing groups warn once when a custom model is requested and retain the default sword. Generated weapon resources remain unchanged. The weapon runner verifies model replacement using an isolated fixture while the art groups are unavailable.

##### W10-NG10
- Người: Ngọc
- Tuần: 10 | Giờ ước tính: 8 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Hazard Trial phía chỉ huy: bản sao chỉ số (HP, level, skill, StatBlock, vũ khí, cooldown) và bỏ khi ra; chết trong phòng không phải chết thật (không commander_died); khóa Tab/Recall; trần sát thương 10% theo con nhiều máu nhất (boss chỉ tính core_hp) áp cho mọi nguồn; không Emergency repair, không Trạm hồi phục
- Nghiệm thu: Vào phòng 70/100 HP, mất 50, ra ngoài vẫn 70; đòn 80 vào con 500 HP chỉ gây 50; chết trong phòng không kết thúc run
- Tệp liên quan: entities/commander/commander.gd, mode_switch.gd, heal_channel.gd, common/damage_info.gd (hook trần từ W8B-NG1)
- ID SRS: HZT-05, HZT-06, HZT-10, DEAD-05, DEAD-11
- Cần xong trước: W10-KT4, W8B-NG1, W9-NG6
- Ghi chú bàn giao: HazardTrialState stores precise HP, max HP, DoT remainder, deep StatBlock modifiers, skill slots/levels/cooldowns, commander cooldowns/status, equipped weapon and chain cooldown in RunState.hazard_session. Emit hazard_trial_entered before room combat; the first commander hit scans the enemy group once after room enemies spawn. Boss references use max_core_hp. Emit hazard_trial_exited to restore the snapshot and clear the session; run_ended and node removal also clear the process-wide cap hook.
- Ghi chú bàn giao: @Ender-Via: HAZARD_TRIAL is appended to Enums.WaveState. The room system must listen to existing EventBus.commander_hp_changed(0, max_hp), determine DIED, emit hazard_trial_exited and return to PREP. Room death deliberately emits no commander_died, starts no death animation and leaves is_dead false. Returning from HAZARD_TRIAL to PREP skips the 35% heal. No EventBus signals were added; room spawning, rewards and result selection remain with the room system.
- Ghi chú bàn giao: @WhoKeng: strings.csv adds hud.mode.denied.hazard for mode_switch_denied(HAZARD, 0). Tab/Recall are denied; Frontline Emergency Repair and station healing retain their existing guards. Commander TRUE damage now reaches the final cap, while projectile impacts already reach DamageCalc.resolve through enemy/boss receivers. The previously absent Chain Lightning producer now sends each bolt through those same receivers, uses RunState.chain_cd and excludes recursive weapon effects; remaining weapon-effect integration stays in its assigned task.
- Ghi chú bàn giao: tests/test_hazard_commander_runner.tscn covers restoration, lazy cached caps, boss core HP, room death, action locks, PREP healing, every requested damage source and cleanup. All new scripts include generated .uid files.

##### W10-MH5
- Người: Ngọc
- Tuần: 10 | Giờ ước tính: 4 | Nguồn: CŨ + ĐỔI NGƯỜI (Mạnh sang Ngọc)
- Trạng thái: Xong
- Việc: Trạm hồi phục phần 2: chuẩn hóa sát thương nhận ceil(raw / dmg_mult^0.5), EVB-34, nối panel, test HT6..HT12 (HLT-09)
- Nghiệm thu: Đòn raw 17 ở wave 10 gây 14; hút máu không bị chuẩn hóa
- Ghi chú: TODO(Rawisl) ở entities/tower/heal_station.gd
- Cần xong trước: W8-MH5
- Ghi chú bàn giao: HealStation chuẩn hóa DamageInfo/int tại lúc trúng theo wave_manager và heal_tower_dmg_norm_exp; giữ nguyên hit dùng chung và đường drain. Panel nhận EVB-34 và tốc độ thật từ HealChannel qua heal_status_updated; mỗi sự kiện kho render một lần. Đã chặn sát thương ngoài SceneTree và bỏ reflection khi sao chép hit. Runner heal station 90/90, heal status 130/130, heal channel 204/204, ETG 27/27, panel HT12 12/12. F6 panel giữ preview để bấm 1/2/3; chạy tự động thêm -- --run-tests. TODO phân biệt cạn kho với bị phá giữ lại và gán kiezroth để nối cảnh báo sau. PR thông báo Mạnh (@kiezroth) và Khang (@WhoKeng).

##### W10-MH6
- Người: Ngọc
- Tuần: 10 | Giờ ước tính: 2 | Nguồn: CŨ + ĐỔI NGƯỜI (Mạnh sang Ngọc)
- Trạng thái: Xong
- Việc: save.json thêm revision, updated_at, device_id (ACCT-04)
- Nghiệm thu: Revision tăng 1 mỗi lần ghi; save cũ thiếu trường vẫn đọc được
- Cần xong trước: W10-MH1
- Ghi chú bàn giao: Envelope ghi revision +1, updated_at UTC và UUID v4 khi thiếu device_id; chỉ cập nhật metadata bộ nhớ sau repository trả OK. Không đổi save_version/checksum của data. Runner repository 68/68, atomic 128/128 assert; có kiểm tra legacy, reload, ghi lỗi/retry và timestamp bằng đồng hồ giả, không chờ wall clock hoặc đọc metadata nội bộ. Timestamp production vẫn dùng UTC hệ thống. Giữ TODO CloudSaveRepository cho tuần 11; các TODO Rawisl ngoài phạm vi (leaderboard, icon vũ khí, cooldown chain lightning) chưa xử lý. Godot 4.7.2 chạy main.tscn có render 300 frame, exit 0, không lỗi runtime; test dùng APPDATA riêng dưới .godot/test-profile. Các ca save lỗi cố ý phát push_error và runner save còn cảnh báo resource/RID lúc thoát. PR thông báo Mạnh (@kiezroth).

#### Kiệt (Enemy & Wave), tuần 10, 48h

##### W10-KT1
- Người: Kiệt
- Tuần: 10 | Giờ ước tính: 3 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: RunLoading 8 bước (RUN-01, APL-01..04) trên RunState có sẵn; áp meta; gọi bước đặt trụ có sẵn hoặc tutorial (A: W10-MH10)
- Nghiệm thu: RunLoading < 5 s, start_wave = 1, gold 0
- Tệp liên quan: ui/screens/run_loading.gd, systems/run/
- Ghi chú: sau init_from_config gọi SaveManager.record_run_start(start_wave, start_mult)
- ID SRS: 3.2.1
- Cần xong trước: W8B-KT1, W8-KT1

- Ghi chú bàn giao: RunLoading builds the run config with `RunLoader.build_config` (meta shop levels from the save, a new non-zero seed), loads main.tscn on a thread while the bar fills, and hands the config over; RunState takes it in `_enter_tree`, so the wave manager and gold start from it. Before the first PREP RunState puts the config on the Fortress (max HP, full), the commander (meta HP as a `meta` StatBlock add, full) and Emergency repair (heal bonus), then writes the run flag. WaveManager reads `run_seed` and the meta gold bonus from RunState. Starter towers: RunState calls `BuildService.place_starter_towers()` when start_wave = 1 and tutorial_done; Mạnh (@kiezroth) adds that method in W10-MH10 (TODO in run_state.gd). The commander is still spawned by CommanderSpawner. Run scene reached in about 3 s headless. Runner `tests/test_run_lifecycle_runner.tscn`.
##### W10-KT2
- Người: Kiệt
- Tuần: 10 | Giờ ước tính: 4 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: Kết thúc Run END-01..06, dữ liệu RunEnd (Cấp Chỉ huy, run_commander_kills, run_elapsed theo RUN-02, run_seed, cờ lượt khôi phục cho LBD-02, LBD-05); thêm run_result DEFEAT/SURVIVED tách khỏi end_type
- Nghiệm thu: Thua cùng frame ghi FORTRESS_DESTROYED xử lý một lần; run_elapsed chỉ tính COMBAT và BOSS_COMBAT; RunEnd có run_result; GameState.abandon_run và quit_from_run (đang là TODO) đi qua RunState và phát run_ended
- Tệp liên quan: systems/run/, autoload/game_state.gd (abandon_run, quit_from_run), ui/screens/run_end.gd
- ID SRS: END-01..06, RUN-02
- Cần xong trước: W8-MH3, W8B-KT1

- Ghi chú bàn giao: run_result is DEFEAT or SURVIVED only (SURVIVED once the victory wave was cleared, whatever the end type); `RunState.get_run_result()` is also used by the pause snapshot. The summary adds `new_record` (against best_by_start of the run's start wave, read before the save adds the run) and `recovered` (always false from RunState; the leaderboard already skips recovered runs). Same-frame losses, run_elapsed in COMBAT and BOSS_COMBAT only, and abandon/quit through RunState were already on main and are now covered by the runner. damage_by_tower_type and unlocked_starts stay TODO on the RunEnd screen. Khang (@WhoKeng): small change in `game_state.gd` (run_snapshot) and the new_record TODO removed from `run_end.gd`.
##### W10-KT3
- Người: Kiệt
- Tuần: 10 | Giờ ước tính: 3 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: FRENZY, marker, giới hạn cứng (EN-01..03, WAVE-05, NAV-13, NAV-12)
- Nghiệm thu: Wave không treo quá 300 s
- Cần xong trước: W8-KT1

- Ghi chú bàn giao: The straggler clock now runs per wave in WaveManager from the last spawn (it used to be each unit's own lifetime): marker at straggler_marker_time, FRENZY at frenzy_time, and at wave_hard_cap every unit left that is not a boss is removed as a cull (no gold, prestige or kill) so the wave ends. Being sent back does not reset the clock. FRENZY is for good: kept through spawning again and stagger, taunt is ignored, bosses never enter it (`Enemy.enter_frenzy`, `Enemy.mark_straggler`, `Enemy.cull`). Runner `tests/test_stuck_ladder_runner.tscn`.
##### W10-NG3
- Người: Kiệt
- Tuần: 10 | Giờ ước tính: 4 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: Thang kẹt MVP (NAV-01..06, 08, 09, 14 log) theo v2.0 (không ally_phase; thêm NAV-15 bị chặn kín thì nhắm công trình gần nhất)
- Nghiệm thu: Kẹt giả lập đi đúng bậc; xếp hàng không tính kẹt; chỉ huy đứng ở điểm hẹp không làm quân bị recycle
- Tệp liên quan: entities/enemy/enemy.gd (khối stuck), entities/enemy/bulwark.gd
- ID SRS: NAV-15
- Cần xong trước: W9-KT5

- Ghi chú bàn giao: Stuck ladder in `Enemy.check_stuck`, every 0.5 s while ADVANCE, CHASE or FRENZY: no 0.5 m progress along the navmesh path in 3 s asks for a new path; still stuck 3 s later, or stuck for the third time, sends the unit back to a spawn zone point (`WaveManager.random_spawn_zone_point`, HP and FRENZY kept); once sent back recycle_max times it is removed as a cull. 10 s of normal progress resets the ladder. WAIT, ATTACK, STAGGER, spawn grace, arriving and the commander standing in front never count. Knockback off the navmesh snaps back; a fall goes to the nearest navmesh point behind, the second fall sends the unit back. With no path to its target the unit attacks the nearest ground tower or Barricade and goes back to its normal targets once the Fortress can be reached. Sent back, removed and hard cap go to `Log.warn` (tag nav) with type, position, wave, state, path left, FRENZY and run seed; `Enemy.stuck_cull_count` counts the removals. Bosses keep their own ladder. Not done here: the 20-wave run at x3 for the cull rate, and the blocked-path case is only checked in a level with a navmesh, not in the runner. Bulwark TODO to move the structure pick into BulwarkBrain stays for later.
##### W10-NG4
- Người: Kiệt
- Tuần: 10 | Giờ ước tính: 2 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: TIME-06 tự hạ x2 + ALR-10
- Nghiệm thu: FPS < 30 trong 3 s ở x3 thì hạ x2
- Cần xong trước: W8-KT1

- Ghi chú bàn giao: `TimeManager.check_frame_rate` drops x3 to x2 when the frame rate stays under fps_downscale_floor for fps_downscale_duration real seconds, outside Pause, and sends alert_requested T2 with `alert.fps_downscale` (new string). Only x3 is lowered. Ngọc owns time_manager.gd; Khang owns strings.csv.
##### W10-KT4
- Người: Kiệt
- Tuần: 10 | Giờ ước tính: 3 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: State HAZARD_TRIAL trong Wave FSM (PREP -> HAZARD_TRIAL -> PREP cùng wave, không hồi 35% và hồi tower lần hai); thêm vào Enums.WaveState từ cuối; TimeManager, camera, HUD nhận state mới
- Nghiệm thu: Ra khỏi phòng không chạy lại việc đầu PREP; tua x1/x2/x3 dùng được trong phòng và vào/ra phòng không làm TimeManager đổi mức tua
- Tệp liên quan: common/enums.gd:6 (WaveState, thêm HAZARD_TRIAL ở cuối), systems/wave/wave_manager.gd, autoload/time_manager.gd
- ID SRS: 3.3.1, TIME-02, TIME-08
- Cần xong trước: W9-KT3, W9-KT6

- Ghi chú bàn giao: `WaveManager.enter_hazard_state()` and `leave_hazard_state()` switch PREP to HAZARD_TRIAL and back to the same PREP without running start_prep again (no new spawn queue, tallies, offer or hazard_used reset). The commander already skips its PREP heal after the room; BuildService now skips the tower heal too (Mạnh). TimeManager does not change the speed on either state, and the speed buttons only lock BOSS_INTRO, SUMMARY and REWARD_PICK, so x1/x2/x3 work in the room.
##### W10-KT5
- Người: Kiệt
- Tuần: 10 | Giờ ước tính: 8 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Hazard Trial phía wave: điều kiện vào (PREP, một lần mỗi wave, Frontline, không Pause hay hộp thoại), chọn nhóm 5 quái (mỗi loại >= 1, RNG riêng hash(run_seed,'hazard',wave); wave boss = boss + 4 hộ tống), sinh quân vào hazard_room, phân xử kết quả cuối frame DIED > WON > LEFT, trả gold, XP, Mithril khi rời phòng, không đụng spawn_queue, uy tín, run_kills
- Nghiệm thu: HZ1, HZ2, HZ5, HZ6 đạt; thắng phòng được Mithril và sửa Fortress được; boss trong phòng không rơi vũ khí và không +1 Emergency repair; Pause trong phòng không rời phòng, Abandon hoặc Quit trong phòng chốt run và mất thưởng chưa nhận (HZT-12)
- Tệp liên quan: mới: systems/hazard/ (hoặc systems/wave/), systems/xp/xp_tracker.gd, systems/wave/wave_manager.gd
- ID SRS: HZT-01, 02, 04, 07, 08, 09, 13, 15, 16; GLD-10; XP-06; MTH-02
- Cần xong trước: W10-KT4, W10-NG10, W10-KM8, W8B-KT1

- Ghi chú bàn giao: New `systems/hazard/hazard_trial.gd`, created by WaveManager. Each new PREP builds the group (`build_group`: 5 units from the wave's composition, each type at least once, the rest by count with an RNG seeded by run seed, 'hazard' and the wave; a boss wave gives the boss plus 4 escorts) and sends hazard_trial_offered with the Mithril for a win. hazard_enter_requested is checked again (PREP, not used, Frontline, not paused, no dialog, a room in the level); entering moves the commander to the room's CommanderSpawn, spawns the group on the pads at this wave's scale and sends hazard_trial_entered and hazard_trial_progress. Results are settled at the end of the frame, DIED over WON over LEFT; leaving puts the commander back, sends hazard_trial_exited, then pays the room gold (kill gold of the wave plus boss gold when the boss died, with the gold bonus, no clear bonus) to GoldManager, the XP to XpTracker and Mithril on WON, sets hazard_used and returns to PREP. Room units do not send enemy_died, so the wave, prestige, run kills and boss count never see them; the room boss does not send boss_defeated (no prestige, repair charge or weapon). Ending the run in the room drops the room and its rewards. The group comes from the generated composition until scripted waves land (W11-KT9); self-destructing, Captain and Undead rules wait for the traits (W10-KT7). Runner `tests/test_hazard_trial_runner.tscn`.
##### W10-KT6
- Người: Kiệt
- Tuần: 10 | Giờ ước tính: 4 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Hazard Trial AI trong phòng: quân chỉ nhắm chỉ huy; boss trong phòng có pha giáp nhưng không BOSS_INTRO, boss_timer, Cuồng nộ
- Nghiệm thu: Quân trong phòng không tấn công tower; Bulwark trong phòng không đếm giờ
- Tệp liên quan: entities/enemy/enemy.gd, entities/enemy/bulwark.gd
- ID SRS: HZT-03, HZT-14
- Cần xong trước: W10-KT5

- Ghi chú bàn giao: Room units (`Enemy.in_hazard_room`) only target the commander, never a tower, Barricade or Fortress, and the stuck ladder skips them. The room boss gets `in_hazard_trial`, which the Bulwark already uses for its room behaviour; no BOSS_INTRO, boss timer or Enrage is started for it. Battle Cry still taunts room units.
##### W10-KT7
- Người: Kiệt
- Tuần: 10 | Giờ ước tính: 6 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: EnemyData thêm trait (is_stealth, explode_*, invuln_*, is_charger/impact_*, revive_*) và WaveScript Resource; hàm tra kịch bản theo wave
- Nghiệm thu: Mọi trường mặc định 'tắt'; code xử lý theo trait, không rẽ nhánh theo tên loại
- Tệp liên quan: common/enemy_data.gd, entities/enemy/enemy.gd, mới: common/wave_script.gd
- ID SRS: 3.7.1, EN-27, SPN-13
- Cần xong trước: W9-KT5
- Ghi chú bàn giao: WaveScript, the 15 trait exports in EnemyData and the generated trait columns were already in. EnemyData now has `traits` (stealth, explode, undying, revive, charge, in the HUD order) built from the flags, so EnemyTraits reads real data; every flag is off by default and grunt, archer and brute have none. Each PREP sends wave_preview_ready (before PREP itself, and once more after the first PREP so the HUD gets it) with `WaveManager.get_wave_plan()`: exactly the units queued for the wave plus the boss on a boss wave, so the preview follows the WaveScript once the spawner reads it. What each trait does (stealth, Knight, Undead, explosions, the Brute charge) is W11-KT7, W11-KT8 and W11-KT9 (TODO in enemy_data.gd). Runner `tests/test_enemy_traits_runner.tscn`.

##### W10-KT8
- Người: Kiệt
- Tuần: 10 | Giờ ước tính: 3 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Sniper và Rider: dữ liệu, scene, hành vi (Sniper tầm hơn Arrow cấp 1, dừng bắn như Archer; Rider chạy nhanh)
- Nghiệm thu: Sniper bắn từ ngoài tầm Arrow cấp 1; Rider cận chiến như Grunt
- Tệp liên quan: entities/enemy/ (mới sniper.*, rider.*), data/enemies/
- ID SRS: EN-19, EN-21
- Cần xong trước: W10-KT7

- Ghi chú bàn giao: Sniper and Rider rows added to the enemies sheet of balance.xlsx (only that sheet's XML changed; the build_cost Power Query and the other sheets are untouched, which openpyxl would not keep) and generated into data/enemies/sniper.tres and rider.tres. Sniper: ranged PIERCE, attack_range 17 against 14 for the level 1 Arrow, Archer targets, uses the Archer script so it stops and shoots. Rider: melee SLASH like the Grunt with the Grunt's targets, move_speed 6 against 3.5. The numbers are first values for Mạnh to balance. Scenes entities/enemy/sniper.tscn and rider.tscn use Kim's sniper_model and rider/rider_model from W10-KM11; the Rider's anim_walk is the seated simulation/Sit_Chair_Idle clip, as the model note asks. WaveManager maps both ids to their scenes; neither is in a wave yet: the WaveScript rows come with the wave script work. Names in strings.csv (Khang). Runner `tests/test_sniper_rider_runner.tscn`.
##### W10-KT9
- Người: Kiệt
- Tuần: 10 | Giờ ước tính: 8 | Nguồn: MỚI
- Trạng thái: Đang review (PR #192), SRS mục 3.8.2.1 chờ nhóm duyệt
- Việc: Bulwark thêm Đánh thường, Stomp x3 và Combo khi đánh chỉ huy; tâm mọi Stomp dời tới điểm chùy nện; AI chọn hành động bằng điểm số (utility): các đòn, đuổi, quay, và bỏ chỉ huy để tiến lên đập công trình khi chỉ huy đứng ngoài tầm; mở khóa đòn theo lần xuất hiện; boss quay về phía công trình trước khi Stomp; Hazard Trial quay nhanh gấp đôi. Đổi kèm: nhịp Stomp 2.5 s thành 3.0 s, sát thương các chuỗi đòn trong BossData
- Nghiệm thu: runner `tests/test_bulwark_combo_runner.tscn` qua hết; ở `tests/test_bulwark_ai.tscn` chỉ huy đứng trước mặt thì bị đánh, chạy vòng sau lưng thì boss bỏ đi phá trụ; các runner boss và wave cũ vẫn qua
- Tệp liên quan: entities/enemy/bulwark.gd, entities/enemy/bulwark_brain.gd (mới), common/boss_data.gd, tests/test_bulwark_*
- ID SRS: BOSS-04, BOSS-06, BOSS-07, BOSS-40, BOSS-44..50, HZT-14, FBK-06, test Boss 9..13
- Cần xong trước: W9-KT1

#### Mạnh (Tower & Build), tuần 10, 38h

##### W10-MH1
- Người: Mạnh
- Tuần: 10 | Giờ ước tính: 4 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Save atomic + checksum + .bak (SAV-01..06, 10..14, 19; FLOW-01, 02, 07)
- Nghiệm thu: Xóa save.json thì nạp từ .bak; ghi dưới 50 ms; flags.tutorial_done có mặc định false
- Cần xong trước: W9-MH2, W7-KH2

##### W10-MH2
- Người: Mạnh
- Tuần: 10 | Giờ ước tính: 2 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: SAV-04 nối SUMMARY, RunEnd, shop (và nối khi tutorial_done bật)
- Nghiệm thu: Ghi save xong mới hiển thị SUMMARY
- Cần xong trước: W10-MH1
- Ghi chú: phần shop ghi save trong W10-MH4 (mua ở MetaShop gọi save); ghi run_flag lúc bắt đầu run chờ W10-KT1 gọi SaveManager.record_run_start (TODO(Ender-Via) ở systems/run/run_state.gd); tutorial gọi SaveManager.mark_tutorial_done() ở W11-NG1

##### W10-MH3
- Người: Mạnh
- Tuần: 10 | Giờ ước tính: 3 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: Thưởng boss BRW-01, 02, 04, 06, 07 theo WaveRewardTable (boss_gold = 100 x gold_mult(w), không clear_mult, không hệ số chỉ huy)
- Nghiệm thu: Diệt sau Cuồng nộ: boss_gold và prestige x 0.5; +1 lượt tối đa 3
- ID SRS: BRW-01
- Cần xong trước: W9-MH1, W10-MH7
- Ghi chú: boss phát 0 gold và 0 uy tín qua enemy_died; gold boss (đã nhân Cuồng nộ) hiện số nổi lúc boss chết và cộng vào ví ở SUMMARY cùng uy tín boss; gold_pct_total vẫn 0 tới khi meta nối (TODO(Ender-Via) ở systems/wave/wave_manager.gd)

##### W10-MH4
- Người: Mạnh
- Tuần: 10 | Giờ ước tính: 3 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: MetaShop backend (SHP-05..09, 4 mục: FORT_HP, GOLD_PCT, CMD_HP, EMG_REPAIR; không STARTER_KIT hay UNLOCK_WAND)
- Nghiệm thu: Mua nguyên tử, không nhảy cấp
- Cần xong trước: W9-MH2, W10-MH1
- Ghi chú: service sống trong màn MetaShop; modifier cho RunLoading ở MetaUpgrades.get_run_modifiers (W10-KT1 gọi)

##### W10-MH7
- Người: Mạnh
- Tuần: 10 | Giờ ước tính: 6 | Nguồn: MỚI + SỬA
- Trạng thái: Xong
- Việc: Resource WaveRewardTable và sheet wave_rewards: gold_mult(w), xp_mult(w), mithril_reward(w); nối công thức gold/XP/boss gold theo bảng (kill_gold = gold_reward x gold_mult x hệ số chỉ huy một lần; XP-01)
- Nghiệm thu: Gold wave 3 trùng ví dụ HZ12; wave 31 trở đi dùng 1 + 0.04(w-1); mithril_reward wave 31+ lấy giá trị wave 30; enemy.gd phát kill_gold đã gồm hệ số chỉ huy (EVB-05) và WaveManager._on_enemy_died bỏ nhân frontline_gold_mult lần nữa, tránh nhân đôi
- Tệp liên quan: mới: common/wave_reward_table.gd; systems/wave/wave_manager.gd (_on_enemy_died ~502, _end_combat_to_summary ~518), entities/enemy/enemy.gd:1277 (enemy_died.emit), systems/xp/xp_tracker.gd
- ID SRS: RWD-01, RWD-02, FRT-02, XP-01, BRW-01, MTH-02
- Cần xong trước: W8B-MH1, W8B-KT1

##### W10-MH8
- Người: Mạnh
- Tuần: 10 | Giờ ước tính: 4 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Soạn số liệu 36 cấp cho 4 loại tower trong sheet towers (giá, chỉ số, HP, kho Trạm hồi phục)
- Nghiệm thu: Gold khan hiếm: không đủ nâng cả 6 công trình lên bậc cao trước wave 30 trong tính toán thô
- Tệp liên quan: balance/balance.xlsx (sheet towers)
- ID SRS: 3.6.3, 3.9
- Cần xong trước: W8B-MH1
- Ghi chú: giá, max_hp (với Trạm hồi phục max_hp là kho) và damage 36 cấp đã cân bằng bằng công cụ tools/balance_simulator (đọc balance.xlsx, xuất trang HTML để chỉnh và khối TSV để dán vào sheet towers). Nghiệm thu: nâng bố cục 6 công trình lên cấp 25 tốn 1.38 lần gold kịch bản mạnh tới wave 30

##### W10-MH9
- Người: Mạnh
- Tuần: 10 | Giờ ước tính: 10 | Nguồn: MỚI + SỬA
- Trạng thái: Xong
- Việc: Tower cấp 1-36 cho cả 4 loại: dữ liệu 36 cấp từ bảng, nâng từng cấp, 'MAX' ở 36; Trạm hồi phục cấp 1-36 (nâng chỉ cộng phần kho tăng thêm, xây lại giữ cấp, hoàn bán theo kho còn lại); xây lại giá bằng tổng cost; đo hiệu năng với 6 tower
- Nghiệm thu: Tower cấp 14 bị phá thì 'Xây lại' đúng cấp 14 với giá tổng cost cấp 1-14; trạm nâng cấp không hồi đầy kho
- Tệp liên quan: common/tower_data.gd, common/tower_level_data.gd, data/towers/*, entities/tower/tower.gd (apply_level), entities/tower/heal_station.gd, systems/build/slot.gd (get_rebuild_cost), ui/panels/heal_station_panel.gd
- ID SRS: TWR, UPG-01..03, HLT-01, HLT-07, HLT-08, SELL-05, TWR-15
- Ghi chú: dữ liệu 36 cấp, MAX, cổng 13/25 và giá xây lại đã có từ W9-NG7 và W10-MH8; nhánh này cho Trạm hồi phục nâng cấp chỉ cộng phần kho tăng thêm (xây lại vẫn đầy kho), Barricade hiện mesh theo bậc 1-12 / 13-24 / 25-36 tạm tới W11-MH8, thêm test nâng 1-36 cả 4 loại, xây lại cấp 14 và đo quét 6 tower cấp 36 (dưới 1 ms mỗi frame).
- Cần xong trước: W9-NG7, W10-MH8

##### W10-MH10
- Người: Mạnh
- Tuần: 10 | Giờ ước tính: 6 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Trụ có sẵn: khi tutorial_done = true đặt Arrow cấp 1 ở starter_arrow_slot (ô grid hàng giữa) và Cannon cấp 1 ở W2; invested_gold = 0, cờ is_starter, khóa bán tới PREP wave 3; bị phá rồi xây lại là tower thường; BLD-11 (khóa slot khác khi tutorial chưa xong)
- Nghiệm thu: Run thứ hai có sẵn hai trụ; bán trước wave 3 xám 'Bán được từ wave 3'; trụ xây lại bán được ngay
- Tệp liên quan: systems/build/slot.gd, systems/build/build_service.gd, systems/run/commander_spawner.gd, ui/panels/tower_panel.gd, autoload/save_manager.gd (flags.tutorial_done đã có)
- ID SRS: SELL-06, TWR-13, BLD-11, 3.2.1
- Cần xong trước: W8B-KT1, W9-KM7, W10-KT1
- Ghi chú: hai trụ có sẵn đặt qua BuildService.place_starter_towers() (RunState gọi trước PREP đầu tiên khi start_wave = 1 và tutorial đã xong); lúc tutorial chỉ hai slot mặc định có vòng sáng và xây được, đúng loại, miễn phí; khóa bán tới PREP wave 3; trụ xây lại là tower thường; RunState giữ is_starter, ruined_type, ruined_level theo slot; starter_arrow_slot đổi sang G_3_4. Runner tests/test_starter_towers_runner.tscn.

##### W10-MH11
- Người: Mạnh
- Tuần: 10 | Giờ ước tính: 3 | Nguồn: MỚI (ngoài bảng Excel)
- Trạng thái: Xong
- Việc: Scene chạy thử tests/cheat_main.tscn kế thừa main.tscn, panel cheat bật tắt bằng PageUp: bất tử, hồi đầy máu, thêm vàng, lên cấp, instant kill (chỉ huy x1000 sát thương), triệu hồi quân, nhảy wave; run trong scene này không ghi save, cloud hay bảng xếp hạng
- Nghiệm thu: F6 tests/cheat_main.tscn, PageUp mở panel, từng nút chạy đúng; runner tests/test_cheat_panel_runner.tscn qua hết
- Tệp liên quan: tests/cheat_main.tscn, tests/cheat_main.gd, tests/cheat_panel.tscn, tests/cheat_panel.gd, common/health_component.gd (cờ invulnerable), data/locale/strings.csv (debug.cheat.*)
- Cần xong trước: không
- Ghi chú: RunState chỉ tự bắt đầu run trong main.tscn nên scene cheat lặp lại các bước khởi động của nó; TV2 đổi các bước đó thì sửa theo.

#### Khang (UI/UX & Meta), tuần 10, 34h

##### W10-KH1
- Người: Khang
- Tuần: 10 | Giờ ước tính: 6 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: HUD skill bar 3+3 ô (HUD-16), thanh XP và lượt chờ (HUD-15), biểu tượng Aura (HUD-17), XP-05; thêm ô vũ khí (HUD-21) cạnh thanh kỹ năng
- Nghiệm thu: Quạt cooldown có số; ô khóa ở Commander; ô vũ khí chỉ đọc ngoài PREP
- ID SRS: HUD-15..17, HUD-21
- Cần xong trước: W9-MH4b, W7-KM5

##### W10-KH2
- Người: Khang
- Tuần: 10 | Giờ ước tính: 3 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: Nút nâng cấp xám 'Cần Chỉ huy cấp N' (UPG-06) áp ở cấp 13 và 25; panel Tower hiển thị cấp thật và bậc model; Trạm hồi phục có nút Nâng cấp và 'MAX'
- Nghiệm thu: Tooltip đúng cấp yêu cầu; trụ có sẵn hiện nút Bán xám 'Bán được từ wave 3'
- Tệp liên quan: ui/panels/tower_panel.gd, ui/panels/heal_station_panel.gd
- ID SRS: UPG-06, PNL-02, PNL-14
- Cần xong trước: W8B-MH2, W10-MH9, W10-MH10

##### W10-KH3
- Người: Khang
- Tuần: 10 | Giờ ước tính: 3 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: MetaShop SCR-04 (4 mục, SHP-05..09 UI)
- Nghiệm thu: Shop chỉ hiện 4 mục MVP
- Cần xong trước: W10-MH4

##### W10-KH4
- Người: Khang
- Tuần: 10 | Giờ ước tính: 2 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: Toast cảnh báo tối thiểu ALR-13..15, ALR-17, ALR-18; thêm ALR-19 (nhận vũ khí) và ALR-20 (kết thúc Hazard Trial)
- Nghiệm thu: Tối đa 1 banner và 3 toast
- Cần xong trước: W9-MH4b

##### W10-KH5
- Người: Khang
- Tuần: 10 | Giờ ước tính: 2 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Màn Leaderboard SCR-19: top 50, dòng hạng của tôi, Làm mới, Thử lại khi lỗi, nút Đăng nhập cho khách (LBD-08), dùng dữ liệu giả trước
- Nghiệm thu: Hiện đủ top 50 và dòng hạng riêng khi ngoài top; lỗi mạng có Thử lại
- Cần xong trước: W7-KM5

##### W10-KH6
- Người: Khang
- Tuần: 10 | Giờ ước tính: 2 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Mục Tài khoản trong Settings và biểu tượng trạng thái đồng bộ ở MainMenu (GUEST, SYNCED, SYNCING, OFFLINE, ERROR)
- Nghiệm thu: Có chữ kèm biểu tượng, đúng 5 trạng thái
- Cần xong trước: W8-MH2

##### W10-KH7
- Người: Khang
- Tuần: 10 | Giờ ước tính: 8 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Hazard Trial: input hazard_enter (phím E, khác ngữ cảnh với heal_channel) và bấm chuột vào Tháp; HUD-22 (Rời phòng, số quái còn, gold/XP tạm tính, HP bản sao), HUD-23 (chỉ báo Tháp và tooltip loại quái), đóng panel và hộp thoại khi vào, toast kết quả
- Nghiệm thu: HZ1, HZ7 đạt: Tháp xám kèm lý do ở Commander, Pause, đã dùng; bấm Rời phòng một lần không cần xác nhận; nút tua x1/x2/x3 hoạt động trong phòng; Pause trong phòng thì panel chỉ đọc (PNL-12); phím E không xung đột với hồi máu (E chỉ vào Tháp ở PREP)
- Tệp liên quan: project.godot (InputMap hazard_enter), ui/hud/*, ui/panels/panel_host.gd, ui/hud/parts/speed_buttons.gd
- ID SRS: HUD-22, HUD-23, INP-01, BLD-05, SCR-14, ALR-20
- Cần xong trước: W10-KT4, W10-KT5, W9-KT6

##### W10-KH8
- Người: Khang
- Tuần: 10 | Giờ ước tính: 3 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: UI chặn kín đường: ghost preview màu cấm, tooltip 'Sẽ chặn kín đường đi', mục xây xám lý do BLOCKS_PATH; chuỗi 'Đã đủ 3 công trình trên mặt đất'
- Nghiệm thu: Mục xây xám đúng lý do ở bố cục thử
- Tệp liên quan: ui/panels/build_panel.gd, data/locale/strings.csv
- ID SRS: BLD-10, BLD-08, PNL-01
- Cần xong trước: W9-MH5

##### W10-KH9
- Người: Khang
- Tuần: 10 | Giờ ước tính: 5 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Panel vũ khí PNL-15 và ô vũ khí HUD-21 hoàn chỉnh: danh sách owned_weapons, vũ khí chưa có hiện khóa 'Rơi từ boss', chọn là trang bị ngay (chỉ PREP)
- Nghiệm thu: WP2 đạt: đổi tức thì ở PREP, chỉ đọc ở state khác
- Tệp liên quan: mới: ui/panels/weapon_panel.*; ui/hud/parts/ (ô vũ khí)
- ID SRS: PNL-15, WPN-03
- Cần xong trước: W9-NG6, W10-KH1

#### Kim (Art/Level/Audio), tuần 10, 31.5h

##### W10-KM3
- Người: Kim
- Tuần: 10 | Giờ ước tính: 2 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Logic tab Âm thanh và Đồ họa (SET-01..04)
- Nghiệm thu: Volume áp ngay; đổi độ phân giải xác nhận 10 s
- Cần xong trước: W10-KH3
- Ghi chú bàn giao: Volume (applied at once by AudioManager), the 10 s keep for window mode and resolution, and the corrupt settings.cfg fallback were already in from #193. Added the quality rows to the Graphics tab: preset (Low, Medium, High, Custom; default by GPU type, Medium when unknown), shadow quality (off, low, high), particle limit (500, 1500, 3000) and see-through (fade or off). `ui/screens/quality_settings.gd` holds the rules and the engine-wide part; `art/quality/quality_applier.gd` (in `levels/corridor/level.tscn`) puts them on the level's sun, HitFxManager and SkillFxManager budgets and OcclusionManager. A row changed by hand turns the preset to Custom. Verified by `tests/test_quality_settings.tscn` (21 checks) and `test_settings_and_sync` (51).

##### W10-KM4
- Người: Kim
- Tuần: 10 | Giờ ước tính: 2 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: Nhạc theo state (COMBAT một lớp, sting SUMMARY, RunEnd); HAZARD_TRIAL dùng nhạc COMBAT (nhạc boss nếu có boss)
- Nghiệm thu: Crossfade 1.5 s thực
- Cần xong trước: W8-KM4, W10-KT4

##### W10-KM6
- Người: Kim
- Tuần: 10 | Giờ ước tính: 3 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: VFX và SFX Trạm hồi phục: vòng tiến trình hold, tia sáng trạm sang chỉ huy, số nổi xanh, âm bắt đầu hồi và trạm cạn (HLT-11, FBK-12, AUD-07)
- Nghiệm thu: Vòng hold và tia hồi đọc được, giảm nhấp nháy tôn trọng ACC-06
- Cần xong trước: W7-MH1

##### W13-KM1
- Người: Kim
- Tuần: 10 | Giờ ước tính: 2 | Nguồn: DỜI
- Trạng thái: Xong
- Việc: FBK-04, 05 (flash, đóng băng riêng thực thể) [dời từ tuần 13]
- Nghiệm thu: Không hit stop toàn cục
- Cần xong trước: W7-KM2
- Ghi chú bàn giao: `art/vfx/hit_reaction_manager.gd` (HitReactionManager, in `levels/corridor/level.tscn`) listens to `HealthComponent.damaged` of enemies and the commander: a white overlay (`art/materials/hit_flash.tres`) for 0.1 s, only that entity's AnimationPlayer frozen for 0.05 s, and `enemy_hit` / `commander_hit` through `EventBus.sfx_requested`. No global hit stop. Setting `reduce_flash` turns the flash off; at most 3 flashes a second per entity in any case. Damage over time ticks are skipped. A hover outline is put back after the flash. Timers on pausable real time. Verified by `tests/test_hit_reaction.tscn` (19 checks).

##### W13-KM3
- Người: Kim
- Tuần: 10 | Giờ ước tính: 2.5 | Nguồn: DỜI
- Trạng thái: Xong
- Việc: FBK-08 tower bị phá (khói, mảnh vỡ, đống đổ nát) [dời từ tuần 13]
- Nghiệm thu: Hiện đúng khi vào RUINED
- Cần xong trước: W8-KM4
- Ghi chú bàn giao: Already delivered in #106 and #107. `art/vfx/destroy_fx_manager.gd` (in `levels/corridor/level.tscn`) follows `EventBus.tower_destroyed`, which `Slot.ruin()` sends when the slot turns RUINED: the tower shrinks, swells and pops into smoke and debris (`destroy_burst.tscn`), then the rubble drops in. A drained heal station goes through the same signal, so it gets the same effect. Runs on pausable real time, follows x2/x3 for the particles. Verified by `tests/test_destroy_fx.tscn` (20 checks).

##### W10-KM8
- Người: Kim
- Tuần: 10 | Giờ ước tính: 6 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Level: Tháp Hazard Trial (hazard_portal gần Fortress, chọn được bằng chuột) và hazard_room (điểm xuất hiện chỉ huy, các điểm sinh quân, khung camera cố định)
- Nghiệm thu: Phòng đủ chỗ cho 5 quân và chỉ huy; có navmesh cho phòng (quân và boss đi được); Tháp bấm được
- Tệp liên quan: levels/corridor/level.tscn (thêm hazard_portal, hazard_room)
- ID SRS: HZT-01, 6.7
- Cần xong trước: W9-KM6

##### W10-KM9
- Người: Kim
- Tuần: 10 | Giờ ước tính: 3 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Camera frame HAZARD_TRIAL (CAM-16): cắt hoặc chuyển 0.5 s sang khung phòng, không bám nhân vật, không dịch phím, rời phòng về khung PREP; phát camera_frame_changed
- Nghiệm thu: HZ7 đạt phần camera
- Tệp liên quan: systems/camera/camera_rig.gd, autoload/event_bus.gd (camera_frame_changed chưa có)
- ID SRS: CAM-16, HZT-11, EVB-35
- Cần xong trước: W10-KM8, W9-KT6

##### W10-KM10
- Người: Kim
- Tuần: 10 | Giờ ước tính: 5 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Model 3 bậc cho tower, phần 1 (Arrow và Cannon, bậc 2 và 3): dùng lại model bậc 1 làm gốc, thêm chi tiết và đổi material để dựng nhanh
- Nghiệm thu: Bậc 2 và 3 nhìn khác bậc 1 ở khoảng cách camera chuẩn
- Tệp liên quan: entities/tower/arrow.tscn, cannon.tscn, tower_model.gd
- ID SRS: TWR-17
- Cần xong trước: W8-KM4
- Ghi chú bàn giao: Tier 1 Arrow and Cannon use `tower_tier1_material.tres`, the tower toon material with `tower_tier1_wood.png` (the tower palette with the two white wall swatches turned brown, `#7C6D5F` and `#8D7D6F`, listed in `art/palette.md`). Only the `Level1` meshes in `arrow_tower_model.tscn` and `cannon_tower_model.tscn` use it; tiers 2 and 3 and the tier choice from #189 are unchanged. Verified by `test_turret_towers` and `test_build_service_runner`.

##### W10-KM11
- Người: Kim
- Tuần: 10 | Giờ ước tính: 6 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Model quân mới, phần 1 (Sniper, Rider, Assassin): dùng lại rig KayKit hiện có, đổi material và thêm props; material độ mờ Assassin qua stealth_opacity
- Nghiệm thu: Ba loại khác nhau rõ ở camera chuẩn; Assassin mờ 0.5 qua material
- Tệp liên quan: contents/assets/characters/, art/
- ID SRS: 3.7.8, EN-20, FBK-14
- Cần xong trước: W10-KT7
- Ghi chú bàn giao: Models only, in `contents/assets/characters/enemy and boss/`: `sniper_model.tscn` (Grunt skeleton, KayKit bow and quiver from the commander pack, glowing eyes, ranged clips), `assassin_model.tscn` (Brute skeleton, two daggers, dark material and yellow eyes; `stealth_model.gd` draws it at EnemyData.stealth_opacity through `toon_stealth.gdshader`, opaque when is_stealth is off) and `rider/rider_model.tscn` (Brute skeleton at the Brute size with a sword, seated on a horse made with Hyper3D and rigged here, 10 bones and one Walk clip that plays while it moves). The rider keeps only the sitting and melee clips, so its EnemyData must set anim_walk to `simulation/Sit_Chair_Idle`. Hooking the models to enemy scenes and data waits for W10-KT7. Verified by `tests/test_new_enemy_models.tscn` (20 checks).

### Tuần 11 (23-29/11)

#### Ngọc (Player & Combat), tuần 11, 47h

##### W11-NG2
- Người: Ngọc
- Tuần: 11 | Giờ ước tính: 3 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: Kiểm thử time scale toàn hệ thống x1/x2/x3 (gồm Hazard Trial và hiệu ứng vũ khí)
- Nghiệm thu: Skill, projectile, boss clock, Cuồng nộ, hiệu ứng vũ khí đúng ở x1/x2/x3
- Cần xong trước: W10-NG3
- Ghi chú W11: Ngọc completed the manual Combat and Hazard Trial playtest at x1, x2 and x3, covering projectile impacts, skill effects, the boss countdown, Enrage and weapon effects. On `db6c7cd`, TimeManager passed 23/23, Boss Timer 45/45, Active Skills 93/93 and Hazard Commander 70/70.

##### W11-NG3
- Người: Ngọc
- Tuần: 11 | Giờ ước tính: 5 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Chạy lại test Combat, Skill, Boss (7.1, F1..F15, CM1..CM8, HT1..HT14); sửa lỗi
- Nghiệm thu: Không lỗi console
- Cần xong trước: W10-NG1
- Ghi chú W11: Regression testing completed on the branch based on `a77fecc`. A manual full-run smoke test was reported. Arena regressions covered combat, skills, boss timing and combo, tower gates, rewards, and heal stations. The heal walkthrough passed. Fixes for early enemy removal, immunity VFX teardown, and queued notice cleanup passed the reproducing cases. Individual manual results across F1–F15, CM1–CM8 and HT1–HT14 were only partially verified.
- Balance follow-up: F13 at x3 on matched seeds 11, 22 and 33 without soak: AFK cleared 4/4/4 waves, Frontline 4/2/4. Both modes reached wave 15 in 0/3 runs and stopped before the wave-12 Commander level and tower gate measurements. In the F14 towerless bot check, seed 11 lost the Commander after 17.5 game seconds without defeating Bulwark. Revisit F13 and F14 in a later balance pass.

##### W11-NG5
- Người: Ngọc
- Tuần: 11 | Giờ ước tính: 4 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Backend ổn định: kiểm tra giới hạn gói miễn phí, sao lưu dữ liệu, tài liệu API một trang, bản demo offline (ACCT-12)
- Nghiệm thu: Tài liệu API đủ cho Khang và Mạnh tự gọi; tắt mạng vẫn chơi trọn vẹn
- Cần xong trước: W10-NG6
- Ghi chú W11: The API handoff is documented in `backend/README.md`. On 2026-11-28, dev and demo were healthy on the Free plan. Each reported 0.027 GB of database storage and zero egress. Dev reported 5 monthly active users and demo reported 0. Separate dumps were verified in isolated local restores. Dev matched the dump with 12 users, 12 identities, 12 profiles, 1 save and 8 leaderboard rows. Demo matched the dump with zero rows in those five tables. Neither restore had application rows without a matching user. The original dumps are stored outside the repository. Ngọc tested `EndlessWarDemo.exe` built from `db6c7cd` with networking disconnected. The game reached RunEnd through Abandon, prestige persisted after restarting offline and after reconnecting, and the purchased MetaShop level persisted after restart.

##### W11-NG6
- Người: Ngọc
- Tuần: 11 | Giờ ước tính: 2 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Hỗ trợ tích hợp client của Khang và Mạnh, sửa lỗi API trong ngày
- Nghiệm thu: Lỗi tích hợp được sửa trong ngày
- Cần xong trước: W10-NG6
- Ghi chú W11: On the branch based on `a77fecc`, the Supabase dev suite passed 96/96 and deleted both temporary accounts. The client flow verified sign-in and save sync, a MetaShop purchase that increased the server revision by one, and a wave-1 RunEnd fixture that created exactly one leaderboard row and displayed the signed-in player's rank. The team confirmed the leaderboard in gameplay. The offline runner verified the local run and purchase persisted after relaunch.

##### W11-NG7
- Người: Ngọc
- Tuần: 11 | Giờ ước tính: 8 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Hiệu ứng vũ khí: Frost (Slow 20%/3 s), Burn (tổng 50% dmg gốc/5 s), Chain Lightning (3 mục tiêu, 20%, bán kính 2 m, chain_cd 5 s dùng chung); kích hoạt cả với tick Firebomb và skill chủ động; sát thương hiệu ứng mang damage_type của đòn, tính hit_by_commander, không tự kích hoạt lại
- Nghiệm thu: WP3, WP4, WP5, WP8 đạt; Frost làm chậm Bulwark pha 1; hiệu ứng bị trần 10% trong Hazard Trial (HZ3)
- Tệp liên quan: entities/commander/commander.gd, systems/skill/skill_runner.gd, systems/skill/whirlwind_skill.gd
- ID SRS: WPN-04..08
- Cần xong trước: W9-NG5, W10-NG9, W10-NG10
- Ghi chú W11: Ngọc completed the manual Frost, Burn and Chain Lightning playtest in Combat and Hazard Trial. WP3–WP5, WP8 and HZ3 were accepted after the playtest and automated checks. On `db6c7cd`, Hazard Commander passed 70/70, Status Effects 41/41 and Weapon FX 25/25. The runners cover proc damage and commander credit, resistance, chain targeting and cooldown, and the 10% damage cap in Hazard Trial. Kim owns icon and VFX acceptance in W11-KM8.

##### W11-NG8
- Người: Ngọc
- Tuần: 11 | Giờ ước tính: 6 | Nguồn: SỬA
- Trạng thái: Xong
- Việc: Brute sửa: is_charger, mục tiêu cố định FORTRESS, miễn khiêu khích và Battle Cry, va mỗi công trình một lần rồi đi vòng, va chỉ huy hất văng (tối đa 1 lần/2 s, Dodge và Deploying miễn)
- Nghiệm thu: NE5 đạt
- Tệp liên quan: entities/enemy/brute.gd, data/enemies/brute.tres
- ID SRS: EN-25
- Cần xong trước: W10-KT7
- Ghi chú W11: The corridor runner verifies physical contacts with a Barricade and a tower, one hit per building, a return to the lane, and arrival at a Fortress melee slot. It also verifies recycle, sword provocation immunity, and Commander contact and melee rules in Hazard. Mạnh can carry the initial impact damage of 25 and knockback of 2 into the final workbook.

##### W11-NG9
- Người: Ngọc
- Tuần: 11 | Giờ ước tính: 8 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Thắng ở victory_wave và endless: victory_reached, run_result, thua đè thắng, thứ tự WAVE-13 (SUMMARY -> màn thắng -> REWARD_PICK -> PREP), lý do Pause VICTORY ở TimeManager, run_victory và victory_continue_requested, Abandon sau thắng là SURVIVED, scale từ wave 31
- Nghiệm thu: VC1..VC5 đạt; không thêm uy tín hay danh vọng khi thắng
- Tệp liên quan: systems/wave/wave_manager.gd (advance_from_summary ~637), autoload/time_manager.gd:18-20 (REASONS), autoload/game_state.gd
- ID SRS: END-07..10, WAVE-13, TIME-11, EVB-44, EVB-46, SCL-06
- Cần xong trước: W9-KT3, W10-KT2, W11-KH6
- Ghi chú W11: Verified on `db6c7cd`. Wave FSM passed 109/109, Run Lifecycle 49/49 and Run Flow Screens 32/32. The runners cover both same-frame defeat orders, manual and timed SUMMARY, and victory with and without pending picks. VC4 passed with `victory_wave = 10`: the spawner applied the injected WaveScript HP, damage and speed multipliers (1.73, 1.84, 1.31) at wave 10 and the ScaleConfig multipliers (2.4, 1.8, 1.05) at wave 11.

##### W11-NG10
- Người: Ngọc
- Tuần: 11 | Giờ ước tính: 4 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Runner BAL tests/test_balance_config_runner.tscn (BAL-05, BL3, BL4)
- Nghiệm thu: Pass với bảng chuẩn; fail khi thiếu cấp 36 hoặc spawn_duration 12 s
- Tệp liên quan: mới: tests/test_balance_config_runner.tscn
- ID SRS: BAL-05, BL3, BL4
- Cần xong trước: W10-NG8, W11-MH11
- Ghi chú W11: Verified on `db6c7cd`. The generator reported 177 resources up to date and zero changes. BL3 passed 784/784 and rejected each isolated invalid case: Arrow missing level 36 and a 12-second spawn duration for wave 1. For BL4, the wave 30 workbook multipliers matched the ScaleConfig formula at wave 30. The spawner applied the actual WaveScript HP, damage and speed multipliers (7.264, 4.422, 1.145) at wave 30 and the ScaleConfig multipliers (7.6, 4.6, 1.15) at wave 31. A run with distinct scripted multipliers also confirmed the source switch.

##### W11-MH5
- Người: Ngọc
- Tuần: 11 | Giờ ước tính: 2 | Nguồn: CŨ + ĐỔI NGƯỜI (Mạnh sang Ngọc)
- Trạng thái: Xong
- Việc: Chính sách xung đột đơn giản: bản có revision cao hơn thắng, báo cho người chơi; device_id (ACCT-06 rút gọn)
- Nghiệm thu: Hai máy lệch revision: lấy bản cao hơn, không mất dữ liệu
- Cần xong trước: W10-NG5
- Ghi chú W11: Sync keeps the higher revision, backs up divergent saves and uses the cloud on a tied revision from another device. Existing and new settings/sync cases pass, including a failed backup.

##### W11-MH6
- Người: Ngọc
- Tuần: 11 | Giờ ước tính: 2 | Nguồn: CŨ-SỬA + ĐỔI NGƯỜI (Mạnh sang Ngọc)
- Trạng thái: Xong
- Việc: Tích hợp và hồi quy hook đã có ở W10-NG6 với RunLoading/RunEnd hoàn chỉnh: xác nhận start_run(), run_elapsed, lưu cục bộ trước gửi, và loại trừ lượt khôi phục (LBD-02, 03, 05); không tạo hook nộp điểm thứ hai
- Nghiệm thu: Khách, lượt khôi phục, start_wave > 1 không gửi điểm; run_elapsed theo RUN-02
- Cần xong trước: W10-KT1, W10-KT2, W10-NG6
- Ghi chú bàn giao: Submission hook and retry queue were delivered by W10-NG6. RunState.start_run() now announces direct main launches once and saves the start flag; RunLoading must call it after init_from_config(). This task remains open for end-to-end verification with completed RunEnd and interrupted-run recovery.
- Ghi chú W11: The leaderboard runner drives RunLoading and the real RunEnd scene with a fake transport and verifies the saved result is submitted once with combat-only elapsed time. Existing cases verify ineligible runs and recovery.

##### W11-MH7
- Người: Ngọc
- Tuần: 11 | Giờ ước tính: 3 | Nguồn: CŨ-SỬA + ĐỔI NGƯỜI (Mạnh sang Ngọc)
- Trạng thái: Xong
- Việc: Hồi quy Trạm hồi phục: HT6..HT12, SELL-05, giới hạn 2 trạm, nâng cấp tới cấp 36
- Nghiệm thu: HT6..HT12 đạt
- Cần xong trước: W10-MH5
- Ghi chú W11: Heal Station 126/126, ETG 27/27, Heal Channel 204/204, Panel 12/12 and Alerts/Hazard 36/36 passed on the gameplay branch. Ngọc confirmed the station behavior in manual play. The rendered corridor walkthrough passed 37/37 on `db6c7cd` with the updated assertion. It verified that draining the station shows the ALR-17 toast and enemy damage leaves the slot RUINED without a toast, as required by ALR-07. The walkthrough also covered damage normalization, the two-station limit, Fortress-only repairs, the half-store sale refund and MAX at level 36.

#### Kiệt (Enemy & Wave), tuần 11, 43h

##### W11-KT1
- Người: Kiệt
- Tuần: 11 | Giờ ước tính: 4 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: Cân bằng lần 1: XP, cổng bậc tower, Aura, gold chỉ huy (SCL-04, FRT)
- Nghiệm thu: Người chủ động cấp 4 ở wave 4 +-1, cấp 8 ở wave 8 +-1
- Cần xong trước: W10-KT1, W11-NG4
- Ghi chú bàn giao: XP shares tuned with the wave bot, see `balance/BALANCE_LOG.md`: `xp_commander_pct` 1.0 -> 1.25, `xp_tower_only_pct` 0.5 -> 0.4 (GameConfig; the SRS XP table, XP-06, CMD-10, FRT-03 and F1 updated to 125% / 40%). Bot soak, 2 seeds each: Frontline with skills reaches level 3 / 7 / 11 at waves 4 / 8 / 12 (was 3 / 7 / 10), AFK 2 / 4 / 7 (was level 8 at wave 12), ratio at wave 12 0.64 (limit 0.65); AFK towers stop at level 24 by the tier 3 gate. Tower gates, Aura and commander gold unchanged: no bot run without soak gets past wave 5 (the Bulwark breaks the Fortress with the starter towers and 50-85 gold a wave), so their effect could not be measured; flagged in the log for a hand playtest of wave 5 and the wave script (W11-MH11). `test_wave_rewards_runner` now reads the shares from GameConfig.

##### W11-KT2
- Người: Kiệt
- Tuần: 11 | Giờ ước tính: 3 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Edge case EN-05..15 (ưu tiên ca hay gặp)
- Nghiệm thu: Không treo wave
- Cần xong trước: W10-KT3
- Ghi chú bàn giao: Focused on what can hang a wave or pay twice, with the new units. New: a unit still alive when PREP starts (it should not exist) is culled with reason PREP_LEFTOVER (no reward, no kill, logged like every cull, plus a warning); Hazard Trial units are left alone. Checked by `tests/test_enemy_edge_cases_runner.tscn` (14 checks): leftover removal; an Undead lying down keeps the wave in COMBAT and still counted, its second death ends it; a Suicide Squad that blew itself up ends the wave; a Captain killed last ends the wave at once (its blast still comes later); the hard cap removes a lying Undead; a Barricade broken under five Grunts makes all five pick again; a unit attacking the commander drops it when the commander leaves the field. Not covered here: healer cases (no healer in the game), TIME-06 at 70 units (W10-NG4), and a Captain blast that lands after the wave ended still hits towers.

##### W11-KT3
- Người: Kiệt
- Tuần: 11 | Giờ ước tính: 2 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Hồi quy wave 1-20 có skill
- Nghiệm thu: Mọi wave kết thúc
- Cần xong trước: W9-KT2
- Ghi chú bàn giao: Covered by the Frontline soak of the wave bot (`--mode=frontline --soak`): 2 seeds x waves 1-20 at x3 with the commander swinging and casting every ready skill and Battle Cry (179 and 189 casts): every wave ended, none hung, 0 culls.

##### W11-KT4
- Người: Kiệt
- Tuần: 11 | Giờ ước tính: 2 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: Chỉnh Resource theo log cân bằng, ghi lại tham số (chỉnh trong balance.xlsx rồi chạy công cụ dịch, không sửa tay .tres)
- Nghiệm thu: Log thay đổi tham số
- Cần xong trước: W11-KT1
- Ghi chú bàn giao: Parameter log started in `balance/BALANCE_LOG.md` (date, parameter, file, old -> new, reason, numbers before and after). This pass only changed GameConfig values, which are hand-edited (not generated from balance.xlsx), so the workbook did not change; the generator still reports 0 files would change. Why `xp_commander_pct` and `xp_tower_only_pct` stay in GameConfig: the workbook has no sheet for GameConfig and the generator only reads `autoload/game_config.gd` (victory_wave, wave caps, tower_max_level) and writes `.tres` files, never the script. Moving them would mean a new GameConfig output in the generator for two numbers; the change is logged in `balance/BALANCE_LOG.md` and SRS Phụ lục D #96 instead. The SRS XP table, XP-06, CMD-10, FRT-03, 6.3 and F1 now say 125% / 40%.

##### W11-KT5
- Người: Kiệt
- Tuần: 11 | Giờ ước tính: 3 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: Boss điều hướng agent lớn (BOSS-03), đứng tại boss_melee_point đánh Stomp vào Fortress (BOSS-32, 40) trên hành lang 23.5 m với ô grid đã đặt
- Nghiệm thu: Bulwark tới được Fortress với 3 công trình ở mọi bố cục hợp lệ; không chiếm slot đánh
- Cần xong trước: W9-KM6, W9-MH5
- Ghi chú bàn giao: The large-agent navmesh (`NavigationRegionLarge`, layer 2, agent 1.6 m) was in the level but no unit walked on it. `BossData.nav_layers` (default 2) now sets the boss NavAgent to that layer one physics frame after spawning when the map has a region on it (otherwise it keeps layer 1 and logs a warning), so the Bulwark and the Centipede path on the navmesh that GRID-07/08 keep wide; `_fortress_reachable` asks the path on the agent's layers. With the Fortress as target the boss walks right onto `boss_melee_point` (`_arrive_distance` 0.2 m instead of attack_range), the last 2 m straight without RVO avoidance (the point sits on the edge of its navmesh), turns to face the Fortress within 10 degrees and only then Stomps; it never claims a Fortress melee slot. `Enemy._arrive_distance(t)` is the new hook for when a unit stops to attack. Runner `tests/test_bulwark_reaches_fortress_runner.tscn` on the real corridor: no cell within 3.2 m of the point, the tightest legal 3-cell layout near the point gets three Barricades, a wave 5 Bulwark at x1 and x3 stops 0.16-0.19 m from the point, faces the Fortress, never reaches stuck tier 2 and its first Fortress Stomp lowers the Fortress HP (18 checks, about 75 game seconds a run).

##### W11-NG4
- Người: Kiệt
- Tuần: 11 | Giờ ước tính: 2 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: Script hoặc bot 20 wave ở x3 nhiều seed (NAV-14); bot AFK vs bot Frontline cho F13; mở rộng chạy kịch bản wave 1-30
- Nghiệm thu: Mọi wave kết thúc, cull < 0.1%
- Cần xong trước: W10-NG3
- Ghi chú bàn giao: Bot `tests/wave_bot.tscn` (extends `cheat_main.gd`: no save, cloud or leaderboard writes) plays main.tscn headless: builds and upgrades the same way each PREP, picks level-up cards, x3 in combat, one JSON line per run; `tests/run_wave_bot.ps1 -Godot <console exe>` runs the seeds in parallel and `tests/wave_bot_report.py` prints the summary and fails on a hung wave, a wave shorter than its spawn duration or stuck culls >= 0.1%. Modes: `afk` (stays in Commander mode), `frontline` (walks to units, swings, uses skills, keeps away from a boss while escorts live, retreats under 50% HP), `--soak` (gold for every build, Fortress and commander kept alive, a boss that reached Enrage put down). Results 24/11, current wave script: soak 3 seeds x 20 waves AFK, 2 seeds x 20 waves Frontline, 1 seed x 30 waves (all scripted waves): 3875 units, 0 stuck culls, 0 hard cap culls, 0 hung waves, every wave lasted at least its spawn duration, no boss needed putting down. AFK vs Frontline without soak (3 seeds, 15 waves): both lose at wave 5 (the Bulwark breaks the Fortress), so the wave 12/15 comparison could not be measured in a real run; soak levels give AFK 8 against Frontline 10 at wave 12 (0.80, limit 0.65), see W11-KT1.

##### W11-KT6
- Người: Kiệt
- Tuần: 11 | Giờ ước tính: 2 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Hồi quy Trạm hồi phục: quân nhắm trạm theo ETG, slot đánh, cân bằng sơ bộ (HLT-09, HLT-10)
- Nghiệm thu: Ghi tỉ lệ run dùng trạm và số lần cạn kho
- Cần xong trước: W10-KT3
- Ghi chú bàn giao: New `tests/test_heal_station_regression_runner.tscn` (23 checks) with the real station scene and all ten unit types: every ground-tower attacker (Grunt family, Assassin, Rider, Knight, Undead, Suicide Squad, Captain) picks the station and fights for a melee slot, Archer and Sniper pick it without a slot, the Brute keeps the Fortress; at most max_attackers_per_tower melee units hold a slot, a fourth waits and gets the freed slot. Damage normalisation stays covered by `test_heal_station_runner` (126 passed) and the dummy-station ETG runner (27 passed). Bot numbers (24/11, the bot builds one station from wave 4 when it has 120 gold): built in 7 of 12 runs (all 6 soak runs, 1 of 6 real runs; real runs rarely have the gold before they lose at wave 5); the store ran dry 1 time over all runs (an earlier soak run with weak towers), 0 in the final batch.

##### W11-KT7
- Người: Kiệt
- Tuần: 11 | Giờ ước tính: 9 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Assassin (tower không chọn làm mục tiêu và không tính là 'quân trong tầm', nổ Cannon vẫn trúng) và Knight (bất tử 5 s một lần khi máu < 50%, IMMUNE) và Undead (hồi sinh một lần, thưởng ở lần chết thứ hai)
- Nghiệm thu: NE1, NE4, NE6 đạt
- Tệp liên quan: entities/enemy/enemy.gd, entities/tower/tower.gd (_pick_target/_is_valid_target ~209-253), common/health_component.gd
- ID SRS: EN-20, EN-24, EN-26
- Cần xong trước: W10-KT7, W10-KM11
- Ghi chú bàn giao: All three read EnemyData flags, never the unit id. Stealth: `Enemy.is_hidden_from_towers()`; `Tower._target_distance_sq` drops it like an untargetable unit, so it is never picked and never counts toward the immune-idle icon; the Cannon blast still hits it (it stays in the `enemy` group); the Assassin model already draws at stealth_opacity. Knight: `Enemy.get_resist(type)` now exists on every unit and returns 0 while invulnerable, else 1 (bosses keep their override); the window opens in `_on_health_damaged` the first time HP drops under `invuln_hp_threshold * max_hp` and the unit is alive, lasts `invuln_duration` game seconds, once per unit, and calls `set_invulnerable` on the model. Undead: the first time HP hits 0 with `revives_used < revive_count` it lies down (`is_reviving`): no enemy_died, no reward, no commander kill, not targetable, no damage, no slot, no stuck checks; after `revive_delay` it stands up with full HP and `scaled_damage * revive_dmg_mult`, keeps hit_by_commander and FRENZY, and calls `set_reviving` on the model. Cull while lying pays nothing. Runner `tests/test_stealth_knight_undead_runner.tscn` (38 checks).

##### W11-KT8
- Người: Kiệt
- Tuần: 11 | Giờ ước tính: 8 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Suicide Squad và Captain: lao vào mục tiêu, wind-up với telegraph, nổ BLAST lên chỉ huy Frontline, tower (kể cả WALL trong bán kính), Barricade, Fortress; nổ thì không thưởng; Captain nổ khi bị diệt vẫn thưởng, bị cull không nổ
- Nghiệm thu: NE2, NE3 đạt; Dodge né được; Commander mode miễn
- Tệp liên quan: entities/enemy/enemy.gd, art/vfx/telegraph_fx_manager.gd
- ID SRS: EN-22, EN-23, FBK-06
- Cần xong trước: W10-KT7, W11-KM9
- Ghi chú bàn giao: Both read the explode_* flags of EnemyData. Suicide Squad (`explode_on_contact`): when its ATTACK step starts it lights the fuse instead of swinging (`telegraph_started(&"explode", pos, explode_radius, explode_windup)` and `set_fuse(true)` on the model), stands still and after explode_windup game seconds calls `Enemy.detonate()`, then leaves with `enemy_died(..., is_cull = true)`: no gold, XP, prestige or kill, the wave still counts it as gone. Killed during the wind-up: no blast, normal reward. Captain (`explode_on_death`): killed, it pays as usual, sets `blast_pending` and blows up where it fell after explode_windup (a pausable physics timer, so game time); the body stays until then. Culled: no blast. `detonate()` deals explode_damage x the wave dmg multiplier (BLAST) to everything in the commander, tower (wall slots too), barricade and fortress groups within explode_radius of the nearest collider point, never to units; the commander's own `take_damage` keeps Dodge and Commander mode immune. The collider-distance helpers moved from BossEnemy up to Enemy unchanged. Hazard Trial: a unit that blew itself up is done without a kill; a killed Captain counts its kill at once but is done only after `blast_done`. Runner `tests/test_suicide_captain_runner.tscn` (29 checks).

##### W11-KT9
- Người: Kiệt
- Tuần: 11 | Giờ ước tính: 8 | Nguồn: MỚI + SỬA
- Trạng thái: Xong
- Việc: Spawner đọc WaveScript wave 1-30 (thành phần cố định, hộ tống, hp/dmg/speed_mult và spawn_duration từ kịch bản), thuật toán và ScaleConfig chỉ từ wave 31, tối đa 5 loại mỗi wave kể cả boss, danh mục 10 loại quân thay cho 3 loại hardcode; lịch sinh trải đủ spawn_duration (SPN-15)
- Nghiệm thu: Wave 1-30 đúng thành phần của WaveScript không phụ thuộc run_seed; mỗi wave kéo dài >= spawn_duration; wave 31-40 tối đa 5 loại (NE8); hệ số boss wave 1-30 cũng lấy từ WaveScript (BOSS-24); phát wave_preview_ready với danh sách loại quân sắp tới cho preview PREP và Hazard Trial
- Tệp liên quan: systems/wave/wave_manager.gd (generate_wave_composition 210, _get_scene_for_enemy_id 134, _build_spawn_queue_for_wave 375, _spawn_boss), common/scale_config.gd, common/wave_table.gd
- ID SRS: SPN-13, SPN-14, SPN-15, SCL-06
- Cần xong trước: W10-KT7, W11-MH11, W10-NG8
- Ghi chú bàn giao: `WaveManager.enemy_scenes` is the catalogue of 10 types by EnemyData id (grunt, archer, brute, sniper, rider, assassin, suicide_squad, captain, knight, undead); the boss stays on `bulwark_scene`. Waves 1 to victory_wave take their units (escorts in, boss left out) from `wave_script`, the same for every run seed; a scripted wave with no units logs an error and sends 1 Grunt. Later waves draw a type set of at most `wave_max_enemy_types` (the boss counts as one) by weight from `wave_table.groups`, intro counts first, then units by weight within the set; a boss wave uses `escort_budget_ratio` of the budget. `get_spawn_duration(w)` and `get_wave_mults(w)` read the WaveScript up to victory_wave (formula plus a warning when it lacks the wave) and ScaleConfig after; `apply_wave_scale_to(enemy, w)` is used by the spawner, the boss, the Hazard Trial and the cheat panel. Every schedule is stretched so the last unit spawns at spawn_duration at the earliest (pauses between groups grow evenly; one group moves only its last unit). New: EnemyData and scenes for assassin, suicide_squad, captain, knight, undead (rows in balance.xlsx with first-pass numbers for Mạnh to tune in W11-MH11), their names in strings.csv and their WaveTable groups for endless waves. Traits are still not acted on (W11-KT7, W11-KT8). Runner `tests/test_wave_spawner.tscn` (48 checks).

#### Mạnh (Tower & Build), tuần 11, 31h

##### W11-MH11
- Người: Mạnh
- Tuần: 11 | Giờ ước tính: 7 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Kịch bản wave 1-30 trong sheet waves (loại quân, số lượng, hộ tống, spawn_duration, hệ số), wave 1-2 chỉ Grunt, wave boss đúng một boss và >= 1 hộ tống, số liệu 7 loại quân mới và 5 vũ khí
- Nghiệm thu: Runner BAL pass; mỗi loại quân mới có đủ gold, uy tín, XP gốc (RWD-05)
- Tệp liên quan: balance/balance.xlsx (sheet waves, enemies, weapons)
- ID SRS: SPN-08, SCL-04, 3.7.8, 3.5.13
- Cần xong trước: W10-KT7, W10-KT8, W8B-MH1
- Ghi chú: Sheet enemies có số cho mười loại quân (giữ Sniper và Rider từ W10-KT8); wave 1-30 theo danh sách đã chốt, Bulwark ở 5/15/25 và Skeletal Centipede ở 10/20/30. Wave boss có một boss và hộ tống khoảng nửa ngân sách. Generator nhận lớp con BossData. Năm EnemyData mới có UID và số liệu nhưng chưa có scene riêng; spawner còn rơi về Grunt và dùng Bulwark tới khi W11-KT7/KT8 và W11-KT9 tích hợp (@Ender-Via). Ước lượng thô bằng `python tools/balance_simulator/simulate.py --xlsx balance/balance.xlsx --boss-ids bulwark,skeletal_centipede` (sheet enemies chưa có hàng skeletal_centipede nên biểu đồ DPS tắt; chạy lại trên bản sao có thêm hàng với base_hp 1800): kịch bản người mới (raw) thiếu DPS ở wave 5 (0 so với nhu cầu 101.6) và wave 10 (79.2 so với 124.5), wave 6-9 và 11-14 đủ (wave 12: 98.4 so với 89.5), thiếu kéo dài từ wave 15 (125.2 so với 220.1) tới wave 18 (131.2 so với 147.6), rồi wave 20-21 (wave 1-4 hiện 0 vì mô phỏng chưa tính trụ có sẵn). Mốc người mới thua ở wave 8-12 đã bỏ khỏi nghiệm thu và SCL-04 (24/11); số trên chỉ để tham khảo cho lượt cân bằng cuối W12-MH1. Runner BAL trên nhánh `week11/wave-script-1-30`: 783 PASSED, 0 FAILED (hash commit ghi trong PR để W11-NG10 đối chiếu). Simulator dùng `--boss-ids bulwark,skeletal_centipede`; từ wave 31 gợi ý weight Rider 3, Sniper/Assassin/Suicide Squad/Undead 2, Captain/Knight 1.

##### W11-MH1
- Người: Mạnh
- Tuần: 11 | Giờ ước tính: 4 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Khôi phục run gián đoạn (3.12.4, PRS-05, FLOW-03)
- Nghiệm thu: Mất điện giữa wave 7 chốt ABANDONED theo SUMMARY wave 6
- Cần xong trước: W10-MH1, W10-MH2
- Ghi chú: Boot chốt run còn dở một lần ngay trước MainMenu qua SaveManager.recover_interrupted_run(): danh vọng tính từ SUMMARY gần nhất, không tính buffer của wave dở; cập nhật wave tốt nhất; tắt cờ và ghi save; rồi run_recovered hiện hộp thoại. Không phát run_ended nên điểm không được nộp (W11-MH6 kiểm được đầu-cuối). Chưa trừ buff vì game chưa có buff.

##### W11-MH2
- Người: Mạnh
- Tuần: 11 | Giờ ước tính: 1 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: SAV-09 (cắt tab Dữ liệu và Xóa tiến trình SAV-16, đưa vào backlog)
- Nghiệm thu: Hoàn tất
- Cần xong trước: W10-MH1
- Ghi chú: SaveManager đã từ chối nạp và không ghi đè save từ bản game mới hơn từ W10-MH1. Nhánh này thêm thông báo yêu cầu cập nhật game (dialog.save_too_new.*) và hiện lỗi save phát hiện lúc khởi động một lần trên MainMenu, nhờ đó thông báo save hỏng lúc mở game hoạt động lại. Tab Dữ liệu đã bỏ ở W11-KH3; xóa tiến trình vẫn nằm trong backlog. Bản save trên cloud chưa được kiểm save_version (TODO cho @Rawisl ở systems/sync/sync_service.gd).

##### W11-MH3
- Người: Mạnh
- Tuần: 11 | Giờ ước tính: 3 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Test ACP-05 (rò rỉ), ACP-06 (save < 50 ms), hồi quy economy và save
- Nghiệm thu: Sau 10 run bộ nhớ tăng <= 5%
- Cần xong trước: W10-MH6
- Ghi chú: 10 run liên tiếp (tests/test_leak_runner.tscn): bộ nhớ +0,23%, object +0,00%, node +0,00% so với sau run 1 (run 1 nạp cache cảnh và shader nên không lấy mốc trước run 1), không còn node mồ côi; ghi save với profile đầy qua record_run_start, record_wave_summary, record_run_end: trung vị 8,6-10,3 ms, chậm nhất 14,2 ms (20 lần mỗi đường, chặn theo trung vị). Thêm ca thua giữa wave và ca hai đối tượng save ghi lần lượt (không phủ hai tiến trình ghi cùng lúc). Đo lại ở W12-MH1 khi kịch bản wave mới vào game.

##### W11-MH4
- Người: Mạnh
- Tuần: 11 | Giờ ước tính: 3 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: Hồi quy tower (cổng bậc, Aura, xây lại, 36 cấp, trụ có sẵn)
- Nghiệm thu: Không lỗi hồi quy
- Cần xong trước: W10-MH9, W10-MH10
- Ghi chú: Thêm ca vào runner có sẵn, không tạo runner mới. tests/test_build_service_runner.tscn: đường cấp Arrow với dữ liệu thật (cổng bậc 2 và 3, model_tier 2 và 3, cấp tối đa), cổng bậc áp dụng cho Trạm hồi phục, xây lại Trạm hồi phục cấp 14 khi chỉ huy cấp 0. tests/test_aura_runner.tscn: Trạm hồi phục không nhận Aura. Các ca còn lại (xây lại cả Arrow, Cannon, Barricade, bán, trụ có sẵn, bán kính Aura) đã có từ trước. Bỏ TODO khôi phục run dở ở systems/build/slot.gd vì bản MVP không chơi tiếp run dở.

##### W11-MH8
- Người: Mạnh
- Tuần: 11 | Giờ ước tính: 5 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Tower 3 bậc model trong code (TWR-17): TowerData giữ 3 scene, đổi model ngay khi nâng qua cấp 13 và 25, đống đổ nát dùng chung một model
- Nghiệm thu: Nâng Arrow từ 12 lên 13 thì đổi model bậc 2; cấp 25 đổi bậc 3
- Tệp liên quan: common/tower_data.gd, entities/tower/tower.gd, tower_model.gd
- ID SRS: TWR-17
- Cần xong trước: W10-KM10, W10-MH9
- Ghi chú: TowerData giữ ba scene model theo bậc; bốn loại tower hiện trỏ tới scene sẵn có chứa đủ ba bậc. Tower phát model_tier_changed khi đổi bậc và thay instance nếu scene mới khác scene đang dùng. Arrow, Cannon, Trạm hồi phục và Barricade cập nhật hình theo signal thay vì dò bậc mỗi frame. Mô hình đống đổ nát dùng chung; runner tests/test_tower_tier_model_runner.tscn kiểm tra đổi bậc, xây lại và muzzle sau khi thay scene.

##### W11-MH9
- Người: Mạnh
- Tuần: 11 | Giờ ước tính: 4 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Rơi vũ khí từ boss wave 5/10/15/20/25 (RNG riêng hash(run_seed,'weapon',wave), không trùng, cộng tự động ở SUMMARY cùng điều kiện BRW-07), weapon_gained, summary_data.weapon_gained
- Nghiệm thu: WP1 đạt: wave 5 nhận 1 cây, wave 25 đủ 5, boss wave 30 không rơi; thua đè thắng thì không nhận
- Tệp liên quan: systems/wave/wave_manager.gd (_end_combat_to_summary)
- ID SRS: WPN-11, BRW-09, EVB-42
- Cần xong trước: W9-NG6, W10-MH3
- Ghi chú: WeaponDrop (systems/reward/weapon_drop.gd) chọn một vũ khí chưa sở hữu từ GameConfig.boss_drop_weapons bằng seed riêng theo từng run và wave. WaveManager cộng vũ khí ở bước SUMMARY, sau bước kiểm thua, nên wave thua không nhận gì; summary có khóa weapon_gained (rỗng khi không rơi) và RunState.grant_weapon giờ phát weapon_gained. Boss chết khi trạng thái wave là HAZARD_TRIAL không cho gì. WaveManager phát wave_summary_ready sau state_changed(SUMMARY) để SummaryPanel không xóa mất summary vừa nhận. TODO cho @Ender-Via ở systems/wave/wave_manager.gd và systems/run/run_state.gd: phía wave Hazard Trial phải giữ trạng thái đó suốt lúc phòng mở, và run_bosses_defeated vẫn đếm boss trong phòng. Runner tests/test_weapon_drop_runner.tscn.

##### W11-MH10
- Người: Mạnh
- Tuần: 11 | Giờ ước tính: 4 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Tua lại sheet towers/economy sau chạy thử wave 1-30: chỉnh trong balance.xlsx và sinh lại; test lưới (3 WALL + 9 hàng, ô bị bỏ) và chặn kín đường (2 bố cục thử)
- Nghiệm thu: Test chặn kín đường đạt; không đủ gold nâng mọi công trình trước wave 30
- Tệp liên quan: balance/balance.xlsx, tests/
- ID SRS: test Fortress/tower 4, 15
- Cần xong trước: W9-MH5, W11-MH11
- Ghi chú: Bộ mô phỏng cân bằng (tools/balance_simulator/simulate.py) giờ tính skeletal_centipede là boss như bulwark, nên chạy được kịch bản wave 1-30. Kết quả: chi phí bố cục lên cấp 25 chia gold của run mạnh ở wave 30 là 1.54 (>1.0), gold trung bình ở wave 30 chia giá 3 cung lên cấp 25 là 0.94, nên giá tháp trong balance.xlsx giữ nguyên. Thêm test_blocks_boss_point_path (bố cục 2: ô thứ ba chỉ cắt đường tới boss_melee_point, cổng vẫn thông) vào tests/test_build_service_runner.gd, và hai case bấm vào mép giữa hai ô chỉ chọn tối đa một slot, id slot không trùng vào tests/test_ground_grid.gd. Chạy thật wave 1-30 trong game chờ W11-KT9 (#241); chạy lại bộ mô phỏng ở W12-MH1.

#### Khang (UI/UX & Meta), tuần 11, 38h

##### W11-KH1
- Người: Khang
- Tuần: 11 | Giờ ước tính: 4 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: RunEnd SCR-11 (PRS-06) và RunEnd endless SCR-21 ('Sống sót đến wave N')
- Nghiệm thu: Đủ trường mục 3.2.4; hai loại RunEnd tách theo run_result
- Tệp liên quan: ui/screens/run_end.gd, mới: ui/screens/run_end_survived (hoặc biến thể)
- ID SRS: SCR-11, SCR-21
- Cần xong trước: W10-KT2, W10-KM3
- Ghi chú bàn giao: One RunEnd scene shows both results from GameState.last_run_summary: "Thất bại ở đợt quái N" or "Sống sót đến đợt quái N" with a victory tag and "(Kỷ lục mới)", the run rows and the prestige conversion rows (collected, rate, start_mult, gain, new balance read from the save). Rows hide while the summary lacks their key. @Ender-Via: new_record, damage_by_tower_type and unlocked_starts are read from the run end summary when present (TODOs left). Runner tests/test_run_flow_screens.tscn.

##### W11-KH2
- Người: Khang
- Tuần: 11 | Giờ ước tính: 2 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: PauseMenu hoàn chỉnh (FLOW-04, 05)
- Nghiệm thu: Pause mở Settings vẫn đóng băng
- Cần xong trước: W11-KH1
- Ghi chú bàn giao: PauseMenu shows the wave and fight time, and the Abandon and Quit dialogs name the wave, defeat or survived, and the prestige gain, from GameState.run_snapshot(). Resume, Settings while frozen, auto pause on focus loss and Quit saving before exit were already in place and are kept.

##### W11-KH3
- Người: Khang
- Tuần: 11 | Giờ ước tính: 3 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Settings tabs: Âm thanh, Đồ họa, Tiếp cận (SET-01, 04, 06, ACC-04); cắt tab Điều khiển chỉ đọc và Dữ liệu
- Nghiệm thu: Lưu khi thoát màn Settings
- Cần xong trước: W10-NG5
- Ghi chú bàn giao: Settings are kept in user://settings.cfg through GameState.load_settings() (every stored value is sent again on settings_changed at start) and save_settings(), written when the Settings screen closes; an unreadable file is renamed .corrupt and the save is untouched. The empty Controls and Data tabs are removed. New Graphics tab: window mode, resolution, VSync and FPS limit, applied by DisplaySettings, with a "keep changes" box that goes back after GameConfig.settings_keep_seconds (10 s, real time) or when leaving Settings. @kimvux: quality preset, shadows, particles and see-through rows are still to add (TODO left in tab_graphics.gd). Accessibility tab opens on the values in use and adds hold_toggle; @Rawisl: commander_input still has to read it (TODO left). The skill slot hide choice is not saved because a new run always shows the slots again. A switched-on toggle keeps the normal and hover look on light panels (two styles in light_panel_theme.tres, @kimvux). Runner tests/test_settings_and_sync.tscn.

##### W11-KH4
- Người: Khang
- Tuần: 11 | Giờ ước tính: 6 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: SyncService thật: kéo và đẩy profile, meta, flags (gồm tutorial_done); đồng bộ khi đăng nhập, ở RunEnd và sau mua shop; nối SCR-19 dữ liệu thật; hộp thoại tải profile cục bộ lên lần đầu (ACCT-05, 07, 08)
- Nghiệm thu: Đăng nhập máy mới kéo đúng profile và tutorial_done (TU4); mất mạng không chặn RunEnd hay shop
- Cần xong trước: W10-NG5, W10-NG6, W11-MH5, W11-MH6
- Ghi chú bàn giao: SyncService autoload (systems/sync/, one autoload line in project.godot) pulls and compares after a sign in and pushes after a run end and a shop purchase, never during a run, so the run keeps the profile it started with (held until the run ends). The higher revision wins; when the losing copy came from another machine it goes to save.conflict.bak, and taking the cloud copy shows "Đã dùng dữ liệu từ máy khác". An empty account with local progress asks before uploading; only "Để sau" counts as no for the session, a question closed by a screen change is asked again. Network errors show OFFLINE or ERROR and never block RunEnd or the shop; the next run end or purchase retries. SaveManager gains get_revision(), get_device_id(), apply_synced() and keep_conflict_copy(). @Rawisl: swap the rule for the agreed conflict policy (TODO left in sync_service.gd); the leaderboard already reads real data. The upload question, the other machine notice and the save notices use the new NoticeDialog (ui/screens/notice_dialog.*): a mark and title coloured by tone, short lines without full stops, value rows and a small note; an unreadable save offers "Tạo save mới" and a failed write "Thử lại". Runner tests/test_settings_and_sync.tscn.

##### W13-KH1
- Người: Khang
- Tuần: 11 | Giờ ước tính: 3 | Nguồn: DỜI
- Trạng thái: Xong
- Việc: Kích hoạt cảnh báo T1/T2 (ALR-01..04, 07, 09, 11) [dời từ tuần 13; ALR-08 đã bỏ ở v2.0]
- Nghiệm thu: Mỗi cảnh báo hiện đúng tầng, không lặp trong 5 s
- Cần xong trước: W10-KH4
- Ghi chú bàn giao: AlertSources (ui/hud/parts/alert_sources.gd, a node in alert_layer.tscn) adds the missing alerts: the commander going low on its own commander_low_hp_changed (T1, once per drop), the boss T-30 warning (T2) and the enrage (T1), a destroyed tower with its type, level and slot, the rebuild price on a second line (T2; towers lost within GameConfig.tower_ruined_merge_seconds (2.5 s, the T2 toast life) share one toast that is updated to a count with the slots, not stacked) and the PREP before a boss wave (T2, once per wave). Every banner and toast now has a tier mark, a short main line and a second line, without sentence punctuation. @kimvux: the low HP heartbeat sound is still to add (TODO left). The Fortress low HP banner and the save failure dialog were already there. The AlertLayer still blocks the same alert for 5 s. @Ender-Via: the boss wave warning reads wave_preview_ready when it comes and falls back to boss_wave_interval (TODO left). The wave counter also shows the fight time in combat on its own row under the enemies left, counted like the summary clear time, and the Hazard mode lock now says "Hazard Trial". Runner tests/test_alerts_and_wave_preview.tscn.

##### W11-NG1
- Người: Khang
- Tuần: 11 | Giờ ước tính: 10 | Nguồn: CŨ-SỬA + MỚI + ĐỔI NGƯỜI (Ngọc sang Khang)
- Trạng thái: Xong
- Việc: Tutorial một lần theo tài khoản (đổi người: từ Ngọc sang Khang): TUT-01 xây Arrow, TUT-14 xây Cannon, TUT-15 bấm Bắt đầu wave (nút xám tới khi xây xong), Bỏ qua luôn có và tự xây trụ còn thiếu, ghi tutorial_done ngay khi xây xong, thoát giữa chừng thì chạy lại, tutorial_completed
- Nghiệm thu: TU1, TU2, TU3 đạt; run sau có trụ có sẵn; đăng nhập máy mới không chạy lại (TU4)
- Tệp liên quan: mới: systems/tutorial/; ui/; autoload/save_manager.gd (flags.tutorial_done); tín hiệu tutorial_step_completed đã có trong event_bus.gd
- ID SRS: TUT-01, 03, 08..11, 14, 15, 17; BLD-11; EVB-45
- Cần xong trước: W10-MH10, W8B-KH1, W11-KH4
- Ghi chú: ghi tutorial_done qua SaveManager.mark_tutorial_done() (tự phát tutorial_completed)
- Ghi chú bàn giao: TutorialService (systems/tutorial/) is a run system node in main.tscn next to BuildService; the new HUD part ui/hud/parts/tutorial_hint.* under the wave counter shows what it says. A profile with tutorial_done false gets four hints (build the Arrow on GameConfig.starter_arrow_slot, the Cannon on starter_cannon_slot, start the wave, hit an enemy), each with "Bước n/4", progress dots, one large line for what to do, a gold line for where, key caps for the keys and an always present Skip; a build step reminds after GameConfig.tutorial_remind_seconds (30 s). Start wave stays grey until both towers stand, and tutorial_done is saved through SaveManager.mark_tutorial_done() as soon as they do, so leaving earlier runs it again. Skip builds the missing towers on their slots and saves the flag once BuildService.build_starter() exists; until then it only hides the hints for that run, so a run never starts without its towers. Until the starter slots are lit and locked, an Arrow or a Cannon on any cell counts. The fight step ends on the first commander hit, and a run from a later start wave has no tutorial. A run after it is done shows nothing; an account synced with tutorial_done true skips it too. @kiezroth: the free starter build is not on main yet, so the player pays the normal price and Skip falls back to BuildService.build(); add BuildService.build_starter(slot_id, type) and light and lock the starter slots while the tutorial waits (TODOs left in tutorial_service.gd). Runner tests/test_tutorial.tscn.

##### W11-KH6
- Người: Khang
- Tuần: 11 | Giờ ước tính: 3 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Màn thắng SCR-20 (một nút 'Chơi tiếp', không đếm ngược, game dừng)
- Nghiệm thu: VC1, VC5 đạt phần giao diện
- Tệp liên quan: mới: ui/screens/victory_screen.*
- ID SRS: SCR-20, EVB-46
- Cần xong trước: W11-NG9
- Ghi chú bàn giao: VictoryScreen (ui/screens/victory_screen.*) sits in the HUD with process_mode Always, opens on run_victory and sends victory_continue_requested once; no countdown. WaveManager.enable_victory_screen now defaults to true so the wave side pauses with VICTORY (@Ender-Via). @Rawisl: stats come from GameState.run_snapshot() until run_victory carries them (TODO left).

##### W11-KH7
- Người: Khang
- Tuần: 11 | Giờ ước tính: 5 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Biểu tượng trait quân (tàng hình, tự nổ, bất tử một lần, hồi sinh, ủi thẳng) kèm chữ trong preview wave PREP, Tháp Hazard và hover quân; preview boss hiện vũ khí sẽ rơi; tối đa 5 loại kể cả boss
- Nghiệm thu: Preview wave hiện đúng loại quân và trait của wave sắp tới
- Tệp liên quan: ui/panels/wave_preview_panel.tscn (hiện mới có scene), ui/hud/parts/enemy_bar_layer.*
- ID SRS: EN-18, MSE-06, 3.3.2, WPN-11
- Cần xong trước: W10-KT7, W11-MH11
- Ghi chú bàn giao: Trait icons with their names (stealth, explode, undying once, revive, charge) in three places: the new PREP wave preview (ui/hud/parts/wave_preview.*, larger text at a fixed width, up to five types with the boss first, a line when the boss will drop a weapon not owned yet, and a > button on its left that folds the whole panel down to a < button, like the skill slots), the Hazard Trial tower tooltip, and a name and traits box above a hovered enemy after GameConfig.hover_info_delay (0.3 s). EnemyTraits keeps the trait list and names in one place. @Ender-Via: add traits to EnemyData, send wave_preview_ready in PREP and emit weapon_gained in RunState.grant_weapon() (the weapons left only go down then); until then the preview stays hidden and traits come from EnemyTraits.overrides in the test (TODOs left). @kiezroth: the preview composition should come from the WaveScript (TODO left). @kimvux: the icons are drawn shapes until trait icons exist (TODO left in trait_glyph.gd). Runner tests/test_alerts_and_wave_preview.tscn.

##### W11-KH8
- Người: Khang
- Tuần: 11 | Giờ ước tính: 2 | Nguồn: SỬA
- Trạng thái: Xong
- Việc: SummaryPanel: dòng 'Nhận vũ khí X', ghi chú gold/XP/Mithril của Hazard đã cộng lúc rời phòng, bỏ dòng gọi sớm (nếu còn)
- Nghiệm thu: Dòng vũ khí chỉ hiện khi có rơi; SUMMARY khi Fortress dưới 30% gợi ý 'Sửa Fortress bằng Mithril' (FORT-06)
- Tệp liên quan: ui/screens/summary_panel.gd
- ID SRS: 3.3.4, WPN-11
- Cần xong trước: W11-MH9
- Ghi chú bàn giao: SummaryPanel adds the "Nhận vũ khí" row (summary key weapon_gained, falling back to the weapon_gained signal; TODO for @kiezroth), a note that Hazard Trial rewards were added when leaving the tower, and the repair hint at or under FortressStats.low_hp_warning_pct (the HUD warning threshold): repair with Mithril, or win a Hazard Trial when there is none; the Fortress value turns orange with it, and the same hint shows under the HUD Fortress bar in the next PREP. No early-call line was left.

#### Kim (Art/Level/Audio), tuần 11, 36.5h

##### W11-KM1
- Người: Kim
- Tuần: 11 | Giờ ước tính: 2 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Accessibility ACC-05, 06 và kiểm UI-05 (gồm biểu tượng trait quân)
- Nghiệm thu: Không nhấp nháy quá 3 lần/s
- Cần xong trước: W10-KM4
- Ghi chú bàn giao: Screen shake already follows the Accessibility setting through CameraRig.shake_scale (normal, 50 %, off). Reduce flashing now also removes the white core of the cannon blast (`art/vfx/cannon_blast.gd`); the boss core, fire zone, Fortress border and hit flash already honoured it. Every repeating effect was checked at or under 3 per second. The drawn trait shapes are replaced by five icons in `art/icons/traits/` (64 px, shown at 26 px), each a different shape and always next to the trait name. Verified by `tests/test_accessibility.tscn` (12 checks).

##### W11-KM2
- Người: Kim
- Tuần: 11 | Giờ ước tính: 3 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: Âm thanh hoàn chỉnh (AUD-06..09, -14 LUFS nhạc, -12 LUFS SFX); sting thắng và sting RunEnd endless
- Nghiệm thu: Nhạc .ogg, SFX .wav
- Ghi chú bàn giao: Every SFX is now a 16-bit 44.1 kHz .wav normalized toward -12 LUFS (true peak -1 dBTP, at most 6 dB of limiting, so short clicks stay a bit under); music stays .ogg at -14 LUFS. AudioManager plays the AUD-07 cues from EventBus: Stomp wind-up (stomp telegraph), level up, reward cards, tower destroyed, Fortress heavy hit (one hit of fortress_heavy_hit_pct = 5 % of max HP or more), the T1 alert siren and a heartbeat on low commander HP (promised in #195). New MusicLibrary stings: victory_sting on run_victory (PREP music after) and endless_end_sting at RunEnd when the run had passed the victory wave. Crossfade, Pause and focus mute (AUD-06, AUD-08) were already in. Sources in `audio/CREDITS.md`, all Kenney CC0. Verified by `tests/test_audio_manager.tscn` (116 checks).
- Cần xong trước: Mốc B2

##### W11-KM4
- Người: Kim
- Tuần: 11 | Giờ ước tính: 3 | Nguồn: CŨ
- Trạng thái: Chưa bắt đầu
- Việc: Tổ chức playtest >= 5 người ngoài nhóm trên bản có Hazard, vũ khí, quân mới, biểu mẫu thu thập
- Nghiệm thu: Có số liệu thời gian sống và Cấp Chỉ huy
- Cần xong trước: Mốc B2

##### W11-KM5
- Người: Kim
- Tuần: 11 | Giờ ước tính: 2 | Nguồn: CŨ
- Trạng thái: Chưa bắt đầu
- Việc: Sửa lỗi Art/Audio từ playtest
- Nghiệm thu: Danh sách lỗi đã đóng
- Cần xong trước: W11-KM4

##### W11-KM6
- Người: Kim
- Tuần: 11 | Giờ ước tính: 1.5 | Nguồn: CŨ-SỬA
- Trạng thái: Xong
- Việc: Kiểm navmesh agent lớn và boss_melee_point trên hành lang mới với 3 công trình grid
- Nghiệm thu: Có đường cho agent bán kính 1.6 m
- Cần xong trước: W9-KM6
- Ghi chú bàn giao: `tests/test_large_agent_layouts.tscn` lists every legal layout of three ground buildings with the build rule (50 116 on the 68 cells), takes the tightest ones (refused with 3 m more width), builds eight of them for real on `level.tscn`, rebakes and checks a 1.6 m agent path on the large-agent navmesh from the spawn to the Bulwark standing point and to the gate: all reach. No change to the level was needed. Runs in about 2 minutes.

##### W13-KM2
- Người: Kim
- Tuần: 11 | Giờ ước tính: 2 | Nguồn: DỜI
- Trạng thái: Xong
- Việc: Vòng sáng slot ở PREP, tắt ở COMBAT (SLOT-06) [dời từ tuần 13]
- Nghiệm thu: Chỉ hiện trên slot còn xây được
- Cần xong trước: W7-KM1
- Ghi chú bàn giao: The ring on/off in PREP and COMBAT and on free slots only were already in (SlotManager.set_rings_visible, Slot.set_buildable_visible). Added the locked ring: once max_ground_buildings ground slots hold a tower or rubble, the empty ground cells show a dim grey, dashed, steady ring (`systems/build/slot_ring.gdshader`, `Slot.set_locked`), updated by SlotManager on every slot change and on PREP; wall slots never lock. Verified by `tests/test_slot_ring_lock.tscn` (11 checks).

##### W13-KM4
- Người: Kim
- Tuần: 11 | Giờ ước tính: 2 | Nguồn: DỜI
- Trạng thái: Xong
- Việc: Preset hạt FBK-09 [dời từ tuần 13]
- Nghiệm thu: Giới hạn 500/1500/3000
- Cần xong trước: W7-KM1
- Ghi chú bàn giao: The 500/1500/3000 limit (Graphics tab, W10-KM3) now feeds one shared budget, `art/vfx/particle_budget.gd` (ParticleBudget.limit). Every effect manager joins the group `particle_source` and reports `active_particles()`: HitFxManager, SkillFxManager, BuildFxManager, DestroyFxManager and BossFxManager, so the managers no longer each count against the full limit. Extras (muzzle flashes, arrow hits, skill dust and embers, build dust) are skipped when a new one would go over; main effects (cannon blasts, a tower breaking, the boss plates and steam) always play. Telegraphs use meshes and are never touched. Verified by `tests/test_particle_budget.tscn` (11 checks).

##### W11-KM7
- Người: Kim
- Tuần: 11 | Giờ ước tính: 3 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Chỉnh camera cùng Level trên map thật: size Frontline và overview, camera_bounds, tốc độ dịch; chạy CM1, CM2, CM3
- Nghiệm thu: CM1, CM2, CM3 đạt trên map thật
- Cần xong trước: W9-KM6
- Ghi chú bàn giao: CM1, CM2 and CM3 pass on `main.tscn` with the current values (Frontline 14, overview 23.5, bounds 32 x 12 with frontline_depth 12, pan 14 m/s, recenter 0.3 s); nothing needed tuning. `tests/test_camera_flow.gd` now runs at 1920x1080 headless so the Frontline view width is measured (13.2 m each side), and also checks holding a pan key past both ends and across the corridor stays in the bounds, and the commander at the far walkable point of each end is followed but the focus stays in the bounds.

##### W11-KM8
- Người: Kim
- Tuần: 11 | Giờ ước tính: 8 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Model vũ khí và VFX: Frost (lớp băng), Chain Lightning (tia điện), Burn (lửa), Rampage (đổi ánh kiếm kèm biểu tượng), Swift (vệt chém nhanh), icon; dùng lại mesh vũ khí KayKit hiện có
- Nghiệm thu: Mỗi vũ khí nhận ra được ở camera chuẩn, giảm nhấp nháy theo ACC-06
- Tệp liên quan: contents/, art/vfx/, art/icons/
- ID SRS: FBK-13, WPN-01
- Cần xong trước: W9-NG6
- Ghi chú bàn giao: Five sword models in `contents/assets/weapons/` (source `source/weapons.blend`), made from the KayKit swords with hilts of other KayKit weapons, chipped blades and a blade gradient: Frost blue, Chain Lightning violet, Burn orange, Rampage a red serrated greatsword, Swift a short green blade. Each `weapon_<id>.tscn` is the model plus its blade effect (`art/vfx/weapon_blade_fx.gd`: snow, sparks, embers, a fast streak; Rampage embers and glow grow through its HP bands, with one to three chevrons over the commander so the band does not read from colour alone). The Fox model now has `WeaponMount` and the `weapon_mount` / `weapon_default_model` groups, so `Commander._swap_weapon_model` shows the equipped sword. `WeaponFxManager` (in `level.tscn`) draws icy mist and a blue tint on slowed units, flames on burning units and a violet bolt with white and yellow strands plus a white orb at each Chain Lightning target; HitFxManager no longer plays a sword slash for weapon-effect damage. Icons in `art/icons/weapons/`, rendered from the `Icon_*` scenes of the .blend with the tower icon frame and light. Particles count toward ParticleBudget; Reduce flashing dims the bolt and the Rampage glow. Verified by `tests/test_weapon_fx.tscn` (23 checks); `tests/test_playtest_weapon_fx.tscn` shows every weapon on three pinned Grunts.

##### W11-KM9
- Người: Kim
- Tuần: 11 | Giờ ước tính: 6 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Model quân mới, phần 2 (Suicide Squad, Captain, Knight, Undead) và hiệu ứng FBK-14 (giáp sáng Knight, xương Undead, telegraph nổ)
- Nghiệm thu: Bốn loại khác nhau rõ; telegraph hiện trước nổ
- Tệp liên quan: contents/, art/
- ID SRS: 3.7.8, FBK-14, FBK-06
- Cần xong trước: W10-KT7
- Ghi chú bàn giao: Models only, in `contents/assets/characters/enemy and boss/`, built on the KayKit skeletons: `suicide_squad_model.tscn` (Archer skeleton with a red outfit (`toon_cloth_tint.gdshader` tints the clothing and gear only, the bones stay white), a KayKit bomb on the back, no weapon), `captain_model.tscn` (bronze outfit with white bones, 1.1x the Squad's size, the Skeleton_Warrior helmet instead of the hood, a bigger bomb and a sword, melee clips), `knight_model.tscn` (the KayKit commander-pack Knight body with the Skeleton_Warrior skull, jaw, eyes and helmet on the same Rig_Medium, `knight/skeleton_knight.glb`, body tinted toward the skeleton palette; sword and large shield) and `undead_model.tscn` (Mage skeleton in mossy green with a scythe). Effects the unit code calls (scripts in `art/characters/`): `set_fuse(bool)` on the Squad and Captain (bomb glows red, pulse under 3/s, steady with Reduce flashing), `set_invulnerable(bool)` on the Knight (gold armour glow and a shield icon over the head) and `set_reviving(bool)` on the Undead (green bones swirling and a ground ring). The red ring before the blast is the existing telegraph: the unit sends `telegraph_started` and TelegraphFxManager draws it. Hooking the models to enemy scenes and data waits for W10-KT7. Verified by `tests/test_new_enemy_models_2.tscn` (21 checks).

##### W11-KM10
- Người: Kim
- Tuần: 11 | Giờ ước tính: 4 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Model 3 bậc cho tower, phần 2 (Barricade và Trạm hồi phục, bậc 2 và 3)
- Nghiệm thu: Bậc 2 và 3 khác bậc 1
- Tệp liên quan: entities/tower/barricade.tscn, heal_station.tscn
- ID SRS: TWR-17
- Cần xong trước: W10-KM10
- Ghi chú bàn giao: Heal station: `contents/assets/towers/heal_station_tiers.glb` holds three tiers and `heal_station_model.gd` shows the one for the current tier and fits the energy orb to it. Barricade: three tier models (`contents/assets/towers/barricade/barricade_tier1..3.fbx`) in `barricade_tower_model.tscn`, made by kiezroth with Hyper3D Rodin.

### Tuần 12 (30/11-6/12)

**Đổi kế hoạch ngày 3/12:** tuần này làm cho xong Update 1 theo SRS, không chạy lại bộ test của luật cũ. Đóng băng tính năng vẫn là 6/12. Test của phần nào đi cùng PR của phần đó (Definition of Done, mục 1), ngày 6/12 chỉ chơi thử một lượt và build. Yêu cầu chi tiết nằm ở SRS; tài liệu trong `docs/update1/` chỉ để tham khảo, **lệch với SRS thì theo SRS**. Bảng Excel chưa được cập nhật theo kế hoạch này.

**Chốt 3/12: giữ theo SRS** ở bốn chỗ commit d1f48ee7 ghi khác: đồng hồ wave = spawn_duration + 30 s; boss rơi 5 Mithril, boss trong Hazard không rơi 5 viên này; giới thiệu boss 2 s, đóng băng tất cả; boss chết mà map còn quân thì chờ sạch map rồi mới vào PREP 30 s, wave sau không ra trước đó (WAVE-19). Tài liệu trong `docs/update1/` chưa sửa theo.

**Chia lại so với mục 2:** tuần này Mạnh làm luồng wave, Kim làm Hazard Trial, Kiệt nhận kinh tế, sửa thành, xây và bán. Sửa tệp thuộc thư mục người khác thì tag chủ thư mục trong PR.

#### Lịch trong tuần

| Ngày | Phải có trên `main` cuối ngày |
| --- | --- |
| Thứ 5, 3/12 | W12-NG6; phần khung của W12-MH17; merge các PR đang mở (#280, #281, #284, #285, #288, #289) và nhánh phím T; marker spawn của W12-KM7 |
| Thứ 6, 4/12 | W12-MH17 (đường găng), W12-KT14, W12-NG9; chốt nội dung từng tab bách khoa |
| Thứ 7, 5/12 | Các task còn lại, ghép vào `main` trong ngày |
| Chủ nhật, 6/12 | Chỉ ghép và sửa lỗi; W12-NG12; đóng băng |

**Chống nghẽn:** nhiều task chờ W12-MH17. Mạnh merge phần khung trước, trong ngày 3/12 hoặc sáng 4/12: số wave gắn trên quân, tín hiệu wave bắt đầu và clear, không còn đi vào SUMMARY và REWARD_PICK. Phần còn lại merge sau. Task đang chờ thì dựng trước bằng tín hiệu của W12-NG6 với dữ liệu giả rồi ghép. Kiệt bắt đầu bằng W12-KT14 và W12-KT17.

#### Số khởi điểm chốt 3/12

| Giá trị | Task dùng |
| --- | --- |
| Vòng chọn tại slot: giữ G 0.25 s, cách slot không quá 2.5 m (BLD-17, INP-12) | W12-NG6, W12-KH7, W12-KH9 |
| Giá 5 cấp Hoàn vốn: 30 / 50 / 70 / 100 / 140 | W12-KT14 |
| Sát thương quân Hazard: 1 + 0.15 × (x − 1) (HZT-22) | W12-KM13 |
| Hạng thắng: A đến 22 phút, B đến 28 phút, còn lại C. Hạng endless theo wave: A+ 30, S 35, S+ 40, SS 50, SSS 60 (SCR-23, SCR-21) | W12-KH11 |

Sát thương Hazard và ngưỡng hạng chưa chơi thử, xem lại sau playtest.

#### Việc đã xong hoặc gần xong trong bản nháp

| Việc | Hiện trạng ngày 3/12 |
| --- | --- |
| Vùng cấm Cannon 4 m, bỏ qua intro, gợi ý trạm hồi máu | Có code, PR #285 chưa merge (W12-NG7) |
| Camera mới | W12-MH6 xong; đổi phím sang T còn ở nhánh riêng (W12-NG7) |
| Hiệu ứng debuff, độ bền kiếm | Chỉ có tài liệu, chưa thấy code ở nhánh nào, nên vẫn giữ task (W12-NG8, W12-NG9) |
| Background cửa hàng | PR #282 đã merge (W12-KM12) |
| Thời tiết | Phần hình ở PR #288; chưa gắn vào arena, chưa có chỉ số (W12-KM10) |
| Bách khoa, lore | PR #280 và #284 chưa merge (W12-KH8, W12-KT11) |
| Skill tree | Không nằm trong SRS Update 1; Mạnh làm nếu còn giờ, không tính vào tuần này |

#### Khối lượng và thứ tự cắt

| Người | Ngọc | Kiệt | Mạnh | Khang | Kim |
| --- | --- | --- | --- | --- | --- |
| Giờ task mới | 32 | 33 | 35 | 29 | 32 |
| Giờ mỗi ngày (4 ngày) | 8,0 | 8,2 | 8,8 | 7,2 | 8,0 |

Khối lượng này vượt xa mức 18h mỗi người của bảng cũ. Nếu tới tối 5/12 chưa ghép được thì ẩn bớt theo thứ tự: thẻ nguyền rủa (W12-MH12), Hoàn vốn (phần SELL_REFUND của W12-KT14), chỉ số thời tiết (W12-KM10), hiệu ứng trạng thái (W12-NG8), nhiều điểm spawn (W12-KM7, W12-KT9), độ bền vũ khí (W12-NG9, giữ Mithril rơi). Không cắt W12-NG6, W12-MH17, W12-KM9, W12-KT14 vì thiếu chúng thì game không chơi được theo luật mới.

#### Điểm ghép Update 1

1. **SUMMARY và REWARD_PICK bị bỏ khỏi luồng chính** (W12-MH17). Mọi chỗ đang chờ hai state này (thưởng, save, HUD, camera, tutorial, âm thanh) phải chuyển sang tín hiệu mới.
2. **`is_prep()` không còn là khóa.** Xây, nâng, sửa chạy mọi lúc game không pause và chỉ huy không ở Hazard; đổi vũ khí chạy cả trong Hazard (WPN-13).
3. **Nguồn kết liễu** quyết định vàng (W12-KT12) và độ bền (W12-NG9): dùng chung một trường trong `DamageInfo`.
4. **Mithril** có bốn nơi đụng tới: rơi (W12-KT12), sửa thành (W12-KT13), sửa vũ khí (W12-NG9), Hazard (W12-KM13).
5. **`wave_manager.gd`** bị W12-MH17, MH18, MH12, KT9 và KM13 cùng sửa: Mạnh là người merge, người khác không sửa trực tiếp khi W12-MH17 chưa vào `main`.
6. **Tên tín hiệu** chốt ở W12-NG6; đổi tên sau đó phải báo cả nhóm.
7. **Phím E** có hai action riêng: `heal_channel` ở trạm hồi (cả PREP lẫn combat) và `hazard_enter` ở cổng Hazard.
8. **`ui/panels/fortress_panel.gd`** bị W12-KT13 và W12-KH7 cùng sửa: báo nhau trước, merge KT13 trước.

#### Task tuần 12 cũ

| Xử lý | Task |
| --- | --- |
| Bỏ (đệm sửa lỗi và chạy lại test của luật cũ) | W12-NG2, W12-NG5, W12-KT2, W12-KT3, W12-KT6, W12-MH3, W12-KH2, W12-KM6 |
| Dời sang tuần 13 (cân bằng cuối, online, build đầy đủ, playtest, skin) | W12-NG1, W12-NG3, W12-NG4, W12-KT1, W12-KT5, W12-MH1, W12-MH4, W12-MH5, W12-KH1, W13-KH2, W12-KH5, W12-KH6, W12-KM3, W12-KM5 |

#### Ngọc (Player & Combat), tuần 12, 32h

##### W12-NG6
- Người: Ngọc
- Tuần: 12 | Giờ ước tính: 5 | Nguồn: MỚI (task ẩn)
- Trạng thái: Xong
- Việc: Đồng bộ hợp đồng chung Update 1. Khai báo EVB-49 và EVB-53..71 theo SRS mục 6.9, trừ EVB-54 (W12-KT12) và EVB-65 (W12-KT13). Đồng bộ chữ ký `state_changed`, `wave_started`, `commander_mode_changed` và `settings_changed` ở nơi phát, nơi nghe và test. Bổ sung tham số GameConfig mục 6.3 và đồng bộ giá trị khởi điểm theo EV2. Khai báo phím vật lý F (`weapon_swap`), G (`slot_wheel`), H (`slot_highlight_toggle`); gỡ Retreat và `build_toggle`.
- Nghiệm thu: Mọi người pull được SRS mới; project mở không lỗi đỏ; các module khác nối tín hiệu và đọc tham số được ngay, chưa cần logic phía sau
- Tệp liên quan: autoload/event_bus.gd, autoload/game_config.gd, project.godot, SRS_Endless_War_v3.0.md
- ID SRS: EVB-53..71, EVB-49, SRS 6.3, INP-01
- Cần xong trước: Không
- Ghi chú: Tag Kiệt (@Ender-Via), Khang (@WhoKeng) và Kim (@kimvux) khi mở PR. NG6 gỡ hệ số dọn wave, tỉ lệ sửa Mithril riêng, trần sát thương Hazard và tùy chọn bỏ qua intro boss. SUMMARY còn trả vàng đã tích lũy tới khi KT12 chuyển sang trả theo đòn kết liễu. KT13 hợp nhất giao dịch sửa thành; KM13 đổi luật thưởng và phạt máu Hazard; MH18 và NG10 hoàn thiện cơ chế pause của intro; NG9 nối hồi máu vào thưởng PREP mới; KH7, KT14 và NG9 nối logic cho G, H và F. Đã chạy main và các runner liên quan bằng Godot 4.7.2 headless.

##### W12-NG7
- Người: Ngọc
- Tuần: 12 | Giờ ước tính: 2 | Nguồn: Nháp tuần 12 (đã code, chờ merge)
- Trạng thái: Xong
- Việc: Đưa vào main các phần đã làm: vòng min range của Cannon, bỏ qua intro menu, gợi ý giữ E ở trạm hồi (PR #285); nút camera góc nhìn thứ ba đổi từ F5 sang T và đồng bộ phím trong SRS
- Nghiệm thu: Ba tính năng và phím T chạy trên main; SRS ghi đúng phím
- Tệp liên quan: ui/world/range_ring.gd, ui/screens/main_menu.tscn, systems/camera/, project.godot
- ID SRS: CAM-20, INP-01
- Cần xong trước: Không
- Ghi chú: Ba tính năng đã vào main qua PR #285. Phím T lấy từ nhánh week12/camera-view-key-t (code của Mạnh). Sửa thêm file của Kim (systems/camera/camera_rig.gd) và của Khang (ui/screens/control_list.gd); cần tag @kimvux, @WhoKeng và @kiezroth trong PR.

##### W12-NG8
- Người: Ngọc
- Tuần: 12 | Giờ ước tính: 5 | Nguồn: Nháp tuần 12 (hiệu ứng debuff)
- Trạng thái: Xong
- Việc: Component trạng thái dùng chung: Stun và Slow cho chỉ huy (vũng độc Centipede), tower bắn chậm khi Sniper bắn trúng; trạm hồi không xóa hiệu ứng; trong Hazard Trial hiệu ứng nằm trên bản sao chỉ số
- Nghiệm thu: Slow, Stun, chậm bắn đúng thời lượng, trúng lại chỉ làm mới; timer Slow không rò ra ngoài phòng Hazard; có runner
- Tệp liên quan: mới: common/status_component.gd; entities/commander/commander.gd; entities/tower/tower.gd; entities/enemy/skeletal_centipede.gd; systems/hazard/hazard_trial.gd
- ID SRS: CMB-12..17, TWR-19, EN-28, HUD-38, EVB-69
- Cần xong trước: W12-NG6
- Ghi chú: Thiết kế: docs/update1/status-effects. Đụng tower (Mạnh) và enemy (Kiệt). Runner: tests/test_status_component_runner. common/status_component.gd giữ Slow, Stun, miễn stun (chỉ huy) và FIRE_SLOW (tower); chủ thể tự gọi tick(). Enemy.apply_slow/apply_burn giữ nguyên. Tower chậm bắn bằng cách hồi bắn trôi chậm lại (get_fire_rate_mult), dấu hiệu tạm là vòng xanh entities/tower/fire_slow_mark.tscn, Kim có thể thay bằng art (W12-KT16 nghe status_effect_changed). Icon Slow, Stun tạm đặt dưới hai thanh HP (ui/hud/parts/status_row), hình vẽ bằng code, vị trí còn chờ chốt. Chuyển chế độ không còn xóa Stun (CMB-15). Số mới trong balance.xlsx: commander_slow_pct, commander_slow_max_duration, tower_fire_slow_pct, tower_fire_slow_duration. Không phải sửa skeletal_centipede.gd và hazard_trial.gd (dùng poison_pool.gd và hazard_trial_state.gd). Chưa chơi thử trong editor. test_aura_runner (2 mục) và test_stun_knockback_runner (1 mục) fail y như trên main. Sửa file của Mạnh (entities/tower/, entities/projectile/, balance/balance.xlsx, data/config/), của Kiệt (entities/enemy/, common/enemy_data.gd, data/enemies/) và của Khang (ui/hud/, data/locale/strings.csv); cần tag @kiezroth, @Ender-Via và @WhoKeng trong PR

##### W12-NG9
- Người: Ngọc
- Tuần: 12 | Giờ ước tính: 8 | Nguồn: Nháp tuần 12 (độ bền kiếm)
- Trạng thái: Xong
- Việc: Độ bền và đổi vũ khí trong trận: độ bền 40, trừ 1 mỗi quân chỉ huy kết liễu, về 0 thì tự cầm kiếm thường, sửa 1 Mithril = 10 độ bền, phím F đổi vũ khí có hồi chiêu 30 s, đổi được cả trong Hazard Trial (ra phòng vẫn cầm cây đã đổi), bỏ khóa 'chỉ đổi ở PREP'; thưởng hồi 10% máu khi vào PREP; boss rơi vũ khí thì cầm ngay với đủ độ bền; hàm sửa vũ khí chạy được khi panel đang làm game tạm dừng
- Nghiệm thu: Tower kết liễu không trừ độ bền; vũ khí hỏng không cầm lại được tới khi sửa; đổi được giữa combat; Hazard không hao; có runner; sửa được trong panel đang tạm dừng; quân chết vì Burn sau khi đã đổi cây thì trừ cây đang cầm, đang cầm kiếm thường thì không trừ (WP2)
- Tệp liên quan: entities/commander/commander.gd, common/weapon_data.gd, common/run_skill_state.gd, data/weapons/, systems/reward/weapon_drop.gd
- ID SRS: WPN-13..20, MTH-10, TIME-14, EVB-63, EVB-64, HZT-10, HZT-26
- Cần xong trước: W12-NG6; riêng thưởng hồi 10% khi vào PREP cần W12-MH17
- Ghi chú: Thiết kế: docs/update1/weapon-durability. Panel vũ khí do W12-MH11 làm, thống nhất tín hiệu trước. Phần luật đã xong; UI bản chốt chờ W12-MH11 và W12-MH13. UI tạm đã có: số độ bền và nút Sửa trong panel vũ khí, ô vũ khí hiện hồi chiêu đổi và rung khi bị từ chối; khi chưa có vòng chọn thì giữ F rồi thả vẫn đổi sang cây kế tiếp (lệch WPN-20, MH13 gỡ). Điểm cắm còn lại: weapon_panel.gd (bố cục PNL-21, số nổi "-1 Mithril", rung thẻ; MH11) và weapon_slot.gd (viền độ bền, vòng chọn, thẻ bay; MH13) có TODO(kiezroth). Đã ghép luồng wave liền mạch (W12-MH17): hồi 10% chỉ theo prep_started, đã gỡ nhánh dự phòng của luồng cũ. Sửa thêm file của Mạnh (systems/wave/wave_manager.gd: bỏ hàm cấp vũ khí boss), của Kiệt (systems/run/run_state.gd), của Khang (ui/hud/parts/weapon_slot.gd, ui/panels/weapon_*.gd); cần tag @kiezroth, @Ender-Via và @WhoKeng trong PR. Kèm sửa công cụ cân bằng (giữ sub_resource của file boss) và đưa prep_heal_pct trong balance.xlsx về 0.10 cho khớp .tres

##### W12-NG10
- Người: Ngọc
- Tuần: 12 | Giờ ước tính: 6 | Nguồn: MỚI (task ẩn)
- Trạng thái: Xong
- Việc: Phần hệ thống của luồng liền mạch: lý do pause riêng cho intro boss; `run_elapsed` tính theo game time trừ mọi lúc pause; ghi save khi wave bắt đầu spawn và khi boss chết (không còn ghi ở SUMMARY); bảng xếp hạng ghi game_version để không trộn điểm luật cũ; bỏ lý do pause của màn thắng và REWARD_PICK; đổi chế độ trong PREP theo cooldown thường, bỏ đổi tức thì; xếp hạng theo waves_cleared rồi run_elapsed; giữ E hồi máu ở trạm được cả trong PREP (heal_channel.gd đang chỉ cho COMBAT và BOSS_COMBAT); bỏ miễn sát thương theo PREP và SUMMARY trong commander.gd
- Nghiệm thu: Intro boss đứng mọi đồng hồ gameplay, Esc vẫn mở Pause; tắt game giữa run giữ đúng uy tín đã ghi; điểm nộp có game_version; ở PREP giữ E hồi được máu
- Tệp liên quan: autoload/time_manager.gd, autoload/save_manager.gd, systems/sync/, backend/, entities/commander/mode_switch.gd, entities/commander/heal_channel.gd, entities/commander/commander.gd
- ID SRS: TIME-14, RUN-03, SAV-20, LBD-04, LBD-06, LBD-07, TIME-12, HLT-20, DEAD-12, PRS-08
- Cần xong trước: W12-NG6; riêng phần ghi save cần W12-MH17
- Ghi chú: save_manager.gd thuộc Mạnh, systems/sync/ thuộc Khang. Intro boss: TimeManager.begin_boss_intro() thêm lý do pause BOSS_INTRO, về x1 rồi trả lại tốc độ, phát boss_intro_finished; MH18 chỉ cần đổi thời điểm boss ra. record_wave_summary đổi tên thành record_run_progress, ghi khi wave bắt đầu spawn và khi boss trên map chết (vẫn ghi đồng bộ trên luồng chính, chưa tách luồng ghi). game_version = 3.0.0; thứ tự xếp hạng ở backend đã đúng, không cần migration. Chỉ huy Frontline di chuyển và đánh được trong PREP. Panel thắng không còn dừng game; panel tự đóng của KH11 giờ dừng đếm chỉ khi game pause. test_auth_service (gọi backend dev thật) còn fail 5 mục, chưa đối chiếu với main. Sửa thêm file của Mạnh (autoload/save_manager.gd, systems/wave/wave_manager.gd), của Kiệt (systems/run/run_state.gd, autoload/game_config.gd), của Kim (systems/camera/camera_rig.gd, autoload/audio_manager.gd) và của Khang (ui/screens/victory_screen.gd, data/locale/strings.csv); cần tag @kiezroth, @Ender-Via, @kimvux và @WhoKeng trong PR

##### W12-NG11
- Người: Ngọc
- Tuần: 12 | Giờ ước tính: 3 | Nguồn: MỚI (task ẩn)
- Trạng thái: Chưa bắt đầu
- Việc: Công cụ dịch bảng cân bằng theo luật mới: bỏ cột `mithril_reward`, `clear_mult`; thêm cột độ bền, Mithril rơi; sinh lại .tres
- Nghiệm thu: Chạy công cụ hai lần cho kết quả giống nhau; game nạp được; runner BAL pass
- Tệp liên quan: tools/balance/, balance/balance.xlsx, data/waves/
- ID SRS: BAL-02, BAL-03
- Cần xong trước: W12-KT12

##### W12-NG12
- Người: Ngọc
- Tuần: 12 | Giờ ước tính: 3 | Nguồn: CŨ-SỬA (rút gọn từ W12-NG1)
- Trạng thái: Chưa bắt đầu
- Việc: Ngày 6/12: build Windows, chơi một run từ MainMenu tới ít nhất boss wave 10, ghi blocker. Chỉ thử khói, đo hiệu năng đầy đủ dời sang tuần 13
- Nghiệm thu: Có bản build chạy được; danh sách blocker kèm người nhận
- Tệp liên quan: export_presets.cfg
- ID SRS: SRS 7.3
- Cần xong trước: Mọi task tuần 12 đã merge hoặc đã ẩn

#### Kiệt (Enemy & Wave), tuần 12, 33h

##### W12-KT9
- Người: Kiệt
- Tuần: 12 | Giờ ước tính: 4 | Nguồn: Nháp tuần 12 (nhiều điểm spawn)
- Trạng thái: Xong
- Việc: Logic ba lối spawn: mỗi wave thường chọn một lối theo RNG wave, wave 1-3 chỉ lối chính; phát `wave_lane_chosen` (EVB-71) để map bật dấu báo lối của wave tới; chỉ huy không vào được cả ba vùng spawn, spawn_grace áp cho cả ba; mỗi lối một lane_curve để nav_progress so được giữa ba lối (enemy.gd đang dùng một đường chung)
- Nghiệm thu: Cùng run_seed cho cùng chuỗi lối; quân từ cả ba lối tới được thành, không kẹt
- Tệp liên quan: systems/wave/wave_manager.gd, levels/arena/arena_level.tscn (đọc marker), entities/enemy/enemy.gd
- ID SRS: SPN-16, SPN-17, SPN-03, SPN-04, SPN-02, EN-04, TWR-16, EVB-71
- Cần xong trước: W12-KM7, W12-MH17

##### W12-KT11
- Người: Kiệt
- Tuần: 12 | Giờ ước tính: 3 | Nguồn: Nháp tuần 12 (lore, bách khoa)
- Trạng thái: Xong
- Việc: Nội dung lore, quân, boss cho bách khoa: rút từ handbook (PR #284) vào chuỗi dịch, số liệu khớp luật Update 1 (Sniper làm chậm tower, boss rơi Mithril)
- Nghiệm thu: Mọi quân và boss có mục đọc được trong game; không có số liệu trái SRS
- Tệp liên quan: docs/bestiary.md, data/locale/strings.csv, ui/screens/encyclopedia_content.gd
- ID SRS: LOC-03
- Cần xong trước: W12-KH8
- Ghi chú: Chốt danh sách trường mỗi mục với Khang trước ngày 4/12

##### W12-KT12
- Người: Kiệt
- Tuần: 12 | Giờ ước tính: 5 | Nguồn: MỚI (task ẩn)
- Trạng thái: Xong
- Việc: Kinh tế mới: vàng theo đòn kết liễu (tower 35%), bỏ trả vàng cuối wave; uy tín cộng ngay, thưởng wave chỉ khi có PREP; tower hồi 35% khi vào PREP; Mithril rơi từ quân và boss; thưởng boss
- Nghiệm thu: Vàng đúng theo nguồn kết liễu; Mithril rơi đúng tỉ lệ với RNG theo wave; trạm hồi không tự hồi; có runner
- Tệp liên quan: systems/economy/, systems/reward/, entities/enemy/enemy.gd (nguồn kết liễu), data/waves/wave_rewards.tres
- ID SRS: GLD-11..13, FRT-07, RWD-06..08, PRS-02, PRS-07, MTH-08, BRW-10, BRW-12, TWR-18, WAVE-23, HLT-21, EVB-54
- Cần xong trước: W12-MH17
- Ghi chú: systems/economy và systems/reward thuộc Mạnh. NG6 đã bỏ hệ số dọn wave; task này chuyển vàng từ SUMMARY sang trả theo đòn kết liễu, đổi `enemy_died` sang EVB-54 và sửa mọi chỗ emit, connect trong cùng PR.

##### W12-KT13
- Người: Kiệt
- Tuần: 12 | Giờ ước tính: 3 | Nguồn: MỚI (task ẩn, fortress-repair)
- Trạng thái: Xong
- Việc: Một hành động sửa Fortress duy nhất, ba điều kiện: còn lượt và hết hồi chiêu, có 1 Mithril, chỉ huy ở gần (Commander mode luôn tính là gần); bỏ khóa chỉ sửa được ở PREP (fortress.gd, fortress_panel.gd)
- Nghiệm thu: Thiếu một điều kiện thì từ chối kèm lý do; gọi được từ phím R và từ panel; có runner
- Tệp liên quan: entities/fortress/, systems/build/, entities/commander/emergency_repair.gd, ui/panels/fortress_panel.gd
- ID SRS: REP-08..13, CMD-11..13, MTH-09, FORT-07, EVB-65
- Cần xong trước: W12-KT12
- Ghi chú: Thiết kế: docs/update1/fortress-repair. entities/fortress và systems/build thuộc Mạnh. NG6 đã chuyển tỉ lệ hồi gốc sang `GameConfig.emg_repair_base_heal_pct`; task này hợp nhất giao dịch, đổi `fortress_repaired` sang EVB-65 và sửa mọi chỗ emit, connect trong cùng PR.

##### W12-KT14
- Người: Kiệt
- Tuần: 12 | Giờ ước tính: 7 | Nguồn: MỚI (task ẩn)
- Trạng thái: Xong
- Việc: Xây, nâng, bán, thu hồi giữa trận: gỡ khóa is_prep(); từ chối ô có quân trong 1.5 m hoặc làm chặn đường, kiểm lại lúc xác nhận; hoàn 90% (Hoàn vốn tối đa 95%); thu hồi 100% trong 30 s; trụ có sẵn bán được từ wave 3; hộp xác nhận không dừng game; mục meta shop SELL_REFUND (giá 30 / 50 / 70 / 100 / 140); dọn đổ nát bất cứ lúc nào; luật cấm chặn kín kiểm từ cả ba lối spawn; vòng sáng slot do người chơi bật bằng `slot_highlight_toggle`, không còn gắn với PREP (mặc định tắt; đang mở panel Xây hoặc vòng chọn thì luôn hiện; ở Frontline slot trong tầm vẫn sáng)
- Nghiệm thu: Xây giữa combat chạy ở x1, x3; thu hồi sau khi đã bắn bị từ chối; SELL_REFUND lưu qua lần mở game; có runner
- Tệp liên quan: systems/build/build_service.gd, systems/economy/meta_shop_service.gd, data/config/meta_shop/, entities/tower/, systems/build/slot_manager.gd
- ID SRS: SELL-01, SELL-05, SELL-08..10, BLD-12..15, BLD-19, CLR-05, GRID-07, SPN-16, CMD-14, SLOT-09, SHP-14
- Cần xong trước: W12-NG6
- Ghi chú: systems/build, systems/economy, entities/tower thuộc Mạnh. Phần kiểm từ ba lối cần marker của W12-KM7

##### W12-KT15
- Người: Kiệt
- Tuần: 12 | Giờ ước tính: 5 | Nguồn: MỚI (task ẩn)
- Trạng thái: Xong
- Việc: Một lượt cân bằng 70% chỉ huy / 30% tower sau khi kinh tế mới vào: giá tower, thưởng vàng, nerf cung thủ đầu game; trước khi đo, cập nhật tests/wave_bot.gd cho luồng không còn nút Bắt đầu wave
- Nghiệm thu: Chạy wave bot tới wave 15 không thiếu vàng bất thường; số đổi nằm trong balance.xlsx
- Tệp liên quan: balance/balance.xlsx, tests/run_wave_bot.ps1, tests/wave_bot.gd
- ID SRS: SRS 3.9.1
- Cần xong trước: W12-KT12, W12-NG11, W12-MH17

##### W12-KT16
- Người: Kiệt
- Tuần: 12 | Giờ ước tính: 3 | Nguồn: MỚI (task ẩn)
- Trạng thái: Xong
- Việc: Dấu hiệu của luật mới trên thế giới 3D: viền quân tồn đọng vàng, cam, đỏ; hào quang quân mang thẻ nguyền rủa; dấu tower bị bắn chậm
- Nghiệm thu: Phân biệt được ba mức tuổi quân; không lẫn với đỏ cảnh báo; ghi màu vào art/palette.md
- Tệp liên quan: art/materials/, art/vfx/, art/palette.md
- ID SRS: WAVE-24, EN-31, FBK-16, MOD-05, FBK-17, TWR-19, CMB-17
- Cần xong trước: W12-MH17, W12-NG8

##### W12-KT17
- Người: Kiệt
- Tuần: 12 | Giờ ước tính: 3 | Nguồn: MỚI (task ẩn)
- Trạng thái: Xong
- Việc: Camera theo luồng mới: bỏ khung camera riêng của PREP, bỏ chuyển cảnh camera ở giới thiệu boss, bỏ các nhánh REWARD_PICK và SUMMARY; game không tự đổi góc nhìn, chỉ T đổi (bỏ đoạn _on_state_changed đang tự bật góc nhìn thứ ba khi vào COMBAT và BOSS_INTRO); sửa test camera
- Nghiệm thu: Vào run camera ở góc trên xuống; rời PREP, sang wave, boss ra và boss chết đều giữ góc đang chọn; vào rồi rời Hazard Trial thì về đúng lựa chọn trước đó; giới thiệu boss không lia camera (CM9); các runner camera pass
- Tệp liên quan: systems/camera/camera_rig.gd, systems/camera/camera_bounds.gd, tests/test_camera_flow.gd, tests/test_corridor_chase_camera.gd
- ID SRS: CAM-01, CAM-02, CAM-10, CAM-20, CAM-21, BOSS-51
- Cần xong trước: W12-NG7
- Ghi chú: systems/camera thuộc Kim

#### Mạnh (Tower & Build), tuần 12, 35h

##### W12-MH11
- Người: Mạnh
- Tuần: 12 | Giờ ước tính: 6 | Nguồn: MỚI (task ẩn trong rework HUD)
- Trạng thái: Chưa bắt đầu
- Việc: Ba phần UI đi kèm rework: bảng nhân vật (tab Thông tin, Kỹ năng), panel vũ khí (độ bền, nút sửa), dải tên boss khi giới thiệu
- Nghiệm thu: Mở panel đúng luật pause; panel vũ khí sửa được bằng Mithril ngay trong lúc panel đang tạm dừng; dải boss chạy trong lúc trận đóng băng
- Tệp liên quan: ui/panels/ (character_panel.gd, weapon_panel.gd, weapon_row.gd), ui/screens/boss_intro.tscn và boss_intro.gd, ui/hud/
- ID SRS: PNL-21, PNL-22, SCR-22, BOSS-51, BOSS-52, WPN-18
- Cần xong trước: W12-NG9, W12-MH18

##### W12-MH12
- Người: Mạnh
- Tuần: 12 | Giờ ước tính: 4 | Nguồn: Nháp tuần 12 (modifier wave)
- Trạng thái: Xong
- Việc: Thẻ nguyền rủa: từ wave 21, 10% mỗi wave thường; Linh hoạt (tốc độ +25%) và Bền bỉ; chỉ áp lên quân của wave đó
- Nghiệm thu: Cùng run_seed cho cùng kết quả; quân wave cũ không đổi chỉ số; có runner
- Tệp liên quan: data/waves/, systems/wave/
- ID SRS: MOD-01..06, EVB-62
- Cần xong trước: W12-MH17
- Ghi chú: Cắt đầu tiên nếu thiếu giờ. Phần hiển thị lá bài do W12-KM8

##### W12-MH13
- Người: Mạnh
- Tuần: 12 | Giờ ước tính: 10 | Nguồn: Nháp tuần 12 (rework HUD)
- Trạng thái: Xong
- Việc: HUD chính trong trận theo bản chốt: bố cục mới, thanh skill và ô đổi vũ khí, khối 'Wave N / 30' có nút gọi wave sau, nháy 5 s cuối trước wave mới và phóng to nhãn khi sang wave, thu gọn thông báo, bỏ màn tổng kết và khung xem trước đợt cũ; HUD trong phòng Hazard; vòng vũ khí chọn bằng cách thả F trên ô
- Nghiệm thu: 1920x1080 và 1280x720 không đè nhau; không còn toast đã bỏ; runner HUD cập nhật pass
- Tệp liên quan: ui/hud/
- ID SRS: HUD-14, HUD-16, HUD-17, HUD-24, HUD-26..30, HUD-32..34, HUD-36, ALR-21..26, XP-07, PNL-24
- Cần xong trước: W12-MH17, W12-NG6
- Ghi chú: Thiết kế: docs/update1/hud-rework. ui/ thuộc Khang, báo trước khi sửa
- Ghi chú: Các phần giao diện sau là placeholder, đang dùng asset tạm chưa duyệt: avatar cáo (render từ model); icon Aura và khiên bất tử; icon skill (art/icons/skills) và icon vũ khí trên ô F, vòng chọn, thẻ; icon khóa ô skill; mặt trước thẻ và đốm sáng; dấu "!" và "i" của toast; các phần vẽ bằng code (viền máu thấp, neon LV UP, quạt hồi chiêu, chấm lượt, số "-1 Mithril", bảng điều kiện sửa, vạch và thanh độ bền trong vòng chọn)
- Ghi chú: Nút sửa thành chỉ làm mờ theo đủ ba điều kiện khi phần luật sửa thành ba điều kiện (W12-KT13) xong; hiện dựa vào lần từ chối gần nhất. Số "-1 Mithril" chỉ hiện khi lần sửa thật sự trừ Mithril
- Ghi chú: Làm tiếp sau khi PR #304 và #311 vào main: HUD-29 (bảng nhỏ của nút sửa thành thêm dòng đến gần thành và dòng giá có Mithril, chờ #304) và HUD-36 (kiểm thẻ thưởng vẽ trước thanh máu boss và không đè cụm skill, chờ #311)

##### W12-MH17
- Người: Mạnh
- Tuần: 12 | Giờ ước tính: 11 | Nguồn: MỚI (task ẩn, đường găng)
- Trạng thái: Xong
- Việc: Luồng wave liền mạch: đếm ngược 30 s trước wave 1; đồng hồ wave = spawn_duration + wave_clock_extra; điều kiện hiện nút gọi wave sau; mỗi quân mang số wave; clear tuần tự; PREP có điều kiện; ngừng đi vào SUMMARY và REWARD_PICK; thắng/thua cùng frame; thang quân lẻ tính riêng từng wave; đồng hồ mở đầu đứng khi tutorial chưa xây đủ hai trụ; thắng thì bỏ cả quân đang chờ spawn
- Nghiệm thu: Chơi từ wave 1 đến 5 không có màn dừng nào; còn quân wave 1 thì wave 2 không clear; dọn sạch trước khi wave sau spawn mới có PREP; có runner
- Tệp liên quan: systems/wave/wave_manager.gd, entities/enemy/enemy.gd (thang quân lẻ), common/enums.gd, systems/run/
- ID SRS: WAVE-14..17, WAVE-20..23, EN-30, END-11, TUT-18, EVB-53, EVB-57..60
- Cần xong trước: W12-NG6
- Ghi chú: Nhiều task của cả nhóm chờ task này; mở PR sớm dù chưa trọn. Thư mục systems/wave và systems/run thuộc Kiệt. Merge hai đợt, phần khung đi trước (xem 'Chống nghẽn'). Gỡ luôn tín hiệu wave_start_requested, wave_summary_ready, summary_continue_requested (NG6 còn giữ)

##### W12-MH18
- Người: Mạnh
- Tuần: 12 | Giờ ước tính: 4 | Nguồn: MỚI (task ẩn)
- Trạng thái: Xong
- Việc: Wave boss mới: boss spawn khi khoảng 50% quân đã ra, không có đồng hồ wave, giới thiệu 2 s đóng băng tất cả, tốc độ về x1 rồi trả lại; boss chết, map sạch thì PREP 30 s
- Nghiệm thu: Boss ra giữa wave; không gọi được wave sau khi boss còn sống; intro không bỏ qua được; có runner
- Tệp liên quan: systems/wave/wave_manager.gd, systems/wave/boss_timer.gd, entities/enemy/
- ID SRS: WAVE-18, WAVE-19, SPN-18, BOSS-51..53, BOSS-56, TIME-12, TIME-14, EVB-61
- Cần xong trước: W12-MH17, W12-NG10
- Ghi chú: Wave boss mở bằng COMBAT; boss ra (kèm giới thiệu) sau khi một nửa quân của riêng wave đó đã ra, boss đang chờ vẫn tính là quân của wave. Đã chỉnh các test cũ vốn giả định boss ra ngay. Camera lúc giới thiệu chưa đổi (vẫn lia tới boss)

##### W12-MH6
- Người: Mạnh
- Tuần: 12 | Giờ ước tính: 6 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Camera góc nhìn thứ ba ở hành lang bằng T ở Frontline và Commander; PREP và boss intro về camera cũ rồi trả lại lựa chọn; Hazard Trial không đổi (CAM-20)
- Nghiệm thu: Runner test_corridor_chase_camera và các runner camera (camera_flow, camera_rig, camera_bounds, hazard_camera, boss_intro_camera) pass
- Cần xong trước: Không
- Ghi chú: Sửa thêm file của Kim (systems/camera/camera_rig.gd, chase_camera_settings.gd và chase_camera_fade.gd mới, levels/corridor/hazard_room.gd), của Ngọc (entities/commander/commander.gd) và của Khang (ui/world/selection_controller.gd: không hover, không chọn khi chuột bị khóa), cộng autoload/event_bus.gd (thêm signal camera_view_changed); thông số ở data/config/corridor_chase_camera.tres, phòng Hazard đọc data/config/hazard_chase_camera.tres. Cần tag @kimvux, @Rawisl và @WhoKeng trong PR.

##### W12-MH7
- Người: Mạnh
- Tuần: 12 | Giờ ước tính: 8 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Ghép skill ở REWARD_PICK: công thức nằm trong dữ liệu (`data/config/merge_blade_tempest.tres` trong `reward_pool.tres`), công thức đầu tiên Blade Tempest = Whirlwind + Sword Wave. Hai nguyên liệu cùng max thì lượt chọn chắc chắn có một thẻ ghép; chọn thẻ thì hai nguyên liệu biến mất, Blade Tempest vào ô nhỏ hơn ở Lv1 và tính là một lượt chọn; nguyên liệu không ra lại tới hết run. Thẻ nguyên liệu có icon gợi ý công thức và tooltip tự vẽ khi đã có ít nhất một nguyên liệu. Hiệu ứng ghép khi chọn thẻ, icon Blade Tempest viền màu lửa (SKL-20, SKL-21, SKL-22)
- Nghiệm thu: Runner test_reward_offer_runner, test_reward_flow_runner, test_reward_card, test_skill_bar, test_skill_runner, test_theme_accessibility, test_blade_tempest_runner, test_skill_data_runner pass; main scene không lỗi đỏ
- Cần xong trước: Không
- Ghi chú: Sửa thêm file của Khang (ui/screens/reward_card.gd và .tscn, reward_pick.gd, ui/hud/parts/skill_bar.gd, data/locale/strings.csv, tests/test_skill_bar.gd; thêm ui/screens/reward_merge_hint.gd), của Kim (ui/theme/main_theme.tres, art/palette.md, tests/test_reward_card.gd; thêm art/shaders/round_icon.gdshader, skill_ring_progress.gdshader và hai material cùng tên, icon blade_tempest_icon.png) và của Ngọc (data/skills/blade_tempest.tres: chỉ đổi icon), cộng autoload/event_bus.gd (chỉ sửa chú thích signal). Cần tag @WhoKeng, @kimvux và @Rawisl trong PR. Việc đọc lượt chọn và ô skill từ RunState trong systems/reward/reward_service.gd vẫn để lại vì RunState chưa giữ trạng thái skill.

##### W12-MH8
- Người: Mạnh
- Tuần: 12 | Giờ ước tính: 3 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Skeletal Centipede đáp trả khi Commander đánh vào lưng: số đòn của Commander trong vài giây gần nhất tạo ra áp lực tăng dần, làm điểm quay mặt và lăn tăng, điểm đẩy công trình giảm; đủ đòn thì boss bỏ cả đợt đẩy đã chốt và nhả khóa công trình. Hết đòn thì áp lực giảm về 0 và hành vi cũ quay lại. Bulwark không đổi
- Nghiệm thu: Runner test_centipede_runner pass (áp lực tăng theo số đòn, FACE thắng PUSH khi đủ đòn kể cả lúc đang đẩy, PUSH thắng như cũ khi không bị đánh, đòn từ trụ không tính, áp lực chạy theo delta của game, khóa công trình chỉ nhả khi đủ đòn); test_centipede_ai và test_boss_hud pass
- Cần xong trước: Không
- Ghi chú: Sửa file của Kiệt (@Ender-Via): entities/enemy/skeletal_centipede.gd, entities/enemy/centipede_brain.gd và common/centipede_boss_data.gd (thêm các thông số hurt_*); thêm case vào tests/test_centipede_runner.gd. Cần Kiệt xem lại hành vi này khi cân bằng boss.

##### W12-MH9
- Người: Mạnh
- Tuần: 12 | Giờ ước tính: 6 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Lõi tinh thể riêng cho Skeletal Centipede thay quả cầu lõi chung: luôn hiện từ phase 1 (gắn trước xương ức ở ngực, đục, không sáng); vỡ giáp thì lõi nhô ra trước một chút và sáng neon tím theo nhịp; Cuồng nộ chuyển đỏ (FBK-07, FBK-11, ENR-05). Bật lại hiển thị lõi của boss này
- Nghiệm thu: Runner test_centipede_fx_runner (gồm hai boss cùng lúc), test_boss_fx (Bulwark giữ quả cầu cũ), test_centipede_runner, test_boss_hud pass; main scene không lỗi đỏ; màu và độ sáng chỉnh trong art/materials/boss_centipede_core.tres
- Cần xong trước: Không
- Ghi chú: Mesh tinh thể lấy từ model Blender (art/vfx/centipede_core_crystal.tres). BossFxManager giờ giữ hiệu ứng riêng cho từng boss, nên hai boss cùng lúc đều có lõi. Sửa thêm file của Kim (art/vfx/boss_fx_manager.gd, art/palette.md; thêm shader, material và scene lõi trong art/) và của Kiệt (common/centipede_boss_data.gd, entities/enemy/skeletal_centipede.gd, data/bosses/skeletal_centipede_boss.tres). Cần tag @kimvux và @Ender-Via trong PR.

##### W12-MH10
- Người: Mạnh
- Tuần: 12 | Giờ ước tính: 10 | Nguồn: MỚI
- Trạng thái: Xong
- Việc: Sửa nóng v0.8, chủ yếu cho bản Web (PR #278): bỏ mọi giá trị shader riêng từng mesh để chỉ huy, tower, đống đổ nát và quân hiện đủ trên Web; gộp phần hiệu năng Web của nhánh w11/web-performance-v0.8; bảng xếp hạng và đồng bộ tài khoản chạy trên Web (không giải nén phản hồi hai lần); lần đầu vào trận trên Web vẽ trước mọi shader sau màn hình trắng; spinner sau cảnh ra cửa; mỗi wave bắt đầu ở góc nhìn thứ ba; Whirlwind, Blade Tempest, Sword Wave, Firebomb đo tới thân boss lớn; thêm hiệu ứng Slam và nổ vào arena; sửa lưỡi Centipede sáng mãi (mục 2.4, 3.2, CAM-20, SKL-29)
- Nghiệm thu: Các runner liệt kê ở mục Tested của PR #278 pass (gồm test_shader_warmup, test_loading_spinner, test_run_handoff, test_skill_hits_large_boss, test_auth_service); main scene không lỗi đỏ; bản Web hiện đủ vật thể và bảng xếp hạng; số shader biên dịch giữa wave 1 trên Web giảm từ 64 xuống 5
- Cần xong trước: Không
- Ghi chú: Sửa file của Kim (art/, arena level, menu room; 18 material hiệu ứng chuyển từ code sang art/materials/), của Khang (autoload/screen_manager.gd: spinner và làm nóng shader; ui/world/range_ring.gd), của Kiệt (entities/enemy/: điểm trúng chung cho boss, hurt box của Bulwark) và của Ngọc (systems/auth/auth_service.gd, các runner camera tắt mặc định góc nhìn thứ ba). Preset Web cần đặt export_templates/game_web.html làm Custom HTML Shell. Cần tag @kimvux, @WhoKeng, @Ender-Via và @Rawisl trong PR.

#### Khang (UI/UX & Meta), tuần 12, 29h

##### W12-KH7
- Người: Khang
- Tuần: 12 | Giờ ước tính: 8 | Nguồn: Nháp tuần 12 (panel xây và sửa tower)
- Trạng thái: Xong
- Việc: Một panel chung cho xây, nâng, sửa, bán, có nút sửa nhanh hoặc nâng nhanh; Commander mode bấm chuột; Frontline giữ G 0.25 s khi cách slot không quá 2.5 m để mở vòng chọn (Xây, Nâng, Bán, Thu hồi), thả G hoặc đi ra khỏi tầm thì đóng, ở góc nhìn thứ ba hiện con trỏ khi vòng mở; slot đổ nát xây lại được
- Nghiệm thu: Dùng được trong combat ở cả hai chế độ; panel tự đóng khi đổi chế độ hoặc vào Hazard; khi Pause chỉ đọc; vòng đóng không kéo theo hộp xác nhận đã mở; BD4 đạt
- Tệp liên quan: ui/panels/ (panel_host.gd, build_panel.gd, tower_panel.gd, heal_station_panel.gd, priority_panel.gd, fortress_panel.gd), ui/world/selection_controller.gd
- ID SRS: PNL-16..20, PNL-23, SELL-08, SELL-10, BLD-07, BLD-14, BLD-16..19, INP-12, SCR-24
- Cần xong trước: W12-KT14

##### W12-KH8
- Người: Khang
- Tuần: 12 | Giờ ước tính: 8 | Nguồn: Nháp tuần 12 (bách khoa toàn thư)
- Trạng thái: Xong
- Việc: Hoàn thiện bách khoa từ PR #280: các tab thao tác và tiền tệ, tower, quân và boss, skill, vũ khí; mở được từ menu và lúc Pause
- Nghiệm thu: Mỗi tab có đủ mục; không tràn khung ở 1280x720; chữ đi qua strings.csv
- Tệp liên quan: ui/screens/encyclopedia*.gd, data/locale/strings.csv
- ID SRS: LOC-03
- Cần xong trước: Merge PR #280
- Ghi chú: Không cần doc (polish). Mockup HTML đã có ở tools/encyclopedia_preview, gửi nhóm xem ngày 3/12

##### W12-KH9
- Người: Khang
- Tuần: 12 | Giờ ước tính: 5 | Nguồn: Nháp tuần 12 (guide trong game)
- Trạng thái: Xong
- Việc: Mở đúng trang bách khoa khi người chơi gặp cơ chế lần đầu; sửa tutorial theo luật mới (run bắt đầu ở Frontline, giữ G mở vòng chọn tại slot, không còn nút Bắt đầu wave)
- Nghiệm thu: Mỗi trang chỉ tự mở một lần theo tài khoản; tutorial qua được từ đầu đến cuối; không khóa cứng
- Tệp liên quan: systems/tutorial/, ui/screens/, autoload/save_manager.gd (cờ đã xem)
- ID SRS: TUT-01, TUT-08, TUT-10, TUT-18
- Cần xong trước: W12-KH7, W12-KH8

##### W12-KH10
- Người: Khang
- Tuần: 12 | Giờ ước tính: 2 | Nguồn: Nháp tuần 12 (làm lại credit)
- Trạng thái: Xong
- Việc: Làm lại màn credit
- Nghiệm thu: Đủ tên nhóm và nguồn asset khớp CREDITS.md, audio/CREDITS.md
- Tệp liên quan: ui/screens/, art/credits/game_credits.gd
- ID SRS: -
- Cần xong trước: Không

##### W12-KH11
- Người: Khang
- Tuần: 12 | Giờ ước tính: 4 | Nguồn: MỚI (task ẩn trong rework HUD)
- Trạng thái: Xong
- Việc: Màn thắng, màn thua, màn hết endless theo bản chốt, hạng theo SCR-23 (thời gian) và SCR-21 (wave); đổi mọi chữ 'Đợt' thành 'Wave'
- Nghiệm thu: Ba màn hiển thị đúng hạng và số liệu (VC6); không còn chữ 'Đợt' trong strings.csv
- Tệp liên quan: ui/screens/, data/locale/strings.csv
- ID SRS: END-10, END-11, PRS-06, SCR-23, SCR-21, SCR-11
- Cần xong trước: W12-MH17
- Ghi chú: Thiết kế: mục Màn thắng, Màn thua trong design_main_hud_in_run.md

##### W12-KH12
- Người: Khang
- Tuần: 12 | Giờ ước tính: 2 | Nguồn: MỚI (task ẩn)
- Trạng thái: Xong
- Việc: Nhạc theo luồng mới: bỏ nhánh SUMMARY; sting thắng phát khi bảng thắng hiện; rời Hazard thì về nhạc của state đang chạy thay vì nhạc PREP; PREP ngắn vẫn crossfade
- Nghiệm thu: Không còn chỗ nào chờ SUMMARY để phát nhạc; rời Hazard giữa combat nghe nhạc combat; test audio pass
- Tệp liên quan: autoload/audio_manager.gd, tests/test_audio_manager.gd
- ID SRS: AUD-06, SCR-23
- Cần xong trước: W12-MH17
- Ghi chú: autoload/audio_manager thuộc Kim

#### Kim (Art/Level/Audio), tuần 12, 32h

##### W12-KM7
- Người: Kim
- Tuần: 12 | Giờ ước tính: 5 | Nguồn: Nháp tuần 12 (nhiều điểm spawn, phần map)
- Trạng thái: Chưa bắt đầu
- Việc: Dựng hai lối spawn phụ trên map arena (SpawnNorth, SpawnSouth hiện chưa có trong scene), bake lại navmesh, dấu báo lối của wave tới (nghe `wave_lane_chosen`); đặt lane_curve cho từng lối (Kiệt dùng ở W12-KT9)
- Nghiệm thu: Ba lối đi được tới thành; dấu báo thấy được từ camera Commander và góc nhìn thứ ba
- Tệp liên quan: levels/arena/
- ID SRS: SPN-16, SPN-17, GRID-07, TWR-16, EVB-71
- Cần xong trước: Không
- Ghi chú: Doc đã chốt: docs/update1/multi-spawn. Đẩy marker lên trước ngày 4/12 để Kiệt làm W12-KT9

##### W12-KM8
- Người: Kim
- Tuần: 12 | Giờ ước tính: 6 | Nguồn: Nháp tuần 12 (bộ bài đợt quái)
- Trạng thái: Chưa bắt đầu
- Việc: Xấp bài wave: rút thẻ khi wave bắt đầu spawn, gộp thẻ theo loại quân, thẻ nguyền rủa riêng, rê chuột xem lại, số quân còn lại cập nhật
- Nghiệm thu: Không chặn thao tác combat; số trên thẻ khớp quân còn sống; không tràn khung ở 1280x720
- Tệp liên quan: ui/hud/ (mới), art/
- ID SRS: HUD-31, MOD-06, EVB-62, EVB-54
- Cần xong trước: W12-MH17
- Ghi chú: Làm art cho thẻ vũ khí rơi từ boss theo cùng kiểu thẻ wave; hiện thẻ này đang dùng khung màu phẳng tạm (art/cards/card_frame.gd, dùng trong ui/hud/parts/weapon_swap_cell.tscn)

##### W12-KM9
- Người: Kim
- Tuần: 12 | Giờ ước tính: 6 | Nguồn: Nháp tuần 12 (thưởng 3 chọn 1, đổi từ optional thành bắt buộc)
- Trạng thái: Chưa bắt đầu
- Việc: Ba lá bài ở giữa đáy màn hình, không dừng game, chọn bằng click, lượt chờ nối tiếp, thẻ bay vào ô skill hoặc avatar; không có nút Bỏ qua; chọn được cả khi đang ở Hazard Trial, thẻ áp lên trạng thái bên ngoài, bản sao trong phòng không đổi
- Nghiệm thu: Phím 1-3 vẫn dùng skill; Pause và intro boss thì không chọn được; không mất lượt chờ
- Tệp liên quan: ui/screens/reward_card.gd, ui/screens/reward_pick.gd, systems/reward/reward_service.gd
- ID SRS: RWP-10..13, XP-07, HZT-10, HUD-35, SKL-27
- Cần xong trước: W12-MH17
- Ghi chú: Bắt buộc vì REWARD_PICK bị bỏ; thiếu task này thì lên cấp không chọn được skill. Gỡ luôn tín hiệu reward_skip_requested (NG6 còn giữ)

##### W12-KM10
- Người: Kim
- Tuần: 12 | Giờ ước tính: 5 | Nguồn: Nháp tuần 12 (thời tiết)
- Trạng thái: Chưa bắt đầu
- Việc: Merge PR #288; gắn thời tiết vào arena, đổi ở wave 6, 11, 16…; chỉ số gameplay từng kiểu trong Resource; icon HUD; âm thanh nền
- Nghiệm thu: Wave 1-5 không có thời tiết; trong Hazard không áp chỉ số; hết kiểu thì chỉ số trả về như cũ; bản web đo fps một lần
- Tệp liên quan: art/weather/, data/ (mới), audio/
- ID SRS: WTH-01..09, TWR-20, HUD-39, EVB-70
- Cần xong trước: W12-MH17
- Ghi chú: Chỉ số đụng tower (Mạnh), enemy (Kiệt), Burn (Ngọc)

##### W12-KM12
- Người: Kim
- Tuần: 12 | Giờ ước tính: 2 | Nguồn: Nháp tuần 12 (background cửa hàng)
- Trạng thái: Chưa bắt đầu
- Việc: Chốt background cửa hàng (đã merge qua PR #282, kiểm xem còn thiếu gì) và merge icon, logo tên mới (PR #289)
- Nghiệm thu: Cửa hàng hiển thị đúng ở 1280x720; icon và logo mới trên main
- Tệp liên quan: levels/menu_room/, art/
- ID SRS: -
- Cần xong trước: Không

##### W12-KM13
- Người: Kim
- Tuần: 12 | Giờ ước tính: 8 | Nguồn: MỚI (task ẩn)
- Trạng thái: Chưa bắt đầu
- Việc: Hazard Trial luật mới: mỗi wave vào một lần, hệ số thưởng x2 đến x5, cỡ nhóm 5 đến 10, sát thương quân nhân 1 + 0.15 × (x − 1), thưởng theo từng quân, trận ngoài vẫn chạy, rời ra mất máu theo luật phạt, wave boss có boss trong phòng, không còn thắng thua; phiên giữ wave và hệ số lúc vào; phạt máu trừ vào máu hiện tại
- Nghiệm thu: Vào được giữa combat; ở x5 máu quân ×3, sát thương ×1.6 (HZ3); rời giữa chừng giữ thưởng đã nhận; đồng hồ wave ngoài vẫn chạy; sửa test Hazard cũ; phòng kết thúc là tính đã dùng lượt, kể cả khi wave mới đã spawn lúc đang ở trong phòng (HZT-19); máu hồi từ PREP trong lúc ở phòng được giữ
- Tệp liên quan: systems/hazard/hazard_trial.gd, levels/corridor/hazard_room.gd, systems/wave/
- ID SRS: HZT-10, HZT-16..23, HZT-25..31, MTH-08, XP-08, GLD-14, DEAD-13, EVB-49, EVB-55, EVB-56
- Cần xong trước: W12-MH17
- Ghi chú: Hệ số đọc từ `hazard_damage_mult_step` trong GameConfig (W12-NG6 khai). systems/hazard thuộc Kiệt; phần sửa wave_manager.gd gửi qua Mạnh

##### W12-KM2
- Người: Kim
- Tuần: 12 | Giờ ước tính: 2 | Nguồn: CŨ
- Trạng thái: Xong
- Việc: Ghi credit và license mọi asset ngoài (gồm model dùng lại)
- Nghiệm thu: Danh sách license đủ
- Cần xong trước: Mốc B2

### Tuần 13 (7-14/12)

Chỉ test, sửa lỗi, báo cáo và video. 14/12 đóng băng bản nộp, 15 và 16/12 dự phòng, 17/12 diễn tập.

#### Ngọc (Player & Combat), tuần 13, 12h

##### W13-NG1
- Người: Ngọc
- Tuần: 13 | Giờ ước tính: 4 | Nguồn: CŨ
- Trạng thái: Chưa bắt đầu
- Việc: Báo cáo phần Player & Combat
- Nghiệm thu: Nộp đúng hạn
- Cần xong trước: Đóng băng 6/12

##### W13-NG2
- Người: Ngọc
- Tuần: 13 | Giờ ước tính: 4 | Nguồn: CŨ
- Trạng thái: Chưa bắt đầu
- Việc: Đệm sửa lỗi Combat, Skill, hiệu năng
- Nghiệm thu: Không blocker
- Cần xong trước: W12-NG12

##### W13-NG3
- Người: Ngọc
- Tuần: 13 | Giờ ước tính: 4 | Nguồn: CŨ
- Trạng thái: Chưa bắt đầu
- Việc: Hồi quy online và chạy thử toàn bộ demo từ máy sạch
- Nghiệm thu: Demo chạy từ máy sạch cả khi có và không có mạng
- Cần xong trước: W12-NG4

#### Kiệt (Enemy & Wave), tuần 13, 12h

##### W13-KT1
- Người: Kiệt
- Tuần: 13 | Giờ ước tính: 4 | Nguồn: CŨ
- Trạng thái: Chưa bắt đầu
- Việc: Đệm sửa lỗi Enemy, Boss, cân bằng theo playtest lần cuối
- Nghiệm thu: Không blocker
- Cần xong trước: W12-KT1

##### W12-KT4
- Người: Kiệt
- Tuần: 13 | Giờ ước tính: 4 | Nguồn: DỜI
- Trạng thái: Chưa bắt đầu
- Việc: Báo cáo phần Enemy và Wave [dời]
- Nghiệm thu: Nộp đúng hạn
- Cần xong trước: W12-KT1

##### W13-KT2
- Người: Kiệt
- Tuần: 13 | Giờ ước tính: 4 | Nguồn: CŨ
- Trạng thái: Chưa bắt đầu
- Việc: Chạy lại checklist 7.1 nhóm Enemy, Boss
- Nghiệm thu: Checklist đạt
- Cần xong trước: W12-MH17

#### Mạnh (Tower & Build), tuần 13, 12h

##### W13-MH1
- Người: Mạnh
- Tuần: 13 | Giờ ước tính: 4 | Nguồn: CŨ
- Trạng thái: Chưa bắt đầu
- Việc: Đệm sửa lỗi Tower, Economy, Save; hồi quy lần cuối
- Nghiệm thu: Không lỗi hồi quy
- Cần xong trước: W12-MH1

##### W12-MH2
- Người: Mạnh
- Tuần: 13 | Giờ ước tính: 4 | Nguồn: DỜI
- Trạng thái: Chưa bắt đầu
- Việc: Báo cáo phần Tower, Economy, Save [dời]
- Nghiệm thu: Nộp đúng hạn
- Cần xong trước: W12-MH1

##### W13-MH2
- Người: Mạnh
- Tuần: 13 | Giờ ước tính: 4 | Nguồn: CŨ
- Trạng thái: Chưa bắt đầu
- Việc: Hồi quy cuối online và kinh tế
- Nghiệm thu: Đạt
- Cần xong trước: W12-MH4

#### Khang (UI/UX & Meta), tuần 13, 12h

##### W13-KH3
- Người: Khang
- Tuần: 13 | Giờ ước tính: 3 | Nguồn: CŨ
- Trạng thái: Chưa bắt đầu
- Việc: Đệm sửa lỗi UI
- Nghiệm thu: Không tràn khung ở 1280x720
- Cần xong trước: W12-KH7

##### W12-KH3
- Người: Khang
- Tuần: 13 | Giờ ước tính: 4 | Nguồn: DỜI
- Trạng thái: Chưa bắt đầu
- Việc: Tổng hợp báo cáo (5 người) [dời]
- Nghiệm thu: Báo cáo đủ phần của 5 người
- Cần xong trước: W12-KT4, W12-MH2, W12-KM4

##### W12-KH4
- Người: Khang
- Tuần: 13 | Giờ ước tính: 2 | Nguồn: DỜI
- Trạng thái: Chưa bắt đầu
- Việc: Báo cáo phần UI/Meta [dời]
- Nghiệm thu: Nộp đúng hạn
- Cần xong trước: W11-KH3

##### W13-KH4
- Người: Khang
- Tuần: 13 | Giờ ước tính: 3 | Nguồn: CŨ
- Trạng thái: Chưa bắt đầu
- Việc: QA giao diện lần cuối sau đóng băng
- Nghiệm thu: Không tràn khung ở 1280x720
- Cần xong trước: W12-KH5

#### Kim (Art/Level/Audio), tuần 13, 12h

##### W13-KM5
- Người: Kim
- Tuần: 13 | Giờ ước tính: 3 | Nguồn: CŨ
- Trạng thái: Chưa bắt đầu
- Việc: Đệm sửa lỗi Art/Audio
- Nghiệm thu: Không blocker
- Cần xong trước: W12-KM12

##### W12-KM1
- Người: Kim
- Tuần: 13 | Giờ ước tính: 6 | Nguồn: DỜI
- Trạng thái: Chưa bắt đầu
- Việc: Quay video demo, ảnh chụp (có Hazard Trial, vũ khí, thắng và endless) [dời]
- Nghiệm thu: Video hoàn chỉnh có phần online và Trạm hồi phục
- Cần xong trước: Đóng băng 6/12, W13-NG3

##### W12-KM4
- Người: Kim
- Tuần: 13 | Giờ ước tính: 3 | Nguồn: DỜI
- Trạng thái: Chưa bắt đầu
- Việc: Báo cáo phần Art/Audio [dời]
- Nghiệm thu: Nộp đúng hạn
- Cần xong trước: Đóng băng 6/12

#### Dời từ tuần 12

Các task này giữ nguyên mã và nội dung. Test case nào đã đổi ở Update 1 thì chạy theo mục 7.1 mới của SRS. Tuần 13 vì vậy nặng hơn 12h mỗi người; nhóm tự bỏ bớt nếu cần.

##### W12-NG1
- Người: Ngọc
- Tuần: 13 | Giờ ước tính: 6 | Nguồn: CŨ-SỬA
- Trạng thái: Chưa bắt đầu
- Việc: Build Windows; đo ACP-01..04 trên máy yếu nhất (70 quân, 6 tower, 200 projectile)
- Nghiệm thu: 1% FPS thấp nhất >= 45; RunLoading < 5 s
- Cần xong trước: Đóng băng 29/11

##### W12-NG3
- Người: Ngọc
- Tuần: 13 | Giờ ước tính: 4 | Nguồn: CŨ-SỬA
- Trạng thái: Chưa bắt đầu
- Việc: Kiểm thử online AC1..AC8 cùng Khang, Kiệt, Mạnh; AC9 (lượt chơi thật nhanh nhất không bị từ chối)
- Nghiệm thu: AC1..AC9 đạt
- Cần xong trước: W11-KH4, W11-MH6

##### W12-NG4
- Người: Ngọc
- Tuần: 13 | Giờ ước tính: 3 | Nguồn: CŨ
- Trạng thái: Chưa bắt đầu
- Việc: Dự phòng demo: sao lưu backend, bản demo offline, kiểm tra backend trước ngày diễn tập
- Nghiệm thu: Chạy được demo khi tắt mạng
- Cần xong trước: W11-NG5

##### W12-KT1
- Người: Kiệt
- Tuần: 13 | Giờ ước tính: 6 | Nguồn: CŨ-SỬA
- Trạng thái: Chưa bắt đầu
- Việc: Cân bằng cuối trong balance.xlsx: boss_timer trước, HP sau; XP; wave 20-30 (SCL-04); Trạm hồi phục
- Nghiệm thu: Người mới diệt Bulwark trước giờ 60-75%; người thành thạo chạm wave 30
- Cần xong trước: W11-KT4, W11-KT6

##### W12-KT5
- Người: Kiệt
- Tuần: 13 | Giờ ước tính: 3 | Nguồn: CŨ
- Trạng thái: Chưa bắt đầu
- Việc: Kiểm thử AC6..AC8: thứ tự xếp hạng, luật nộp điểm, kiểm tra ở máy chủ
- Nghiệm thu: AC6..AC8 đạt
- Cần xong trước: W12-NG3

##### W12-MH1
- Người: Mạnh
- Tuần: 13 | Giờ ước tính: 6 | Nguồn: CŨ-SỬA
- Trạng thái: Chưa bắt đầu
- Việc: Hồi quy tower, economy, save; cân bằng kinh tế cuối trong balance.xlsx (nhịp danh vọng 3.9.2, giá 36 cấp)
- Nghiệm thu: Không lỗi hồi quy
- Cần xong trước: W11-MH3, W11-MH10

##### W12-MH4
- Người: Mạnh
- Tuần: 13 | Giờ ước tính: 7 | Nguồn: CŨ-SỬA
- Trạng thái: Chưa bắt đầu
- Việc: Kiểm thử AC3, AC4 và hồi quy Trạm hồi phục, SELL-05; chạy BL1..BL4, VC1..VC6, TU1..TU4
- Nghiệm thu: AC3, AC4 đạt; HT6..HT12 vẫn đạt
- Cần xong trước: W11-MH5

##### W12-MH5
- Người: Mạnh
- Tuần: 13 | Giờ ước tính: 2 | Nguồn: MỚI
- Trạng thái: Chưa bắt đầu
- Việc: Chạy lại runner BAL sau mọi lần chỉnh bảng cuối; chốt balance.xlsx và bộ .tres sinh ra
- Nghiệm thu: BL3 pass trên bản đóng băng
- Cần xong trước: W12-KT1

##### W12-KH1
- Người: Khang
- Tuần: 13 | Giờ ước tính: 4 | Nguồn: CŨ-SỬA
- Trạng thái: Chưa bắt đầu
- Việc: QA giao diện tiếng Việt (dấu, tràn khung, LOC-03) gồm chuỗi v2.0; đo UI < 10% frame (ACP-07)
- Nghiệm thu: Không tràn khung ở 1280x720
- Cần xong trước: W11-KH7

##### W13-KH2
- Người: Khang
- Tuần: 13 | Giờ ước tính: 2 | Nguồn: DỜI
- Trạng thái: Chưa bắt đầu
- Việc: Slow motion 0.2x cuối run trên hoạt cảnh RunEnd (FBK-10) [dời từ tuần 13]
- Nghiệm thu: RunState đóng băng trước khi chạy hiệu ứng
- Cần xong trước: W11-KH1

##### W12-KH5
- Người: Khang
- Tuần: 13 | Giờ ước tính: 7 | Nguồn: CŨ
- Trạng thái: Chưa bắt đầu
- Việc: Hoàn thiện Leaderboard và Login, chạy AC tests phía giao diện, QA chữ tiếng Việt màn mới, đo ACP-08
- Nghiệm thu: AC1, AC2, AC6, AC7 đạt
- Cần xong trước: W11-KH4

##### W12-KH6
- Người: Khang
- Tuần: 13 | Giờ ước tính: 2 | Nguồn: MỚI
- Trạng thái: Chưa bắt đầu
- Việc: Kiểm toàn bộ luồng người chơi mới: MainMenu -> tutorial -> wave -> Hazard -> RunEnd bằng tay một lượt và ghi lỗi
- Nghiệm thu: Danh sách lỗi luồng
- Cần xong trước: Đóng băng 29/11

##### W12-KM3
- Người: Kim
- Tuần: 13 | Giờ ước tính: 7 | Nguồn: DỜI
- Trạng thái: Chưa bắt đầu
- Việc: Skin UI (menu, shop, RunEnd, màn thắng), màn Splash và Loading, skin Login và Leaderboard [thay cho đệm; dời từ tuần 10]
- Nghiệm thu: Đồng bộ palette; hiển thị tiến trình tải
- Cần xong trước: W11-KH1, W11-KH6

##### W12-KM5
- Người: Kim
- Tuần: 13 | Giờ ước tính: 5 | Nguồn: CŨ
- Trạng thái: Chưa bắt đầu
- Việc: Playtest vòng 2 có online, ghi số liệu
- Nghiệm thu: >= 5 người chơi
- Cần xong trước: Đóng băng 29/11

## 5. Điểm cần nhớ khi ghép các phần với nhau

Những chỗ dễ làm 'rách' game nếu hai người làm riêng. Điểm ghép về state, pause, Mithril và Hazard nằm ở 'Điểm ghép Update 1' trong mục Tuần 12; các điểm theo luật cũ đã bỏ khỏi đây.

1. **Bảng cân bằng:** mọi `.tres` của nhân vật, skill, tower, vũ khí, quân, WaveScript, WaveRewardTable do công cụ sinh. Người sửa số phải sửa `balance.xlsx` rồi chạy lại công cụ (W9-NG7, W10-NG8) và chạy runner BAL (W11-NG10).
2. **Lưới và đường đi:** GRID-07 kiểm từ cả ba lối spawn (MAP-02); GRID-08 cấm xây quanh `boss_melee_point`; trụ có sẵn phải nằm ngoài vùng cấm.
3. **Run đầu tiên và các run sau:** `flags.tutorial_done` trong save quyết định có tutorial hay hai trụ có sẵn; cờ này đồng bộ theo tài khoản.
4. **Quân không va chạm nhau:** đổi gì ở đường đi hoặc spawn thì chạy lại crowd, thang kẹt và boss.

## 6. Việc ngoài MVP (không làm trừ khi MVP xong sớm)

WAVE-12 (công tắc tự bắt đầu wave), TUT-06 và TUT-16 (gợi ý tutorial thêm), StartSelect/StartPack soạn lại, Barrage, merge skill, Reroll, hoàn tác bán, rebind phím, migration save và các mục Should/Could khác của backlog trong bảng Excel. Các dòng backlog lỗi thời vì v2.0 (Trượng phép, di chuyển tower, STARTER_KIT) nằm ở sheet 'Backlog đề xuất chỉnh' của file Excel.
