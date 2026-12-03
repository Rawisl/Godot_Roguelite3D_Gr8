# HUD chính trong run (bản chốt 30/11, cập nhật 02/12)

## Tóm tắt
Tài liệu thiết kế cho đợt làm lại toàn bộ HUD, chưa đưa vào Godot.

> **Chỉ là wireframe.** Mọi thiết kế trong tài liệu này chỉ chốt bố cục, vị trí, kích thước, nội dung và hành vi của từng khối. Màu, icon, logo, ảnh và hiệu ứng trong mockup đều là hình tạm để minh họa; phần hình ảnh của giao diện sẽ được cập nhật ở một tài liệu khác.

## Nội dung chính
- Góc trên trái: avatar Commander trong vòng tròn, viền ngoài là XP chạy từ mốc 12 giờ; ô level hình thoi nhỏ ở vị trí 6 giờ của vòng; hai thanh máu Commander (đỏ) và Thành (xanh lá) gắn ngang bên phải vòng.
- Góc dưới trái: ba ô skill hình thoi (ảnh cắt theo hình thoi, viền vàng là skill thường, viền đỏ là skill hợp nhất) và ô đổi vũ khí (phím F, hồi chiêu 30 s, giữ F mở vòng chọn vũ khí; viền ô là thanh độ bền).
- Gold · Mithril chỉ còn icon và số; tua, sửa khẩn cấp, wave kế tiếp, rời Hazard là các nút icon riêng.
- Số wave luôn có icon đầu lâu (trắng không sừng ở wave thường, đỏ có sừng ở wave boss); chữ hiển thị là "Wave", không dùng "Đợt". Bên cạnh là xấp bài wave, thay khung xem trước wave.
- Panel bên phải là một dock chung cho Fortress, Xây, Tháp (gồm cả trạm hồi phục) và Nhân vật, không có hàng nút tab.
- Bảng nhân vật (phím V) có hai tab Thông tin / Kỹ năng; tab Kỹ năng cho xem mô tả và chỉ số của mọi kỹ năng đang giữ. Panel vũ khí hiện độ bền bằng số dưới icon và có nút sửa (icon búa và đe, tốn Mithril, bấm thì hiện số đỏ nổi "-1 Mithril").
- Sửa thành (nút tròn sửa khẩn cấp hoặc nút trong panel Fortress) làm được trong trận khi đủ ba điều kiện: còn lượt sửa, có Mithril, Hero ở gần thành (vùng cũng là nơi đổi Tiền tuyến / Chỉ huy; chế độ Chỉ huy luôn tính là gần thành).
- Thu gọn thông báo: gộp thành một cột toast cam/vàng (tối đa 3); lên cấp, wave boss, thấp máu báo bằng hiệu ứng trên HUD.
- Bỏ panel trạng thái hồi máu ở trạm; trạm hồi phục và cổng Hazard Trial có billboard tương tác tại chỗ.
- Theo luồng trận liền mạch (PREP không còn bắt buộc, bỏ tổng kết wave): chọn thưởng là 3 thẻ bài ở giữa đáy màn hình, không che màn, không có nút Bỏ qua; thanh máu boss nằm ngay trên các thẻ; thẻ vũ khí boss rơi bay vào nút đổi vũ khí.
- Gợi ý tutorial viết dạng mục tiêu: tiêu đề in đậm, các bước mô tả bên dưới.
- Màn thắng, màn thua và màn hết endless là panel trực quan bo tròn, có hạng xếp loại. Màn giới thiệu boss tách sang tài liệu riêng `design_boss_intro.md`.
- Vị trí và kích thước mọi khối trên màn 1920×1080.
- Mỗi mục có ghi file game hiện tại sẽ bị ảnh hưởng và các lưu ý khi đưa vào code.

Mockup: `mockup_preview/hud_before_after_mockup.html` (ảnh game hiện tại đặt cạnh bản sau plan, có hiệu ứng chạy được; mở bằng trình duyệt từ bản checkout của repo để icon thật của game `art/icons/` hiện đúng). Wireframe bố cục gốc `mockup_preview/main_hud_in_run_mockup.html` giữ lại; chỗ nào lệch thì theo bản 02/12.

## Bố cục
- Avatar Commander cùng hai thanh HP ở góc trên trái; các ô skill và ô đổi vũ khí (hình thoi ghép) ở góc dưới trái.
- Vòng tròn chứa logo (avatar Commander, mockup tạm vẽ hình cáo), viền vàng, nền đen phủ khe giữa avatar và vòng XP để che đầu các thanh HP.
- Vòng XP bao ngoài avatar, bắt đầu từ mốc 12 giờ và đầy theo chiều kim đồng hồ. Lên cấp thì vòng sáng neon (màu `--lvup-neon`) khoảng 1 giây, dòng "LV UP" kèm mũi tên lên hiện trên avatar rồi bay lên mờ dần; sau đó vòng về 0 ngay lập tức, không quét ngược, và XP dư (nếu có) tăng tiếp từ 0. Lên cấp chỉ báo bằng hiệu ứng này, bỏ toast tier 3 "lên cấp" ở góc dưới phải (hiện phát từ `ui/hud/parts/xp_bar.gd`; chốt 30/11).
- Ô level: hình thoi nhỏ (46 px), viền vàng, nền tối, chỉ chứa số level; nằm đúng vị trí 6 giờ của vòng XP và che ngang viền XP. Không hiện số lượt chọn thẻ đang chờ ở đây (chốt 02/12).
- Hai thanh HP gắn ngang bên phải vòng, đầu trái chỉ lấp dưới vòng khoảng 10 px và giữ góc vuông (không bo), hai thanh sát nhau không khe:
  - Trên: HP Commander, đỏ `#b3261e`, dài 420, cao 47 (đơn vị viewBox).
  - Dưới: HP Thành, xanh lá `#3d7a45`, dài 308, cao 31.
- Đầy từ trái sang phải; 0% là trống sát mép vòng.
- File game: `ui/hud/parts/xp_bar.gd`, `xp_fill.gd`, `commander_frame.tscn`, `commander_status.tscn`, `fortress_bar.tscn`.

## Icon trong thanh
- Đầu phải mỗi thanh: dấu + (HP Commander), tháp ba răng cưa không cửa (HP Thành).
- Icon nhỏ, trắng khi nằm trên rãnh trống; phần thanh máu đã quét qua thì icon chìm theo màu tối hơn của thanh (`#6e1210`, `#1f4a26`) kèm viền sáng mảnh.

## Hành vi
- Số máu (`84/120`) ẩn mặc định, chỉ hiện khi rê chuột lên đúng thanh đó.
- Thay đổi máu: thanh nhảy ngay tới giá trị mới; phần chênh lệch phủ lớp trắng trong suốt (`--trail`), đứng 0,35 s rồi trượt theo khoảng 60%/s. Bị đánh liên tiếp thì lớp trắng chờ đòn cuối.
- Dưới 25%: chỉ viền của thanh đó sáng đỏ phập phồng. Không rung, không đổi viền vòng avatar.
- Hai thanh vẫn hiện khi Commander ở trong Hazard Trial, vì trận chính vẫn chạy và thành vẫn có thể bị đánh.

## Skill chủ động
- Ba ô hình thoi xếp nửa trên hình thoi ở góc dưới trái: phím 1 bên trái, phím 2 ở đỉnh, phím 3 bên phải. Hai ô cạnh nhau dùng chung một cạnh, không khe.
- Ảnh skill cắt theo hình thoi (bỏ viền tròn của icon gốc) và viền hình thoi mang màu loại skill: vàng cho skill thường, đỏ cho skill hợp nhất (ví dụ Bão Kiếm). Icon dùng đúng icon trong `art/icons/skills/`.
- Khi dùng: icon tối đi, lớp tối hình quạt bắt đầu từ đỉnh theo chiều kim đồng hồ và rút dần; số giây ở giữa (số nguyên trên 3 s, một chữ số thập phân dưới 3 s). Hồi xong thì viền lóe sáng một cái.
- Nhãn phím: số nhỏ trong ô tròn tí hon gần mép dưới của ô, luôn hiện.
- Khi chọn thẻ chủ động, thẻ bay đúng vào ô skill tương ứng rồi ô lóe sáng (xem mục Thẻ thưởng).
- File game: `ui/hud/parts/skill_bar.gd`, `skill_cell.gd`, `skill_cell.tscn`, `skill_dock.gd`, `cooldown_sweep.gd`.

## Ô đổi vũ khí (chốt 02/12)
- Ô thứ tư ở dưới cùng khép kín hình thoi, phím **F**, bấm được ngay trong trận. Ảnh và tên vũ khí lấy từ game: Kiếm thường, Xích Tiêu Kiếm, Hàn Sương Kiếm, Lôi Kiếm, Nộ Kiếm, Truy Phong Kiếm (`data/weapons/`, `art/icons/weapons/`).
- **Bấm F** (thả trước khoảng 0,25 s): icon hiện tại trượt sang trái, vũ khí kế tiếp trượt vào từ phải, đi theo thứ tự trong túi và bỏ qua vũ khí 0 độ bền.
- **Giữ F** (khoảng 0,25 s trở lên): hiện vòng chọn vũ khí cùng cấu trúc với vòng chọn tại slot (xem `core-update-rehearsal`, mục 3.2). Số ô bằng số vũ khí đang có (2 đến 6), vòng cắt đều theo số ô; thả F khi đang rê vào ô nào thì chọn vũ khí đó. Ô 0 độ bền mờ đi, có icon ổ khóa của game. Mỗi ô có thanh progress mảnh theo mép ngoài thể hiện độ bền, không hiện số. Giữa vòng ghi "Vũ khí" và tên cây đang cầm.
- **Hồi chiêu 30 s** sau mỗi lần đổi, hiển thị giống ô skill (lớp tối hình quạt và số giây). Đang hồi mà bấm F hoặc chọn trong vòng thì bị từ chối: nút rung nhẹ. Mockup còn hiện toast cam "Đổi vũ khí đang hồi"; người làm quyết định giữ hay bỏ toast này theo hướng bớt toast. Nhận vũ khí mới từ boss không tính là đổi, không kích hoạt hồi chiêu.
- Độ bền của vũ khí đang cầm hiện bằng hiệu ứng progress chạy theo viền ô, không hiện số; hết độ bền thì tự về kiếm thường (xem `docs/update1/weapon-durability/design_weapon_durability.md`).
- Góc nhìn thứ ba: mở vòng thì con trỏ hiện, đóng vòng thì con trỏ khóa lại (cùng luật với vòng chọn slot).
- Trên màn hình game giả, khối bốn ô là một panel chung kéo dời và đổi cỡ được, có hiện số đo theo màn 1920×1080.
- File game: `ui/hud/parts/weapon_slot.gd`, `weapon_slot.tscn`, `ui/panels/weapon_panel.gd`; `RunState.equip_weapon` bỏ điều kiện PREP (xem plan độ bền vũ khí). Gỡ phần Retreat còn sót khi gán phím F (xem mục "Đã chốt các câu còn mở").

## Số wave, xấp bài wave và các nút cạnh
- Khối số wave hiện "Wave N / 30" (chữ "Wave" thay "Đợt" ở mọi chỗ hiển thị trong game; các khóa trong `data/locale/strings.csv` chứa chữ "đợt" như `run_end.result.defeat`, `run_end.result.survived`, `run_end.badge.victory`, `lbd.col.waves`, `menu.record`, `dialog.*` đổi theo).
- **Báo wave sắp ra** (chốt 03/12): 5 s cuối trước khi wave sau spawn, cả khối số wave nháy nhẹ mỗi giây một lần (quầng sáng vàng và sáng lên một chút rồi tắt), 5 nhịp, không hiện số giây. Wave mới bắt đầu spawn thì số wave tăng và cả nhãn "Wave N / 30" phóng to rồi thu nhỏ về cỡ cũ một lần (khoảng 0,6 s, to nhất khoảng 1,45 lần); hiệu ứng phóng to này có ở mọi lần sang wave mới, kể cả khi gọi wave sớm. Nhịp nháy áp cho đồng hồ wave thường, đếm ngược trước wave 1 và đếm ngược 30 s sau boss; gọi wave sớm thì không có nhịp báo. Màu quầng sáng đặt trong theme và ghi vào `art/palette.md`. Mockup: tab "Giao tranh", nút "5 s trước wave mới".
- Cạnh chữ luôn có icon đầu lâu: đầu lâu trắng không sừng ở wave thường; đầu lâu đỏ có hai sừng từ wave ngay trước wave boss tới hết wave boss.
- Xấp bài wave nằm bên trái khối số wave, mỗi thẻ là một loại quái kèm số lượng; số trên xấp là số thẻ đang giữ; số trên mỗi thẻ loại quân là số quân loại đó còn lại, gồm đang sống và chờ spawn. Rê chuột vào để xem các thẻ (chi tiết ở `docs/update1/wave-card-deck/design_wave_card_deck.md`). Khung xem trước wave cũ bỏ vì bộ bài thay thế (chốt 02/12).
- Nút **wave kế tiếp** (hai kiếm chéo) cỡ 84×84, đứng riêng bên phải khối số wave; luật hiện nút giữ như ở `core-update-rehearsal` mục 3.1.
- Nút **tua** thu còn 84×84 ở góc trên phải; nút **rời Hazard** (cánh cửa mở kèm mũi tên) cũng 84×84, đặt ngay bên trái nút tua và chỉ hiện khi Commander đang ở trong Hazard. Hai nút wave kế tiếp và rời Hazard là hai nút riêng, không dùng chung vị trí hay hành vi (bấm rời Hazard không được gọi wave sau).
- Chế độ Frontline/Commander: chỉ hiện icon chế độ và tên ("Tiền tuyến" / "Chỉ huy"), căn trái, không còn dòng "Tab đổi sang…".
- File game: `ui/hud/parts/wave_counter.*`, `speed_buttons.*`, `start_wave_button.*` (thành nút wave kế tiếp), `hazard_hud.*`, `mode_indicator.*`, `wave_preview.*` (thay bằng bộ bài).

## Vị trí trên màn 1920×1080
Bố cục xuất từ mockup ngày 02/12 (x, y là góc trên trái, tính theo pixel màn 1920×1080):

| Khối | x, y | Cỡ |
|---|---|---|
| Avatar và vòng XP | 4, 4 | 206×206 (avatar 186 ở 14, 14) |
| Ô level (thoi) | 84, 187 | 46×46 |
| HP Commander | 192, 84 | 420×47 |
| HP Thành | 192, 131 | 308×31 |
| Chế độ Frontline/Commander (icon + tên) | 215, 24 | 230×49 |
| Gold · Mithril (icon + số, hàng ngang) | 214, 174 | 249×50 |
| Sửa khẩn cấp (nút tròn, mờ khi chưa đủ điều kiện sửa thành) | 478, 162 | 80×80 |
| Xấp bài wave | 652, 86 | 110×114 (vị trí chốt theo mockup, 02/12) |
| Số wave (kèm icon đầu lâu) | 776, 80 | 388×114 |
| Nút wave kế tiếp (hai kiếm chéo) | 1190, 92 | 84×84 |
| Nút rời Hazard (cửa mở, chỉ trong Hazard) | 1701, 27 | 84×84 |
| Tua (nút tròn) | 1799, 27 | 84×84 |
| Dock panel | 1541, 224 | 379×553 |
| Banner: Boss cuồng nộ (3 giây) | 742, 266 | 611×87 |
| Gợi ý tutorial | 3, 336 | 553×300 |
| Skill và đổi vũ khí | 34, 717 | rộng 342 (mỗi ô 171: ô 1 ở 34, 802; ô 2 ở 120, 717; ô 3 ở 205, 802; F ở 120, 887) |
| Toast gộp (cam: cần chú ý, vàng: tin thường; tối đa 3) | 1545, 793 | 375×257 |
| Thanh máu boss | 397, 800 | 1127×53; hàng icon miễn nhiễm dưới thanh ở 397, 858 |
| Thẻ thưởng (3 thẻ khi có lượt chọn) | thẻ i (0 đến 2) ở x = 560 + 260·i, y = 870 | 300×420, nhô khoảng nửa thẻ, nghiêng −3°, 0°, +3° |
| Vòng chọn (slot và vũ khí) | tâm 960, 520 | đường kính 640 (người làm chọn chỗ neo khi code) |

Hai khối không còn là khung trên HUD: gợi ý Hazard Trial (thành billboard tại cổng) và xem trước wave (thành bộ bài wave).

> **Lưu ý khi đưa vào Godot:** tọa độ và kích thước trong các bảng là số đo từ wireframe, chỉ để tham khảo. Khi dựng trong game mà thấy lệch so với wireframe (khối đè nhau, sai vị trí tương đối, không khớp ghi chú ở mục khác) thì chỉnh lại cho khớp bố cục trong mockup. Mọi chỗ chỉnh phải có người chạy game, xem tận mắt và duyệt; không chốt chỉ dựa vào số liệu.

Màn che lớn:

| Khối | x, y | Cỡ |
|---|---|---|
| Màn thắng | 614, 170 | 720×740 |
| Màn thua / hết endless | 480, 70 | 960×940 |
| Panel vũ khí | 564, 261 | 816×486 (không đổi so với game hiện tại) |

Thẻ giới thiệu boss cũ (440×145 ở 740, 320) không còn: thiết kế mới là dải chéo ở `design_boss_intro.md`; trận dừng 2 s trong lúc dải chạy (chốt 03/12).

## Gợi ý tutorial (chốt 02/12)
- Viết dạng mục tiêu: dòng tiêu đề là mục tiêu, in đậm; bên dưới là các bước hướng dẫn. Cả hai cỡ chữ đủ dễ đọc (mockup: tiêu đề 32, bước 25 trên màn 1920×1080).
- Mỗi bước đứng sau một icon gồm hai hình vuông lồng vào nhau: một hình để thẳng, một hình xoay 45°. Không dùng gạch đầu dòng bằng ký tự chữ.
- Khối 553×300 ở (3, 336), nền tối, viền trái vàng.
- File game: `ui/hud/parts/tutorial_hint.*`, `systems/tutorial/`.

## Dock panel bên phải (chốt 02/12)
- Bốn panel dùng chung một dock (1541, 224, 379×553): **Fortress**, **Xây**, **Tháp** và **Nhân vật**. Chỉ hiện một panel tại một thời điểm, theo thứ người chơi đang chọn (chọn thành, ô trống, trụ, hoặc avatar / phím V). Không có hàng nút tab; mỗi panel có dấu ✕ ở góc để đóng.
- **Gom panel sửa / xây tower (chốt 02/12):** việc gom này chính là dock chung ở trên: không chia tab, người chơi tương tác với thứ gì thì chỉ mở đúng panel của thứ đó, giữ như thiết kế HUD hiện tại. Các nút thao tác nhanh nằm ngay trong panel (nút Nâng cấp ở panel Tháp, nút Sửa thành ở panel Fortress), không thêm panel hay nút riêng. Ở chế độ Commander, click thẳng vào tháp hoặc slot để mở panel của nó; ở chế độ Frontline phải chạy tới slot rồi giữ phím G (0,25 s, cách slot không quá 2,5 m) mở vòng chọn (xem `core-update-rehearsal` mục 3.2).
- Trạm hồi phục cũng là một loại tháp nên dùng chung panel Tháp, không có tab hay panel riêng. Khung xem trước wave bỏ (bộ bài wave thay thế).
- **Panel Tháp**, từ trên xuống:
  1. Thanh máu hiện tại của tháp.
  2. Tên tháp kèm bậc bằng số La Mã ngay cạnh tên (ví dụ "Tháp cung II"); không viết chữ "bậc".
  3. Cấp: chỉ hiện số.
  4. Một hàng ngang riêng gồm ba chỉ số: ATK (icon kiếm, đỏ), Máu tối đa (icon dấu cộng, xanh lá), Tầm (icon cung và mũi tên, vàng). Mỗi chỉ số là icon cộng số.
  5. Nút Nâng cấp kèm giá vàng. Rê chuột vào nút thì mọi số sẽ đổi sau khi nâng (Cấp, ATK, Máu tối đa, Tầm) hiện số mới màu xanh chanh thay cho số cũ; số không đổi giữ nguyên. Bấm thì nâng.
  6. Nút **Bán** kèm số vàng nhận lại (90% tổng vàng đã bỏ vào trụ, tới 95% với mục meta shop Hoàn vốn). Bấm Bán hoặc Thu hồi thì hiện hộp xác nhận, game không dừng trong lúc hộp mở (chốt 03/12); vòng chọn ở Frontline dùng cùng hộp xác nhận.
  7. Nút **Thu hồi** kèm số vàng nhận lại (100%), chỉ hiện trong 30 s đầu sau khi đặt và khi trụ chưa được dùng; vạch mảnh dưới nút chạy hết 30 s thì nút biến mất. Hai nút Bán và Thu hồi nằm cạnh nhau ngay dưới nút Nâng cấp. Chế độ Frontline dùng vòng chọn tại slot thay cho các nút này.
  8. Ưu tiên mục tiêu nằm sát đáy panel: một nút chỉ có chữ mã tiếng Anh (`FIRST`, `NEAREST`). Bấm nhanh thì đổi vòng sang lựa chọn kế; nhấn giữ chuột (khoảng 0,25 s) thì hiện danh sách thả xuống phía trên nút, chọn bằng cách thả chuột lên mục muốn chọn.
- **Trạm hồi phục** dùng cùng bố cục nhưng ô ATK thay bằng hồi máu mỗi giây, icon ba dấu cộng (một to hai nhỏ), màu xanh nhạt; không có ưu tiên mục tiêu.
- **Panel Nhân vật**: tên kèm icon mũ sắt hiệp sĩ (ảnh tạm) và hai tab con Thông tin / Kỹ năng (xem mục "Bảng nhân vật: tab Thông tin và tab Kỹ năng").
- **Panel Xây**: danh sách trụ xây được kèm icon trụ của game và giá vàng. Ở slot đổ nát, trụ cũ đứng đầu danh sách (xây lại giữ cấp, giá bằng tổng giá các cấp) và có thêm nút **Dọn đổ nát** miễn phí.
- **Panel Fortress**: thanh máu thành, Mithril, số lượt sửa, ba dòng điều kiện và nút Sửa thành (xem mục Sửa thành: ba điều kiện).
- File game: `ui/panels/panel_host.gd` (quản lý một panel hiện tại, đã có), `fortress_panel.*`, `build_panel.*`, `tower_panel.*`, `heal_station_panel.*`, `character_panel.*`, `priority_panel.*` (ưu tiên thành nút chữ). Số liệu ATK, máu, tầm lấy từ `TowerData` / `TowerLevelData`; số "mới" khi rê nâng cấp tính từ cấp kế tiếp.

## Sửa thành: ba điều kiện (chốt 02/12)
Luật đầy đủ (ba điều kiện, giá, hồi chiêu, vùng gần thành, file game, test) nằm ở `docs/update1/fortress-repair/design_fortress_repair.md`; mục này chỉ mô tả phần giao diện.

Hiện tại trong game: nút tròn sửa khẩn cấp (phím R, `ui/hud/parts/emergency_repair.gd`) mờ theo chế độ và chỉ dùng được ở Commander; nút Sửa bằng Mithril trong panel Fortress (`ui/panels/fortress_panel.gd`) chỉ dùng được ở PREP.

Sau plan (mockup: tab "Giao tranh" và "Panel bên phải", thử bằng hai nút "Vị trí" và "Mithril" trên thanh nút):
- Sửa thành là một hành động, bấm bằng nút tròn sửa khẩn cấp (phím R) hoặc nút Sửa thành trong panel Fortress; chỉ chạy khi đủ ba điều kiện: **còn lượt sửa**, **có Mithril**, **Hero ở gần thành** (vùng cũng là nơi đổi chế độ Tiền tuyến / Chỉ huy; Hero ở chế độ Chỉ huy luôn tính là gần thành).
- **Nút tròn sửa khẩn cấp:** đủ điều kiện thì sáng rõ, thiếu điều kiện nào thì mờ. Rê chuột hiện bảng nhỏ gồm tên "Sửa thành (R)", **chỉ các dòng của điều kiện còn thiếu** (dấu ✗ đỏ kèm chữ; điều kiện đã đạt thì không viết dòng nào) và dòng giá. Ba dòng chữ: "Không đủ lượt sửa", "Không đủ mithril (<số Mithril đang có>)" và "Hãy di chuyển đến gần thành trì để sửa chữa". Lượt đang hồi chiêu cũng dùng dòng "Không đủ lượt sửa" (số giây hồi đã nằm trên nút). Đủ cả ba điều kiện thì bảng chỉ còn tên và dòng giá.
- Bấm lúc đang thiếu thì nút rung và bảng nhỏ hiện thêm 2,2 s. Bấm thành công thì thành hồi máu, một chấm lượt chuyển từ đặc sang rỗng, hồi chiêu chạy trên nút, và số đỏ nổi "-1 Mithril" bay lên khỏi nút rồi mờ (cùng kiểu với nút sửa vũ khí).
- **Panel Fortress** (dock bên phải): thanh máu thành, Mithril, số lượt sửa (hoặc "đang hồi"), các dòng điều kiện còn thiếu (cùng ba dòng chữ và cùng quy tắc "thiếu điều kiện nào mới viết điều kiện đó" như bảng của nút tròn), rồi nút **Sửa thành** (icon Mithril, giá, +20%). Thiếu điều kiện thì nút xám; thành đầy máu thì nút xám kèm dòng cam "Thành đang đầy máu". Nút này và nút tròn dùng chung một hàm sửa nên luôn cùng trạng thái.
- Chữ mới (ba dòng điều kiện thiếu, "Thành đang đầy máu", tooltip) qua `tr()` với khóa mới trong `data/locale/strings.csv`; khóa `hud.emg.commander_only` và `panel.fortress.prep_only` không còn dùng.
- File giao diện: `ui/hud/parts/emergency_repair.gd` và `.tscn` (bỏ khóa theo chế độ, thêm điều kiện Mithril và vị trí, bảng dòng thiếu), `ui/panels/fortress_panel.gd` và `.tscn` (bỏ khóa PREP, thêm dòng điều kiện, nút gọi chung hàm sửa). Phần luật và file xử lý nằm ở tài liệu `fortress-repair`.

## Panel vũ khí (chốt 02/12)
Hiện tại trong game (`ui/panels/weapon_panel.gd`, `weapon_row.gd`): panel 816×486 mở từ ô Vũ khí của bảng nhân vật, lưới hai cột, mỗi vũ khí một thẻ (icon, tên, tag "Đang dùng", tầm đánh, mô tả hiệu ứng; vũ khí chưa có hiện "Chưa có / Rơi từ boss"); chỉ trang bị được ở PREP, ngoài PREP chỉ đọc; chưa có độ bền.

Sau plan (mockup: tab "Panel vũ khí", có thể bấm thử):
- Giữ nguyên kích thước 816×486 ở (564, 261), viền vàng bo góc, nền phía sau tối và mờ. Mở bằng ô vũ khí ở tab Thông tin của bảng nhân vật. Game tạm dừng khi panel mở như hiện tại (do người chơi tự mở); người làm có thể bỏ pause nếu thấy cần.
- Tiêu đề: "Vũ khí", "Đã có N/6", bên phải là Mithril đang có (icon và số) và nút ✕.
- Lưới 2 cột × 3 hàng, mỗi thẻ vũ khí 380×112, từ trái sang phải:
  - Cột trái: icon vũ khí (72 px, khung vuông của game) và **độ bền hiện bằng số ngay dưới icon** ("hiện tại/tối đa"): trắng, cam khi còn 30% trở xuống, đỏ khi 0; Kiếm thường hiện "∞". Không có thanh progress.
  - Giữa: tên kèm tag, rồi mô tả hiệu ứng tối đa ba dòng (đầy đủ ở tooltip). Không còn dòng "Tầm đánh".
  - Phải: nút **Sửa**, chỉ có icon búa và đe (52×46, xanh lá), không kèm số hay icon Mithril; giá 1 Mithril nằm ở tooltip. Kiếm thường và vũ khí chưa có không có nút.
- **Trạng thái thẻ:** Đang dùng (viền và tag vàng); Hư hỏng (thẻ mờ, ổ khóa ở góc icon, tag đỏ "Hư hỏng", số độ bền đỏ, nút Sửa nhấp nháy xanh); Chưa có (xám, "Rơi từ boss", không độ bền); còn lại là thẻ thường.
- **Sửa:** mỗi lần bấm Sửa tốn 1 Mithril và cộng `weapon_repair_per_mithril` (khởi điểm 10) độ bền, kẹp ở mức tối đa; số độ bền dưới icon và số Mithril trên tiêu đề cập nhật ngay. Bấm xong, trên nút hiện **số đỏ nổi "-1 Mithril"** (căn giữa nút), bay lên khoảng 46 px trong 0,9 s rồi mờ dần. Sửa được cả cây đang cầm. Nút Sửa xám kèm tooltip khi: độ bền đã đầy ("Độ bền đã đầy"), hết Mithril ("Không đủ Mithril"), đang ở Hazard Trial ("Không sửa được trong Hazard Trial").
- **Trang bị:** bấm vào thẻ vũ khí (không phải cây đang dùng) để trang bị, như hiện tại nhưng không còn giới hạn PREP. Vũ khí hư hỏng: thẻ rung và chân panel báo "Vũ khí đã hư hỏng: sửa bằng Mithril trước khi trang bị." Đang hồi chiêu đổi vũ khí: thẻ rung và chân panel báo số giây còn lại. Trang bị thành công thì bắt đầu hồi chiêu 30 s, cùng đồng hồ với nút F.
- **Chân panel:** bên trái mặc định ghi "Đừng để vũ khí bị hỏng cản bước trận chiến"; khi có thông báo từ chối thì thay bằng thông báo đó (màu cam) khoảng 2,6 s; bên phải là số giây hồi chiêu đổi vũ khí còn lại khi đang hồi.
- Panel này là chỗ xem trạng thái và sửa; đổi vũ khí nhanh dùng phím F (xem mục Ô đổi vũ khí).
- Độ bền tối đa của từng cây trong mockup (30 đến 40) chỉ là số minh họa; số thật theo bảng cân bằng.
- File game: `ui/panels/weapon_panel.gd`, `weapon_panel.tscn`, `weapon_row.gd`, `weapon_row.tscn` (bỏ dòng tầm đánh, thêm số độ bền dưới icon, nút sửa, tag hư hỏng, và bỏ điều kiện `_is_prep()` khi trang bị); `RunState` giữ độ bền và xử lý sửa (xem `docs/update1/weapon-durability/design_weapon_durability.md`). Icon búa và đe là ảnh tạm trong mockup, cần một icon thật. Chữ mới (Hư hỏng, các thông báo từ chối, tooltip nút sửa, dòng chân panel) qua `tr()` với khóa mới trong `data/locale/strings.csv`; khóa `panel.weapon.range` không còn dùng ở panel này.

## Bảng nhân vật: tab Thông tin và tab Kỹ năng (chốt 02/12)
Hiện tại trong game: `ui/panels/character_panel.gd` (tên kèm icon chế độ, sinh lực, cấp và kinh nghiệm, các ô skill, ô vũ khí mở panel vũ khí). Mở bằng phím V (`character_status`) hoặc bấm avatar. Nội dung chi tiết của kỹ năng đang giữ chưa có chỗ xem.

Sau plan (mockup: tab "Bảng nhân vật: tab Kỹ năng"):
- Vẫn là panel Nhân vật của dock (1541, 224, 379×553), nay có hai tab con nằm ngay dưới tiêu đề: **Thông tin** và **Kỹ năng**. Hai tab này chỉ chia nội dung của riêng panel Nhân vật, không phải hàng tab chuyển panel đã bỏ ở dock.
- **Tab Thông tin**, từ trên xuống:
  1. **Cấp** kèm thanh XP (vàng) và số kinh nghiệm.
  2. **Sinh lực**: thanh đỏ, số ở trên.
  3. Một hàng ba chỉ số, mỗi chỉ số là icon và số (tên chỉ số ở tooltip): **Tấn công** (icon kiếm đỏ, `sword_damage`), **Tầm đánh** (icon cung tên vàng, `sword_range`, tính bằng m), **Tốc đánh** (icon tia chớp xanh, số đòn mỗi giây, tức 1 / `attack_interval`). Giá trị là số hiệu lực sau các cộng thêm từ kỹ năng và vũ khí đang cầm (ví dụ Truy Phong Kiếm đổi tầm và tốc đánh). Mockup dùng số gốc: 20, 2,2 và 2,2/s.
  4. Khối **Kỹ năng**: lưới 3×2 ô 64 px, hàng trên là ba ô kỹ năng chủ động, hàng dưới là ba ô kỹ năng bị động (ô trống nét đứt, tooltip là tên kỹ năng). Bên phải khối là **ô vũ khí** cùng chiều cao: chỉ gồm icon, tên và độ bền hiện tại (thanh progress kèm số; Kiếm thường ghi "Không hao"). Ô vũ khí là một nút: rê chuột thì viền sáng vàng, bấm để mở panel vũ khí; không còn nút "Mở" riêng.
- **Tab Kỹ năng:** danh sách cuộn chia hai nhóm, tiêu đề nhóm màu vàng, chỉ có tên và không kèm số đếm: **Chủ động** và **Bị động**. Nhóm Bị động gồm cả thẻ chỉ số cộng dồn, xếp ngay dưới các ô bị động, không có nhóm Chỉ số riêng; thẻ chỉ số không ghi "×n", số lần cộng dồn (tối đa 3) thể hiện bằng ba chấm cấp như các kỹ năng khác. Ô chưa có thẻ hiện "Ô trống" nét đứt.
- Mỗi dòng: icon (icon trong `art/icons/skills/`), tên, cấp theo ba chấm (sáng bằng số cấp hiện tại), một dòng mô tả bị cắt bớt khi dài. Kỹ năng hợp nhất viền đỏ.
- Bấm một dòng để mở chi tiết (mở một dòng tại một thời điểm, bấm lại để đóng): mô tả đầy đủ (`skill.*.desc`), rồi các chỉ số của cấp hiện tại; chỉ số đổi ở cấp kế tiếp hiện thêm "→ giá trị" màu xanh chanh, cùng cách với việc rê nút Nâng cấp ở panel Tháp. Kỹ năng hợp nhất ghi thêm dòng đỏ "Hợp nhất từ A + B" (ví dụ Bão Kiếm từ Lốc xoáy + Kiếm khí).
- Chỉ số hiện theo loại, nhãn tiếng Việt qua khóa mới: chủ động có Hồi chiêu, Sát thương, Sát thương mỗi giây, Thời gian, Bán kính, Tầm, Bề rộng, Nhịp đánh; bị động có Sát thương kiếm, Sát thương kỹ năng, Giáp, Hút máu, Hồi tại trạm; thẻ chỉ số có Máu tối đa, Sát thương kỹ năng. Giá trị đọc từ `SkillData.values` theo cấp (`get_value`); chỉ hiện các khóa có ý nghĩa với người chơi, bỏ khóa kỹ thuật như `start_angle`, `ramp`.
- Mockup dùng số thật từ `data/skills/`: Bom lửa cấp 2, Bão Kiếm cấp 1 (hợp nhất), Sắc bén cấp 2, Hút máu cấp 1, Thể lực cộng dồn 2 lần, Tinh thông cộng dồn 1 lần.
- Nhận kỹ năng mới thì dòng mới nối vào nhóm tương ứng, tab đang mở cập nhật ngay, không pause. Thẻ thưởng vẫn có mô tả ngắn trên thẻ; tab Kỹ năng là chỗ xem lại.
- File game: `ui/panels/character_panel.gd`, `character_panel.tscn` (đổi bố cục tab Thông tin, thêm hai tab con và danh sách kỹ năng; ô vũ khí thành nút, bỏ nút mở riêng); dữ liệu kỹ năng đang giữ từ `RunState` / `SkillRunner` và tín hiệu `skill_slots_changed(active, passive, levels)` đã có trên EventBus; số tấn công, tầm đánh, tốc đánh từ `CharacterStats` (`common/character_stats.gd`); `ui/screens/reward_merge_hint.gd` hiện gợi ý ghép khi chọn thẻ, còn tab Kỹ năng chỉ ghi nguồn của kỹ năng đã hợp nhất (có gợi ý cho kỹ năng chưa ghép hay không do người làm quyết).

## Billboard tại trạm hồi phục và cổng Hazard Trial (chốt 02/12)
- Cả hai dùng cùng một kiểu billboard nổi trên đầu công trình, chỉ hiện khi Commander đến gần: ô phím **E** (hình phím, chữ E; hiện khi chỉ huy đến gần, không đòi Hero ở Frontline; thiếu điều kiện vào phòng hoặc giữ hồi máu thì ô E mờ) kèm tên và một dòng phụ, chữ có bóng viền để đọc trên nền map. Không có tấm nền phủ phía sau nút E.
- **Cổng Hazard Trial:** billboard "Hazard Trial" kèm dòng "Vào phòng thử thách"; bấm E để vào (phím `hazard_enter`). Billboard có thêm dòng **hệ số thưởng** của wave này (ví dụ "Thưởng x3", rút ngẫu nhiên từ x2 đến x5); khi đã dùng trong wave thì dòng đó đổi thành "Đã dùng ở wave này" (khóa `hud.hazard.used`) và ô phím E mờ đi, cho tới wave sau (xem plan lõi, mục 3.4). Không còn khung gợi ý trên HUD và không còn toast "bấm E để vào". Khi bấm, ô phím lún xuống rồi billboard mờ đi; trong phòng thì hiện nút rời Hazard (84×84) trên HUD.
- **Trạm hồi phục:** billboard "Giữ để hồi máu" kèm máu còn lại của trạm; giữ E thì thanh giữ chạy đầy ngay dưới chữ (ô phím lún xuống khi giữ). Khi trạm hết máu, billboard đổi sang "Trạm hồi đã cạn" kèm dòng "Không còn khả năng phục hồi". Thay hẳn panel trạng thái hồi máu và hai toast trạm cạn cũ.
- Billboard do task khác làm (xem mục "Đã chốt các câu còn mở"); mockup vẽ theo mô tả.
- File game: `ui/hud/parts/hazard_gate.*`, `heal_status.*` (xóa), `systems/hazard/hazard_trial.gd`, `entities/tower/heal_station.*`.

## Thanh máu boss và thẻ thưởng (chốt 02/12)
- Thanh máu boss nằm ngay trên mép trên của các thẻ thưởng. Thẻ luôn vẽ **trước** thanh máu boss (kể cả khi thẻ đang hạ xuống), không bị thanh máu che.
- Khi boss vào trạng thái cuồng nộ: viền thanh máu boss đổi sang đỏ thẫm và phát sáng neon đỏ nhẹ quanh viền; thanh vẫn đầy theo máu. Toast "Boss đã vào trạng thái cuồng nộ" giữ như cũ.
- **Thẻ thưởng**: 3 thẻ úp rồi lật lần lượt; rê chuột lên thì thẻ nâng lên hết cỡ; click để chọn.
  - Thẻ chủ động bay thẳng vào ô skill tương ứng (thẻ ghi rõ "Chủ động · ô N"), ô đó lóe sáng.
  - Thẻ bị động bay thẳng vào avatar, vòng avatar lóe sáng.
  - Hai thẻ còn lại rút xuống. Nếu còn lượt chọn chờ (lên cấp nhiều lần) thì bộ 3 thẻ kế tiếp nhô lên ngay sau đó; không có chỉ báo số lượt trên HUD.
- **Thẻ vũ khí rơi từ boss:** khi boss chết và rơi vũ khí chưa có, một thẻ vũ khí hiện giữa màn hình, lật ra, giữ khoảng 1,6 s rồi tan thành đốm sáng neon bay vào nút đổi vũ khí và ô lóe sáng, kèm toast vàng "Nhận vũ khí {name}.". Vũ khí mới được **tự cầm ngay** (chốt 02/12): icon trên nút trượt sang vũ khí mới, không tính là đổi vũ khí nên không kích hoạt hồi chiêu. Hiện game chỉ cho vũ khí vào túi, nên cần đổi sang tự cầm (xem `weapon-durability`, quy tắc 8). Không pause game; bấm vào thẻ để bỏ qua phần lật và chờ, chỉ còn đốm sáng bay vào. Cách làm cùng kiểu với thẻ bài của bộ bài wave.
- File game: `ui/hud/parts/boss_bar.*`, `ui/screens/reward_pick.gd`, `reward_card.gd`, `reward_slot.gd`, `ui/hud/parts/weapon_slot.gd`.

## Khung HUD có sẵn trong game (vẽ nét đứt trong mockup)
- Lấy từ `ui/hud/hud.tscn` và các phần con (nhánh `week12/hot-fix-v08`, 30/11); kích thước phụ thuộc nội dung là ước lượng. SafeArea lề trái/phải 58, trên/dưới 32.
- Luôn hiện: số wave, xấp bài wave, khối Gold/Mithril, nút tua, Emergency repair, chỉ báo chế độ.
- Hiện theo lúc: gợi ý tutorial, dock panel bên phải, cảnh báo tier 1-3, thanh máu boss, 3 thẻ bài thưởng, nút wave kế tiếp, nút rời phòng Hazard, billboard tại trạm hồi và cổng Hazard.
- Màn che lớn: màn thắng, màn thua, panel vũ khí. Bỏ tổng kết wave; chọn thưởng không còn là màn che.
- Không vẽ: viền xanh chế độ Commander (cả màn hình), thanh máu địch và mũi tên ngoài màn hình (theo vị trí lúc chạy), nút Hazard Gate (vị trí do code đặt, chưa kiểm).
- Chỗ đụng nhau thấy được: Emergency repair cũ (58, 990) nằm đè dưới khối skill, nay dời lên cạnh Mithril; giữa đáy màn hình có 3 thẻ bài thưởng và thanh máu boss ngay trên; gợi ý góc nhìn đã bỏ.
- Xóa panel trạng thái hồi máu có trạm (`ui/hud/parts/heal_status.tscn`, chốt 30/11). Panel này hiện đang hiện phím E, việc giữ E đang làm (thanh giữ khi hồi), số trạm còn HP, và phát hai thông báo "Trạm hồi cạn" (tier 2) và "Trạm hồi phục sắp cạn" (tier 3). Sau khi xóa, hai thông báo và thanh giữ E chuyển sang billboard tương tác của trạm (chốt 01/12).
- Emergency repair (chốt 30/11): thành nút tròn, đặt ngay cạnh Mithril trong hàng Gold · Mithril; chỉ còn nút (bỏ chữ, bỏ khung). Nút mờ khi chưa đủ ba điều kiện sửa thành (còn lượt, có Mithril, ở gần thành; xem mục Sửa thành: ba điều kiện, chốt 02/12), không còn mờ theo chế độ Frontline. Số lượt còn lại và thời gian hồi: xem mục "Đã chốt các câu còn mở (01/12)". Từ 02/12 hàng Gold · Mithril và nút sửa khẩn cấp dời sang trái cho cách avatar một khoảng nhỏ (xem bảng vị trí).
- Tách khối Gold/Mithril/nút tua (chốt 30/11): nút tua thành nút tròn riêng; Gold và Mithril chỉ còn icon + số hiện có, xếp một hàng ngang (bỏ nền panel, bỏ chữ phụ).
- Nút wave kế tiếp / rời Hazard thành nút icon, bỏ chữ: wave kế tiếp là icon hai cây kiếm bắt chéo nhau, mũi kiếm hướng lên; bấm thì gọi wave sau ngay, không có thưởng; wave thường chỉ hiện sau khi wave đã chạy 30 s, wave boss ẩn suốt wave và lúc chờ map sạch sau boss, hiện khi PREP sau boss bắt đầu; rời phòng Hazard Trial là icon cánh cửa mở kèm mũi tên sang phải. Chữ "Bắt đầu wave boss" không còn; wave boss báo bằng icon đầu lâu đỏ cạnh số wave. Lý do không bấm được (đang tạm dừng, hộp thoại mở, tutorial) vẫn cần chỗ hiện, đề xuất tooltip khi rê chuột.

## Thu gọn thông báo (chốt 30/11)
Mục tiêu: bớt toast, để HUD tự báo khi được.

| Thông báo | Hiện tại | Quyết định |
|---|---|---|
| Lên cấp (tier 3) | Toast "lên cấp" góc dưới phải (`ui/hud/parts/xp_bar.gd:88`) | Bỏ toast; vòng XP sáng neon và dòng "LV UP ↑" trên avatar |
| Wave tới có boss (tier 2) | Toast "Boss ở đợt quái thứ {wave}" + "Kiểm tra miễn nhiễm trước khi bắt đầu" (`ui/hud/parts/alert_sources.gd:51`) | Bỏ toast; từ wave ngay trước wave boss tới hết wave boss, icon cạnh số wave là đầu lâu đỏ hai sừng (`ui/hud/parts/wave_counter`) |
| Lộ lõi boss (tier 2) | Toast "Lộ lõi" (`art/vfx/boss_fx_manager.gd:154`) | Bỏ |
| Nhận vũ khí mới (tier 2) | "Nhận vũ khí {name}. Đổi ở giai đoạn chuẩn bị" (`ui/hud/parts/weapon_slot.gd:101`) | Chuyển sang tier 3; chữ chỉ còn "Nhận vũ khí {name}."; thẻ vũ khí bay vào nút đổi vũ khí đi kèm (mục Thanh máu boss và thẻ thưởng) |
| Trạm hồi cạn (tier 2) | "Trạm hồi phục này đã hỏng, không còn khả năng phục hồi" (`ui/hud/parts/heal_status.gd:170`) | Bỏ toast; billboard của trạm tự hiện trạng thái cạn (chốt 01/12) |
| Hết giờ chuẩn bị (tier 2) | "Hết giờ chuẩn bị" (`ui/screens/confirm_dialog.gd:136`) | Bỏ thông báo (hộp xác nhận vẫn tự đóng) |
| Tự hạ tốc độ (tier 2) | "Đã hạ về x2 để giữ ổn định" (`autoload/time_manager.gd:68`) | Bỏ thông báo (vẫn tự hạ tốc độ) |
| Boss sắp cuồng nộ (tier 2), Boss cuồng nộ (tier 1) | Như hiện tại | Giữ nguyên |

Chữ hiển thị sửa trong `data/locale/strings.csv` (`alert.weapon_gained`). File của người khác cần tag chủ file khi làm (xem CONTRIBUTING mục 2).

## Thông báo sau khi thu gọn (chốt 30/11)
Gộp tier 2 và tier 3 thành một loại toast: một cột, một kiểu hộp (nền tối, viền 3px, bo góc 8, dấu màu bên trái, dòng chính + dòng phụ), một cỡ chữ. Tier chỉ còn quyết định thứ tự chờ và màu viền: cam = cần chú ý, vàng = tin thường. Tối đa 3 toast cùng lúc. Vị trí cột: góc dưới phải (1545, 793). Cột xếp dọc từ đáy lên, các toast cách nhau 12 px và không bao giờ đè lên nhau; toast mới trượt vào từ phải, toast cũ nhất bị đẩy ra khi vượt 3.

Còn giữ:
| Loại | Thông báo | Chữ | Khi nào |
|---|---|---|---|
| Banner giữa màn hình | Boss cuồng nộ | "Boss đã vào trạng thái cuồng nộ" / "Nhanh hơn và đánh mạnh hơn cho tới khi bị hạ" | Boss hết đồng hồ |
| Toast cam | Boss sắp cuồng nộ | "Boss sắp cuồng nộ" / "Còn {seconds} giây" | Đồng hồ boss chạm mốc cảnh báo |
| Toast vàng | Nhận vũ khí | "Nhận vũ khí {name}." | Boss rơi vũ khí chưa có |
| Toast vàng | Thêm lượt sửa khẩn cấp | "Sửa khẩn cấp +1 ({value}/{max})" | Hạ boss được thêm lượt |
| Toast vàng | Rời Hazard Trial | Dòng chính "Đã rời tháp". Dưới đó tổng thưởng đã nhận trong lượt vào, mỗi loại một dòng phụ: "+{mithril} Mithril", "+{gold} vàng", "+{xp} XP". Hazard không còn thắng/thua; chết trong Hazard không thua run, chỉ bị trừ máu bên ngoài (plan lõi, mục 3.4) | Rời phòng Hazard |
| Toast cam | Thành bị tấn công | "Thành đang bị tấn công" | Commander đang ở Hazard Trial và thành mất máu; tối đa 1 lần mỗi 10 s |
| Toast cam (đề xuất) | Đổi vũ khí đang hồi | "Đổi vũ khí đang hồi" / "Chờ hết 30 giây hồi chiêu" | Bấm đổi vũ khí khi đang hồi chiêu; người làm có thể bỏ nếu chỉ rung nút là đủ |

Đã bỏ hoặc thay bằng hiệu ứng trên HUD: lên cấp (vòng XP neon + "LV UP ↑"), wave tới có boss (icon đầu lâu đỏ hai sừng cạnh số wave), trạm hồi cạn và trạm hồi sắp cạn (billboard của trạm), lộ lõi, hết giờ chuẩn bị, tự hạ tốc độ, gợi ý "bấm E để vào" của cổng Hazard (billboard). Chỉ huy / Thành thấp máu vốn không hiện banner, báo bằng viền đỏ của thanh máu.

Lưu ý: toast hiện chỉ có một dòng phụ (`ui/hud/parts/alert_layer.tscn`, nhãn `Sub`), nên toast Hazard cần thêm chỗ cho tối đa 3 dòng phụ; khóa `alert.hazard.won` và `alert.hazard.died` không còn dùng, chỉ giữ `alert.hazard.left`; chữ hiện nằm ở khóa `alert.hazard.won|left|died` trong `data/locale/strings.csv` (gửi từ `ui/hud/parts/hazard_hud.gd:53`).

Lưu ý: hai thông báo trạm hồi đang được phát từ `ui/hud/parts/heal_status.gd`, file sẽ bị xóa cùng panel trạng thái hồi máu; hai thông báo này bỏ khỏi toast, billboard của trạm hiện thay (chốt 01/12).

## Đã chốt các câu còn mở (01/12)
- Sửa khẩn cấp (nút tròn): số lượt còn lại là các chấm nhỏ xếp theo cung dưới viền nút, chấm đặc là còn, chấm rỗng là đã dùng. Khi hồi chiêu thì hiện giống ô skill: lớp tối hình quạt rút dần từ đỉnh theo chiều kim đồng hồ, số giây ở giữa, hồi xong viền lóe sáng. Bấm R để sửa. Điều kiện để nút mở: xem mục Sửa thành: ba điều kiện (chốt 02/12).
- Nút đổi vũ khí: bấm được ngay trong trận, phím **F** (thay nhãn tạm "Q" trong mockup). Vũ khí 0 độ bền không chọn được cho tới khi sửa.
  - Lưu ý: tài liệu yêu cầu v2.0 đã xóa Retreat và phím F từ v1.8, nhưng code trên `main` vẫn còn sót: action `retreat` gán phím F trong `project.godot`, signal `retreat_availability_changed` / `retreat_performed` trong `autoload/event_bus.gd`, `can_retreat()` trong `entities/commander/commander.gd`, `retreat_fade_time` trong `common/character_stats.gd`. Khi gán F cho đổi vũ khí cần gỡ phần Retreat còn sót (gồm `project.godot` và module commander).
- Thanh giữ E khi hồi máu ở trạm: không đặt trên HUD. Một task khác (người khác làm) sẽ thêm billboard tương tác hiện khi chỉ huy đến gần trạm, thanh giữ E nằm ở đó.
- Hai thông báo "Trạm hồi cạn" và "Trạm hồi phục sắp cạn": bỏ toast, để billboard của trạm tự hiện trạng thái cạn.
- Thông tin miễn nhiễm của boss (sau khi bỏ toast kiểm tra miễn nhiễm, và dòng miễn nhiễm ở thẻ giới thiệu theo `design_boss_intro.md`): hiện ngay dưới thanh máu boss, dạng icon loại sát thương bị miễn nhiễm.
- Logo avatar: dùng icon brand của game, chờ bản vẽ; mockup giữ hình tạm tới khi có.

## Còn mở
- Chưa đưa vào Godot.
- Cách báo PREP có điều kiện trên HUD (plan core mục 3.1a): lúc PREP bắt đầu và thưởng PREP (Hero hồi 10%, trụ hồi 35%, uy tín hoàn thành wave). HUD vẫn không có đồng hồ đếm ngược tới wave kế.
- Icon thời tiết chưa có vị trí trong bố cục. Từ 03/12 mỗi kiểu thời tiết có chỉ số gameplay (`weather/design_weather.md`), nên người chơi cần thấy kiểu đang có và chỉ số của nó.
- Ảnh trong `mockup_preview/hud_assets/` (icon huy chương, kiếm đâm đầu lâu, mũi tên lên, cờ đầu hàng, Wall defend, mũ hiệp sĩ, ảnh quái, texture thẻ bài) là ảnh tạm do AI sinh, chỉ dùng cho mockup, không dùng cho game.
- Ngưỡng hạng xếp loại ở màn thắng và màn hết endless, nội dung bộ mẹo chiến thuật: do người làm cân bằng và viết chữ chốt.

## Màn thắng (chốt 01/12, cập nhật 02/12)
Hiện tại trong game (`ui/screens/victory_screen.tscn`, script `victory_screen.gd`): tiêu đề, phụ đề có số wave, 8 dòng thống kê (wave đã vượt, thời gian, quân đã diệt, vàng, uy tín đang tích, boss đã hạ, cấp Chỉ huy, vũ khí đã có) và nút "Chơi tiếp (endless)".

Sau khi thu gọn, panel là một khối trực quan: chữ nhật bo góc lớn (bán kính khoảng 34 px), nền xanh lá tối, viền xanh lá, các ô số liệu cũng bo góc, icon nằm trong vòng tròn.

| # | Phần | Nội dung |
|---|---|---|
| 1 | Tiêu đề | Chiến thắng! (giữ) |
| 2 | Phụ đề | Chúc mừng bạn đã thành công đẩy lùi được làn sóng quái vật. Bóng tối ngủ yên sẽ được đánh thức, những thử thách lớn hơn đang chờ đợi phía trước, chúc bạn may mắn o(^_^)o (mockup rút gọn để vừa khung; chữ thật giữ như cột này) |
| 3 | Thời gian | icon đồng hồ, dạng mm:ss, nhãn "Thời gian" |
| 4 | Danh vọng | icon huy chương, uy tín đang tích trong run (chưa quy đổi), nhãn "Danh vọng" |
| 5 | Hạ gục | icon kiếm đâm chéo xuống đầu lâu, số quân đã diệt, nhãn "Hạ gục" |
| 6 | Cấp chỉ huy | icon mũi tên lên (dày, có viền: thân chữ nhật ghép đầu tam giác), nhãn "Cấp chỉ huy" |
| 7 | Xếp hạng | một chữ C, B hoặc A bao quanh bởi vòng tròn vết mực đỏ, nhãn "Xếp hạng theo thời gian hoàn thành"; tính theo thời gian hoàn thành (ngưỡng do người cân bằng chọn; mockup minh họa C 33:50, B 28:15, A 23:40) |
| 8 | Nút bỏ qua | nút tròn 84 px icon |>> ở góc phải dưới của panel, có vòng đếm 5 s chạy quanh nút |

- Không còn nút "Chơi tiếp (endless)" và không pause game. Panel tự đóng sau 5 s hoặc khi bấm nút |>>; khi đóng thì mờ dần rồi biến mất, trận tiếp tục sang chế độ vô tận như bấm "Chơi tiếp" trước đây.
- Bố cục 2×2 cho bốn ô số liệu, xếp hạng ở giữa phía dưới.
- Bỏ: wave đã vượt qua, vàng kiếm được, boss đã hạ, vũ khí đã có.

Lưu ý khi đưa vào game:
- Phụ đề mới không còn số wave, nên khóa `victory.subtitle` bỏ tham số `{wave}`.
- Dòng thời gian đang dùng chung khóa `run_end.row.time` với màn thua; đổi nhãn cho màn thắng thì cần khóa riêng để màn thua giữ chữ cũ. Nhãn "Danh vọng", "Hạ gục", "Cấp chỉ huy" và nhãn xếp hạng cũng thành khóa mới.
- Bỏ pause của màn thắng (`TimeManager.REASON_VICTORY` trong `systems/wave/wave_manager.gd`). Khi panel đóng (hết 5 s hoặc bấm nút bỏ qua) phát `victory_continue_requested` như nút chơi tiếp cũ để sang endless.
- `tests/test_run_flow_screens.gd` đang kiểm các dòng bị bỏ (ví dụ dòng vũ khí) và nút chơi tiếp, cần sửa theo.
- Thắng khi boss wave 30 chết: toàn bộ quân địch trên map chết theo rồi mới hiện màn thắng. Chừa chỗ cho một đoạn kết (outro) trước khi sang endless; bản đầu để trống.

## Màn thua và màn hết endless (chốt 02/12)
Hiện tại trong game: `ui/screens/run_end.tscn`, `run_end_row.tscn`, dữ liệu tóm tắt từ `GameState.run_snapshot()` (đã có `end_type`, `run_result`, `wave_index`, `run_elapsed`, `run_kills`, `commander_level`, `prestige_gain`, `victory_reached`, `new_record`). Plan victory trước đây chưa nói tới màn thua; phần này đề xuất giao diện mới cho cả hai.

Dùng chung một panel (480, 70, 960×940): chữ nhật bo góc lớn, ô số liệu bo góc, icon trong vòng tròn, ba nút bo tròn "Chơi lại", "Cửa hàng", "Menu chính" ở đáy panel với lề dưới cố định (không bị đẩy lên khi bỏ dòng lý do).

**Thua run (tông đỏ):**
- Tiêu đề "Thất bại ở wave N".
- Dòng lý do ghi thẳng bằng chữ, không có tiền tố "Lý do thua:": "Thành trì đã thất thủ" hoặc "Chỉ huy tử trận".
- Năm ô số liệu: Số wave sống sót (icon cờ đầu hàng), Thời gian (đồng hồ), Hạ gục (kiếm đâm đầu lâu), Cấp độ (mũi tên lên), Danh vọng nhận được (huy chương).
- Dưới ô danh vọng là ô **Mẹo chiến thuật** (icon bóng đèn): một đoạn mẹo ngắn chọn ngẫu nhiên từ một bộ soạn sẵn. Bộ mẹo mẫu trong mockup (nội dung chốt sau):
  - Hạ boss để nhận vũ khí mới; vũ khí hết độ bền sẽ tự về kiếm thường, nhớ sửa bằng Mithril.
  - Trụ kết liễu chỉ cho 30-40% vàng; tự tay hạ quái để nhận đủ vàng và XP.
  - Vào Hazard Trial lúc quái đông thì thành phải tự chống đỡ lâu hơn; chọn lúc vắng quái để vào.
  - Đặt Barricade gần tháp cung để quái bị giữ lại trong tầm bắn.
  - Bán trụ hoàn 90% vàng; thu hồi trong 30 giây đầu hoàn 100% nếu trụ chưa được dùng.
  - Wave boss không chồng wave: hạ boss xong, dọn sạch map thì có 30 giây chuẩn bị trước wave sau.
  - Xem miễn nhiễm của boss dưới thanh máu trước khi chọn trụ chủ lực.
  - Skill viền đỏ là skill hợp nhất; chọn đúng hai kỹ năng nguồn để mở công thức.

**Hết ở chế độ endless (tông xanh lá):** không tính là thua. Dùng khi run đã thắng wave 30 (`victory_reached`) rồi mới kết thúc.
- Tiêu đề hướng "đã sống sót": "Bạn đã sống sót tới wave N". Không có dòng lý do thua và không có ô mẹo.
- Hàng đầu: **hạng xếp loại** A+, S, S+, SS hoặc SSS trong vòng tròn vết mực đỏ, tính theo số wave sống sót (ngưỡng do người cân bằng chọn; mockup minh họa 35, 45, 58, 72, 95 wave), nhãn "Xếp hạng theo số wave sống sót".
- Bên phải hạng là ô **kỷ lục** với icon cúp ngôi sao (icon milestone). Nếu lập kỷ lục mới: ô viền vàng, chữ "Kỷ lục mới!" kèm "Wave N (kỷ lục cũ: wave M)". Nếu không: "Kỷ lục hiện tại" kèm "Wave X". Giá trị kỷ lục cũ lấy từ save hoặc bảng xếp hạng; cờ `new_record` trong tóm tắt đã có.
- Cùng năm ô số liệu như màn thua.

Lưu ý khi đưa vào game:
- Chữ "Wave" thay "đợt" ở các khóa `run_end.result.defeat`, `run_end.result.survived`, `run_end.badge.victory` (xem mục Số wave).
- Hai biến thể dùng chung `run_end.tscn`; chọn biến thể theo `victory_reached` và `run_result`; phần mẹo và phần hạng / kỷ lục chỉ hiện ở biến thể tương ứng.
- Chữ mới qua `tr()` với khóa trong `strings.csv`; bộ mẹo là một mảng khóa chọn bằng RNG của giao diện (không dùng RNG gameplay).
- Test `tests/test_run_flow_screens.gd` và test màn RunEnd hiện có cần sửa theo bố cục mới.
