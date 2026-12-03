# Thiết kế: luồng trận liền mạch cho bản Rehearsal (Unyielding Twilight)

Tài liệu này là phần bổ sung của plan Update 1 (PR #281), nằm cùng các tài liệu thời tiết, bộ bài wave, nhiều điểm spawn, Index book, lore. Chỗ nào các tài liệu khác của Update 1 hoặc roadmap cũ lệch với tài liệu này thì theo tài liệu này.

Vấn đề cần giải quyết: game bị đứt quãng, hết wave như bấm Esc; PREP thừa vì người chơi chỉ nâng cấp chứ không xây lại. Tham khảo: hiện trạng `origin/main` `a77fecc`.

## 1. Mục đích

Trận đấu phải chạy liền mạch. Ngoài lúc người chơi tự bấm pause, trận chỉ dừng một lần ngắn khi boss xuất hiện (mục 3.1). Mọi việc trước đây bị nhốt trong PREP (xây, nâng cấp, sửa thành, đổi vũ khí, chọn thẻ) chuyển sang làm ngay trong trận, vào lúc người chơi tự chọn. PREP không còn là pha bắt buộc giữa các wave mà là phần thưởng cho người dọn sạch map trước khi wave sau spawn (mục 3.1a). Kèm theo đó: cân bằng 70% Hero / 30% Trụ, vàng theo last-hit.

**Thành công:** người chấm chơi thử một lượt mà không gặp màn hình nào chặn luồng giữa các wave; Hero là nguồn sát thương chính; bản demo luôn chạy được.

**Chưa đạt dù code chạy đúng** (kiểm khi chơi thử):
- Quái các wave trước dồn lại quá đông, tới lúc boss ra thì màn hình rối, khó đánh boss.
- Chọn thẻ reward hoặc mở vòng chọn tại slot vẫn làm game đứng lại.
- Sau cân bằng, trụ vẫn giết phần lớn quái, Hero không phải nguồn sát thương chính.

## 2. Hiện trạng cần đổi (origin/main `a77fecc`)

| Mảng | Hiện tại | File chính |
| --- | --- | --- |
| Pha trận | PREP chờ nút Start, không đếm ngược; SUMMARY tự đóng sau 10 s; thắng wave 30 thì pause | `systems/wave/wave_manager.gd`, `common/enums.gd`, `autoload/game_config.gd`, `ui/hud/parts/start_wave_button.gd`, `ui/screens/summary_panel.gd` |
| Xây, bán, nâng cấp, dọn đổ nát, sửa thành | Chỉ khi PREP | `systems/build/build_service.gd`, `entities/fortress/fortress.gd` |
| Thẻ reward | Lên cấp cộng lượt chọn; bảng mở sau SUMMARY và pause | `systems/xp/xp_tracker.gd`, `systems/reward/reward_service.gd`, `ui/screens/reward_pick.gd` |
| Hazard Trial | Mời mỗi PREP, không có cờ tắt | `systems/hazard/hazard_trial.gd`, `ui/hud/parts/hazard_gate.gd` |
| Mithril | Nguồn duy nhất là thắng Hazard; tiêu để sửa thành | `hazard_trial.gd`, `autoload/run_state.gd`, `build_service.gd` |
| Độ bền vũ khí | Chưa có | — |
| Vàng | Cờ "Commander từng đánh trúng" nhân hệ số, không phải last-hit | `entities/enemy/enemy.gd`, `common/health_component.gd`, `common/wave_reward_table.gd` |
| Camera | Mặc định top-down | `systems/camera/camera_rig.gd` |

## 3. Quyết định đã chốt

### 3.1. Nhịp wave
- Bỏ nút Start wave và PREP bắt buộc. Vào trận có **đếm ngược 30 s trước wave 1** để đặt trụ đầu tiên; đây là PREP mở đầu, có ngay mà không cần điều kiện và không có thưởng PREP. Vàng khởi điểm giữ như cũ. Trong đếm ngược này bấm nút wave kế tiếp để vào sớm được.
- Mỗi wave thường chạy theo đồng hồ. Hết giờ thì wave sau spawn dù quái cũ còn. Dọn sạch map sớm thì thời gian còn lại là PREP (mục 3.1a).
- **Đồng hồ wave thường** (chốt 03/12) tính từ lúc wave bắt đầu spawn, dài bằng `spawn_duration` của wave đó cộng 30 s. Theo bảng wave hiện tại, `spawn_duration` từ 15 s (wave 1) tới 29,5 s (wave 30), nên đồng hồ từ 45 s tới 59,5 s. Phần cộng thêm là `wave_clock_extra` = 30 s, đặt trong `GameConfig` để cân bằng sau (thay `par_time_offset` 15 s). `par_time` chỉ còn dùng làm đồng hồ wave; hệ số vàng theo tốc độ dọn `clear_mult` và khoản vàng cuối wave bỏ.
- Nút **wave kế tiếp** (gọi wave sớm; icon hai cây kiếm bắt chéo nhau, mũi hướng lên): không có thưởng; **wave thường: chỉ hiện sau khi wave đã chạy 30 s; wave boss: nút ẩn suốt wave boss (kể cả lúc hộ tống ra trước boss) và khi đang chờ map sạch sau boss, hiện ngay khi PREP sau boss bắt đầu; PREP mở đầu: hiện ngay**; bấm thì wave kế spawn ngay và đồng hồ tính lại từ đầu; không giới hạn số lần bấm. Bấm trong lúc PREP thì PREP kết thúc, thưởng PREP đã nhận vẫn giữ.
- **Báo wave sắp ra** (chốt 03/12): trong 5 s cuối trước khi wave sau spawn, khối số wave trên HUD nháy nhẹ theo nhịp mỗi giây một lần, không hiện số giây. Áp cho mọi lần đồng hồ sắp hết: đồng hồ wave thường (kể cả lúc PREP), đếm ngược 30 s trước wave 1 và PREP 30 s sau boss. Gọi wave sớm thì wave ra ngay, không có nhịp báo. Mỗi lần sang wave mới (kể cả gọi sớm), nhãn "Wave N / 30" phóng to rồi thu nhỏ về cỡ cũ một lần. HUD vẫn không có đồng hồ đếm ngược.
- **Wave boss không dùng đồng hồ wave** (chốt 03/12). Quân hộ tống spawn trải theo `spawn_duration` của wave; **boss xuất hiện ngay sau khi quân hộ tống thứ ceil(N/2) đã ra**, N là số quân hộ tống (không tính boss). Nhịp của wave boss là đồng hồ Cuồng nộ `boss_timer` (chạy khi boss ra).
- **Intro boss dừng cả trận** (chốt 03/12): khi boss xuất hiện, dải tên boss chạy suốt 2 s (`boss_intro_duration`, `hud-rework/design_boss_intro.md`) và toàn bộ trận đứng lại: Hero (chặn cả input gameplay), trụ, quân, boss. Hết 2 s thì mọi thứ chạy lại cùng lúc. BOSS_INTRO vừa là một state của wave (COMBAT, BOSS_INTRO, BOSS_COMBAT) dùng cho luồng và HUD, vừa là một lý do pause của TimeManager dùng để đóng băng: mọi đồng hồ gameplay (đồng hồ wave, `boss_timer`, hồi chiêu, cửa sổ Thu hồi) đứng theo. Đồng hồ intro chạy theo thời gian thực và dừng khi có thêm lý do pause USER; Esc vẫn mở menu Pause. Vào BOSS_INTRO thì nhớ mức tua, về x1; hết intro tự trả đúng mức đã nhớ (x2/x3). Hero đang ở Hazard thì phòng Hazard cũng đứng theo. Hero không cần bất tử trong intro vì không gì đánh được.
- **Wave boss không chồng wave:** wave sau không spawn khi boss còn sống.
- **Sau boss luôn có PREP 30 s** (chốt 03/12). Boss chết thì chờ map sạch (kể cả quân hộ tống và quân wave cũ), rồi vào PREP sau boss dài `post_boss_prep` = 30 s, có thưởng PREP. Không có đếm ngược chạy ngay lúc boss chết và không có luật "hết 30 s còn quân thì wave sau spawn"; wave sau chỉ spawn khi PREP hết hoặc người chơi bấm nút wave kế tiếp.
- Bỏ màn tổng kết sau wave, không thay bằng gì. Vàng, XP và mọi phần thưởng từ quái nhận ngay khi tiêu diệt; ngoài thưởng PREP (mục 3.1a) không còn khoản thưởng nào cộng lúc hết wave.
- **Thắng:** boss wave 30 chết thì toàn bộ quân địch trên map chết theo, thắng như hiện tại. Bảng thắng mới là panel trực quan tự đóng sau 5 s (hoặc bấm nút bỏ qua), không pause và không còn nút chơi tiếp; đóng xong thì trận sang chế độ vô tận (xem `hud-rework/design_main_hud_in_run.md`, mục Màn thắng). Có thể thêm outro trước khi sang chế độ vô tận; bản rehearsal để placeholder.
- **Hết ở chế độ vô tận không tính là thua:** dùng cùng panel kết thúc với màn thua nhưng tông xanh, tiêu đề "đã sống sót", không có lý do thua, có hạng xếp loại theo số wave sống sót và ô kỷ lục (xem cùng tài liệu HUD, mục Màn thua và màn hết endless).
- Chữ hiển thị là "Wave", không dùng "Đợt".

### 3.1a. Clear wave và PREP có điều kiện (chốt 03/12)
- **Nhãn wave:** mỗi quân mang số wave của nó, gắn lúc spawn từ `spawn_queue` (cùng chỗ gắn modifier của thẻ nguyền rủa). Quân trong phòng Hazard không mang nhãn vì không thuộc wave nào.
- **Clear tuần tự:** wave N chỉ clear khi mọi quân của wave 1 tới N đều đã chết. Còn quân wave 1 thì wave 2 chưa clear được. Vì vậy `waves_cleared` luôn là chuỗi liên tục và bằng wave cao nhất đã clear.
- **Quân lẻ:** giữ thang hiện có, tính riêng cho từng wave từ lần spawn cuối của wave đó: marker định vị ở 60 s, FRENZY ở 240 s, cull ở 300 s. Quân bị cull tính như đã chết cho việc clear, nhưng vẫn không tính vào số kill.
- **PREP:** khi mọi quân trên map đã chết (cả map sạch) mà wave sau chưa spawn, phần thời gian còn lại của đồng hồ là PREP, kể cả khi chỉ còn 1 s. Wave clear trong lúc wave sau đã có quân trên map thì không có PREP.
- **Thưởng PREP**, nhận một lần khi PREP bắt đầu:
  - Hero hồi 10% máu tối đa (`prep_heal_pct` = 0,10).
  - Mọi trụ hồi 35% máu tối đa, thay cho hồi đầy. Trạm hồi phục vẫn không tự hồi.
  - Uy tín hoàn thành wave (2 + floor(w/5)) của wave cao nhất vừa clear. Wave clear mà không có PREP thì không có khoản uy tín này.
- Không gắn với PREP: thẻ lên cấp, vàng và XP khi giết quân, uy tín từ quân (cộng ngay khi giết), ghi save. Bỏ `wave_prestige_buffer` (50% uy tín của wave dở) vì không còn khái niệm wave dở.
- **Ghi save** khi một wave bắt đầu spawn và khi boss chết.
- **Quân tồn đọng có viền:** khi wave mới spawn mà quân của wave cũ còn sống, quân cũ có viền theo độ cũ: vàng khi cũ hơn một wave, cam khi cũ hơn hai wave, đỏ khi cũ hơn ba wave trở lên. Ví dụ wave 3 spawn khi còn quân wave 1 và wave 2 thì quân wave 2 viền vàng, quân wave 1 viền cam. Viền chỉ dùng cho việc này; quân mang thẻ nguyền rủa dùng hào quang dưới chân hoặc icon trên đầu (`design_wave_modifier.md`). Màu đặt trong `art/materials/` và ghi vào `art/palette.md`.
- **Trần 70 quân sống** giữ cứng như hiện tại; quá trần thì quân mới xếp hàng chờ.

### 3.1b. Vàng last-hit
- Đòn kết liễu từ phía người chơi (Hero, kể cả skill và sát thương theo thời gian của Hero) nhận **100%** vàng; từ trụ chỉ **30–40%**.
- Hero last-hit có **số nổi vàng và XP kiểu đặc biệt** để người chơi nhận ra.
- Barricade và mọi nguồn không phải Hero tính như trụ (30–40%). Quái chết vì lý do khác (tự nổ, hết đường) không rơi vàng kết liễu.
- **Boss ngoại lệ:** boss luôn cho đủ 100% vàng của boss dù ai kết liễu, không nhân hệ số last-hit; bonus vàng chung (`gold_pct_total`) vẫn áp.

### 3.2. Việc trong trận
- Xây, nâng cấp, sửa thành, đổi vũ khí làm được ngay trong combat.
- **Sửa thành (chốt 02/12):** gộp Emergency repair và sửa bằng Mithril thành một hành động (phím R hoặc nút Sửa thành trong panel Fortress). Chỉ chạy khi đủ ba điều kiện: **còn lượt sửa** (lượt emergency repair, không đang hồi), **có Mithril**, **Hero ở gần thành**. Vùng gần thành cũng là nơi đổi chế độ Tiền tuyến / Chỉ huy (vùng `ReturnZone` của game, bán kính 5 m); Hero ở chế độ Commander luôn tính là gần thành. Mỗi lần sửa tốn 1 lượt và Mithril, hồi một phần máu thành; không còn khóa PREP và không còn điều kiện chỉ ở chế độ Commander. Luật đầy đủ: `fortress-repair/design_fortress_repair.md`; giao diện: `hud-rework/design_main_hud_in_run.md`, mục Sửa thành: ba điều kiện.
- **Đổi vũ khí:** bấm F để chuyển sang vũ khí kế tiếp trong túi (bỏ qua cây 0 độ bền), giữ F để mở vòng chọn vũ khí (số ô bằng số vũ khí đang có), có hồi chiêu 30 s sau mỗi lần đổi; nhận vũ khí mới từ boss thì tự cầm ngay và không tính là đổi. Chi tiết ở `hud-rework/design_main_hud_in_run.md`, mục Ô đổi vũ khí.
- **Cách tương tác với slot và tháp theo chế độ** (chốt 02/12):
  - **Commander:** click thẳng vào tháp hoặc slot (camera top-down) để thao tác (luồng chọn slot đang có); dock bên phải mở panel của thứ vừa chọn: panel Xây cho slot trống hoặc slot đổ nát, panel Tháp cho tháp. Không dùng vòng chọn. Panel Tháp có đủ Nâng cấp, Bán, Thu hồi (nút Thu hồi chỉ hiện trong 30 s đầu sau khi đặt, khi trụ chưa được dùng) và Ưu tiên mục tiêu; panel Xây ở slot đổ nát đặt trụ cũ đầu danh sách (xây lại giữ cấp, giá bằng tổng giá các cấp) và có nút Dọn đổ nát miễn phí.
  - **Frontline:** phải chạy Hero tới slot, **giữ phím G** (action `slot_wheel`) để mở **vòng chọn (wheel)**; giữ đủ `slot_wheel_hold` = 0,25 s và cách slot không quá `slot_wheel_range` = 2,5 m: Xây, Nâng cấp, Bán, Thu hồi. Không thao tác từ xa bằng click.
    - Vòng luôn hiện đủ 4 ô. Ô dùng được ghi rõ số vàng (giá nâng cấp, vàng nhận lại khi Bán hoặc Thu hồi), dạng số màu vàng kèm icon vàng trong game, không dùng chữ "vàng". Ô không dùng được thì mờ đi, có icon ổ khóa, ẩn số vàng.
    - Ô Thu hồi đếm ngược 30 s bằng lớp phủ trong suốt, tối hơn màu ô (cùng tông màu vòng), quét từ mép ngoài vào trong ô, không hiện số giây; phủ kín hoặc trụ đã được dùng thì ô bị khóa: lớp phủ biến mất, giá vàng đổi thành icon ổ khóa và ô mờ đi giống mọi ô khóa khác.
    - Ô "Xây" bị khóa khi slot đã có trụ; ba ô Nâng cấp, Bán, Thu hồi bị khóa khi slot trống.
    - Slot đổ nát: ô Xây vẫn ghi "Xây" (không đổi thành "Xây lại"; trụ cũ đứng đầu danh sách trụ), ô Bán đổi thành "Dọn đổ nát" (miễn phí, bỏ đống đổ nát), ô Nâng cấp và Thu hồi bị khóa.
    - Tên trụ trong vòng Xây theo tên trong game (Tháp cung, Tháp pháo, Barricade, Trạm hồi); giữa vòng ghi tên bước đang chọn ("Slot" hoặc "Xây trụ" kèm số vàng đang có), bấm giữa vòng để quay lại vòng chính.
    - Ở góc nhìn thứ ba: có tâm ngắm giữa màn hình; mở vòng thì con trỏ hiện, đóng vòng thì con trỏ khóa lại. Ở top-down dùng con trỏ chuột bình thường.
    - 4 ô chia theo dấu + (đường chia dọc và ngang).
    - Bấm Xây thì vòng chuyển sang danh sách trụ xây được (Archer, Cannon, Barricade, Trạm hồi phục), cùng kiểu vòng 4 ô: mỗi ô có icon trụ (dùng icon có sẵn trong game, ổ khóa cũng dùng icon khóa trong game), tên và giá xây cấp 1, giữa vòng ghi "Xây trụ" và số vàng đang có; trụ không xây được (không đủ vàng hoặc không hợp loại slot) thì icon và tên mờ, có ổ khóa nhỏ, ẩn giá. Rê vào ô thì hiện vòng tầm bắn xem trước; click để xây; thoát vòng thì quay lại vòng chọn chính.
- **Bán:** hoàn 90% tổng vàng đã bỏ vào trụ.
  - **Nâng cấp meta shop "Hoàn vốn":** mục mới trong shop danh vọng, mỗi cấp tăng tỉ lệ hoàn khi bán thêm 1%: 90% → 91% → … → 95% (5 cấp). Trần 95% nên bán luôn mất ít nhất 5%. Không ảnh hưởng Thu hồi (vẫn 100%).
  - Trụ có sẵn đầu run bán được từ lúc wave 3 bắt đầu.
- **Thu hồi:** trong 30 s đầu sau khi đặt, nếu trụ chưa được dùng thì hoàn 100%.
  - "Chưa được dùng": Archer, Cannon là chưa bắn phát nào; Barricade, trạm hồi phục là chưa mất HP.
- **Xác nhận Bán và Thu hồi** (chốt 03/12): bấm Bán hoặc Thu hồi (nút trong panel Tháp hay ô trong vòng chọn) thì hiện hộp xác nhận, nhưng game không dừng trong lúc hộp mở. Không có hoàn tác sau khi bán.
- **Xây trên ô grid giữa combat** (chốt 03/12): từ chối khi có quân đứng trong ô hoặc trong khoảng 1,5 m quanh ô, hoặc khi công trình làm chặn đường. Kiểm lại lúc xác nhận xây, vì quân có thể đi vào ô trong lúc người chơi đang chọn trụ.

### 3.3. Thẻ reward
- Không pause, **chọn bằng click chuột** (phím 1-2-3 đã dùng cho skill), chọn lúc nào cũng được.
- **3 lá bài ở giữa đáy màn hình, trên HUD:** chỉ hiện khi có lượt chọn đang giữ; 3 lá nhô lên khoảng một nửa từ mép dưới (nửa còn lại nằm dưới mép màn hình), mỗi lá có icon và tên kỹ năng. Hết lượt chọn thì cả 3 lá trượt xuống ẩn đi.
- Rê chuột vào lá nào thì lá đó nâng lên hết cỡ để đọc tên và mô tả ngắn; click để chọn: thẻ chủ động bay vào đúng ô skill tương ứng, thẻ bị động bay vào avatar; hai lá còn lại rút xuống. Thẻ luôn vẽ trước thanh máu boss.
- Lên cấp nhiều lần thì giữ dồn lượt chọn, chọn lần lượt: chọn xong lượt này thì bộ 3 lá của lượt kế tiếp nhô lên ngay. Không hiện số lượt chờ trên HUD (chốt 02/12; trước đó là số nhỏ cạnh xấp bài).
- **Không có Bỏ qua** (chốt 03/12): bỏ nút bỏ qua lượt chọn (mất lượt). Lượt chờ giữ tới khi người chơi chọn, không giới hạn thời gian. Reroll giữ như hiện tại.
- Khi xuất hiện, 3 lá úp rồi lật lần lượt (dùng lại thiết kế lá bài trong `reward-pick` của plan Update 1).
- Mô tả chi tiết xem ở tab Kỹ năng trong bảng thông tin nhân vật (phím V hoặc bấm avatar); bố cục tab và panel vũ khí (độ bền, nút sửa) ở `hud-rework/design_main_hud_in_run.md`.
- **Con trỏ ở góc nhìn thứ ba:** giữ/bấm ALT để hiện con trỏ (bấm được vào 3 lá bài). Panel nào cần con trỏ thì mở ra là con trỏ hiện; khi mọi panel cần con trỏ đã đóng thì con trỏ tự khóa lại theo góc nhìn đó. ALT cũng khóa lại con trỏ được kể cả khi panel đang mở.

### 3.4. Hazard Trial
- Giữ lại. Đây là nơi duy nhất cho thưởng thêm vàng/XP (gọi wave sớm không thưởng).
- **Mỗi wave vào một lần** (chốt 02/12): cổng mở lại ở mỗi wave mới; vào rồi ra thì cổng khóa tới wave sau để không ra vào liên tục. Dùng lại cờ `hazard_used` đang có (đặt khi phòng kết thúc, đặt lại khi wave mới bắt đầu) và lý do từ chối `hud.hazard.used`. Khóa tính theo wave: bấm wave kế tiếp sớm cũng mở khóa cho wave mới (số wave hữu hạn, gọi sớm không có thưởng). Trong wave, vào lúc nào cũng được, không gắn với wave boss hay khoảng nghỉ nào.
- Cổng luôn có trên map (bỏ lời mời theo PREP; khóa theo luật mỗi wave một lần), vẫn giữ các điều kiện từ chối vào hiện có của `entry_refusal()` trừ điều kiện về pha. Cổng có billboard tương tác hiện khi Hero tới gần (phím E, cùng kiểu billboard của trạm hồi phục); không còn khung gợi ý hay toast "bấm E để vào" trên HUD. Billboard ghi thêm hệ số thưởng của wave và, khi đã dùng trong wave, dòng "Đã dùng ở wave này".
- **Nhóm quân:** giữ cách sinh hiện tại (lấy loại quân của wave và chia theo tỉ lệ, mỗi loại ít nhất một con), nhưng số lượng tăng lên **5 đến 10 quân** tùy độ khó của lượt vào (độ khó theo hệ số thưởng, bên dưới). Không còn spawn vô hạn.
- Trong Hazard, sát thương của Commander (cáo) không bị giới hạn; bù lại quái trong Hazard có lượng máu nhiều hơn quái ngoài map.
- **Hệ số thưởng ngẫu nhiên** (chốt 02/12, chờ cân bằng): mỗi wave rút một hệ số **x2 đến x5** nhân với vàng và XP nhận trong Hazard. Hệ số càng cao thì quân càng nhiều máu và sát thương, và nhóm quân càng đông (x2 là 5 quân, x5 là 10 quân, tăng đều ở giữa). Hệ số rút khi wave bắt đầu và hiện trên billboard của cổng trước khi vào, nên người chơi chọn vào hay không khi đã biết độ khó.
- **Hệ số cao phải lời hơn** (chốt 03/12): máu quân tăng chậm hơn thưởng. Khởi điểm máu nhân `1 + 0,5 × (x − 1)` (x5 là 3 lần máu, 5 lần thưởng); sát thương quân nhân `1 + 0,15 × (x − 1)` (`hazard_damage_mult_step` = 0,15, giá trị khởi điểm); độ nguy hiểm của hệ số cao còn đến từ số quân.
- **Wave boss có boss trong phòng** (chốt 03/12): nhóm gồm boss của wave và (N − 1) quân thường của wave, N từ 5 đến 10 theo hệ số. Boss trong phòng không rơi vũ khí, không rơi Mithril, không cộng uy tín và không cộng lượt sửa thành; vàng và XP nhân hệ số như mọi quân Hazard. Boss trong phòng không có intro và không tính vào số boss đã hạ. Trong phòng không có dải tên boss và không có `boss_timer`.
- **Rời Hazard bất kỳ lúc nào.** Rời thì quân còn lại trong phòng bị dọn hết ngay, giữ cách của bản cũ (không giữ quân để dùng lại vì tốn kém và dễ lỗi); diệt hết nhóm quân thì phòng tự kết thúc và Hero được đưa ra như hiện nay. Vì mỗi wave chỉ vào một lần nên dọn quân không mở đường cho việc ra vào lại để lợi dụng.
- **Thưởng theo từng quái:** diệt quái nào trong Hazard thì nhận vàng và XP ngay quái đó, nhân với hệ số của wave; Mithril rơi theo tỉ lệ của loại quái (mục 3.5) nhân với hệ số của wave. Rời Hazard không mất thưởng đã nhận.
- **Chết trong Hazard không thua run** (chốt 02/12), chỉ bị phạt máu bên ngoài; Hero được đưa ra khỏi phòng và quân trong phòng bị dọn. Mức phạt là **quy đổi**: máu Commander bên ngoài còn lại `max(1, máu lúc ra − floor(0,30 × tổng sát thương bản sao đã nhận trong lượt))`, tính trên máu hiện tại, cả khi chết lẫn khi rời (nên bấm rời lúc thấp máu cũng không né được); không làm Hero chết (máu bên ngoài tối thiểu 1).
- **Trận chính chạy tiếp** khi Hero ở trong Hazard: đồng hồ wave, quái, trụ vẫn chạy, trụ tự giữ thành. Vào Hazard lúc quái đông thì thành phải tự chống đỡ lâu hơn.
- Báo tình hình thành khi Hero ở Hazard: dùng luôn thanh HP Thành gắn cạnh avatar cáo của HUD mới (mục 7), giữ hiện cả trong Hazard; số wave vẫn hiện. Thành vỡ trong lúc Hero ở Hazard thì thua như bình thường.
- Map chính tiếp tục spawn, quái đi đường, trụ bắn khi Hero ở không gian Hazard; rời Hazard thì Hero trở về đúng chỗ đã vào.
- Khi Hero ở Hazard và thành bị đánh: toast cam "Thành đang bị tấn công", tối đa 1 lần mỗi 10 s.

### 3.5. Mithril và độ bền vũ khí
- **Mithril rơi khi diệt quái** (chốt 03/12): boss ngoài map luôn rơi 5 Mithril (`boss_mithril_drop`). Quân thường rơi 1 Mithril theo tỉ lệ đặt trong `GameConfig`: `mithril_drop_pct_basic` = 0,01 (Grunt, Archer), `mithril_drop_pct_other` = 0,02 (các loại còn lại); quân hộ tống của wave boss tính như quân thường. Rơi bất kể ai kết liễu (Hero, trụ, skill); quân tự nổ, bị cull hay bị dọn không rơi. Trong Hazard, tỉ lệ của quân thường nhân với hệ số thưởng của wave; boss trong phòng không rơi Mithril.
- Sửa thành tốn 1 Mithril mỗi lần; lượt sửa và hồi chiêu là giới hạn chính (`fortress-repair`).
- Không còn khoản 1 Mithril mỗi wave khi thắng Hazard, vì Hazard không còn thắng hay thua.
- Độ bền vũ khí làm bản tối giản, có trong bản rehearsal. **Độ bền tối đa 40** cho mỗi vũ khí (khởi điểm). **Trừ theo số quái tiêu diệt:**
  - Mỗi quái bị Hero kết liễu bằng vũ khí đang cầm thì trừ 1 độ bền; trụ giết thì không trừ.
  - Về 0 thì tự chuyển về kiếm thường; vũ khí 0 độ bền vẫn nằm trong túi nhưng không cầm lại được cho tới khi đã sửa. Kiếm thường không có độ bền.
  - Hiển thị: hiệu ứng progress chạy theo viền ngay trên nút đổi vũ khí (ô chứa icon vũ khí) của HUD; không hiện số độ bền.
  - Đổi vũ khí có hồi chiêu 30 s sau mỗi lần đổi (HUD hiển thị như skill); đang hồi thì từ chối. Vũ khí nhận từ boss không tính là đổi, không kích hoạt hồi chiêu.
  - Sửa bằng Mithril theo tỉ lệ, khởi điểm 1 Mithril hồi 10 độ bền (cân bằng sau). Mithril vẫn dùng để sửa thành, người chơi tự chọn tiêu vào đâu.
  - Cần sửa tài liệu yêu cầu mục WPN và MTH cho khớp.

### 3.6. Khác
- Camera đầu run mặc định góc trên xuống; sau đó game không tự đổi góc nữa (không tự bật góc nhìn thứ ba khi rời PREP hay sang wave); chỉ phím F5 (nay là T) đổi sang góc nhìn thứ ba.
- Đổi tên game thành **Unyielding Twilight** (khi thuyết trình giải nghĩa: Tàn dương bất diệt). Đụng `project.godot`, màn hình tiêu đề, `data/locale/strings.csv`; theo CONTRIBUTING không sửa `project.godot` trong nhánh tính năng, nên làm trên một nhánh riêng.
- Hero chết: giữ cách xử lý hiện có.
- **Map chính là arena** (`levels/arena/`, chốt 03/12). Tài liệu yêu cầu viết lại theo arena: slot, ô grid, ba lối spawn (`multi-spawn`), số đo. Arena dùng chung cảnh cổng và phòng Hazard (`hazard_portal.tscn`, `hazard_room.tscn`) đang nằm trong `levels/corridor/`.
- **Thời tiết có chỉ số gameplay** (chốt 03/12), mỗi kiểu một hiệu ứng nhẹ; bảng chỉ số ở `weather/design_weather.md`.
- **Hiệu ứng trạng thái** (chốt 03/12): không làm quân Debuffer trong Update 1. Làm Stun của Bulwark, vũng độc Centipede làm chậm Hero, và Sniper bắn trúng Tháp cung hoặc Tháp pháo thì trụ đó chậm bắn; Barricade và Trạm hồi phục chỉ mất HP (`status-effects/design_status_effects.md`). Trạm hồi phục không xóa hiệu ứng.
- Pha trận trong code: giữ enum hiện có. PREP vẫn dùng để đánh dấu khoảng PREP có điều kiện (mục 3.1a) nhưng không còn khóa việc gì; ngừng đi vào SUMMARY và REWARD_PICK trong luồng chính. Các chỗ kiểm `is_prep()` ở `build_service.gd` và `fortress.gd` đổi sang điều kiện "không pause, Hero không ở trong Hazard". BOSS_INTRO là một state của wave (COMBAT, BOSS_INTRO, BOSS_COMBAT) và đồng thời là một lý do pause trong suốt state đó (mục 3.1). Sau rehearsal cân nhắc refactor để bỏ hẳn các pha không còn dùng.
- `run_elapsed` (dùng cho hạng thắng và bảng xếp hạng) tính theo game time của cả run, trừ mọi lúc pause, kể cả lúc intro boss.
- Phím F gán cho đổi vũ khí; gỡ phần Retreat còn sót (action `retreat` trong `project.godot`, signal, `can_retreat()`), làm trên nhánh riêng như việc đổi tên game vì đụng `project.godot`.

## 4. Cách làm: hai tầng ưu tiên

Tầng 1 là những việc trực tiếp sửa lỗi đứt quãng và cân bằng; tầng 2 làm sau khi tầng 1 chạy ổn; việc tầng 2 chưa xong thì ẩn đi, đưa vào slide Hướng phát triển.

### Trước khi code (chốt 03/12)
- Sửa tài liệu yêu cầu đợt 1 trước (nhịp wave và PREP, xây và bán, Hazard, HUD), sao cho tài liệu yêu cầu mô tả đủ mọi luật mới; code luồng chính làm sau, dựa trên bản đã sửa.
- Mã yêu cầu đổi nghĩa: giữ quy ước "số mã cũ không dùng lại cho nghĩa mới". Mã cũ chuyển vào phụ lục mã đã bỏ, cơ chế mới nhận mã mới.

### Tầng 1: luồng liền mạch và cân bằng
1. Đồng hồ wave (`spawn_duration` + 30 s), nút gọi wave sớm, luật wave boss (không đồng hồ wave, PREP 30 s sau boss khi map sạch).
2. Bỏ màn tổng kết; PREP không còn bắt buộc. Nhãn wave trên quân, clear tuần tự, PREP có điều kiện và thưởng PREP, viền quân tồn đọng (mục 3.1a).
3. Intro boss dừng cả trận 2 s.
4. Gỡ khóa PREP cho xây, nâng cấp, sửa thành (sửa thành thêm ba điều kiện, mục 3.2 và `fortress-repair`); click tháp và slot ở chế độ Commander chạy được trong combat; xây giữa combat từ chối ô có quân hoặc chặn đường; hộp xác nhận Bán và Thu hồi không dừng game.
5. Vòng chọn tại slot ở chế độ Frontline (giữ phím): Xây, Nâng cấp, Bán 90%, Thu hồi 100%.
6. Thẻ reward: 3 lá bài ở giữa đáy màn hình, không pause, chọn bằng click chuột, không có Bỏ qua, tab mô tả trong bảng V.
7. Cổng Hazard Trial: mỗi wave vào một lần, nhóm 5 đến 10 quân, hệ số thưởng x2 đến x5, boss trong phòng ở wave boss (mục 3.4).
8. Cân bằng 70/30, nerf cung thủ đầu game, vàng theo last-hit (Hero kết liễu 100%, trụ 30–40%).
9. Đổi tên game.

### Tầng 2: tính năng thêm
1. Mithril rơi trong trận, độ bền vũ khí bản tối giản.
2. Mục meta shop "Hoàn vốn" (tỉ lệ hoàn khi bán 90% → 95%).
3. Thẻ nguyền rủa (`design_wave_modifier.md`), thời tiết (`weather`), hiệu ứng trạng thái (`status-effects`), nhiều điểm spawn (`multi-spawn`).

### Thứ tự cắt nếu thiếu thời gian
Cắt trước ở đầu danh sách. Mọi phần đều được giao làm xong; danh sách chỉ dùng khi buộc phải ẩn bớt.
1. Thẻ nguyền rủa: chỉ có từ wave 21 với tỉ lệ 10% mỗi wave, ít người gặp trong lượt chơi thử.
2. Hoàn vốn: thêm tối đa 5% khi bán.
3. Thời tiết: chủ yếu là hình và âm, chỉ số đổi nhẹ.
4. Hiệu ứng trạng thái: Stun, vũng độc, Sniper làm chậm bắn trụ.
5. Nhiều điểm spawn: đổi áp lực và cách đặt trụ trên cả map.
6. Độ bền vũ khí và Mithril rơi. Sửa thành cần Mithril, nên nếu buộc phải cắt thì cắt độ bền trước và giữ Mithril rơi.

## 5. Còn mở

Không còn mục nào.

## 6. Để người làm tự quyết

- Bố cục vòng chọn tại slot (phím G, giữ 0,25 s, tầm 2,5 m đã chốt; tâm vòng giữa màn hình).
- Hồi chiêu đổi vũ khí (khởi điểm 30 s) và ngưỡng hạng xếp loại ở màn thắng, màn hết endless.
- Kích thước lá bài, độ nhô, tốc độ trượt và lật.
- Giá danh vọng từng cấp của mục meta shop "Hoàn vốn".
- Tinh chỉnh bằng chơi thử các số khởi điểm đã chốt: tỉ lệ rơi Mithril, công thức máu quân Hazard, sát thương quân Hazard theo hệ số x2 đến x5 và số quân 5 đến 10 theo hệ số, độ bền tối đa của vũ khí, tỉ lệ sửa vũ khí bằng Mithril, phần cộng thêm 30 s của đồng hồ wave, hệ số sát thương quân Hazard 0,15.
- Màu viền quân tồn đọng và hình thức đánh dấu quân mang thẻ nguyền rủa (hào quang hay icon).
- Con số cân bằng cụ thể cho trụ, Hero, cung thủ.

## 7. Đối chiếu với plan Update 1 (PR #281, nhánh `week12/update1-plan`, chưa chốt)

Plan Update 1 viết khi còn PREP. Các mục dưới đây đã sửa theo luồng mới trong các tài liệu tương ứng của PR #281.

| Tài liệu Update 1 | Đang ghi | Đổi theo luồng mới |
| --- | --- | --- |
| `hud-rework/design_main_hud_in_run.md`: avatar cáo + 2 thanh HP | HP Commander (đỏ) và HP Thành (xanh) gắn cạnh avatar, luôn hiện | Giữ nguyên; đây là chỗ báo máu thành khi Hero ở Hazard (giữ hiện trong Hazard) |
| HUD: nút ▶ bắt đầu wave (PREP) / cửa → rời Hazard | Nút icon ở (1139, 75) | Tách thành hai nút riêng cỡ 84×84: nút ▶ thành nút **wave kế tiếp** (icon hai kiếm chéo, ở 1190, 92): ẩn khi chưa đủ 30 s của wave thường, ẩn suốt wave boss và lúc chờ map sạch sau boss, hiện khi PREP sau boss bắt đầu; nút rời Hazard (cửa mở) nằm bên trái nút tua, chỉ hiện trong Hazard |
| HUD: nút đổi vũ khí (phím F) | Chỉ bấm được trong PREP | Bấm được trong combat; bấm F đổi vòng, giữ F mở vòng chọn, hồi chiêu 30 s; hiện độ bền bằng hiệu ứng progress chạy theo viền ngay trên nút đó, không hiện số |
| HUD: nút sửa khẩn cấp (phím R) và nút sửa bằng Mithril ở panel Fortress | Emergency repair miễn phí, chỉ ở chế độ Commander, 3 lượt, hồi chiêu 60 s; sửa bằng Mithril chỉ ở PREP | Một hành động sửa thành, làm được trong combat khi đủ ba điều kiện: còn lượt, có Mithril, ở gần thành (vùng cũng dùng để đổi chế độ; chế độ Commander luôn tính là gần thành); nút tròn và nút trong panel Fortress dùng chung điều kiện (`fortress-repair/design_fortress_repair.md`; giao diện ở `hud-rework/design_main_hud_in_run.md`, mục Sửa thành: ba điều kiện) |
| HUD: icon đầu lâu cạnh số wave | Hiện trong PREP của wave boss | Luôn có icon: đầu lâu trắng không sừng ở wave thường, đầu lâu đỏ có sừng từ wave ngay trước wave boss và suốt wave boss; chữ "Wave" thay "Đợt" |
| HUD: xem trước wave, gợi ý Hazard | Chỉ trong PREP | Khung xem trước wave bỏ, thay bằng xấp bài wave cạnh số wave (`wave-card-deck`); gợi ý Hazard thành billboard (phím E) tại cổng khi Hero tới gần |
| HUD: panel bên phải | Mỗi loại một khung, có tab | Một dock chung, không có hàng tab, mỗi lúc một panel (Fortress, Xây, Tháp gồm cả trạm hồi phục, Nhân vật) |
| HUD: màn che "Tổng kết wave", "Chọn thưởng" | Màn che lớn | Bỏ tổng kết wave; chọn thưởng thành 3 lá bài nhô lên ở giữa đáy màn hình (mục 3.3), không che màn, click chuột |
| HUD: toast "Kết quả Hazard Trial" | Hiện khi rời phòng (Thắng / Đã rời / Thất bại) | Không còn thắng/thất bại trong Hazard: chỉ còn toast khi rời, tóm tắt tổng phần thưởng đã nhận trong lượt vào đó; chết trong Hazard không thua run mà bị trừ máu bên ngoài (mục 3.4). Thêm toast cam cảnh báo thành bị đánh khi đang ở Hazard (mục 3.4) |
| HUD: gợi ý góc nhìn | Hiện 5 giây đầu ở giữa đáy màn hình | Bỏ |
| HUD: thanh máu boss | Giữa đáy màn hình, khoảng y 863–916 | Dời lên sát ngay trên mép trên của các lá bài đang nhô; các lá luôn vẽ trước thanh máu (kể cả lá đang rê). Khi boss cuồng nộ, viền thanh máu đổi đỏ thẫm và phát sáng neon nhẹ |
| HUD: màn thắng, màn thua | Màn thắng như đã chốt 01/12; màn thua chưa có plan | Màn thắng thành panel trực quan tự đóng sau 5 s, có hạng C/B/A, không còn nút chơi tiếp, thêm chỗ cho outro placeholder; màn thua có mẹo chiến thuật; hết endless dùng cùng panel tông xanh có hạng và kỷ lục (`hud-rework/design_main_hud_in_run.md`) |
| `hud-rework/design_boss_intro.md`: dải chém chéo khoảng 3,4 s | Chạy trong state BOSS_INTRO trước wave boss (nay BOSS_INTRO giữ làm state và lý do pause khi boss ra giữa wave) | Đã làm lại thành dải tên boss đúng 2 s (chữ tên boss lớn, tia nền đen, blur vàng); chạy khi boss xuất hiện (sau quân hộ tống thứ ceil(N/2)); **dừng cả trận** (Hero, trụ, quân, boss, chặn input gameplay) suốt 2 s, không bỏ qua được |
| `reward-pick/design_reward_pick.md`: 3 lá úp lật lần lượt | Màn chọn sau wave | Giữ khung lá bài và hiệu ứng lật; đặt ở giữa đáy màn hình theo mục 3.3, không pause, không che màn; thẻ chủ động bay vào ô skill, thẻ bị động bay vào avatar; lượt chờ nối tiếp bằng bộ 3 lá kế tiếp, không hiện số lượt; bỏ nút Bỏ qua |
| `core-update-rehearsal/design_wave_modifier.md`: dấu hiệu quân mang thẻ nguyền rủa | Viền hoặc hào quang | Hào quang dưới chân hoặc icon trên đầu; viền dành cho quân tồn đọng (mục 3.1a) |
| `status-effects/design_status_effects.md`: Debuffer và ba bước | Chờ chốt có làm Debuffer | Không làm Debuffer; Sniper gây chậm bắn Tháp cung và Tháp pháo; không có Weaken trong Update 1 |
| `wave-card-deck/design_wave_card_deck.md`: lá bài rút ra đầu PREP | "Không chặn thao tác PREP" | Bộ bài lật thẻ khi wave mới bắt đầu spawn, không chặn thao tác combat; thẻ theo loại quái và gộp qua các wave, số trên thẻ gồm cả quân chờ spawn; thẻ nguyền rủa riêng từng wave, rút cùng lúc chốt wave kế (không báo trước) |
| `weapon-durability/design_weapon_durability.md`: đổi vũ khí tự do trong trận | Không nói hồi chiêu | Đổi vũ khí có hồi chiêu 30 s; vòng chọn vũ khí theo số vũ khí đang có |
| `multi-spawn/design_multi_spawn.md`: lối sinh quân và dấu hiệu báo lối | Lửa ma ở miệng mộ, bật lúc PREP cho lối của wave tới | Bỏ concept hang và miệng mộ; chủ art quyết concept lối khi dựng map (vòng triệu hồi, cổng...); dấu hiệu báo lối của wave tới bật khi đồng hồ wave sau đang chạy; boss vẫn chỉ ra lối chính |
| `weather/design_weather.md` | Đổi thời tiết theo cụm wave (roadmap cũ: ở PREP của wave 6, 11, 16…) | Đổi thời tiết khi wave thường ngay sau wave boss bắt đầu (wave 6, 11, 16…), chọn ngẫu nhiên không trùng kiểu vừa có, chuyển dần; Hazard không có thời tiết, map chính vẫn giữ thời tiết khi Hero ở Hazard; mỗi kiểu có một chỉ số gameplay nhẹ (bảng trong `weather`) |
