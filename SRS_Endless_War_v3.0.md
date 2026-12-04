# SOFTWARE REQUIREMENTS SPECIFICATION

## Tàn Dương Bất Diệt (Unyielding Twilight)

| **Hạng mục** | **Nội dung** |
| --- | --- |
| Mã tài liệu | SRS-EW-3.0 (giữ tiền tố EW của tên cũ Chiến Tuyến Vô Tận / Endless War để không gãy tham chiếu) |
| Phiên bản | 3.0. Dựa trên v2.0, áp plan Update 1 (bản diễn tập). Tám thay đổi lớn: (1) **Luồng trận liền mạch:** bỏ PREP bắt buộc, nút Bắt đầu wave, màn tổng kết wave và màn chọn thưởng dừng game. Trước wave 1 có đếm ngược 30 s; wave thường chạy theo đồng hồ wave, hết giờ thì wave sau ra dù quân cũ còn; nút wave kế tiếp gọi wave sớm; wave boss không chồng wave, boss chết thì chờ map sạch rồi vào PREP 30 s bảo đảm. PREP còn có khi dọn sạch map trước wave sau và có thưởng (WAVE). Intro boss 2 s đóng băng tất cả. (2) **Việc trong trận:** xây, nâng cấp, bán (hoàn 90%), Thu hồi (hoàn 100% trong 30 s đầu), dọn đổ nát, sửa thành, đổi vũ khí đều làm ngay trong trận; Commander click thẳng tháp và slot, Frontline giữ phím mở vòng chọn tại slot. Sửa thành gộp Emergency repair và sửa bằng Mithril thành một hành động ba điều kiện. (3) **Thẻ thưởng** là ba lá bài ở đáy màn hình, không dừng game, chọn bằng chuột, bỏ Bỏ qua (RWP). (4) **Hazard Trial** mỗi wave vào một lần, lúc nào trong wave cũng được, hệ số thưởng x2 đến x5, nhóm 5 đến 10 quân, không còn thắng thua, chết trong phòng không thua run (HZT). (5) **Kinh tế:** vàng theo đòn kết liễu (Hero 100%, trụ 35%), bỏ hệ số tốc độ dọn wave, Mithril rơi khi diệt quái, độ bền vũ khí sửa bằng Mithril, mục meta shop Hoàn vốn. (6) Thêm **thẻ nguyền rủa** (MOD), **thời tiết** 4 kiểu có chỉ số (WTH, mục 3.16), **hiệu ứng trạng thái** Slow, Stun, chậm bắn trụ, **3 lối spawn**. (7) **Map chính là arena**, camera mặc định góc trên xuống; làm lại HUD (dock panel, bộ bài wave thay xem trước wave, toast gộp, billboard tương tác, màn thắng, thua, hết endless mới). (8) Đổi tên game thành **Tàn Dương Bất Diệt (Unyielding Twilight)**. Mã đổi nghĩa ở v3.0 bị xóa khỏi bảng và ghi ở Phụ lục E, cơ chế mới nhận mã mới. Bản này tự đứng được, không cần đọc kèm v2.0 |
| Ngày phát hành | 03/12/2026 |
| Nền tảng phát triển | Godot 4.x, 3D; map arena; camera mặc định góc trên xuống (top-down) ở Frontline và Commander, bấm T để chuyển sang góc nhìn thứ ba (CAM-20); perspective góc nhìn thứ ba trong Hazard Trial |
| Đội ngũ, thời gian | 5 người, 13 tuần: Tuần 1-12 làm tính năng (đóng băng toàn bộ tính năng 6/12), Tuần 13 (7-14/12) chỉ test, sửa lỗi, báo cáo và nộp bài (đóng băng bản nộp 14/12), 15-16/12 dự phòng, 17/12 diễn tập (mục 7.3). Tuần 1-8 đã hoàn thành theo v1.9, phần v2.0 áp dụng từ Tuần 9, phần v3.0 (Update 1) áp dụng từ 03/12 theo hai tầng ưu tiên (mục 2.7) |
| Trạng thái | **Thiết kế đã chốt:** toàn bộ yêu cầu v3.0 ở mục 3 đến 7.2 theo plan Update 1, chốt tới 03/12, trừ các điểm còn là đề xuất ở Phụ lục C. **Còn mở:** vị trí icon trạng thái và icon thời tiết trên HUD, cách báo PREP có điều kiện trên HUD và nội dung bộ mẹo (Phụ lục C). **Phân công:** task tuần 12 ở ASSIGNMENTS.md. Mọi con số là giá trị khởi điểm. Số liệu cân bằng (nhân vật, tower, skill, vũ khí, quân theo wave, thưởng theo wave) chỉnh trong bảng cân bằng (mục 6.10), các tham số khác chỉnh qua Resource/GameConfig khi playtest |

## Mục lục

1. Giới thiệu

2. Mô tả tổng quan

3. Yêu cầu chức năng

   - 3.1 Luồng ứng dụng
   - 3.2 Vòng đời Run
   - 3.3 Wave
   - 3.4 Điều khiển thời gian
   - 3.5 Nhân vật chỉ huy
   - 3.6 Fortress, Build slot, Grid và Tower
   - 3.7 Kẻ địch, Spawner và Scale
   - 3.8 Boss
   - 3.9 Kinh tế: Gold, Mithril, Uy tín, Danh vọng
   - 3.10 Meta shop và Buff một wave
   - 3.11 Chọn wave khởi đầu và áp dụng meta
   - 3.12 Save/Load
   - 3.13 Tài khoản và đồng bộ profile \[MVP rút gọn]
   - 3.14 Bảng xếp hạng \[MVP rút gọn]
   - 3.15 Hazard Trial
   - 3.16 Thời tiết

4. Yêu cầu giao diện ngoài

   - 4.1 Giao diện người dùng: màn hình, HUD, panel
   - 4.2 Input, chuột và camera
   - 4.3 Cảnh báo và thông báo
   - 4.4 Phản hồi và hiệu ứng
   - 4.5 Âm thanh
   - 4.6 Settings
   - 4.7 Hướng dẫn (tutorial)

5. Yêu cầu phi chức năng

6. Yêu cầu dữ liệu

7. Kiểm chứng và nghiệm thu

8. Phụ lục

# 1. GIỚI THIỆU

## 1.1 Mục đích

Tài liệu đặc tả đầy đủ yêu cầu của game Tàn Dương Bất Diệt (Unyielding Twilight, tên cũ Chiến Tuyến Vô Tận / Endless War), làm căn cứ chung cho thiết kế, lập trình, cân bằng, kiểm thử và nghiệm thu của nhóm 5 người. Mỗi yêu cầu có ID duy nhất để trích dẫn khi chia task và viết test.

## 1.2 Phạm vi sản phẩm

Game PC một người chơi, thể loại Action Tower Defense, Strategy, Roguelite. Người chơi là chỉ huy bảo vệ **Fortress** trước các làn sóng quái vật trên một sân đấu (arena), điểm số là **số wave hoàn thành** trong một run. Trận đấu chạy liền mạch: các wave nối nhau theo đồng hồ, mọi quyết định xây, nâng, sửa, đổi vũ khí, chọn thẻ làm ngay trong trận; ngoài lúc người chơi tự Pause, trận chỉ dừng một lần ngắn khi boss xuất hiện. Hạ boss wave victory_wave (30) là thắng, sau đó run chơi tiếp ở chế độ endless đến khi thua hoặc bỏ (mục 3.2.4). Giữa các run, người chơi dùng **Danh vọng** để mạnh dần qua meta shop.

**Ngoài phạm vi (Won't):** material và crafting (độ bền vũ khí chỉ sửa bằng Mithril, không có vật liệu hay chế tạo), nhiều map, xây dựng tự do (free-placement; ô grid ở mục 3.6.2 không phải free-placement vì mỗi ô là một slot cố định), cơ chế "bỏ thành" và 3 lần bỏ thành, checkpoint giữa run, multiplayer thời gian thực, đồng bộ trạng thái run lên đám mây (tài khoản, đồng bộ profile và bảng xếp hạng ở mục 3.13 và 3.14 chỉ ở mức rút gọn \[MVP], phần mở rộng là \[Should]), lồng tiếng, tự bạo boss gây sát thương TRUE (Overload) và hành động Retreat. Bỏ ở v2.0: di chuyển và hoán đổi tower (MOV), đếm ngược PREP kiểu cũ, sửa Fortress bằng gold, STARTER_KIT, Trượng phép và mục shop UNLOCK_WAND. Bỏ ở v3.0: PREP bắt buộc và nút Bắt đầu wave, màn tổng kết wave, màn chọn thưởng dừng game và nút Bỏ qua lượt chọn, hệ số gold theo tốc độ dọn wave (clear_mult), thắng thua trong Hazard Trial, Emergency repair miễn phí, hoàn tác bán, công tắc tự bắt đầu wave, modifier Horde (Phụ lục E).

## 1.3 Thuật ngữ

| **Thuật ngữ** | **Định nghĩa** |
| --- | --- |
| Run | Một lượt chơi từ lúc xuất phát đến khi thua hoặc bỏ. Không lưu giữa chừng. Hạ boss wave victory_wave thì run đã thắng và chơi tiếp endless (mục 3.2.4) |
| Wave | Một đợt quân địch có số thứ tự. Wave thường chạy theo đồng hồ wave; các wave có thể chồng nhau trên map (quân wave cũ còn khi wave mới ra). Wave boss không chồng wave khi boss còn sống. Pha của wave FSM: PREP, COMBAT, BOSS_COMBAT (mục 3.3.1). Chữ hiển thị là "Wave", không dùng "Đợt" |
| Đồng hồ wave | Thời gian của một wave thường, tính từ lúc wave bắt đầu spawn, dài par_time = spawn_duration + wave_clock_extra (30 s). Hết giờ thì wave kế spawn. HUD không hiện số giây (WAVE-15) |
| Nút wave kế tiếp | Nút icon hai kiếm chéo gọi wave kế spawn ngay, không thưởng (WAVE-16). Thay nút Bắt đầu wave của v2.0 |
| PREP có điều kiện | Khoảng PREP chỉ có khi cả map sạch quân mà wave kế chưa spawn: phần còn lại của đồng hồ là PREP, có thưởng PREP (WAVE-22, WAVE-23). Ngoài ra có PREP mở đầu là đếm ngược 30 s trước wave 1 (WAVE-14), không thưởng. PREP không khóa việc gì |
| Nhãn wave | Số wave gắn cho mỗi quân lúc spawn. Quân trong Hazard Trial không có nhãn (WAVE-20) |
| Clear tuần tự | Wave N chỉ được tính clear khi mọi quân của wave 1 đến N đã chết. waves_cleared luôn là chuỗi liên tục (WAVE-20) |
| Quân tồn đọng | Quân của wave cũ còn sống khi wave mới đã spawn. Có viền màu theo độ cũ (WAVE-24) |
| Fortress | Thành chính, duy nhất, cố định. HP về 0 thì hết run |
| Tower | Công trình tấn công hoặc phòng thủ (Tháp cung / Arrow, Tháp pháo / Cannon, Barricade, Trạm hồi phục), đặt trong build slot. Cấp 1 đến 36, chia ba bậc model (TWR-17) |
| Build slot | Vị trí xây cố định, thuộc zone WALL hoặc GROUND. Slot WALL là Marker3D đặt lên bệ của mô hình thành; slot GROUND là ô grid sinh sẵn từ GridData lúc nạp level (mục 3.6.2) |
| Ô grid (cell) | Một slot GROUND có kích thước grid_cell_size, slot_id là cell_id dạng G_c_r (GRID-01) |
| BLOCKS_PATH | Lý do từ chối xây khi công trình định xây làm mất đường đi từ một vùng spawn tới cổng Fortress hoặc tới boss_melee_point (GRID-07) |
| Arena (sân đấu) | Map chính duy nhất (`levels/arena/`): Fortress ở cực tây, sân giữa hai bờ sông, 3 lối spawn ở phía đông và hai bên bờ (mục 3.6.2, 3.7.5). Thay hành lang (corridor) của v2.0 |
| Frontline | Chế độ chỉ huy chiến đấu trực tiếp trên mặt đất. Là chế độ tăng trưởng: XP, skill, Aura, vàng kết liễu (mục 3.5.10 đến 3.5.12) |
| Commander | Chế độ chỉ huy đứng trên tường Fortress điều phối, bất khả xâm phạm nhưng không gây sát thương và không nhận bonus Frontline (CMD-10). Thao tác tháp và slot bằng click thẳng |
| Recall | Channel để đổi từ Frontline về Commander, có thể bị ngắt. Khác Thu hồi |
| Telegraph | Vùng cảnh báo hiển thị trước đòn AoE |
| Enrage (Cuồng nộ) | Trạng thái boss khi đồng hồ boss_timer về 0 mà boss còn sống: nhanh hơn, đánh mạnh hơn, vĩnh viễn đến khi chết (ENR-01) |
| Intro boss | Dải tên boss chạy boss_intro_duration (2 s) khi boss xuất hiện; cả trận đóng băng suốt 2 s đó (lý do pause BOSS_INTRO, TIME-14). BOSS_INTRO cũng là một state của wave (COMBAT, BOSS_INTRO, BOSS_COMBAT) dùng cho luồng và HUD |
| XP, Cấp Chỉ huy | XP nhận khi quân chết, chia theo cờ hit_by_commander (XP-01). Đủ XP thì lên Cấp Chỉ huy, mỗi cấp cho 1 lượt chọn thẻ thưởng (mục 3.3.6) và mở khóa nâng cấp tower (FRT-03). Chỉ tồn tại trong run |
| hit_by_commander | Cờ của từng quân, bật ở lần đầu chỉ huy gây ≥ 1 sát thương lên quân đó (XP-03). Dùng cho XP; vàng dùng đòn kết liễu |
| Last-hit (đòn kết liễu) | Nguồn của đòn làm quân chết. Hero (kiếm, skill, sát thương theo thời gian của Hero) kết liễu thì nhận 100% vàng của quân; trụ, Barricade và mọi nguồn khác chỉ nhận tower_last_hit_gold_pct (35%) (mục 3.9.1) |
| Aura Tiền tuyến | Bonus sát thương cho tower trong bán kính khi chỉ huy ở Frontline (FRT-01) |
| Skill | Kỹ năng nhặt trong run qua thẻ thưởng: chủ động (phím 1-3), bị động. Khác kỹ năng nền (đòn kiếm, Dodge, Battle Cry, Recall/Deploy, sửa thành) không chiếm ô (SKL-01) |
| Thẻ thưởng (3 chọn 1) | Ba lá bài nhô lên ở giữa đáy màn hình khi có lượt chọn đang chờ, chọn bằng chuột, không dừng game (mục 3.3.6). Tên enum REWARD_PICK giữ trong code nhưng không còn là pha của wave |
| Uy tín (prestige_pending) | Điểm tích lũy trong run |
| Danh vọng (prestige_balance) | Tiền tệ vĩnh viễn, quy đổi từ Uy tín khi hết run |
| StartPack \[Should] | Gói xuất phát cố định theo mốc wave (gold, công trình, hệ số) |
| Game time | Thời gian đã nhân time_scale, dừng khi Pause (kể cả lúc intro boss dừng trận). Dùng cho mọi timer gameplay |
| Resource | Tệp dữ liệu .tres của Godot chứa tham số, chỉnh không cần sửa code |
| EventBus | Autoload phát tín hiệu chung giữa hệ thống |
| damage_type | Loại sát thương: PIERCE, BLAST, SLASH, MAGIC, TRAP, TRUE (TRUE ở v1.8 chỉ còn cú rơi khỏi map) |
| RUINED | Trạng thái build slot khi tower bị phá. Slot nhớ loại và cấp của tower đã mất để xây lại giữ cấp (SLOT-02, SLOT-08). Người chơi có thể dọn đống đổ nát để slot về EMPTY (mục 3.6.4) |
| nav_progress | Mét đã đi về phía cổng Fortress, dùng chung cho quân đi bộ và quân bay để xếp thứ tự First (TWR-16) |
| lane_curve | Curve3D tim đường từ lối spawn chính đến cổng Fortress, do Level sở hữu (TWR-16) |
| Xây lại (rebuild) | Dựng lại tower bị phá ở đúng cấp cũ trong một lần bấm, giá bằng tổng cost cấp 1 đến cấp đó theo TowerData (mục 3.6.4) |
| Dọn đổ nát (clear ruin) | Đưa slot RUINED về EMPTY, miễn phí, bỏ đống đổ nát cùng ruined_type và ruined_level; làm được trong trận (mục 3.6.4) |
| Bán, Thu hồi (reclaim) | Bán: hoàn sell_refund_pct (90%, tới 95% với mục meta shop Hoàn vốn) tổng vàng đã bỏ vào trụ. Thu hồi: trong reclaim_window (30 s) đầu sau khi đặt, trụ chưa được dùng thì hoàn 100% (mục 3.6.4). Cả hai có hộp xác nhận không dừng game |
| Vòng chọn (wheel) | Vòng 4 ô (Xây, Nâng cấp, Bán, Thu hồi) mở bằng cách giữ phím khi Hero đứng ở slot, chỉ ở Frontline. Vòng chọn vũ khí mở bằng giữ F (mục 3.5.13, 3.6.4, 4.1) |
| Dock panel | Khung chung bên phải màn hình, mỗi lúc hiện một panel: Fortress, Xây, Tháp (gồm Trạm hồi phục), Nhân vật (mục 4.1) |
| par_time | Từ v3.0 chỉ là độ dài đồng hồ wave thường (spawn_duration + wave_clock_extra). clear_mult và mốc Fast/Normal/Slow đã bỏ |
| Sửa thành (Emergency repair) | Hành động duy nhất để hồi HP Fortress: phím R hoặc nút Sửa thành trong panel Fortress, làm được trong trận khi đủ ba điều kiện: còn lượt sửa, có Mithril, Hero ở gần thành. Mỗi lần tốn 1 lượt và 1 Mithril, hồi 20% máu tối đa (cộng meta), hồi chiêu 60 s; tối đa 3 lượt, +1 lượt khi boss ngoài map chết (mục 3.6.1) |
| Vùng gần thành | Vùng ReturnZone bán kính 5 m trước cổng, cũng là nơi đổi chế độ nhanh. Hero ở chế độ Commander luôn tính là gần thành (mục 3.6.1) |
| FRENZY | Trạng thái quân lẻ sau 240 s kể từ lần spawn cuối của wave của nó: tốc độ x1.5, đi thẳng Fortress (EN-02) |
| Recycle, Cull | Hai bậc cuối của thang xử lý kẹt: đưa quân về vùng spawn (NAV-08), hoặc xóa quân không thưởng (NAV-09). Quân bị cull tính như đã chết cho việc clear wave |
| RunConfig, RunState | RunConfig: giá trị cố định của một run, tạo ở RunLoading. RunState: trạng thái thay đổi trong run (mục 3.2.2, 6.7) |
| Trạm hồi phục (heal tower) | Loại tower thứ tư, cấp 1-36 như tower khác (kho HP theo cấp), chỉ đặt trên ô grid. HP của trạm vừa là máu vừa là kho để chỉ huy Frontline hút hồi máu. Hết kho hoặc bị quân phá thì thành RUINED, không tự hồi (mục 3.6.6) |
| Hold, Healing | Hai pha của heal_channel (phím E, qua billboard của trạm). Hold: giữ phím đủ heal_hold_time để được phép hồi. Healing: hồi liên tục đến khi có hành động khác, đầy máu hoặc hết kho (HLT-20, HLT-04, HLT-05) |
| Billboard tương tác | Bảng nổi trên đầu trạm hồi phục và cổng Hazard Trial, hiện khi chỉ huy tới gần, có ô phím E (mục 4.1) |
| camera_bounds | Hình chữ nhật trên mặt phẳng ngang do Level đặt tay, giới hạn điểm focus của camera (CAM-04) |
| Chơi khách, tài khoản \[MVP rút gọn] | Chơi khách là chế độ mặc định, không cần mạng, không có hạng. Tài khoản đồng bộ profile lên máy chủ và cho phép lên bảng xếp hạng (mục 3.13, 3.14) |
| Hazard Trial | Phòng thử thách tách khỏi sân đấu, vào qua cổng trên map (billboard phím E). Mỗi wave vào được một lần, lúc nào trong wave cũng được; trận chính vẫn chạy khi chỉ huy ở trong phòng. Nhóm 5 đến 10 quân của wave, thưởng vàng, XP và Mithril theo từng quân nhân hệ số thưởng của wave. Không có thắng thua; chết trong phòng không thua run mà bị trừ máu bên ngoài. Chỉ số chỉ huy trong phòng là bản sao độc lập (mục 3.15) |
| Hệ số thưởng Hazard | Hệ số x2 đến x5 rút ngẫu nhiên mỗi wave lúc wave bắt đầu, hiện trên billboard cổng; nhân vàng, XP và tỉ lệ rơi Mithril của quân Hazard, đồng thời tăng máu, sát thương và số quân (mục 3.15) |
| Mithril | Tài nguyên trong run, rơi khi diệt quái (boss trên map rơi 5, quân thường theo tỉ lệ nhỏ). Dùng để sửa thành và sửa vũ khí. Mất khi hết run (mục 3.9.3) |
| Vũ khí (weapon) | Biến thể của kiếm, khác tầm đánh, VFX, model và một hiệu ứng (Frost, Chain Lightning, Burn, Rampage, Swift). Chỉ giữ trong run. Đổi bằng phím F, có hồi chiêu (mục 3.5.13) |
| Độ bền (durability) | Số đòn kết liễu còn lại của một vũ khí rơi từ boss (khởi điểm 40). Mỗi quái Hero kết liễu bằng vũ khí đó trừ 1; về 0 thì tự về kiếm thường, vũ khí hư hỏng tới khi sửa bằng Mithril. Kiếm thường không có độ bền (mục 3.5.13) |
| Kiếm thường | Vũ khí mặc định đầu run, không có hiệu ứng, không có độ bền (WPN-02) |
| Thẻ nguyền rủa (wave modifier) | Thẻ rút kèm một wave thường từ wave 21 (10% mỗi wave): Linh hoạt (tốc độ +25%) hoặc Bền bỉ (giảm sát thương nhận). Chỉ áp lên quân của chính wave đó, nằm trong bộ bài wave (mục 3.7.5) |
| Bộ bài wave | Mỗi loại quân của wave là một thẻ rút ra khi wave bắt đầu spawn, gom vào xấp bài trên HUD, số trên thẻ là số quân loại đó còn lại (đang sống hoặc chờ spawn). Thay khung xem trước wave (mục 4.1) |
| Thời tiết | Trạng thái của sân đấu đổi từ wave 6 rồi mỗi 5 wave (Mưa, Sương mù, Bão cát, Trăng máu), mỗi kiểu có hình, âm và một chỉ số gameplay nhẹ. Tắt trong Hazard Trial (mục 3.16) |
| Hiệu ứng trạng thái | Slow và Stun lên chỉ huy, chậm bắn lên tower; không cộng dồn, chỉ làm mới (mục 3.5.7) |
| victory_wave | Wave mốc thắng, mặc định 30, trong GameConfig. Boss của wave này chết là thắng (END-11) |
| Endless | Phần run sau khi đã thắng. Chết hay bỏ ở endless là "sống sót", không tính là thua; panel kết thúc ghi số wave, hạng xếp loại và kỷ lục (END-10) |
| Trụ có sẵn (starter tower) | Một Tháp cung (Arrow) và một Tháp pháo (Cannon) cấp 1 đặt ở slot mặc định đầu mỗi run khi tutorial đã xong (mục 3.2.1, SELL-09) |
| tutorial_done | Cờ trong profile.flags, bật khi hoàn thành hoặc bỏ qua tutorial; đồng bộ theo tài khoản (mục 4.7, ACCT-04) |
| Bậc model (tier) | Nhóm cấp tower dùng chung một model: bậc 1 cấp 1-12, bậc 2 cấp 13-24, bậc 3 cấp 25-36 (TWR-17) |
| Bảng cân bằng | Tệp `balance/balance.xlsx`, nguồn gốc duy nhất của số liệu cân bằng; công cụ dịch sinh `.tres` từ bảng (mục 6.10) |

## 1.4 Quy ước

| **Mục** | **Quy ước** |
| --- | --- |
| ID yêu cầu | Dạng PREFIX-nn. Bảng tiền tố ở Phụ lục A |
| Tham số | snake_case, lưu trong GameConfig và các Resource. Giá trị ghi kèm là giá trị khởi điểm |
| Số liệu cân bằng | Từ v2.0, chỉ số nhân vật, tower (36 cấp), skill, vũ khí, chỉ số quân, kịch bản quân và thưởng theo wave 1-30 nằm trong bảng cân bằng (mục 6.10). Số ghi trong SRS cho các nhóm này là giá trị khởi điểm để viết logic và test, bảng là nguồn chuẩn |
| Thời gian | Timer gameplay dùng game time. Animation UI, cảnh báo, fade dùng thời gian thực (TIME-10) |
| Điểm số | waves_cleared = wave cao nhất đã clear tuần tự (WAVE-20). Vì các wave thường có thể chồng nhau, chết khi wave N đang chạy có thể cho waves_cleared nhỏ hơn N − 1 nếu quân của wave cũ còn sống |
| Ưu tiên | \[MVP] bắt buộc, \[Should] làm nếu đủ tiến độ, \[Could] chỉ khi dư thời gian. Không đánh dấu nghĩa là MVP. ID của mục bị chuyển sang \[Should] được giữ nguyên để không gãy tham chiếu |
| Làm tròn | Làm tròn một lần ở cuối công thức, trừ khi ghi khác. Mặc định: khoản người chơi nhận (gold, uy tín, danh vọng, tiền hoàn bán, HP sửa thành) làm tròn xuống. Khoản người chơi phải trả là số nguyên trong dữ liệu (giá xây, nâng). Sát thương lên chỉ huy và Fortress làm tròn lên. Sát thương lên quân thường và boss làm tròn gần nhất (DMG-06). Chỉ số quân, boss và budget theo công thức scale làm tròn gần nhất |
| Máu hồi | commander_hp lưu float trong RunState để hồi nhỏ (Lifesteal 1.5%, Healing theo frame) không bị cắt về 0. Chỉ làm tròn xuống khi hiển thị và khi phát commander_hp_changed (EVB-08). Chết khi commander_hp <= 0 |
| Mức độ bắt buộc | "phải" là bắt buộc, "nên" là khuyến nghị, "có thể" là tùy chọn |
| Chữ hiển thị | Mọi chữ trong game qua `tr()` với khóa trong `data/locale/strings.csv`. Dùng "Wave", không dùng "Đợt" |

## 1.5 Cấu trúc tài liệu

Mục 3 và 4: yêu cầu chức năng và giao diện, mỗi mục con gồm mô tả, dữ liệu, luật (ID), edge case. Mục 5: phi chức năng. Mục 6: tham số và cấu trúc dữ liệu. Mục 7: test case và lịch nghiệm thu. Phụ lục: bảng tiền tố ID, phân vai, vấn đề còn mở, nhật ký đồng bộ so với các bản trước, mã đã bỏ. Từ v1.8, mọi yêu cầu mới đều gắn rõ \[MVP] hoặc \[Should]; ID của mục bị xóa ở v1.8 và v1.9 được giữ lại với nhãn \[ĐÃ XÓA v1.8] hoặc \[ĐÃ XÓA v1.9]. Từ v2.0, mã bị bỏ được xóa khỏi bảng và ghi ở Phụ lục E (mã, lý do), số mã cũ không dùng lại cho nghĩa mới. Mục mới không ghi tag thì là MVP. **Từ v3.0:** luật đổi nghĩa (đổi điều kiện kích hoạt, tập điều kiện hay kết quả, hoặc chủ đề chính của luật bị bỏ, ví dụ khóa PREP) thì mã cũ bị xóa khỏi bảng và ghi vào Phụ lục E, cơ chế mới nhận mã mới tiếp theo số lớn nhất của tiền tố. Luật chỉ đổi chữ, tham chiếu, thuật ngữ hay số khởi điểm của cùng cơ chế thì sửa tại chỗ và ghi ở Phụ lục D.

# 2. MÔ TẢ TỔNG QUAN

## 2.1 Bối cảnh sản phẩm

| **Hạng mục** | **Nội dung** |
| --- | --- |
| Góc nhìn | Camera mặc định góc trên xuống (top-down) cố định góc; ở Frontline và Commander bấm T để chuyển sang góc nhìn thứ ba (CAM-20); Hazard Trial dùng camera góc nhìn thứ ba bám vai (CAM-16). Fortress ở cực tây sân đấu, các lối spawn ở phía đông và hai bên bờ sông |
| Map | 1 map duy nhất là arena. Tính ngẫu nhiên nằm ở nội dung wave, lối spawn, thẻ nguyền rủa và thời tiết, không ở địa hình. Người chơi học bố cục slot và tối ưu qua các run |
| Điểm khác biệt | Người chơi tự chọn ra trận trực tiếp (rủi ro cao, thưởng cao: đủ vàng kết liễu, XP, Hazard Trial) hoặc điều phối từ trên thành (an toàn, phụ thuộc bố trí) |
| Trụ cột | Một vòng lặp liền mạch: các wave nối nhau theo đồng hồ, người chơi xây, nâng, sửa, đổi vũ khí và chọn thẻ ngay trong trận vào lúc tự chọn; dọn sạch map sớm thì được PREP có thưởng; Hazard Trial là thưởng thêm tùy chọn mỗi wave. Mọi thứ khác là mở rộng |

## 2.2 Chức năng chính

1. Vòng lặp wave liền mạch: wave 1-30 theo kịch bản trong bảng cân bằng, chạy theo đồng hồ wave, gọi sớm bằng nút wave kế tiếp; hạ boss wave victory_wave (30) là thắng, sau đó endless với công thức scale (mục 3.7.6).
2. Hai chế độ điều khiển (Frontline, Commander) dùng chung một camera, một nhân vật. Frontline là chế độ tăng trưởng (XP, skill, Aura, vàng kết liễu đủ 100%, Hazard Trial); Commander là chế độ phòng thủ và quản lý (click thẳng tháp và slot, priority, sửa thành).
3. Xây dựng phòng thủ trên slot cố định, ngay trong trận: 4 slot WALL và ô grid trên sân đấu (tối đa 3 công trình trên grid, tổng 7), 4 loại tower (Tháp cung, Tháp pháo, Barricade, Trạm hồi phục), mỗi loại cấp 1-36 với ba bậc model. Nâng lên bậc 2 và bậc 3 bị giới hạn theo Cấp Chỉ huy (FRT-03). Luật cấm chặn kín đường (GRID-07). Bán hoàn 90%, Thu hồi hoàn 100% trong 30 s đầu, dọn đổ nát miễn phí. Ở Frontline thao tác qua vòng chọn tại slot. Mỗi run có sẵn một Tháp cung và một Tháp pháo.
4. Kẻ địch data-driven với bảng ưu tiên mục tiêu: 3 loại gốc (Grunt, Archer, Brute bản sửa) và 7 loại mới (Sniper, Assassin, Rider, Suicide Squad, Suicide Squad Captain, Knight, Undead). Mỗi wave tối đa 5 loại kể cả boss. 3 lối spawn trên arena. Từ wave 21 có thẻ nguyền rủa.
5. Wave boss với giáp theo pha, đồng hồ Cuồng nộ, intro đóng băng tất cả 2 s. Boss wave 5 đến 25 rơi vũ khí, boss trên map rơi 5 Mithril.
6. Tiến triển roguelite: Danh vọng và meta shop 6 mục (thêm Hoàn vốn). Trong run: thẻ thưởng 3 chọn 1 từ XP, 5 vũ khí từ boss có độ bền. Buff một wave và chọn wave khởi đầu là \[Should].
7. Tua tốc độ x1/x2/x3 thay cho checkpoint. Không có màn hình nào chặn luồng giữa các wave.
8. Frontline có phần thưởng riêng và tạo ra sức mạnh mà Commander không có (FRT, XP, SKL, vàng kết liễu).
9. **Hồi máu chỉ có ở tiền tuyến.** Commander mode không regen. Trong trận, chỉ huy hồi máu bằng Lifesteal hoặc bằng Trạm hồi phục đặt trên mặt đất (giữ E, đứng yên, không bị đánh). Khi PREP có điều kiện bắt đầu, chỉ huy hồi 10% và mọi trụ hồi 35% (mục 3.3.4).
10. Camera theo ngữ cảnh: Frontline bám nhân vật, Commander dịch bằng phím WASD trong giới hạn camera_bounds khi camera góc trên xuống; góc nhìn thứ ba bật bằng T thì WASD không dịch camera (CAM, CAM-20).
11. \[MVP rút gọn] Yếu tố online: tài khoản, đồng bộ profile, bảng xếp hạng, luôn kèm chế độ chơi khách (ACCT, LBD).
12. **Hazard Trial và Mithril.** Mỗi wave vào một lần phòng 5 đến 10 quân của wave, hệ số thưởng x2 đến x5, thưởng theo từng quân. Mithril rơi khi diệt quái, dùng để sửa thành và sửa vũ khí (HZT, MTH).
13. **Số liệu cân bằng từ bảng Excel.** Một tệp `balance/balance.xlsx`, một lệnh sinh lại mọi `.tres` cân bằng, một runner kiểm config sinh ra (BAL).
14. **Thời tiết và hiệu ứng trạng thái (v3.0).** 4 kiểu thời tiết đổi theo cụm wave, mỗi kiểu một chỉ số nhẹ (mục 3.16); Slow, Stun lên chỉ huy và chậm bắn lên tower (mục 3.5.7).

## 2.3 Nhóm người dùng

| **Nhóm** | **Đặc điểm** | **Hệ quả yêu cầu** |
| --- | --- | --- |
| Người chơi mới | Chưa biết cơ chế | Tutorial một lần theo tài khoản, hướng dẫn xây hai trụ đầu (mục 4.7), đếm ngược 30 s trước wave 1, wave 1-3 chỉ ra ở lối chính, wave 1-2 chỉ Grunt, icon đầu lâu đỏ báo wave boss, gợi ý dạng mục tiêu |
| Người chơi thành thạo | Chơi lặp, tối ưu | Tua x2/x3, gọi wave sớm, dọn sạch map để lấy PREP, Hazard Trial hệ số cao, vàng kết liễu, quản lý độ bền vũ khí, target priority, endless sau wave 30. \[Should] chọn wave khởi đầu |
| Nhóm phát triển (5 vai) | Combat, Enemy & Wave, Tower & Build, UI/Meta, Art/Level/Audio | Dữ liệu tách khỏi code, EventBus, scene sở hữu riêng (mục 5) |

## 2.4 Môi trường vận hành

Windows PC (mục tiêu chính) và bản web, Godot 4.x, bàn phím và chuột. Gamepad là \[Could]. Cấu hình tối thiểu chốt theo **máy yếu nhất của nhóm** và ghi vào báo cáo (ACP-01).

Bản Web (trình duyệt, đăng trên itch.io) là nền tảng phụ, dùng renderer Compatibility (WebGL 2) và trang HTML riêng `export_templates/game_web.html` (đặt làm Custom HTML Shell trong preset Web). Khác biệt so với bản Windows:

- Không shader nào giữ giá trị riêng cho từng mesh (instance uniform); mesh cần giá trị riêng thì dùng bản sao material của nó.
- Trình duyệt biên dịch shader ở lần vẽ đầu tiên. Lần đầu vào Run trong mỗi lần mở trang, mọi model, hiệu ứng, sprite, particle và shader giao diện của trận được vẽ một lần ngoài tầm nhìn sau màn hình trắng (có và không có omni light ở gần), nên việc biên dịch dồn vào lúc chuyển cảnh, không rơi vào giữa wave. Danh sách nằm ở `art/warmup/web_shader_warmup.tres`.
- Spinner trong lúc chờ là bản HTML của trang, để vẫn quay khi trang đang bận (mục 3.2).
- Phản hồi của máy chủ đã được trình duyệt giải nén, game không giải nén lại (ACCT, bảng xếp hạng).

## 2.5 Ràng buộc

| **Ràng buộc** | **Chi tiết** |
| --- | --- |
| Nhân lực, thời gian | 5 người, 13 tuần. Tuần 1-5 đã xong, Tuần 6-8 làm tính năng v1.8 và v1.9, từ Tuần 9 làm thêm thay đổi v2.0, từ 03/12 làm phần v3.0 (Update 1) theo hai tầng ưu tiên (mục 2.7). Tuần 12 đóng băng toàn bộ tính năng (6/12); Tuần 13 chỉ test, sửa lỗi, báo cáo và nộp bài (14/12); 17/12 diễn tập. Phần v3.0 chưa xong ở mốc đóng băng thì ẩn đi theo thứ tự cắt (mục 2.7) |
| Asset | Ưu tiên low-poly có sẵn (Kenney, Quaternius), thống nhất palette và shader toon/flat. Mỗi loại tower cần 3 model theo bậc (TWR-17), mỗi vũ khí một model. Ảnh do AI sinh trong mockup chỉ dùng cho mockup, không đưa vào game |
| Dữ liệu | Toàn bộ chỉ số trong Resource hoặc CSV, không hard-code. Số liệu cân bằng sinh từ bảng Excel bằng script Python (mục 6.10). Màu và giá trị hình ảnh đặt trong material `art/materials/*.tres` hoặc `@export` và ghi vào `art/palette.md` |
| Git | Mỗi người sở hữu scene riêng, tách dữ liệu bằng Resource, tránh xung đột .tscn |
| Camera | Mặc định góc trên xuống, giữ góc pitch, yaw cố định: Frontline bám nhân vật, Commander dịch bằng WASD có clamp. Hazard Trial dùng góc nhìn thứ ba bám vai, điều khiển bằng chuột (CAM-16). T bật tắt góc nhìn thứ ba ở Frontline và Commander (CAM-20). Zoom và kéo chuột khi chưa bật góc nhìn thứ ba là [Could] |
| Hiệu năng | Hiệu ứng mới (thời tiết, hào quang thẻ nguyền rủa, viền quân tồn đọng, bộ bài, thẻ thưởng) phải giữ từ 50 fps trở lên trên máy nhóm, cả bản PC lẫn bản web, khi có tới 70 quân trên màn hình. Không dùng `instance uniform` trong shader (bản web đọc ra 0) |

## 2.6 Giả định và phụ thuộc

- Người chơi dùng chuột và bàn phím.
- Sân đấu arena đủ gọn để camera góc trên xuống bao được vùng giao tranh chính; camera_bounds của arena giới hạn điểm focus.
- Bat (quân bay) là \[Should] và là điều kiện để priority Flying và khả năng bắn trên không của Arrow có ý nghĩa. Bỏ Bat thì bỏ luôn priority Flying.
- Góc camera (camera_pitch, camera_yaw) là giá trị khởi điểm, chỉnh qua GameConfig.
- Mọi luật v3.0 dựa trên cách nhận biết nguồn đòn kết liễu (Hero hay không phải Hero) dùng chung một chỗ: vàng kết liễu, độ bền vũ khí, Bền bỉ của thẻ nguyền rủa.

## 2.7 Phạm vi theo mức ưu tiên

| **Nhóm** | **Nội dung** |
| --- | --- |
| **Must (MVP)** | 1 map (arena), Fortress, 4 slot WALL cố định và ô grid mặt đất (tối đa 3 công trình, tổng 7), luật cấm chặn kín (GRID-07), 1 nhân vật (Kiếm) với 5 vũ khí biến thể rơi từ boss có độ bền (WPN), Frontline và Commander rút gọn, camera theo ngữ cảnh (mặc định góc trên xuống, Frontline bám nhân vật, Commander dịch bằng phím, CAM), 4 tower (Tháp cung, Tháp pháo, Barricade và Trạm hồi phục) cấp 1-36 với 3 bậc model và 2 priority (First, Nearest), hai trụ có sẵn đầu run, 10 loại quân (Grunt, Archer, Brute bản sửa và 7 loại mới, mục 3.7.8), kịch bản wave 1-30 trong bảng cân bằng, công thức scale từ wave 31, thắng ở victory_wave rồi endless, 1 boss (Bulwark, lặp có scale) với pha giáp, đồng hồ Cuồng nộ và intro đóng băng 2 s, **luồng trận liền mạch** (đếm ngược trước wave 1, đồng hồ wave, nút wave kế tiếp, clear tuần tự, PREP có điều kiện và thưởng PREP, viền quân tồn đọng), **xây, nâng, bán 90%, Thu hồi 100%, dọn đổ nát, sửa thành và đổi vũ khí trong trận** (Commander click, Frontline vòng chọn), vàng kết liễu, tua x2/x3, Hazard Trial mỗi wave một lần với hệ số thưởng (HZT), Mithril rơi khi diệt quái (MTH), sửa thành ba điều kiện, vòng lặp Frontline (Aura, XP, giới hạn bậc tower), Skill Tree MVP (3 chủ động, 4 bị động gồm Trạm hồi phục, 2 thẻ stat, level 3, 3+3 ô, không Reroll) với thẻ thưởng ba lá ở đáy màn hình không dừng game, độ bền vũ khí sửa bằng Mithril, thẻ nguyền rủa (MOD), thời tiết 4 kiểu (WTH), hiệu ứng trạng thái Slow, Stun, chậm bắn trụ, 3 lối spawn, chỉ báo ngoài màn hình rút gọn (HUD-10), HUD mới (dock panel, bộ bài wave, toast gộp, billboard, màn thắng, thua, hết endless), meta shop 6 mục (FORT_HP, GOLD_PCT, CMD_HP, EMG_REPAIR, CMD_LEVEL_CAP, Hoàn vốn), save/load (ghi atomic, checksum, .bak, khôi phục run gián đoạn), thang xử lý kẹt MVP, tutorial một lần theo tài khoản (TUT-01, TUT-03, TUT-14 và gợi ý dạng mục tiêu), Settings (Âm thanh, Đồ họa, Tiếp cận cơ bản, Tài khoản), tài khoản, chơi khách, đồng bộ profile và bảng xếp hạng ở mức rút gọn (ACCT, LBD), bảng cân bằng Excel và công cụ dịch (BAL), tiếng Việt, tên game mới |
| **Thứ tự cắt (v3.0)** | Phần v3.0 chia hai tầng. **Tầng 1** (làm trước): đồng hồ wave, nút wave kế tiếp và luật wave boss; bỏ tổng kết wave, PREP có điều kiện, nhãn wave, clear tuần tự, viền quân tồn đọng; intro boss đóng băng 2 s; gỡ khóa PREP cho xây, nâng, sửa thành (kèm ba điều kiện), click tháp ở Commander, kiểm ô khi xây giữa trận, hộp xác nhận không dừng game; vòng chọn ở Frontline; thẻ thưởng ba lá; Hazard Trial mới; cân bằng Hero là nguồn sát thương chính (khoảng 70% Hero, 30% trụ) và vàng kết liễu; đổi tên game. **Tầng 2** (sau khi tầng 1 chạy ổn): Mithril rơi và độ bền vũ khí; Hoàn vốn; thẻ nguyền rủa, thời tiết, hiệu ứng trạng thái, nhiều điểm spawn. Thiếu thời gian thì ẩn theo thứ tự (cắt trước ở đầu): 1. thẻ nguyền rủa; 2. Hoàn vốn; 3. thời tiết; 4. hiệu ứng trạng thái; 5. nhiều điểm spawn; 6. độ bền vũ khí và Mithril rơi (nếu buộc cắt thì cắt độ bền trước, giữ Mithril rơi vì sửa thành cần Mithril). Phần bị ẩn đưa vào hướng phát triển |
| **Should** | Boss Barrage, Elite có giáp tiền tuyến (FRT-05), chiến lợi phẩm Brute (FRT-06), merge skill, skill level 4-5, Sword Throw, War Horn, Arrow Rain, mở ô skill và mở skill bằng danh vọng, kéo thả ô skill, Reroll mua thêm, priority Highest HP/Lowest HP và "Áp dụng cho mọi tower cùng loại", chỉ báo quân lẻ (phần còn lại của HUD-10), UI scale, LOD animation, con trỏ động, StartSelect cùng chọn wave khởi đầu, buff một wave (BUFF\_CHARGE), bẫy, Bat, Healer, Debuffer cùng Weaken và thẻ Kiên định, mục shop UNLOCK_TRAP, tiếng Anh và pseudo-localization, 3 preset mù màu và chế độ tương phản cao, nhạc phân lớp, tăng tempo nhạc boss, panning theo vị trí, lọc thông thấp khi Pause, rebind phím, migration save, hop cục bộ, watchdog cấp wave, NAV-10, overlay debug và bot soak test 200 wave, online mở rộng (hàng đợi nền, hộp thoại chọn bản khi xung đột, lọc tên hiển thị, xóa tài khoản), Reroll, ducking AUD-05, tab Dữ liệu của Settings, TUT-04/05, thẻ Bền thành, bị động Focus và Lightstep (cắt khỏi MVP ở v1.9), +1 giới hạn Trạm hồi phục theo Cấp Chỉ huy (HLT-12), edge-pan và look-ahead camera (CAM-03, CAM-06), gợi ý tutorial Trạm hồi phục (TUT-13), outro trước khi sang endless, NPC bán hàng và bóng cáo ở bảng cửa hàng trong phòng menu |
| **Could** | Xóa skill, skill tree nhiều nhánh, base upgrade nhiều nhánh, tower thứ 5-6, spell scroll, Shaman, boss thứ 3, relic tăng giờ boss, gamepad, reset shop hoàn 80%, zoom camera bằng cuộn chuột, kéo camera bằng chuột, Last Stand, refactor bỏ hẳn các pha wave không còn dùng (SUMMARY, REWARD_PICK) |
| **Won't** | Xem mục 1.2 |

## 2.8 Nguyên tắc thiết kế

| **Nguyên tắc** | **Hệ quả** |
| --- | --- |
| Trận đấu không đứt quãng | Không có màn hình nào chặn luồng giữa các wave: bỏ tổng kết wave, thẻ thưởng không dừng game, hộp xác nhận bán không dừng game. Ngoài Pause của người chơi, trận chỉ đóng băng 2 s khi boss xuất hiện (WAVE-18, TIME-14) |
| Chuyển chế độ không phải nút thoát hiểm tức thì | Recall có channel, hủy khi bị đánh (MODE-01) |
| Quyết định đầu tư diễn ra trong trận, vào lúc người chơi tự chọn | Xây, nâng, bán, Thu hồi, dọn đổ nát, sửa thành làm được bất cứ lúc nào không Pause và chỉ huy không ở Hazard Trial; đổi vũ khí và chọn thẻ làm được bất cứ lúc nào không Pause, kể cả trong Hazard Trial. Frontline phải chạy tới slot mới thao tác được (vòng chọn); Commander thao tác từ xa nhưng không gây sát thương |
| Gold luôn khan hiếm | Buộc chọn tower, slot và cấp. Run bắt đầu với 0 gold, chỉ có hai trụ có sẵn. Bán luôn mất ít nhất 5% |
| Hero là nguồn sát thương chính | Mục tiêu cân bằng khoảng 70% sát thương từ Hero, 30% từ trụ. Hero kết liễu nhận 100% vàng, trụ kết liễu chỉ 35% (mục 3.9.1) |
| Sửa thành phải đổi bằng vị trí và tài nguyên | Sửa thành cần còn lượt, có Mithril và chỉ huy ở gần thành; Mithril chủ yếu đến từ diệt quái và boss, dùng chung với sửa vũ khí nên người chơi phải chọn tiêu vào đâu (mục 3.6.1, MTH) |
| Dọn nhanh được thưởng, không bị ép | Wave thường chạy theo đồng hồ; dọn sạch map trước wave sau thì phần còn lại là PREP có thưởng; gọi wave sớm không có thưởng; tốc độ chơi đến từ tua x2/x3 và nút wave kế tiếp (WAVE-16, WAVE-22) |
| Boss là bài kiểm tra cách xây dựng | Mỗi boss miễn nhiễm loại sát thương của một loại tower ở pha 1. Wave boss không chồng wave để màn hình không rối khi đánh boss |
| Luôn có đường thắng, không bế tắc | Kiếm luôn gây sát thương lên boss (60% ở pha giáp), boss luôn có thể bị hạ, kiếm thường không có độ bền, quân lẻ luôn bị cull sau 300 s (ENR-06, WAVE-21) |
| Thua boss không đồng nghĩa thua run | Hạ boss chậm bị phạt bằng Cuồng nộ, boss mạnh lên chứ không xóa tower hay Fortress tức thì (ENR-01..06) |
| Sức mạnh trong run đến từ chiến đấu trực tiếp | Cấp tower, skill, vàng kết liễu đều gắn với việc chỉ huy tự đánh (FRT-01..03, XP-01..05). Tower tự giết vẫn cho phần thưởng nhưng ít hơn |
| Máu chỉ huy phải đổi bằng rủi ro | Commander mode không hồi máu. Ngoài PREP có điều kiện (hồi 10%), trong trận chỉ có Lifesteal và Trạm hồi phục, mà trạm đòi chỉ huy ra Frontline, đứng yên và không bị đánh (HLT-20, HLT-04 đến HLT-06) |
| Kết quả xác định, dễ test | RNG theo luồng riêng mỗi wave (thành phần wave, lối spawn, thẻ nguyền rủa, hệ số Hazard), tie-break theo entity_id |

# 3. YÊU CẦU CHỨC NĂNG

## 3.1 Luồng ứng dụng

Boot -> MainMenu\
MainMenu -> RunLoading -> Run -> RunEnd\
Run -> (panel thắng khi boss wave victory_wave chết, SCR-23, không dừng game) -> Run (endless)\
\[Should] MainMenu -> StartSelect -> RunLoading\
MainMenu <-> MetaShop\
MainMenu <-> Settings\
MainMenu <-> Login | Leaderboard (mục 3.13, 3.14; ẩn khi online_enabled = false)\
RunEnd -> RunLoading | MetaShop | MainMenu\
Run -> (Pause) -> Run | RunEnd (Abandon)

| **State** | **Vào khi** | **Hành động cho phép** | **Ra khi** |
| --- | --- | --- | --- |
| Boot | Mở game | Đọc save, tải config, khôi phục run gián đoạn (mục 3.12.4), khôi phục phiên đăng nhập (ACCT-03) | Vào MainMenu |
| MainMenu | Từ Boot, RunEnd, MetaShop | Play, Meta Shop, Settings, Quit, Đăng nhập, Bảng xếp hạng | Chọn nút. MVP: Play cho chỉ huy đi ra cửa quán (menu_room) rồi vào thẳng Run; scene Run được nạp nền từ lúc ở MainMenu nên không hiện màn chờ RunLoading. Cảnh ra cửa luôn kết thúc ở màn hình trắng; nếu còn phải chờ (nạp nền chưa xong, hoặc luôn luôn trên bản Web) thì spinner chấm nhỏ hiện ở góc phải dưới từ lúc chỉ huy quay lại nhìn cửa tới khi arena đã vẽ xong |
| StartSelect \[Should] | Bấm Play (khi đã làm StartSelect) | Chọn wave khởi đầu \[Should], nạp buff, xác nhận | Xác nhận hoặc Back |
| RunLoading | Bấm Play (MVP), xác nhận StartSelect \[Should], hoặc Chơi lại ở RunEnd | Không (màn hình chờ; chỉ hiện khi Chơi lại ở RunEnd hoặc khi nạp nền chưa xong lúc bấm Play) | Khởi tạo xong |
| Run | Sau RunLoading | Theo pha của wave (mục 3.3) | Điều kiện kết thúc (mục 3.2.4) |
| RunEnd | Run kết thúc | Xem panel kết thúc (thua ở SCR-11 hoặc hết endless ở SCR-21, END-10), chọn bước kế | Chọn nút |
| MetaShop | Từ MainMenu hoặc RunEnd | Mua, xem chi tiết. Cửa hàng hiện trên tấm bảng sau quầy bar trong phòng menu, camera lướt tới bảng và lướt về chỗ cũ khi bấm Quay lại | Back |

| **ID** | **Tình huống** | **Xử lý** |
| --- | --- | --- |
| FLOW-01 | Lần chạy đầu, chưa có save | Tạo save mặc định với flags.tutorial_done = false, chỉ mở wave 1. Run đầu chạy tutorial (có nút Skip) cho tới khi tutorial_done = true (mục 4.7). Đăng nhập tài khoản đã có tutorial_done = true thì đồng bộ về và không chạy lại (ACCT-04) |
| FLOW-02 | Save hỏng hoặc sai version | Theo quy trình SAV-01, SAV-02: thử .tmp, .bak, rồi cho "Tạo save mới" và giữ tệp hỏng đổi tên .corrupt |
| FLOW-04 | Bấm Quit khi đang ở Run | Hộp thoại xác nhận. Đồng ý thì chốt ABANDONED rồi thoát |
| FLOW-05 | Cửa sổ mất focus | Tự pause (mặc định bật; MVP luôn bật, tùy chọn tắt ở tab Gameplay là \[Should]) |
| FLOW-06 | MVP: không có StartSelect | Play vào thẳng RunLoading với start_wave = 1, starting_gold = 0, start_mult = 1.0, kèm hai trụ có sẵn hoặc tutorial (mục 3.2.1). \[Should] Khi đã làm StartSelect: bỏ qua màn này nếu chưa mở mốc nào ngoài wave 1 và kho buff rỗng |
| FLOW-07 | Save ghi dở khi tắt máy | Ghi atomic qua tệp tạm (mục 3.12.2) |
| FLOW-08 | Tắt game đột ngột giữa Run | Không lưu trạng thái Run. run_flag (run_in_progress, start_wave, start_mult, waves_cleared, prestige_pending) được ghi khi bắt đầu Run, khi mỗi wave bắt đầu spawn và khi một boss trên map chính chết. Lần mở sau chốt run như ABANDONED với giá trị của lần ghi gần nhất (mục 3.12.4) |

## 3.2 Vòng đời Run

### 3.2.1 Khởi tạo (RunLoading)

Thứ tự bắt buộc:

| **Bước** | **Nội dung** |
| --- | --- |
| 1 | Tạo RunConfig. MVP: start_wave = 1, starting_gold = 0, start_mult = 1.0. \[Should] Lấy từ StartSelect: start_wave, starting_gold, StartPack, start_mult, buff đã nạp |
| 2 | Sinh run_seed. Mỗi wave dùng luồng RNG riêng seed = hash(run_seed, wave_index); luồng này dùng cho thành phần wave, lối spawn (mục 3.7.5), thẻ nguyền rủa (mục 3.7.5) và hệ số thưởng Hazard Trial (mục 3.15) |
| 3 | Nạp map arena, đặt Fortress với fortress_max_hp = 1000 × (1 + 0.05 × cấp FORT_HP), HP đầy (FORT-04). Đặt chỉ huy ở chế độ Frontline tại deploy_point. Thời tiết tắt (wave 1-5 không có thời tiết, mục 3.16) |
| 4 | **Trụ có sẵn \[MVP].** Khi start_wave = 1 và profile.flags.tutorial_done = true: đặt một Tháp cung cấp 1 ở slot starter_arrow_slot và một Tháp pháo cấp 1 ở slot starter_cannon_slot (GameConfig, mục 6.3), HP đầy, priority mặc định, invested_gold = 0, cờ is_starter = true (SELL-09). Khi tutorial_done = false: không đặt, tutorial hướng dẫn người chơi xây hai trụ này miễn phí ở đúng hai slot đó (TUT-01, TUT-14). \[Should] Khi start_wave > 1: đặt công trình của StartPack thay cho trụ có sẵn |
| 5 | Áp meta: commander_max_hp = 100 + 10 × cấp CMD_HP, lượng hồi sửa thành emg_repair_heal_pct = 20% + 3% × cấp EMG_REPAIR, gold_pct_meta = 0.04 × cấp GOLD_PCT, tỉ lệ hoàn khi bán theo cấp Hoàn vốn (mục 3.10). Đặt sửa thành về trạng thái khởi đầu: emg_repair_charges = 3 (tối đa emg_repair_charges_max = 3), emg_repair_cd = 0. **Khởi tạo Skill và XP \[MVP]:** xp = 0, commander_level = 0, pending_picks = 0, ô skill trống, stat_stacks rỗng, rerolls_left = rerolls_per_run, reward_rng seed = hash(run_seed, "reward", 0), heal_station_built = false (RWP-06). **Khởi tạo khác:** mithril = 0 (MTH-01), owned_weapons = \[kiếm thường], equipped_weapon = kiếm thường (WPN-02), weapon_durability rỗng, weapon_swap_cd = 0, hazard_used = false (mục 3.15), victory_reached = false (END-11), waves_cleared = start_wave − 1 |
| 6 | \[Should] Nạp các lượt buff đã chọn vào run_buffs_loaded |
| 7 | Ghi run_in_progress = true vào save (FLOW-08) |
| 8 | Vào PREP mở đầu: đếm ngược opening_countdown trước wave start_wave (WAVE-14) |

### 3.2.2 RunState

| **Nhóm** | **Trường** |
| --- | --- |
| Tiến trình | wave_index (wave mới nhất đã bắt đầu spawn), waves_cleared (wave cao nhất đã clear tuần tự, WAVE-20), run_elapsed (RUN-03), run_seed, victory_reached (bool, END-11) |
| Nhịp wave | wave_phase (PREP, COMBAT, BOSS_COMBAT), wave_timer (giây game time còn lại của đồng hồ wave hoặc của đếm ngược hiện tại), wave_elapsed (giây đã chạy của wave mới nhất, dùng cho nút wave kế tiếp, WAVE-16), boss_alive (bool), prep_reward_given (bool, một lần mỗi PREP, WAVE-23) |
| Kinh tế | gold, mithril (MTH-01), prestige_pending |
| Hazard Trial | hazard_used (bool, đặt lại khi một wave mới bắt đầu spawn), hazard_mult (hệ số thưởng của wave hiện tại, rút khi wave bắt đầu), hazard_session khi chỉ huy đang trong phòng: nhóm quân, bản sao chỉ số chỉ huy, máu chỉ huy lúc vào, thưởng đã nhận trong lượt (mục 3.15). Xóa khi rời phòng |
| Vũ khí | owned_weapons (danh sách weapon_id, luôn có kiếm thường), equipped_weapon, weapon_durability (weapon_id -> int, không có kiếm thường), weapon_swap_cd (giây game time còn lại), chain_cd (giây game time còn lại của Chain Lightning, WPN-07) |
| Fortress | fortress_hp, fortress_max_hp (giá trị hiệu dụng, khởi tạo từ RunConfig, tăng được bởi thẻ Bền thành \[Should], SKL-15) |
| Sửa thành | emg_repair_charges (0-3), emg_repair_cd (giây game time còn lại), emg_repair_heal_pct |
| Chỉ huy | commander_hp (float), commander_max_hp (hiệu dụng, gồm HP theo cấp, CMD_HP và thẻ Thể lực), mode, position, skill_cooldowns, heal_phase (IDLE, HOLD, HEALING), heal_hold (float, game time, HLT-20), hiệu ứng trạng thái đang có (mục 3.5.7) |
| Skill và XP \[MVP] | xp (float), commander_level, pending_picks, active_slots[3], passive_slots[3] (mỗi ô {id, level}), stat_stacks (Dictionary), rerolls_left, reward_rng, heal_station_built (bool, RWP-06). Mất khi hết run (RUN-01) |
| Tower | Bảng slot_id (W1-W4 hoặc cell_id của ô grid) -> {state, tower_type, level, hp, target_priority, invested_gold, is_starter, placed_at, used, ruined_type, ruined_level}. placed_at và used dùng cho Thu hồi (mục 3.6.4). ruined_type và ruined_level chỉ có giá trị khi state = RUINED (SLOT-02, SLOT-08). is_starter chỉ đúng với trụ có sẵn còn nguyên (SELL-09) |
| Thống kê run | run_kills (không tính quân bị cull, RWD-03, quân chết theo khi thắng, END-11, và quân trong Hazard Trial), run_commander_kills (số quân chỉ huy kết liễu), run_gold_earned (gold nhận từ quân, boss, Hazard Trial; không tính tiền bán và Thu hồi), run_bosses_defeated, damage_by_tower_type (sát thương tower gây ra, theo loại). Dùng cho RunEnd (mục 3.2.4). Chỉ run_kills và run_bosses_defeated cộng vào profile.stats ở RunEnd (mục 3.12.1); các trường còn lại chỉ dùng trong lượt chơi, không ghi xuống đĩa |
| Wave | spawn_queue, enemies_alive, số quân còn sống theo nhãn wave (WAVE-20), thời điểm spawn cuối của từng wave (WAVE-21), thẻ nguyền rủa theo wave (mục 3.7.5), lối spawn của wave kế (mục 3.7.5) |
| Thời tiết | weather_id hiện tại (mục 3.16) |
| Boss | boss_timer, phase, boss_enraged |
| Buff \[Should] | run_buffs_loaded, active_buff |
| Điều khiển | time_scale, is_paused (dẫn xuất từ pause_requests, TIME-14) |

**RUN-01.** Không trường nào của RunState (kể cả xp, Cấp Chỉ huy, skill đã nhặt, Mithril, vũ khí và độ bền vũ khí) được ghi xuống đĩa giữa Run, trừ run_flag (FLOW-08) và \[Should] kho buff khi kích hoạt (BUF-04). Số lượt sửa thành không được lưu: mỗi run mới (kể cả sau khi khôi phục run gián đoạn) luôn bắt đầu ở 3/3.

**RUN-03.** run_elapsed (giây, float) là tổng game time (TIME-10 loại a: đã nhân time_scale, dừng khi Pause) của cả run, tính từ frame bắt đầu đếm ngược trước wave đầu tiên tới frame run kết thúc. Trừ mọi lúc Pause với bất kỳ lý do nào (TIME-14), kể cả lúc intro boss dừng trận và lúc panel vũ khí mở. Tính cả PREP, đếm ngược, thời gian chỉ huy ở Hazard Trial và thời gian panel thắng mở (trận vẫn chạy). Không tính RunLoading và RunEnd. Tua x2, x3 không làm run_elapsed nhỏ đi vì game time đã nhân time_scale. Dùng cho hạng xếp loại của panel thắng (SCR-23), RunEnd và bảng xếp hạng (LBD-04, LBD-06).

### 3.2.3 Tham số Run

opening_countdown 30 s, wave_clock_extra 30 s, next_wave_min_age 30 s, wave_warning_window 5 s, post_boss_prep 30 s, prep_heal_pct 0.10, prep_tower_heal_pct 0.35, max_alive 70, victory_wave 30 (END-11), victory_panel_time 5 s. Tên tham số và nơi lưu ở mục 6.3 (prep_heal_pct ở CharacterStats, mục 6.4).

### 3.2.4 Kết thúc Run

| **Loại** | **Điều kiện** |
| --- | --- |
| FORTRESS_DESTROYED | fortress_hp <= 0 (kể cả khi chỉ huy đang ở Hazard Trial) |
| COMMANDER_DIED | commander_hp <= 0 ở Frontline trên map chính (Commander mode không thể chết, CMD-10) |
| ABANDONED | Abandon ở Pause, FLOW-04, FLOW-08 |

Hai điều kiện thua cùng frame thì ghi FORTRESS_DESTROYED. Chết trong Hazard Trial không phải COMMANDER_DIED và không kết thúc run: chỉ huy bị đưa ra và trừ máu bên ngoài (mục 3.15).

**Thắng và endless.** Ngoài end_type, mỗi run có run_result:

| **run_result** | **Điều kiện** | **Tổng kết** |
| --- | --- | --- |
| DEFEAT (thua) | Run kết thúc (mọi end_type) khi victory_reached = false, tức chết hoặc bỏ trước khi boss wave victory_wave chết | RunEnd thua (SCR-11) |
| VICTORY (thắng) | Boss của wave victory_wave (mặc định 30) chết. Run không kết thúc: hiện panel thắng tự đóng rồi chơi tiếp endless (END-11) | Panel thắng giữa run (SCR-23) |
| SURVIVED (sống sót) | Run kết thúc khi victory_reached = true, tức chết hoặc bỏ sau khi đã thắng | Panel hết endless (SCR-21): số wave, hạng xếp loại, kỷ lục |

Thắng không cho thêm uy tín hay danh vọng. Bảng xếp hạng vẫn xếp theo waves_cleared nên người sống lâu trong endless xếp trên (LBD-04).

**Trình tự kết thúc:**

1. Chặn input, slow motion 0.2x trong 1.5 s (thời gian thực, chỉ hoạt cảnh, FBK-10).
2. Dừng spawner, hủy toàn bộ quân và projectile (cả trong phòng Hazard Trial nếu chỉ huy đang ở đó).
3. Tính danh vọng:

prestige_gain = floor( prestige_pending × conversion_rate × start_mult )

conversion_rate = 30% cho cả ba loại kết thúc. Uy tín từ quân đã cộng vào prestige_pending ngay khi quân chết, nên không còn phần uy tín của wave đang dở (wave_prestige_buffer đã bỏ).

Phạm vi của start_mult: chỉ nhân vào prestige_gain (bù cho việc bỏ qua các wave đầu). start_mult không ảnh hưởng độ khó wave (scale theo wave_index thật, mục 3.7.6), gold thưởng, đồng hồ wave, đồng hồ boss hay bất kỳ công thức nào khác.

4. Cập nhật save: cộng danh vọng, cộng thống kê run (run_kills, run_bosses_defeated), tăng total_runs thêm 1 vào profile.stats, cập nhật max_wave_cleared và best_by_start, đặt run_in_progress = false, kiểm tra mốc mới mở.
5. Vào RunEnd (SCR-11 nếu run_result = DEFEAT, SCR-21 nếu SURVIVED), chờ người chơi bấm nút, không tự chuyển màn.

**RunEnd hiển thị** (bố cục ở mục 4.1): một panel chung cho thua và hết endless. Thua (tông đỏ): tiêu đề "Thất bại ở wave N", dòng lý do ghi thẳng bằng chữ ("Thành trì đã thất thủ" hoặc "Chỉ huy tử trận"), năm ô số liệu (số wave sống sót, thời gian run_elapsed, hạ gục run_kills, Cấp Chỉ huy, danh vọng nhận được prestige_gain) và ô Mẹo chiến thuật chọn ngẫu nhiên từ một bộ soạn sẵn. Hết endless (tông xanh lá, không tính là thua): tiêu đề "Bạn đã sống sót tới wave N", không có dòng lý do và không có mẹo, hạng xếp loại theo số wave sống sót (A+, S, S+, SS, SSS), ô kỷ lục ("Kỷ lục mới!" kèm wave mới và kỷ lục cũ, hoặc "Kỷ lục hiện tại"), cùng năm ô số liệu. Nút: **Chơi lại** (vào RunLoading, \[Should] vào StartSelect khi đã có), **Cửa hàng**, **Menu chính**.

| **ID** | **Tình huống** | **Xử lý** |
| --- | --- | --- |
| END-01 | Chỉ huy chết đúng frame Fortress sập | Ghi FORTRESS_DESTROYED, xử lý một lần, không cộng danh vọng hai lần. RunState không kết thúc run ngay khi nhận `commander_died` hay tín hiệu Fortress sập: chỉ đánh dấu điều kiện thua, rồi xử lý cuối frame (`call_deferred`). Nếu có cả hai thì ghi FORTRESS_DESTROYED. Sau khi đã chốt, mọi điều kiện thua đến sau bị bỏ qua |
| END-02 | start_wave > 1 | waves_cleared theo số thứ tự tuyệt đối. Kỷ lục lưu riêng theo mốc (best_by_start) |
| END-03 | Chết ở wave 1 với prestige_pending = 0 | prestige_gain = 0, vẫn hiện RunEnd |
| END-04 | Bấm Chơi lại liên tục | Chỉ nhận một lần bấm, khóa nút cho đến khi chuyển màn |
| END-05 | Kết thúc run trong lúc ghi save | Hoàn tất ghi save trước rồi mới chuyển màn |
| END-06 | Đạt mốc mở khóa nhưng đồng thời thua | Mốc vẫn mở (dựa max_wave_cleared đã cập nhật ở bước 4) |
| END-08 | Fortress sập hoặc chỉ huy chết đúng frame boss wave victory_wave chết | Thua đè thắng (WAVE-02): không thắng, run_result = DEFEAT, waves_cleared giữ giá trị trước frame đó |
| END-09 | \[Should] start_wave > 1 | Mốc thắng vẫn theo wave tuyệt đối victory_wave, không trừ các wave đã bỏ qua |
| END-10 | Run kết thúc khi victory_reached = true | run_result = SURVIVED với mọi end_type (kể cả ABANDONED khi bỏ ở Pause). Panel hết endless (SCR-21) ghi "Bạn đã sống sót tới wave N" (N = wave_index lúc kết thúc), hạng xếp loại theo số wave sống sót và ô kỷ lục; không tính là thua. Công thức danh vọng không đổi |
| END-11 | Boss của wave victory_wave chết trên map chính | Một lần mỗi run (không thua cùng frame, END-08): (1) mọi quân địch còn trên map chính chết theo ngay; quân chết theo không rơi vàng, XP, uy tín, Mithril và không tính vào run_kills. (2) Map sạch nên waves_cleared = victory_wave và PREP 30 s sau boss bắt đầu như mọi wave boss (WAVE-19). (3) Đặt victory_reached = true, phát run_victory, mở panel thắng SCR-23. Panel **không dừng game**, không có nút chơi tiếp; tự đóng sau victory_panel_time (5 s, thời gian thực có thể pause) hoặc khi bấm nút bỏ qua, rồi phát victory_continue_requested và run sang endless; wave victory_wave + 1 ra theo đếm ngược bình thường. Chừa chỗ cho một đoạn outro trước khi sang endless, bản đầu để trống. victory_wave nằm trong GameConfig, mặc định 30 |

## 3.3 Wave

### 3.3.1 Pha của wave

Enum pha trong code giữ nguyên (PREP, COMBAT, BOSS_INTRO, BOSS_COMBAT, SUMMARY, REWARD_PICK, HAZARD_TRIAL) để không gãy tham chiếu, nhưng luồng v3.0 dùng PREP, COMBAT, BOSS_INTRO và BOSS_COMBAT (không dùng SUMMARY, REWARD_PICK, HAZARD_TRIAL):

RunLoading -> PREP (đếm ngược opening_countdown trước wave đầu, WAVE-14) -> COMBAT (wave 1)\
COMBAT (wave n) -> COMBAT (wave n + 1): hết đồng hồ wave hoặc bấm nút wave kế tiếp (WAVE-15, WAVE-16), quân cũ còn trên map vẫn đánh tiếp\
COMBAT -> PREP: cả map sạch quân khi đồng hồ wave còn thời gian (WAVE-22). PREP -> COMBAT: hết đồng hồ hoặc bấm nút wave kế tiếp\
COMBAT -> BOSS_INTRO -> BOSS_COMBAT: wave kế là wave boss và bắt đầu spawn; boss xuất hiện thì vào BOSS_INTRO 2 s đóng băng tất cả rồi BOSS_COMBAT (WAVE-18, BOSS-51) -> boss chết: chờ map sạch (kể cả quân wave cũ), rồi PREP sau boss post_boss_prep (30 s) bảo đảm (WAVE-19) -> COMBAT (wave kế)\
Mọi pha -> RUN_END (khi thỏa mục 3.2.4)

- **Không còn SUMMARY và REWARD_PICK trong luồng chính.** Không có màn tổng kết sau wave và không có gì thay thế; vàng, XP, uy tín và Mithril từ quân nhận ngay khi quân chết; ngoài thưởng PREP (WAVE-23) không còn khoản thưởng nào cộng lúc hết wave. Thẻ thưởng chọn bất cứ lúc nào ở đáy màn hình (mục 3.3.6). BOSS_INTRO là state của wave dùng cho luồng và HUD, đồng thời là lý do pause đóng băng tất cả trong suốt state đó (TIME-14).
- **PREP không khóa việc gì.** Pha PREP chỉ đánh dấu khoảng PREP (đếm ngược trước wave đầu, PREP có điều kiện) để phát thưởng PREP và để HUD, dấu hiệu lối spawn, thời tiết biết đang ở đâu. Xây, nâng, bán, Thu hồi, dọn đổ nát, sửa thành, đổi priority làm được ở mọi pha, với điều kiện chung: không Pause và chỉ huy không ở trong Hazard Trial (mục 3.6.1, 3.6.4). Đổi vũ khí và chọn thẻ làm được ở mọi pha khi không Pause, kể cả khi chỉ huy ở Hazard Trial (mục 3.3.6, 3.5.13). Các chỗ trước đây kiểm "đang PREP" đổi sang điều kiện chung này.
- Chỉ huy ở Hazard Trial là trạng thái của chỉ huy (hazard_session, mục 3.15), không đổi pha của wave FSM: trận chính chạy tiếp (WAVE-25).

### 3.3.2 Đồng hồ wave và nút wave kế tiếp

| **Hạng mục** | **Đặc tả** |
| --- | --- |
| Đếm ngược trước wave đầu | opening_countdown (30 s) ngay khi vào Run, là PREP mở đầu: có ngay, không cần điều kiện, không có thưởng PREP. Dùng để đặt trụ đầu tiên. Vàng khởi điểm như mục 3.2.1 (WAVE-14) |
| Đồng hồ wave thường | Độ dài đồng hồ = spawn_duration của wave + wave_clock_extra (30 s), tính từ lúc wave bắt đầu spawn. Theo bảng wave hiện tại spawn_duration từ 15 s (wave 1) tới 29,5 s (wave 30) nên đồng hồ từ 45 s tới 59,5 s; từ wave 31 lấy spawn_duration theo công thức của mục 3.7.6. Hết giờ thì wave kế bắt đầu spawn dù quân cũ còn (WAVE-15) |
| Nút wave kế tiếp | Icon hai kiếm chéo. Wave thường: hiện sau next_wave_min_age (30 s) kể từ khi wave bắt đầu spawn. Wave boss: ẩn suốt wave boss (cả pha hộ tống trước khi boss ra) và khi đang chờ map sạch sau boss, hiện ngay khi PREP sau boss bắt đầu. PREP mở đầu (đếm ngược trước wave đầu): hiện ngay. Bấm thì wave kế spawn ngay, đồng hồ tính lại từ đầu; không thưởng, không giới hạn số lần (WAVE-16) |
| Báo wave sắp ra | wave_warning_window (5 s) cuối trước khi wave kế spawn theo đồng hồ, khối số wave trên HUD nháy nhẹ mỗi giây một lần, không hiện số giây. Mỗi lần sang wave mới (kể cả gọi sớm) nhãn "Wave N / 30" phóng to rồi thu nhỏ một lần (WAVE-17) |
| Không có | Đồng hồ đếm ngược trên HUD, thưởng gọi wave sớm, hệ số gold theo tốc độ dọn wave (clear_mult và mốc Fast, Normal, Slow đã bỏ; par_time chỉ còn là độ dài đồng hồ wave) |

### 3.3.3 Wave boss

| **Hạng mục** | **Đặc tả** |
| --- | --- |
| Đồng hồ | Wave boss không dùng đồng hồ wave. Nhịp của wave boss là đồng hồ Cuồng nộ boss_timer, chạy khi boss xuất hiện (mục 3.8) |
| Spawn | Quân hộ tống spawn trải theo spawn_duration của wave, chỉ ở lối chính (mục 3.7.5). Boss xuất hiện ngay sau khi hộ tống thứ ceil(N/2) đã spawn (N là số hộ tống, không tính boss); hộ tống còn lại spawn tiếp sau boss (WAVE-18) |
| Intro | Boss xuất hiện thì vào BOSS_INTRO: dải tên boss chạy boss_intro_duration (2 s) và cả trận đóng băng suốt 2 s (TIME-14, mục 3.8) |
| Không chồng wave | Wave kế không spawn khi boss còn sống, kể cả khi quân wave cũ còn trên map (WAVE-18) |
| Sau khi boss chết | Chờ map sạch (kể cả quân wave cũ còn sống), rồi vào PREP sau boss post_boss_prep (30 s) bảo đảm, có thưởng PREP. Không có đếm ngược nào chạy ngay lúc boss chết (WAVE-19) |
| Xem trước | Từ wave ngay trước wave boss tới hết wave boss, icon cạnh số wave là đầu lâu đỏ hai sừng (mục 4.1). Thông tin miễn nhiễm của boss hiện dưới thanh máu boss |

### 3.3.4 Clear wave và PREP có điều kiện

| **Hạng mục** | **Đặc tả** |
| --- | --- |
| Nhãn wave | Mỗi quân mang số wave của nó, gắn lúc spawn từ spawn_queue (cùng chỗ gắn thẻ nguyền rủa). Quân trong phòng Hazard Trial không mang nhãn vì không thuộc wave nào (WAVE-20) |
| Clear tuần tự | Wave N chỉ clear khi mọi quân của wave 1 đến N đều đã chết. waves_cleared là wave cao nhất đã clear, luôn liên tục (WAVE-20) |
| Quân lẻ | Thang marker 60 s, FRENZY 240 s, cull 300 s tính riêng cho từng wave từ lần spawn cuối của wave đó. Quân bị cull tính như đã chết cho việc clear, không tính vào số kill (WAVE-21) |
| PREP có điều kiện | Khi cả map sạch quân mà wave kế chưa spawn, phần thời gian còn lại của đồng hồ là PREP, kể cả khi chỉ còn 1 s. Wave clear khi wave kế đã có quân trên map thì không có PREP (WAVE-22) |
| Thưởng PREP | Nhận một lần khi PREP có điều kiện bắt đầu: chỉ huy hồi prep_heal_pct (10%) máu tối đa ở cả hai chế độ; mọi trụ hồi prep_tower_heal_pct (35%) máu tối đa (Trạm hồi phục vẫn không tự hồi, HLT-21); uy tín hoàn thành wave (2 + floor(w/5)) của wave cao nhất vừa clear. Đếm ngược trước wave đầu không có thưởng (WAVE-23) |
| Không gắn với PREP | Thẻ lên cấp, vàng và XP khi giết quân, uy tín từ quân (cộng ngay khi giết), Mithril rơi, ghi save (FLOW-08) |
| Quân tồn đọng | Khi wave mới spawn mà quân của wave cũ còn sống, quân cũ có viền theo độ cũ: vàng (cũ hơn một wave), cam (hai wave), đỏ (ba wave trở lên) (WAVE-24) |
| Trần quân sống | max_alive (70) giữ cứng; quá trần thì quân mới xếp hàng chờ trong spawn_queue (WAVE-01) |

### 3.3.5 Edge case của wave

| **ID** | **Tình huống** | **Xử lý** |
| --- | --- | --- |
| WAVE-01 | Spawn vượt max_alive (70) | Quân dư chờ trong spawn\_queue, spawn tiếp khi số quân sống giảm dưới max_alive. Áp chung cho mọi wave đang spawn; wave kế spawn khi wave trước còn chờ trong queue thì quân xếp tiếp theo thứ tự wave |
| WAVE-02 | Fortress sập cùng frame quân cuối của một wave chết | Thua đè thắng: kết thúc run, wave đó không tính vào waves_cleared, không phát thưởng PREP. Vàng, XP của quân đã chết trước đó vẫn giữ |
| WAVE-03 | Quân kẹt | Theo thang xử lý kẹt NAV-01 đến NAV-09: sửa nhẹ trước, không xóa quân ngay. \[Should] NAV-07, NAV-10, NAV-11 |
| WAVE-04 | Quân rơi ngoài map | Theo NAV-04 |
| WAVE-06 | Tua x3 rồi Fortress tụt nhanh | Không tự giảm tốc (giữ quyền kiểm soát); HUD báo bằng viền đỏ phập phồng của thanh HP Thành khi dưới 25% |
| WAVE-08 | Wave có 0 quân (lỗi bảng) | Ép tối thiểu 1 Grunt, ghi cảnh báo |
| WAVE-10 | Pause lúc wave chuyển pha | Chuyển pha theo game time, không mất sự kiện. Đồng hồ wave, đếm ngược và nút wave kế tiếp đứng yên khi Pause và khi intro boss đóng băng trận |
| WAVE-14 | Vào Run | Vào PREP mở đầu, đếm ngược opening_countdown (30 s game time) trước wave start_wave. Không có thưởng PREP. Nút wave kế tiếp hiện ngay: bấm thì wave đầu spawn sớm. Hết giờ thì wave đầu spawn. Tutorial có thể giữ đếm ngược theo luật của mục 4.7 |
| WAVE-15 | Đồng hồ wave thường | Khi một wave thường bắt đầu spawn, wave_timer = spawn_duration + wave_clock_extra (30 s, GameConfig). Đồng hồ chạy bằng game time cả khi đang COMBAT lẫn PREP. Hết giờ thì wave kế bắt đầu spawn, bất kể quân của các wave trước còn bao nhiêu. Nếu wave kế là wave boss thì áp WAVE-18 |
| WAVE-16 | Nút wave kế tiếp | Wave thường: nút hiện khi wave_elapsed ≥ next_wave_min_age (30 s). Wave boss: ẩn suốt wave boss (cả pha hộ tống trước khi boss ra) và khi đang chờ map sạch sau boss, hiện ngay khi PREP sau boss bắt đầu (dùng được trong 30 s PREP đó). PREP mở đầu (đếm ngược trước wave đầu): hiện ngay. Bấm thì phát next_wave_requested, wave kế spawn ngay, đồng hồ tính lại từ đầu theo wave mới; không có thưởng, không giới hạn số lần bấm; toast vàng "Wave kế tiếp đã được gọi" (mục 4.3). Bấm trong lúc PREP thì PREP kết thúc, thưởng PREP đã nhận vẫn giữ. Gọi sớm cũng mở lại Hazard Trial cho wave mới (mục 3.15). Nút xám kèm lý do khi đang Pause, khi có hộp thoại đang mở, khi tutorial chặn (mục 4.7). Bấm đúng frame đồng hồ hết giờ thì chỉ một wave spawn |
| WAVE-17 | Báo wave sắp ra | Trong wave_warning_window (5 s) cuối của đồng hồ wave thường (kể cả lúc PREP), của đếm ngược trước wave đầu và của PREP sau boss, khối số wave nháy mỗi giây một lần (5 nhịp), không hiện số giây. Gọi wave sớm thì wave ra ngay, không có nhịp báo. Mỗi lần sang wave mới (kể cả gọi sớm), nhãn "Wave N / 30" phóng to rồi thu nhỏ về cỡ cũ một lần. HUD không có đồng hồ đếm ngược |
| WAVE-18 | Wave boss | Không dùng đồng hồ wave. Quân hộ tống spawn trải theo spawn_duration của wave. Boss xuất hiện ở BossSpawnPoint ngay sau khi hộ tống thứ ceil(N/2) đã spawn (N là số hộ tống, không tính boss), rồi vào BOSS_INTRO: intro boss chạy 2 s và đóng băng tất cả (TIME-14). Từ lúc wave boss bắt đầu spawn tới khi boss chết và map sạch: không wave nào khác spawn, nút wave kế tiếp ẩn (BOSS-53). Cuồng nộ (ENR-01) không làm wave kế ra sớm và không kết thúc gì (ENR-06). Boss trong phòng Hazard Trial không chịu luật này (mục 3.15) |
| WAVE-19 | Boss chết | Không có đếm ngược nào chạy ngay lúc boss chết. Chờ map sạch (kể cả hộ tống còn lại và quân wave cũ), rồi vào PREP sau boss post_boss_prep (30 s game time) bảo đảm, có thưởng PREP như WAVE-23; nút wave kế tiếp hiện ngay khi PREP đó bắt đầu. Map đã sạch lúc boss chết thì PREP bắt đầu ngay. Hết 30 s PREP thì wave kế spawn. Ghi save lúc boss chết (FLOW-08). Ở wave victory_wave áp thêm END-11 |
| WAVE-20 | Nhãn wave và clear tuần tự | Mỗi quân mang nhãn wave lúc spawn (quân Hazard Trial không có nhãn). RunState đếm quân còn sống theo nhãn. Wave N clear khi số quân còn sống và còn chờ spawn của mọi wave 1..N đều bằng 0; khi đó phát wave_cleared(N) theo thứ tự tăng dần, một lần mỗi wave, và waves_cleared = N. Còn quân wave 1 thì wave 2 chưa clear được dù quân wave 2 đã chết hết. Quân bị cull hoặc chết theo khi thắng tính như đã chết |
| WAVE-21 | Còn quân lẻ | Tính riêng cho từng wave từ lần spawn cuối của wave đó: 60 s marker định vị (EN-01), 240 s FRENZY (EN-02), 300 s cull mọi quân còn lại của wave đó không phải boss (NAV-13). Quân bị cull không thưởng và không tính vào run_kills nhưng tính như đã chết cho việc clear |
| WAVE-22 | PREP có điều kiện | Khi enemies_alive = 0 và spawn_queue rỗng trên map chính trong lúc đồng hồ wave còn thời gian > 0, pha chuyển sang PREP cho phần thời gian còn lại, kể cả khi chỉ còn 1 s, phát prep_started. Sau boss: khi map sạch (kể cả quân wave cũ) thì PREP sau boss 30 s bắt đầu (WAVE-19). Quân trong phòng Hazard Trial không tính. Wave clear khi wave kế đã có quân trên map thì không có PREP. PREP kết thúc khi hết giờ hoặc bấm nút wave kế tiếp |
| WAVE-23 | Thưởng PREP | Một lần mỗi PREP có điều kiện, ngay khi PREP bắt đầu: (1) chỉ huy hồi prep_heal_pct × commander_max_hp (10%), không vượt max, cả hai chế độ, kể cả khi đang ở Hazard Trial (hồi vào máu bên ngoài); (2) mọi tower không RUINED hồi prep_tower_heal_pct × max HP (35%), không vượt max, trừ Trạm hồi phục (HLT-21); (3) cộng uy tín hoàn thành wave (2 + floor(w/5)) với w là wave cao nhất vừa clear. Wave clear mà không có PREP thì không có khoản uy tín này. Đếm ngược trước wave đầu không có thưởng |
| WAVE-24 | Quân tồn đọng | Khi một wave mới bắt đầu spawn, mọi quân còn sống có nhãn wave nhỏ hơn được vẽ viền theo độ cũ = (wave mới nhất − nhãn): 1 vàng, 2 cam, ≥ 3 đỏ; độ cũ cập nhật mỗi lần có wave mới. Ví dụ wave 3 spawn khi còn quân wave 1 và 2 thì quân wave 2 viền vàng, quân wave 1 viền cam. Viền chỉ dùng cho việc này; quân mang thẻ nguyền rủa dùng hào quang hoặc icon (mục 3.7.5), một quân có thể có cả hai. Boss không có viền. Màu đặt trong `art/materials/` và ghi vào `art/palette.md`; hiệu ứng giữ từ 50 fps trở lên với 70 quân |
| WAVE-25 | Chỉ huy ở Hazard Trial | Trận chính chạy tiếp: đồng hồ wave, spawn, quân, tower, nút wave kế tiếp, PREP và thưởng PREP vẫn chạy như khi chỉ huy ở ngoài. Thành vỡ trong lúc chỉ huy ở phòng thì thua như thường (mục 3.15) |

### 3.3.6 Thẻ thưởng (3 chọn 1) \[MVP]

Mỗi lần lên Cấp Chỉ huy cho một lượt chọn (pending_picks, XP-04). Khi có lượt chờ, ba lá bài nhô lên ở giữa đáy màn hình, trên HUD; người chơi chọn bằng chuột lúc nào cũng được, game không dừng. Màn hình là HUD-35, bố cục lá bài ở mục 4.1. Tên enum REWARD_PICK giữ trong code nhưng không còn là pha của wave.

| **ID** | **Đặc tả** | **Tag** |
| --- | --- | --- |
| RWP-02 | Mỗi lượt hiển thị tối đa 3 thẻ, không trùng nhau. Loại thẻ: skill chủ động, skill bị động, stat. \[Should] thẻ merge | MVP |
| RWP-03 | **Reroll**: đổi cả 3 thẻ, không tốn lượt chọn, `rerolls_left` khởi đầu 1 mỗi run (SKL-08). Hết thì nút xám. Cắt khỏi MVP ở v1.9: MVP không có nút Reroll và rerolls_left = 0 | SHOULD |
| RWP-05 | RNG riêng seed = hash(run_seed, "reward", số lượt đã dùng) để test và replay tái hiện được | MVP |
| RWP-06 | Pool rỗng (mọi ô đầy, mọi skill và stat max) thì không hiện lá bài và lượt chờ bị bỏ, XP vẫn tăng, Cấp Chỉ huy vẫn tăng đến trần (vì gating FRT-03). Pool chỉ có 1-2 thẻ thì hiện đúng 1-2 lá. Không có thẻ gold, thẻ hồi HP. **Lọc thẻ Trạm hồi phục (SKL-26):** chỉ vào pool khi heal_station_built = true (đã xây ít nhất một Trạm hồi phục trong run, cờ không tắt khi trạm bị phá hay bị bán). Chưa xây thì thẻ không hiện và pool tính như thiếu một thẻ bị động | MVP |
| RWP-07 | Trọng số khởi điểm (chỉnh qua GameConfig, mục 6.3): skill đã có chưa max 40, skill mới (khi loại đó còn ô trống) 30, stat chưa đủ stat_max_stacks 20. Skill đã max không bao giờ hiện lại | MVP |
| RWP-09 | \[Should] Thẻ merge (SKL-20..22), skill hiếm ở lượt boss (BRW-03), Reroll mua thêm (REROLL_PLUS) | SHOULD |
| RWP-10 | **Hiện lá bài.** Khi pending_picks > 0 và pool không rỗng, sinh một lượt 3 thẻ và hiện 3 lá ở giữa đáy màn hình: lá nhô lên khoảng nửa lá từ mép dưới, úp rồi lật lần lượt. Game không dừng, không thêm lý do pause. Lượt sinh ra ở bất kỳ đâu (kể cả XP nhận trong Hazard Trial, XP-08) đều hiện theo cách này. Nhiều lượt chờ thì chọn lần lượt: RewardOfferGenerator chỉ sinh lượt kế sau khi lượt trước đã phát reward_picked và RunSkillState đã cập nhật, rồi bộ 3 lá kế nhô lên ngay. Không hiện số lượt chờ trên HUD. Hết lượt thì cả 3 lá trượt xuống ẩn đi | MVP |
| RWP-11 | **Chọn bằng chuột.** Rê chuột vào lá thì lá nâng lên hết cỡ để đọc tên và mô tả ngắn; click để chọn. Phím 1-2-3 không chọn thẻ (đã dùng cho skill). Thẻ chủ động bay vào đúng ô skill tương ứng (lá ghi "Chủ động · ô N"), thẻ bị động và thẻ stat bay vào avatar; hai lá còn lại rút xuống. Lá luôn vẽ trước thanh máu boss. Ở góc nhìn thứ ba, giữ hoặc bấm ALT để hiện con trỏ (mục 4.2). Mô tả chi tiết của kỹ năng đang giữ xem ở tab Kỹ năng của bảng nhân vật (phím V) | MVP |
| RWP-12 | **Không có Bỏ qua.** Không có nút bỏ lượt chọn. Lượt chờ giữ tới khi người chơi chọn, không giới hạn thời gian, kể cả qua nhiều wave. Gợi ý merge giữ như RWP-09. Reroll theo RWP-03: \[Should], MVP không có nút Reroll | MVP |
| RWP-13 | **Pause và Hazard Trial.** Khi Pause, lá bài chỉ đọc: không chọn, không Reroll (TIME-13). Esc chỉ mở Pause, không đóng lá bài. Lá bài vẫn hiện và chọn được khi chỉ huy ở Hazard Trial. Chọn đúng frame lượt đó đã được xử lý thì lần click sau bị bỏ | MVP |

Cài đặt: RewardOfferGenerator là hàm thuần nhận RunSkillState, danh sách SkillData và RNG, trả 3 thẻ; test bằng GUT, không đụng scene. Chọn thẻ phát `reward_picked` (EVB-29), StatBlock tính lại ngay (SKL-15).

## 3.4 Điều khiển thời gian

| **ID** | **Đặc tả** |
| --- | --- |
| TIME-01 | time_scale có ba mức x1, x2, x3, chọn bằng nút trên HUD (TIME-09, HUD-14), không có phím tắt. Pause là trạng thái riêng, không phải time_scale = 0 |
| TIME-02 | Pause được ở mọi pha của Run (PREP, COMBAT, BOSS_COMBAT), cả khi chỉ huy ở Hazard Trial và trong lúc intro boss. Khi pause mọi timer gameplay dừng (đồng hồ wave, đếm ngược, boss_timer, hồi chiêu, cửa sổ Thu hồi, đồng hồ quân lẻ), UI vẫn chạy. Đồng hồ đóng của panel thắng (thời gian thực có thể pause) cũng dừng khi Pause |
| TIME-04 | Tween, Timer, particle, animation gameplay chạy theo time_scale. Animation UI bỏ qua time scale |
| TIME-05 | Âm thanh không đổi tốc độ và pitch khi tua. Giảm tải bằng giới hạn tần suất SFX (AUD-01, AUD-03) |
| TIME-06 | Giới hạn max_physics_steps_per_frame (Project Setting của Godot, mặc định 8, mục 6.3). FPS dưới 30 liên tục 3 s ở x3 thì tự hạ về x2, không hiện thông báo. Hạ time scale trước khi đụng tới logic AI hay tần suất quét |
| TIME-07 | Cooldown kỹ năng, cooldown đổi chế độ, hồi chiêu sửa thành, hồi chiêu đổi vũ khí, đồng hồ wave, đếm ngược trước wave đầu và sau boss, next_wave_min_age, cửa sổ Thu hồi, đồng hồ quân lẻ, đồng hồ boss, thời lượng hiệu ứng trạng thái đều tính bằng game time |
| TIME-09 | Nút tốc độ chuyển đến mức kế tiếp theo HUD-14. Khi Pause, TimeManager từ chối thay đổi tốc độ. |
| TIME-10 \[MVP] | **Ba loại đồng hồ** do TimeManager cung cấp: (a) game time, đã nhân time_scale và dừng khi Pause, cho mọi timer gameplay (TIME-07, CHAR-05), gồm heal_hold_time và nhịp hút máu của Trạm hồi phục (HLT-20, HLT-06); (b) **thời gian thực có thể pause** (không nhân time_scale, dừng khi Pause do lý do khác), cho đồng hồ của intro boss (boss_intro_duration), đồng hồ đóng của panel thắng (victory_panel_time), hiệu ứng rút bộ bài wave; (c) **thời gian thực thuần**, không dừng khi Pause, cho animation UI, toast, chuyển camera 0.5 s và dịch camera bằng phím, kể cả khi Pause (MSE-08, CAM-03), retarget_delay 0.3 s (CMD-01), crossfade nhạc. Mọi timer mới phải khai báo thuộc loại nào |
| TIME-12 | Mức tốc độ chọn được giữ suốt run qua các wave và qua PREP. Vào BOSS_INTRO thì TimeManager nhớ mức đang chọn và về x1 (nút tua hiển thị >); hết intro tự trả lại đúng mức đã nhớ (x2 hoặc x3). Không còn khóa x1 theo đồng hồ boss: BOSS_COMBAT cho tua x2/x3 bình thường |
| TIME-13 | Không dùng Pause để né cooldown hay tối ưu quyết định. Ở mọi pha (kể cả PREP) và cả trong Hazard Trial, khi Pause mọi panel chỉ đọc: không xây, nâng, bán, Thu hồi, sửa thành, đổi vũ khí, sửa vũ khí, đổi priority, chọn thẻ, đổi chế độ, dùng skill, gọi wave kế tiếp. Ngoại lệ: khi chỉ có lý do WEAPON_PICK (không có USER, không có BOSS_INTRO), panel vũ khí vẫn cho trang bị và sửa vũ khí theo mục 3.5.13 |
| TIME-14 \[MVP] | **Pause theo tập lý do:** TimeManager giữ tập `pause_requests` với các lý do `USER` (Esc, nút Pause, mất focus cửa sổ vì INP-08 mở menu Pause), `WEAPON_PICK` (panel vũ khí đang mở, do người chơi tự mở, PNL-21) và `BOSS_INTRO` (intro boss). `is_paused = pause_requests không rỗng`. Thêm hoặc bỏ một lý do không ảnh hưởng lý do khác (Esc trong intro thêm `USER`; intro hết thì bỏ `BOSS_INTRO`, game vẫn dừng vì còn `USER`). Không còn các lý do `REWARD_PICK`, `STRUCTURE_CONFIRM` và `VICTORY`: thẻ thưởng, hộp xác nhận bán và Thu hồi, panel thắng đều không dừng game. **Intro boss:** khi boss xuất hiện trên map chính, wave vào state BOSS_INTRO và TimeManager thêm lý do `BOSS_INTRO` trong suốt boss_intro_duration (2 s), rồi bỏ để mọi thứ chạy lại cùng lúc và wave vào BOSS_COMBAT; state dùng cho luồng và HUD, lý do pause dùng để đóng băng. Đồng hồ intro chạy theo thời gian thực nên dừng khi có thêm lý do `USER`; dải tên chạy ở chế độ process vẫn chạy khi cây đang pause. Trong lúc đó chỉ huy (chặn cả input gameplay), tower, quân, boss, mọi đồng hồ gameplay và phòng Hazard Trial (nếu chỉ huy đang ở đó) đều đứng; Esc vẫn mở menu Pause; không bỏ qua được. `pause_changed` (EVB-19) chỉ phát khi `is_paused` thực sự đổi. Lấy lại focus không tự bỏ `USER` (INP-08). Đổi time_scale khi đang Pause bị từ chối (TIME-09) |

Kiểm tra mọi hệ thống (projectile, DoT, đồng hồ wave, đồng hồ boss, hồi chiêu) đúng ở x1/x2/x3 là hạng mục nghiệm thu bắt buộc.

## 3.5 Nhân vật chỉ huy

Chỉ huy là một thực thể duy nhất với hai chế độ. Camera, HP và hệ thống damage dùng chung, chỉ khác input map, UI và luật nhận sát thương. Từ v3.0 mọi hành động của chỉ huy (xây, nâng, bán, sửa thành, đổi và sửa vũ khí, chọn thẻ thưởng) làm được ngay trong trận; không còn hành động nào bị khóa riêng ở PREP (mục 3.3).

### 3.5.1 Chỉ số (CharacterStats)

| **Tham số** | **Giá trị** | **Ghi chú** |
| --- | --- | --- |
| commander_max_hp | 100 | HP gốc cấp 0, cộng CMD_HP (+10 mỗi cấp) và Thể lực |
| move_speed | 6 m/s |  |
| armor_pct | 0% | 0% gốc. Nguồn cộng duy nhất ở MVP: passive Armored (SKL-14). Trần 75% (APL-03) |
| sword_damage | 20 | Đòn 1 và 2. Đòn 3 nhân 1.5. damage_type = SLASH |
| sword_range | 2.2 m | Hình quạt 120 độ |
| sword_max_targets* | 3 | Số mục tiêu tối đa trúng một đòn đánh thường (CMB-09) |
| skill_sword_wave_speed* | 20 m/s | Tốc độ bay của Sword Wave (SKL-11, bảng 3.5.12.1) |
| skill_firebomb_cast_range* | 10 m | Tầm ném tối đa của Firebomb (SKL-12, bảng 3.5.12.1) |
| attack_interval | 0.45 s | Tính cả recovery |
| dodge_distance | 4 m |  |
| dodge_iframe | 0.3 s |  |
| dodge_cooldown | 1.5 s |  |
| skill_cooldown | 12 s | Battle Cry |
| mode_switch_cooldown | 5 s | Cả hai chiều |
| prep_heal_pct | 10% | Thưởng PREP: hồi một lần khi PREP có điều kiện bắt đầu (mục 3.3), áp cho cả hai chế độ (hạ từ 35% ở v2.0) |
| commander_regen_pct_per_sec | \[ĐÃ XÓA v1.9] | Commander mode không còn regen (mục 3.5.7). Chỉ huy ở chế độ này bất khả xâm phạm nên HP không đổi |
| heal_hold_time* | 1.0 s | Game time. Thời gian giữ E để được phép hồi (HLT-20) |
| combo_window* | 0.35 s | 3.5.2, 3.5.3. Cửa sổ nối đòn, mở ngay khi hết attack_interval. `combo_reset_time` đã bỏ ở v1.8 (CHAR-07) |
| combo_hit3_knockback* | 1.5 m | 3.5.3 |
| input_buffer_time* | 0.15 s | CHAR-04 |
| skill_animation_time* | 0.5 s | 3.5.2 |
| battle_cry_radius* / battle_cry_duration* / battle_cry_damage_mult* | 6 m / 4 s / 0.7 | 3.5.3, 3.5.7 |
| recall_time_in_zone* / recall_time_outside* | 0.6 s / 3 s | 3.5.5 |
| deploy_invuln_time* | 0.6 s | 3.5.2 |
| deploy_point_search_radius* | 4 m | MODE-02 |
| deploy_clear_radius* | 0.8 m | MODE-02. Bán kính trống quanh điểm hạ |
| deploy_shockwave_radius* | 3 m | 3.5.5. Bán kính shockwave khi Deploy |
| deploy_shockwave_distance* | 2 m | 3.5.5. Quãng đẩy lùi, gây STAGGER (AI-04), Brute và boss miễn |
| fall_damage_pct* | 0.15 | DEAD-06, sát thương TRUE, HP tối thiểu 1 |
| commander_low_hp_warning_pct* | 25% | HUD-27, DEAD-07 |
| commander_slow_pct* / commander_slow_max_duration* | 0.40 / 3 s | CMB-13. Slow lên chỉ huy (v3.0) |
| max_stun_duration* / stun_immunity_duration* | 1.5 s / 3 s | CMB-14 |

*Hiệu ứng trạng thái của chỉ huy ở v3.0 (3.5.7): Slow −40% trong tối đa 3 s và Stun tối đa 1.5 s rồi miễn 3 s là \[MVP]. Weaken (−25% sát thương gây ra, tối đa 5 s) chỉ có nguồn là Debuffer nên chưa làm ở v3.0, giữ \[Should] cùng Debuffer.*

Mọi chỉ số chỉ huy đọc qua StatBlock (add, mul). Skill bị động, thẻ stat và hiệu ứng vũ khí (Rampage, Swift, tầm đánh của vũ khí) ghi vào StatBlock, không sửa CharacterStats (SKL-15, WPN-09, WPN-10).

Từ v2.0, các giá trị trong bảng trên là khởi điểm; CharacterStats được sinh từ sheet nhân vật của bảng cân bằng (mục 6.10). sword_damage là sát thương cơ bản dùng để tính sát thương hiệu ứng vũ khí (WPN-04). sword_range nhân với range_mult của vũ khí đang trang bị.

### 3.5.2 State machine

Frontline:  Idle <-> Move -> Attack(combo 1-2-3) -> Idle\
Move/Idle -> Dodge -> Idle\
Move/Idle -> Skill -> Idle\
Any -> Stunned -> Idle\
Idle/Move -> Recalling -> Arriving -> Commanding\
Idle -> HealHold -> Healing -> Idle (heal_channel, HLT-20, HLT-04, HLT-05)\
Commander:  Commanding -> Deploying -> Idle (Frontline)\
Any -> Dead

| **State** | **Cho phép** | **Ngắt bởi** |
| --- | --- | --- |
| Idle, Move | Mọi hành động Frontline trong trận (kể cả khoảng PREP có điều kiện và đếm ngược trước wave 1) và trong HAZARD_TRIAL. Không hành động khi trận dừng (Pause, intro boss, mục 3.3) |  |
| Attack | Đòn kế trong cửa sổ combo 0.35 s. Dodge hủy được recovery. | Stun |
| Dodge | Bất tử dodge_iframe, xuyên qua quân địch | Không ngắt được |
| Skill | Battle Cry: animation 0.5 s, khóa di chuyển. **Skill chủ động (SKL-xx): theo từng skill, mặc định hủy được recovery đòn kiếm như Dodge, không khóa di chuyển** | Stun (mất cooldown) |
| Stunned | Không hành động | Hết thời gian |
| Recalling | Đứng yên, channel về thành | Nhận sát thương, di chuyển, Dodge |
| HealHold | Đứng yên, giữ E đủ heal_hold_time cạnh một Trạm hồi phục còn kho (HLT-20) | Mọi hành động và mọi sát thương (HLT-04), nhả E |
| Healing | Đứng yên, hồi máu từ Trạm hồi phục (HLT-05, HLT-06) | Mọi hành động và mọi sát thương (HLT-04), đầy máu, hết kho |
| Deploying | Bất tử 0.6 s, không tấn công | Không ngắt được |
| Commanding | Các lệnh Commander. Bất khả xâm phạm (CMD-10) | Chuyển chế độ |

### 3.5.3 Frontline

- **Di chuyển:** WASD theo trục màn hình khi camera ở góc trên xuống; trong HAZARD_TRIAL và khi góc nhìn thứ ba đang bật theo trục camera (CAM-17, CAM-20). Chuẩn hóa vector chéo. Chỉ huy Frontline di chuyển được suốt trận, kể cả khoảng PREP có điều kiện.
- **Aim:** khi góc nhìn thứ ba tắt, raycast chuột xuống mặt phẳng ngang tại chân chỉ huy (MSE-01); ray không trúng thì giữ hướng cũ. Trong Hazard Trial và khi góc nhìn thứ ba đang bật, hướng đánh theo camera và điểm ngắm theo tâm màn hình (CAM-17, CAM-18, CAM-20); mặt chỉ huy theo hướng di chuyển, chỉ quay về hướng ngắm khi đánh hoặc tung skill.
- **Đánh thường:** combo 3 đòn, đòn 3 có knockback nhẹ 1.5 m (Brute và boss miễn). Nối đòn theo CHAR-07: không bấm trong combo_window thì combo về đòn 1. Mỗi đòn trúng tối đa sword_max_targets mục tiêu (CMB-09). Tầm và hiệu ứng theo vũ khí đang trang bị (mục 3.5.13).
- **Dodge:** theo hướng di chuyển. Đứng yên thì lùi về sau hướng aim.
- **Battle Cry (Q):** taunt mọi quân trong bán kính 6 m trong 4 s, chỉ huy nhận -30% sát thương trong thời gian đó. Cooldown 12 s. Dùng để tank và kéo aggro.
- **Hồi máu tại Trạm hồi phục (E):** giữ E đủ heal_hold_time khi đứng yên cạnh một Trạm hồi phục, rồi hồi liên tục đến khi có hành động khác hoặc đầy máu (mục 3.6.6).
- **Thao tác slot và tháp:** chạy tới slot rồi giữ phím để mở vòng chọn (Xây, Nâng cấp, Bán, Thu hồi). Ở Frontline không thao tác từ xa bằng click (mục 3.6.4, CMD-14).
- **Đổi vũ khí (F):** bấm F đổi sang vũ khí kế tiếp, giữ F mở vòng chọn vũ khí (WPN-20).
- **Sửa thành (R):** dùng được khi đứng trong vùng gần thành và đủ các điều kiện khác (CMD-11, CMD-12).

| **ID** | **Luật chiến đấu** |
| --- | --- |
| CMB-01 | Mỗi đòn gây sát thương một lần cho mỗi mục tiêu, và tối đa sword_max_targets mục tiêu (CMB-09) |
| CMB-02 | Hitbox chỉ hoạt động ở khung active của animation |
| CMB-03 | Đòn đang wind-up không hủy được bằng di chuyển, chỉ bằng Dodge |
| CMB-04 | Chỉ huy bị knockback bởi Brute và boss. Dodge và Deploying miễn knockback |
| CMB-05 | Không friendly fire từ tower của mình. Sát thương AoE của quân địch và boss thì có |
| CMB-06 | Dodge xuyên thân quân địch, không xuyên Barricade, tower, tường |
| CMB-07 | Va chạm mềm với quân địch. Bị vây kín thì Dodge là đường thoát |
| CMB-09 | Giới hạn cleave: đòn đánh thường quét hình quạt 120 độ, tầm sword_range 2.2 m, chỉ trúng tối đa sword_max_targets (3) mục tiêu. Chọn theo thứ tự: khoảng cách tới chỉ huy gần hơn, rồi góc lệch so với hướng aim nhỏ hơn, rồi entity_id nhỏ hơn (kết quả xác định, không phụ thuộc thứ tự va chạm của engine). Danh sách mục tiêu chốt một lần ở khung active (CMB-02). Knockback của đòn 3 chỉ áp lên các mục tiêu đã trúng. Battle Cry không gây sát thương nên không chịu giới hạn này |
| CMB-10 \[MVP] | Sát thương từ skill chủ động của chỉ huy (gồm vùng cháy gây sát thương theo tick) đều tính là sát thương chỉ huy cho cờ hit_by_commander (XP-03), và là đòn của Hero khi xét đòn kết liễu (FRT-07). Mỗi skill khai báo damage_type và source = commander. Skill không chịu giới hạn sword_max_targets |
| CMB-11 \[MVP] | **Cooldown theo game time.** Cooldown của Dodge, Battle Cry, skill chủ động, đổi vũ khí (WPN-19) và sửa thành chạy theo game time suốt trận, kể cả khoảng PREP có điều kiện và lúc chọn thẻ thưởng (chọn thẻ không dừng trận, mục 3.3.6). Cooldown chỉ dừng khi trận dừng: Pause và intro boss (mục 3.3, mục 3.4). Lên cấp một skill đang hồi thì cooldown còn lại giữ nguyên và kẹp xuống tối đa cooldown mới (remaining <= total) |

### 3.5.4 Commander mode

- Đứng cố định tại command_post (Marker3D trên tường). Không di chuyển, không tấn công, không dùng skill chủ động (SKL-06).
- Camera vẫn là một Camera3D, chuyển sang khung overview và dịch được bằng WASD trong giới hạn camera_bounds (CAM-01, CAM-03).
- **Bất khả xâm phạm:** damage_taken = 0. Ở Commander mode chỉ huy không nhận sát thương và không thể bị nhắm bởi bất kỳ nguồn nào, kể cả AoE và đạn đang bay (CMD-10).
- Không có regen và không dùng được Trạm hồi phục: HP chỉ huy ở chế độ này không đổi vì bất khả xâm phạm (CMD-10, mục 3.5.7).
- command_post cách slot gần nhất (kể cả ô grid) tối thiểu 3 m (BOSS-08, GRID-03). Trên arena command_post nằm ngoài vùng gần thành (cách tâm return_zone khoảng 7.5 m theo phương ngang), nên chế độ Commander được tính là gần thành riêng (CMD-12).
- **Thao tác bằng click:** click thẳng vào tháp hoặc slot (camera góc trên xuống) để mở panel của thứ đó ở dock bên phải: panel Xây cho slot trống hoặc slot đổ nát, panel Tháp cho tháp (mục 3.6.4, mục 4.1.4). Không dùng vòng chọn ở chế độ này.

| **ID** | **Lệnh và luật** |
| --- | --- |
| CMD-01 | Chỉnh target priority. \[MVP] 2 lựa chọn: First, Nearest. \[Should] Highest HP, Lowest HP, Flying, Boss và nút "Áp dụng cho mọi tower cùng loại". retarget_delay 0.3 s. Chỉ đổi được ở Commander mode (nút ưu tiên trong panel Tháp; vòng chọn ở Frontline không có ô ưu tiên) và theo thời gian thực, không đổi được khi Pause (CMD-04) |
| CMD-03 | \[Could] Skill tower, spell scroll, tối đa 1 spell |
| CMD-04 | Trong trận, đổi priority chỉ thực hiện được khi game chạy, chịu retarget_delay 0.3 s. Panel mở khi Pause thì chỉ đọc (TIME-13, PNL-20). \[MVP] 2 priority |
| CMD-06 | Tower bị phá thì priority của slot reset mặc định khi xây lại |
| CMD-10 | **Bất khả xâm phạm ở Commander mode:** từ frame vào Arriving đến hết Commanding, chỉ huy không thể bị nhắm và không nhận sát thương từ bất kỳ nguồn nào (đạn, AoE, telegraph). Đạn và vùng nổ đang tác dụng lên vị trí chỉ huy bị vô hiệu, không gây knockback hay hiệu ứng trạng thái. Cái giá của chế độ này (v1.8, sửa v3.0): không gây sát thương nên không có đòn kết liễu của Hero (mọi quân chết chỉ cho vàng theo tỉ lệ trụ, FRT-07), XP từ tower chỉ 40% (xp_tower_only_pct, XP-02), không có Aura (FRT-01), không dùng được skill chủ động (SKL-06), không dùng được Trạm hồi phục (HLT-20), không có regen (mục 3.5.7). Rủi ro khi chuyển chế độ nằm ở Recall (channel) và Deploy |
| CMD-11 \[MVP] | **Sửa thành (R), phía chỉ huy.** Nút tròn sửa khẩn cấp trên HUD (phím R) và nút Sửa thành trong panel Fortress gọi cùng một hành động sửa thành; luật chung (lượt, giá, lượng hồi, hồi chiêu, cộng lượt khi hạ boss) ở mục 3.6.1. Hành động chỉ chạy khi đủ ba điều kiện: (1) **còn lượt sửa**: emg_repair_charges > 0 và hồi chiêu sửa thành bằng 0; (2) **có Mithril**: đủ repair_mithril_cost (1) cho một lần sửa; (3) **ở gần thành** (CMD-12). Dùng được ở cả hai chế độ, ngay trong trận, không còn khóa PREP và không còn điều kiện phải ở Commander mode. Thiếu điều kiện nào thì từ chối, không trừ lượt, không trừ Mithril, không bắt đầu hồi chiêu; thiếu nhiều điều kiện cùng lúc thì trả đủ các lý do thiếu để HUD hiện đúng (mục 4.1.3). Từ chối khác, cũng không tốn gì: đang Pause hoặc trận đang dừng vì intro boss, Fortress đã vỡ, Fortress đầy HP |
| CMD-12 \[MVP] | **Gần thành.** Điều kiện gần thành đạt khi chỉ huy đang ở Commander mode (luôn tính là gần, kể cả khi command_post nằm ngoài vùng), hoặc đang ở Frontline và vị trí lúc bấm nằm trong return_zone (bán kính 5 m, cùng vùng dùng để Recall nhanh, mục 3.5.5). Một hàm dùng chung trả lời "chỉ huy đang gần thành" cho sửa thành, HUD và panel Fortress, không dò vùng riêng. Chỉ huy đang ở Hazard Trial thì không ở gần thành (phòng nằm ngoài vùng), nên không sửa được thành, không cần luật riêng |
| CMD-13 \[MVP] | Sửa khi Fortress chỉ thiếu ít hơn lượng hồi (nhưng chưa đầy): vẫn tốn 1 lượt, Mithril và hồi chiêu, HP kẹp ở max (FORT-03) |
| CMD-14 \[MVP] | **Thao tác theo chế độ.** Commander: click thẳng vào tháp hoặc slot mở panel ở dock (luồng chọn slot), dùng được suốt trận. Frontline: phải chạy chỉ huy tới slot và giữ phím mở vòng chọn tại slot (mục 3.6.4); click từ xa không thao tác được. Sửa thành theo CMD-11 ở cả hai chế độ. Đổi và sửa vũ khí dùng được ở cả hai chế độ (WPN-13, WPN-18). Mọi thao tác này bị từ chối khi trận dừng (Pause, intro boss) và khi chỉ huy đang ở Hazard Trial; panel mở khi Pause thì chỉ đọc (PNL-20). Vào Hazard Trial vẫn cần Frontline (mục 3.15) |

### 3.5.5 Chuyển chế độ

Chuyển chế độ **không được là nút thoát hiểm tức thì**.

| **Hướng** | **Luật** |
| --- | --- |
| **Commander sang Frontline (Deploy)** | Tab. Hạ xuống deploy_point ở cổng thành, bất tử 0.6 s, không tấn công. Sinh shockwave đẩy lùi (không sát thương) quanh điểm hạ (deploy_shockwave_radius 3 m, đẩy lùi deploy_shockwave_distance 2 m, gây STAGGER theo AI-04, Brute và boss miễn) |
| **Frontline sang Commander (Recall)** | Tab. Trong return_zone (bán kính 5 m quanh cổng; cũng là vùng gần thành của CMD-12): channel 0.6 s. Ngoài: 3 s. Bị đánh, di chuyển hoặc Dodge thì hủy, không tốn cooldown |
| Cooldown | mode_switch_cooldown 5 s sau khi **hoàn tất** một lần chuyển |
| Trong trận | Theo hai dòng trên ở mọi lúc, kể cả khoảng PREP có điều kiện và đếm ngược trước wave 1. Đổi chế độ được ở mọi nơi; return_zone chỉ làm Recall nhanh hơn |
| HAZARD_TRIAL | Khóa chuyển chế độ (Tab không làm gì, không Recall) |
| Intro boss | Trận dừng (mục 3.3), không chuyển được; Recall hoặc Deploy đang chạy đóng băng nguyên trạng (MODE-10) |

| **ID** | **Tình huống** | **Xử lý** |
| --- | --- | --- |
| MODE-01 | Bấm Tab khi bị đánh để né damage | Recall hủy khi nhận sát thương. Không có khung bất tử đầu Recall |
| MODE-02 | deploy_point bị quân chiếm | Thuật toán xác định (không ngẫu nhiên): (1) deploy_point không có quân địch trong deploy_clear_radius 0.8 m thì dùng ngay. (2) Ngược lại duyệt ứng viên trên các vòng bán kính 1, 2, 3, 4 m (deploy_point_search_radius) quanh deploy_point, mỗi vòng 8 hướng cách đều bắt đầu từ hướng về Fortress, xoay theo chiều kim đồng hồ. Mỗi ứng viên chiếu lên navmesh, hợp lệ khi không có quân địch trong deploy_clear_radius, không trong vùng spawn nào (spawn_zone), không trong collider tower, Barricade, tường. Chọn ứng viên hợp lệ đầu tiên theo thứ tự vòng nhỏ trước. (3) Không có thì dùng deploy_point mặc định kèm shockwave đẩy lùi; bất tử 0.6 s vẫn áp dụng |
| MODE-03 | Bấm Tab trong cooldown | HUD hiện cooldown, không xếp hàng lệnh |
| MODE-04 | Đang Attack hoặc Skill mà bấm Tab | Bỏ qua, không hủy đòn |
| MODE-05 | Hoàn tất Recall đúng lúc có sát thương chưa xử lý | Trước frame chuyển tính theo Frontline. Từ frame Arriving chỉ huy bất khả xâm phạm, mọi sát thương và đạn chưa xử lý bị hủy (CMD-10) |
| MODE-07 | Recall thành công | Mọi quân đang nhắm chỉ huy reset về bảng ưu tiên gốc |
| MODE-08 | \[ĐÃ XÓA v1.8] | Retreat không còn. Phím F dùng cho đổi vũ khí (WPN-20) |
| MODE-09 \[MVP] | Chuyển chế độ đúng lúc wave mới spawn, PREP bắt đầu hay kết thúc, hoặc boss chết | Hoàn tất bình thường, không hủy channel |
| MODE-10 \[MVP] | Intro boss bắt đầu giữa Recall hoặc Deploy | Đóng băng nguyên trạng như Pause (CHAR-06), chạy tiếp từ đúng chỗ khi hết intro (2 s) |

### 3.5.6 Aggro

| **ID** | **Đặc tả** |
| --- | --- |
| AGG-01 | Quân bị chỉ huy đánh trúng có provoked_by_player = true trong aggro_duration 4 s (làm mới mỗi lần trúng). Trong thời gian đó ưu tiên chỉ huy nếu trong aggro_range |
| AGG-02 | Battle Cry ép mọi quân trong 6 m nhắm chỉ huy 4 s. Boss miễn taunt, chỉ chịu AGG-01 |
| AGG-03 | Chỉ huy ở Commander không là mục tiêu của bất kỳ quân nào (kể cả Archer và boss tầm xa). Cờ provoked_by_player xóa khi Recall hoàn tất |
| AGG-04 | Quân tầm xa theo bảng ưu tiên. Chỉ huy Frontline trong tầm bắn bị nhắm, đó là rủi ro chủ đích |
| AGG-05 | Chỉ huy chạy xa quá leash_distance 25 m: quân về bảng ưu tiên gốc |
| AGG-06 | Tối đa max_aggro_melee 8 quân cận chiến cùng đánh chỉ huy. Dư đứng vòng ngoài |

### 3.5.7 Sát thương, hồi máu, hiệu ứng

damage_taken = raw × (1 - min(armor_pct, 0.75)) × skill_mult

Ở Commander mode chỉ huy không nhận sát thương từ bất kỳ nguồn nào (damage_taken = 0, CMD-10). skill_mult 0.7 khi Battle Cry. Làm tròn lên, tối thiểu 1 nếu raw > 0 (áp dụng khi Frontline). Sát thương TRUE (chỉ cú rơi khỏi map ở v1.8) bỏ qua armor, skill_mult và i-frame của chỉ huy Frontline (DMG-05).

| **Nguồn hồi** | **Luật** |
| --- | --- |
| Thưởng PREP | Khi PREP có điều kiện bắt đầu (map sạch quân mà wave sau chưa spawn, mục 3.3): hồi prep_heal_pct (10%) × commander_max_hp, không vượt max, áp cho cả hai chế độ, một lần mỗi lần PREP bắt đầu. Đếm ngược trước wave 1 không có thưởng PREP. Wave clear mà không có PREP thì không hồi |
| Hazard Trial | Máu trong phòng là bản sao chỉ số của phòng (HZT-26). Khi rời phòng hoặc chết trong phòng, HP bên ngoài bị trừ floor(hazard_hp_penalty_pct (30%) × tổng sát thương bản sao đã nhận trong lượt vào đó), HP bên ngoài tối thiểu 1 (DEAD-13, mục 3.15). Hồi máu trong phòng không mang ra ngoài |
| Regen Commander | \[ĐÃ XÓA v1.9] Commander mode không còn regen. Chỉ huy ở chế độ này bất khả xâm phạm (CMD-10) nên HP không đổi |
| Lifesteal, thẻ Thể lực | Từ thẻ thưởng (SKL-13, mục 3.5.12.3, mục 3.3.6). Không có thẻ hồi HP trực tiếp (RWP-06) |
| Trạm hồi phục | Chỉ ở Frontline, trong trận (kể cả khoảng PREP có điều kiện). Đứng yên trong heal_range, giữ E rồi hồi liên tục, tốc độ 10 HP/s và tăng theo skill Trạm hồi phục (SKL-26). Tiêu hao HP kho của trạm (mục 3.6.6) |
| Frontline | Không có regen tự nhiên. Ngoài các nguồn trên không có nguồn hồi nào khác |

**Hiệu ứng trạng thái \[MVP]** (v3.0). Một component hiệu ứng dùng chung cho chỉ huy và tower; mỗi chủ thể chỉ đăng ký hiệu ứng nó nhận. Chỉ huy nhận Slow và Stun; tower nhận chậm bắn do Sniper (mục 3.6.5). Quân thường giữ Slow của Frost (WPN-06); boss miễn theo BOSS-01. Không có Debuffer và Weaken ở v3.0 (giữ \[Should]).

| **ID** | **Đặc tả** |
| --- | --- |
| CMB-12 \[MVP] | **Luật chung của hiệu ứng.** Mỗi hiệu ứng có id, cường độ, thời lượng, thời lượng tối đa và (chỉ Stun) thời gian miễn sau khi hết. Chạy theo game time (tua x1/x2/x3, dừng khi Pause và intro boss). Không cộng dồn, chỉ làm mới: hai nguồn cùng hiệu ứng khác cường độ thì giữ cường độ mạnh nhất; thời gian còn lại làm mới về thời lượng mới nếu thời lượng mới lớn hơn; luôn kẹp ở thời lượng tối đa của hiệu ứng |
| CMB-13 \[MVP] | **Slow lên chỉ huy.** Giảm move_speed commander_slow_pct (40%), tối đa commander_slow_max_duration (3 s). Nguồn duy nhất ở v3.0: vũng độc của Centipede khi chỉ huy Frontline đứng trong vũng, làm mới theo mỗi tick của vũng; rời vũng thì Slow hết khi thời gian còn lại về 0 (tối đa 3 s). Tốc độ đi của chỉ huy không chịu hệ số thời tiết hay thẻ nguyền rủa, nên không cần sàn tốc độ |
| CMB-14 \[MVP] | **Stun lên chỉ huy.** Tối đa max_stun_duration (1.5 s); hết Stun thì miễn stun trong stun_immunity_duration (3 s) tính từ lúc Stun kết thúc; Stun mới trong lúc miễn bị từ chối. Nguồn ở v3.0: Bulwark Stomp (giữ nguyên số liệu). Đang Stunned thì không hành động (mục 3.5.2) |
| CMB-15 \[MVP] | Dodge, Trạm hồi phục, đổi vũ khí và chuyển chế độ không xóa hiệu ứng. Chỉ huy ở Commander mode không nhận hiệu ứng mới (CMD-10) |
| CMB-16 \[MVP] | **Hiệu ứng và Hazard Trial.** Hiệu ứng và mọi timer của nó (Slow, Stun, miễn stun) nằm trong bản sao chỉ số của phòng (HZT-26): trạng thái lúc vào phòng được giữ lại và trả về khi rời; hiệu ứng nhận trong phòng không mang ra ngoài. Thời tiết không có trong phòng, hiệu ứng từ quân thì có |
| CMB-17 \[MVP] | **Hiển thị.** Mỗi lần hiệu ứng bắt đầu, làm mới hoặc kết thúc trên chỉ huy hay tower thì phát status_effect_changed(target, effect_id, active, duration) (mục 6.9). HUD hiện icon Slow, Stun của chỉ huy kèm lớp đếm ngược hình quạt như ô skill; tower bị chậm bắn hiện bằng icon nhỏ hoặc hiệu ứng trên tower (mục 4.1.3, vị trí icon còn mở ở Phụ lục C). Không dùng toast cho trạng thái |

### 3.5.8 Chết và trạng thái đặc biệt

| **ID** | **Tình huống** | **Xử lý** |
| --- | --- | --- |
| DEAD-01 | commander_hp <= 0 ở Frontline (Commander mode miễn nhiễm, CMD-10, DEAD-09) | Chuyển RunEnd COMMANDER_DIED qua DEAD-10. Không hồi sinh ở MVP |
| DEAD-02 | Hai sát thương chí mạng cùng frame | Xử lý cái đầu, cờ is_dead chặn lần hai |
| DEAD-03 | Chết khi Recall, Stunned | Như DEAD-01. Deploying bất tử nên không chết được |
| DEAD-04 | \[ĐÃ XÓA v1.8] | Overload không còn |
| DEAD-06 | Rơi khỏi map, kẹt địa hình | Dịch về deploy_point, chịu 15% commander_max_hp (TRUE), HP tối thiểu 1, ghi log |
| DEAD-07 | HP dưới 25% | Viền thanh HP chỉ huy sáng đỏ phập phồng (mục 4.1.3), nhịp tim, giảm nhạc nền. Không rung, không đổi cơ chế |
| DEAD-08 | \[Could] Last Stand | Chỉ nếu có tài nguyên, làm mục meta shop |
| DEAD-09 | Chỉ huy ở Commander mode | Không thể chết: mọi nguồn sát thương bị vô hiệu (CMD-10). Run chỉ kết thúc qua Fortress sập hoặc Abandon khi ở chế độ này |
| DEAD-10 \[MVP] | Phát tín hiệu chết | Chỉ huy phát `commander_died(cause)` (EVB-10) đúng một lần mỗi run, chặn bằng cờ is_dead (DEAD-02); cờ chỉ xóa khi bắt đầu run mới. `cause` ở MVP chỉ có `ENEMY_DAMAGE` (cú rơi khỏi map không giết được, DEAD-06). Tín hiệu `commander_died` không phải end_type: end_type COMMANDER_DIED do RunState ghi vào `run_ended` theo END-01 |
| DEAD-12 \[MVP] | Chết trong khoảng PREP có điều kiện hoặc đếm ngược trước wave 1 | Lúc này map không còn quân nên thường không xảy ra; nếu còn nguồn sát thương sót lại (đạn đang bay, vũng độc chưa tan) mà HP về 0 thì xử lý như DEAD-01. Chết trong Hazard Trial theo DEAD-13 |
| DEAD-13 \[MVP] | HP chỉ huy về 0 trong Hazard Trial | Không phải chết thật: **không** phát `commander_died`, không kết thúc run, không bật cờ is_dead. Chỉ huy được đưa ra khỏi phòng về đúng chỗ đã vào, quân còn lại trong phòng bị dọn, giữ vàng, XP và Mithril đã nhận theo từng quân. HP bên ngoài bị trừ floor(hazard_hp_penalty_pct (30%) × tổng sát thương bản sao đã nhận trong lượt vào đó) (cùng mức phạt khi bấm rời), HP bên ngoài tối thiểu 1 nên không làm chỉ huy chết (mục 3.15) |

### 3.5.9 Edge case input của nhân vật

| **ID** | **Tình huống** | **Xử lý** |
| --- | --- | --- |
| CHAR-01 | Đổi chế độ khi đang giữ phím | Xóa input đang giữ, yêu cầu nhả rồi bấm lại (INP-07) |
| CHAR-02 | Con trỏ trên UI | Chuột trái không kích hoạt đòn đánh (kể cả khi con trỏ đang ở trên thẻ thưởng, vòng chọn hay panel) |
| CHAR-03 | Nhiều phím cùng frame | Ưu tiên: Dodge > Skill > Attack > Mode switch (INP-02). Nhiều skill cùng frame thì ô số nhỏ trước |
| CHAR-04 | Buffer input | Tối đa **1 lệnh** trong `input_buffer_time` 0.15 s (game time) cuối state hiện tại, chi tiết ở CHAR-08 |
| CHAR-05 | Time scale x3 | Buffer, cửa sổ combo, i-frame theo game time. Kiểm thử cảm giác ở x2, x3 |
| CHAR-06 | Pause giữa Dodge, Skill, Recall | Đóng băng nguyên trạng. Trận dừng vì intro boss (mục 3.3) xử lý giống Pause |
| CHAR-07 \[MVP] | Timeline combo | `attack_interval` 0.45 s tính từ lúc bắt đầu đòn, gồm cả recovery. Hết `attack_interval` thì mở `combo_window` 0.35 s để nối đòn kế (đòn 1 sang 2 sang 3). Lệnh Attack bấm sớm hơn nằm trong buffer (CHAR-08). Hết cửa sổ mà không bấm thì combo về đòn 1. Sau đòn 3 combo cũng về đòn 1. Không còn tham số combo_reset_time |
| CHAR-08 \[MVP] | Quy tắc buffer | (a) Chỉ buffer `dodge`, `skill_1..3`, `attack`. **Không buffer `mode_switch`, `heal_channel`, đổi vũ khí (F) và phím mở vòng chọn tại slot** (MODE-03, MODE-04, HLT-20, WPN-20). (b) Chỉ 1 ô. Lệnh mới ghi đè lệnh trong ô khi ưu tiên cao hơn hoặc bằng (Dodge > Skill > Attack, INP-02), thấp hơn thì bỏ. (c) Cửa sổ 0.15 s đo ngược từ thời điểm state hiện tại cho phép hành động kế: hết attack_interval với Attack, hết state Dodge với Dodge, hết skill_animation_time với Skill. (d) Chạy lệnh trong buffer ngay khi state cho phép. Hết hạn thì bỏ. (e) Xóa buffer khi đổi ngữ cảnh, Pause hoặc mất focus (INP-07, INP-08), vào Stunned, Recalling, Dead. (f) Theo game time (CHAR-05): ở x3, 0.15 s game time bằng 50 ms thời gian thực, đây là chủ đích |

### 3.5.10 Vòng lặp Frontline \[MVP]

Mục tiêu: Commander vẫn an toàn và vẫn thắng được, nhưng chậm hơn, nghèo hơn và yếu hơn Frontline. Người chơi ra Frontline vì muốn mạnh hơn, không phải vì bị ép. Từ v3.0 cán cân nhắm tới Hero là nguồn sát thương chính (khoảng 70% Hero, 30% trụ) và vàng thưởng cho người tự tay kết liễu (FRT-07).

| **ID** | **Đặc tả** | **Tag** |
| --- | --- | --- |
| FRT-01 | **Aura Tiền tuyến.** Khi chỉ huy ở Frontline (kể cả đang Dodge, không áp khi Stunned, Recalling, Deploying), mọi tower (WALL, ô grid) trong frontline_aura_radius (12 m) quanh chỉ huy có dealt_mult cộng thêm frontline_aura_dmg_bonus (+0.20), cộng dồn với các khoản dealt_mult khác theo DMG-06. Quét mỗi scan_interval (0.2 s, lệch pha), tower chỉ đọc cờ `aura_active`. Hiển thị vòng sáng quanh chỉ huy và biểu tượng nhỏ trên tower nhận. Tower Barricade và Trạm hồi phục không tấn công nên không hưởng | MVP |
| FRT-03 | **Giới hạn bậc tower theo Cấp Chỉ huy.** Cổng chỉ đặt ở đầu bậc model (TWR-17): nâng tower lên cấp tower_tier2_level (13) cần commander_level >= tower_gate_tier2 (4); lên cấp tower_tier3_level (25) cần commander_level >= tower_gate_tier3 (8). Trong cùng một bậc không có cổng. Áp cho cả bốn loại tower, kể cả Trạm hồi phục. Xây mới luôn cấp 1. Xây lại (BLD-07) không bị chặn vì commander_level không giảm. Nút Nâng cấp xám kèm "Yêu cầu chỉ huy: cấp N" (UPG-06). Ước lượng: người chơi chủ động đạt cấp 4 ở khoảng wave 4, cấp 8 ở khoảng wave 8; người đứng yên chỉ nhận 40% XP (quân chỉ huy đã đánh cho 125%) nên chậm khoảng 1,6 lần (bot đo 24/11: cấp 7 so với 11 ở wave 12, tỉ lệ 0.64 dưới mức 0.65 của F13) | MVP |
| FRT-04 | Aura tắt hoàn toàn ở Commander mode. Đổi chế độ cập nhật cờ aura_active trong cùng frame (không trễ quá 1 scan_interval). Ở Commander mode chỉ huy không kết liễu được quân nào nên mọi quân chết cho vàng theo tỉ lệ trụ (FRT-07) | MVP |
| FRT-05 | **Elite có giáp tiền tuyến.** Từ wave 8, mỗi wave 1 Brute "Giáp nặng" với kháng PIERCE 0.4, BLAST 0.4, SLASH 1.0 (EnemyData thêm resist_table tùy chọn). Buộc có chỉ huy hoặc skill SLASH để giải quyết | SHOULD |
| FRT-06 | **Chiến lợi phẩm.** Brute chết rơi 1 gói tiếp tế ở vị trí chết, bán kính nhặt 1 m, tồn tại 12 s game time: cộng gold bằng 1.0 × gold_reward(w) và hồi 2% fortress_max_hp, tối đa 3 gói mỗi wave. Chỉ chỉ huy Frontline nhặt được | SHOULD |
| FRT-07 \[MVP] | **Vàng theo đòn kết liễu (last-hit).** Đòn kết liễu là đòn làm HP của quân về 0 lần cuối (Undead tính lần chết thật sau khi đã hồi sinh, EN-26). Đòn kết liễu từ Hero (đòn kiếm, skill chủ động, sát thương hiệu ứng vũ khí và mọi sát thương theo thời gian do Hero gây như tick vùng cháy Firebomb, tick Burn) cho **100%** kill_gold của quân. Đòn kết liễu từ tower, Barricade và mọi nguồn không phải Hero cho tower_last_hit_gold_pct (0.35, khoảng 30-40%) × kill_gold. Quân chết không do đòn đánh (Suicide Squad tự nổ, hết đường, bị cull, dọn cuối run) không rơi vàng kết liễu. Vàng cộng vào ví ngay khi quân chết. Áp cả trong Hazard Trial (ở đó chỉ Hero giết được nên luôn 100%, nhân hệ số thưởng của wave). Công thức kill_gold ở RWD-07, mục 3.9.1; boss_gold không theo tỉ lệ kết liễu này mà luôn đủ 100% (BRW-01, GLD-13). Thay cờ hit_by_commander nhân frontline_gold_mult của v2.0 cho phần vàng; cờ hit_by_commander vẫn dùng cho XP (XP-03) | MVP |
| FRT-08 \[MVP] | **Số nổi khi Hero kết liễu.** Quân chết bởi đòn kết liễu của Hero hiện số nổi vàng và XP kiểu đặc biệt (khác màu và khung so với số nổi khi tower kết liễu, mục 4.4) để người chơi nhận ra mình đã nhận đủ vàng. Màu đặt trong theme, ghi vào `art/palette.md` | MVP |

Giả định kỹ thuật: Cấp Chỉ huy (commander_level) chỉ tăng, không giảm trong một run. Tower WALL cũng nhận Aura nếu nằm trong bán kính (chỉ huy đứng gần cổng). Nguồn đòn kết liễu (Hero hay tower) được xác định một chỗ và dùng chung cho vàng (FRT-07), độ bền vũ khí (WPN-16) và thẻ nguyền rủa Bền bỉ (mục 3.7).

### 3.5.11 XP và Cấp Chỉ huy \[MVP]

| **Ai giết** | **XP nhận (hệ số trên xp_value)** |
| --- | --- |
| Chỉ huy giết (kiếm hoặc skill) | xp_commander_pct = 125% |
| Tower giết, quân đã có cờ hit_by_commander | xp_commander_pct = 125% |
| Tower giết, quân chưa có cờ | xp_tower_only_pct = 40% |
| Quân bị cull chống kẹt, dọn cuối run | 0 (giống RWD-03) |

| **ID** | **Đặc tả** | **Tag** |
| --- | --- | --- |
| XP-01 | xp_value theo loại (EnemyData): Grunt 1, Archer 2, Brute 5, boss 30, Bat 2 \[Should]; 7 loại mới theo bảng cân bằng. Wave 1-30 nhân thêm xp_mult(w) của bảng thưởng theo wave (mặc định 1, mục 6.10), từ wave 31 hệ số là 1. XP là điểm kinh nghiệm trong run, không phải tiền tệ, không mua bán được. Tiền tệ gồm gold, Mithril (chỉ trong run) và danh vọng (mục 3.9) | MVP |
| XP-02 | Bảng hệ số ở trên. XP lẻ cộng dồn dạng số thực, thanh XP hiển thị làm tròn xuống. XP cộng ngay khi quân chết (không chờ hết wave) | MVP |
| XP-03 | Cờ hit_by_commander bật ở lần đầu chỉ huy gây ≥ 1 điểm sát thương thật (kiếm hoặc skill, gồm tick vùng cháy). Battle Cry (taunt) và shockwave Deploy không gây sát thương nên không tính. Cờ thuộc về quân, không mất khi recycle (NAV-08) | MVP |
| XP-04 | Chỉ huy bắt đầu run ở **cấp 0**. XP cần để lên cấp n (n ≥ 1): xp_to_level(n) = xp_base + xp_step × (n − 1) = 5 + 4 × (n − 1). XP dư chuyển sang cấp kế khi còn dưới trần. Trần mặc định là 30, cộng số cấp trần đã mua trong meta shop và áp dụng từ lúc nạp run. Mỗi lần lên cấp: commander_level += 1, pending_picks += 1, phát level_up. Lên nhiều cấp liền thì nhiều lượt chọn. RunState.xp là XP trong cấp hiện tại (reset về phần dư khi lên cấp), to_next = xp_to_level(commander_level + 1). Khi đạt trần, bỏ XP dư, phát xp = 0 và to_next = 0, dừng nhận XP và giữ các lượt chọn đã kiếm được. Tổng tích lũy chỉ dùng để cân bằng và test, không lưu. | MVP |
| XP-07 \[MVP] | **Lượt chọn không dừng trận.** Vòng XP quanh avatar hiển thị tiến trình (mục 4.1.3); lên cấp chỉ báo bằng hiệu ứng trên vòng XP, không toast. Mỗi lượt chọn đang chờ hiện thành bộ 3 thẻ ở giữa đáy màn hình, chọn bằng click lúc nào cũng được, trận vẫn chạy (mục 3.3.6). Không hiện số lượt chờ trên HUD. Đã max hết skill và stat: XP và cấp vẫn tăng đến trần (vẫn mở khóa nâng cấp tower), không có lượt chọn mới | MVP |
| XP-08 \[MVP] | **XP trong Hazard Trial.** Mỗi quân diệt trong phòng cho xp_value × xp_commander_pct (125%, vì chỉ chỉ huy giết được) × hệ số thưởng của wave (x2 đến x5, mục 3.15), cộng vào chỉ huy ngay khi quân chết, kể cả boss trong phòng ở wave boss. Rời phòng hay chết trong phòng không mất XP đã nhận. Lên cấp từ khoản này sinh lượt chọn như thường (XP-07) | MVP |

Cân bằng thô: XP tích lũy để đạt cấp n là 2n² + 3n (cấp 4 = 44, cấp 8 = 152, cấp 10 = 230). Tổng ngân sách quân đến wave 10 khoảng 194, cộng boss (30 mỗi boss) khoảng 60, tức khoảng 254 XP nếu 100%, tương ứng cấp 10. Người chỉ để tower giết nhận khoảng một nửa nên chạm cấp 8 ở khoảng wave 11-12. **Mục tiêu playtest:** người chơi chủ động chạm cấp 4 ở wave 4 ± 1 và cấp 8 ở wave 8 ± 1. Từ v2.0 các ước tính này tính lại theo kịch bản wave và xp_mult(w) trong bảng cân bằng; xp_base và xp_step cũng nằm trong bảng (sheet nhân vật). Từ v3.0 Hazard Trial nhân XP theo hệ số của wave nên cần đo lại bằng chơi thử.

**Tăng chỉ số theo cấp.** Với cấp `L` từ 0 đến mốc `M`, HP theo cấp là `HP_gốc × (HP_mục_tiêu / HP_gốc)^(L/M)`. Qua mốc, cộng `HP_mỗi_cấp × (L − M)` vào HP mục tiêu. Cấu hình khởi điểm dùng 100 HP gốc, mốc cấp 30, mục tiêu 500 HP, thêm 15 HP mỗi cấp sau mốc, làm tròn đến bội 5 gần nhất rồi cộng phẳng CMD_HP và Thể lực. Lên cấp tăng HP tối đa và giữ lượng HP hiện tại. Thể lực vẫn hồi đúng phần tăng.

Sát thương gốc kiếm và skill chủ động nhân `1 + damage_growth_per_level × L` (3% mỗi cấp, khởi điểm v2.0 là 2%). Skill đọc hệ số khi trúng, kể cả từng tick Firebomb. Hiệu ứng Burn và Chain đọc damage kiếm đã scale đúng một lần. Áp hệ số cấp trước các hệ số skill, vũ khí và kháng hiện có. Các tham số tăng trưởng chỉ huy lấy từ sheet `character`.

### 3.5.12 Skill của chỉ huy \[MVP]

| **ID** | **Đặc tả** | **Tag** |
| --- | --- | --- |
| SKL-01 | Hai nhóm ô: 3 ô chủ động (phím 1, 2, 3) và 3 ô bị động, trống khi bắt đầu run. Skill nền (đòn kiếm, Dodge, Battle Cry Q, Recall/Deploy, sửa thành R, đổi vũ khí F) không chiếm ô | MVP |
| SKL-02 | Skill có level 1 đến `skill_max_level` = 3 ở MVP (\[Should] 5). Chọn lại thẻ đã có thì lên level. Max thì không xuất hiện lại | MVP |
| SKL-03 | Skill mới vào ô trống có số nhỏ nhất. Ô không dồn lại khi một ô trống (MVP không có xóa skill) | MVP |
| SKL-04 | Pool MVP: chủ động Whirlwind, Sword Wave, Firebomb. Bị động Sharpness, Armored, Lifesteal, Trạm hồi phục (SKL-26); \[Should] Lightstep, Focus (cắt khỏi MVP ở v1.9). Stat Thể lực, Tinh thông; \[Should] Bền thành (cắt khỏi MVP ở v1.9). Mỗi stat tối đa `stat_max_stacks` = 3. Số liệu ở bảng 3.5.12.1 đến 3.5.12.3 | MVP |
| SKL-05 | Skill chủ động bấm tay, nhắm theo vị trí chuột (có hướng), cooldown theo game time (CHAR-05), phím vật lý (INP-09). Nhiều phím cùng frame: Dodge > Skill > Attack > Mode switch, nhiều skill cùng frame thì ô số nhỏ trước (INP-02) | MVP |
| SKL-06 | Skill chủ động chỉ chạy ở Frontline. Ở Commander mode phím 1-3 không làm gì, HUD xám. Không dùng được khi Stunned; khi Recalling thì bấm skill hủy Recall như di chuyển | MVP |
| SKL-07 | Skill bị động liên quan chỉ huy chỉ có tác dụng ở Frontline (đa số tính theo hành động chiến đấu). Lifesteal hồi theo kill bằng kiếm hoặc skill | MVP |
| SKL-08 | Reroll khởi đầu 1 lần mỗi run (RWP-03), cắt khỏi MVP ở v1.9. \[Should] mua thêm bằng danh vọng (REROLL_PLUS) | SHOULD |
| SKL-09 | Skill chủ động nhân sát thương theo DMG-06 và kháng boss theo DMG-01 như mọi nguồn khác. Cấm skill nào đổi số lượt hay hồi chiêu sửa thành (APL-04), đổi CMD-10 hay làm chỉ huy bị đánh ở Commander mode | MVP |
| SKL-10 | **Whirlwind** (chủ động, SLASH): xoay 1 vòng quanh người, trúng mọi quân trong bán kính. Số liệu bảng 3.5.12.1 | MVP |
| SKL-11 | **Sword Wave** (chủ động, SLASH): kiếm khí lưỡi liềm bay thẳng về phía chuột, trúng mọi quân trên đường bay | MVP |
| SKL-12 | **Firebomb** (chủ động, BLAST): ném tới vị trí chuột, vùng cháy gây sát thương theo tick mỗi giây. Dùng BLAST để tái dùng bảng kháng boss hiện có | MVP |
| SKL-13 | Bị động Sharpness, Lifesteal; \[Should] Lightstep, Focus. Số liệu bảng 3.5.12.2 | MVP |
| SKL-14 | Bị động Armored: armor_pct 8%, 15%, 22% ở level 1, 2, 3, vào trần 75% (APL-03). Là nguồn armor duy nhất ở MVP | MVP |
| SKL-15 | Mọi bị động và stat ghi vào StatBlock theo add và mul, tính lại khi `reward_picked`. Không sửa trực tiếp CharacterStats hay TowerData. Riêng thẻ Thể lực và \[Should] Bền thành tăng commander_max_hp và fortress_max_hp hiệu dụng trong RunState (không sửa RunConfig): cộng phẳng theo giá trị gốc của RunConfig (không lãi kép), làm tròn xuống, hồi đúng lượng vừa tăng, xử lý một lần khi phát reward_picked (EVB-29). | MVP |
| SKL-20 | **Merge:** hai skill cùng đạt level tối đa là nguyên liệu, cả hai biến mất, skill merge vào ô nguyên liệu chủ động (số nhỏ nếu cùng loại), vào ở level 1. Một thẻ trong lượt chọn chắc chắn là merge khi có công thức đủ điều kiện (nhiều công thức đủ điều kiện thì bốc một bằng RNG của lượt chọn); thẻ merge chiếm một trong các ô thẻ và tính là một lượt chọn. Sau khi merge, hai nguyên liệu không xuất hiện lại tới hết run; skill merge chỉ ra dưới dạng thẻ nâng cấp. Công thức nằm trong dữ liệu (`MergeRecipe` trong `reward_pool.tres`). Công thức đã làm: Blade Tempest (Whirlwind + Sword Wave, W12-MH7). Công thức dự kiến: Cyclone (Whirlwind + Lightstep), Inferno (Firebomb + Focus), chờ Lightstep và Focus | SHOULD |
| SKL-21 | Gợi ý công thức trên thẻ nguyên liệu: chỉ hiện khi bộ ô đã có ít nhất một nguyên liệu của công thức đó (tính riêng từng công thức), trên thẻ của nguyên liệu kia (mới hay nâng cấp) và thẻ nâng cấp của nguyên liệu đang có. Icon tròn của skill merge nằm bên phải icon lớn, nhiều công thức thì xếp dọc. Rê chuột vào icon hiện tooltip `[nguyên liệu 1] + [nguyên liệu 2] = [skill merge]`, dưới mỗi nguyên liệu có số chấm trắng bằng level tối đa (nghĩa là cần cả hai max). Chọn thẻ merge có hiệu ứng ghép khoảng 3 s (theo thời gian thật, Reduced motion bỏ qua; trận không dừng trong lúc ghép); skill merge có viền icon màu lửa (viền đỏ trên ô skill hình thoi, mục 4.1.3) | SHOULD |
| SKL-22 | Skill merge không làm nguyên liệu tiếp | SHOULD |
| SKL-23 | Kéo thả đổi ô (trong tab Kỹ năng của bảng Nhân vật hoặc khi Pause), hoán đổi hoặc chuyển ô trống | SHOULD |
| SKL-24 | Mở ô thứ 4, 5 (SLOT_ACTIVE, SLOT_PASSIVE) và mở skill vào pool bằng danh vọng, level tối đa 5, thêm Sword Throw (Disarmed), War Horn, Arrow Rain | SHOULD |
| SKL-25 | Xóa skill | COULD |
| SKL-26 \[MVP] | **Trạm hồi phục** (bị động): mỗi level +5 HP/s tốc độ hồi cho chỉ huy khi hồi tại Trạm hồi phục (level 1, 2, 3 cho 15, 20, 25 HP/s; chưa có skill là 10 HP/s). Vì heal_drain_rate cố định, nâng tốc độ hồi cũng là nâng hệ số k (0.75, 1.0, 1.25). Không đổi HP kho (theo cấp trạm trong bảng cân bằng, cấp 1 là 300), không đổi heal_range, không làm trạm tự hồi (HLT-21). Ghi vào StatBlock theo SKL-15 (khóa heal_rate_add), không sửa TowerData. Lọc khỏi pool theo RWP-06 | MVP |
| SKL-27 \[MVP] | **Nhận skill trong trận.** Skill mới và level mới đến từ thẻ thưởng chọn lúc nào cũng được trong trận, không dừng trận (mục 3.3.6): thẻ chủ động bay vào đúng ô skill tương ứng, thẻ bị động và thẻ stat bay vào avatar. Skill có tác dụng ngay khi chọn; cooldown đang chạy giữ theo CMB-11 | MVP |
| SKL-28 \[MVP] | **Xem lại skill đang giữ.** Tab Kỹ năng trong bảng Nhân vật (phím V hoặc bấm avatar) liệt kê mọi skill đang giữ theo hai nhóm Chủ động và Bị động (thẻ stat nằm trong nhóm Bị động, số lần cộng dồn hiện bằng chấm cấp), mỗi dòng mở ra mô tả đầy đủ, chỉ số của cấp hiện tại và chỉ số đổi ở cấp kế tiếp; skill merge ghi nguồn "Hợp nhất từ A + B". Nhận skill mới thì tab cập nhật ngay, không pause. Bố cục ở mục 4.1.4 | MVP |
| SKL-29 \[MVP] | **Vùng skill trúng boss lớn.** Whirlwind, Blade Tempest, Sword Wave và Firebomb đo khoảng cách tới điểm gần nhất của thân boss (hurt box), không đo tới tâm boss, nên đánh vào đầu, đuôi hay hông Skeletal Centipede và Bulwark vẫn trúng. Boss dùng chung điểm trúng với kiếm của chỉ huy; Bulwark có hurt box theo kích thước thân | MVP |

**3.5.12.1 Skill chủ động \[MVP]** (số liệu khởi điểm; từ v2.0 SkillData sinh từ sheet skill của bảng cân bằng, mục 6.10)

| **Skill** | **damage_type** | **Level 1** | **Mỗi level** | **Level 3** |
| --- | --- | --- | --- | --- |
| Whirlwind (SKL-10) | SLASH | Xoay 1 vòng, bán kính 3 m, 30 sát thương, cooldown 6 s | +8 sát thương, −0.5 s | 46 sát thương, 5 s |
| Sword Wave (SKL-11) | SLASH | Kiếm khí lưỡi liềm rộng 3 m, bay thẳng 4 m về phía chuột với tốc độ 20 m/s (skill_sword_wave_speed), dừng khi chạm tường, Barricade hoặc rìa vùng spawn, trúng mọi quân, 35 sát thương, cooldown 5 s | +7 rồi +8 sát thương, +0.5 m bề rộng | 50 sát thương, rộng 4 m |
| Firebomb (SKL-12) | BLAST | Ném tới vị trí chuột trong tầm skill_firebomb_cast_range 10 m (chuột xa hơn thì rơi ở mép tầm, không vào vùng spawn), vùng cháy 2.5 m trong 4 s, 12 sát thương mỗi giây, cooldown 8 s | +3/s, +0.5 m | 18/s, vùng 3.5 m |

Tương tác với boss pha 1 (Bulwark): Whirlwind và Sword Wave còn 60% (SLASH), Firebomb 100% (BLAST), Cannon 100%, Arrow 0% (miễn nhiễm). Chỉ huy luôn có công cụ gây sát thương lên giáp ngay cả khi tower yếu.

**3.5.12.2 Bị động \[MVP]**

| **Skill** | **Mỗi level** | **Level 3** | **Ghi chú** |
| --- | --- | --- | --- |
| Sharpness | +8% sát thương kiếm và skill | +24% | |
| Lightstep \[Should] | +5% tốc chạy, −0.1 s cooldown Dodge | +15%, −0.3 s | Dodge cooldown gốc 1.5 s |
| Armored | armor chỉ huy 8%, 15%, 22% ở level 1, 2, 3 | 22% | Nguồn armor duy nhất ở MVP, trần 75% (APL-03) |
| Lifesteal | Mỗi quân bị diệt bằng kiếm hoặc skill hồi 1.5% commander_max_hp ở level 1, +1% mỗi level | 3.5% | Frontline vốn không regen |
| Focus \[Should] | −6% cooldown mọi skill chủ động | −18% | |
| Trạm hồi phục | +5 HP/s tốc độ hồi cho chỉ huy tại Trạm hồi phục (k tăng theo) | 25 HP/s, k = 1.25 | Level 0 là 10 HP/s. Pool lọc theo RWP-06 |

**3.5.12.3 Thẻ stat \[MVP]** (tối đa `stat_max_stacks` = 3 lần mỗi loại)

| **Thẻ** | **Tác dụng mỗi lần** |
| --- | --- |
| Thể lực | HP tối đa chỉ huy tổng +15, +30, +50 sau lần 1, 2, 3 (cộng phẳng, hồi cùng lượng tăng) |
| Tinh thông | +12% sát thương skill chủ động mỗi lần (tổng +36% sau 3 lần) |
| Bền thành \[Should] | +4% fortress_max_hp gốc của RunConfig (làm tròn xuống), hồi đúng lượng tăng |

Ước tính nhịp: kỷ lục dự kiến 10-20 wave tương ứng cấp 10-20, tức 10-20 lượt chọn. Tổng 3 chủ động × 3 + 3 bị động × 3 + 2 stat × 3 = 24 lượt để bão hòa mọi thứ (vượt xa một run), nên người chơi giỏi bão hòa được các skill mình chọn, người chơi mới thấy được một "build".

### 3.5.13 Vũ khí \[MVP]

Mọi vũ khí là biến thể của kiếm: dùng chung kiểu cầm, animation, combo và skill chủ động. Mỗi cây khác nhau ở tầm đánh, VFX, model và một hiệu ứng. Run bắt đầu với kiếm thường; boss wave 5, 10, 15, 20, 25 mỗi lần rơi một cây chưa có, đến wave 25 là đủ 5 cây. Từ v3.0 đổi vũ khí làm được ngay trong trận (phím F) với hồi chiêu, và mỗi vũ khí rơi từ boss có độ bền: mòn dần khi Hero dùng nó kết liễu quân, sửa bằng Mithril. Kiếm thường không có độ bền nên luôn có đường thắng. Phím F trước đây gán cho Retreat (đã xóa ở v1.8); phần Retreat còn sót trong code (action `retreat`, tín hiệu retreat, `can_retreat()`, `retreat_fade_time`) phải gỡ khi gán F cho đổi vũ khí.

| **Vũ khí (hiệu ứng)** | **Đặc tả (giá trị khởi điểm, nằm trong bảng cân bằng)** |
| --- | --- |
| Kiếm thường | Không hiệu ứng, range_mult 1.0, không có độ bền |
| Hàn Sương Kiếm (Frost) | Mỗi đòn trúng làm chậm mục tiêu 20% trong 3 giây. Đòn nào trúng cũng làm mới thời gian, không cooldown, không cộng dồn |
| Lôi Kiếm (Chain Lightning) | Đòn trúng phóng tia điện: 20% sát thương cơ bản mỗi mục tiêu, tối đa 3 con kể cả con đầu tiên. Lan trong bán kính 2 m quanh con vừa trúng, không trúng một con hai lần trong một chuỗi. Cooldown 5 giây chung cho người chơi |
| Xích Tiêu Kiếm (Burn) | Tổng 50% sát thương cơ bản chia đều trong 5 giây. Không cộng dồn; trúng lại chỉ làm mới thời gian. Thời tiết Mưa giảm 50% thời lượng Burn (mục 3.16) |
| Nộ Kiếm (Rampage) | Theo tỷ lệ commander_hp / commander_max_hp: trên 50% đến 80% thì +10% sát thương; trên 30% đến 50% thì +25%; từ 30% trở xuống thì +50%; trên 80% thì không cộng |
| Truy Phong Kiếm (Swift) | Tốc độ đánh +50%, tầm đánh −30%. Animation chém nhanh hơn, thời gian giữ combo (combo_window) không đổi |

| **ID** | **Đặc tả** | **Tag** |
| --- | --- | --- |
| WPN-01 | **Dữ liệu.** Mỗi vũ khí là một WeaponData (mục 6.6): weapon_id, khóa tên, model, VFX, range_mult, effect_id và tham số hiệu ứng (gồm max_durability, WPN-15). Số liệu sinh từ sheet vũ khí của bảng cân bằng (BAL-04). Sát thương đòn kiếm vẫn là SLASH (DMG-01) | MVP |
| WPN-02 | **Đầu run.** owned_weapons = \[kiếm thường], equipped_weapon = kiếm thường. Kiếm thường không mất, luôn chọn lại được | MVP |
| WPN-04 | **Phạm vi hiệu ứng.** Hiệu ứng kích hoạt ở mọi lần trúng có sát thương > 0 của đòn kiếm thường và skill chủ động (gồm tick vùng cháy Firebomb). Battle Cry và shockwave Deploy không gây sát thương nên không kích hoạt. Sát thương do chính hiệu ứng gây ra (tia Chain Lightning, tick Burn) không kích hoạt hiệu ứng lần nữa. **Sát thương hiệu ứng** = tỷ lệ của hiệu ứng × sát thương cơ bản (sword_damage qua StatBlock, không gồm hệ số đòn 3), rồi nhân dealt_mult của chỉ huy và kháng của mục tiêu theo DMG-06; tính là sát thương chỉ huy (XP-03, CMB-10) và mang damage_type của đòn kích hoạt (SLASH với kiếm, Whirlwind, Sword Wave; BLAST với Firebomb). Không áp cho quân còn spawn_grace (SPN-02) | MVP |
| WPN-05 | **Lên boss.** Hiệu ứng có tác dụng lên boss, kể cả làm chậm của Frost (ngoại lệ của BOSS-01), trừ khi boss đang ở pha có resist(damage_type của đòn kích hoạt) = 0 (DMG-01, DMG-02). Sát thương hiệu ứng lên boss nhân resist như mọi nguồn khác. Làm chậm của Frost nhân với hệ số tốc độ Cuồng nộ (ENR-02) | MVP |
| WPN-06 | **Frost.** Đòn trúng đặt Slow frost_slow_pct (0.20) trong frost_duration (3 s game time) lên mục tiêu. Trúng lại làm mới thời gian, không cộng dồn với chính nó. Không cooldown | MVP |
| WPN-07 | **Chain Lightning.** Khi chain_cd = 0, đòn trúng mục tiêu đầu tiên bắt đầu một chuỗi: mục tiêu đầu và tối đa chain_max_targets − 1 (2) mục tiêu tiếp theo mỗi con nhận chain_damage_pct (0.20) sát thương cơ bản. Mục tiêu kế là quân gần con vừa trúng nhất trong chain_radius (2 m), chưa trúng trong chuỗi này, hòa thì entity_id nhỏ hơn. Một đòn trúng nhiều mục tiêu (cleave, Whirlwind) chỉ mở một chuỗi, từ mục tiêu được chọn đầu tiên theo CMB-09. Bắt đầu chuỗi thì chain_cd = chain_cooldown (5 s game time), chung cho người chơi | MVP |
| WPN-08 | **Burn.** Đòn trúng đặt Burn: tổng burn_total_pct (0.50) sát thương cơ bản chia đều theo tick mỗi giây trong burn_duration (5 s). Trúng lại khi đang cháy chỉ làm mới thời gian về 5 s, không cộng dồn lượng. Tick dùng dot_remainder như DMG-06 | MVP |
| WPN-09 | **Rampage.** Cộng vào dealt_mult của sát thương kiếm và mọi skill chủ động, cùng nhóm với Sharpness và Tinh thông (DMG-06): +0.10 khi tỷ lệ máu trong (0.5, 0.8], +0.25 trong (0.3, 0.5], +0.50 khi ≤ 0.3. Tỷ lệ máu đọc lúc trúng đích (PRJ-07). Trong Hazard Trial dùng máu của bản sao trong phòng | MVP |
| WPN-10 | **Swift.** attack_interval chia swift_attack_speed_mult (1.5), sword_range nhân swift_range_mult (0.7). Animation đòn kiếm tăng tốc cùng tỷ lệ; combo_window (CHAR-07) và input_buffer_time không đổi | MVP |
| WPN-12 | **Chỉ trong run.** Vũ khí và độ bền của chúng mất khi hết run, không ghi save (RUN-01), không có trong meta shop. Run bị gián đoạn không khôi phục độ bền | MVP |
| WPN-13 \[MVP] | **Đổi vũ khí trong trận.** Đổi được bất cứ lúc nào trong trận, ở cả hai chế độ, bằng phím F (WPN-20) hoặc bấm thẻ vũ khí trong panel vũ khí (mục 4.1.4). Mỗi lần đổi trang bị tức thì, miễn phí, phát weapon_equipped (EVB-43) và bắt đầu hồi chiêu đổi vũ khí (WPN-19). Từ chối (không tốn gì) khi: cây đích đang hư hỏng (WPN-17), đang hồi chiêu đổi vũ khí, trận đang dừng vì Pause của người chơi (lý do USER) hay intro boss. Panel vũ khí khi mở làm game tạm dừng (lý do WEAPON_PICK, TIME-14) như mọi panel người chơi tự mở và vẫn cho trang bị | MVP |
| WPN-14 \[MVP] | **Rơi từ boss.** Ở các wave trong weapon_drop_waves (5, 10, 15, 20, 25): ngay khi boss trên map chính bị diệt (kể cả sau Cuồng nộ; không chờ wave clear), thêm một vũ khí chưa có vào owned_weapons, chọn ngẫu nhiên đều trong các cây chưa có bằng RNG riêng seed = hash(run_seed, "weapon", wave_index), không trùng, với độ bền đầy (WPN-15). Không cần nhặt. Vũ khí mới được **tự trang bị ngay**; việc này không tính là đổi vũ khí nên không bắt đầu hồi chiêu (WPN-19). Hiển thị: thẻ vũ khí hiện giữa màn hình, lật ra rồi tan thành đốm sáng bay vào ô đổi vũ khí, toast "Nhận vũ khí {name}." (mục 4.1.3, mục 4.3); không pause. Phát weapon_gained (EVB-42) rồi weapon_equipped (EVB-43). Đủ 5 cây thì không rơi gì; boss sau wave 25 không rơi. Fortress sập cùng frame boss chết thì không nhận (thua đè thắng, WAVE-02). Boss trong Hazard Trial không rơi vũ khí (mục 3.15). \[Should] start_wave > 1: boss đã bỏ qua không tính bù (như STR-08) | MVP |
| WPN-15 \[MVP] | **Độ bền: dữ liệu.** Mỗi vũ khí trừ kiếm thường có max_durability trong tham số của WeaponData (khởi điểm 40 cho mọi cây, bảng cân bằng). RunState giữ weapon_durability (weapon_id → số nguyên), chỉ trong run (WPN-12). Cây mới rơi có độ bền đầy. Kiếm thường bỏ qua mọi luật độ bền: không hao, không sửa, không hư hỏng | MVP |
| WPN-16 \[MVP] | **Độ bền: hao.** Mỗi quân chết mà đòn kết liễu đến từ Hero (FRT-07) khi đang cầm một cây khác kiếm thường thì cây đó trừ 1 độ bền (boss cũng tính 1). Đòn kết liễu từ tower, Barricade hay nguồn khác không trừ. Trong Hazard Trial không hao | MVP |
| WPN-17 \[MVP] | **Hư hỏng.** Độ bền về 0 thì hệ thống tự chuyển về kiếm thường ngay lúc đó và phát weapon_equipped với kiếm thường để chỉ huy, HUD và VFX cập nhật; việc tự chuyển không bắt đầu hồi chiêu đổi vũ khí. Cây độ bền 0 vẫn nằm trong owned_weapons nhưng không trang bị được (phím F bỏ qua nó, vòng chọn và panel hiện khóa) cho tới khi được sửa | MVP |
| WPN-18 \[MVP] | **Sửa bằng Mithril.** Sửa được bất cứ lúc nào trong trận, kể cả cây đang cầm, từ nút sửa trong panel vũ khí. Mỗi lần sửa tốn 1 Mithril và cộng weapon_repair_per_mithril (khởi điểm 10) độ bền, kẹp ở max_durability. Từ chối, không trừ Mithril, khi: độ bền đã đầy, không đủ Mithril, chỉ huy đang ở Hazard Trial. Giao dịch nguyên tử như MTH-11. Mithril dùng chung với sửa thành, người chơi tự chọn tiêu vào đâu (mục 3.9.3). Phát weapon_durability_changed (mục 6.9) | MVP |
| WPN-19 \[MVP] | **Hồi chiêu đổi vũ khí.** Sau mỗi lần đổi do người chơi (phím F, vòng chọn, panel vũ khí) bắt đầu weapon_swap_cooldown (khởi điểm 30 s game time, GameConfig), chạy theo game time và dừng khi Pause hoặc intro boss. Đang hồi thì mọi yêu cầu đổi bị từ chối: ô đổi vũ khí rung nhẹ, panel vũ khí báo số giây còn lại. Tự chuyển về kiếm thường khi hư hỏng (WPN-17) và nhận vũ khí từ boss (WPN-14) không bắt đầu hồi chiêu | MVP |
| WPN-20 \[MVP] | **Phím F và vòng chọn vũ khí.** Bấm F rồi thả trước weapon_wheel_hold (khoảng 0.25 s): trang bị vũ khí kế tiếp trong túi theo thứ tự owned_weapons, bỏ qua cây hư hỏng; không còn cây nào khác dùng được thì không đổi. Giữ F từ weapon_wheel_hold trở lên: mở vòng chọn vũ khí cùng cấu trúc với vòng chọn tại slot, số ô bằng số vũ khí đang có (2 đến 6), vòng chia đều theo số ô; thả F khi đang rê vào ô nào thì trang bị cây đó; thả ngoài ô hoặc thả vào cây đang cầm thì không đổi; ô cây hư hỏng mờ đi có icon ổ khóa và không chọn được. Chỉ có kiếm thường thì F không làm gì. Ở góc nhìn thứ ba, mở vòng thì con trỏ hiện, đóng vòng thì con trỏ khóa lại. Giao diện ở mục 4.1.3 | MVP |

## 3.6 Fortress, Build slot, Grid và Tower

### 3.6.1 Fortress

Thực thể duy nhất, cố định, không xây, không bán, không di chuyển. HP là HP chung của cả run. Trên arena, Fortress đứng ở (-19.4, 0, 0), mặt cổng ở x = -16.9 (mục 3.6.2).

| **Tham số** | **Giá trị** | **Ghi chú** |
| --- | --- | --- |
| fortress_max_hp | 1000 | Cộng meta FORT_HP (+5% mỗi cấp). Sửa thành tính theo % nên mỗi lần sửa luôn hồi cùng tỷ lệ (REP-08) |
| fortress_armor_pct | 0% | Luôn 0% ở MVP. Trần 60% chỉ dự phòng cho nâng cấp thành \[Could] |
| fortress_melee_slots | 12 | Vị trí quân cận chiến đánh cùng lúc |
| emg_repair_heal_pct | 20% + 3% × cấp EMG_REPAIR, tối đa 29% | HP hồi mỗi lần sửa thành, tính trên fortress_max_hp hiệu dụng (REP-08) |
| repair_mithril_cost | 1 | Mithril tốn cho một lần sửa thành (GameConfig, REP-08) |
| emg_repair_charges_start, emg_repair_charges_max | 3, 3 | Lượt sửa đầu run và trần lượt (REP-11) |
| emergency_repair_cooldown | 60 s game time | Hồi chiêu sau mỗi lần sửa, chạy xuyên wave (REP-08) |
| low_hp_warning_pct | 25% | Dưới ngưỡng này viền thanh HP Thành sáng đỏ phập phồng (FORT-07) |

fortress_damage = raw × (1 - fortress_armor_pct) × ward_mult, làm tròn lên một lần ở cuối, tối thiểu 1 (trừ TRUE). ward_mult = 0.75 khi BUFF_WARD \[Should] đang hoạt động, ngược lại 1. BUFF_WARD là hệ số giảm sát thương độc lập, không cộng vào fortress_armor_pct nên không chịu trần APL-03. Grunt, Brute đứng ở melee_slot dọc tường. Archer bắn Fortress khi không còn mục tiêu ưu tiên. Boss đánh thường (kể cả khi Cuồng nộ, ENR-02).

**Sửa thành:** từ v3.0, Emergency repair và sửa bằng Mithril gộp thành một hành động duy nhất, làm được ngay trong trận (không còn khóa PREP, không còn chỉ ở Commander mode, không còn miễn phí). Hai chỗ bấm: nút tròn sửa khẩn cấp trên HUD (phím R) và nút Sửa thành trong panel Fortress (mục 4.1). Hai nút gọi cùng một hàm, cùng điều kiện, cùng kết quả, nên luôn cùng trạng thái hiển thị.

| **ID** | **Sửa chữa** |
| --- | --- |
| REP-03 | Không có regen tự nhiên ở MVP |
| REP-08 \[MVP] | **Một lần sửa thành.** Chạy khi đủ cả ba điều kiện: (1) **còn lượt sửa**: emg_repair_charges > 0 và hồi chiêu sửa thành bằng 0; (2) **có Mithril**: mithril ≥ repair_mithril_cost (1); (3) **Hero ở gần thành** (REP-12). Mỗi lần sửa, trong cùng một lượt xử lý: trừ 1 lượt, trừ repair_mithril_cost Mithril, hồi floor(emg_repair_heal_pct × fortress_max_hp) HP Fortress (kẹp ở max), bắt đầu hồi chiêu emergency_repair_cooldown (60 s game time, chạy xuyên wave, không giảm được bằng meta hay vật phẩm). Hai nút sửa dùng chung một hàm; hàm trả danh sách lý do từ chối để HUD và panel Fortress hiện đúng (mục 4.1). Giao dịch nguyên tử như BLD-12 |
| REP-09 \[MVP] | **Từ chối không tốn gì.** Thiếu điều kiện nào của REP-08 thì từ chối: không trừ lượt, không trừ Mithril, không bắt đầu hồi chiêu. Thiếu nhiều điều kiện cùng lúc thì trả đủ các lý do thiếu (NO_CHARGE, NO_MITHRIL, NOT_NEAR_FORTRESS). Lượt đang hồi chiêu dùng chung lý do NO_CHARGE (số giây hồi hiện trên nút). Chữ hiển thị: "Không đủ lượt sửa", "Không đủ mithril (<số Mithril đang có>)", "Hãy di chuyển đến gần thành trì để sửa chữa" |
| REP-10 \[MVP] | **Từ chối khác**, cũng không tốn gì: đang Pause (mọi lý do của TIME-14, kể cả intro boss và lúc panel chỉ đọc đang mở), Fortress đã vỡ, Fortress đầy HP (lý do FULL, chữ "Thành đang đầy máu"). Fortress thiếu ít hơn emg_repair_heal_pct vẫn cho sửa, HP kẹp ở max |
| REP-11 \[MVP] | **Lượt sửa.** Đầu run có emg_repair_charges_start (3) lượt, trần emg_repair_charges_max (3), không lưu giữa các run. Boss ngoài map chết (kể cả sau Cuồng nộ) thì cộng 1 lượt **ngay lúc boss chết**, kẹp ở trần, lượt thừa bị bỏ; không chờ wave được clear (clear tuần tự có thể muộn hơn lúc boss chết, mục 3.3). Boss trong phòng Hazard Trial không cộng lượt (mục 3.15). Có lượt mới thì toast vàng "Sửa khẩn cấp +1 ({value}/{max})" (mục 4.3) |
| REP-12 \[MVP] | **Vùng gần thành.** Hero ở Commander mode luôn tính là gần thành (Command Post cách tâm vùng khoảng 7.5 m nên nằm ngoài vùng). Hero ở Frontline gần thành khi vị trí lúc bấm nằm trong vùng ReturnZone (trụ bán kính 5 m quanh (-14, 2, 0) trên arena, đọc từ CylinderShape3D của marker). Đây cũng là vùng đổi chế độ nhanh (mục 3.5.5); module đổi chế độ cung cấp một hàm công khai trả lời "Hero đang gần thành" (gồm cả hai trường hợp) để Emergency repair, HUD và panel Fortress dùng chung, không dò vùng riêng. Hero trong phòng Hazard Trial không bao giờ gần thành nên không sửa được, không cần luật riêng; phòng Hazard phải nằm ngoài vùng này. Luật đổi chế độ không đổi: vùng chỉ được dùng chung cho sửa thành |
| REP-13 \[MVP] | **Không phải nguồn hồi khác.** Trạm hồi phục không sửa được (HLT-21). Sửa thành không hồi tower |

| **ID** | **Edge case Fortress** | **Xử lý** |
| --- | --- | --- |
| FORT-01 | Quá 12 quân muốn đánh | Dư đứng hàng chờ, quay sang mục tiêu khác nếu có |
| FORT-02 | Nhiều sát thương làm HP dưới 0 cùng frame | Chốt fortress_hp = 0 một lần, phát fortress_destroyed một lần |
| FORT-03 | Sát thương âm hoặc hồi vượt max | Kẹp trong \[0, fortress_max_hp] |
| FORT-04 | Meta FORT_HP giữa hai run | Áp khi RunLoading, HP khởi đầu luôn đầy |
| FORT-05 | Fortress bị đánh lúc PREP | Không xảy ra: PREP chỉ có khi map không còn quân (mục 3.3). Đạn đã rời nòng trước đó vẫn trúng bình thường |
| FORT-07 \[MVP] | Fortress dưới low_hp_warning_pct (25%) | Viền thanh HP Thành trên HUD sáng đỏ phập phồng (mục 4.1.3), không toast, không gợi ý theo pha. Nút sửa thành tự sáng khi đủ ba điều kiện của REP-08 |
| FORT-08 \[MVP] | Fortress bị đánh khi Hero ở Hazard Trial | Trận chính chạy tiếp, thanh HP Thành vẫn hiện, toast cam "Thành đang bị tấn công" tối đa một lần mỗi hazard_fortress_alert_cooldown (10 s). Fortress vỡ lúc đó thì thua như thường (mục 3.15) |

### 3.6.2 Build slot và Grid

Vị trí xây gồm hai loại, đều là slot theo nghĩa của các luật SLOT bên dưới:

- **Slot WALL** (W1-W4): Marker3D trên tường Fortress với slot_id, zone, allowed_types, position, facing. Trên arena, bốn marker được đặt lên bốn bệ (pad) của mô hình thành lúc nạp level, nên tọa độ lấy từ mô hình thành, không ghi tay trong scene.
- **Ô grid (zone GROUND)**: mặt đất trước cổng thành được chia thành ô vuông grid_cell_size (2 m), hai ô kề nhau cách nhau grid_cell_gap (0.5 m), tức bước ô 2.5 m. Lúc nạp level, GroundGrid đọc Resource GridData của map và sinh sẵn một slot cho mỗi ô hợp lệ (cùng scene slot với WALL), gán slot_id = cell_id, zone GROUND, position = tâm ô, facing hướng về phía lối spawn chính, allowed_types để trống (theo zone). Sau bước này mỗi ô là một slot bình thường: có trạng thái, bấm được, nhận tower, bị phá, xây lại như slot WALL. Không có làn cấm xây; đường đi cho quân được giữ bằng luật cấm chặn kín (GRID-07).

**Grid của arena** (`levels/arena/arena_grid_data.tres`): gốc (-13, 0, 0); 9 cột theo hướng +X từ phía cổng (tâm cột x = -13 + 2.5c, từ -13 đến 7); 9 hàng theo trục Z (tâm hàng z = -10 + 2.5r, từ -10 đến 10, hàng giữa là hàng 4 ở z = 0). Bỏ trống 13 ô chồng lên vùng ReturnZone (cột 0 hàng 2-6, cột 1 hàng 2-6, cột 2 hàng 3-5), còn 68 ô. Grid nằm ở phần giữa sân đấu trước cổng thành, cách xa cả ba vùng spawn (mục 3.7.5). Map khác dùng GridData riêng.

Tổng công trình tối đa là 7: 4 slot WALL cộng tối đa max_ground_buildings (3) công trình trên grid. Ngưỡng đo hiệu năng (ACP-01, TWR-15) tính theo 7 công trình.

| **Zone** | **ID** | **Số vị trí** | **Loại cho phép (MVP)** | **Ghi chú** |
| --- | --- | --- | --- | --- |
| WALL | W1-W4 | 4 slot | Tháp cung (Arrow), Tháp pháo (Cannon) | Trên tường Fortress, an toàn với quân cận chiến. W2 là slot mặc định của Cannon có sẵn (starter_cannon_slot) |
| GROUND | Ô grid G_c_r | 68 ô trên arena, tối đa 3 công trình (max_ground_buildings) | Tháp cung, Tháp pháo, Barricade, Trạm hồi phục | Phần giữa sân đấu trước cổng. Arrow có sẵn đứng ở ô starter_arrow_slot (G_3_4, tâm (-5.5, 0, 0)) và tính vào max_ground_buildings, nên người chơi còn 2 chỗ đất tự xây |

Barricade và Trạm hồi phục không đặt được ở WALL (HLT-01). Bẫy \[Should] dùng ô grid, chiếm một ô. Nếu sau này cần luật riêng cho một phần mặt đất, thêm trường zone cho từng ô trong GridData, không đổi cell_id.

Bố cục grid của mỗi map do Level khai báo trong GridData (gốc, số cột, độ lệch từng hàng, danh sách ô bỏ trống). StartPack \[Should] trỏ tới ô bằng cell_id (GRID-01). Đổi map thì sửa GridData.

| **Tham số** | **Giá trị** | **Ghi chú** |
| --- | --- | --- |
| grid_cell_size | Theo GameConfig (mục 6.3), khởi điểm 2 m | Mỗi công trình chiếm đúng 1 ô |
| grid_cell_gap | Theo GameConfig, khởi điểm 0.5 m | Khoảng trống giữa hai ô kề nhau; bước ô 2.5 m |
| Cột, hàng | Theo GridData. Arena: 9 cột (cột 0 sát cổng nhất, đi theo +X), 9 hàng (row_offsets -10 đến 10, bước 2.5 m) | Chỉ số dùng trong cell_id (GRID-01) |
| Ô bỏ trống | Theo GridData. Arena: 13 ô quanh ReturnZone | Không sinh slot (GRID-03) |
| max_ground_buildings | Theo GameConfig (mục 6.3), khởi điểm 3 | Trần cố định suốt run. Ô RUINED cũng chiếm chỗ (GRID-04) |
| grid_min_gap_to_command_post | 3.0 m | GRID-03 |
| slot_wheel_range | 2.5 m | Khoảng cách tối đa từ chân Hero tới tâm slot để mở vòng chọn ở Frontline (BLD-17) |

| **ID** | **Luật** |
| --- | --- |
| SLOT-01 | Mỗi slot (slot WALL hoặc ô grid) chứa tối đa 1 công trình. Trạng thái: EMPTY, OCCUPIED, RUINED. Slot RUINED nhớ ruined_type và ruined_level của tower vừa mất (SLOT-08) |
| SLOT-02 | RUINED hoạt động như trống (xây được) nhưng hiện đống đổ nát, có collision và obstacle, và còn nhớ loại, cấp của tower đã mất (SLOT-08). Ô grid RUINED vẫn chiếm 1 chỗ trong trần max_ground_buildings (GRID-04) cho tới khi được xây lên hoặc dọn (CLR-05). Đống đổ nát tính là vật cản khi kiểm chặn kín đường (GRID-07) |
| SLOT-04 | \[Could] Thêm slot WALL chỉ cần thêm marker và dữ liệu; thêm ô grid chỉ cần sửa GridData |
| SLOT-05 | Vị trí slot WALL và cell_id của ô grid cố định qua các run. Kiểm tra lúc nạp level: đủ W1-W4, tiền tố slot_id (W cho WALL, G cho GROUND) khớp zone, không trùng slot_id, starter_cannon_slot là slot WALL có thật, starter_arrow_slot là ô grid hợp lệ (không nằm trong vùng spawn nào, return_zone, vùng cấm quanh boss_melee_point của GRID-08 hay quá gần command_post) \[LOG] |
| SLOT-07 | Vật che tầm nhìn dùng shader xuyên thấu (MSE-05) |
| SLOT-08 | Ghi nhớ khi tower bị phá: slot RUINED lưu ruined_type và ruined_level, là loại và cấp của tower trước khi bị phá, để xây lại giữ cấp (BLD-07). ruined_type và ruined_level bị xóa khi xây bất kỳ công trình nào lên slot hoặc khi dọn đổ nát (CLR-05). Slot RUINED không bán được. Mất mức nhớ khi xây đè là chủ đích: xây lại một lần hay xây cấp 1 rồi nâng có cùng tổng gold (BLD-07) nên người chơi không thiệt. |
| SLOT-09 \[MVP] | **Vòng sáng slot do người chơi bật** (không còn gắn với pha hay chế độ). Vòng sáng trên slot và lưới ô grid chỉ hiện khi người chơi bật bằng phím H (action slot_highlight_toggle; bảng phím mục 4.2.1); mặc định tắt khi vào run. Khi đang mở panel Xây hoặc vòng chọn thì luôn hiện. Khi hiện ở Commander mode: vòng sáng trên mọi slot còn thao tác được (xây, nâng, bán, Thu hồi, dọn) và lưới ô grid; khi đủ max_ground_buildings, ô grid EMPTY hiện màu khóa. Ở Frontline: slot nằm trong slot_wheel_range của Hero vẫn sáng dù đang tắt, báo slot đó mở được vòng chọn (BLD-17). Hover trắng (lấy từ hovered_changed của SelectionController), chọn vàng nâu; shader `systems/build/slot_ring.gdshader`, chỉnh ở `art/materials/slot_ring.tres`. Biểu tượng vẽ trên cùng (MSE-04). Vòng sáng không che quân (MSE-05) |

| **ID** | **Luật grid** |
| --- | --- |
| GRID-01 | Mỗi ô có cell_id ổn định dạng G_c_r: G là zone GROUND, c là chỉ số cột, r là chỉ số hàng (ví dụ G_3_4, G_5_0), là slot_id của slot sinh ra ở ô đó. RunState, save và StartPack trỏ tới ô bằng cell_id |
| GRID-02 | Mọi slot ô grid được sinh một lần lúc nạp level, trước khi hệ thống Tower & Build thu thập danh sách slot, và tồn tại suốt run kể cả khi EMPTY. Không tạo hay xóa slot ô grid giữa run |
| GRID-03 | GridData chỉ chứa ô mặt đất, và toàn bộ ô nằm ngoài mọi vùng spawn (nhóm spawn_zone, mục 3.7.5), return_zone và cách command_post ≥ grid_min_gap_to_command_post. Ô vi phạm hoặc nằm trong danh sách bỏ trống của GridData không được sinh slot; ô vi phạm ghi lỗi \[LOG] |
| GRID-04 | Phân biệt hai giá trị. **Trần** max_ground_buildings (3) cố định suốt run, không thao tác nào làm trần tăng hay giảm. **Số chỗ đã dùng** ground_used là số ô grid đang OCCUPIED hoặc RUINED, luôn ≤ trần. Khi ground_used = trần thì mục xây trên ô EMPTY xám kèm lý do (BLD-08). Xây trên ô RUINED (xây lại hoặc xây loại khác) không bị chặn vì ô đó đã chiếm chỗ. Bán (SELL-03), Thu hồi (SELL-10) hoặc dọn đổ nát (CLR-02) trên ô grid làm ground_used giảm 1, tức trả lại 1 chỗ |
| GRID-05 | Collider chọn (pickable) của ô grid nhỏ hơn ô một chút (mặc định 1.9 m với ô 2 m) để không chồng lên ô bên cạnh (MSE-02) |
| GRID-06 | Lưới ô, vòng sáng và collider chọn của ô grid không nằm trong nhóm nguồn bake navmesh. Thân công trình đang đứng trên ô grid (tower, Barricade, Trạm hồi phục) và đống đổ nát của ô grid RUINED thì nằm trong nhóm nguồn bake, để navmesh của quân thường và của agent lớn đi vòng chúng (GRID-09) |
| GRID-07 \[MVP] | **Cấm chặn kín đường.** Lúc xác nhận xây trên ô grid EMPTY (kể cả xây loại khác lên ô RUINED), kiểm tra còn đường đi từ **mọi vùng spawn** (ba lối của arena, mục 3.7.5) tới cổng Fortress, và từ vùng spawn chính (spawn_zone_main) tới boss_melee_point (BOSS-40, thiếu marker thì dùng điểm dự phòng của BOSS-40), khi coi mọi ô OCCUPIED, RUINED và ô định xây là vật cản (đống đổ nát và Barricade cũng là vật cản). Với đích boss_melee_point, đường phải đưa được tâm agent lớn tới đúng điểm đó. Mất một trong các đường trên thì từ chối giao dịch, không trừ gold, lý do BLOCKS_PATH; mục xây hiện xám kèm "Đường đi sẽ bị chặn" (BLD-10, HUD-05). Đường phải đủ rộng cho agent lớn của boss (path_check_min_width, mặc định 3.2 m bằng hai lần bán kính nav_layer_large, BOSS-03). Kiểm bằng hàm thuần trên lưới ô của GridData (hàm kiểm không đọc hay bake navmesh; navmesh chỉ được bake lại sau khi giao dịch xong, theo GRID-09), nguyên tử như BLD-12. Xây lại cùng chỗ (BLD-07) không bao giờ làm đổi tập vật cản nên không cần kiểm |
| GRID-08 \[MVP] | **Vùng cấm xây quanh điểm đứng của Bulwark.** Ô grid có điểm gần nhất (theo hình vuông grid_cell_size của ô) cách boss_melee_point dưới boss_point_clear_radius (GameConfig, khởi điểm 3.2 m, bằng hai lần bán kính nav_layer_large 1.6 m: thân boss cộng một khoảng trống bằng thân boss để agent lớn tiến vào và quay mặt) thì không được sinh slot: bỏ lúc nạp như GRID-03 và ghi \[LOG]. Trên arena, boss_melee_point ở (-15, 0, 0), cách mặt cổng khoảng 1.9 m. Thiếu marker thì vùng cấm tính quanh điểm dự phòng của BOSS-40. starter_arrow_slot không được nằm trong vùng này (SLOT-05). Cùng với đích boss_melee_point của GRID-07, luật này bảo đảm Bulwark luôn tới được điểm đứng và Stomp chạm Fortress dù người chơi xây thế nào |
| GRID-09 \[MVP] | **Bake lại navmesh khi vật cản trên ô grid đổi.** Mỗi khi một ô grid đổi trạng thái (xây, xây lại, bán, Thu hồi, dọn đổ nát, tower thành RUINED, reset đầu run), bake lại navmesh của quân thường và navmesh agent lớn (nav_layer_large) từ nhóm nguồn bake (GRID-06). Bake chạy trên luồng phụ; mọi thay đổi trong cùng một frame gộp thành một lần bake, có thay đổi mới khi đang bake thì bake thêm một lần sau khi xong. Slot WALL không gây bake. Vì xây được giữa combat, quân đang đi trên map tự lấy đường mới khi navmesh đổi. Lý do: navmesh bake sẵn không biết công trình, quân lao vào khe 0.5 m giữa hai công trình ở ô kề nhau mà né tránh coi là kín nên đứng kẹt. GRID-07 vẫn là luật quyết định được xây hay không |

### 3.6.3 Tower

Tháp cung (Arrow), Tháp pháo (Cannon), Barricade và Trạm hồi phục đều có cấp 1 đến tower_max_level (36): cấp 1 khi xây, nâng từng cấp một. Tên hiển thị trong game là Tháp cung, Tháp pháo, Barricade, Trạm hồi; id dữ liệu giữ arrow, cannon, barricade, heal_station. Giá và chỉ số của từng cấp nằm trong bảng cân bằng (sheet tower, mục 6.10) và được sinh thành TowerData của từng loại cùng dữ liệu theo cấp. Cấp 1 (giá trị khởi điểm) đủ để viết logic và test; các cấp sau lấy từ bảng. Nâng lên bậc 2 (cấp 13) và bậc 3 (cấp 25) bị giới hạn theo Cấp Chỉ huy (FRT-03, UPG-06).

| **Loại** | **Chỉ số thay đổi theo cấp (cột trong bảng)** | **Cấp 1 (khởi điểm, theo bảng cân bằng hiện tại)** |
| --- | --- | --- |
| **Tháp cung (Arrow)** (đơn mục tiêu, bắn được mục tiêu bay, PIERCE) | cost, damage, fire_rate, range, hp | 20 gold, 10 sát thương, 1.0/s, 14 m, 120 HP |
| **Tháp pháo (Cannon)** (sát thương lan, chỉ mặt đất, BLAST) | cost, damage, fire_rate, range_max (range_min cố định 4 m), blast_radius, hp | 50 gold, 35 sát thương, 0.4/s, 4-12 m, nổ 2.5 m, 150 HP |
| **Barricade** (tank building, không tấn công) | cost, hp, aggro_weight | 80 gold, 300 HP, aggro_weight 1.0 |
| **Trạm hồi phục** (không tấn công, mục 3.6.6) | cost, hp (kho) | 120 gold, kho 300 HP |

| **ID** | **Bậc model** |
| --- | --- |
| TWR-17 \[MVP] | **Ba bậc model.** Cấp 1 đến 12 dùng model bậc 1, cấp 13 đến 24 model bậc 2, cấp 25 đến 36 model bậc 3 (ranh giới tower_tier2_level = 13, tower_tier3_level = 25 trong GameConfig). TowerData của mỗi loại giữ ba scene model. Nâng qua ranh giới bậc thì đổi model ngay, phát slot_changed (EVB-13) như mọi lần nâng. Đống đổ nát dùng chung một model cho mọi loại và mọi bậc (quyết định đã chốt). Panel và tooltip ghi tên kèm bậc bằng số La Mã (ví dụ "Tháp cung II") và số cấp thật |

Ai đánh được tower: tower trên ô grid (kể cả Trạm hồi phục) và Barricade bị mọi loại quân theo bảng ưu tiên. Tower WALL chỉ bị Archer, Sniper, boss có is_ranged, Bat và sát thương AoE, không bị quân cận chiến mặt đất.

| **ID** | **Hồi HP, phá hủy** |
| --- | --- |
| TWR-02 | HP = 0: vào RUINED, hủy projectile chưa rời nòng, không rơi thưởng, ghi ruined_type và ruined_level (SLOT-08) |
| TWR-03 | Tower bị phá không hoàn tiền. Xây lại giữ nguyên cấp đã có, giá bằng tổng cost từ cấp 1 đến cấp đó theo TowerData (SLOT-08, BLD-07) |
| TWR-04 | Projectile đã rời nòng vẫn bay tiếp đến khi va chạm hoặc hết tầm |
| TWR-18 \[MVP] | **Hồi HP theo thưởng PREP.** Không còn hồi đầy đầu mỗi PREP. Khi PREP có điều kiện bắt đầu (map sạch trước khi wave sau spawn, mục 3.3), mọi tower đang OCCUPIED hồi floor(prep_tower_heal_pct × max_hp) (0.35), kẹp ở max_hp, một lần cho mỗi lần PREP bắt đầu. Ngoại lệ: Trạm hồi phục không bao giờ tự hồi (HLT-21). Tower RUINED không hồi. Đếm ngược trước wave 1 không có thưởng PREP. Không có cách hồi tower nào khác trong trận ngoài nâng cấp (UPG-02) |

### 3.6.4 Xây, nâng cấp, bán, Thu hồi, dọn đổ nát

Từ v3.0 mọi thao tác xây dựng làm được ngay trong trận, vào bất kỳ pha nào của wave (kể cả lúc boss còn sống và lúc PREP), theo một điều kiện chung (BLD-13). Cách thao tác chia theo chế độ của chỉ huy:

- **Commander mode** (camera góc trên xuống): click thẳng vào slot hoặc tower. Dock bên phải mở panel của thứ vừa chọn: panel Xây cho slot EMPTY hoặc RUINED, panel Tháp cho tower (gồm cả Trạm hồi phục). Không dùng vòng chọn (BLD-16).
- **Frontline:** phải chạy Hero tới slot, giữ phím tương tác slot để mở **vòng chọn** (wheel) với bốn ô Xây, Nâng cấp, Bán, Thu hồi. Không thao tác từ xa bằng click (BLD-17, BLD-18).

**Luồng xây:** chọn slot EMPTY hoặc RUINED (slot WALL hoặc ô grid), hiện danh sách loại cho phép (panel Xây hoặc vòng Xây), rê vào một loại để xem trước (ghost preview kèm vòng tầm bắn), xác nhận (kiểm tra điều kiện chung, gold, trần, chặn kín đường và quân trong ô với ô grid, trừ gold, tạo tower; animation dựng 0.5 s chỉ là hiệu ứng, tower hoạt động ngay). Không có di chuyển hay hoán đổi tower: người chơi tự chọn loại và slot khi xây; đặt nhầm thì dùng Thu hồi trong 30 s đầu (SELL-10).

| **ID** | **Xây** | **Xử lý** |
| --- | --- | --- |
| BLD-01 | Không đủ gold | Nút xám, hiện giá và số thiếu (ở vòng chọn: ô mờ, có ổ khóa, ẩn giá, BLD-18) |
| BLD-03 | Bấm nhiều lần trên một slot | Khóa slot khi đang xử lý |
| BLD-06 | Slot không hợp lệ với loại tower | Panel Xây không liệt kê loại đó; vòng Xây vẫn hiện đủ bốn ô nhưng ô đó bị khóa (BLD-18) |
| BLD-07 | Xây lại ở slot RUINED | Danh sách xây của slot RUINED (panel Xây hoặc vòng Xây) đặt loại cũ lên đầu: "\[tên] \[bậc] · xây lại", tạo ngay tower đó ở đúng cấp n với giá rebuild_cost = tổng cost cấp 1 đến cấp n của loại đó trong TowerData (hệ số 1.00, tính theo dữ liệu, không theo invested_gold hay giá bán). Đây chỉ là tiện ích thao tác: tổng gold bằng xây cấp 1 rồi nâng lần lượt. Các loại khác ở cấp 1 vẫn còn. Kiểm tra gold >= rebuild_cost rồi trừ, nguyên tử như BLD-12. Không đủ gold: như BLD-01. Tower xây lại đầy HP, target_priority về mặc định (CMD-06), invested_gold = rebuild_cost, bắt đầu cửa sổ Thu hồi mới (SELL-10) |
| BLD-08 | Xây trên ô grid EMPTY khi grid đã đủ max_ground_buildings | Các mục xây thường xám kèm lý do "Đã đủ 3 công trình trên mặt đất". Chỉ bán (SELL-03), Thu hồi (SELL-10) hoặc dọn đổ nát (CLR-02) mới trả lại chỗ (ground_used giảm 1); ô RUINED chưa dọn vẫn chiếm chỗ. Kiểm tra trần lại ngay lúc xác nhận, nguyên tử như BLD-12 (GRID-04) |
| BLD-09 | Xây Trạm hồi phục khi đã đủ heal_tower_max_count | Mục xây xám kèm lý do "Tối đa 2 Trạm hồi phục". Đếm cả ô OCCUPIED và RUINED (HLT-02). Kiểm tra lại ngay lúc xác nhận, nguyên tử như BLD-12 |
| BLD-10 \[MVP] | Xây trên ô grid làm mất đường đi | Từ chối với lý do BLOCKS_PATH theo GRID-07, không trừ gold. Ghost preview hiện màu cấm kèm tooltip "Đường đi sẽ bị chặn". Kiểm tra lại ngay lúc xác nhận, nguyên tử như BLD-12 |
| BLD-11 \[MVP] | Xây trong lúc tutorial chưa xong (tutorial_done = false) | Chỉ hai slot mặc định sáng; slot starter_arrow_slot chỉ cho Tháp cung, slot starter_cannon_slot chỉ cho Tháp pháo, giá 0 gold, invested_gold = 0 và is_starter = true như trụ có sẵn (SELL-09). Mọi slot khác khóa kèm lý do "Làm theo hướng dẫn" cho tới khi xây xong cả hai (TUT-18) |
| BLD-12 \[MVP] | Giao dịch nguyên tử | Mọi giao dịch xây dựng (xây, xây lại, nâng, bán, Thu hồi, dọn đổ nát) và sửa thành hoàn tất trọn trong một lượt xử lý hoặc bị từ chối, không có trạng thái dở. Lúc xác nhận kiểm tra lại mọi điều kiện (điều kiện chung BLD-13, gold, trần, chặn đường, quân trong ô, trạng thái slot), vì trận vẫn chạy trong lúc người chơi đang chọn hoặc hộp xác nhận đang mở. Điều kiện không còn đúng thì từ chối, không trừ gì, báo lý do |
| BLD-13 \[MVP] | Điều kiện chung của thao tác xây dựng | Áp cho xây, xây lại, nâng, bán, Thu hồi, dọn đổ nát, đổi target priority: game không Pause (mọi lý do của TIME-14, kể cả intro boss), Hero không ở trong Hazard Trial. Không phụ thuộc pha của wave: làm được ở đếm ngược trước wave 1, khi wave đang chạy, khi boss còn sống, lúc PREP |
| BLD-14 \[MVP] | Vào Hazard Trial hoặc game Pause khi vòng chọn hoặc panel Xây, Tháp đang mở | Vào Hazard: đóng vòng chọn, panel Xây, Tháp và hộp xác nhận, hủy lựa chọn chưa xác nhận. Pause (kể cả intro boss): vòng chọn đóng (input gameplay bị chặn), panel giữ nguyên nhưng nút giao dịch xám tới khi hết Pause. Gọi wave kế tiếp không đóng gì |
| BLD-15 \[MVP] | Quân trong ô | Xây lên ô grid (kể cả xây lại, xây loại khác lên ô RUINED) bị từ chối khi có quân địch sống đứng trong ô hoặc trong build_enemy_clearance (1.5 m) quanh mép ô, lý do ENEMY_IN_CELL, mục xây xám kèm "Có quân địch quá gần". Kiểm lại lúc xác nhận (BLD-12) vì quân có thể đi vào ô trong lúc người chơi đang chọn trụ. Slot WALL không bị kiểm |
| BLD-16 \[MVP] | Thao tác ở Commander mode | Click vào slot hoặc tower (pick theo MSE-02) mở panel tương ứng trong dock bên phải (mục 4.1.4): slot EMPTY hoặc RUINED mở panel Xây (slot RUINED có loại cũ đầu danh sách theo BLD-07 và nút "Dọn đổ nát · Miễn phí"), tower mở panel Tháp (Nâng cấp, Bán, Thu hồi trong cửa sổ, target priority). Dock chỉ hiện một panel một lúc; chọn thứ khác thì đổi panel |
| BLD-17 \[MVP] | Vòng chọn ở Frontline | Hero đứng cách tâm slot không quá slot_wheel_range, giữ phím G (action slot_wheel) đủ slot_wheel_hold (0.25 s) thì mở vòng chọn ở giữa màn hình: bốn ô chia theo dấu + (Xây, Nâng cấp, Bán, Thu hồi), luôn hiện đủ bốn ô. Ô dùng được ghi số vàng (giá nâng cấp, số vàng nhận lại khi Bán hoặc Thu hồi) bằng số màu vàng kèm icon vàng của game, không viết chữ "vàng". Ô không dùng được mờ đi, có icon ổ khóa, ẩn số vàng. Khóa: Xây khóa khi slot có tower; Nâng cấp, Bán, Thu hồi khóa khi slot EMPTY; Nâng cấp khóa khi MAX, thiếu gold hoặc chưa đủ Cấp Chỉ huy (UPG-06); Bán khóa với trụ có sẵn trước wave mở bán (SELL-09); Thu hồi khóa khi ngoài cửa sổ hoặc tower đã được dùng (SELL-10). Slot RUINED: ô Xây vẫn ghi "Xây", ô Bán đổi thành "Dọn đổ nát" (miễn phí), Nâng cấp và Thu hồi khóa. Ô Thu hồi đếm ngược cửa sổ bằng lớp phủ trong suốt quét từ mép ngoài vào, không hiện số giây; phủ kín hoặc tower đã được dùng thì ô chuyển sang khóa. Giữa vòng ghi "Slot" và tên tower kèm cấp ("Trống" với slot EMPTY, "Đổ nát · \[tên] \[bậc]" với slot RUINED). Esc đóng vòng; Hero rời slot_wheel_range hoặc bị Stun cũng đóng vòng. Không mở vòng ở Commander mode. Con trỏ khi mở vòng theo mục 4.2 |
| BLD-18 \[MVP] | Vòng Xây | Chọn ô Xây thì vòng chuyển sang danh sách bốn loại tower, cùng kiểu vòng bốn ô: mỗi ô có icon tower của game, tên trong game và giá xây cấp 1 (với loại cũ của slot RUINED là giá xây lại và bậc cũ, BLD-07); giữa vòng ghi "Xây trụ" và số gold đang có. Loại không xây được (thiếu gold, không hợp loại slot, đủ trần BLD-08, BLD-09) thì icon và tên mờ, có ổ khóa nhỏ, ẩn giá. Rê vào ô thì hiện ghost và vòng tầm xem trước; click để xây (kiểm theo BLD-10, BLD-12, BLD-15). Bấm ô giữa vòng thì quay lại vòng chọn chính; Esc đóng vòng. Thứ tự ô không quy định |
| BLD-19 \[MVP] | Hộp xác nhận Bán và Thu hồi | Bấm Bán hoặc Thu hồi (nút trong panel Tháp hay ô trong vòng chọn) thì hiện hộp xác nhận trong dock: "Bán \| Thu hồi \[tên] \[bậc]? Nhận +N", dòng "Game vẫn chạy trong lúc hộp này mở.", nút xác nhận và "Hủy". Game không dừng khi hộp mở. Xác nhận thì kiểm lại theo BLD-12 (tower có thể đã bị phá, cửa sổ Thu hồi có thể đã hết: khi đó Thu hồi bị từ chối, người chơi chọn lại Bán). Không có hoàn tác sau khi bán |

| **ID** | **Nâng cấp** |
| --- | --- |
| UPG-01 | Tốn gold theo bảng cấp kế (cost của cấp n + 1 trong TowerData). Mỗi lần bấm Nâng cấp (nút trong panel Tháp hoặc ô Nâng cấp của vòng chọn), công trình tăng ngay một cấp, và phải đủ điều kiện Cấp Chỉ huy khi qua ranh giới bậc (UPG-06). Theo điều kiện chung BLD-13 |
| UPG-02 | Giữ target_priority, HP hồi đầy theo max_hp mới. Ngoại lệ: Trạm hồi phục chỉ cộng phần max_hp tăng thêm vào kho, không hồi đầy (HLT-21) |
| UPG-03 | Cấp tower_max_level (36): hiện "MAX" |
| UPG-04 | Không nâng được tower RUINED |
| UPG-05 | Không đủ gold: như BLD-01 |
| UPG-06 \[MVP] | Nâng lên cấp tower_tier2_level (13) yêu cầu commander_level ≥ tower_gate_tier2 (4), lên cấp tower_tier3_level (25) yêu cầu ≥ tower_gate_tier3 (8) (FRT-03). Các cấp khác không cần điều kiện. Không đủ: nút xám kèm "Yêu cầu chỉ huy: cấp N". Kiểm tra lại lúc xác nhận như BLD-12 |

| **ID** | **Bán và Thu hồi** |
| --- | --- |
| SELL-01 | Hoàn sell_refund_pct (0.90) tổng gold đã đầu tư (invested_gold: xây cộng các lần nâng), làm tròn xuống. Mục meta shop Hoàn vốn (SELL_REFUND, mục 3.10) cộng 0.01 mỗi cấp, 5 cấp, kẹp ở sell_refund_cap (0.95), nên bán luôn mất ít nhất 5%. Hoàn vốn không ảnh hưởng Thu hồi |
| SELL-03 | Slot về EMPTY, priority reset mặc định, không giữ ruined_type và ruined_level. Bán công trình trên ô grid trả lại 1 chỗ: ground_used giảm 1, trần max_ground_buildings vẫn là 3 (GRID-04). Slot RUINED không bán được, muốn bỏ thì dùng Dọn đổ nát (CLR-05) |
| SELL-04 | Công trình đặt sẵn (trụ có sẵn và \[Should] StartPack): giá trị đầu tư của cấp đặt sẵn là 0, cộng giá các lần nâng sau đó; bán hoàn theo SELL-01 phần đó |
| SELL-05 | Bán Trạm hồi phục hoàn sell_refund_pct hiệu dụng × invested_gold × (hp / max_hp của cấp hiện tại), làm tròn xuống. Kho đã hút bớt thì hoàn ít hơn, để không có cách "mua, hút máu, bán lại" kiếm lời (HLT-21). Trạm RUINED không bán được, chỉ dọn (CLR-05) |
| SELL-08 \[MVP] | **Bán trong trận.** Bán làm được bất cứ lúc nào theo điều kiện chung BLD-13, qua nút Bán của panel Tháp (Commander) hoặc ô Bán của vòng chọn (Frontline), luôn qua hộp xác nhận không dừng game (BLD-19). Không có hoàn tác. Tower bị phá trong lúc hộp đang mở thì xác nhận bị từ chối |
| SELL-09 \[MVP] | **Trụ có sẵn.** Arrow và Cannon có sẵn đầu run (mục 3.2.1) và hai trụ xây theo tutorial (BLD-11) có is_starter = true: không bán được cho tới lúc wave starter_sell_unlock_wave (3) bắt đầu spawn; trước đó nút Bán xám (ô Bán khóa) kèm "Bán được từ wave 3". Từ lúc wave 3 bắt đầu, bán theo SELL-01 và SELL-04: đầu tư cấp 1 tính là 0, nên chỉ hoàn phần gold đã bỏ ra nâng cấp. Trụ có sẵn không Thu hồi được (SELL-10). Trụ có sẵn bị phá rồi xây lại là tower thường (TWR-13), is_starter = false, bán được ngay |
| SELL-10 \[MVP] | **Thu hồi.** Trong reclaim_window (30 s game time) đầu sau khi đặt (xây mới hoặc xây lại), nếu tower **chưa được dùng** thì Thu hồi hoàn 100% invested_gold (kể cả các lần nâng trong cửa sổ), không áp hệ số bán hay Hoàn vốn. "Chưa được dùng": Tháp cung, Tháp pháo chưa bắn phát nào; Barricade, Trạm hồi phục chưa mất HP lần nào (kể cả bị hút kho). Đồng hồ cửa sổ là game time nên đứng khi Pause và khi intro boss; nâng cấp không đặt lại đồng hồ. Hết cửa sổ hoặc tower đã được dùng thì Thu hồi bị khóa vĩnh viễn với tower đó (nút Thu hồi trong panel Tháp biến mất, ô Thu hồi khóa). Kết quả như bán: slot về EMPTY, priority reset, trả lại 1 chỗ trên grid (GRID-04). Trụ có sẵn (is_starter) không có cửa sổ Thu hồi. Qua hộp xác nhận (BLD-19), nguyên tử như BLD-12 |

**Dọn đổ nát \[MVP]:** chọn slot RUINED; ở Commander mode panel Xây có nút "Dọn đổ nát · Miễn phí" ở cuối, ở Frontline ô Bán của vòng chọn đổi thành "Dọn đổ nát". Bấm là slot về EMPTY ngay.

| **ID** | **Dọn đổ nát** |
| --- | --- |
| CLR-02 | Miễn phí, không hoàn gold. Không cần hộp thoại xác nhận vì không mất gold: xây lại chỉ là tiện ích, tổng gold bằng xây cấp 1 rồi nâng (BLD-07). Dọn trên ô grid trả lại 1 chỗ: ground_used giảm 1, trần max_ground_buildings vẫn là 3 (GRID-04) |
| CLR-03 | Nguyên tử như BLD-12, khóa slot khi đang xử lý như BLD-03. Kiểm tra lại điều kiện chung (BLD-13) và slot vẫn RUINED ngay lúc bấm |
| CLR-04 | Phát slot_changed (EVB-13) với slot_state EMPTY. RunState xóa ruined_type, ruined_level của slot đó |
| CLR-05 \[MVP] | **Dọn trong trận.** Trên slot RUINED (slot WALL hoặc ô grid), làm được bất cứ lúc nào theo điều kiện chung BLD-13. Slot về EMPTY: bỏ đống đổ nát, collision và NavigationObstacle3D, xóa ruined_type và ruined_level nên mất mục xây lại (BLD-07). Ô grid được bake lại navmesh (GRID-09) |

### 3.6.5 Hành vi tower trong chiến đấu

Mỗi tower quét theo scan_interval 0.2 s. Chọn mục tiêu theo target_priority, giữ mục tiêu đến khi mục tiêu chết, ra khỏi tầm, hoặc retarget_delay 0.3 s sau khi đổi priority.

**Mục tiêu hợp lệ:** quân sống, trong tầm hiệu dụng (TWR-20), tower có khả năng đánh (Cannon bỏ qua mục tiêu bay), resist(damage_type) > 0 (DMG-02), không trong spawn_grace (EN-04).

Sát thương tower gây ra = base × dealt_mult, với dealt_mult = 1 + (aura_active ? frontline_aura_dmg_bonus : 0) + các khoản khác (DMG-06, FRT-01). Quân mang thẻ nguyền rủa Bền bỉ giảm sát thương nhận từ tower ở phía quân (mục 3.7.5), không đổi dealt_mult. Tower kết liễu quân chỉ cho tower_last_hit_gold_pct vàng (mục 3.9.1).

| **Priority** | **Cách chọn** |
| --- | --- |
| **First** | Quân có nav_progress lớn nhất (còn ít đường nhất tới cổng Fortress, áp dụng chung cho quân đi bộ và quân bay, mọi lối spawn). nav_progress định nghĩa ở TWR-16, do từng quân tự cập nhật mỗi path_update_interval 0.3 s, tower chỉ đọc giá trị đã lưu. Mặc định Tháp cung |
| **Nearest** | Quân gần tower nhất theo khoảng cách thẳng. Mặc định Tháp pháo |
| **Highest HP** \[Should] | HP hiện tại cao nhất |
| **Lowest HP** \[Should] | HP hiện tại thấp nhất |

| **ID** | **Targeting** | **Xử lý** |
| --- | --- | --- |
| TGT-01 | Nhiều mục tiêu cùng giá trị | Tie-break: gần tower hơn, rồi entity_id nhỏ hơn |
| TGT-02 | Không có mục tiêu hợp lệ | Idle |
| TGT-03 | Đổi priority khi đang chờ bắn | Áp dụng sau retarget_delay. Đổi priority làm được trong trận theo BLD-13, chỉ qua panel Tháp (vòng chọn không có ô priority) |
| TGT-04 | Boss miễn nhiễm loại sát thương của tower | Bỏ khỏi danh sách hợp lệ (DMG-02), hiện biểu tượng miễn nhiễm. Chỉ còn boss thì Idle |
| TGT-05 | Cannon với mục tiêu trong min_range | Bỏ qua mục tiêu đó |
| TGT-06 | Chỉ huy Battle Cry | Tower không bị ảnh hưởng |
| TGT-07 | Line-of-sight của tower | MVP không cần line-of-sight: tower chỉ xét tầm bắn và các điều kiện hợp lệ ở trên. Đạn Arrow và Cannon không va chạm Barricade, tường, Fortress hay tower khác trên đường bay, chỉ trúng quân địch (PRJ-01, PRJ-02) |

| **ID** | **Projectile** |
| --- | --- |
| PRJ-01 | **Arrow:** đạn 30 m/s, tự dẫn. Mục tiêu chết khi đạn đang bay thì đạn bay tiếp đến vị trí cuối, chỉ trúng nếu có quân chạm trên đường. Không đổi mục tiêu giữa chừng |
| PRJ-02 | **Cannon:** đạn đường vòng, bắn về vị trí dự đoán. Nổ giảm dần theo khoảng cách (100% tâm, 50% mép) |
| PRJ-03 | Nổ Cannon không friendly fire với chỉ huy và tower |
| PRJ-04 | Object pool, max_projectiles 200. Vượt thì tower chờ lượt kế (không mất lượt) |
| PRJ-05 | Chạy theo game time, đúng ở x1/x2/x3, đứng yên khi Pause và khi intro boss |
| PRJ-07 | Buff (\[Should] BUFF_FURY, meta), hệ số giảm sát thương của thẻ nguyền rủa Bền bỉ và hệ số sát thương của thời tiết tính lúc trúng đích |
| PRJ-08 | Nổ Cannon (BLAST, bán kính theo cấp trong bảng cân bằng) không gây knockback và không gây STAGGER lên quân địch ở MVP. Lý do: STAGGER ngắt đòn 0.4 s rồi miễn knockback 2 s (AI-04); nếu mỗi viên đạn diện rộng đều gây hiệu ứng này, cả cụm quân đang đánh Barricade bị gián đoạn đồng loạt, nhả slot (CRD-03) và tăng ca kẹt (NAV-03). Nguồn knockback lên quân thường ở MVP chỉ gồm đòn 3 của chỉ huy (combo_hit3_knockback) và shockwave khi Deploy (mục 3.5.5, deploy_shockwave_*). Đòn của Bulwark (Stomp, nhát đâm của Combo) chỉ knockback chỉ huy (BOSS-07). \[Could] Knockback nhẹ cho Cannon bậc 3 nếu playtest cần |
| PRJ-09 \[MVP] | Hủy mọi projectile khi kết thúc Run. Giữa các wave không hủy projectile: wave chồng nhau và không còn màn tổng kết, nên đạn đang bay luôn bay tiếp |

| **ID** | **Barricade, tình huống** | **Đặc tả** |
| --- | --- | --- |
| TWR-05 | Thu hút | Nhiều Barricade: chọn cái có distance / aggro_weight nhỏ nhất |
| TWR-06 | Giới hạn | Tối đa max_attackers_per_barricade 5, dư chuyển mục tiêu hoặc chờ |
| TWR-07 | Bị phá | Quân đang nhắm chọn lại theo bảng ưu tiên, không đứng khựng |
| TWR-08 | \[ĐÃ XÓA v1.8] | Không còn Overload phá tower |
| TWR-09 | \[ĐÃ XÓA v1.8] | |
| TWR-10 | Bán trước hoặc trong wave boss | Hợp lệ theo BLD-13, hoàn theo SELL-01 |
| TWR-11 | Tower bị phá đúng frame quân cuối của wave chết | Wave vẫn được clear theo mục 3.3, slot thành RUINED |
| TWR-12 | Abandon | RunState bị hủy, không ảnh hưởng |
| TWR-13 | Công trình đặt sẵn (trụ có sẵn, \[Should] StartPack) bị phá | Xây lại theo SLOT-08: giữ cấp đã có, giá bằng tổng cost từ cấp 1 đến cấp đó (ví dụ trụ Tháp cung có sẵn còn cấp 1: 20 gold). Công trình xây lại là tower thường: giá trị đầu tư bằng số gold đã trả, hoàn bán theo SELL-01, is_starter = false nên không bị khóa bán (SELL-09) và có cửa sổ Thu hồi (SELL-10), không còn đánh dấu miễn phí (SELL-04 chỉ áp cho bản đặt sẵn). Slot vẫn RUINED thì trụ có sẵn không tự đặt lại |
| TWR-14 | Arrow bắn trên không | Chỉ kiểm chứng được khi có Bat \[Should] |
| TWR-15 | Tua x3 với 7 tower (4 WALL + 3 trên grid) | Quét theo scan_interval game time, các tower lệch pha theo slot_id, ứng viên lấy bằng area query. Không tính đường theo tower. FPS tụt thì hạ time scale trước (TIME-06). Dự phòng: nếu level chưa có lane_curve thì dùng khoảng cách thẳng tới cổng Fortress làm nav_remaining |
| TWR-16 | nav_progress thống nhất cho quân đi bộ, quân bay và mọi lối spawn | nav_remaining = chiều dài lane_curve của quân trừ lane_curve.get_closest_offset(vị trí quân), tức số mét còn lại tới cổng Fortress. nav_progress = lane_ref_length - nav_remaining (mét), lane_ref_length là chiều dài lane dài nhất của level, nên mọi lane so sánh trực tiếp theo quãng còn lại tới thành. Mỗi vùng spawn có một lane_curve riêng (Curve3D tim đường từ vùng đó tới cổng Fortress, do Level sở hữu); quân lưu lane của vùng nó sinh ra. Trên arena, lane của lối chính là đường thẳng từ (42.6, 0, -0.75) tới cổng (-16.9, 0, 0), dài khoảng 59.5 m; hai lối phụ có lane riêng (mục 3.7.5). Mọi quân dùng cùng công thức: quân đi bộ chỉ lấy hình chiếu, không dùng quãng navmesh còn lại, nên đi vòng Barricade không làm lệch thứ tự với quân bay; quân bay (Bat) tính theo hình chiếu vị trí bay xuống mặt phẳng ngang. Cập nhật mỗi path_update_interval 0.3 s (lệch pha), tower chỉ đọc. Hòa nav_progress: TGT-01 |
| TWR-19 \[MVP] | Chậm bắn do Sniper | Sniper bắn trúng một tower thì tower đó nhận hiệu ứng chậm bắn: tốc bắn giảm tower_fire_slow_pct (30%) trong tower_fire_slow_duration (5 s game time), tức hồi bắn = 1 / (fire_rate × (1 − 0.30)). Không cộng dồn: trúng lại chỉ làm mới thời gian, giữ cường độ mạnh nhất (luật chung của hiệu ứng trạng thái, mục 3.5.7). Chỉ tower có bắn (Tháp cung, Tháp pháo) bị ảnh hưởng thật; Barricade và Trạm hồi phục trúng đạn Sniper chỉ mất HP. Sniper bắn chỉ huy, Barricade hay Fortress không gây hiệu ứng này. Tower đang chậm bắn có icon nhỏ hoặc hiệu ứng trên thân (mục 4.4). Hiệu ứng mất khi tower thành RUINED, bị bán hay Thu hồi. Hệ số này nhân với mọi hệ số tốc bắn khác |
| TWR-20 \[MVP] | Tầm bắn theo thời tiết | Tầm hiệu dụng = range (hoặc range_max của Tháp pháo) × hệ số tầm của thời tiết đang có trên map chính (mục 3.16): Sương mù 0.85 cho mọi tower, Bão cát 0.90 cho Tháp cung, kiểu khác 1.0. range_min của Tháp pháo không đổi. Hệ số nhân với các hệ số khác (cấp tower, chậm bắn là hệ số riêng về tốc bắn), không thay thế. Đổi thời tiết chuyển dần nhưng hệ số tầm đổi cùng lúc với lúc thời tiết mới bắt đầu (mục 3.16). Vòng tầm xem trước khi xây và vòng tầm khi chọn tower hiện tầm hiệu dụng |

### 3.6.6 Trạm hồi phục (heal tower)

Trạm hồi phục là tower thứ tư, không tấn công. Chỉ huy ở Frontline đứng cạnh trạm để hồi máu ngay trong lúc chiến đấu, đổi HP của trạm lấy HP của chỉ huy. HP của trạm là kho dùng một lần: không tự hồi, cạn kho hoặc bị quân phá thì thành RUINED. Mục tiêu thiết kế: đây là nguồn hồi máu trong trận duy nhất ngoài Lifesteal và thưởng PREP, và nó buộc người chơi ra tiền tuyến (mục 2.8). Trạm có cấp 1-36 như tower khác: giá và kho HP theo cấp nằm trong bảng cân bằng; tốc độ hồi, drain và tầm không đổi theo cấp. Từ v3.0 trạng thái của trạm hiện trên billboard tương tác nổi trên trạm, thay panel trạng thái hồi máu trên HUD.

| **Tham số** | **Giá trị khởi điểm** | **Ghi chú** |
| --- | --- | --- |
| heal_tower_cost | 120 gold (cấp 1) | Giá xây cấp 1 theo bảng cân bằng hiện tại. Các cấp sau và giá xây lại theo bảng cân bằng (BLD-07) |
| heal_tower_hp | 300 (cấp 1) | Kho tối đa của cấp 1. Kho tối đa từng cấp theo bảng cân bằng; skill và meta không đổi được |
| heal_range | 3 m | Từ tâm ô tới chân chỉ huy |
| heal_drain_rate | 20 HP/s | Tốc độ trạm mất HP khi hồi ở mức đầy, cố định |
| heal_rate_base | 10 HP/s | Tốc độ hồi cho chỉ huy khi chưa có skill SKL-26 |
| k (suy ra) | heal_rate / heal_drain_rate | 0.5 khi chưa có skill. Không phải tham số riêng |
| heal_store_low_pct | 0.20 | Dưới tỷ lệ kho này thanh kho trên billboard đổi hình dạng (HLT-22) |
| heal_hold_time | 1.0 s | Game time, thuộc CharacterStats (mục 6.4) |
| heal_tower_max_count | 2 | GameConfig. Đếm cả ô OCCUPIED và RUINED |
| heal_tower_dmg_norm_exp | 0.5 | Hệ số e của HLT-09 |

Skill Trạm hồi phục (SKL-26) chỉ nâng tốc độ hồi cho chỉ huy. Vì heal_drain_rate cố định nên nâng tốc độ hồi chính là nâng k:

| **Level skill** | **Tốc độ hồi** | **k** | **Một kho 300 HP (cấp 1) đổi được** |
| --- | --- | --- | --- |
| 0 (chưa có) | 10 HP/s | 0.5 | 150 HP chỉ huy |
| 1 | 15 HP/s | 0.75 | 225 HP |
| 2 | 20 HP/s | 1.0 | 300 HP |
| 3 | 25 HP/s | 1.25 | 375 HP |

Lượng hồi thực tế bị kẹp ở commander_max_hp (gồm HP theo cấp, CMD_HP và Thể lực), nên phần kho dư không phải lúc nào cũng dùng hết.

| **ID** | **Luật** | **Tag** |
| --- | --- | --- |
| HLT-01 | **Loại và vị trí.** Trạm hồi phục có cấp 1 đến tower_max_level (36) như tower khác, chịu cổng bậc theo Cấp Chỉ huy (FRT-03) và đổi model theo bậc (TWR-17). Không tấn công, không có target_priority, không nhận Aura (FRT-01). Chỉ đặt trên ô grid (zone GROUND), không đặt trên slot WALL (BLD-06). Chiếm 1 trong max_ground_buildings ô (GRID-04). Cấp 36 hiện "MAX" (UPG-03). Dùng chung panel Tháp (mục 4.1.4) | MVP |
| HLT-02 | **Giới hạn số lượng.** Tối đa heal_tower_max_count (2) Trạm hồi phục cùng lúc, đếm cả ô OCCUPIED và RUINED để không né giới hạn bằng cách để trạm bị phá. Bán, Thu hồi hoặc dọn đổ nát trả lại 1 chỗ. Xây lại trên ô RUINED (BLD-07) không tăng số đếm. Xây loại khác đè lên ô RUINED của trạm cũng trả lại 1 chỗ. Vượt giới hạn: BLD-09 | MVP |
| HLT-04 | **Hành động hủy** (dùng chung cho hold và Healing): (1) di chuyển, (2) Dodge, (3) đánh thường, (4) skill chủ động hoặc Battle Cry, (5) bấm Tab, (6) nhận sát thương từ bất kỳ nguồn nào kể cả AoE và đạn, (7) bị knockback hoặc Stun, (8) rời heal_range của trạm đang hút, (9) Pause (mọi lý do của TIME-14, kể cả intro boss) hoặc mất focus (INP-07, INP-08 xóa input đang giữ), (10) chỉ huy chết, (11) vào Hazard Trial, (12) mở vòng chọn slot (BLD-17) hoặc vòng chọn vũ khí. Hủy lúc hold: heal_hold về 0. Hủy lúc Healing: HP đã hồi giữ nguyên. Sau khi bị hủy phải nhả E rồi giữ lại, không tự hold lại. Cùng frame có cả điều kiện đủ hold và một hành động hủy thì hủy thắng | MVP |
| HLT-05 | **Healing.** Hold đủ thì vào state Healing và hồi liên tục theo HLT-06. Nhả E trong lúc Healing không dừng hồi. Healing kết thúc khi: có hành động hủy (HLT-04); commander_hp đạt commander_max_hp (tự dừng, chỉ huy vẫn đứng yên ở Idle); trạm đang hút hết kho (HLT-07), khi đó phải hold lại để hút từ trạm kế, kể cả khi còn trạm khác trong tầm | MVP |
| HLT-06 | **Công thức hồi.** heal_rate = heal_rate_base + 5 × level skill SKL-26 (đọc qua StatBlock): 10, 15, 20, 25 HP/s. k = heal_rate / heal_drain_rate. Mỗi physics tick (game time, dt): heal = min(heal_rate × dt, commander_max_hp − commander_hp, hp_trạm × k); hp_trạm −= heal / k; commander_hp += heal (float, mục 1.4). Chỉ trừ HP trạm đúng bằng phần chỉ huy dùng được, nên khi gần đầy máu không bị hao thừa. Trạm nguồn là trạm trong heal_range gần chỉ huy nhất (hòa: slot_id nhỏ hơn), chốt lúc bắt đầu hold và giữ đến hết Healing. Kết quả giống nhau ở x1, x2, x3 | MVP |
| HLT-07 | **Hết máu là bể trụ.** HP trạm về 0, do quân phá hoặc do bị hút cạn, thì trạm thành RUINED theo TWR-02 (ghi ruined_type = heal_station, ruined_level = cấp lúc bị phá, SLOT-08), kênh đang hút kết thúc, không rơi thưởng. Bị hút cạn: billboard của trạm đổi sang trạng thái cạn (HLT-22), không toast. Bị quân phá: hiện đổ nát theo ALR-07. Xây lại giữ cấp theo BLD-07 (giá bằng tổng cost cấp 1 đến cấp đó), kho đầy theo max_hp của cấp đó | MVP |
| HLT-09 | **Chuẩn hóa sát thương nhận.** Mọi sát thương của quân địch và boss (kể cả AoE) lên Trạm hồi phục = ceil(raw ÷ dmg_mult(w)^e), e = heal_tower_dmg_norm_exp (0.5), w = wave_index của quân gây sát thương (nhãn wave, mục 3.3), tối thiểu 1, áp lúc trúng đích (PRJ-07). raw đã gồm dmg_mult(w) (SCL-05), nên ở wave 10 (dmg_mult 1.70) trạm chịu khoảng 77% sát thương thô, ở wave 20 (2.86) khoảng 59%. Hút máu (HLT-06) không phải sát thương nên không bị chuẩn hóa. Mục đích: chống "tower giấy" ở wave cao khi HP trạm không tự hồi | MVP |
| HLT-10 | **Mục tiêu của quân.** Trạm hồi phục là TOWER_GROUND: bị Grunt (ưu tiên 3), Archer, Sniper, Bulwark (ưu tiên 3 trong 8 m phía trước) và AoE nhắm theo bảng ETG như mọi tower trên ô grid, chiếm slot đánh theo max_attackers_per_tower (3). Barricade vẫn thu hút Grunt trước. Không có luật nhắm riêng | MVP |
| HLT-12 | **Mở thêm giới hạn.** Khi commander_level ≥ heal_tower_limit_lv (6), heal_tower_max_count tăng thêm 1 (tối đa 3), như cổng cấp của FRT-03. Cấp Chỉ huy không giảm nên giới hạn không giảm trong run | SHOULD |
| HLT-13 | **Tương tác khác.** Commander mode không dùng được (HLT-20). Recall và đổi chế độ bằng Tab hủy hồi (HLT-04). Hazard Trial không có trạm nên không hồi được trong phòng. Dọn đổ nát như tower thường (CLR-05). Intro boss là một lý do Pause nên hủy hold và Healing theo HLT-04 (9) | MVP |
| HLT-20 | **Phím E và hold.** Action heal_channel. Giữ E liên tục heal_hold_time (1.0 s game time) để được phép hồi. Hold chỉ là cổng điều kiện, chưa hồi gì trong lúc hold. Điều kiện để hold tăng, phải thỏa đủ: chỉ huy ở Frontline và state Idle (đứng yên); game không Pause; chỉ huy không ở trong Hazard Trial; chân chỉ huy cách tâm một Trạm hồi phục có HP > 0 không quá heal_range; commander_hp < commander_max_hp. Không phụ thuộc pha của wave: dùng được cả lúc PREP và đếm ngược. Thiếu điều kiện thì hold không tăng và billboard của trạm báo đúng lý do (HLT-22). Hold đo bằng game time (TIME-10 loại a): ở x3 hold đủ sau 0.33 s thực, đúng chủ đích | MVP |
| HLT-21 | **Không tự hồi, là vật tiêu hao.** HP trạm không bao giờ tự hồi: không nhận thưởng hồi của PREP (TWR-18), không sửa bằng Mithril hay bằng hành động sửa thành (REP-13), skill và meta không tăng HP tối đa hay tốc độ nạp kho. Nâng cấp là ngoại lệ của UPG-02: hp += max_hp(cấp mới) − max_hp(cấp cũ), không hồi đầy, để nâng cấp không thành cách nạp lại kho. HP còn lại giữ nguyên qua các wave. Cách duy nhất có kho đầy là xây lại sau khi RUINED. Bán theo SELL-05. Hồi máu ở trạm không xóa hiệu ứng trạng thái (Slow, Stun) của chỉ huy (mục 3.5.7) | MVP |
| HLT-22 | **Billboard tương tác.** Khi chỉ huy đến gần trạm, trên đầu trạm hiện billboard: ô phím E (hình phím, chữ E), dòng "Giữ để hồi máu" và kho HP còn lại (dạng "hp/max"), chữ có bóng viền để đọc trên nền map, không có tấm nền phủ sau ô phím. Giữ E thì ô phím lún xuống và thanh giữ chạy đầy ngay dưới chữ theo heal_hold_time. Dưới heal_store_low_pct kho: thanh kho đổi hình dạng (viền gạch, biểu tượng). Trạm cạn: billboard đổi sang "Trạm hồi đã cạn" kèm dòng "Không còn khả năng phục hồi". Lúc Healing: tia sáng từ trạm sang chỉ huy và số nổi xanh lục (FBK-12, FBK-01). Khi chỉ huy trong tầm hoặc giữ Shift: vòng heal_range quanh trạm. Không có panel trạng thái hồi máu trên HUD và không có toast trạm cạn hay sắp cạn (mục 4.3). Mọi trạng thái có chữ hoặc biểu tượng ngoài màu (UI-05), giảm nhấp nháy theo ACC-06 | MVP |

| **ID** | **Tình huống** | **Xử lý** |
| --- | --- | --- |
| HLT-14 | Hai trạm cùng trong tầm | Hút trạm gần nhất. Hết kho thì kênh kết thúc, hold lại để hút trạm còn lại (HLT-05) |
| HLT-15 | Trạm bị phá đúng lúc đang hút | RUINED, kênh kết thúc, phần HP đã hồi giữ nguyên (HLT-07) |
| HLT-17 | Bị sát thương đúng frame hold đủ | Hủy thắng, không vào Healing (HLT-04) |
| HLT-18 | Lifesteal hoặc thưởng PREP hồi đầy máu giữa lúc Healing | Tự dừng, không hút thêm từ tick đó (HLT-05, HLT-06) |
| HLT-19 | Vừa Deploy xuống sát trạm | Deploying bất tử nhưng không hold được. Hold bắt đầu sau khi về Idle (HLT-20) |
| HLT-23 \[MVP] | Trạm đang bị hút thì bị bán | Không xảy ra giữa lúc Healing: muốn bán phải mở vòng chọn hoặc đổi chế độ, cả hai đều hủy kênh trước (HLT-04). Thu hồi không làm được với trạm đã bị hút vì kho đã giảm (SELL-10) |

## 3.7 Kẻ địch, Spawner và Scale

### 3.7.1 Dữ liệu (EnemyData)

Trường: base_hp, base_damage, attack_interval, attack_range, move_speed, spawn_cost, is_flying, is_ranged, knockback_immune, aggro_range, target_rules, gold_reward, prestige_reward, xp_value (XP-01), resist_table (tùy chọn, mặc định kháng 1.0 mọi loại, dùng cho FRT-05 \[Should]), damage_type. Từ v2.0 thêm các trường đặc tính (trait) cho quân mới, mỗi trường có giá trị mặc định "tắt": is_stealth và stealth_opacity (EN-20), explode_on_contact, explode_on_death, explode_radius, explode_damage, explode_windup (EN-22, EN-23), invuln_hp_threshold và invuln_duration (EN-24), is_charger, impact_damage, impact_knockback (EN-25), revive_count, revive_delay, revive_dmg_mult (EN-26). Từ v3.0 thêm cặp tower_fire_slow_pct, tower_fire_slow_duration (chậm bắn tower khi đạn trúng, chỉ Sniper bật, EN-28). Tỉ lệ rơi Mithril của quân thường nằm trong GameConfig, không nằm trong EnemyData (RWD-08). Bỏ avoid_radius và avoid_priority vì quân không va chạm nhau (EN-16). Code xử lý theo trait khai báo trong dữ liệu, không rẽ nhánh theo tên loại quân. Chỉ số và trait của mọi loại sinh từ sheet quân của bảng cân bằng (mục 6.10).

**Chỉ số gốc ở wave 1 (khởi điểm của 3 loại gốc, giữ từ v1.9; giá trị chuẩn nằm trong bảng cân bằng):**

| **Loại** | **HP** | **Damage** | **Nhịp** | **Tầm** | **Tốc độ** | **Cost** | **aggro\_range** | **Phạm vi** |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Grunt | 40 | 6 | 1.0 s | 1.5 m | 3.5 m/s | 1 | 10 m | MVP |
| Archer | 30 | 8 | 1.5 s | 11 m | 3.0 m/s | 2 | bằng tầm | MVP |
| Brute | 250 | 25 | 2.0 s | 2.0 m | 2.0 m/s | 6 | 4 m | MVP |
| Bat (bay) | 20 | 5 | 0.8 s | 1.2 m | 5.0 m/s | 2 | không dùng | Should |
| Healer | 40 | 4 | 2.0 s | 9 m | 2.8 m/s | 4 | không dùng | Should |
| Debuffer | 35 | 5 | 2.0 s | 9 m | 2.8 m/s | 3 | bằng tầm | Should |
| Shaman | 45 | 5 | 2.0 s | 8 m | 2.8 m/s | 4 | không dùng | Could |

damage_type: Archer là PIERCE, các loại còn lại là SLASH. Brute miễn knockback và stun.

**Quân mới v2.0 \[MVP]** (chỉ số cụ thể như HP, sát thương, tầm, tốc độ, cost, gold, uy tín, XP, bán kính nổ đặt trong bảng cân bằng; luật ở mục 3.7.8):

| **Loại** | **Ngoại hình** | **Đặc điểm** | **damage_type** |
| --- | --- | --- | --- |
| Sniper | Như skeleton, mắt phát sáng, cung to | Tầm xa, bắn cực xa (EN-19); bắn trúng tower thì tower chậm bắn (EN-28) | PIERCE |
| Assassin | Như Brute, áo choàng, dao găm, máu giấy, độ mờ (opacity) 0.5 | Tàng hình với tower, hero vẫn thấy mờ và đánh được (EN-20) | SLASH |
| Rider | Cưỡi ngựa | Chạy nhanh, đánh cận chiến như thường (EN-21) | SLASH |
| Suicide Squad | Như Archer, cõng bom | Lao vào mục tiêu rồi tự nổ (EN-22) | BLAST |
| Suicide Squad Captain | Như Suicide Squad, cầm thêm kiếm | Đánh tay được, tự nổ khi hết máu (EN-23) | SLASH (đòn kiếm), BLAST (vụ nổ) |
| Knight | Full giáp | Bất tử 5 giây khi máu dưới 50%, một lần (EN-24) | SLASH |
| Undead | Xương cầm lưỡi hái | Hồi sinh một lần, sau đó tăng sát thương. Không tự nổ (EN-26) | SLASH |
| Brute (sửa) | Như hiện tại | Ủi thẳng từ spawn tới Fortress; va tower gây sát thương lớn lên tower, va hero hất hero văng ra (EN-25) | SLASH |

xp_value (XP-01): Grunt 1, Archer 2, Brute 5, boss 30; 7 loại mới theo bảng cân bằng; \[Should] Bat 2; Healer, Debuffer, Shaman đặt 3 khi làm (tạm thời, chỉnh trong EnemyData).

### 3.7.2 State machine

SPAWN -> ADVANCE <-> CHASE -> ATTACK -> (ADVANCE | CHASE)\
ADVANCE/CHASE -> WAIT (không có slot đánh) -> CHASE\
Any -> STAGGER -> (trạng thái trước)\
Any -> FRENZY (EN-02, EN-30)\
Any -> DEAD

| **State** | **Hành vi** | **Chuyển khi** |
| --- | --- | --- |
| SPAWN | Ra khỏi vùng spawn của mình (SPN-16), chưa bị nhắm. Nhận nhãn wave lúc sinh (SPN-19) | Ra khỏi vùng |
| ADVANCE | Đi dọc đường về Fortress, tìm mục tiêu | Có mục tiêu hợp lệ |
| CHASE | Tới mục tiêu (melee: attack_slot, tầm xa: tới khi trong tầm) | Đến nơi thì ATTACK |
| ATTACK | Wind-up 0.4 s, sát thương ở khung active, recovery | Mục tiêu chết hoặc mất hợp lệ |
| WAIT | Đứng vòng chờ vì hết slot | Có slot hoặc chọn mục tiêu khác |
| STAGGER | Knockback, bị gián đoạn 0.4 s | Hết thời gian, sau đó **miễn knockback 2 s** |
| FRENZY | Tốc độ x1.5, đi thẳng Fortress | Chỉ kết thúc khi chết |
| DEAD | Animation, hiển thị thưởng, giải phóng slot |  |

| **ID** | **Luật đòn đánh** |
| --- | --- |
| AI-01 | Sát thương cận chiến áp dụng ở khung active. Mục tiêu không còn hợp lệ hoặc ngoài tầm thì đòn hụt |
| AI-02 | Đạn Archer cong, bay tới vị trí mục tiêu lúc bắn, 20 m/s, không tự dẫn, Dodge né được, không bị Barricade chắn |
| AI-03 | Không friendly fire giữa quân địch (kể cả Brute và AoE boss) |
| AI-04 | Knockback ngắt wind-up, sau đó miễn knockback 2 s |
| AI-05 | Combo 3 của chỉ huy và Cannon không stun. Không có khống chế lên kẻ địch ở MVP |
| AI-06 | Boss miễn taunt, knockback, hồi máu, buff từ Healer và Shaman |

### 3.7.3 Chọn mục tiêu

Mỗi target_rules là danh sách có thứ tự, chọn mục tiêu đầu tiên hợp lệ. category: PLAYER, BARRICADE, TOWER_GROUND (tower trên ô grid, trừ Barricade; gồm Trạm hồi phục, HLT-10), TOWER_WALL, FORTRESS, ALLY_MELEE_LOW_HP, ALLY_RANGED.

**ETG-01, bộ lọc hợp lệ:**

| **Điều kiện** | **Loại bỏ** |
| --- | --- |
| Chỉ huy ở Commander | Không có gì nhắm được chỉ huy khi ở Commander |
| Mục tiêu ở WALL | Melee mặt đất không nhắm được. Archer, Bat, Barrage thì được |
| Mục tiêu phía sau quân (xa Fortress hơn hoặc đã đi qua) | Loại, trừ chỉ huy đang khiêu khích |
| Mục tiêu hết slot đánh (melee) | Tạm loại, xử lý ở WAIT |
| RUINED hoặc đã chết | Loại |

| **Loại** | **Thứ tự ưu tiên** | **Ghi chú** |
| --- | --- | --- |
| **Grunt** | 1. PLAYER nếu bị khiêu khích và trong aggro_range. 2. BARRICADE theo nav_distance / aggro_weight. 3. TOWER_GROUND gần nhất theo nav. 4. FORTRESS | Barricade là vật cản để quân đuổi theo |
| **Archer** | Trong tầm: 1. Tower (TOWER_GROUND hoặc TOWER_WALL). 2. PLAYER (chỉ Frontline). 3. BARRICADE. 4. FORTRESS. Gần nhất, hòa thì entity_id nhỏ | Tiến đến khi có mục tiêu trong tầm rồi dừng bắn (hold), không kiting |
| **Brute** (sửa ở v2.0) | FORTRESS cố định. Không đổi mục tiêu vì khiêu khích hay Battle Cry | Ủi thẳng về thành, va công trình và chỉ huy trên đường (EN-25) |
| **Sniper** | Như Archer, với tầm của Sniper | Dừng bắn khi có mục tiêu trong tầm (EN-19) |
| **Assassin**, **Rider**, **Knight**, **Undead** | Như Grunt | Assassin không bị tower nhắm (EN-20) |
| **Suicide Squad**, **Suicide Squad Captain** | Như Grunt | Suicide Squad nổ khi tới tầm mục tiêu (EN-22); Captain đánh thường rồi nổ khi chết (EN-23) |
| **Bat** \[Should] | 1. Tower gần nhất, ưu tiên Arrow. 2. FORTRESS | Bay qua Barricade, không nhắm chỉ huy |
| **Healer** \[Should] | 1. ALLY_MELEE_LOW_HP (HP dưới 70%, trong 8 m). 2. ALLY_RANGED bị thương. 3. Như Archer | Skill hồi thì đánh yếu như Archer |
| **Debuffer** \[Should] | 1. Tower (giảm tốc bắn 30%, 5 s). 2. PLAYER (Slow hoặc Weaken) | Không cộng dồn. Không làm ở v3.0; chậm bắn tower ở v3.0 đến từ Sniper (EN-28) |
| **Shaman** \[Could] | Buff +25% damage 6 s: ALLY_RANGED rồi ALLY_MELEE. Không buff lại khi còn hiệu lực |  |

| **ID** | **Chọn lại mục tiêu** |
| --- | --- |
| ETG-02 | Quét mỗi retarget_interval 0.4 s, lệch pha theo entity_id |
| ETG-03 | Chọn lại ngay khi: mục tiêu chết hoặc RUINED, chỉ huy đánh trúng, Battle Cry, Recall thành công, mất slot. Khi nhiều quân cùng mất mục tiêu, "ngay" nghĩa là theo lô (ETG-08) |
| ETG-04 | Đang ATTACK thì hoàn tất đòn rồi mới chọn lại, trừ khi mục tiêu chết |
| ETG-05 | Hết aggro_duration hoặc vượt leash_distance: về bảng gốc |
| ETG-06 | Không có mục tiêu hợp lệ: mặc định FORTRESS |
| ETG-07 | Tie-break: khoảng cách nav nhỏ hơn, rồi entity_id nhỏ hơn |
| ETG-08 \[Should] | Retarget hàng loạt (khi nhiều Barricade bị phá cùng lúc, TWR-07, EN-07): không retarget đồng bộ trong một frame. Quân mất mục tiêu đặt cờ needs_retarget, xử lý theo thứ tự entity_id tăng dần, tối đa retarget_batch_size (8) quân mỗi physics frame, tức ETG-03 "chọn lại ngay" được hiểu là trong tối đa ceil(N / 8) frame (70 quân: 9 frame, khoảng 0.15 s ở 60 FPS). Quân chưa tới lượt đứng chờ (WAIT, không tính kẹt, NAV-02) tối đa vài frame; đòn đang wind-up vào mục tiêu RUINED bị hụt (AI-01). Phòng giật khung hình khi 15 đến 20 quân cùng gọi lại đường đi. (Tên cũ OVL-07 ở v1.7) |

### 3.7.4 Di chuyển, slot đánh, đám đông

NavigationAgent3D, cập nhật đường mỗi path_update_interval 0.3 s (lệch pha). Công trình trên ô grid (kể cả Barricade) và đống đổ nát là nguồn bake navmesh (GRID-06, GRID-09); NavigationObstacle3D của chúng chỉ dùng cho né (avoidance).

| **Đối tượng** | **Số slot đánh** |
| --- | --- |
| Fortress | 12 |
| Mỗi Barricade | 5 |
| Chỉ huy | 8 |
| Tower trên ô grid không phải Barricade (kể cả Trạm hồi phục) | 3 (khởi điểm) |

| **ID** | **Đặc tả** |
| --- | --- |
| CRD-01 | Quân melee giữ chỗ slot khi còn cách mục tiêu dưới 6 m. Hết slot thì WAIT ở vòng chờ cách 3 m |
| CRD-02 | WAIT quá 3 s: chọn lại mục tiêu, loại mục tiêu đầy trong 5 s |
| CRD-03 | Giải phóng slot khi quân chết, đổi mục tiêu, bị knockback xa quá 3 m, mục tiêu RUINED |
| CRD-04 | Kiểm tra mỗi 2 s, tự giải phóng slot có chủ không hợp lệ |
| CRD-05 | Giải phóng slot chỉ huy khi Recall thành công |
| CRD-06 | \[Should] Bat không chiếm melee_slot của Fortress hay tower (các slot chỉ dành cho quân đi bộ). Bat đánh từ trên cao trong attack_range 1.2 m, tối đa bat_max_per_target (6) Bat cùng đánh một mục tiêu; Bat dư lượn vòng ngoài và chọn lại mục tiêu sau 3 s như CRD-02 |

Va chạm (v2.0): quân không va chạm với nhau (kể cả boss và Brute), theo EN-16; quân vẫn va chạm với chỉ huy (mềm, CMB-07), tower, Barricade, đống đổ nát, tường và Fortress. Slot đánh ở bảng trên vẫn giữ để quân không dồn một chỗ. Bat không va chạm mặt đất. max_alive 70, tính chung cho quân của mọi wave đang có trên map (SPN-19). Quân ngoài camera giảm tần suất animation (LOD, \[Should]), không giảm logic tấn công.

**Thang xử lý kẹt (v1.4).** Phần MVP gồm: phát hiện kẹt (NAV-01, 02), rơi khỏi map (NAV-03, 04), tắc do chỉ huy (NAV-05), bậc 1 (NAV-06), bậc 3 recycle (NAV-08), bậc 4 cull (NAV-09), boss riêng (NAV-12), giới hạn cứng (NAV-13), log (NAV-14). Phần \[Should]: bậc 2 hop cục bộ (NAV-07), NAV-10, watchdog cấp wave (NAV-11), overlay debug và bot soak test (trong NAV-14). Khi chưa làm bậc 2, bậc 1 chuyển thẳng sang bậc 3 sau 3 s.

| **ID** | **Chống kẹt** |
| --- | --- |
| NAV-01 | **Phát hiện kẹt.** Mỗi 0.5 s tính tiến độ dọc đường đi tới mục tiêu hiện tại (quãng nav còn lại). Quân bị coi là kẹt khi tiến được dưới stuck_progress_min (0.5 m) trong stuck_detect_time (3 s) trong lúc đang ADVANCE hoặc CHASE, có mục tiêu hợp lệ và không thuộc trường hợp loại trừ (NAV-02). Đo tiến độ dọc đường đi, không đo độ dịch chuyển thô, nên quân bị đẩy qua lại tại chỗ vẫn bị phát hiện |
| NAV-02 | **Không tính là kẹt:** WAIT, ATTACK, STAGGER, spawn_grace, đang bị Recall tắc do chỉ huy (NAV-05), đang chờ hồi sinh (EN-26). Quân không va chạm nhau (EN-16) nên không còn ca bị đồng đội chặn đường. Bộ đếm bậc (NAV-06, NAV-08, NAV-09 và NAV-07 nếu có) reset sau 10 s tiến triển bình thường |
| NAV-03 | Bị knockback ra ngoài navmesh: kẹp về điểm nav gần nhất |
| NAV-04 | Rơi khỏi map: đưa về điểm nav hợp lệ gần nhất phía sau vị trí rơi. Rơi lần hai trong cùng wave: xử lý như bậc 3 (NAV-08) |
| NAV-05 | Tắc do chỉ huy ở điểm hẹp: đi vòng, không được thì chờ 2 s (không tính vào bộ đếm NAV-01) rồi mới bắt đầu thang xử lý kẹt. GRID-07 giữ luôn còn đường đi đủ rộng cho agent lớn và chỉ huy chỉ va chạm mềm (CMB-07), nên chỉ huy không chặn kín được đường đi; NAV-05 chỉ phòng hờ cho điểm hẹp cục bộ. Level không được tạo điểm nào hẹp hơn 4 m |
| NAV-06 | **Bậc 1 (ngay khi phát hiện kẹt):** tính lại đường đi. Từ v2.0 quân không va chạm nhau nên không cần tắt va chạm đồng đội (ally_phase đã bỏ) |
| NAV-07 | **\[Should] Bậc 2 (còn kẹt sau bậc 1 thêm 3 s): hop cục bộ.** Dịch tới điểm nav hợp lệ gần nhất trong hop_radius (3 m) theo chiều tiến. Điều kiện: không vượt qua Barricade, tower hoặc tường; không tiến gần Fortress hơn hop_max_advance (4 m theo đường nav) so với vị trí cũ; không rơi vào spawn_zone; không chồng lên quân khác. Không tìm được điểm hợp lệ thì sang bậc 3. Mục đích: gỡ kẹt mà không cho quân "vượt tuyến" phòng thủ. Khi chưa làm: bậc 1 chuyển thẳng sang bậc 3 sau 3 s |
| NAV-08 | **Bậc 3 (còn kẹt sau bậc 1 thêm 3 s khi chưa có bậc 2, hoặc sau bậc 2 thêm 3 s khi đã có, hoặc kẹt lần thứ 3 trong cùng wave): recycle.** Đưa quân về điểm ngẫu nhiên trong vùng spawn mà quân đã sinh ra (SPN-16), giữ nguyên HP, buff, nhãn wave, thẻ nguyền rủa và thưởng, không hoàn ngân sách wave. Tối đa recycle_max (2) lần cho mỗi quân. Quân được đi lại từ đầu nên không mất kill hợp lệ. Quân đã FRENZY khi bị recycle giữ cờ FRENZY: vẫn tốc độ x1.5, mục tiêu cố định FORTRESS, bỏ qua taunt và slot chờ (EN-02); bộ đếm bậc kẹt vẫn reset theo NAV-02. Đồng hồ giới hạn cứng NAV-13 chạy theo lần spawn cuối của wave mang nhãn của quân (EN-30), không reset khi recycle; quân recycle sau giây 240 có thể không kịp tới Fortress và bị cull ở giây 300 (không thưởng, ghi log kèm cờ frenzy) |
| NAV-09 | **Bậc 4 (đã recycle đủ lần mà vẫn kẹt): cull.** Xóa quân, tính như đã chết cho việc clear wave mang nhãn của quân (luật clear tuần tự, mục 3.3; enemies_alive giảm), không thưởng, không rơi Mithril, không tính kill (RWD-03, tránh lợi dụng để nhận thưởng không cần diệt). Ghi log STUCK_CULL kèm loại quân, vị trí, wave, run_seed |
| NAV-10 | **\[Should] Không có tiến triển khi đang đánh:** quân ATTACK mà đòn hụt liên tiếp 3 lần (AI-01), hoặc ATTACK và WAIT quá no_damage_timeout (10 s) mà mục tiêu không mất HP: loại mục tiêu đó khỏi danh sách trong 10 s và chọn lại (như CRD-02). Vẫn không tiến triển thì xử lý từ bậc 2 (hoặc bậc 3 khi chưa có bậc 2). Khi chưa làm, ca này được FRENZY (EN-02) và giới hạn cứng (NAV-13) đỡ |
| NAV-11 | **\[Should] Watchdog cấp wave:** sau khi spawn_queue của một wave rỗng, mỗi 5 s kiểm tra tổng tiến độ nav của quân sống mang nhãn wave đó (trừ boss) và tổng sát thương hai bên. Không có thay đổi trong wave_stall_timeout (45 s) thì áp dụng bậc 3 (recycle) cho toàn bộ quân sống một lần. Khi chưa làm, FRENZY ở 240 s và giới hạn cứng 300 s thay thế |
| NAV-12 | Boss không bao giờ bị recycle hay cull (BOSS-04). Boss có thang xử lý kẹt riêng |
| NAV-13 | **Giới hạn cứng:** wave_hard_cap (300 s sau lần spawn cuối của một wave), mọi quân còn sống mang nhãn wave đó, không phải boss, bị cull (không thưởng, NAV-09). Quân của wave khác không bị ảnh hưởng. Đảm bảo mọi wave luôn clear được dù các cơ chế trên đều lỗi (luật clear tuần tự, mục 3.3). Áp dụng cả với quân FRENZY |
| NAV-15 \[MVP] | **Bị chặn kín.** Nếu quân không tìm được đường tới mục tiêu hiện tại (đường navmesh không tới được, ví dụ bị vật cản và chỉ huy chắn kín ở điểm hẹp), quân chọn công trình gần nhất theo khoảng cách thẳng (TOWER_GROUND hoặc BARRICADE, không xét WALL) làm mục tiêu để phá đường, như bậc 2 của BOSS-04. Có đường lại thì về bảng ưu tiên gốc. GRID-07 làm ca này hiếm, luật chỉ là lưới an toàn |
| NAV-14 | **Log và kiểm chứng:** mỗi lần kích hoạt bậc 3-4 (và bậc 2 khi có) ghi log (loại quân, vị trí, wave, state, nav_distance, quân lân cận). stuck_cull_count xuất được ở Settings, Dữ liệu, Xuất log lỗi. **Nghiệm thu MVP:** chạy tay hoặc bằng script ít nhất 20 wave ở x3 với seed khác nhau, mọi wave kết thúc, quân bị cull dưới 0.1% tổng số quân. \[Should] Bản debug có overlay tô màu quân kẹt. Bot tự chơi 200 wave ở x3 với seed ngẫu nhiên, mọi wave kết thúc, quân bị cull dưới 0.1% |

### 3.7.5 Spawner

| **ID** | **Đặc tả** |
| --- | --- |
| SPN-02 | Mọi vùng spawn (SPN-16): chỉ huy Frontline không vào được (tường vô hình đẩy mềm), tower không nhắm quân còn spawn_grace (EN-04). Skill có hướng (Sword Wave, Firebomb) cũng không gây sát thương và không bật hit_by_commander lên quân còn spawn_grace |
| SPN-03 | Vị trí sinh ngẫu nhiên trong vùng spawn của wave theo RNG wave. Bị chiếm (overlap 1 m) thì hoãn 0.2 s và thử lại. Quá 3 s thì sinh ở vị trí cuối thử được |
| SPN-04 | Spawn dựa hoàn toàn vào spawn_queue |
| SPN-16 | **Ba lối spawn trên arena.** Level có ba vùng spawn, mỗi vùng là Area3D có CollisionShape3D dạng hộp, thuộc group `spawn_zone`: SpawnMain (lối chính trước hang, tâm x 37.5, z −0.75, 8 × 10 m, thêm group `spawn_zone_main`), SpawnNorth (tâm x 24, z −18, 8 × 6 m, sát bờ sông Bắc), SpawnSouth (tâm x 24, z 18, 8 × 6 m, sát bờ sông Nam). Vị trí và kích thước là khởi điểm, chỉnh khi chạy thử wave bot. Map bảo đảm từ mọi vùng có đường navmesh tới cổng Fortress và tới boss_melee_point; logic không tự kiểm tra. Concept của lối (vòng triệu hồi, cổng...) do người dựng map quyết |
| SPN-17 | **Chọn lối theo wave.** Mỗi wave thường sinh toàn bộ quân ở một lối, rút theo RNG của wave (cùng run_seed thì cùng kết quả). Wave 1-3 chỉ dùng lối chính. Wave boss: boss và hộ tống chỉ sinh ở lối chính. Lối của wave w + 1 được chốt cùng lúc với thành phần của nó (đoạn dưới bảng này). Dấu hiệu báo lối: lối của wave tới bật dấu hiệu nhìn thấy được trên map trong lúc đồng hồ của wave hiện tại đang chạy (kể cả lúc PREP, PREP mở đầu và PREP sau boss; trong lúc chờ map sạch sau boss dấu hiệu của wave kế vẫn bật), tắt khi wave đó sinh xong quân. Hình thức theo concept của lối; nếu là vòng dưới đất thì thêm một dấu hiệu nhìn thấy từ xa ở góc nhìn thứ ba. Lối được báo bằng wave_lane_chosen (EVB-71) |
| SPN-18 | **Boss xuất hiện giữa wave.** Wave boss bắt đầu bằng việc sinh hộ tống theo lịch SPN-15; boss sinh tại BossSpawnPoint (trong SpawnMain) ngay sau khi hộ tống thứ ceil(N/2) của wave đã spawn (N là số hộ tống, không tính boss; cùng cách tính với WAVE-18). Lúc boss sinh thì chạy intro boss (BOSS-51, BOSS-52) |
| SPN-19 | **Nhãn wave và chồng wave.** Mỗi quân mang số wave của nó, gắn lúc sinh từ spawn_queue của wave đó (cùng chỗ gắn thẻ nguyền rủa, MOD-03). Mỗi wave có spawn_queue riêng; wave sau bắt đầu spawn khi đồng hồ wave hết hoặc khi người chơi gọi wave sớm (mục 3.3), dù quân hoặc queue của wave cũ còn, nên nhiều wave có thể cùng sinh quân. Trần max_alive (70) tính chung cho mọi wave; quá trần thì quân mới của mọi wave xếp hàng chờ theo thứ tự đến lượt, không bị hủy. Quân trong phòng Hazard Trial không mang nhãn wave và không tính vào max_alive của map chính |

**Wave 1 đến victory_wave (30): kịch bản cố định \[MVP].** Thành phần mỗi wave (loại quân, số lượng, hộ tống của wave boss) lấy từ sheet kịch bản wave của bảng cân bằng (WaveScript, mục 6.10). Spawner chỉ xếp thứ tự và chia nhóm theo bước 4, 5 bên dưới, không rút ngẫu nhiên thành phần. Thành phần và lối spawn (SPN-17) của wave w + 1 được chốt một lần khi wave w bắt đầu spawn (wave 1 chốt khi vào trận), để dấu hiệu báo lối, bộ bài wave và Hazard Trial (mục 3.15) dùng đúng. Thẻ nguyền rủa của wave đó (nếu có, MOD-01) cũng được rút ngay lúc chốt này; bộ bài vẫn chỉ lật thẻ khi wave đó bắt đầu spawn.

**Từ wave 31: thuật toán sinh thành phần** (chạy một lần ở cùng thời điểm chốt nói trên, dùng RNG hash(run_seed, wave_index)):

1. Tính budget(w) và spawn_duration(w).
2. Rút tập loại của wave: tối đa wave_max_enemy_types (5) loại kể cả boss (SPN-14), rút theo weight trong các loại đủ min_wave, không trùng. Loại quân mới xuất hiện lần đầu (min_wave = w) đảm bảo intro_count (2 với Archer và Bat, 1 với Brute), trừ ngân sách trước. Từ wave 31 mọi loại đã qua min_wave nên bước intro thường không còn tác dụng.
3. Lặp: lập ứng viên trong tập loại đã rút (spawn_cost không vượt ngân sách, chưa vượt max_per_wave, thỏa trần), rút theo weight, trừ ngân sách, dừng khi hết ứng viên.
4. Chia group_count = clamp(2 + floor(w/5), 2, 6) nhóm, mỗi quân cách 0.4-0.8 s, giữa nhóm nghỉ tối thiểu 3 s, giãn thêm theo SPN-15.
5. Trong mỗi nhóm, melee sinh trước, tầm xa sau.

| **Loại** | **weight** | **min\_wave** | **max\_per\_wave** |
| --- | --- | --- | --- |
| Grunt | 10 | 1 | không |
| Archer | 4 | 3 | không (thỏa SPN-05) |
| Brute | 2 | 6 | floor(w/4) |
| Bat \[Should] | 3 | 8 | floor(w/3) |
| Healer \[Should] | 2 | 10 | 3 |
| Debuffer \[Should], không làm ở v3.0 (không vào pool) | 2 | 12 | 3 |
| Shaman \[Could] | 2 | 15 | 2 |
| 7 loại mới (v2.0) | Theo bảng cân bằng | Theo bảng cân bằng | Theo bảng cân bằng |

| **ID** | **Trần** |
| --- | --- |
| SPN-05 | Archer không quá 40% số quân |
| SPN-06 | Quân hỗ trợ tổng không quá 20% |
| SPN-07 | Không sinh hỗ trợ nếu chưa có ít nhất 3 quân chiến đấu |
| SPN-08 | Wave 1-2 chỉ có Grunt (ràng buộc khi soạn kịch bản wave trong bảng cân bằng) |
| SPN-10 | Quân hộ tống: wave 1-30 theo kịch bản; từ wave 31 dùng 0.5 × budget(w), trải trong spawn_duration, sinh theo cùng thuật toán thành phần ở mục 3.7.5 |
| SPN-12 | Wave sau boss dùng công thức thường, không bù ngân sách |
| SPN-13 \[MVP] | **Kịch bản wave 1-30.** Thành phần wave 1 đến victory_wave lấy nguyên từ WaveScript (bảng cân bằng), xác định, không phụ thuộc run_seed. Từ wave victory_wave + 1 dùng thuật toán ngẫu nhiên ở trên. Wave trong kịch bản thiếu dữ liệu thì xử lý như WAVE-08 và ghi lỗi |
| SPN-14 \[MVP] | **Tối đa 5 loại mỗi wave**, đếm cả boss là một loại (wave_max_enemy_types, GameConfig). Áp cho kịch bản (runner BAL kiểm, BAL-05) và cho thuật toán từ wave 31 (bước 2) |
| SPN-15 \[MVP] | **Lịch sinh trải đủ spawn_duration.** Áp cho mọi wave (kịch bản wave 1-30 và thuật toán từ wave 31), kể cả hộ tống của wave boss. Sau khi chia nhóm (bước 4), nếu quân cuối cùng có thời điểm sinh kế hoạch sớm hơn spawn_duration(w) game time tính từ lúc wave bắt đầu spawn thì giãn đều khoảng nghỉ giữa các nhóm để quân cuối sinh đúng ở spawn_duration(w); lịch vốn dài hơn thì giữ nguyên. max_alive (SPN-19) và SPN-03 (thử lại vị trí) chỉ làm lịch dài thêm. spawn_duration(w) cũng là phần chính của đồng hồ wave thường (par_time = spawn_duration + wave_clock_extra, mục 3.3). Gọi wave sớm không rút ngắn lịch của wave đang sinh: queue của wave cũ sinh tiếp song song với wave mới (SPN-19). Wave boss: hộ tống trải tới spawn_duration, boss sinh ngay sau hộ tống thứ ceil(N/2) (SPN-18); kịch bản wave boss phải có ít nhất 1 hộ tống (BAL-05). Lịch chỉ có một nhóm (ví dụ wave boss có đúng một hộ tống, hoặc mọi quân cùng một nhóm) thì không có khoảng nghỉ để giãn: dời thẳng mục sinh cuối cùng tới đúng spawn_duration(w); các mục trước nó giữ thời điểm cũ |

**Modifier wave:** từ v3.0 thay bằng thẻ nguyền rủa (mục 3.7.9). Bỏ Horde; Fog chuyển thành kiểu thời tiết Sương mù (mục 3.16).

### 3.7.6 Công thức scale (endless)

Từ v2.0 công thức chỉ dùng từ wave 31 (wave victory_wave + 1), cho wave w là số thứ tự tuyệt đối, nằm trong ScaleConfig. Wave 1 đến 30 dùng hệ số hp_mult, dmg_mult, speed_mult của từng wave trong sheet kịch bản wave của bảng cân bằng (WaveScript, SPN-13); giá trị khởi điểm của bảng là chính công thức dưới đây nên sang wave 31 không bị gãy. budget(w) và spawn_duration(w) của wave 1-30 cũng thay bằng kịch bản (spawn_duration ghi trong bảng, dùng cho lịch sinh SPN-15 và đồng hồ wave par_time, mục 3.3).

| **Đại lượng** | **Công thức** |
| --- | --- |
| budget(w) | round(8 + 2.2(w-1) + 0.05(w-1)^2) |
| spawn_duration(w) | clamp(15 + 0.5(w-1), 15, 45) s |
| hp_mult(w) | 1 + 0.10(w-1) + 0.004(w-1)^2 |
| dmg_mult(w) | 1 + 0.06(w-1) + 0.002(w-1)^2 |
| speed_mult(w) | min(1.25, 1 + 0.005(w-1)) |

| **Wave** | **budget** | **spawn\_duration** | **hp\_mult** | **dmg\_mult** | **speed\_mult** |
| --- | --- | --- | --- | --- | --- |
| 1 | 8 | 15 | 1.00 | 1.00 | 1.000 |
| 5 | 18 | 17 | 1.46 | 1.27 | 1.020 |
| 10 | 32 | 19.5 | 2.22 | 1.70 | 1.045 |
| 15 | 49 | 22 | 3.18 | 2.23 | 1.070 |
| 20 | 68 | 24.5 | 4.34 | 2.86 | 1.095 |
| 30 | 114 | 29.5 | 7.26 | 4.42 | 1.145 |

| **ID** | **Đặc tả** |
| --- | --- |
| SCL-01 | Mọi hệ số trong ScaleConfig, đổi không cần sửa code |
| SCL-02 | Sau scale_soft_cap_wave 40, tốc độ tăng budget giảm còn một nửa: budget(w) = round(f(40) + budget_soft_cap_factor × (f(w) − f(40))), f là công thức budget ở bảng trên chưa làm tròn. hp_mult, dmg_mult vẫn tăng. Chủ động khiến run phải kết thúc |
| SCL-04 | Mục tiêu cân bằng: người thành thạo chạm victory_wave (30). Không đặt mốc wave cố định mà người mới phải thua |
| SCL-06 \[MVP] | Công thức chỉ áp từ wave victory_wave + 1. Wave 1-30 đọc hệ số từ WaveScript; thiếu thì dùng công thức và ghi cảnh báo |
| SCL-05 | Hệ số scale (hp_mult, dmg_mult, speed_mult) và thẻ nguyền rủa (MOD-03) áp lúc sinh quân, không đổi khi đã sống. Hệ số thời tiết (mục 3.16) là hệ số riêng, áp theo kiểu thời tiết đang có lên mọi quân trên map chính kể cả boss và đổi ngay khi thời tiết đổi. Các hệ số nhân với nhau (scale × thẻ nguyền rủa × thời tiết × Frost), không thay thế nhau |

### 3.7.7 Frenzy, thưởng khi chết, edge case

| **ID** | **Đặc tả** |
| --- | --- |
| EN-01 | 60 s sau lần spawn cuối của wave mang nhãn của quân (EN-30): marker định vị trên HUD (HUD-10, phần quân lẻ là \[Should]) |
| EN-02 | 240 s sau lần spawn cuối của wave mang nhãn của quân (EN-30): FRENZY. Tốc độ x1.5, mục tiêu cố định FORTRESS, bỏ qua taunt và slot chờ. Tầm xa đến tầm bắn Fortress rồi bắn. Frenzy không thay thế thang xử lý kẹt và vẫn chịu giới hạn cứng 300 s (NAV-13). Quân bị recycle trong FRENZY giữ trạng thái FRENZY (NAV-08, EN-03) |
| EN-03 | Đã FRENZY không quay lại. Cờ FRENZY thuộc về quân, không mất khi recycle (NAV-08), stagger hay đổi mục tiêu |
| EN-04 | spawn_grace: quân mới sinh (kể cả boss) bất tử, không bị nhắm, không tấn công và không dừng hold cho đến khi rời spawn_zone. Backstop: spawn_grace tự hết sau spawn_grace_max_time (10 s) dù chưa rời vùng, để không quân nào bất tử vĩnh viễn |
| RWD-03 | Kill do tower, chỉ huy (kiếm hoặc skill) đều tính. Quân bị cull do chống kẹt (NAV-09, NAV-13), chết theo boss wave victory_wave (BOSS-55) hoặc dọn cuối run không thưởng, không rơi Mithril và không tính kill. Recycle không ảnh hưởng thưởng |
| RWD-06 | **Thưởng cộng ngay khi diệt.** Gold, XP, uy tín và Mithril (RWD-08) của một quân cộng vào RunState ngay frame quân chết, một lần theo cờ is_dead; không còn ví chờ cộng cuối wave. Số nổi hiện đúng khoản đã cộng (gold sau gold_pct_total, làm tròn xuống theo mục 3.9.1). Khi đòn kết liễu đến từ chỉ huy (RWD-07), số nổi gold và XP dùng kiểu đặc biệt (màu, cỡ hoặc viền riêng, mục 4.4) để người chơi nhận ra. Quân trong Hazard Trial dùng cùng luật, nhân hệ số thưởng của wave (mục 3.15) |
| RWD-07 | **Gold theo đòn kết liễu (last-hit).** gold_reward(w) = gold_reward_gốc × gold_mult(w). Wave 1-30: gold_mult(w) lấy từ bảng thưởng theo wave (WaveRewardTable, mục 6.10), khởi điểm bằng (1 + 0.04(w-1)); từ wave 31: gold_mult(w) = 1 + 0.04(w-1). kill_gold = gold_reward(w) × last_hit_mult: last_hit_mult = 1.0 khi đòn kết liễu đến từ chỉ huy (đòn kiếm, skill, hiệu ứng vũ khí và sát thương theo thời gian do chỉ huy gây, như vùng cháy Firebomb hay Burn của Xích Tiêu Kiếm); last_hit_mult = tower_last_hit_gold_pct (0.35, khoảng 30-40%) khi đòn kết liễu đến từ tower, Barricade hay mọi nguồn khác không phải chỉ huy. Nguồn đòn cuối ghi theo nguồn của lượng sát thương làm HP về 0 (cùng nguồn dùng cho thẻ nguyền rủa Bền bỉ, MOD-04, và độ bền vũ khí, mục 3.5.13). Quân chết không do bị diệt (tự nổ EN-22, cull, chết theo boss BOSS-55) không có gold kết liễu. Hệ số last-hit áp đúng một lần, ở bước này; gold_pct_total áp sau (mục 3.9.1). Boss không dùng kill_gold mà dùng boss_gold(w) (BRW-01), luôn cho đủ 100% dù ai kết liễu và không nhân last_hit_mult; gold_pct_total vẫn áp. prestige_reward cố định theo loại, không phụ thuộc nguồn đòn |
| RWD-08 | **Mithril rơi khi diệt quân.** Quân thường bị diệt (không phải tự nổ, bị cull, chết theo boss hay bị dọn) rơi 1 Mithril với xác suất trong GameConfig: mithril_drop_pct_basic (0.01) cho Grunt và Archer, mithril_drop_pct_other (0.02) cho loại khác; hộ tống wave boss tính như quân thường; rơi bất kể ai kết liễu. Trong Hazard Trial xác suất nhân hệ số thưởng của wave (x2 đến x5, mục 3.15). Boss trên map luôn rơi boss_mithril_drop (5); boss trong phòng Hazard Trial không rơi (BRW-12). Mithril cộng ngay vào RunState (mục 3.9.3). Phép rút dùng RNG riêng seed = hash(run_seed, "mithril_drop", wave_index) theo thứ tự quân chết, để test tái hiện được |
| RWD-04 | Kill trong FRENZY nhận đủ thưởng |
| RWD-05 | Thưởng gốc (gold / uy tín): Grunt 4/1, Archer 7/2, Brute 20/5, Bat 6/2, Healer 12/3, Debuffer 9/3, Shaman 12/3. 7 loại mới theo bảng cân bằng |
| EN-05 | Chỉ huy vừa Recall, quân đang chuẩn bị đòn: đòn hụt (AI-01), chọn lại mục tiêu |
| EN-06 | Archer bị Barricade chắn: không có line-of-sight ở MVP, chỉ dùng khoảng cách |
| EN-07 | Barricade bị phá khi 5 Grunt đang đánh: cả 5 chọn lại (TWR-07) |
| EN-08 | Tower WALL là mục tiêu duy nhất nhưng ngoài tầm: Archer tiếp tục ADVANCE đến trong 11 m |
| EN-09 | Nhiều Healer hồi một quân: mỗi quân chỉ nhận một lần hồi mỗi 2 s |
| EN-10 | Khi spawn_queue rỗng và mọi quân còn sống đều là Healer (một hoặc nhiều): toàn bộ Healer đó cùng chuyển hành xử Archer (dòng "Như Archer" của bảng ETG-01) cho đến hết wave. Còn Healer lẫn quân khác thì chưa chuyển. Chuyển một lần, không quay lại. Shaman \[Could] áp dụng cùng quy tắc |
| EN-11 | Quân tầm xa bị chỉ huy chạy sát dưới 2 m: vẫn bắn, không kiting |
| EN-12 | Bị knockback vào Fortress hoặc Barricade: kẹp ngoài collider |
| EN-13 | Tua x3 với 70 quân: khớp TIME-06 |
| EN-14 | Chỉ huy chết khi quân đang ATTACK: hủy theo trình tự kết thúc Run |
| EN-29 | **Nhãn wave.** Mỗi quân mang wave_index của wave đã sinh ra nó (SPN-19), giữ tới khi chết, kể cả khi bị recycle. Nhãn dùng cho luật clear tuần tự (mục 3.3), thang quân lẻ (EN-30), viền quân tồn đọng (EN-31), thẻ nguyền rủa (MOD-03) và số lượng còn sống trên bộ bài wave (mục 4.1). Quân trong phòng Hazard Trial không mang nhãn |
| EN-30 | **Thang quân lẻ theo từng wave.** Mốc 60 s (EN-01), 240 s (EN-02) và 300 s (NAV-13) đo riêng cho từng wave, tính từ lần spawn cuối của chính wave đó. Quân của wave cũ đi tiếp thang của wave mình dù wave mới đã spawn. Quân bị cull tính như đã chết cho việc clear wave của nó, không tính kill (RWD-03) |
| EN-31 | **Viền quân tồn đọng.** Khi một wave mới bắt đầu spawn mà quân của wave cũ còn sống, quân cũ có viền theo độ cũ so với wave mới nhất đã spawn: cũ hơn 1 wave viền vàng, 2 wave viền cam, từ 3 wave trở lên viền đỏ (ví dụ wave 3 spawn khi còn quân wave 1 và wave 2: quân wave 2 viền vàng, quân wave 1 viền cam). Viền cập nhật mỗi lần có wave mới spawn. Viền chỉ dùng cho việc này; quân mang thẻ nguyền rủa dùng dấu hiệu khác (MOD-05), một quân có thể có cả hai. Màu đặt trong material ở `art/materials/` và ghi trong `art/palette.md`. Hiệu ứng giữ được từ 50 fps trở lên với 70 quân (ACP) |

### 3.7.8 Quân mới và va chạm (v2.0) \[MVP]

| **ID** | **Đặc tả** |
| --- | --- |
| EN-16 | **Tắt va chạm giữa quân.** Mọi quân (kể cả boss) không va chạm vật lý và không né nhau (không avoidance giữa quân). Quân vẫn va chạm với chỉ huy (mềm), tower, Barricade, đống đổ nát, tường, Fortress. Hệ slot đánh (CRD-01 đến CRD-05, max_attackers_*) giữ nguyên để quân không dồn một chỗ |
| EN-17 | **Tối đa 5 loại mỗi wave** kể cả boss: xem SPN-14. Áp cho cả Hazard Trial vì nhóm quái lấy từ wave (mục 3.15) |
| EN-18 | **Hiển thị trait.** Thẻ loại quân của bộ bài wave (mục 4.1) và hover quân (MSE-06) hiện biểu tượng trait của loại quân: tàng hình, tự nổ, bất tử một lần, hồi sinh, ủi thẳng, kèm chữ (UI-05). Người chơi biết trước wave có gì để chọn tower và vũ khí |
| EN-19 | **Sniper.** Quân tầm xa (is_ranged), attack_range lớn hơn tầm Arrow cấp 1 (giá trị trong bảng cân bằng). Chọn mục tiêu và dừng bắn như Archer (bảng ETG-01, EN-08, EN-11); đạn như AI-02 |
| EN-20 | **Assassin.** is_stealth: tower không chọn Assassin làm mục tiêu (bỏ khỏi danh sách hợp lệ của mục 3.6.5), Assassin không tính là "quân trong tầm" của tower. Sát thương vùng của nổ Cannon vẫn trúng Assassin nếu nó nằm trong vùng nổ của mục tiêu khác. Chỉ huy thấy Assassin ở độ mờ stealth_opacity (0.5, EnemyData, áp qua material), đánh được bằng kiếm, skill và hiệu ứng vũ khí. Máu thấp. Thanh máu (HUD-09) và hover vẫn hiện |
| EN-21 | **Rider.** move_speed cao (bảng cân bằng), cận chiến như Grunt. Không có luật riêng khác |
| EN-22 | **Suicide Squad.** explode_on_contact: chọn mục tiêu như Grunt; khi mục tiêu trong attack_range thì vào wind-up explode_windup (có telegraph vòng đỏ, FBK-06) rồi nổ: sát thương explode_damage (BLAST, scale theo dmg_mult) trong explode_radius lên chỉ huy Frontline, tower (kể cả WALL trong bán kính), Barricade, Fortress; không friendly fire quân địch (AI-03); chỉ huy Commander miễn (CMD-10); Dodge né được. Sau khi nổ quân chết **không thưởng** gold, XP, uy tín và không tính kill (vì không bị diệt), enemies_alive giảm. Bị diệt trước khi nổ thì không nổ và thưởng bình thường |
| EN-23 | **Suicide Squad Captain.** Đánh cận chiến như Grunt. explode_on_death: khi bị diệt (HP về 0) thì nổ tại chỗ sau explode_windup, cùng luật vùng nổ với EN-22, và vẫn thưởng bình thường. Bị cull (NAV-09, NAV-13) thì không nổ |
| EN-24 | **Knight.** Lần đầu HP xuống dưới invuln_hp_threshold (50% max HP) mà còn sống: bất tử invuln_duration (5 s game time), một lần mỗi con. Trong lúc bất tử, sát thương nhận = 0 và kháng mọi loại coi như 0: tower bỏ Knight khỏi danh sách hợp lệ, đòn chỉ huy hiện "IMMUNE" (như DMG-02). Cú đánh làm HP từ trên ngưỡng về 0 thì Knight chết, không bất tử. Hiển thị lớp giáp phát sáng kèm biểu tượng (UI-05) |
| EN-25 | **Brute (sửa).** is_charger: đi theo đường navmesh ngắn nhất từ lối spawn của mình thẳng tới Fortress (từ lối chính là dọc lane_curve), mục tiêu cố định FORTRESS, không chọn mục tiêu khác, không chịu khiêu khích (AGG-01) và Battle Cry (AGG-02). Va một tower trên ô grid hoặc Barricade trên đường: gây impact_damage lên công trình đó (một lần mỗi công trình mỗi Brute), rồi đi vòng tiếp, không dừng đánh. Va chỉ huy Frontline: gây sát thương đòn thường và hất văng chỉ huy impact_knockback (như cú húc của Sứ giả khe nứt), tối đa một lần mỗi 2 s; Dodge và Deploying miễn (CMB-04). Tới Fortress thì đánh Fortress bằng đòn thường ở melee_slot. Vẫn miễn knockback và stun. Trong Hazard Trial ủi về phía chỉ huy (mục 3.15) |
| EN-26 | **Undead.** revive_count = 1: lần đầu HP về 0 thì nằm xuống revive_delay (game time), không bị nhắm, không chiếm slot, rồi hồi sinh tại chỗ với đầy max HP; sau hồi sinh sát thương đòn nhân revive_dmg_mult. Thưởng gold, XP, uy tín, kill và enemy_died (EVB-54) chỉ tính ở lần chết thứ hai. Bị cull lúc đang nằm thì không thưởng. Cờ hit_by_commander giữ qua lần hồi sinh. Nguồn đòn kết liễu (RWD-07) và Mithril rơi (RWD-08) xét ở lần chết thứ hai. Không tự nổ |
| EN-27 | **Tương tác chung.** Mọi trait đọc từ EnemyData (mục 3.7.1). Hiệu ứng vũ khí (WPN) áp lên quân mới như quân thường; Knight đang bất tử không nhận hiệu ứng có sát thương. Quân mới chịu FRENZY, thang kẹt NAV và giới hạn cứng NAV-13 như quân thường |
| EN-28 | **Sniper làm tower chậm bắn.** Đạn Sniper trúng một tower có bắn (Tháp cung, Tháp pháo; trên WALL hoặc ô grid) thì tower đó chậm bắn: thời gian hồi giữa hai phát nhân 1 / (1 − tower_fire_slow_pct) (khởi điểm 0.30, tức tốc bắn giảm 30%) trong tower_fire_slow_duration (5 s game time), đọc từ EnemyData. Trúng lại khi còn hiệu lực chỉ làm mới thời gian, không cộng dồn (luật chung của hiệu ứng trạng thái, mục 3.5.7). Đạn trúng chỉ huy, Barricade, Trạm hồi phục hay Fortress chỉ gây sát thương, không gây hiệu ứng (TWR-19). Hiệu ứng chồng được với giảm tầm của thời tiết (mục 3.16) vì là hai hệ số riêng. Tower đang chậm bắn hiện dấu hiệu nhỏ trên tower (mục 4.1). Trong Hazard Trial không có tower nên Sniper chỉ bắn chỉ huy, không gây hiệu ứng |

### 3.7.9 Thẻ nguyền rủa (modifier wave, v3.0)

Thỉnh thoảng một wave ở nửa sau trận mang một thẻ nguyền rủa làm quân của chính wave đó khó chơi hơn. Thẻ nằm chung trong bộ bài wave cùng các thẻ loại quân (mục 4.1) nên người chơi thấy ngay wave này khác gì. Thay cho bảng modifier \[Should] của v2.0 (bỏ Horde, Fog thành thời tiết ở mục 3.16).

| **Thẻ** | **id** | **Tác dụng lên quân của wave đó** |
| --- | --- | --- |
| Linh hoạt | swift | Tốc độ di chuyển +25% |
| Bền bỉ | armored | Nhận ít hơn 20% sát thương từ tower và mọi nguồn không phải chỉ huy; nhận ít hơn 10% sát thương từ chỉ huy |

| **ID** | **Đặc tả** |
| --- | --- |
| MOD-01 | **Luật rút.** Chỉ từ wave curse_min_wave (21) trở đi. Mỗi wave thường có xác suất curse_chance (0.10) rút một thẻ, tỉ lệ cố định không tăng theo wave, tối đa 1 thẻ mỗi wave. Trúng thì chọn một trong các thẻ của danh sách với xác suất bằng nhau. Wave boss không bao giờ có thẻ. Áp cả ở endless sau victory_wave. Thẻ được rút cùng lúc chốt thành phần và lối spawn của wave kế (wave w + 1 chốt khi wave w bắt đầu spawn, wave 1 chốt khi vào trận; mục 3.7.5), bằng RNG của wave: cùng run_seed cho cùng kết quả. Bộ bài vẫn chỉ lật thẻ khi wave đó bắt đầu spawn, không báo trước (MOD-06) |
| MOD-02 | **Dữ liệu.** Mỗi thẻ là một Resource `.tres` trong `data/waves/` (WaveModifierData: id, khóa tên qua tr(), icon thẻ, hệ số tốc độ, hệ số sát thương nhận từ nguồn không phải chỉ huy, hệ số sát thương nhận từ chỉ huy). curse_min_wave và curse_chance nằm trong GameConfig. Không dùng bảng hệ số chung cho cả run |
| MOD-03 | **Phạm vi áp.** Chỉ quân của wave rút được thẻ: thẻ gắn lên quân lúc sinh, cùng chỗ gắn nhãn wave (SPN-19), giữ tới khi quân chết (kể cả khi recycle). Hai wave chồng nhau thì mỗi nhóm quân mang thẻ của wave mình; quân wave khác không bao giờ bị ảnh hưởng. Boss và hộ tống không bao giờ mang thẻ. Quân trong Hazard Trial không mang thẻ |
| MOD-04 | **Cách áp.** Linh hoạt nhân vào tốc độ di chuyển cùng speed_mult(w), Frost và hệ số thời tiết (SCL-05). Bền bỉ nhân vào taken_mult lúc trúng đích (DMG-06), chọn hệ số theo nguồn đòn: chỉ huy (kiếm, skill, hiệu ứng vũ khí và DoT của chỉ huy) hay mọi nguồn khác; cách xác định nguồn dùng chung với gold last-hit (RWD-07) |
| MOD-05 | **Dấu hiệu trên quân.** Quân mang thẻ có hào quang dưới chân hoặc icon trên đầu theo màu của thẻ, đủ rõ ở góc nhìn từ trên xuống và góc nhìn thứ ba, vẫn phân biệt được khi quân đó đang có viền tồn đọng (EN-31). Không dùng viền. Màu đặt trong `art/materials/` và ghi `art/palette.md`. Giữ từ 50 fps trở lên với 70 quân. Không dùng toast cho thẻ nguyền rủa |
| MOD-06 | **Thẻ trong bộ bài wave.** Khi wave có thẻ bắt đầu spawn, thẻ nguyền rủa được lật sau cùng, sau các thẻ loại quân, rồi vào xấp bài trên HUD (mục 4.1). Thẻ nguyền rủa thuộc riêng wave đã rút ra nó: không gộp với thẻ của wave khác dù cùng loại, trong xấp ghi kèm số wave, và rời xấp khi quân cuối cùng của wave đó chết (hoặc bị cull) |

## 3.8 Boss

Mỗi wave boss có đúng một boss trên map chính. Không có hai boss đồng thời trên map chính ở MVP. Boss trong phòng Hazard Trial của wave boss (mục 3.15) là bản riêng của phòng, có thể tồn tại cùng lúc với boss trên map chính; hai bản không chia sẻ trạng thái, máu hay đồng hồ.

### 3.8.1 Loại sát thương

Mọi nguồn sát thương phải khai báo damage_type.

| **Nguồn** | **damage\_type** |
| --- | --- |
| Arrow, đạn Archer | PIERCE |
| Cannon | BLAST |
| Kiếm chỉ huy | SLASH |
| Trượng phép | \[ĐÃ BỎ v2.0] Mọi vũ khí là biến thể của kiếm. MAGIC vẫn giữ trong bảng kháng nhưng chưa có nguồn |
| Hiệu ứng vũ khí (Chain Lightning, Burn) | Theo đòn kích hoạt: SLASH hoặc BLAST (WPN-04) |
| Vụ nổ Suicide Squad, Suicide Squad Captain | BLAST (EN-22, EN-23) |
| Bẫy \[Should] | TRAP |
| Skill chủ động của chỉ huy | Whirlwind SLASH, Sword Wave SLASH, Firebomb BLAST (SKL-10..12) |
| Cú rơi khỏi map | TRUE (bỏ qua giáp, kháng, i-frame, skill_mult; không tác dụng lên chỉ huy ở Commander mode) |

| **ID** | **Đặc tả** |
| --- | --- |
| DMG-01 | Lên boss: damage = raw × resist(damage_type, phase), áp dụng lúc trúng đích. resist = 0 là miễn nhiễm |
| DMG-02 | Tower dùng resist = 0 để loại mục tiêu khỏi danh sách hợp lệ. Chỉ huy đánh trúng thì hiện "IMMUNE" và không gây sát thương |
| DMG-03 | resist < 1: số nổi xám kèm nhãn "RESIST" |
| DMG-04 | Sát thương lên boss không có sàn tối thiểu 1. resist = 0 cho đúng 0 |
| DMG-05 | Sát thương TRUE (ở v1.8 chỉ còn cú rơi khỏi map, DEAD-06) không bị giảm bởi armor, skill_mult, BUFF_WARD \[Should], i-frame. Ngoại lệ duy nhất: chỉ huy ở Commander mode bất khả xâm phạm với mọi nguồn (CMD-10) |
| DMG-06 | Công thức chung lên quân thường (không phải boss), áp dụng lúc trúng đích (PRJ-07): damage = round(raw × dealt_mult × taken_mult), tối thiểu 1 nếu raw > 0, làm tròn gần nhất một lần ở cuối. raw là sát thương gốc của nguồn đã gồm hệ số đòn và suy giảm vùng nổ (combo_hit3_mult, PRJ-02). dealt_mult = 1 + tổng các khoản cộng thêm của bên gây (cộng dồn, ví dụ BUFF_FURY +0.25 cho mọi tower, Aura Tiền tuyến +0.20 cho tower trong 12 m quanh chỉ huy Frontline FRT-01, Sharpness và Tinh thông cho sát thương của chỉ huy). taken_mult = tích các hệ số giảm của bên nhận (nhân với nhau, ví dụ thẻ nguyền rủa Bền bỉ 0.8 với đòn không phải của chỉ huy và 0.9 với đòn của chỉ huy, gắn lúc sinh quân theo MOD-02, MOD-03). Hai nhóm nhân với nhau, không cộng chung: BUFF_FURY cùng Bền bỉ (đòn tower) cho 1.25 × 0.8 = 1.0. Quân thường coi như resist = 1. Lên boss: damage = round(raw × dealt_mult × resist(damage_type, phase)) theo DMG-01, không có sàn 1 (DMG-04). **DoT** (vùng cháy Firebomb): mỗi quân giữ một biến dot_remainder (float). Mỗi tick cộng raw × dealt_mult × kháng vào biến, trừ máu phần nguyên (floor) và giữ phần lẻ; sàn 1 sát thương không áp cho từng tick. Nhờ đó +5% của thẻ Tinh thông không bị làm tròn mất. |

### 3.8.2 Dữ liệu (BossData)

armor_hp, core_hp, resist_table (theo pha), move_speed, attack_*, target_rules, phase2_speed_mult, phase2_attack_rate_mult, is_ranged. Từ 16/11 thêm tham số bộ đòn và AI của Bulwark (mục 3.8.2.1). Giá trị dưới đây là ở wave 1 trước hệ số scale.

|  | **Bulwark (Siege Walker, cận chiến) \[MVP]** | **Skeletal Centipede (cận chiến) \[MVP]** | **Barrage (Artillery Mech, tầm xa) \[Should]** |
| --- | --- | --- | --- |
| Xuất hiện | Wave 5, 15, 25 (kịch bản wave) | Wave 10, 20, 30 (kịch bản wave) | Chưa nằm trong wave 1-30 |
| armor_hp / core_hp | 1200 / 900 | 1000 / 800 | 1000 / 800 |
| Tốc độ | 1.6 m/s (pha 2 x1.2) | 1.8 m/s (pha 2 x1.2) | 1.4 m/s (pha 2 x1.2) |
| Đòn | **Stomp**: damage 45, AoE 3 m có tâm ở điểm chùy nện phía trước boss (BOSS-45), wind-up 1.0 s (vòng đỏ), nhịp 3.0 s (đủ cho clip Melee_2H_Slam 2.83 s chạy hết, chùy về thế rồi blend sang Idle trước cú kế), knockback 3 m lên chỉ huy. Đánh chỉ huy thì dùng thêm Đánh thường, Stomp x3 và Combo (mục 3.8.2.1) | Nhịp đánh 2.4 s. **Slash**: damage 14, nhát thứ ba damage 22 (cooldown 4 s). **Combo**: nhiều nhát, mỗi nhát 4, nhát cuối 12, cooldown 8 s. **Spit**: phun tia độc 3 s (3 mỗi 0.3 s) để lại vũng độc bán kính 3 m, 4 mỗi 0.5 s trong 5 s, cooldown 30 s; chỉ huy đứng trong vũng bị Slow (mục 3.5.7). **Roll**: damage 30, knockback 4 m, cooldown 30 s. **Charge Roll**: lăn đuổi chỉ huy, damage 26. **Dash**: nhảy ngang né, cooldown 20 s. Mở khóa theo lần xuất hiện của chính nó: Spit từ lần 1, Roll, Dash từ lần 2, Charge Roll từ lần 3 | **Shell**: damage 40, AoE 2 m, tầm 18 m, barrage_hold_distance 13 m (BOSS-41), đạn cong 15 m/s, nhịp 3 s, đánh dấu điểm rơi 1.2 s trước khi nổ |
| Pha 2 | Nhịp đánh nhanh hơn 30% (2.3 s; đoạn chùy về thế tăng tốc để kịp blend sang Idle trước cú kế); các chuỗi đòn của mục 3.8.2.1 nhanh lên cùng tỉ lệ | Nhịp đánh nhanh hơn 30% (như Bulwark) | Bắn **2 quả** mỗi nhịp vào hai mục tiêu khác nhau nếu có |
| Miễn nhiễm pha 1 | PIERCE, MAGIC | PIERCE, TRAP | BLAST, TRAP |
| Bảng kháng pha 1 | PIERCE 0, MAGIC 0, BLAST 1.0, SLASH 0.6, TRAP 1.0 | PIERCE 0, TRAP 0, BLAST 1.0, SLASH 0.6, MAGIC 1.0 | BLAST 0, TRAP 0, PIERCE 1.0, SLASH 0.6, MAGIC 1.0 |
| is_ranged | Không | Không | Có |

Bulwark dạy cần Cannon (hoặc kiếm, skill BLAST/SLASH), Barrage dạy ngược lại là cần Arrow. Người chơi chỉ xây một loại tower sẽ bị đánh vào điểm yếu ở một trong hai boss khi có Barrage.

**MVP có hai boss.** BOSS-22 (MVP): wave 1-30 theo kịch bản wave: Bulwark ở wave 5, 15, 25 và Skeletal Centipede ở wave 10, 20, 30 (Centipede thế chỗ Barrage trong wave 1-30; Barrage vẫn là \[Should]); từ wave 31 mọi wave boss là Bulwark cho tới khi làm xoay vòng (BOSS-23). Chỉ số scale theo hp_mult(w), dmg_mult(w), speed_mult(w). Bulwark pha 1 miễn nhiễm PIERCE, MAGIC nên bắt buộc dùng Cannon, kiếm hoặc skill BLAST/SLASH, Arrow không bắn; Skeletal Centipede miễn nhiễm PIERCE, TRAP nên Arrow vẫn không bắn được ở pha 1, còn Cannon và MAGIC đều gây sát thương. Dòng Barrage trong các bảng bên dưới chỉ áp dụng khi đã làm Barrage.

**Thứ tự mục tiêu:**

| **Boss** | **Thứ tự** |
| --- | --- |
| Bulwark | Chọn giữa chỉ huy và công trình bằng điểm số (BOSS-46): boss để ý chỉ huy khi chỉ huy trong 4 m, hoặc đã đánh trúng boss trong aggro_duration và còn trong commander_leash (8 m); khiêu khích không khóa cứng mục tiêu. Công trình theo thứ tự: 1. BARRICADE trong 8 m phía trước. 2. TOWER_GROUND trong 8 m phía trước. 3. FORTRESS. Không nhắm TOWER_WALL và chỉ huy Commander |
| Barrage \[Should] | Trong tầm 18 m: 1. Tower, ưu tiên Arrow rồi gần nhất. 2. PLAYER (chỉ Frontline). 3. BARRICADE. 4. FORTRESS. Bắn khi mục tiêu trong tầm, tiếp tục ADVANCE tới khi cách mục tiêu đang nhắm barrage_hold_distance rồi mới dừng (hold, BOSS-41) |

#### 3.8.2.1 Bộ đòn và AI của Bulwark \[MVP, đề xuất 16/11]

Bulwark dùng Stomp (bảng trên) khi mục tiêu là công trình hoặc Fortress. Khi boss để ý chỉ huy Frontline (theo bảng thứ tự mục tiêu, hoặc trong Hazard Trial, HZT-14), boss chấm điểm mọi hành động (các đòn, đuổi, quay, bỏ chỉ huy để tiến lên đập công trình) theo vị trí của chỉ huy, máu của boss và thời gian chỉ huy đứng ngoài tầm, rồi chọn hành động điểm cao nhất (BOSS-46). Mọi đòn có wind-up đọc được, Dodge (i-frame) né được (BOSS-07). Số liệu nằm trong BossData, sửa tay (BAL-04). Số dưới đây là giá trị khởi điểm ở wave 1, nhân dmg_mult(w) và enrage_damage_mult như Stomp.

| **Đòn** | **Diễn biến** | **Hitbox** | **Sát thương** |
| --- | --- | --- | --- |
| Stomp | Như bảng trên. Đòn duy nhất dùng lên công trình và Fortress; với chỉ huy chỉ dùng khi chỉ huy ở trước mặt, ngoài tầm chém mà trong vòng Stomp và hết commander_stomp_cooldown (BOSS-46) | Tròn 3 m quanh điểm chùy nện (BOSS-45) | 45 BLAST, knockback chỉ huy 3 m |
| Đánh thường | Một nhát chém một tay (clip 1.57 s), chạm ở giây 0.55 | Hình quạt 120°, tầm 3.2 m phía trước | 18 SLASH |
| Stomp x3 | Ba nhát Stomp liền nhau. Mỗi nhát phát lại clip đập đất từ đầu và cắt ở 75% độ dài clip (khoảng 2.12 s mỗi nhát), chạm ở giây 0.97 của nhát đó. Mỗi nhát có telegraph riêng | Tròn quanh điểm chùy nện, bán kính 3 m, 4.5 m, 6.6 m (×1, ×1.5, ×2.2 bán kính Stomp) | 50%, 50%, 75% sát thương Stomp, BLAST (23, 23, 34), knockback chỉ huy 3 m |
| Combo | Chém một tay (1.57 s, chạm ở 0.55 s), đâm một tay (1.40 s, chạm ở 0.75 s), đập đất hai tay (2.83 s, chạm ở 1.0 s) | Chém: quạt 120°, tầm 3.2 m. Đâm: hộp rộng 1.2 m, dài 3.8 m thẳng phía trước. Đập: tròn 3 m quanh điểm chùy nện | 15 SLASH, 20 SLASH (knockback chỉ huy 1.5 m), 75% Stomp BLAST (34) |

| **ID** | **Đặc tả** |
| --- | --- |
| BOSS-44 | **Phạm vi trúng.** Đánh thường và Combo gây sát thương lên chỉ huy Frontline, tower trên ô grid, Barricade và Fortress nằm trong hitbox ở khung chạm; không trúng tower WALL (như mọi quân cận chiến, ETG-01), không friendly fire (BOSS-06). Khoảng cách đo tới điểm gần nhất của collider mục tiêu; với chỉ huy cộng bán kính capsule. Mỗi khung chạm trúng mỗi mục tiêu tối đa một lần. Chỉ huy ở Commander mode miễn (CMD-10) |
| BOSS-45 | **Tâm Stomp.** Mọi đòn Stomp (Stomp, ba nhát của Stomp x3, nhát đập của Combo) có tâm cách tâm boss stomp_forward_offset_heights (1.25) lần chiều cao model của boss về phía trước mặt, là chỗ chùy nện xuống (Bulwark cao khoảng 3.17 m nên tâm cách khoảng 3.96 m). Đứng sát hoặc sau lưng boss thì nằm ngoài vòng Stomp 3 m. Tâm được chốt lúc telegraph hiện ra; từ đó tới khung chạm boss không xoay, nên vòng đỏ và chỗ trúng luôn trùng nhau |
| BOSS-46 | **Chọn hành động bằng điểm số (utility).** Chấm điểm ở mỗi điểm quyết định: đầu mỗi lần đánh trong ATTACK (khi vào ATTACK, sau mỗi lần nghỉ, và mỗi 0.1 s khi đang quay chờ) và mỗi ai_think_interval (0.3 s game time) khi CHASE, ADVANCE, WAIT; không bao giờ giữa một đòn (BOSS-47). Đầu vào: boss có để ý chỉ huy không (bảng thứ tự mục tiêu); chỉ huy có trong vùng ai_front_arc_deg 120° phía trước không; có trong hitbox chém, trong vòng Stomp nếu nện ngay lúc đó (tâm BOSS-45, bán kính 3 m, tức khoảng 1-7 m phía trước), trong vòng thứ ba của Stomp x3 không; t_away là số giây liên tục chỉ huy đứng ngoài tầm (ngoài vùng phía trước, hoặc trước mặt mà ngoài cả tầm chém lẫn vòng Stomp), chỉ đếm khi boss để ý chỉ huy hoặc đã bỏ chỉ huy; khi chỉ huy vào tầm thì ngừng đếm, và chỉ về 0 khi chỉ huy đứng trong tầm liên tục reach_reset_time (1 s) hoặc khi boss đánh trúng chỉ huy, để chạy vòng lướt qua phía trước boss không xóa được; tổng máu (armor_hp + core_hp); có công trình để tiến lên không (trong Hazard Trial thì không); cooldown và mở khóa (BOSS-48). Điểm = trọng số × tích các điều kiện (một điều kiện không thỏa thì bằng 0). Đánh thường (1.0): để ý, trước mặt, trong tầm chém. Combo (1.0): như Đánh thường, thêm đã mở khóa và máu dưới combo_hp_threshold (50%). Stomp lên chỉ huy (0.9): để ý, trước mặt, ngoài tầm chém, trong vòng Stomp, hết commander_stomp_cooldown (6 s game time, tính từ lúc bắt đầu Stomp đó), kể cả khi đang CHASE. Stomp x3 (1.1): để ý, ở hông hoặc sau lưng, trong vòng thứ ba, đã mở khóa, hết triple_stomp_cooldown (8 s game time). Đuổi (0.5): để ý, trước mặt, ngoài tầm chém. Quay về phía chỉ huy (0.5): để ý, ở hông hoặc sau lưng; boss không vung đòn vào khoảng trống sau lưng. Tiến lên đập công trình (1.5): có công trình, điểm = 1.5 × (push_base 0.2 + 0.8 × ramp(t_away, 2.5 s, 4 s)). Boss không để ý chỉ huy thì chỉ còn Tiến lên, giống hành vi thường. Chỉ huy đứng trước mặt trong tầm thì luôn bị đánh; đứng ngoài tầm (vòng sau lưng, thả diều) khoảng 3 s thì boss bỏ chỉ huy đi phá công trình. Khi bỏ chỉ huy, boss xóa khiêu khích và phớt lờ chỉ huy ít nhất push_commit_time (4 s game time); sau đó chỉ quay lại khi chỉ huy vào tầm phía trước. Nhóm hành động boss đang làm (đánh chỉ huy hay tiến lên) được nhân stickiness (×1.15) để không đổi qua lại liên tục. Lấy hành động điểm cao nhất; các hành động cách điểm cao nhất không quá tie_margin (10%) thì rút ngẫu nhiên tỉ lệ với điểm (nên dưới 50% máu Đánh thường và Combo là 50/50). Phép rút dùng RNG riêng seed = hash(run_seed, "boss_ai", wave_index) để test và replay tái hiện được. Mục tiêu là công trình hoặc Fortress: chỉ Stomp, boss quay tại chỗ về phía công trình trước nếu vòng Stomp ở hướng hiện tại không chạm nó (hoặc tới khi lệch không quá 10°) |
| BOSS-47 | **Khóa khi tung đòn, quay khi nghỉ.** Từ lúc bắt đầu một đòn (wind-up) tới khi đòn hoặc cả chuỗi (combo, Stomp x3) kết thúc, boss đứng yên (velocity = 0) và giữ nguyên hướng, nên người chơi có thể lách sang hông hoặc vòng ra sau lưng để né. Trong khoảng nghỉ giữa hai đòn (BOSS-49) boss quay về phía mục tiêu với tốc độ tối đa ai_turn_rate_deg (90°/s), nhân cùng tỉ lệ rút ngắn nhịp đánh ở pha EXPOSED và Cuồng nộ (BOSS-49: khoảng 117°/s ở EXPOSED, khoảng 152°/s khi có cả hai); trong Hazard Trial nhân thêm hazard_turn_rate_mult (×2, tức 180°/s ở pha 1) vì trong phòng không có công trình để boss bỏ chỉ huy mà tiến lên (BOSS-46): chỉ huy chạy 6 m/s vòng quanh boss ở bán kính r quét khoảng 344/r °/s, sát mép boss (r khoảng 2 m) là khoảng 172°/s. Khi mục tiêu là chỉ huy, còn phải quay hơn 15° và clip đòn trước đã xong, boss vừa quay vừa đi chậm theo hướng mặt với 35% move_speed (clip Walking theo tốc độ đó) thay vì xoay tại chỗ; với công trình và Fortress boss xoay tại chỗ để không rời boss_melee_point (BOSS-40). Hướng dùng để chọn đòn và chốt tâm Stomp là hướng thật của boss lúc đó |
| BOSS-48 | **Mở khóa theo lần xuất hiện.** Lần xuất hiện n là số lần chính boss đó đã vào trận tính tới wave hiện tại: wave 1-30 đếm theo kịch bản wave (Bulwark wave 5, 15, 25 là n = 1, 2, 3; Skeletal Centipede wave 10, 20, 30 là n = 1, 2, 3), từ wave 31 mỗi wave boss tính thêm một lần. Không còn là wave_index / boss_wave_interval. Boss không có trong kịch bản thì dùng công thức cũ. Stomp x3 mở từ n ≥ triple_stomp_unlock_appearance (2), Combo mở từ n ≥ combo_unlock_appearance (3). Boss trong Hazard Trial dùng bộ đòn của lần xuất hiện n − hazard_appearance_offset (1), thấp nhất là n = 1 (HZT-14) |
| BOSS-49 | **Khoảng hở sau đòn.** Sau Đánh thường boss nghỉ attack_recovery (0.6 s); sau Stomp x3 và Combo nghỉ heavy_attack_recovery (1.75 s) để người chơi đánh trả. Pha EXPOSED và Cuồng nộ rút ngắn các chuỗi và khoảng nghỉ cùng tỉ lệ rút ngắn nhịp Stomp (attack_interval chia phase2_attack_rate_mult và enrage_attack_rate_mult) |
| BOSS-50 | **Ngắt chuỗi và mục tiêu độ khó.** Chuỗi đang chạy dừng ngay khi boss chết, vào TRANSITION (vỡ giáp), mục tiêu chết hoặc mất hợp lệ (chọn lại theo ETG-04), hoặc boss rời ATTACK. Mục tiêu cân bằng: ăn trọn một chuỗi không giết chỉ huy đầy máu ở wave của nó (wave 5: Stomp x3 gây 80, Combo gây 69 trên 100 HP); các wave sau kiểm lại khi playtest (Phụ lục C mục 68) |

### 3.8.3 Luật chung của boss

| **ID** | **Đặc tả** |
| --- | --- |
| BOSS-01 | Miễn taunt, knockback, hồi máu, buff Healer và Shaman, Slow, Stun, Weaken. Ngoại lệ v2.0: hiệu ứng vũ khí (kể cả làm chậm của Frost) có tác dụng lên boss theo WPN-05. Hệ số thời tiết (mục 3.16) áp lên boss như quân thường; thẻ nguyền rủa không bao giờ áp lên boss (MOD-03) |
| BOSS-02 | Không dùng slot đánh (không chiếm melee_slot). Không tính vào max_alive (vẫn tính vào enemies_alive) |
| BOSS-03 | Agent điều hướng lớn nav_layer_large (bán kính 1.6 m). Luôn còn đường đi rộng tối thiểu path_check_min_width (3.2 m) tới cổng Fortress và tới boss_melee_point nhờ luật cấm chặn kín (GRID-07) và vùng cấm xây quanh điểm đứng (GRID-08) |
| BOSS-04 | **Kẹt** (NAV-01 với ngưỡng boss_stuck_time 5 s): boss không bao giờ bị recycle hay cull. Bậc 1: tính lại đường với agent lớn. Bậc 2 (thêm 5 s): nếu vật cản là Barricade hoặc tower trên ô grid thì đặt vật đó làm mục tiêu bắt buộc để Stomp hoặc Shell phá đường. Bậc 3 (thêm 5 s): hop tới điểm nav hợp lệ gần nhất trong boss_hop_radius (6 m) theo chiều tiến, không vượt Fortress. Từ v2.0 boss không va chạm quân hộ tống (EN-16) nên bỏ bậc xuyên qua hộ tống của v1.9. Mọi bậc ghi log. Thang này độc lập với NAV-07, vẫn là MVP dù NAV-07 là \[Should]. Khi mục tiêu là chỉ huy thì không đo kẹt, vì tiến độ đo dọc lane mà boss đuổi chỉ huy có thể rời lane (17/11). **Ngoại lệ của Skeletal Centipede (24/11):** thân rết dài nên đuổi chỉ huy hay bị tower hoặc Barricade chặn ngang. Khi đuổi chỉ huy mà chạm một tower trên ô grid hoặc Barricade và đi chậm hơn blocked_speed_share (25%) tốc độ đi trong blocked_retarget_time (0.85 s) liên tiếp, rết đặt vật đó làm mục tiêu và đánh tới khi vật vỡ, hết blocked_lock_time (8 s) hoặc chỉ huy vào tầm chém thì quay lại chỉ huy. Tower WALL và Fortress không tính là vật chặn. Ba tham số nằm trong CentipedeBossData. Thang 3 bậc ở trên vẫn giữ nguyên khi mục tiêu không phải chỉ huy |
| BOSS-05 | spawn_grace (EN-04) áp dụng cho boss |
| BOSS-06 | Mọi đòn của Bulwark (mục 3.8.2.1) và Shell không friendly fire quân địch. Gây sát thương tower, Barricade, Fortress, chỉ huy |
| BOSS-07 | Mọi nhát Stomp (kể cả trong Stomp x3 và Combo) và Shell có telegraph; nhát chém, nhát đâm có wind-up đọc được. Dodge (i-frame) né được mọi đòn. Knockback của Stomp và nhát đâm bị miễn khi Dodge hoặc Deploying |
| BOSS-08 | command_post cách slot gần nhất (kể cả ô grid, GRID-03) tối thiểu 3 m để hiệu ứng nổ không chồng lên chỉ huy (chỉ mang tính hình ảnh, chỉ huy ở Commander mode không nhận sát thương). Không còn liên quan tới hiệu ứng nổ Overload |
| BOSS-42 \[MVP] | Hộ tống và boss tính hit_by_commander như quân thường (XP-03). Boss chết cho XP boss (30) theo bảng XP |
| BOSS-43 \[MVP] | Khi Cuồng nộ mà chỉ huy ở Commander mode: tower vẫn bắn bình thường (không có Aura), Fortress chịu 1.5 lần sát thương đòn boss, người chơi có thể Deploy để thêm Aura và skill. Đây là lựa chọn rủi ro cố ý |

### 3.8.4 Pha giáp

Hai thanh HP tách biệt.

ARMORED --(armor_hp = 0)--> TRANSITION (2.5 s) --> EXPOSED --(core_hp = 0)--> DEAD\
ARMORED | TRANSITION | EXPOSED --(boss_timer = 0)--> thêm cờ ENRAGED (không đổi pha, ENR-01)

| **Pha** | **Bảng kháng** | **Hành vi** |
| --- | --- | --- |
| ARMORED | resist_table pha 1 | Đánh, di chuyển bình thường. Sát thương chảy vào armor_hp |
| TRANSITION | Mọi loại x1.5, không miễn nhiễm | Choáng 2.5 s, không di chuyển, không tấn công. Sát thương chảy vào core_hp |
| EXPOSED | Mọi loại x1.25, không miễn nhiễm | Lõi phát sáng, tốc độ và nhịp đánh tăng theo phase2_speed_mult và phase2_attack_rate_mult |

| **ID** | **Đặc tả** |
| --- | --- |
| BOSS-09 | Sát thương dư khi armor_hp về 0 bị bỏ |
| BOSS-10 | Chuyển pha một lần, cờ phase_broken |
| BOSS-11 | Đồng hồ không dừng trong TRANSITION |
| BOSS-12 | Không hồi giáp, không có pha thứ ba ở MVP |
| BOSS-13 | Một thanh máu ở dưới giữa (ngay trên thẻ thưởng, mục 4.1), giáp phủ lên lõi; ngay dưới thanh máu là hàng biểu tượng loại sát thương đang miễn nhiễm với vòng gạch chéo. Đây là chỗ duy nhất hiện miễn nhiễm (không còn dòng miễn nhiễm ở intro hay toast kiểm tra miễn nhiễm) |
| BOSS-14 | Quân hộ tống không bị ảnh hưởng bởi chuyển pha |

### 3.8.5 Đồng hồ Cuồng nộ

| **Tham số** | **Công thức** | **Ví dụ** |
| --- | --- | --- |
| boss_timer (đồng hồ Cuồng nộ) | min(120, 90 + 3(n−1)) s, n = w/5 | n=1: 90 s, n=2: 93 s |

| **ID** | **Đặc tả** |
| --- | --- |
| BTM-02 | Đồng hồ chạy nội bộ theo BTM-05. Thanh boss không hiển thị số đếm. |
| BTM-03 | Không cộng thêm giờ ở MVP. Relic tăng giờ là \[Could] |
| BTM-04 | Mốc cảnh báo: T-30 s toast cam "Boss sắp cuồng nộ" kèm dòng "Còn {seconds} giây" (mục 4.3), T-10 s bíp mỗi giây, T-0 Cuồng nộ (ENR-01). Không còn mốc T-20, T-15, T-5 và không khóa tua x1 |
| BTM-05 | **Bắt đầu khi boss xuất hiện.** boss_timer bắt đầu đếm lúc boss sinh (SPN-18), theo game time. Đồng hồ đứng trong lúc trận dừng vì intro boss (BOSS-52) và khi Pause, nên thời gian đếm thật bắt đầu khi intro 2 s kết thúc. boss_timer là nhịp duy nhất của wave boss: wave boss không có đồng hồ wave (mục 3.3). Boss trong phòng Hazard Trial không có boss_timer |

### 3.8.6 Flow wave boss

Wave boss bắt đầu spawn (hộ tống) -> boss xuất hiện ngay sau hộ tống thứ ceil(N/2) (SPN-18) -> BOSS_INTRO, đóng băng tất cả 2 s (BOSS-52) -> BOSS_COMBAT, boss_timer chạy (BTM-05) -> boss chết -> chờ map sạch -> PREP sau boss post_boss_prep (30 s, BOSS-53) -> wave kế spawn

Wave boss không còn PREP bắt buộc hay SUMMARY. **Báo trước:** từ wave ngay trước wave boss tới hết wave boss, icon cạnh số wave là đầu lâu đỏ hai sừng (mục 4.1). Khi wave boss bắt đầu spawn, thẻ boss trong bộ bài wave có viền riêng, kèm cảnh báo vũ khí sẽ rơi nếu còn (WPN-14). Thông tin miễn nhiễm hiện dưới thanh máu boss (BOSS-13). Hazard Trial của wave boss có boss trong phòng (mục 3.15).

| **ID** | **Báo trước wave boss** |
| --- | --- |
| BOSS-15 \[Should] | Cảnh báo không chặn khi wave ngay trước wave boss bắt đầu, nếu không có tower gây được sát thương lên boss ở pha 1 (Frontline luôn gây được 60% nên không bế tắc) |
| BOSS-16 | \[ĐÃ XÓA v1.8] |

| **ID** | **Intro boss và nhịp wave boss (v3.0)** |
| --- | --- |
| BOSS-51 | **Dải tên boss.** Khi boss sinh (SPN-18), dải tên boss chạy đúng boss_intro_duration (2 s, thời gian thực; vào và ra gọn trong khoảng đó): dải chéo kiểu truyện tranh ngang giữa màn hình, tên boss lớn bên trái, ảnh boss bên phải, không có dòng miễn nhiễm (bố cục và chuyển động ở mục 4.1). Không bỏ qua được. Camera không lia tới boss. Boss trong phòng Hazard Trial không có dải tên |
| BOSS-52 | **Đóng băng tất cả trong intro.** Trong suốt boss_intro_duration (2 s), toàn bộ trận đứng: chỉ huy (chặn mọi input gameplay), tower, quân, boss, projectile, telegraph. Làm bằng lý do pause BOSS_INTRO của TimeManager (TIME-14), nên mọi đồng hồ gameplay cũng đứng: đồng hồ wave, boss_timer, hồi chiêu (skill, sửa thành, đổi vũ khí), cửa sổ Thu hồi, thang quân lẻ. Hết 2 s mọi thứ chạy lại cùng lúc và wave vào BOSS_COMBAT. Esc vẫn mở menu Pause; đồng hồ intro dừng khi Pause, bỏ Pause thì intro chạy tiếp phần còn lại. Chỉ huy đang ở phòng Hazard Trial thì phòng cũng đứng theo và dải vẫn hiện. Chỉ huy không cần bất tử vì không gì gây sát thương được trong lúc dừng. Mức tua được nhớ rồi tự về x1 khi intro bắt đầu, hết intro tự trả lại đúng mức đã nhớ (TIME-12); dải chạy theo thời gian thực nên không phụ thuộc tua. Thời gian dừng không tính vào run_elapsed |
| BOSS-53 | **Không chồng wave khi boss còn sống.** Trong wave boss, từ lúc wave bắt đầu spawn tới khi boss chết và map sạch: wave kế không spawn và nút wave kế tiếp ẩn. Boss chết thì không có đếm ngược nào chạy ngay: chờ map sạch (kể cả hộ tống còn lại và quân wave cũ), rồi vào PREP sau boss post_boss_prep (30 s game time) bảo đảm, có thưởng PREP (luật PREP và thưởng PREP ở mục 3.3). Nút wave kế tiếp hiện ngay khi PREP đó bắt đầu (bấm thì wave kế spawn ngay, mục 3.3) |
| BOSS-54 | **Boss trong phòng Hazard Trial.** Ở wave boss, nhóm quân của phòng gồm boss của wave và quân thường của wave (mục 3.15). Boss trong phòng là bản riêng: không dải tên, không boss_timer và không Cuồng nộ, không rơi vũ khí, không rơi Mithril (khác boss trên map, BRW-12), không cộng lượt sửa thành, không ghi bosses_defeated; gold và XP nhân hệ số thưởng của wave như mọi quân trong phòng. Dùng bộ đòn theo BOSS-48 (hazard_appearance_offset) |
| BOSS-21 | Boss chết trước giờ: chuỗi chết 2 s, hủy đồng hồ, không Cuồng nộ |

### 3.8.7 Cuồng nộ (Enrage, thay Overload)

Xảy ra khi boss_timer về 0 và boss còn sống. Không có sát thương TRUE, không phá tower, không phạt chỉ huy; hạ boss chậm chỉ làm boss mạnh hơn.

| **ID** | **Đặc tả** | **Tag** |
| --- | --- | --- |
| ENR-01 | boss_timer <= 0 và boss còn sống: đặt boss_enraged = true (một lần mỗi wave), phát `boss_enraged`, banner T1 "Boss đã vào trạng thái cuồng nộ" (ALR-04). Xử lý ở cuối physics frame, sau xử lý sát thương và kiểm tra thua | MVP |
| ENR-02 | Hiệu ứng: move_speed × enrage_speed_mult (1.3), attack_interval ÷ enrage_attack_rate_mult (1.3), sát thương đòn × enrage_damage_mult (1.5). Chồng lên pha 2 / EXPOSED. Vĩnh viễn đến khi boss chết. Không đổi HP, kháng, không hồi giáp | MVP |
| ENR-03 | Không sát thương TRUE, không phá tower, không phạt chỉ huy. Chỉ huy Commander vẫn bất khả xâm phạm (CMD-10). Fortress chỉ chịu sát thương thường từ đòn boss (đã nhân) | MVP |
| ENR-04 | Boss chết đúng frame timer = 0: xử lý boss chết trước, không Cuồng nộ. Fortress sập cùng frame: thua đè thắng (BOSS-28) | MVP |
| ENR-05 | Khi Cuồng nộ, lõi boss phát sáng đỏ, xuất hiện banner ALR-04 và viền thanh máu boss đổi sang đỏ thẫm, phát sáng neon đỏ nhẹ (thanh vẫn đầy theo máu, mục 4.1). | MVP |
| ENR-06 | Wave boss clear theo luật clear tuần tự như mọi wave (mục 3.3): boss và hộ tống phải chết hết. Cuồng nộ không có lối thoát: cách duy nhất là hạ boss. Luôn có đường thắng vì kiếm gây ≥ 60% lên boss (mục 2.8) | MVP |

### 3.8.8 Retreat \[ĐÃ XÓA v1.8]

Toàn bộ mục này bị xóa: RET-01 đến RET-12, Retreat Zone, phím F, nút Retreat HUD, EVB-24 (`retreat_zone_changed`), Area3D `Retreat Zone` và các tham chiếu tới Retreat Zone trong điều kiện loại ô grid (GRID-03). Lý do: Retreat cùng Overload khiến vòng boss xoay quanh việc trốn về thành. ID RET-xx không được dùng lại.

### 3.8.9 Thưởng boss

| **ID** | **Đặc tả** |
| --- | --- |
| BRW-01 | Diệt boss: boss_gold(w) = boss_gold_base (100) × gold_mult(w) (wave 1-30 theo WaveRewardTable, khởi điểm 100 × (1 + 0.04(w-1)); từ wave 31 theo công thức), boss_prestige 15. Boss luôn cho đủ 100% dù ai kết liễu (không nhân last_hit_mult); gold_pct_total vẫn áp (mục 3.9.1, GLD-13). Cộng ngay khi boss chết (RWD-06) |
| BRW-02 | Diệt boss sau khi Cuồng nộ: boss_gold và boss_prestige nhân enrage_reward_mult (0.5), làm tròn xuống. Thưởng từ hộ tống tính bình thường |
| BRW-03 | \[Should] Diệt boss cho lượt 3 chọn 1 nâng hạng (skill hiếm) |
| BRW-05 | \[ĐÃ XÓA v1.8] |
| BRW-06 | Ghi bosses_defeated, hiển thị ở RunEnd |
| BRW-08 | Lượt thưởng không đổi emg_repair_cd: cooldown 60 s tiếp tục đếm bình thường theo game time (BRW-10). Chủ đích: lượt thưởng là kho dự trữ cho các lần dùng sau; cooldown không bị reset để không dùng liên tiếp được. Với start_wave > 1 \[Should], các boss đã bỏ qua khi xuất phát không được tính bù (STR-08) |
| BRW-10 | **Lượt sửa thành:** ngay frame boss trên map chính bị diệt (kể cả sau Cuồng nộ), cộng +1 vào emg_repair_charges, tối đa emg_repair_charges_max (3); đang đầy thì lượt thừa bị bỏ, không bảo lưu. Không chờ wave clear (quân hộ tống hay quân wave cũ còn sống không làm chậm việc cộng). Không cộng nếu run kết thúc cùng frame (thua đè thắng, BOSS-28). Wave thường không cộng; boss trong phòng Hazard Trial không cộng (BOSS-54). Hiển thị toast vàng "Sửa khẩn cấp +1 ({value}/{max})" (mục 4.3). Luật sửa thành ở mục 3.6.1 |
| BRW-11 \[MVP] | **Vũ khí:** boss trên map chính ở wave 5, 10, 15, 20, 25 bị diệt thì nhận ngay một vũ khí chưa có theo WPN-14, cùng frame và cùng điều kiện với BRW-10. Vũ khí mới được tự cầm ngay, không tính là đổi vũ khí nên không kích hoạt hồi chiêu đổi vũ khí (mục 3.5.13). Thẻ vũ khí hiện giữa màn hình rồi bay vào ô đổi vũ khí, kèm toast vàng "Nhận vũ khí {name}." (mục 4.1, 4.3); không pause. Boss trong phòng Hazard Trial không cho phần uy tín của BRW-01, không cho BRW-10 hay BRW-11 (BOSS-54) |
| BRW-12 | **Mithril từ boss:** mỗi boss bị diệt trên map chính (kể cả sau Cuồng nộ) rơi boss_mithril_drop (5) Mithril, cộng ngay vào RunState (RWD-08, mục 3.9.3). Boss trong phòng Hazard Trial không rơi Mithril (HZT-23). enrage_reward_mult (BRW-02) không giảm Mithril |

### 3.8.10 Boss trong endless

| **ID** | **Đặc tả** |
| --- | --- |
| BOSS-22 | Wave boss khi w % 5 == 0. Wave 1-30 theo kịch bản wave: Bulwark ở 5, 15, 25 và Skeletal Centipede ở 10, 20, 30, chỉ số scale theo wave. Từ wave 31 mọi wave boss là Bulwark cho tới khi làm xoay vòng. \[Should] Khi làm Barrage: từ wave 31 rút theo BOSS-23 |
| BOSS-23 \[Should] | Từ n >= 3: rút ngẫu nhiên từ pool bằng RNG wave, không lặp boss ngay trước |
| BOSS-24 | Chỉ số nhân hp_mult(w), dmg_mult(w), speed_mult(w) (wave 1-30 lấy từ WaveScript, từ wave 31 theo công thức, mục 3.7.6). Không có hệ số riêng ở MVP. Bảng dưới tính theo công thức, cũng là giá trị khởi điểm của bảng cân bằng |
| BOSS-25 | boss_timer tăng chậm, trần 120 s |
| BOSS-26 \[Should] | start_wave > 1: boss theo số thứ tự tuyệt đối (luân phiên theo n khi đã có Barrage) |

| **Wave** | **Boss (MVP)** | **armor\_hp** | **core\_hp** | **Sát thương đòn (Stomp, Slash)** | **boss\_timer** |
| --- | --- | --- | --- | --- | --- |
| 5 | Bulwark | 1757 | 1318 | 57 | 90 s |
| 10 | Skeletal Centipede | 2224 | 1779 | Slash 24 | 93 s |
| 15 | Bulwark | 3821 | 2866 | 100 | 96 s |

\[Should] Barrage không nằm trong wave 1-30 (wave 10 là Skeletal Centipede); khi làm Barrage thì nó vào pool xoay vòng từ wave 31 (BOSS-23); ở wave 10 nó sẽ có armor_hp 2224, core_hp 1779, Shell 68, 93 s. Số trong bảng tính từ hp_mult(w), dmg_mult(w) chưa làm tròn (wave 10: 2.224 và 1.702), làm tròn gần nhất một lần ở cuối.

Kiểm tra cân bằng thô wave 5: Cannon cấp 1 (\~14 dps mỗi cái, 2 cái) cộng kiếm 60% (\~27 dps) cho \~55 dps lên giáp, xấp xỉ 32 s phá giáp. Pha lõi \~14 s (gồm TRANSITION 2.5 s nhận x1.5, rồi EXPOSED x1.25). Cộng thời gian boss đi vào tầm (\~27 s) là \~73 s trong giới hạn 90 s. Mục tiêu playtest: 60-75% người mới diệt được Bulwark trước giờ. Số trong bảng tính từ hp\_mult và dmg\_mult chưa làm tròn (ví dụ wave 5: 1.464 và 1.272), làm tròn gần nhất một lần ở cuối.

### 3.8.11 Edge case boss

| **ID** | **Tình huống** | **Xử lý** |
| --- | --- | --- |
| BOSS-27 | Boss chết đúng frame boss_timer = 0 | Boss chết xử lý trước, không Cuồng nộ (ENR-04) |
| BOSS-28 | Boss chết cùng frame Fortress sập | Thua đè thắng, FORTRESS_DESTROYED |
| BOSS-29 | \[ĐÃ XÓA v1.8] | |
| BOSS-30 | \[ĐÃ XÓA v1.8] | |
| BOSS-31 | Boss chỉ còn Cannon và kiếm khả dụng (ví dụ Barrage \[Should] phá hết tower WALL) | Không bế tắc: kiếm gây 60%, Firebomb gây 100% (BLAST) |
| BOSS-32 | Bulwark tới Fortress trước hết giờ | Đánh bằng Stomp tại boss_melee_point (BOSS-40), không chiếm melee_slot. Có thể tank bằng Frontline |
| BOSS-33 \[Should] | Barrage không có mục tiêu trong 18 m | ADVANCE tới khi có |
| BOSS-34 | Chỉ huy đứng giữa vòng Stomp và Battle Cry | Không taunt boss nhưng taunt hộ tống. Stomp theo target_rules |
| BOSS-35 | Chuyển pha khi chỉ huy đang đánh | Đòn tiếp theo chảy vào core_hp với x1.5 |
| BOSS-36 | \[ĐÃ XÓA v1.8] | BOSS_COMBAT cho tua x2/x3 bình thường (TIME-12) |
| BOSS-37 | Boss trong spawn_zone chưa bị nhắm | Bất tử. Ra khỏi vùng sau ~8 s, tối đa spawn_grace_max_time 10 s (EN-04) |
| BOSS-38 | Abandon giữa wave boss | Chốt ABANDONED |
| BOSS-55 | Boss wave victory_wave (30) bị diệt | Ngay frame đó mọi quân địch còn sống trên map chính chết theo: không thưởng, không rơi Mithril, không tính kill (RWD-03), Suicide Squad Captain không nổ, Undead không hồi sinh. Run thắng như END-11 và hiện màn thắng tự đóng (mục 3.2.4, 4.1); PREP sau boss post_boss_prep bắt đầu như mọi wave boss (BOSS-53). Chỉ huy đang ở phòng Hazard Trial thì quân trong phòng không bị ảnh hưởng |
| BOSS-56 | Boss sinh khi chỉ huy đang ở phòng Hazard Trial hoặc đang mở vòng chọn, hộp xác nhận | Intro vẫn chạy và trận dừng theo BOSS-52 (kể cả phòng Hazard). Vòng chọn, hộp xác nhận và panel đang mở giữ nguyên; thao tác gameplay bị chặn trong 2 s intro |
| BOSS-39 | enemies_alive == 0 nhưng đồng hồ còn (lỗi) | Coi như boss chết (BOSS-21), ghi log |
| BOSS-40 | Vị trí đứng của Bulwark khi tới Fortress (boss_melee_point) | Marker3D do Level đặt, một điểm mỗi level, ngoài tường Fortress ở giữa mặt tường hướng ra arena (arena: (-15, 0, 0), cách mặt cổng x = -16.9 khoảng 1.9 m). Ràng buộc: tâm boss cách mặt ngoài collider Fortress từ 1.6 m (bán kính agent nav_layer_large, BOSS-03) đến 2.0 m để tâm Stomp (BOSS-45, khoảng 3.96 m phía trước) rơi vào tường và AoE 3 m luôn chạm Fortress; nằm trên navmesh của agent lớn; không nằm trong collider tower hay Barricade (bảo đảm bởi vùng cấm xây GRID-08). Bulwark đi tới điểm này, dừng, quay mặt về Fortress rồi Stomp theo nhịp (BOSS-32), không chiếm melee_slot (BOSS-02). Thiếu marker: dùng điểm navmesh gần cổng nhất cách tường 1.8 m và ghi log. Barrage không dùng, đứng ở tầm bắn (BOSS-01). Quân không va chạm Bulwark (EN-16) nên không bị Bulwark chắn đường |
| BOSS-41 \[Should] | Barrage dừng ngoài tầm mọi tower | Shell tầm 18 m lớn hơn tầm Arrow và Cannon ở các cấp thấp (Arrow cấp 1 là 14 m, tầm theo cấp trong bảng cân bằng), nên nếu Barrage dừng ngay khi có mục tiêu trong tầm thì không tower nào bắn trả được. Vì vậy Barrage bắn từ 18 m nhưng chỉ dừng khi cách mục tiêu đang nhắm barrage_hold_distance (13 m), nhỏ hơn tầm Arrow cấp 1 (14 m), nên tower Arrow ở mọi cấp bị nhắm đều bắn trả được. Mục tiêu bị phá thì chọn lại (ETG-03) và tiếp tục ADVANCE nếu cần. Không dừng khi còn trong spawn_zone (EN-04) |

## 3.9 Kinh tế: Gold, Mithril, Uy tín, Danh vọng

Game có ba loại tiền tệ: gold và Mithril chỉ tồn tại trong run, danh vọng lưu vĩnh viễn. Từ v3.0 mọi phần thưởng từ quân (gold, XP, uy tín, Mithril) cộng ngay khi quân chết; không còn khoản cộng lúc hết wave ngoài thưởng PREP (mục 3.3).

|  | **Gold** | **Mithril** | **Uy tín và Danh vọng** |
| --- | --- | --- | --- |
| Phạm vi | Trong run, mất khi hết run | Trong run, mất khi hết run | Uy tín tích lũy trong run, quy đổi thành Danh vọng lưu vĩnh viễn |
| Kiếm từ | Diệt quân (100% khi Hero kết liễu, tower_last_hit_gold_pct khi trụ kết liễu), boss, Hazard Trial (nhân hệ số thưởng), bán và Thu hồi tower | Quân rơi khi chết: boss trên map 5 (boss trong phòng Hazard không rơi), quân thường theo tỉ lệ, trong Hazard Trial tỉ lệ nhân hệ số thưởng (MTH-08) | Diệt quân, boss (cộng ngay), hoàn thành wave khi có PREP (không từ Hazard Trial) |
| Tiêu vào | Xây, nâng cấp | Sửa thành (mục 3.6.1), sửa vũ khí (mục 3.5.13) | Meta shop, mở khóa |
| Vai trò | Áp lực chọn lựa trong run; thưởng việc Hero tự tay kết liễu | Người chơi tự chọn tiêu vào độ bền thành hay độ bền vũ khí | Tiến triển giữa các run |

**Nguyên tắc:** gold luôn khan hiếm. Run bắt đầu với 0 gold và hai trụ có sẵn. Giá 36 cấp tower và thưởng gold theo wave nằm trong bảng cân bằng (mục 6.10); bảng phải giữ được nguyên tắc người chơi không đủ gold để nâng mọi công trình cùng lúc và phải chọn. Hero là nguồn gold chính: trụ tự giết quân vẫn cho gold nhưng chỉ khoảng một phần ba.

### 3.9.1 Gold

| **Nguồn** | **Công thức** |
| --- | --- |
| Diệt quân | kill_gold = gold_reward_gốc × gold_mult(w) × last_hit_mult, last_hit_mult = 1.0 khi Hero kết liễu, tower_last_hit_gold_pct (0.35) khi trụ, Barricade hay nguồn khác kết liễu (GLD-11, GLD-12) |
| Diệt boss | boss_gold(w) = boss_gold_base × gold_mult(w), luôn đủ 100% dù ai kết liễu (khởi điểm 100 × (1 + 0.04(w-1))); nhân enrage_reward_mult nếu boss chết sau Cuồng nộ (GLD-13) |
| Hazard Trial | kill_gold và boss_gold của quân trong phòng nhân hệ số thưởng của wave (x2 đến x5), cộng ngay khi quân chết (GLD-14) |
| Bán tower | sell_refund_pct (0.90) tổng gold đã bỏ vào trụ, tới sell_refund_cap (0.95) với mục shop Hoàn vốn (mục 3.6.4, SHP-14) |
| Thu hồi tower | 100% tổng gold đã bỏ vào trụ, trong reclaim_window (30 s) đầu khi trụ chưa được dùng (mục 3.6.4) |

gold_credit = (kill_gold hoặc boss_gold) × (1 + gold_pct_total)

gold_pct_total = gold_pct_meta + gold_pct_buff (cộng, không nhân chồng). MVP: gold_pct_buff = 0 vì buff là \[Should]. Không áp lên tiền bán và Thu hồi. gold_credit cộng vào bộ tích lũy gold_carry (float trong RunState); ví gold tăng đúng phần nguyên của gold_carry, phần lẻ giữ lại cho lần sau, nên làm tròn xuống vẫn chỉ xảy ra một lần trên tổng. gold_mult(w) của wave 1-30 lấy từ bảng thưởng theo wave (WaveRewardTable), từ wave 31 bằng 1 + 0.04(w-1). w là số wave của quân (nhãn wave gắn lúc spawn, mục 3.3), không phải wave đang chạy. Bỏ clear_mult, mốc Fast/Normal/Slow và wave_gold_base của v2.0.

**Mục tiêu playtest:** gold đủ để xây thêm và nâng dần, không đủ để đưa cả 7 công trình lên bậc cao cùng lúc trước wave 30; Hero tự tay kết liễu thì nâng được nhanh hơn rõ rệt so với để trụ giết.

| **ID** | **Luật** |
| --- | --- |
| GLD-01 | Gold là số nguyên không âm. Kiểm tra gold >= cost trước khi trừ, giao dịch nguyên tử |
| GLD-04 | Không lãi, không trần. Gold dư không mang sang run sau |
| GLD-05 | HUD: gold hiện có dạng icon kèm số trong hàng Gold · Mithril (mục 4.1.3) |
| GLD-06 | starting_gold: MVP cố định 0 (GameConfig). \[Should] lấy từ StartPack |
| GLD-11 \[MVP] | **Nguồn kết liễu (last-hit).** Nguồn của đòn làm HP quân về 0 quyết định phần gold. Tính là Hero: đòn kiếm, skill chủ động, hiệu ứng vũ khí (Burn, Chain Lightning, Frost, Rampage, Swift) và mọi sát thương theo thời gian do Hero gây (tick vùng cháy, tick Burn), kể cả khi tick rơi vào lúc Hero đã đi xa. Tính là trụ: Tháp cung, Tháp pháo, Barricade và mọi nguồn khác không phải Hero. Quân chết không có nguồn kết liễu (Suicide Squad tự nổ EN-22, quân tới cổng, rơi khỏi map, bị cull NAV-09, NAV-13, dọn cuối run) không rơi gold. Nguồn kết liễu dùng chung cho độ bền vũ khí (mục 3.5.13) và thẻ nguyền rủa Bền bỉ (mục 3.7) |
| GLD-12 \[MVP] | **Cộng ngay khi chết.** Mỗi quân chết cộng gold_credit một lần theo cờ is_dead (không cộng hai lần khi nhiều nguồn trúng cùng frame; nguồn kết liễu là nguồn được xử lý trước). Ví thật tăng ngay qua gold_carry, phát gold_changed (EVB-06). Số nổi hiện kill_gold làm tròn gần nhất (trước gold_pct_total). Hero kết liễu thì số nổi gold và XP dùng kiểu riêng (màu, cỡ, icon) để người chơi nhận ra; trụ kết liễu dùng kiểu thường |
| GLD-13 \[MVP] | **Gold boss.** Boss ngoài map chết: boss_gold(w) luôn đủ 100% dù ai kết liễu (không nhân last_hit_mult), nhân enrage_reward_mult (0.5) nếu chết sau Cuồng nộ, rồi nhân (1 + gold_pct_total), cộng ngay như GLD-12. Thưởng của hộ tống tính như quân thường. Boss chết cùng frame Fortress sập: thua đè thắng, không cộng (WAVE-02) |
| GLD-14 \[MVP] | **Gold Hazard Trial.** Trong phòng chỉ Hero gây sát thương nên quân bị diệt luôn có last_hit_mult = 1.0. Mỗi quân chết cộng ngay kill_gold × hazard_mult × (1 + gold_pct_total) qua gold_carry; boss trong phòng ở wave boss cộng boss_gold(w) × hazard_mult × (1 + gold_pct_total) (không Cuồng nộ). hazard_mult là hệ số thưởng của wave (HZT-20). w là wave_index đang chạy khi vào phòng. Quân tự nổ cho 0. Rời phòng không mất gold đã nhận (HZT-27) |
| GLD-15 \[MVP] | **Thua giữa chừng.** Gold đã cộng vẫn nằm trong ví tới RunEnd nhưng không quy đổi sang danh vọng. Run kết thúc thì gold mất |

### 3.9.2 Uy tín và Danh vọng

| **Nguồn uy tín** | **Giá trị** | **Cộng vào prestige\_pending** |
| --- | --- | --- |
| Diệt quân | prestige_reward cố định theo loại, không phụ thuộc nguồn kết liễu | Ngay khi quân chết (PRS-07) |
| Diệt boss | 15, nhân enrage_reward_mult nếu chết sau Cuồng nộ (BRW-02) | Ngay khi boss chết |
| Hoàn thành wave | 2 + floor(w/5), w là wave cao nhất vừa clear | Một lần khi PREP bắt đầu (PRS-09). Wave clear mà không có PREP thì không có khoản này |

Quy đổi theo công thức ở mục 3.2.4. conversion_rate 30%.

| **ID** | **Luật** |
| --- | --- |
| PRS-01 | Danh vọng là số nguyên không âm, không trần ở MVP |
| PRS-02 | Không có uy tín từ bán tower, Thu hồi, sửa thành, sửa vũ khí, tua tốc độ hay quân trong Hazard Trial (HZT-24). Thắng ở victory_wave không thưởng thêm uy tín hay danh vọng |
| PRS-03 | ABANDONED quy đổi như hai loại kia (không lợi thế hơn chơi tiếp) |
| PRS-06 | RunEnd hiển thị đủ chi tiết quy đổi |
| PRS-07 \[MVP] | **Uy tín từ quân và boss cộng ngay** vào prestige_pending khi quân chết (theo cờ is_dead, một lần). Quân bị cull, tự nổ hay tới cổng vẫn không cho uy tín như quy tắc thưởng chung (RWD-03). Không còn buffer uy tín của wave dở (bỏ wave_prestige_buffer) |
| PRS-08 \[MVP] | **Crash (FLOW-08):** dùng prestige_pending trong run_flag ghi gần nhất (khi một wave bắt đầu spawn hoặc khi boss chết, SAV-20). Uy tín cộng sau lần ghi đó mất |
| PRS-09 \[MVP] | **Uy tín hoàn thành wave theo PREP.** Khi PREP bắt đầu (map sạch và wave sau chưa spawn, mục 3.3), cộng 2 + floor(w/5) với w là wave cao nhất đã clear tính tới lúc đó, nhận đúng một lần cho mỗi PREP. Một PREP chỉ cho khoản của một wave dù nhiều wave cùng clear một lúc. PREP mở đầu trước wave 1 không có khoản này. Thua cùng frame PREP bắt đầu: thua đè, không cộng |

Ước tính của v2.0 (waves_cleared 5 cho ~23 danh vọng, 10 cho ~65, 20 cho ~217) chỉ còn là mốc tham khảo: uy tín hoàn thành wave giờ phụ thuộc việc người chơi có dọn sạch map trước wave sau hay không. Mục tiêu nhịp giữ nguyên: món đầu tiên (40) sau 1-2 run, khoảng 30% cửa hàng sau ~10 run; chỉnh khi chơi thử.

### 3.9.3 Mithril \[MVP]

Mithril là tài nguyên trong run, rơi khi diệt quân (boss trên map luôn rơi 5, quân thường theo tỉ lệ thấp). Người chơi tự chọn tiêu vào sửa thành hay sửa vũ khí. Theo bảng wave hiện tại (548 quân ở wave 1 tới 30), quân thường cho trung bình khoảng 8 Mithril mỗi run và 6 boss cho 30, chưa tính Hazard Trial.

| **Tham số** | **Giá trị khởi điểm** | **Ghi chú** |
| --- | --- | --- |
| boss_mithril_drop | 5 | Boss ngoài map; boss trong phòng Hazard không rơi (MTH-08) |
| mithril_drop_pct_basic | 0.01 | Tỉ lệ rơi 1 Mithril của Grunt và Archer, trong GameConfig. Hộ tống wave boss tính như quân thường |
| mithril_drop_pct_other | 0.02 | Tỉ lệ rơi 1 Mithril của các loại quân khác, trong GameConfig |
| repair_mithril_cost | 1 | Một lần sửa thành (mục 3.6.1) |
| weapon_repair_per_mithril | 10 | Độ bền hồi cho mỗi Mithril (mục 3.5.13) |

| **ID** | **Đặc tả** |
| --- | --- |
| MTH-01 | Mithril là số nguyên không âm trong RunState, khởi đầu 0 mỗi run (kể cả \[Should] start_wave > 1), mất khi hết run, không quy đổi danh vọng, không ghi save (RUN-01), không mua bằng gold hay danh vọng |
| MTH-07 | HUD hiện Mithril dạng icon kèm số cạnh gold trong hàng Gold · Mithril (mục 4.1.3); nhận Mithril thì số lóe sáng 0,3 s (HUD-29). Tỉ lệ rơi của quân thường nằm trong GameConfig (mithril_drop_pct_basic, mithril_drop_pct_other) |
| MTH-08 \[MVP] | **Mithril rơi.** Boss chết ngoài map (kể cả sau Cuồng nộ) cộng boss_mithril_drop (5). Quân thường chết thì rút một lần, bất kể ai kết liễu (Hero hay trụ đều được), với xác suất mithril_drop_pct_basic (Grunt, Archer) hoặc mithril_drop_pct_other (loại khác), trúng thì cộng 1. Quân tự nổ, tới cổng, bị cull hay bị dọn không rút. Trong Hazard Trial: xác suất của quân thường nhân hazard_mult (HZT-20), kẹp ở 1; boss trong phòng không rơi Mithril (HZT-23). RNG riêng seed = hash(run_seed, "mithril", wave_index) cho map chính và hash(run_seed, "hazard_mithril", wave_index) cho phòng, nên cùng run_seed và cùng chuỗi kết liễu cho cùng kết quả. Mithril cộng thẳng vào RunState (không cần nhặt), phát mithril_changed (EVB-39). Thua cùng frame: thua đè, không cộng |
| MTH-09 \[MVP] | **Sửa thành.** Mỗi lần sửa thành tốn repair_mithril_cost (1) Mithril cùng một lượt sửa, chỉ chạy khi đủ ba điều kiện còn lượt, có Mithril, Hero ở gần thành; luật đầy đủ ở mục 3.6.1. Không còn sửa thành miễn phí và không còn khóa theo PREP. Trạm hồi phục không sửa được bằng Mithril (HLT-21) |
| MTH-10 \[MVP] | **Sửa vũ khí.** Mỗi lần sửa tốn 1 Mithril và cộng weapon_repair_per_mithril (10) độ bền, kẹp ở max_durability; độ bền đầy thì từ chối không trừ; không sửa trong Hazard Trial; luật đầy đủ ở mục 3.5.13 |
| MTH-11 \[MVP] | **Giao dịch nguyên tử.** Mọi lần tiêu Mithril (sửa thành, sửa vũ khí) kiểm lại số Mithril và điều kiện lúc xác nhận, trừ Mithril và áp tác dụng trong cùng một lượt xử lý. Từ chối thì không trừ gì. Hai yêu cầu cùng frame xử lý tuần tự; yêu cầu sau thấy số Mithril đã trừ. Mithril không bao giờ âm. Đang Pause thì từ chối (TIME-13) |

## 3.10 Meta shop và Buff một wave

### 3.10.1 Cấu trúc

Một màn hình (từ v3.0 hiện trên tấm bảng sau quầy bar trong phòng menu, camera lướt tới và lướt về). Không hoàn tiền ở MVP. MVP có 6 mục (FORT_HP, GOLD_PCT, CMD_HP, EMG_REPAIR, CMD_LEVEL_CAP, SELL_REFUND). STARTER_KIT và UNLOCK_WAND đã bỏ ở v2.0 (Phụ lục E).

| **ID mục** | **Tên** | **Tác dụng mỗi cấp** | **Số cấp** | **Chi phí (danh vọng)** | **Phạm vi** |
| --- | --- | --- | --- | --- | --- |
| FORT_HP | Thành kiên cố | +5% fortress_max_hp | 5 | 40 / 70 / 110 / 160 / 230 | MVP |
| GOLD_PCT | Tay buôn giỏi | +4% gold từ quân và boss | 4 | 60 / 100 / 160 / 240 | MVP |
| CMD_HP | Thể chất chỉ huy | +10 commander_max_hp | 3 | 40 / 80 / 140 | MVP |
| EMG_REPAIR | Sửa chữa hiệu quả | +3 điểm % lượng hồi mỗi lần sửa thành (20% lên 23 / 26 / 29%) | 3 | 50 / 90 / 150 | MVP |
| CMD_LEVEL_CAP | Trần cấp chỉ huy | +1 cấp trần cho mọi wave của run mới | Mua lặp | Giá lượt đầu 80, thêm 40 mỗi lượt sau | MVP |
| SELL_REFUND | Hoàn vốn | +1% tỉ lệ hoàn khi Bán tower (90% lên 91 / 92 / 93 / 94 / 95%) | 5 | 30 / 50 / 70 / 100 / 140 | MVP |
| BUFF_CHARGE | Bùa một wave | Mua lượt buff | Kho tối đa 5 mỗi loại | 20 mỗi lượt | Should |
| UNLOCK_TRAP | Mở khóa Bẫy | Thêm Bẫy vào menu xây | 1 | 100 | Should |
| SLOT_ACTIVE | Ô kỹ năng chủ động | Mở ô chủ động thứ 4, 5 (SKL-24) | 2 | 80 / 180 | Should |
| SLOT_PASSIVE | Ô kỹ năng bị động | Mở ô bị động thứ 4, 5 (SKL-24) | 2 | 80 / 180 | Should |
| REROLL_PLUS | Thêm lượt đổi thẻ | +1 Reroll mỗi run (SKL-08) | 2 | 50 / 100 | Should |
| SKILL_UNLOCK_* | Mở skill mới vào pool | Thêm Sword Throw, War Horn, Arrow Rain... (SKL-24) | 1 mỗi mục | 60 đến 120 mỗi mục | Should |

Tổng chi phí bốn mục hữu hạn có giá (FORT_HP, GOLD_PCT, CMD_HP, EMG_REPAIR) = 610 + 560 + 260 + 290 = 1 720 danh vọng. Cộng lại chỉ đưa lên khoảng +25% HP thành, +16% gold, +30 HP chỉ huy ("chi phí cao, buff thấp"). SELL_REFUND cộng tối đa 5% khi bán, giá 5 cấp 30 / 50 / 70 / 100 / 140 (tổng 390), giá trị khởi điểm.

Cấu hình mục CMD_LEVEL_CAP nằm trong ShopItem. Mua bằng Danh vọng khi đủ số dư. `meta.levels.CMD_LEVEL_CAP` lưu số lượt mua, save cũ thiếu khóa dùng 0. Trần được chốt lúc nạp run, chỉ huy vẫn bắt đầu cấp 0. Shop hiện trần hiện tại, trần kế và giá lượt mua kế tiếp. `meta.levels.SELL_REFUND` lưu cấp Hoàn vốn, save cũ thiếu khóa dùng 0 (SAV-10).

### 3.10.2 Buff một wave \[Should]

Toàn bộ mục 3.10.2 là \[Should] từ v1.4, gồm cả mục shop BUFF_CHARGE và màn StartSelect dùng để nạp buff. Khi chưa làm, MVP không có kho buff, không có panel PNL-06 và gold_pct_buff = 0. v3.0 không sửa mục này: các luật BUF còn nói theo PREP và COMBAT của v2.0, phải viết lại thời điểm kích hoạt và thời hạn hiệu lực theo luồng trận liền mạch (mục 3.3) trước khi làm (Phụ lục C).

| **Buff** | **Tác dụng trong đúng một wave** |
| --- | --- |
| BUFF_FURY (Nổi giận) | +25% sát thương mọi tower (lúc trúng đích) |
| BUFF_WARD (Hộ thành) | Fortress nhận -25% sát thương (ward_mult 0.75, nhân sau armor, mục 3.6.1). **Không** áp lên TRUE (ở v1.8 chỉ còn cú rơi khỏi map, không đánh Fortress) |
| BUFF_FORTUNE (Tài lộc) | +25% vào gold_pct_buff của wave đó |

| **ID** | **Luật** |
| --- | --- |
| BUF-01 | Mua ở shop cộng vào buff_stock\[loại], tối đa 5 mỗi loại |
| BUF-02 | Ở StartSelect, **nạp** tối đa 2 lượt vào run (chưa trừ kho) |
| BUF-03 | Kích hoạt ở PREP của bất kỳ wave nào, tối đa **1 buff hoạt động mỗi wave** |
| BUF-04 | Kích hoạt trừ ngay 1 lượt khỏi kho và **ghi save**. Hiệu lực từ đầu COMBAT đến hết SUMMARY |
| BUF-05 | Không kích hoạt trong COMBAT hoặc BOSS_INTRO. Được ở PREP wave boss |
| BUF-06 | Hết run: lượt nạp chưa kích hoạt tự về kho (chưa từng bị trừ) |
| BUF-07 | Wave boss có Cuồng nộ vẫn tính buff đã dùng |
| BUF-08 | HUD hiển thị buff đang hoạt động và số lượt còn nạp |

### 3.10.3 Luật chung của shop

| **ID** | **Luật** |
| --- | --- |
| SHP-05 | Mua là giao dịch nguyên tử: kiểm tra số dư, trừ, tăng cấp, ghi save. Ghi save lỗi thì hoàn tác và báo lỗi |
| SHP-06 | Không đủ danh vọng: nút Mua vẫn bấm được; bấm thì hộp xác nhận ghi giá, bấm Mua thì báo "Mua thất bại" kèm số danh vọng còn thiếu, không trừ danh vọng. Tối đa cấp: "MAX" |
| SHP-07 | Khóa nút khi đang xử lý, chỉ nhận một lần bấm |
| SHP-08 | Mua tuần tự, không nhảy cấp |
| SHP-09 | Hiển thị tác dụng hiện tại, cấp kế và chi phí; số dư hiện tại nằm trên biển treo của quầy. Danh sách cuộn để truy cập mọi mục khi chiều cao thiếu. |
| SHP-10 | Không hoàn tiền hay reset ở MVP (reset hoàn 80% là \[Could]) |
| SHP-11 | Mục \[Should] chưa làm thì **ẩn** khỏi shop (MVP chỉ hiện 6 mục) |
| SHP-12 | Dùng được từ MainMenu và RunEnd. Số dư cập nhật sau khi RunEnd áp prestige_gain |
| SHP-13 | EMG_REPAIR chỉ tăng **lượng hồi** của mỗi lần sửa thành. Không mục shop nào đổi được số lượt tối đa (3), số lượt khởi đầu (3), cooldown (60 s) hay giá Mithril (1) của sửa thành. Mô tả mục trong shop nêu rõ giới hạn 3 lượt mỗi run |
| SHP-14 \[MVP] | **Hoàn vốn (SELL_REFUND).** Tỉ lệ hoàn khi Bán trong run mới = min(sell_refund_pct + 0.01 × cấp SELL_REFUND, sell_refund_cap) = 0.90 đến 0.95, chốt lúc nạp run (APL-02). Trần 95% nên bán luôn mất ít nhất 5%. Không ảnh hưởng Thu hồi (luôn 100%, mục 3.6.4) và không ảnh hưởng dọn đổ nát (miễn phí) |

## 3.11 Chọn wave khởi đầu và áp dụng meta

### 3.11.1 StartSelect, mốc và StartPack \[Should]

Từ v1.4, màn StartSelect (gồm chọn mốc và nạp buff) là \[Should]. MVP vào thẳng RunLoading với start_wave = 1 (FLOW-06). Các luật STR bên dưới chỉ có hiệu lực khi làm mục này.

Mốc M mở khi max_wave_cleared >= M. Mỗi mốc có StartPack cố định trong Resource.

| **Mốc** | **start\_mult** | **Gold khởi điểm** | **Công trình đặt sẵn (miễn phí)** |
| --- | --- | --- | --- |
| 1 | 1.0 | 0 | Hai trụ có sẵn (mục 3.2.1) |
| 5 | 0.8 | Soạn lại khi làm | Soạn lại khi làm |
| 10 | 0.6 | Soạn lại khi làm | Soạn lại khi làm |
| 15 | 0.5 | Soạn lại khi làm | Soạn lại khi làm |
| 20 | 0.4 | Soạn lại khi làm | Soạn lại khi làm |

Gold và công trình của StartPack ở mốc 5 trở lên phải soạn lại trong Resource StartPack khi làm mục này, theo bố cục arena: chỉ dùng W1-W4 và tối đa 3 ô grid (trỏ bằng cell_id), cấp theo thang 1-36. Mục tiêu: giá trị tương đương mỗi mốc khoảng 80% gold tích lũy tự nhiên đến mốc đó. Ví dụ phạt: xuất phát wave 10 và thua ở wave 21 cho ≈ 97 danh vọng so với ≈ 217 nếu chơi từ wave 1 (số v2.0, chỉnh lại khi làm).

**StartSelect** gồm: thẻ mốc (mốc khóa hiện mờ kèm điều kiện), thông tin mỗi mốc (gold, công trình, start_mult, best_by_start), nạp buff (tối đa 2), nút Bắt đầu và Quay lại.

| **ID** | **Đặc tả** |
| --- | --- |
| STR-01 | Mốc mở theo max_wave_cleared tuyệt đối. Chơi từ mốc cao vẫn mở tiếp mốc cao hơn |
| STR-02 | best_by_start\[M] lưu riêng theo mốc, không so trực tiếp |
| STR-03 | Mặc định chọn sẵn mốc **cao nhất đã mở**, hệ số phạt hiển thị rõ cạnh thẻ |
| STR-04 | Xuất phát mốc M: wave_index = M, waves_cleared = M-1. Boss theo n = M/5 |
| STR-05 | Công trình đặt sẵn hoạt động ngay trong đếm ngược trước wave đầu, HP đầy, priority mặc định |
| STR-06 | Tutorial chỉ chạy khi start_wave = 1 và profile.flags.tutorial_done = false (mục 4.7). Mốc muộn không chạy tutorial và không đặt trụ có sẵn (dùng StartPack) |
| STR-07 | Quay lại sau khi nạp buff: hủy lựa chọn nạp, không mất gì |
| STR-08 | Fortress và chỉ huy đầy HP, cooldown các kỹ năng khởi đầu bằng 0. Sửa thành luôn khởi đầu ở **3/3 lượt** với emg_repair_cd = 0, ở mọi mốc xuất phát. Các wave boss bị bỏ qua khi xuất phát ở mốc muộn không được tính bù thêm lượt (BRW-08), Mithril hay vũ khí (WPN-14). Mithril khởi đầu 0, vũ khí chỉ có kiếm thường |

### 3.11.2 Áp dụng meta \[MVP]

| **ID** | **Đặc tả** |
| --- | --- |
| APL-01 | Mọi modifier meta lưu trong RunConfig **bất biến** suốt run. RunConfig giữ giá trị gốc; giá trị hiệu dụng nằm ở RunState. HP chỉ huy tăng theo cấp trong run và theo thẻ Thể lực (SKL-15) |
| APL-02 | Cộng vào tham số gốc **một lần** khi RunLoading (gồm cả tỉ lệ hoàn khi Bán của SELL_REFUND, SHP-14) |
| APL-03 | Trần: armor_pct chỉ huy 75%, fortress_armor_pct 60%. Trần chỉ áp lên giá trị armor; BUFF_WARD không phải armor mà là hệ số riêng ward_mult (mục 3.6.1). Ở MVP nguồn duy nhất cộng armor chỉ huy là bị động Armored (tối đa 22%, SKL-14) nên trần 75% chỉ để dự phòng, không dùng để cân bằng |
| APL-04 | emergency_repair_cooldown (60 s), emg_repair_charges_max (3) và repair_mithril_cost (1) là hằng số của GameConfig, không bị meta, buff, relic hay skill thay đổi (SKL-09). Lượng hồi tối đa sau meta là 29% |

## 3.12 Save/Load

### 3.12.1 Tệp và cấu trúc

Tên tệp giữ tiền tố endlesswar (thư mục user:// giữ tên EndlessWar) để save của bản trước đổi tên game vẫn đọc được.

| **Tệp** | **Nội dung** |
| --- | --- |
| user://endlesswar_save.json | Tiến trình chính |
| user://endlesswar_save.bak | Bản chính trước lần ghi gần nhất |
| user://endlesswar_save.tmp | Bản đang ghi dở |
| user://save.premigrate.bak | \[Should] Bản trước migration (giữ một bản) |
| user://settings.cfg | Cài đặt, **tách riêng** khỏi save |

{\
"save_version": 1,\
"revision": 0,\
"updated_at": "<ISO 8601 UTC>",\
"device_id": "<uuid>",\
"checksum": "sha256:\<hash của chuỗi data đã chuẩn hóa>",\
"data": {\
"profile": {\
"prestige_balance": 120,\
"max_wave_cleared": 11,\
"best_by_start": { "1": 11 },\
"stats": { "total_runs": 9, "total_kills": 1450, "bosses_defeated": 3 }\
},\
"meta": {\
"levels": { "FORT_HP": 2, "GOLD_PCT": 1, "CMD_HP": 0, "EMG_REPAIR": 0, "CMD_LEVEL_CAP": 0, "SELL_REFUND": 0 },\
"unlocks": { "TRAP": false, "WAND": false },\
"buff_stock": { "FURY": 1, "WARD": 0, "FORTUNE": 2 }\
},\
"run_flag": {\
"run_in_progress": false,\
"start_wave": 1,\
"start_mult": 1.0,\
"waves_cleared": 0,\
"prestige_pending": 0\
},\
"flags": { "tutorial_done": true }\
}\
}

unlocked_starts **không lưu**, luôn tính lại từ max_wave_cleared. Ba trường ngoài `data` là revision (số nguyên, tăng 1 mỗi lần ghi save thành công), updated_at và device_id (uuid sinh một lần ở máy, lưu cùng save). Chúng chỉ phục vụ đồng bộ tài khoản \[Should] (ACCT-04, ACCT-06); thiếu thì dùng revision 0 và sinh device_id mới, không ảnh hưởng chơi offline và không đổi save_version. Checksum chỉ để phát hiện hỏng tệp, không chống gian lận. Các trường unlocks và buff_stock phục vụ mục \[Should]; ở MVP có thể bỏ trống hoặc không ghi, thiếu thì dùng giá trị mặc định (SAV-10). Các cấp \[Should] của meta.levels (SLOT_ACTIVE, SLOT_PASSIVE, REROLL_PLUS, SKILL_UNLOCK_*) và cấp SELL_REFUND của v3.0 thiếu thì mặc định 0. Dữ liệu skill, XP, Mithril, vũ khí và độ bền vũ khí của run không ghi xuống đĩa (RUN-01). **flags.tutorial_done (v2.0):** false ở save mới; bật true một lần khi tutorial xây xong hai trụ hoặc khi bấm Bỏ qua (TUT-08, TUT-18), ghi save ngay. Từ đó mọi run có trụ có sẵn (mục 3.2.1). Thiếu trường thì coi là false (SAV-10). Cấu trúc save chỉ thêm khóa có mặc định nên save_version vẫn là 1.

### 3.12.2 Quy trình ghi

1. Serialize data, tính checksum, ghi ra endlesswar_save.tmp.
2. Đọc lại endlesswar_save.tmp, kiểm tra parse và checksum. Sai thì hủy, giữ bản cũ.
3. Nếu endlesswar_save.json tồn tại: sao chép thành endlesswar_save.bak.
4. Thay endlesswar_save.json bằng endlesswar_save.tmp (xóa bản cũ trước rồi đổi tên nếu nền tảng không cho ghi đè).

| **ID** | **Đặc tả** |
| --- | --- |
| SAV-01 | **Thứ tự tải:** endlesswar_save.json, endlesswar_save.tmp (nếu hợp lệ), endlesswar_save.bak. Bản đầu tiên qua checksum và version được dùng |
| SAV-02 | Tất cả hỏng: thông báo, "Tạo save mới", giữ tệp hỏng đổi tên .corrupt |
| SAV-03 | Ghi một luồng có hàng đợi. Nhiều yêu cầu gần nhau gộp thành một lần ghi mới nhất |
| SAV-06 | Dọn endlesswar_save.tmp mồ côi khi khởi động (sau khi xét SAV-01) |
| SAV-20 \[MVP] | **Thời điểm ghi:** bắt đầu Run, mỗi lần một wave bắt đầu spawn (kể cả khi gọi sớm), khi boss ngoài map chết, RunEnd, mua ở shop, hoàn tất tutorial, xác nhận StartSelect \[Should], kích hoạt buff \[Should]. Hai lần ghi trong run chỉ cập nhật run_flag (waves_cleared, prestige_pending tại thời điểm đó) và đi qua hàng đợi SAV-03 trên luồng ghi, không dừng trận, không chặn input và không làm khung hình vượt ACP-06. Ghi ở RunEnd hoàn tất trước khi chuyển màn (END-05). Không ghi theo từng quân chết |

### 3.12.3 Migration

MVP chỉ có save_version = 1 nên chưa cần migration. Khi phát hành bản có save_version = 2 trở lên thì phải làm SAV-07 và SAV-08 trước. SAV-09 đến SAV-11 vẫn là MVP vì rẻ và bảo vệ dữ liệu.

| **ID** | **Đặc tả** |
| --- | --- |
| SAV-07 | **\[Should]** save_version là số nguyên tăng dần. Mỗi lần đổi cấu trúc thêm migrate_vN_to_vN+1, chạy nối tiếp |
| SAV-08 | **\[Should]** Trước migrate, sao chép thành save.premigrate.bak. Migrate lỗi thì dùng bản này |
| SAV-09 | save_version lớn hơn version hỗ trợ: từ chối nạp, **không ghi đè**, báo cập nhật game |
| SAV-10 | Trường thiếu: dùng mặc định, không coi là hỏng |
| SAV-11 | Trường thừa: giữ nguyên khi ghi lại |

### 3.12.4 Khôi phục run bị gián đoạn

Khi khởi động, **trước** MainMenu, nếu run_in_progress = true:

1. Chốt run như ABANDONED với prestige_gain = floor(prestige_pending × conversion_rate × start_mult), dùng prestige_pending của lần ghi run_flag gần nhất (PRS-08).
2. Cập nhật max_wave_cleared, best_by_start, prestige_balance.
3. Đặt run_in_progress = false, ghi save.
4. Hiện một lần thông báo “Lượt chơi bị gián đoạn”, với biểu tượng thông tin, dòng “Danh vọng nhận được” kèm số thực tế và nút “Đã hiểu”.

\[Should] Buff đã kích hoạt trước sự cố đã bị trừ. Buff chỉ nạp chưa kích hoạt không mất.

### 3.12.5 Edge case save

| **ID** | **Tình huống** | **Xử lý** |
| --- | --- | --- |
| SAV-12 | Ổ đĩa đầy, không quyền ghi | Giữ trong bộ nhớ, thông báo lỗi kèm "Thử lại". RunEnd có "Tiếp tục không lưu" kèm cảnh báo. Mua shop bị hoàn tác |
| SAV-13 | Tắt game giữa lúc ghi | Quy trình 4 bước và SAV-01 đảm bảo không có trạng thái nửa vời |
| SAV-14 | Sửa tay endlesswar_save.json | Checksum sai, chuyển sang .bak |
| SAV-15 | Chạy hai phiên bản cùng lúc | "Bản sau thắng", không khóa tệp ở MVP |
| SAV-16 | Xóa tiến trình | Xác nhận hai bước, đổi tên save.deleted, không xóa settings.cfg |
| SAV-17 | Chuyển máy | Copy thư mục user:// là đủ, **trừ auth.cfg** (phiên đăng nhập không dùng được ở máy khác, phải đăng nhập lại; ACCT-03). Có tài khoản thì chuyển máy bằng đăng nhập và đồng bộ (ACCT-05) |
| SAV-18 | Đồng hồ hệ thống đổi | Không ảnh hưởng |
| SAV-19 | Giá trị vô lý (số âm, cấp vượt max) | Kẹp về khoảng hợp lệ, ghi log |

## 3.13 Tài khoản và đồng bộ profile \[MVP rút gọn]

Mục đích: thêm yếu tố online cho game. Tài khoản chỉ là lớp bổ sung trên nền save cục bộ. Game luôn chơi được đầy đủ khi không có tài khoản hoặc không có mạng. Dữ liệu đồng bộ nhỏ: profile, meta, flags. Trạng thái run không đồng bộ (RUN-01). **Phạm vi MVP:** đăng nhập, đồng bộ profile (lấy bản có revision cao hơn) và bảng xếp hạng top 50. Phần mở rộng đánh dấu \[Should].

| **ID** | **Đặc tả** | **Tag** |
| --- | --- | --- |
| ACCT-01 | **SaveRepository.** Mọi thao tác đọc ghi tiến trình đi qua một giao diện SaveRepository với hai bản cài đặt: LocalSaveRepository (mục 3.12, bắt buộc) và CloudSaveRepository. Tách giao diện này là việc kiến trúc rẻ, làm từ Tuần 6 để không phải sửa lại save/load khi thêm tài khoản | MVP (kiến trúc) |
| ACCT-02 | **Chơi khách.** Trạng thái mặc định là GUEST. Mọi chức năng chơi được như cũ, không có hạng trên bảng xếp hạng. Đăng nhập là tùy chọn, từ MainMenu hoặc Settings | MVP |
| ACCT-03 | **Đăng ký, đăng nhập, đăng xuất** bằng email và mật khẩu qua dịch vụ xác thực có sẵn của nhà cung cấp backend. Client không tự lưu mật khẩu, không chứa khóa quản trị, chỉ dùng khóa công khai. Phiên đăng nhập (token, có hạn dùng và được làm mới) lưu ở tệp riêng user://auth.cfg, **không nằm trong endlesswar_save.json** và không nằm trong quy trình chuyển máy (SAV-17). Đăng xuất xóa auth.cfg và về GUEST. Khởi động thử khôi phục phiên, không được thì về GUEST và báo nhẹ | MVP |
| ACCT-04 | **Dữ liệu đồng bộ:** profile, meta (levels gồm SELL_REFUND, unlocks, buff_stock), flags (gồm tutorial_done, nên tutorial chỉ chạy một lần theo tài khoản dù đổi máy). **Không đồng bộ:** run_flag, settings.cfg, mọi trạng thái trong run, auth.cfg. endlesswar_save.json thêm ba trường ngoài `data` (mục 3.12.1): revision, updated_at, device_id | MVP |
| ACCT-05 | **Thời điểm đồng bộ:** khi đăng nhập (kéo và so sánh), ở RunEnd, sau mỗi lần mua ở shop. Không đồng bộ trong suốt run, để run đang chơi giữ nguyên profile và meta lúc bắt đầu (TUT-17); yêu cầu đồng bộ trong run được gửi khi run kết thúc (SAV-20). Các lần ghi run_flag trong run (khi wave bắt đầu spawn, khi boss chết) chỉ ghi cục bộ. Ghi cloud chạy bất đồng bộ, luôn ghi cục bộ trước, không chặn UI và không làm ghi save vượt ACP-06 | MVP |
| ACCT-06 | **Xung đột (MVP rút gọn).** Cùng device_id thì bản có revision cao hơn thắng. Khác device_id và revision lệch nhau: lấy bản có revision cao hơn, hiện thông báo "Đã dùng dữ liệu từ máy khác" và giữ bản kia ở save.conflict.bak. \[Should] Hộp thoại cho người chơi chọn bản giữ lại, hiển thị prestige_balance, max_wave_cleared, total_runs của mỗi bên. **Không tự gộp** danh vọng | MVP / SHOULD |
| ACCT-07 | **Mất mạng (MVP rút gọn).** Chơi tiếp bình thường. Yêu cầu gửi lỗi thì thử lại ở lần RunEnd hoặc mua shop kế tiếp (gửi bản mới nhất). Timeout sync_timeout 10 s. Tab Tài khoản của Settings hiện biểu tượng kèm chữ trạng thái: GUEST, SYNCED, SYNCING, OFFLINE, ERROR. Lỗi mạng không bao giờ chặn RunEnd hay mua shop. \[Should] Hàng đợi nền gộp bản mới nhất (như SAV-03) và trạng thái CONFLICT | MVP / SHOULD |
| ACCT-08 | **Đăng nhập lần đầu.** Máy đã có profile cục bộ và tài khoản chưa có dữ liệu: hỏi "Tải profile cục bộ lên tài khoản". Cả hai bên đều có dữ liệu: theo ACCT-06 | MVP |
| ACCT-09 | **Bảo mật.** Chỉ dùng HTTPS, kiểm tra phản hồi, không ghi token vào log (NAV-14, xuất log lỗi). Phân quyền theo hàng ở phía máy chủ: mỗi tài khoản chỉ đọc và ghi dữ liệu của mình. Máy chủ từ chối giá trị vô lý như SAV-19. Chống gian lận chỉ ở mức LBD-06 | MVP |
| ACCT-10 | **Phân công.** Phía máy chủ (bảng dữ liệu, xác thực, phân quyền, API) do vai Player & Combat đảm nhiệm: xác thực và bảng dữ liệu ở Tuần 6, API đồng bộ và bảng xếp hạng ở Tuần 10, ổn định và tài liệu API ở Tuần 11. Phía client (SaveRepository, màn Login, SyncService, màn Leaderboard) do vai UI/UX & Meta | MVP |
| ACCT-11 | **Cắt giảm.** Online không còn là hạng mục cắt đầu tiên. Trễ Mốc B1 thì cắt theo Phụ lục C mục 17 trước. Chỉ cắt online khi vẫn trễ sau Mốc B2, theo thứ tự: bảng xếp hạng (mục 3.14), rồi đồng bộ (ACCT-04 đến ACCT-08). Giữ ACCT-01, ACCT-02, ACCT-12 | MVP |
| ACCT-12 | **Cờ bật tắt.** GameConfig có online_enabled và backend_url (không hard-code trong mã). online_enabled = false hoặc máy chủ không khả dụng thì ẩn nút Đăng nhập và Bảng xếp hạng hoặc báo "Không kết nối được", game chạy bình thường (demo và chấm điểm không phụ thuộc mạng) | MVP |

## 3.14 Bảng xếp hạng \[MVP rút gọn]

Làm sau ACCT-03 đến ACCT-05 (cần đăng nhập và đồng bộ chạy). Một bảng dữ liệu, một màn hình (SCR-19).

| **ID** | **Đặc tả** | **Tag** |
| --- | --- | --- |
| LBD-01 | Mỗi tài khoản có đúng một dòng: **lượt chơi tốt nhất**, không cộng dồn qua các lượt | MVP |
| LBD-02 | **Lượt hợp lệ để gửi điểm:** đã đăng nhập; start_wave = 1 (mốc xuất phát cao có start_mult khác nên không so được); kết thúc bình thường ở RunEnd, tính cả ba loại kết thúc (bỏ cuộc ở wave N cũng chỉ được waves_cleared theo clear tuần tự như thua nên không có lợi thế); **không phải lượt bị gián đoạn rồi khôi phục (FLOW-08)** vì thiếu run_elapsed đầy đủ. Tài khoản khách không có hạng | MVP |
| LBD-03 | Gửi điểm ở RunEnd, sau khi save cục bộ hoàn tất (END-05). Thất bại thì thử lại ở RunEnd kế tiếp (ACCT-07) | MVP |
| LBD-04 | **Thứ tự xếp:** (1) waves_cleared giảm dần (wave cao nhất đã clear theo clear tuần tự, mục 3.3); (2) hòa thì run_elapsed nhỏ hơn xếp trên; run_elapsed là game time của cả run (đã nhân time_scale nên tua nhanh), trừ mọi lúc Pause kể cả lúc intro boss dừng trận (mục 3.2.2), nên thời gian ở PREP và trong Hazard Trial có tính; (3) vẫn hòa thì ai gửi trước (timestamp của máy chủ, không dùng giờ máy) xếp trên. Nhờ vậy mọi hạng đều duy nhất | MVP |
| LBD-05 | **Dữ liệu gửi:** waves_cleared, run_elapsed, run_seed, game_version, tên hiển thị. Điểm lấy từ RunState của lượt vừa chơi, **không lấy từ max_wave_cleared trong save** (save chỉ có checksum chống hỏng tệp, sửa tay được) | MVP |
| LBD-06 | **Kiểm tra ở máy chủ (mức rẻ):** run_elapsed + lbd_elapsed_tolerance (1 s) ≥ lbd_min_seconds_per_wave (15 s) × waves_cleared, và waves_cleared không vượt trần hợp lý do máy chủ cấu hình. Không mô phỏng lại game. Sàn này không bao giờ từ chối một lượt chơi thật: hai lần bắt đầu wave liên tiếp cách nhau ít nhất next_wave_min_age (30 s) game time (nút wave kế tiếp chỉ hiện sau 30 s, đồng hồ wave không ngắn hơn 45 s, wave boss chờ boss chết), wave cuối được clear cần ít nhất spawn_duration của nó để spawn hết (SPN-15), và spawn_duration của mọi wave không nhỏ hơn lbd_min_seconds_per_wave (BAL-05 kiểm wave 1-30; công thức từ wave 31 luôn ≥ 15 s). Đếm ngược trước wave 1 có thể bỏ qua nên không tính vào sàn. Đổi lbd_min_seconds_per_wave thì phải giữ nó ≤ spawn_duration nhỏ nhất và ≤ next_wave_min_age. Gian lận tinh vi hơn được chấp nhận ở phạm vi đồ án (Phụ lục C) | MVP |
| LBD-07 | **Phiên bản.** Mỗi dòng ghi game_version. Bảng chỉ hiển thị bản đang chạy, và phát hành bản đổi cân bằng thì bảng mới bắt đầu lại, để điểm không so sánh sai giữa hai bản cân bằng | MVP |
| LBD-08 | **Hiển thị.** Top lbd_top_n (50) và hạng của chính người chơi (hiện thêm một dòng riêng nếu ngoài top 50): hạng, tên hiển thị, waves_cleared, run_elapsed dạng mm:ss. Làm mới khi mở màn. Lỗi mạng: "Không tải được bảng xếp hạng" kèm nút Thử lại. Khách: nút "Đăng nhập để có hạng". Client lấy dữ liệu qua fetch_leaderboard(top_n), trả về {ok, rows, own}: rows là các dòng top theo thứ tự hạng của game_version đang chạy, own là dòng của người chơi đã đăng nhập hoặc rỗng; mỗi dòng có rank, display_name, waves_cleared, run_elapsed | MVP |
| LBD-09 | **Tên hiển thị** dài từ display_name_min_len (3) đến display_name_max_len (16) ký tự, đặt khi đăng ký. Bộ lọc tên phản cảm và chức năng báo cáo là \[Should] (Phụ lục C mục 34) | MVP |
| LBD-10 | Bảng xếp hạng phản ánh cả tiến triển meta (FORT_HP, CMD_HP, SELL_REFUND...), không chỉ kỹ năng. Chấp nhận ở phạm vi này, không làm bảng riêng không tính meta | MVP |

Thứ tự xếp giữ nguyên theo waves_cleared: run đã thắng và sống lâu trong endless tự xếp trên run thua trước wave 30. Không có cột riêng cho số lần thắng. Đổi luồng trận ở v3.0 làm run_elapsed đổi nghĩa, nên bản phát hành v3.0 là một game_version mới và bảng bắt đầu lại (LBD-07).

## 3.15 Hazard Trial \[MVP]

Hazard Trial là phòng thử thách tùy chọn. Cổng Hazard Trial luôn có trên arena (hazard_portal, đặt gần Fortress, ở arena tại (-13.5, 0, 16)); Hero tới gần cổng và bấm E để vào. Mỗi wave vào được một lần, lúc nào trong wave cũng được. Trong phòng Hero đánh một nhóm 5 đến 10 quân của wave đang chạy, độ khó và phần thưởng theo hệ số thưởng x2 đến x5 rút ngẫu nhiên mỗi wave; gold, XP và Mithril nhận ngay khi diệt từng quân. Trận chính trên arena vẫn chạy trong lúc Hero ở phòng: đồng hồ wave, quân, trụ không dừng, trụ tự giữ thành. Phòng không còn kết quả thắng hay thua; chết trong phòng không thua run mà bị phạt máu bên ngoài. Phòng là một khu vực riêng do Level đặt (hazard_room, ở arena tại (0, 0, 100)), quân của wave thật không vào được; arena được ẩn khi Hero ở phòng.

| **Tham số** | **Giá trị khởi điểm** | **Ghi chú** |
| --- | --- | --- |
| hazard_mult_min, hazard_mult_max | 2, 5 | Hệ số thưởng nguyên rút mỗi wave (HZT-20) |
| hazard_group_min, hazard_group_max | 5, 10 | Số quân trong nhóm ở x2 và x5, tăng đều ở giữa (HZT-21) |
| hazard_hp_mult_step | 0.5 | Máu quân nhân 1 + hazard_hp_mult_step × (x − 1): x2 là 1.5 lần, x5 là 3 lần (HZT-22) |
| hazard_damage_mult_step | 0.15 (giá trị khởi điểm, chỉnh khi chơi thử) | Sát thương quân nhân 1 + hazard_damage_mult_step × (x − 1) (HZT-22) |
| hazard_hp_penalty_pct | 0.30 | Tỉ lệ của tổng sát thương bản sao đã nhận trong lượt, làm tròn xuống, bị trừ vào máu bên ngoài khi ra (HZT-29) |
| hazard_fortress_alert_cooldown | 10 s | Khoảng tối thiểu giữa hai toast "Thành đang bị tấn công" (HZT-30) |

Bỏ ở v3.0: hazard_enemy_count, hazard_boss_escorts, hazard_damage_cap_pct, mithril_reward(w) (Phụ lục E).

| **ID** | **Đặc tả** | **Tag** |
| --- | --- | --- |
| HZT-10 | **Hành động trong phòng.** Di chuyển, đánh, Dodge, Battle Cry, skill chủ động, đổi vũ khí (WPN-13), chọn thẻ thưởng (giữ Alt để hiện con trỏ, mục 3.3.6). Không xây, nâng, bán, Thu hồi, sửa thành (Hero không ở gần thành), sửa vũ khí, đổi priority; Tab bị khóa (mục 3.5.5); không có Trạm hồi phục (HLT-13). Tua x1/x2/x3 dùng như trên arena và áp chung cho cả trận chính lẫn phòng; vào và ra phòng không đổi mức tua | MVP |
| HZT-11 | **Camera.** Trong phòng dùng góc nhìn thứ ba bám vai chỉ huy: chuột xoay, cuộn chuột zoom vào, giữ Alt để hiện con trỏ bấm nút rời Hazard. WASD di chuyển theo trục camera; C không có tác dụng (CAM-16 đến CAM-18) | MVP |
| HZT-12 | **Pause, thoát.** Pause được (TIME-02) và dừng cả phòng lẫn trận chính; ở Pause mọi panel chỉ đọc (TIME-13). Abandon hay Quit trong phòng chốt run như thường (FLOW-04); phần thưởng đã nhận trong phòng nằm sẵn trong RunState. Crash trong phòng xử lý theo FLOW-08 | MVP |
| HZT-14 | **AI trong phòng.** Mục tiêu duy nhất của quái là chỉ huy (không có tower, Barricade, Fortress trong phòng). Sniper, Archer bắn chỉ huy; Sniper không gây chậm bắn vì không có tower (mục 3.5.7); Suicide Squad lao vào chỉ huy rồi nổ; Brute ủi về phía chỉ huy (EN-25); Assassin hiện mờ như ngoài (EN-20). Battle Cry vẫn taunt quân thường. Boss dùng bảng mục tiêu riêng với PLAYER là lựa chọn duy nhất, chọn đòn theo BOSS-46 với bộ đòn lùi một lần xuất hiện (BOSS-48), không có hành động Tiến lên, quay nhanh hơn theo hazard_turn_rate_mult (BOSS-47) | MVP |
| HZT-15 | **Giao dịch đang dở.** Vào phòng đúng frame đang xác nhận giao dịch (xây, bán, Thu hồi, sửa) thì giao dịch hoàn tất trước hoặc bị từ chối (BLD-12, MTH-11) | MVP |
| HZT-16 | **Khi nào một con tính là xử lý xong** (cho việc phòng tự kết thúc ở HZT-28). (a) **Bị diệt hẳn:** HP về 0 và không còn lần hồi sinh; Undead đang nằm chờ hồi sinh (EN-26) chưa xong. (b) **Tự nổ:** Suicide Squad đã nổ (EN-22) thì biến mất và tính là xong, nhưng không cho gold, XP, Mithril và không tính vào số con đã giết. (c) **Captain chờ nổ:** Suicide Squad Captain có HP về 0 thì gold, XP và lượt rút Mithril tính ngay lúc đó như ngoài (EN-23), nhưng chỉ tính là xong khi vụ nổ sau explode_windup đã gây sát thương; nếu vụ nổ làm HP bản sao về 0 thì lý do kết thúc là DIED. Số con đã giết (kills ở EVB-55) chỉ đếm (a) và (c). Nhóm toàn quân tự nổ hết mà chỉ huy còn sống vẫn kết thúc phòng với lý do CLEARED | MVP |
| HZT-17 \[MVP] | **Cổng.** Cổng Hazard Trial luôn có trên arena, không gắn với PREP hay lời mời. Khi chỉ huy ở trong tầm tương tác của cổng, billboard nổi trên cổng hiện ô phím E (mờ nếu chưa đủ điều kiện vào, HZT-18), tên "Hazard Trial", dòng "Vào phòng thử thách" và dòng hệ số thưởng của wave ("Thưởng x3"); đã dùng trong wave thì dòng hệ số đổi thành "Đã dùng ở wave này" và ô phím E mờ (mục 4.1). Không còn khung gợi ý cổng trên HUD và không còn toast "bấm E để vào" | MVP |
| HZT-18 \[MVP] | **Vào phòng.** Bấm E (action hazard_enter) khi billboard hiện. Điều kiện: Hero ở Frontline, đứng trong tầm cổng, còn sống, không Pause (kể cả lý do pause của intro boss), không có hộp thoại hay vòng chọn đang mở, chưa dùng phòng trong wave này (HZT-19), đã có ít nhất một wave bắt đầu spawn (không vào trong đếm ngược trước wave 1). Vào được ở mọi lúc khác trong wave, kể cả wave boss và lúc PREP. Vào phòng thì đóng panel, hộp thoại và vòng chọn đang mở, giữ lượt chọn thẻ đang chờ, phát hazard_trial_entered (EVB-40). Thiếu điều kiện thì ô phím E mờ và bấm E không có tác dụng | MVP |
| HZT-19 \[MVP] | **Mỗi wave một lần.** hazard_used = true khi phòng kết thúc với bất kỳ lý do nào; đặt lại false khi một wave mới bắt đầu spawn, kể cả wave được gọi sớm bằng nút wave kế tiếp (gọi sớm không có thưởng nên không lợi dụng được). Khóa tính theo wave đang chạy, không theo PREP | MVP |
| HZT-20 \[MVP] | **Hệ số thưởng.** Khi một wave bắt đầu spawn, rút hazard_mult nguyên đều trong [hazard_mult_min, hazard_mult_max] (2 đến 5) bằng RNG riêng seed = hash(run_seed, "hazard", wave_index), phát hazard_trial_offered (mục 6.9). Hệ số hiện trên billboard trước khi vào nên người chơi chọn vào hay không khi đã biết độ khó. Hệ số nhân gold và XP của quân trong phòng và nhân xác suất rơi Mithril của quân thường (MTH-08) | MVP |
| HZT-21 \[MVP] | **Nhóm quân.** Số quân N = round(hazard_group_min + (hazard_mult − hazard_mult_min) × (hazard_group_max − hazard_group_min) / (hazard_mult_max − hazard_mult_min)), tức x2 = 5, x3 = 7, x4 = 8, x5 = 10. Loại quân lấy từ các loại của wave đang chạy (kịch bản SPN-13 hoặc danh sách đã sinh từ wave 31), loại nào cũng có ít nhất 1 con; các con còn lại rút theo tỷ lệ số lượng từng loại trong wave bằng RNG của HZT-20. Wave chỉ có ít loại hơn số chỗ thì lặp lại các loại đã có. Nhóm sinh một lần lúc vào, không spawn thêm | MVP |
| HZT-22 \[MVP] | **Chỉ số quân.** Cùng EnemyData, cùng hệ số hp_mult, dmg_mult, speed_mult của wave (mục 3.7.6), cùng trait (mục 3.7.8), rồi nhân thêm: máu × (1 + hazard_hp_mult_step × (hazard_mult − 1)), sát thương × (1 + hazard_damage_mult_step × (hazard_mult − 1)). Máu tăng chậm hơn thưởng nên hệ số cao lời hơn; độ nguy hiểm của hệ số cao đến từ sát thương và số quân. Quân trong phòng không mang nhãn wave, không mang thẻ nguyền rủa, không chịu thời tiết (HZT-31) | MVP |
| HZT-23 \[MVP] | **Wave boss.** Ở wave boss, nhóm gồm boss của wave và (N − 1) quân thường của wave đó, mỗi loại hộ tống ít nhất 1 con khi đủ chỗ. Boss trong phòng nhân máu và sát thương như HZT-22, có pha giáp như thường (mục 3.8.4) nhưng không có dải tên boss, không có boss_timer và không Cuồng nộ. Boss trong phòng cho gold boss nhân hệ số (GLD-14), XP boss nhân hệ số, không rơi Mithril, không rơi vũ khí (WPN-14), không cộng lượt sửa thành, không cho uy tín | MVP |
| HZT-24 \[MVP] | **Không đụng wave thật.** Quân trong phòng không thuộc wave nào: giết chúng không làm wave thật ít quân đi, không ảnh hưởng clear tuần tự hay PREP, không tính vào run_kills, run_bosses_defeated hay profile.stats, không cho uy tín, không trừ độ bền vũ khí (mục 3.5.13). Boss trong phòng không tính là boss đã hạ | MVP |
| HZT-25 \[MVP] | **Sát thương Hero không giới hạn.** Mọi nguồn sát thương của Hero trong phòng tính như ngoài (DMG-06, DMG-01), không kẹp. Bù lại quân trong phòng nhiều máu hơn quân ngoài arena (HZT-22) | MVP |
| HZT-26 \[MVP] | **Bản sao chỉ số.** Lúc vào, phòng chép chỉ số hiện tại của chỉ huy: commander_hp, commander_max_hp, commander_level, ô skill và level, StatBlock, vũ khí đang trang bị và độ bền, cooldown hiện tại, hiệu ứng trạng thái đang có (mục 3.5.7). Trong phòng chỉ bản sao thay đổi (máu mất, cooldown, hiệu ứng, Lifesteal). Riêng vũ khí: đổi vũ khí trong phòng (WPN-13) đổi luôn vũ khí bên ngoài, ra phòng vẫn cầm cây đã đổi và hồi chiêu đổi vũ khí chạy tiếp. Trạng thái chỉ huy bên ngoài giữ nguyên trong lúc Hero ở phòng (Hero không có mặt trên arena nên không bị đánh và không bị nhắm). Khi ra, bỏ bản sao, khôi phục trạng thái bên ngoài rồi áp phạt máu (HZT-29). Phần thưởng đã cộng thẳng vào RunState trong lúc ở phòng (HZT-27). Lên cấp từ XP trong phòng sinh lượt chọn như thường; lượt chọn và chỉ số tăng do lên cấp áp lên trạng thái bên ngoài, không đổi bản sao đang dùng trong phòng | MVP |
| HZT-27 \[MVP] | **Thưởng theo từng quân.** Mỗi quân trong phòng bị diệt cộng ngay vào RunState: gold theo GLD-14, XP = xp_value của loại đó theo luật XP của Hero kết liễu (mục 3.5.11) × hazard_mult, và một lượt rút Mithril theo MTH-08. Có số nổi gold và XP như ngoài. Rời phòng với bất kỳ lý do nào không mất phần thưởng đã nhận | MVP |
| HZT-28 \[MVP] | **Kết thúc phòng.** Ba lý do: CLEARED khi mọi con trong nhóm đã xử lý xong (HZT-16) và HP bản sao còn trên 0; LEFT khi bấm nút rời Hazard (mục 4.1.3) bất kỳ lúc nào; DIED khi HP bản sao về 0 (DEAD-13). Lý do chốt **một lần ở cuối frame** (như END-01): nhiều điều kiện cùng frame thì ưu tiên DIED, rồi CLEARED, rồi LEFT. Với mọi lý do: quân còn lại trong phòng bị dọn ngay (không thưởng), Hero về đúng vị trí đã vào trên arena, hazard_used = true, áp phạt máu (HZT-29), phát hazard_trial_exited (EVB-55). Toast vàng khi ra: dòng chính "Đã rời tháp", dòng phụ "+<m> Mithril · +<g> vàng · +<x> XP" tổng phần thưởng của lượt vào (ALR, mục 4.3). Esc trong phòng mở Pause, không rời phòng (INP-03) | MVP |
| HZT-29 \[MVP] | **Phạt máu khi ra.** Khi ra với bất kỳ lý do nào, máu chỉ huy bên ngoài = max(1, máu chỉ huy bên ngoài lúc ra − floor(hazard_hp_penalty_pct × tổng sát thương bản sao đã nhận trong lượt)). Tính trên máu hiện tại bên ngoài nên máu hồi từ PREP và máu thêm do lên cấp hay chọn thẻ trong lúc ở phòng được giữ; máu của bản sao không mang ra. Phạt không phải sát thương: không qua armor, không làm chỉ huy chết, không phát commander_died, không ngắt kênh. Chết trong phòng không thua run | MVP |
| HZT-30 \[MVP] | **Trận chính chạy tiếp.** Trong lúc Hero ở phòng: đồng hồ wave, spawn, quân, trụ, boss_timer và thời tiết trên arena chạy như thường; wave sau vẫn spawn khi hết giờ; Fortress vỡ thì thua run như bình thường (END). HUD giữ thanh HP Thành và số wave. Fortress mất máu trong lúc Hero ở phòng thì phát toast cam "Thành đang bị tấn công", tối đa một lần mỗi hazard_fortress_alert_cooldown (10 s) game time. Intro boss xảy ra lúc Hero ở phòng thì phòng cũng đứng theo (mục 3.8) | MVP |
| HZT-31 \[MVP] | **Thời tiết và hiệu ứng.** Phòng không có thời tiết và không có chỉ số thời tiết (mục 3.16). Hiệu ứng trạng thái do quân trong phòng gây (Stun, Slow) có tác dụng và nằm trên bản sao; mọi timer hiệu ứng nằm trong danh sách trường chép của bản sao nên không rò ra ngoài khi rời phòng và hiệu ứng bên ngoài không mất | MVP |

## 3.16 Thời tiết \[MVP]

Thời tiết đổi không khí của arena theo cụm wave và mang một chỉ số gameplay nhẹ. Mỗi kiểu nhìn và nghe khác hẳn nhau để người chơi nhận ra ngay mà không cần đọc HUD. Cách làm hình (texture phủ trước camera, hạt, sương) do người làm chọn; yêu cầu là kết quả nhìn thấy và hiệu năng. Sương mù chuyển từ modifier wave cũ sang thời tiết.

| **Kiểu** | **id** | **Cảm giác cần có** | **Âm** |
| --- | --- | --- | --- |
| Mưa | rain | Mưa rơi xiên, cảnh tối và ướt, ánh sáng xanh xám | Mưa lặp, sấm xa ngẫu nhiên |
| Sương mù | fog | Vật ở xa mờ dần, sương trôi sát đất, ánh sáng trắng sữa; có vòng nhìn rõ quanh chỉ huy | Gió nhẹ, im ắng |
| Bão cát | sandstorm | Bụi bay ngang, cảnh vàng nâu, mặt trời mờ | Gió rít mạnh |
| Trăng máu | blood_moon | Trời tối, đèn đỏ, trăng to trên panorama | Chuông ngân chậm |

| **Kiểu** | **Chỉ số gameplay** |
| --- | --- |
| Mưa | Thời lượng Burn của Xích Tiêu Kiếm giảm 50% (5 s còn 2.5 s); sát thương mỗi tick giữ nguyên nên tổng sát thương Burn giảm một nửa |
| Sương mù | Tầm bắn của mọi trụ giảm 15% |
| Bão cát | Tầm bắn của Tháp cung giảm 10%; tốc độ di chuyển của quân địch giảm 10% |
| Trăng máu | Sát thương và tốc độ di chuyển của quân địch tăng 10% mỗi thứ; không giảm gì của người chơi |

| **ID** | **Đặc tả** |
| --- | --- |
| WTH-01 | **Lịch.** Wave 1 đến weather_start_wave − 1 (1-5) không có thời tiết. Thời tiết đổi khi wave thường ngay sau wave boss bắt đầu spawn: wave weather_start_wave (6), rồi mỗi weather_interval (5) wave (11, 16, 21, 26...). Kiểu mới chọn ngẫu nhiên trong bốn kiểu (Mưa, Sương mù, Bão cát, Trăng máu), không trùng kiểu vừa có (lần đầu ở wave 6 chọn tự do), bằng RNG seed = hash(run_seed, "weather", wave_index): cùng run_seed cho cùng chuỗi kiểu. Áp tiếp ở endless sau wave 30 theo cùng lịch. Gọi wave sớm cũng đổi thời tiết khi wave đó bắt đầu |
| WTH-02 | **Chuyển dần.** Đổi kiểu thì hình, ánh sáng và âm chuyển dần, không giật cảnh (thời lượng chuyển trong dữ liệu thời tiết). Chỉ số gameplay của kiểu mới áp từ lúc bắt đầu chuyển, chỉ số kiểu cũ bỏ cùng lúc, phát weather_changed (mục 6.9) |
| WTH-03 | **Phạm vi.** Chỉ số chỉ áp trên arena, cho mọi quân địch trên map kể cả boss và hộ tống, cho mọi trụ đang đứng và trụ xây mới. Phòng Hazard Trial không có thời tiết và không có chỉ số thời tiết (HZT-31); arena vẫn giữ thời tiết khi Hero ở phòng vì trận chính vẫn chạy |
| WTH-04 | **Nhân với hệ số khác.** Hệ số thời tiết nhân với các hệ số khác (Frost, thẻ nguyền rủa Linh hoạt, hệ số wave, cấp trụ, chậm bắn do Sniper), không thay thế chúng. Tầm trụ bị thời tiết giảm và tốc bắn bị Sniper giảm là hai hệ số riêng, cùng áp được. Hết kiểu thì mọi chỉ số trả về đúng như trước |
| WTH-05 | **Dữ liệu.** Mỗi kiểu là một Resource WeatherData `.tres` trong `data/` (id, tên qua tr(), các hệ số chỉ số, thời lượng chuyển, tham chiếu hình và âm). Thứ tự kiểu, weather_start_wave và weather_interval nằm trong GameConfig. Màu nền của từng kiểu ghi trong `art/palette.md`, không ghi trong script |
| WTH-06 | **Nhìn rõ.** Quân, trụ, telegraph và thanh máu vẫn nhìn rõ ở mọi kiểu. Đỏ của Trăng máu là màu nền; telegraph và đỏ cảnh báo phải nổi hơn nền (palette: đỏ cảnh báo chỉ dùng cho nguy hiểm). Sương mù có vòng nhìn rõ quanh chỉ huy |
| WTH-07 | **Hiệu năng.** Bật thời tiết vẫn giữ từ 50 fps trở lên trên máy nhóm, cả bản PC lẫn bản web. Số hạt và số lớp sương theo giới hạn hạt trong tab Đồ họa của Settings |
| WTH-08 | **Âm thanh.** Mỗi kiểu có âm nền riêng theo bảng trên, theo kênh âm của Settings. Âm lấy từ nguồn CC BY thì ghi vào `audio/CREDITS.md` và màn Credits |
| WTH-09 | **Cho người chơi biết.** Người chơi phải thấy kiểu thời tiết đang có và chỉ số của nó trên HUD (icon kèm tooltip chỉ số). Vị trí icon trên bố cục HUD mới còn mở (Phụ lục C). Không dùng toast khi đổi thời tiết |
# 4. YÊU CẦU GIAO DIỆN NGOÀI

## 4.1 Giao diện người dùng

### 4.1.1 Nguyên tắc

| **ID** | **Đặc tả** |
| --- | --- |
| UI-01 | Độ phân giải thiết kế 1920x1080, stretch mode = canvas_items, aspect = expand. Hỗ trợ 1280x720 đến 3840x2160. HUD neo vào góc hoặc cạnh |
| UI-02 | Animation UI chạy theo **thời gian thực**. Số liệu gameplay hiển thị lấy từ game time |
| UI-03 | Mọi chuỗi chữ qua tr(), không viết cứng (LOC-01). Chữ hiển thị dùng "Wave", không dùng "Đợt" |
| UI-04 | UI đăng ký tín hiệu qua EventBus (fortress_hp_changed, gold_changed, wave_started, boss_timer_changed...; danh mục chuẩn ở mục 6.9) và chỉ vẽ, không đọc trực tiếp node gameplay |
| UI-05 | Thông tin thiết yếu không dựa vào màu đơn thuần: luôn kèm biểu tượng, hình dạng hoặc chữ |
| UI-06 | UI không quá 10% thời gian frame. Thẻ bài (thẻ thưởng, bộ bài wave), dấu hiệu trên quân và hiệu ứng HUD phải giữ được từ 50 fps trở lên khi có 70 quân trên map, cả bản PC lẫn bản web; shader UI không dùng `instance uniform` (bản web đọc ra 0) |
| UI-07 | Lề an toàn 3% mỗi cạnh. Không đặt thông tin quan trọng ở giữa màn hình trừ phần tạm thời: banner, dải giới thiệu boss (SCR-22), hàng thẻ khi rút bộ bài wave (HUD-31), vòng chọn (PNL-23, PNL-24) và thẻ vũ khí rơi từ boss (HUD-28) |
| UI-08 | **Không dừng trận vì giao diện.** Ngoài menu Pause, chỉ có hai thứ dừng game: dải giới thiệu boss (2 s, mục 3.8) và panel vũ khí khi người chơi tự mở (PNL-21). Thẻ thưởng, bộ bài wave, vòng chọn, dock panel, hộp xác nhận Bán và Thu hồi, màn thắng đều không dừng game |
| UI-09 | **Bố cục HUD.** Vị trí và kích thước trong bảng ở mục 4.1.3 là số đo từ wireframe trên màn 1920x1080, chỉ để tham khảo. Khi dựng mà thấy khối đè nhau hay sai vị trí tương đối thì chỉnh theo bố cục của wireframe; mọi chỗ chỉnh phải có người chạy game xem tận mắt và duyệt. Màu, icon, ảnh trong wireframe là hình tạm |

### 4.1.2 Danh sách màn hình

| **ID** | **Màn hình** | **Nội dung** | **Đi tới** |
| --- | --- | --- | --- |
| SCR-01 | Boot / Splash | Logo Tàn Dương Bất Diệt (Unyielding Twilight), thanh tải, kiểm tra save | MainMenu |
| SCR-02 | MainMenu | Play, Meta Shop, Settings, Quit. Số dư danh vọng và kỷ lục. Nút Đăng nhập hoặc tên tài khoản, nút Bảng xếp hạng. Trạng thái đồng bộ nằm ở tab Tài khoản (ACCT-07) | Run (nạp nền, xem mục 3.2), RunLoading, StartSelect \[Should], MetaShop, Settings, Login (SCR-18), Leaderboard (SCR-19) |
| SCR-03 | StartSelect \[Should] | Thẻ mốc, nạp buff | RunLoading, Back |
| SCR-04 | MetaShop | Các mục MVP của mục 3.10 (kể cả Hoàn vốn), số dư, chi tiết. Hiện trên tấm bảng sau quầy bar trong phòng menu: camera lướt tới bảng, nút Quay lại cùng chỗ với màn Cài đặt, bấm thì camera lướt về chỗ cũ | Back |
| SCR-05 | Settings | 5 tab MVP (Âm thanh, Đồ họa, Điều khiển chỉ đọc, Tiếp cận, Tài khoản), thêm tab Dữ liệu và Gameplay \[Should] (mục 4.6) | Back |
| SCR-06 | RunLoading | Thanh tải, mẹo chơi | Run |
| SCR-07 | HUD trong Run | Mục 4.1.3 | Pause, RunEnd |
| SCR-08 | PauseMenu | Resume, Settings, Abandon, Quit | Run, Settings, RunEnd |
| SCR-11 | RunEnd (thua) | Mục 3.2.4, run_result = DEFEAT. Panel chung với SCR-21 (bo góc lớn, ô số liệu bo góc, icon trong vòng tròn), tông đỏ. Tiêu đề "Thất bại ở wave N". Dòng lý do ghi thẳng, không tiền tố: "Thành trì đã thất thủ" hoặc "Chỉ huy tử trận". Năm ô số liệu: Số wave sống sót, Thời gian, Hạ gục, Cấp độ, Danh vọng nhận được. Dưới ô danh vọng là ô **Mẹo chiến thuật**: một mẹo chọn ngẫu nhiên từ bộ khóa soạn sẵn bằng RNG của giao diện (không dùng RNG gameplay). Ba nút bo tròn "Chơi lại", "Cửa hàng", "Menu chính" ở đáy panel với lề dưới cố định | RunLoading, MetaShop, MainMenu |
| SCR-12 | Hộp thoại hệ thống | Xác nhận, lỗi save, khôi phục run, cảnh báo hiệu năng | Đóng |
| SCR-18 | Login | Đăng nhập, đăng ký, tiếp tục chơi khách (ACCT-02, ACCT-03). Thông báo lỗi nêu rõ nguyên nhân (sai mật khẩu, mất mạng, email đã dùng) | MainMenu |
| SCR-21 \[MVP] | RunEnd (hết ở endless) | Mục 3.2.4, run_result = SURVIVED (run đã thắng victory_wave rồi mới kết thúc), không tính là thua. Cùng panel với SCR-11, tông xanh lá. Tiêu đề "Bạn đã sống sót tới wave N". Không có dòng lý do và ô mẹo. Hàng đầu: **hạng xếp loại** A+, S, S+, SS hoặc SSS trong vòng tròn vết mực đỏ, tính theo số wave sống sót (A+ từ wave 30, S từ 35, S+ từ 40, SS từ 50, SSS từ 60; mốc trong endless_rank_waves), nhãn "Xếp hạng theo số wave sống sót"; bên phải là ô **kỷ lục**: lập kỷ lục mới thì viền vàng, "Kỷ lục mới!" kèm "Wave N (kỷ lục cũ: wave M)", không thì "Kỷ lục hiện tại" kèm "Wave X" (cờ new_record trong tóm tắt run). Cùng năm ô số liệu và ba nút như SCR-11 | RunLoading, MetaShop, MainMenu |
| SCR-19 | Leaderboard | Top 50 và hạng của chính người chơi (LBD-08). Nút Làm mới, Thử lại khi lỗi | MainMenu |
| SCR-22 \[MVP] | Dải giới thiệu boss | Dải chéo kiểu truyện tranh ngang giữa màn hình, chạy khi boss xuất hiện giữa wave boss (mục 3.8). Rộng khoảng 110% màn hình (tràn hai mép), cao 380 px ở 1920x1080, đầu trên ở y = 330, nghiêng −5°; viền đen gập khúc như tia sét, panel trắng bên trong, tia gai đen làm mờ nhẹ dồn về phía boss, phủ lớp vàng hổ phách đậm dần sang phải. **Tên boss** rất lớn bên trái (font riêng, nếu không có thì font có sẵn của game; chữ đỏ viền đen, giãn chữ rộng; tên một từ một dòng, tên hai từ hai dòng, cỡ tự thu cho vừa), **ảnh boss** bên phải rộng 30% dải. Không có chữ "BOSS", "WARNING", icon cảnh báo hay dòng miễn nhiễm (miễn nhiễm ở HUD-36). Vào và ra gọn trong đúng 2 s (boss_intro_duration), không bỏ qua được: 0–0,3 s vệt chém mở dải từ phải sang trái kèm quầng viền màn hình; từ 0,5 s ảnh boss lóe trắng rồi hiện màu; 0,4–1,2 s tên hiện từng chữ (mỗi chữ mờ dần hiện 0,2 s, tổng luôn 0,8 s); 1,7–2 s ảnh và dải thu lại. Trận đóng băng suốt 2 s đó (mục 3.8); dải chạy ở chế độ process vẫn chạy khi cây đang pause. Ảnh và tên lấy từ BossData | Trận tiếp tục |
| SCR-23 \[MVP] | Màn thắng (giữa run) | Hiện một lần khi thắng ở victory_wave (END-11), sau khi mọi quân trên map đã chết theo boss; chừa chỗ cho một đoạn kết (outro) chạy trước, bản đầu để trống. Panel 720×740 ở (614, 170), chữ nhật bo góc lớn, nền xanh lá tối, ô số liệu bo góc, icon trong vòng tròn. Tiêu đề "Chiến thắng!", phụ đề chúc mừng không có số wave. Bốn ô 2×2: Thời gian (mm:ss, run_elapsed), Danh vọng (uy tín đang tích, chưa quy đổi), Hạ gục, Cấp chỉ huy. Ở giữa phía dưới là **hạng** C, B hoặc A trong vòng tròn vết mực đỏ, nhãn "Xếp hạng theo thời gian hoàn thành" (A khi run_elapsed không quá victory_rank_a_time là 22 phút, B khi không quá victory_rank_b_time là 28 phút, còn lại C). Nút tròn 84 px icon \|>> ở góc phải dưới, vòng đếm 5 s chạy quanh nút. **Không dừng game, không có nút Chơi tiếp**: panel tự đóng sau victory_panel_time (5 s) hoặc khi bấm \|>>, mờ dần rồi biến mất và phát victory_continue_requested (EVB-46) để trận sang endless | Run (endless) |

| **ID** | **Luật điều hướng** |
| --- | --- |
| SCR-13 | Back và Esc cùng tác dụng ở mọi màn ngoài Run. Esc trong Run theo INP-03 |
| SCR-15 | Chuyển màn fade 0.25 s (thời gian thực), khóa input trong lúc fade |
| SCR-16 | Menu điều hướng bằng chuột, mũi tên và Enter. Focus luôn rõ. ui_focus_next (Tab) **vô hiệu trong Run** |
| SCR-24 | **Hộp xác nhận.** Hộp thoại hệ thống (SET-01, Abandon, thoát) dùng mẫu chung: biểu tượng, tiêu đề, hậu quả cụ thể, nút hủy (mặc định focus), nút xác nhận; khi bỏ cuộc hoặc thoát giữa lượt, hộp hiển thị wave, kết quả và một hàng riêng cho danh vọng sẽ nhận. **Hộp xác nhận Bán và Thu hồi** (từ panel Tháp hay từ vòng chọn ở Frontline) nằm trong dock bên phải, không làm mờ hậu cảnh và **không dừng game**: dòng "Bán \| Thu hồi <tên> <bậc>? Nhận +N", dòng "Game vẫn chạy trong lúc hộp này mở.", nút xác nhận và nút "Hủy". Bấm xác nhận thì kiểm lại toàn bộ điều kiện ngay lúc đó (trụ còn, slot chưa đổi, cửa sổ Thu hồi chưa hết và trụ chưa được dùng, không pause, Hero không ở Hazard; mục 3.6.4), giao dịch nguyên tử: hoàn tất hoặc bị từ chối, không có trạng thái giữa. Hộp tự đóng như Hủy khi trụ bị phá, khi Hero vào Hazard Trial hoặc khi panel đóng. Không có hoàn tác sau khi bán |

### 4.1.3 HUD trong run

HUD trong run dựng lại theo bản wireframe Update 1. Không có minimap, không có đồng hồ đếm ngược tới wave kế.

| **Vùng** | **Thành phần** |
| --- | --- |
| Trên trái | Avatar chỉ huy trong vòng tròn, vòng XP bao ngoài, ô level hình thoi ở vị trí 6 giờ (HUD-26); thanh HP chỉ huy (đỏ) và HP Thành (xanh lá) gắn ngang bên phải vòng (HUD-27); chỉ báo chế độ (HUD-34) và biểu tượng Aura (HUD-17) phía trên thanh; hàng Gold · Mithril và nút tròn sửa thành (HUD-29) phía dưới |
| Trên giữa | Xấp bài wave (HUD-31), khối số wave kèm icon đầu lâu (HUD-30), nút wave kế tiếp (HUD-32) |
| Trên phải | Nút rời Hazard (chỉ trong Hazard Trial, HUD-33) và nút tua tốc độ (HUD-14) |
| Giữa cạnh phải | Dock panel: mỗi lúc một panel Fortress, Xây, Tháp hoặc Nhân vật (mục 4.1.4) |
| Dưới trái | Ba ô skill hình thoi và ô đổi vũ khí phím F khép kín hình thoi (HUD-16, HUD-28). Gợi ý tutorial ở giữa cạnh trái (TUT-20) |
| Dưới giữa | Thẻ thưởng (HUD-35) và thanh máu boss ngay trên thẻ (HUD-36) |
| Dưới phải | Cột toast gộp, tối đa 3 (mục 4.3) |
| Giữa (tạm thời) | Banner Boss cuồng nộ, dải giới thiệu boss (SCR-22), hàng thẻ khi rút bộ bài wave, vòng chọn, thẻ vũ khí rơi từ boss |
| Trên bản đồ | Billboard tương tác tại trạm hồi phục và cổng Hazard Trial (HUD-37), thanh máu quân (HUD-09), chỉ báo ngoài màn hình (HUD-10) |

**Vị trí tham khảo trên màn 1920x1080** (x, y là góc trên trái; theo UI-09):

| **Khối** | **x, y** | **Cỡ** |
| --- | --- | --- |
| Avatar và vòng XP | 4, 4 | 206×206 (avatar 186 ở 14, 14) |
| Ô level (thoi) | 84, 187 | 46×46 |
| HP chỉ huy | 192, 84 | 420×47 |
| HP Thành | 192, 131 | 308×31 |
| Chỉ báo chế độ (icon + tên) | 215, 24 | 230×49 |
| Gold · Mithril (icon + số, hàng ngang) | 214, 174 | 249×50 |
| Nút tròn sửa thành | 478, 162 | 80×80 |
| Xấp bài wave | 652, 86 | 110×114 |
| Số wave (kèm icon đầu lâu) | 776, 80 | 388×114 |
| Nút wave kế tiếp | 1190, 92 | 84×84 |
| Nút rời Hazard (chỉ trong Hazard) | 1701, 27 | 84×84 |
| Nút tua | 1799, 27 | 84×84 |
| Dock panel | 1541, 224 | 379×553 |
| Banner Boss cuồng nộ | 742, 266 | 611×87 |
| Gợi ý tutorial | 3, 336 | 553×300 |
| Ô skill và ô F | 34, 717 | rộng 342; mỗi ô 171: ô 1 ở 34, 802; ô 2 ở 120, 717; ô 3 ở 205, 802; ô F ở 120, 887 |
| Cột toast | 1545, 793 | 375×257 |
| Thanh máu boss | 397, 800 | 1127×53; hàng icon miễn nhiễm ở 397, 858 |
| Thẻ thưởng | thẻ i (0 đến 2) ở x = 560 + 260·i, y = 870 | 300×420, nhô khoảng nửa thẻ, nghiêng −3°, 0°, +3° |
| Vòng chọn (slot và vũ khí) | tâm 960, 520 | đường kính 640 |
| Màn thắng | 614, 170 | 720×740 |
| RunEnd (thua, hết endless) | 480, 70 | 960×940 |
| Panel vũ khí | 564, 261 | 816×486 |

SafeArea lề trái và phải 58, trên và dưới 32.

**Thanh kỹ năng:** Frontline gồm Đánh (chuột trái), Dodge (Space), Battle Cry (Q), **Skill 1-3**, Đổi chế độ (Tab), đổi vũ khí (F). Commander gồm đổi chế độ (Tab) và đổi vũ khí (F); **skill 1-3 hiển thị xám kèm biểu tượng khóa**. Sửa thành (R) là nút tròn dùng ở cả hai chế độ (HUD-29). Hồi chiêu có lớp tối hình quạt kèm **số giây**.

| **Thành phần** | **Đếm ngược trước wave 1** | **Wave đang chạy (kể cả PREP)** | **Wave boss, boss còn sống** | **Intro boss (trận dừng)** | **Trong Hazard Trial** |
| --- | --- | --- | --- | --- | --- |
| Avatar, HP chỉ huy, HP Thành | Có | Có | Có | Có | Có (HP chỉ huy là HP bản sao; HP Thành vẫn theo trận chính) |
| Số wave, icon đầu lâu, xấp bài | Có | Có | Có | Có | Có |
| Nút wave kế tiếp | Có | Wave thường: có sau next_wave_min_age (30 s) kể từ khi wave bắt đầu; khi PREP sau boss bắt đầu: có ngay (ẩn trong lúc chờ map sạch sau boss) | Ẩn | Ẩn | Theo cùng luật như ngoài phòng |
| Nút rời Hazard | Ẩn | Ẩn | Ẩn | Ẩn | Có |
| Gold, Mithril, nút sửa thành | Có | Có | Có | Có, không bấm được | Có (nút sửa mờ vì Hero không ở gần thành) |
| Ô skill, ô F | Có | Có | Có | Có, không dùng được | Có (skill của bản sao; đổi vũ khí được, không sửa vũ khí) |
| Tua tốc độ | Có | Có | Có | Khóa | Có |
| Dock panel, vòng chọn | Có | Có | Có | Không mở mới | Panel Nhân vật, panel vũ khí và vòng chọn vũ khí dùng được (HUD-24, WPN-13); panel Xây, Tháp và vòng chọn slot đóng khi vào phòng (BLD-14) |
| Thanh máu boss | Ẩn | Ẩn | Có | Có | Có nếu nhóm có boss |
| Thẻ thưởng | Khi có lượt chờ | Khi có lượt chờ | Khi có lượt chờ | Hiện, không chọn được | Khi có lượt chờ |

Ngoài menu Pause, game chỉ dừng trong intro boss và khi panel vũ khí mở (UI-08).

| **ID** | **Luật HUD** |
| --- | --- |
| HUD-04 | Cảnh báo Cuồng nộ qua toast ALR-03, banner ALR-04 và viền thanh máu boss (HUD-36) cùng hiệu ứng trên boss |
| HUD-05 | Nút bị khóa: xám kèm lý do khi rê chuột (tooltip). Không phát âm lỗi quá 1 lần mỗi 0.5 s |
| HUD-06 | Cooldown chuyển chế độ hiện trên chỉ báo chế độ (HUD-34). Bấm Tab trong cooldown chỉ nhấp nháy số giây |
| HUD-07 | \[Should] Buff đang hoạt động: biểu tượng và nhãn. Tooltip nêu chưa trừ lượt nếu chưa kích hoạt |
| HUD-08 | Commander mode: viền màn hình nhạt xanh và chỉ báo chế độ (HUD-34) |
| HUD-09 | **Thanh máu quân:** chỉ hiện khi bị thương hoặc rê chuột, ẩn sau 3 s. Tối đa **40** thanh cùng lúc, ưu tiên quân gần chỉ huy và bị nhắm. Boss dùng thanh HUD. Object pool |
| HUD-10 \[MVP rút gọn] | Chỉ báo ngoài màn hình ở mép khung: mũi tên boss chưa vào khung, mũi tên Fortress bị tấn công khi camera ở xa (Frontline bám nhân vật nên Fortress thường ngoài khung). Mũi tên có biểu tượng kèm màu (UI-05). \[Should] Bản đầy đủ: thêm quân lẻ sau 60 s |
| HUD-11 | \[ĐÃ XÓA v1.9] Biểu tượng regen Commander mode. Regen 2%/s bị bỏ, thay bằng Trạm hồi phục (3.6.6) |
| HUD-12 | F1 bật/tắt HUD (cho ảnh chụp), không ảnh hưởng gameplay |
| HUD-14 | **Nút tua** tròn 84×84 ở góc trên phải, chuyển vòng x1 → x2 → x3 → x1. Ký hiệu >, >>, >>> biểu thị tốc độ thực tế. Khóa khi Pause và trong intro boss; tooltip ghi lý do |
| HUD-16 \[MVP] | **Ô skill chủ động:** ba ô hình thoi xếp nửa trên hình thoi ở góc dưới trái (phím 1 bên trái, 2 ở đỉnh, 3 bên phải), hai ô cạnh nhau dùng chung một cạnh. Ảnh skill cắt theo hình thoi, viền vàng cho skill thường, viền đỏ cho skill hợp nhất (UI-05: kèm chữ ở tab Kỹ năng). Khi dùng: icon tối đi, lớp tối hình quạt từ đỉnh theo chiều kim đồng hồ rút dần, số giây ở giữa (số nguyên trên 3 s, một chữ số thập phân dưới 3 s); hồi xong viền lóe sáng. Nhãn phím là số nhỏ trong ô tròn gần mép dưới, luôn hiện. Ô trống viền nét đứt. Ở Commander mode ô chủ động xám kèm khóa. Ba ô bị động nằm trong panel Nhân vật (PNL-22) |
| HUD-17 \[MVP] | Biểu tượng Aura cạnh thanh HP chỉ huy khi Aura hoạt động, kèm tooltip "+20% sát thương tower trong 12 m" |
| HUD-24 | Khi HUD hiện và không có hộp thoại hay menu Pause, panel Nhân vật (PNL-22) mở bằng V (character_status) hoặc bấm avatar, ở mọi lúc trong run kể cả trong Hazard Trial. V, Esc hoặc ✕ đóng panel. Mở panel khi đang chiến đấu vẫn điều khiển được nhân vật. Bảng phím ở tab Điều khiển liệt kê V |
| HUD-26 \[MVP] | **Avatar và vòng XP.** Vòng tròn chứa avatar chỉ huy, viền vàng. Vòng XP bao ngoài, bắt đầu từ mốc 12 giờ, đầy theo chiều kim đồng hồ. Ô level hình thoi nhỏ ở vị trí 6 giờ che ngang viền XP, chỉ chứa số cấp (cấp 0 hiện "Tân binh" ở tooltip); chạm trần cấp thì vòng đầy và ô hiện MAX. Không hiện số lượt chọn thẻ đang chờ. **Lên cấp:** vòng sáng neon khoảng 1 s, dòng "LV UP" kèm mũi tên lên hiện trên avatar rồi bay lên mờ dần; sau đó vòng về 0 ngay (không quét ngược) và XP dư tăng tiếp từ 0. Không có toast lên cấp. Bấm avatar mở panel Nhân vật (HUD-24). Màu neon đặt trong theme và ghi vào `art/palette.md` |
| HUD-27 \[MVP] | **Hai thanh HP** gắn ngang bên phải vòng avatar, sát nhau không khe, góc vuông: trên là HP chỉ huy (đỏ), dưới là HP Thành (xanh lá), đầy từ trái sang phải. Đầu phải mỗi thanh có icon (dấu + cho chỉ huy, tháp ba răng cưa cho Thành). Số máu (ví dụ 84/120) ẩn, chỉ hiện khi rê chuột lên đúng thanh. Máu đổi thì thanh nhảy ngay tới giá trị mới, phần chênh lệch phủ lớp trắng trong suốt đứng 0,35 s rồi trượt khoảng 60%/s; bị đánh liên tiếp thì lớp trắng chờ đòn cuối. **Dưới 25%** (commander_low_hp_warning_pct cho chỉ huy, cùng ngưỡng cho Thành): chỉ viền của thanh đó sáng đỏ phập phồng, không rung, không đổi viền avatar; giảm nhấp nháy (ACC-06) thì dùng viền đỏ tĩnh. Hai thanh vẫn hiện khi Hero ở Hazard Trial |
| HUD-28 \[MVP] | **Ô đổi vũ khí (F)**, ô thứ tư khép kín hình thoi dưới ba ô skill. Ảnh và tên vũ khí lấy từ game. Bấm F: icon hiện tại trượt sang trái, vũ khí kế tiếp trượt vào từ phải; giữ F mở vòng chọn vũ khí (PNL-24, INP-11). Hồi chiêu đổi vũ khí (weapon_swap_cooldown, 30 s) hiện như ô skill; bấm khi đang hồi thì bị từ chối và ô rung nhẹ. **Độ bền** của vũ khí đang cầm hiện bằng hiệu ứng progress chạy theo viền ô, không hiện số; vũ khí hư hỏng thì ô xám đi; Kiếm thường không có viền độ bền (mục 3.5.13). **Thẻ vũ khí rơi từ boss:** khi boss chết và rơi vũ khí chưa có, một thẻ vũ khí hiện giữa màn hình, lật ra, giữ khoảng 1,6 s rồi tan thành đốm sáng neon bay vào ô F, ô lóe sáng, icon trượt sang vũ khí mới (tự cầm ngay, không tính là đổi), kèm toast ALR-19. Không dừng game; bấm vào thẻ thì bỏ phần lật và chờ |
| HUD-29 \[MVP] | **Gold · Mithril và nút sửa thành.** Gold và Mithril chỉ còn icon kèm số, xếp một hàng ngang, không nền panel; nhận Mithril thì số lóe sáng 0,3 s. Ngay bên phải là **nút tròn sửa thành** (phím R), chỉ có nút, không chữ, không khung. Số lượt còn lại là các chấm nhỏ xếp theo cung dưới viền nút (chấm đặc là còn, chấm rỗng là đã dùng). Hồi chiêu hiện như ô skill: lớp tối hình quạt, số giây ở giữa, hồi xong viền lóe sáng. Đủ ba điều kiện sửa thành (mục 3.6.1) thì nút sáng rõ, thiếu điều kiện nào thì mờ; không mờ theo chế độ. Rê chuột hiện bảng nhỏ: tên "Sửa thành (R)", **chỉ các dòng của điều kiện còn thiếu** (dấu ✗ đỏ kèm chữ) và dòng giá "Tốn 1 lượt và 1 Mithril, hồi 20% máu thành". Ba dòng thiếu: "Không đủ lượt sửa" (cả khi lượt đang hồi chiêu), "Không đủ mithril (<số Mithril đang có>)", "Hãy di chuyển đến gần thành trì để sửa chữa" (không bao giờ hiện ở Commander). Thành đầy máu thì dòng giá đổi thành "Thành đang đầy máu". Bấm lúc còn thiếu: nút rung, bảng nhỏ hiện thêm 2,2 s. Bấm thành công: một chấm chuyển từ đặc sang rỗng, hồi chiêu chạy trên nút, số đỏ nổi "-1 Mithril" bay lên (FBK-18). Nút và nút Sửa thành trong panel Fortress (PNL-18) luôn cùng trạng thái |
| HUD-30 \[MVP] | **Khối số wave** hiện "Wave N / 30" trước khi thắng, "Wave N" kèm nhãn "Endless" sau khi thắng. Cạnh chữ luôn có icon đầu lâu: đầu lâu trắng không sừng ở wave thường; đầu lâu đỏ có hai sừng từ wave ngay trước wave boss tới hết wave boss (thay toast báo wave boss). **Báo wave sắp ra:** trong wave_warning_window (5 s) cuối trước khi wave sau spawn, cả khối nháy nhẹ mỗi giây một lần (quầng sáng vàng, sáng lên rồi tắt), 5 nhịp, không hiện số giây; áp cho đồng hồ wave thường (kể cả lúc PREP), đếm ngược trước wave 1 và PREP sau boss; gọi wave sớm thì không có nhịp báo. **Sang wave mới** (kể cả gọi sớm): số wave tăng và cả nhãn phóng to rồi thu về cỡ cũ một lần (khoảng 0,6 s, to nhất khoảng 1,45 lần). Màu quầng sáng đặt trong theme và ghi vào `art/palette.md` |
| HUD-31 \[MVP] | **Bộ bài wave** (thay khung xem trước wave và bộ đếm số quân). Khi wave bắt đầu spawn: tiêu đề "Wave N" hiện giữa màn hình, bên dưới là hàng thẻ loại quân úp (thẻ 200×280, tối đa 5) rồi lật lần lượt, cách nhau khoảng 0,45 s; thẻ nguyền rủa (nếu có, mục 3.7) lật sau cùng; dừng khoảng 1,4 s sau thẻ cuối; các thẻ tan thành đốm sáng neon bay vào xấp bài, xấp nháy khi nhận. Bấm bỏ qua thì chỉ còn đốm sáng bay vào. Toàn bộ xong trong khoảng 2–3 s, không chặn thao tác (vẫn đánh, xây, dịch camera). **Thẻ loại quân:** hình, tên, số lượng dạng "×8" là số quân loại đó **còn lại** (đang sống trên map hoặc đang chờ spawn), đặc điểm (trait); gộp theo loại (wave sau có cùng loại thì cộng vào thẻ cũ, thẻ cũ nháy nhẹ); quân chết thì trừ 1, về 0 thì thẻ rời xấp; thẻ boss có viền riêng kèm cảnh báo vũ khí sẽ rơi (WPN-14). **Thẻ nguyền rủa:** khung tím, chip "Thẻ nguyền rủa", icon, tên (Linh hoạt, Bền bỉ), một dòng tác dụng ("Tốc độ +25%", "Trụ −20% · Hero −10%"), trong xấp ghi thêm wave của thẻ; không gộp; rời xấp khi quân cuối của wave đó chết. **Xấp bài:** ba thẻ chồng lệch, số trên xấp là số thẻ đang giữ; rê chuột thì danh sách thẻ nhỏ thả xuống dưới xấp, tối đa 8 thẻ, quá 8 thì bỏ thẻ nguyền rủa cũ nhất trước. Dữ liệu lấy từ wave_preview_ready, không tính lại thành phần wave. Khung và icon theo kiểu riêng của game, màu ghi vào `art/palette.md`. Không dùng toast cho bộ bài |
| HUD-32 \[MVP] | **Nút wave kế tiếp** 84×84 bên phải khối số wave, icon hai cây kiếm bắt chéo nhau mũi hướng lên, không chữ. Hiện theo luật của mục 3.3: wave thường hiện sau next_wave_min_age (30 s) kể từ khi wave bắt đầu; wave boss ẩn suốt wave boss và khi đang chờ map sạch sau boss, hiện ngay khi PREP sau boss bắt đầu; hiện ngay trong PREP mở đầu (đếm ngược trước wave 1). Bấm thì phát next_wave_requested, wave kế spawn ngay, kèm toast ALR-25. Không thưởng, không giới hạn số lần. Xám kèm lý do khi Pause, khi có hộp thoại hệ thống, khi tutorial chưa xây xong hai trụ (TUT-18) (HUD-05). Nút không nhận focus bàn phím (INP-04) |
| HUD-33 \[MVP] | **Nút rời Hazard** 84×84, icon cánh cửa mở kèm mũi tên sang phải, đặt ngay bên trái nút tua, chỉ hiện khi Hero đang ở trong Hazard Trial. Là nút riêng, không dùng chung vị trí hay hành vi với nút wave kế tiếp (bấm rời Hazard không gọi wave sau). Bấm thì phát hazard_leave_requested (mục 3.15). Không nhận focus bàn phím |
| HUD-34 \[MVP] | **Chỉ báo chế độ:** chỉ icon chế độ và tên ("Tiền tuyến" hoặc "Chỉ huy"), căn trái, không còn dòng "Tab đổi sang…"; hiện cooldown đổi chế độ (HUD-06) |
| HUD-35 \[MVP] | **Thẻ thưởng** (mục 3.3, chọn 3 chọn 1). Ba thẻ ở giữa đáy màn hình, chỉ hiện khi có lượt chọn đang giữ, nhô khoảng nửa thẻ từ mép dưới, nghiêng nhẹ. Khi xuất hiện, ba thẻ úp rồi lật lần lượt. Mỗi thẻ có icon, tên, loại ("Chủ động · ô N", "Bị động", thẻ chỉ số), mô tả ngắn; màu viền theo loại kèm chữ loại (UI-05). Rê chuột vào thẻ nào thì thẻ đó nâng lên hết cỡ. **Click** để chọn: thẻ chủ động bay vào đúng ô skill tương ứng, ô lóe sáng; thẻ bị động bay vào avatar, vòng avatar lóe sáng; hai thẻ còn lại rút xuống. Còn lượt chờ thì bộ 3 thẻ kế tiếp nhô lên ngay; hết lượt thì thẻ trượt xuống ẩn. Không hiện số lượt chờ, **không có nút Bỏ qua**, không giới hạn thời gian. Gợi ý merge giữ như mục 3.5.12; nút Reroll là \[Should] (RWP-03), MVP không có. Thẻ luôn vẽ trước thanh máu boss. Không dừng game; ở góc nhìn thứ ba dùng Alt để hiện con trỏ (INP-13) |
| HUD-36 \[MVP] | **Thanh máu boss** ở giữa đáy, ngay trên mép trên của các thẻ thưởng (thẻ luôn vẽ trước thanh, kể cả khi thẻ đang hạ xuống). Giáp xám phủ lên lõi đỏ. **Miễn nhiễm** hiện ngay dưới thanh dạng hàng icon loại sát thương bị miễn nhiễm (thay toast kiểm tra miễn nhiễm và dòng miễn nhiễm ở thẻ giới thiệu cũ). Khi boss cuồng nộ, viền thanh đổi đỏ thẫm và phát sáng neon đỏ nhẹ; thanh vẫn đầy theo máu |
| HUD-37 \[MVP] | **Billboard tương tác** nổi trên đầu công trình, hiện khi chỉ huy đến gần (cả Frontline lẫn Commander mode; thiếu điều kiện dùng thì ô phím E mờ): ô phím **E** (hình phím, chữ E) kèm tên và một dòng phụ, chữ có bóng viền, không tấm nền. **Cổng Hazard Trial:** "Hazard Trial" / "Vào phòng thử thách" kèm dòng hệ số thưởng của wave ("Thưởng xN", N từ 2 đến 5); đã dùng trong wave thì dòng đó đổi thành "Đã dùng ở wave này" và ô E mờ đi tới wave sau; bấm E thì ô lún xuống rồi billboard mờ đi. **Trạm hồi phục:** "Giữ để hồi máu" kèm máu còn lại của trạm; giữ E thì thanh giữ chạy đầy ngay dưới chữ, ô phím lún xuống khi giữ; trạm hết máu thì đổi sang "Trạm hồi đã cạn" / "Không còn khả năng phục hồi". Thay panel trạng thái hồi máu trên HUD, khung gợi ý Hazard trên HUD và toast "bấm E để vào" |
| HUD-38 \[MVP] | **Icon hiệu ứng trạng thái.** Khi chỉ huy bị Slow hoặc Stun (mục 3.5.7), HUD hiện icon của từng hiệu ứng kèm lớp tối hình quạt đếm ngược như ô skill; tower bị chậm bắn hiện bằng icon nhỏ hoặc hiệu ứng trên tower. Nghe status_effect_changed. Không dùng toast. Vị trí trên HUD còn mở (Phụ lục C) |
| HUD-39 \[MVP] | **Icon thời tiết.** Khi có thời tiết (mục 3.16), HUD hiện icon kiểu thời tiết đang có, rê chuột thì tooltip ghi tên và chỉ số gameplay của kiểu đó. Nghe weather_changed. Vị trí trên HUD còn mở (Phụ lục C) |
| HUD-40 \[MVP] | **Báo PREP có điều kiện.** Khi PREP bắt đầu (mục 3.3), người chơi phải thấy được PREP đã bắt đầu và thưởng PREP vừa nhận (Hero hồi máu, trụ hồi máu, uy tín hoàn thành wave). Không thêm đồng hồ đếm ngược. Hình thức báo còn mở (Phụ lục C) |

### 4.1.4 Panel tương tác

**Dock bên phải** (1541, 224, 379×553): bốn panel Fortress, Xây, Tháp và Nhân vật dùng chung một dock, mỗi lúc chỉ hiện một panel theo thứ người chơi đang chọn (thành, slot trống hoặc đổ nát, trụ kể cả trạm hồi phục, avatar hoặc phím V). Không có hàng nút tab; mỗi panel có dấu ✕ ở góc để đóng. Panel trượt từ cạnh phải trong 0,22 s. Chọn lại thứ đang xem thì đóng. Ở chế độ Commander, click thẳng vào tháp, slot hay thành để mở panel của nó, kể cả khi đang chiến đấu; ở chế độ Frontline không mở panel Xây hay Tháp bằng click mà dùng vòng chọn tại slot (PNL-23, mục 3.6.4). Hộp xác nhận Bán và Thu hồi nằm trong dock (SCR-24). Các nút thao tác nhanh nằm ngay trong panel, không thêm panel hay nút riêng.

**Panel vũ khí** (564, 261, 816×486) mở giữa màn hình từ ô vũ khí của panel Nhân vật, làm mờ hậu cảnh và dừng game (lý do WEAPON_PICK) vì do người chơi tự mở. Nút ✕ hoặc Esc đóng, quay lại panel Nhân vật.

Nút Nâng cấp dùng nền xanh bạc hà với mũi tên lên. Nút Bán có nền tối, viền san hô và dấu trừ. Sửa thành dùng icon Mithril, Dọn đổ nát dùng dấu ×. Các nút dùng chung phản hồi rê và nhấn. Khi bị khóa, mặt nút chuyển xám và hiện lý do hoặc mức thiếu theo ngữ cảnh (HUD-05, PNL-09).

| **ID** | **Panel** | **Nội dung** | **Mở khi** |
| --- | --- | --- | --- |
| PNL-06 | Buff \[Should] | Kho buff, chọn 1 để kích hoạt | Theo mục 3.10.2, phím tắt cho buff chưa chốt |
| PNL-16 \[MVP] | Xây | Danh sách trụ xây được, mỗi dòng có icon trụ của game, tên trong game (Tháp cung, Tháp pháo, Barricade, Trạm hồi) và giá cấp 1 lấy từ dữ liệu. Tooltip nêu chỉ số cấp 1 hoặc lý do khóa. Rê chuột hiện ghost preview kèm vòng tầm bắn. **Slot đổ nát:** dòng đầu là trụ cũ "<tên> <bậc> · xây lại" kèm tổng giá các cấp (xây lại giữ cấp, mục 3.6.4), hiện số thiếu nếu không đủ gold; cuối panel có nút "Dọn đổ nát · Miễn phí". Ô grid khi grid đã đủ max_ground_buildings: các mục xây xám kèm lý do (BLD-08). Xây sẽ chặn kín đường hoặc có quân trong ô hay trong build_enemy_clearance quanh ô: mục xây xám kèm lý do, kiểm lại lúc bấm (mục 3.6.4). Tutorial chưa xong: chỉ hai slot mặc định (BLD-11) | Commander: click slot trống hoặc đổ nát, không pause, Hero không ở Hazard |
| PNL-17 \[MVP] | Tháp (gồm Trạm hồi phục) | Từ trên xuống: (1) thanh máu hiện tại kèm số; (2) tên kèm bậc bằng số La Mã ngay cạnh tên (ví dụ "Tháp cung II"), không viết chữ "bậc"; (3) cấp, chỉ hiện số; (4) một hàng ba chỉ số, mỗi chỉ số là icon cộng số, tên ở tooltip: ATK (icon kiếm, đỏ), Máu tối đa (icon dấu cộng, xanh lá), Tầm (icon cung tên, vàng); (5) nút **Nâng cấp** kèm giá: rê chuột thì mọi số sẽ đổi sau khi nâng (Cấp, ATK, Máu tối đa, Tầm) hiện số mới màu xanh chanh thay số cũ, số không đổi giữ nguyên; xám kèm "Yêu cầu chỉ huy: cấp N" khi qua ranh giới bậc mà chưa đủ (UPG-06); "MAX" ở cấp 36; (6) hai nút **Bán** và **Thu hồi** cạnh nhau ngay dưới Nâng cấp: Bán kèm số vàng nhận lại (sell_refund_pct cộng thưởng Hoàn vốn, mục 3.6.4; xám kèm "Bán được từ wave 3" với trụ có sẵn, SELL-09), Thu hồi kèm số vàng nhận lại (100%), chỉ hiện trong reclaim_window (30 s) đầu sau khi đặt và khi trụ chưa được dùng, có vạch mảnh dưới nút chạy hết 30 s thì nút biến mất; bấm thì mở hộp xác nhận SCR-24; (7) **ưu tiên mục tiêu** sát đáy panel: một nút chỉ có chữ mã tiếng Anh (FIRST, NEAREST); bấm nhanh thì đổi vòng sang lựa chọn kế, nhấn giữ khoảng 0,25 s thì hiện danh sách thả lên phía trên nút, thả chuột lên mục muốn chọn. \[Should] 4 lựa chọn và nút "Áp dụng cho mọi tower cùng loại". **Trạm hồi phục** dùng cùng bố cục: ô ATK thay bằng hồi máu mỗi giây (icon ba dấu cộng, xanh nhạt), thanh máu là kho HP, tooltip Nâng cấp nêu chỉ cộng phần kho tăng thêm (HLT-21), tooltip Bán nêu hoàn theo HP còn (SELL-05); không có ưu tiên mục tiêu, không có nút sửa. Số ATK, máu, tầm lấy từ TowerData và TowerLevelData; số "mới" tính từ cấp kế | Commander: click tháp, không pause, Hero không ở Hazard |
| PNL-18 \[MVP] | Fortress | Thanh máu thành kèm số, số Mithril đang có, số lượt sửa n/3 (hoặc "đang hồi" kèm số giây), các dòng điều kiện còn thiếu (cùng ba dòng chữ và cùng quy tắc "thiếu điều kiện nào mới viết điều kiện đó" như HUD-29), rồi nút **Sửa thành** (icon Mithril, giá, +20%). Thiếu điều kiện thì nút xám; thành đầy máu thì nút xám kèm dòng cam "Thành đang đầy máu". Nút gọi cùng một hàm sửa với phím R nên luôn cùng trạng thái với nút tròn (mục 3.6.1). Dòng gợi ý "Nhận +1 lượt khi hạ boss" khi lượt dưới 3 | Commander: click Fortress |

| **ID** | **Luật** |
| --- | --- |
| PNL-08 | Giao dịch cập nhật ngay và **giữ panel mở**. Khóa nút 0.15 s giữa hai lần bấm |
| PNL-09 | Không đủ gold: nút xám kèm số thiếu. Tối đa cấp: "MAX" |
| PNL-19 \[MVP] | **Panel tự đóng** khi: tower đang xem thành RUINED (panel Tháp đóng, chọn lại slot thì mở panel Xây), Hero vào Hazard Trial, đổi sang chế độ Frontline (panel Xây và Tháp), Esc, chọn thứ khác. Hộp xác nhận đang mở của panel đó đóng cùng lúc như Hủy, không thực hiện giao dịch (SCR-24). Panel Nhân vật và Fortress chỉ đóng khi Esc, V (panel Nhân vật), ✕ hoặc chọn thứ khác |
| PNL-20 \[MVP] | **Panel khi Pause.** Mở hoặc xem panel khi Pause là chỉ đọc ở mọi lúc: nút Nâng cấp, Bán, Thu hồi, Xây, Dọn đổ nát, Sửa thành, đổi ưu tiên xám kèm tooltip "Không thao tác được khi tạm dừng". Trong intro boss không mở panel mới; panel đang mở giữ nguyên, các nút xám tới khi trận chạy lại |
| PNL-21 \[MVP] | **Panel vũ khí.** Tiêu đề "Vũ khí", "Đã có N/6", bên phải là Mithril đang có (icon và số) và nút ✕. Lưới 2 cột × 3 hàng, mỗi thẻ vũ khí 380×112: cột trái là icon vũ khí (72 px) và **độ bền bằng số ngay dưới icon** dạng "hiện tại/tối đa" (trắng; cam khi còn 30% trở xuống; đỏ khi 0; Kiếm thường hiện "∞"), không có thanh progress; giữa là tên kèm tag và mô tả hiệu ứng tối đa ba dòng (đầy đủ ở tooltip), không còn dòng tầm đánh; phải là nút **Sửa** chỉ có icon búa và đe (52×46, xanh lá), giá 1 Mithril và "+10 độ bền" nằm ở tooltip "Sửa +10 độ bền (1 Mithril)"; Kiếm thường và vũ khí chưa có không có nút. Trạng thái thẻ: Đang dùng (viền và tag vàng); Hư hỏng (thẻ mờ, ổ khóa ở góc icon, tag đỏ "Hư hỏng", số độ bền đỏ, nút Sửa nhấp nháy xanh); Chưa có (xám, "Rơi từ boss", không độ bền); còn lại là thẻ thường. **Sửa:** mỗi lần bấm tốn 1 Mithril, cộng weapon_repair_per_mithril độ bền, kẹp ở tối đa; số độ bền và số Mithril cập nhật ngay; trên nút hiện số đỏ nổi "-1 Mithril" (FBK-18). Sửa được cả cây đang cầm. Nút Sửa xám kèm tooltip khi độ bền đã đầy ("Độ bền đã đầy"), hết Mithril ("Không đủ Mithril"), đang ở Hazard Trial ("Không sửa được trong Hazard Trial"). **Trang bị:** bấm thẻ vũ khí không phải cây đang dùng để trang bị, ở mọi lúc trong trận (mục 3.5.13). Vũ khí hư hỏng: thẻ rung và chân panel báo "Vũ khí đã hư hỏng: sửa bằng Mithril trước khi trang bị."; đang hồi chiêu đổi vũ khí: thẻ rung và chân panel báo "Đổi vũ khí đang hồi, còn N s."; trang bị thành công thì bắt đầu hồi chiêu 30 s, chung đồng hồ với phím F. **Chân panel:** bên trái mặc định "Đừng để vũ khí bị hỏng cản bước trận chiến", có thông báo từ chối thì thay bằng thông báo đó (cam) khoảng 2,6 s; bên phải là số giây hồi chiêu đổi vũ khí còn lại khi đang hồi. Panel này là chỗ xem trạng thái và sửa; đổi vũ khí nhanh dùng phím F |
| PNL-22 \[MVP] | **Panel Nhân vật** (dock): tên kèm icon mũ sắt hiệp sĩ và hai tab con ngay dưới tiêu đề **Thông tin** và **Kỹ năng** (chỉ chia nội dung của panel này, không phải hàng tab chuyển panel). **Tab Thông tin**, từ trên xuống: Cấp kèm thanh XP (vàng) và số kinh nghiệm, hoặc MAX khi chạm trần; Sinh lực (thanh đỏ, số ở trên); một hàng ba chỉ số icon và số (tên ở tooltip): Tấn công (sword_damage), Tầm đánh (sword_range, m), Tốc đánh (đòn mỗi giây, 1 / attack_interval), là số hiệu lực sau cộng thêm từ kỹ năng và vũ khí đang cầm; khối Kỹ năng lưới 3×2 ô 64 px (hàng trên ba ô chủ động, hàng dưới ba ô bị động, ô trống nét đứt, tooltip là tên kỹ năng) và bên phải là **ô vũ khí** cùng chiều cao: icon, tên, độ bền hiện tại (thanh progress kèm số; Kiếm thường ghi "Không hao"). Ô vũ khí là một nút: rê thì viền sáng vàng, bấm mở panel vũ khí (PNL-21). **Tab Kỹ năng:** danh sách cuộn hai nhóm, tiêu đề nhóm màu vàng chỉ có tên: **Chủ động** và **Bị động** (nhóm Bị động gồm cả thẻ chỉ số, xếp ngay dưới các ô bị động; thẻ chỉ số không ghi "×n", số lần cộng dồn tối đa 3 thể hiện bằng ba chấm cấp). Ô chưa có thẻ hiện "Ô trống" nét đứt. Mỗi dòng: icon, tên, cấp theo ba chấm, một dòng mô tả cắt bớt khi dài; kỹ năng hợp nhất viền đỏ. Bấm một dòng để mở chi tiết (mỗi lúc một dòng, bấm lại để đóng): mô tả đầy đủ, rồi chỉ số của cấp hiện tại; chỉ số đổi ở cấp kế tiếp hiện thêm "→ giá trị" màu xanh chanh; kỹ năng hợp nhất ghi dòng đỏ "Hợp nhất từ A + B". Chỉ số hiện theo loại, nhãn tiếng Việt: chủ động có Hồi chiêu, Sát thương, Sát thương mỗi giây, Thời gian, Bán kính, Tầm, Bề rộng, Nhịp đánh; bị động có Sát thương kiếm, Sát thương kỹ năng, Giáp, Hút máu, Hồi tại trạm; thẻ chỉ số có Máu tối đa, Sát thương kỹ năng. Giá trị đọc từ SkillData.values theo cấp; không hiện khóa kỹ thuật. Nhận kỹ năng mới thì dòng mới nối vào nhóm, tab đang mở cập nhật ngay, không pause |
| PNL-23 \[MVP] | **Vòng chọn tại slot** (Frontline; luật dùng của từng ô ở mục 3.6.4). Vòng tròn tâm (960, 520), đường kính khoảng 640, chia **4 ô theo dấu +** (đường chia dọc và ngang): Xây, Nâng cấp, Bán, Thu hồi; luôn hiện đủ 4 ô. Ô dùng được ghi rõ số vàng (giá nâng cấp, vàng nhận lại khi Bán hoặc Thu hồi) dạng số màu vàng kèm icon vàng của game, không dùng chữ "vàng". Ô không dùng được thì mờ, có icon ổ khóa của game, ẩn số vàng. Ô Thu hồi đếm ngược reclaim_window bằng lớp phủ trong suốt tối hơn màu ô, quét từ mép ngoài vào trong, không hiện số giây; phủ kín hoặc trụ đã được dùng thì ô khóa như mọi ô khóa khác. Slot đổ nát: ô Xây vẫn ghi "Xây", ô Bán đổi thành "Dọn đổ nát" kèm "Miễn phí". **Giữa vòng** ghi tên bước: vòng chính ghi "Slot" kèm tên trụ và cấp (slot trống: "Trống"; đổ nát: "Đổ nát · <tên> <bậc>"); vòng Xây ghi "Xây trụ" kèm số vàng đang có. Bấm Xây thì vòng chuyển sang danh sách trụ xây được, cùng kiểu 4 ô: icon trụ, tên trong game, giá cấp 1 (trụ cũ đứng đầu ở slot đổ nát); trụ không xây được thì icon và tên mờ, ổ khóa nhỏ, ẩn giá; rê vào ô hiện vòng tầm bắn xem trước; click để xây. Bấm ô giữa để quay lại vòng chính; Esc đóng vòng. Bán và Thu hồi mở hộp xác nhận SCR-24. Ở góc nhìn thứ ba mở vòng thì con trỏ hiện, đóng vòng thì con trỏ khóa lại (INP-13). Không dừng game |
| PNL-24 \[MVP] | **Vòng chọn vũ khí** (giữ F, INP-11): cùng cấu trúc và vị trí với vòng chọn tại slot. Số ô bằng số vũ khí đang có (2 đến 6), vòng cắt đều theo số ô; mỗi ô có icon, tên và thanh progress mảnh theo mép ngoài thể hiện độ bền (không số). Ô vũ khí 0 độ bền mờ, có ổ khóa, không chọn được. Giữa vòng ghi "Vũ khí" và tên cây đang cầm. Thả F khi đang rê vào ô nào thì chọn vũ khí đó; thả ngoài ô hoặc chọn lại cây đang cầm thì không đổi. Con trỏ theo INP-13. Không dừng game |

## 4.2 Input, chuột và camera

### 4.2.1 Bảng phím mặc định

| **Hành động** | **Phím** | **Ngữ cảnh** |
| --- | --- | --- |
| Di chuyển | W A S D | Frontline; theo trục màn hình khi camera góc trên xuống, theo trục camera trong Hazard Trial và góc nhìn thứ ba (CAM-17, CAM-20) |
| Bật tắt góc nhìn thứ ba | T | Frontline và Commander trên arena; không tác dụng trong intro boss, Hazard Trial, Pause hoặc hộp thoại hệ thống (CAM-20) |
| Xoay camera | Di chuột | Hazard Trial và góc nhìn thứ ba trên arena, khi con trỏ bị khóa (CAM-16, CAM-20) |
| Zoom vào | Cuộn chuột | Hazard Trial và góc nhìn thứ ba trên arena; không zoom ra quá khoảng cách mặc định (CAM-16, CAM-20) |
| Hiện hoặc khóa con trỏ | Alt | Hazard Trial và góc nhìn thứ ba trên arena (INP-13) |
| Dịch camera | W A S D | Commander mode khi camera góc trên xuống (CAM-02); không tác dụng khi góc nhìn thứ ba đang bật (CAM-20). Cùng phím, khác ngữ cảnh |
| Hồi máu ở Trạm hồi phục | E (giữ) | Frontline, đứng yên trong tầm trạm, billboard hiện (HLT-20, HUD-37) |
| Vào Hazard Trial | E (bấm) | Frontline, đứng gần cổng khi billboard hiện, mỗi wave một lần (mục 3.15). Cùng phím E với hồi máu nhưng khác ngữ cảnh |
| Đưa camera về giữa | C | Commander mode (CAM-08) |
| Đánh thường | Chuột trái | Frontline, không trên UI |
| Dodge | Space | Frontline |
| Battle Cry | Q | Frontline |
| Skill chủ động 1-3 | 1, 2, 3 | Frontline. Thẻ thưởng chỉ chọn bằng chuột (HUD-35) |
| Đổi chế độ | Tab | Cả hai |
| Đổi vũ khí | F (bấm), F (giữ) mở vòng chọn vũ khí | Cả hai, mọi lúc trong trận trừ Hazard Trial, Pause và intro boss (INP-11) |
| Sửa thành | R | Cả hai, khi đủ ba điều kiện (mục 3.6.1, HUD-29) |
| Mở vòng chọn tại slot | G (giữ, action slot_wheel) | Frontline, đứng gần slot hoặc ô grid, không quá slot_wheel_range (INP-12) |
| Bật hoặc tắt vòng sáng slot và lưới ô | H (action slot_highlight_toggle) | Cả hai, mọi lúc trong trận (SLOT-09) |
| Mở hoặc đóng panel Nhân vật | V | Mọi lúc trong run (HUD-24) |
| Nâng cấp tower đang chọn | U | Commander, có panel Tháp mở |
| Bán tower đang chọn | Delete | Commander, có panel Tháp mở; mở hộp xác nhận SCR-24 |
| Hiện tầm bắn mọi tower | Giữ Shift | Mọi lúc |
| Chọn tháp, slot, Fortress | Chuột trái | Commander (MSE-11) |
| Wave kế tiếp, rời Hazard, chọn thẻ thưởng | Chuột trái vào nút hoặc thẻ (HUD-32, HUD-33, HUD-35) | Không có phím tắt |
| Hủy, bỏ chọn | Chuột phải | Mọi lúc |
| Đóng panel, Pause | Esc | Mọi lúc |
| Ẩn HUD | F1 | Mọi lúc |

| **ID** | **Luật input** |
| --- | --- |
| INP-01 | Mọi hành động qua InputMap. Tên thống nhất: move_up, move_down, move_right, move_left, attack, dodge, battle_cry, skill_1, skill_2, skill_3, mode_switch, emergency_repair, weapon_swap, slot_wheel, slot_highlight_toggle, heal_channel, hazard_enter, camera_recenter, character_status, upgrade, sell, show_ranges, pause, select, cancel, toggle_hud và \[Should] buff_menu. Tua nhanh, wave kế tiếp, rời Hazard và chọn thẻ thưởng không nằm trong InputMap vì chỉ có nút hoặc thẻ (HUD-14, HUD-32, HUD-33, HUD-35). Alt và T đọc theo phím vật lý, không qua InputMap (CAM-16, CAM-20). call_wave và relocate đã bỏ ở v2.0; action retreat (phím F cũ) bỏ ở v3.0, phím F gán cho weapon_swap; build_toggle thay bằng slot_wheel |
| INP-02 | Ưu tiên khi nhiều phím cùng frame: **Dodge > Skill > Attack > Mode switch > Hồi máu (E)**; nhiều skill cùng frame thì ô số nhỏ trước. Pause và HUD xử lý độc lập |
| INP-03 | **Esc theo chuỗi:** (1) đóng hộp thoại hoặc hộp xác nhận, (2) đóng vòng chọn, (3) đóng panel đang xem (từ panel vũ khí quay về panel Nhân vật, lần Esc kế tiếp đóng panel Nhân vật), (4) bỏ chọn, (5) mở Pause. Mỗi lần bấm một bước |
| INP-04 | Vô hiệu ui_focus_next, ui_focus_prev trong Run. Space trong gameplay không kích hoạt nút UI còn focus: **giải phóng focus** sau mỗi lần bấm nút UI |
| INP-05 | **\[Should] Rebind:** không trùng phím trong cùng ngữ cảnh: hộp thoại "Đã dùng cho \[Hành động], hoán đổi?". Không gán Esc và F1. Có "Khôi phục mặc định". **MVP:** phím cố định theo InputMap, bảng phím chỉ đọc ở tab Điều khiển (nút đổi phím chưa làm) |
| INP-06 | Tua tốc độ **không có phím tắt**. Phím số 1-3 là skill chủ động (SKL-05), không dùng để chọn thẻ thưởng |
| INP-07 | Đổi ngữ cảnh (đổi chế độ, mở panel, mở vòng chọn, Pause, intro boss): xóa toàn bộ input đang giữ |
| INP-08 | Mất focus cửa sổ: nhả phím ảo, tự Pause nếu bật. Lấy lại focus không tự tiếp tục |
| INP-09 | Mọi action trong InputMap dùng **phím vật lý** (physical_keycode) để WASD đúng vị trí trên AZERTY, Dvorak. Khi làm rebind \[Should] thì cũng lưu theo physical_keycode |
| INP-10 | \[Could] Gamepad: cần trái di chuyển, cần phải aim, A dodge, X đánh, Y Battle Cry, LB đổi chế độ. Con trỏ ảo cho xây dựng cần thiết kế riêng |
| INP-11 \[MVP] | **Phím F (weapon_swap).** Thả trước weapon_wheel_hold (khoảng 0,25 s) là **bấm**: chuyển sang vũ khí kế tiếp theo thứ tự trong túi, bỏ qua cây 0 độ bền. Giữ từ weapon_wheel_hold trở lên là **mở vòng chọn vũ khí** (PNL-24); thả F trên ô nào thì chọn ô đó. Đang hồi chiêu đổi vũ khí thì cả hai bị từ chối (ô F rung, toast ALR-26 nếu giữ). Chỉ có một vũ khí dùng được thì bấm F không làm gì. Không tác dụng khi Pause, trong intro boss và khi có hộp thoại hệ thống |
| INP-12 \[MVP] | **Phím vòng chọn tại slot (slot_wheel).** Chỉ ở Frontline: Hero đứng cách tâm một slot WALL hoặc ô grid không quá slot_wheel_range (2.5 m, mục 3.6.4), giữ phím G từ slot_wheel_hold (0.25 s) trở lên thì mở vòng chọn của slot gần Hero nhất (PNL-23). Không có slot trong tầm thì không làm gì. Không thao tác từ xa bằng click ở Frontline (MSE-11). Không tác dụng khi Pause, trong intro boss, trong Hazard Trial và khi có hộp thoại hệ thống |
| INP-13 \[MVP] | **Con trỏ ở góc nhìn thứ ba** (Hazard Trial và CAM-20). Mặc định con trỏ khóa, có tâm ngắm giữa màn hình. Bấm Alt để hiện con trỏ (bấm được thẻ thưởng, nút HUD), bấm Alt lần nữa để khóa lại, kể cả khi panel đang mở; giữ Alt hiện con trỏ trong lúc giữ. Panel hay vòng chọn cần con trỏ mở ra là con trỏ hiện; khi mọi panel và vòng chọn cần con trỏ đã đóng thì con trỏ tự khóa lại. Pause và hộp thoại luôn hiện con trỏ. Hướng và điểm ngắm vẫn theo camera khi con trỏ hiện (CAM-17, CAM-18). Ở camera góc trên xuống dùng con trỏ chuột bình thường |
| INP-14 \[MVP] | **Phím R (emergency_repair)** dùng ở cả hai chế độ, gọi cùng hàm sửa thành với nút trong panel Fortress (mục 3.6.1); thiếu điều kiện thì nút tròn rung và bảng nhỏ hiện thêm 2,2 s (HUD-29) |

### 4.2.2 Chuột và camera

Map chính là arena (`levels/arena/`). Mặc định camera orthographic góc trên xuống với camera_pitch -45, camera_yaw 20 (giá trị khởi điểm, đọc qua Camera3D). Trong Hazard Trial, và ở Frontline hoặc Commander khi bấm T, dùng Camera3D perspective riêng (CAM-16, CAM-20).

| **ID** | **Đặc tả** |
| --- | --- |
| MSE-01 | **Aim:** khi góc nhìn thứ ba tắt, raycast qua con trỏ xuống mặt phẳng ngang tại độ cao chân chỉ huy; không trúng thì giữ hướng cũ. Trong Hazard Trial và khi góc nhìn thứ ba đang bật dùng tia qua tâm màn hình (CAM-18, CAM-20) |
| MSE-02 | **Chọn công trình, slot:** physics picking trên tầng pickable (collider lớn hơn mesh 20%; collider ô grid theo GRID-05), không phụ thuộc mesh bị mờ |
| MSE-03 | Thứ tự chọn: UI > tower > Fortress > slot trống > quân địch (chỉ hover) > mặt đất |
| MSE-04 | Biểu tượng slot và ô grid vẽ **trên cùng** (billboard, tắt depth test) ở Commander mode và khi đang mở vòng chọn tại slot, nên slot sau tường vẫn thấy và bấm được |
| MSE-05 | **Xuyên thấu:** vật thể nhóm occluder dither mờ alpha 0.3 khi che (a) chỉ huy, (b) quân trong 3 m quanh chỉ huy, (c) vật đang hover. Bán kính 2.5 m, chuyển 0.15 s. Dùng dithering, không blend |
| MSE-06 | Hover công trình: outline và vòng tầm bắn. Hover quân: tên, HP, trait (EN-18), mục tiêu hiện tại sau 0.3 s (hover_info_delay) |
| MSE-07 | \[Should] Con trỏ đổi hình theo ngữ cảnh (mặc định, chọn được, cấm, mục tiêu). Kích thước theo UI scale. MVP: con trỏ hệ thống mặc định |
| MSE-08 | Camera Frontline bám chỉ huy có smoothing, zoom gần, kẹp trong camera_bounds. Commander dùng khung overview, dịch bằng phím (CAM-02). Chuyển camera 0.5 s **thời gian thực** (CAM-05) |
| MSE-09 | \[Could] Kéo chuột giữa dịch camera |
| MSE-10 | Con trỏ ra ngoài cửa sổ: giữ hướng aim cuối. Tùy chọn khóa con trỏ mặc định tắt ở camera góc trên xuống; Hazard Trial và góc nhìn thứ ba trên arena tự khóa con trỏ theo INP-13 |
| MSE-11 \[MVP] | **Chọn bằng click theo chế độ.** Commander: chuột trái vào tháp, slot trống hoặc đổ nát, Fortress để mở panel tương ứng trong dock (mục 4.1.4), được cả khi đang chiến đấu; không mở khi Pause, trong intro boss hoặc khi Hero ở Hazard. Frontline: click vào tháp hay slot không mở panel Xây hay Tháp (chỉ hover hiện outline và tầm bắn); thao tác qua vòng chọn (INP-12) |

### 4.2.3 Camera

Mặc định trên arena, các chế độ dùng Camera3D orthographic chung: góc pitch, yaw không đổi, chỉ đổi vị trí focus và size. Hazard Trial, và Frontline hoặc Commander khi bấm T, dùng Camera3D perspective riêng và bộ điều khiển orbit có thể tái sử dụng ở scene khác (CAM-16, CAM-20). Mọi giá trị số là khởi điểm.

| **ID** | **Đặc tả** | **Tag** |
| --- | --- | --- |
| CAM-01 | **Frontline.** Focus bám chỉ huy với smoothing (camera_follow_smooth 0.15 s), size gần camera_size_frontline sao cho nhìn thấy khoảng 12 đến 14 m mỗi bên chỉ huy. Không dịch tay, không zoom tay. Chuột không điều khiển camera | MVP |
| CAM-02 | **Commander mode.** Camera chuyển sang khung overview (size camera_size_overview, lớn hơn Frontline). Nhân vật đứng yên, WASD dịch focus của camera với tốc độ camera_pan_speed (không phải di chuyển nhân vật). Khung overview thấy phần lớn arena quanh Fortress; phần còn lại, kể cả ba lối spawn, xem bằng cách dịch. Mỗi ngữ cảnh chỉ có một nghĩa cho WASD (CAM-10) | MVP |
| CAM-03 | **Dịch bằng phím.** Dịch theo trục màn hình, vector chéo chuẩn hóa, có gia tốc ngắn (0.1 s) để không giật. Tốc độ theo **thời gian thực**, vẫn dịch được khi Pause (xem bố cục lúc suy nghĩ), giống TIME-10 loại b. \[Should] Edge-pan: chuột chạm mép màn hình thì dịch, tắt được trong Settings | MVP (phím), SHOULD (edge-pan) |
| CAM-04 | **camera_bounds.** Hình chữ nhật trên mặt phẳng ngang do Level đặt tay trong scene (không tính tự động từ mesh), giới hạn điểm focus. Phải đủ rộng để Fortress và cả ba lối spawn đều vào được khung ở Commander. Mọi chế độ đều kẹp focus trong camera_bounds. Arena: tâm (19.55, 0, 0), 76,5 × 45 m | MVP |
| CAM-05 | **Chuyển khung.** Đổi chế độ (Tab), Recall, Deploy, rời Hazard Trial: nội suy focus và size trong 0.5 s **thời gian thực** (MSE-08). Trong lúc chuyển, input dịch camera bị bỏ qua. Nội suy dùng ease-out, tắt thành cắt tức thì khi bật Giảm chuyển động (ACC-05). PREP có điều kiện không đổi khung camera | MVP |
| CAM-06 | \[Should] **Look-ahead.** Ở Frontline focus lệch tối đa camera_lookahead (2 m) về phía con trỏ để thấy xa hơn hướng đang đánh. Tắt được trong Settings | SHOULD |
| CAM-07 | **Không nhớ vị trí dịch.** Mỗi lần vào Commander, camera đặt về focus mặc định: vị trí chỉ huy kẹp trong camera_bounds. Không lưu vị trí dịch qua lần chuyển hay qua wave. Đầu run, camera bắt đầu ở CameraStart của Level | MVP |
| CAM-08 | **Về giữa.** Phím C (camera_recenter) đưa focus về mặc định của CAM-07 trong 0.3 s thời gian thực. Chỉ ở Commander mode khi camera góc trên xuống; không tác dụng khi góc nhìn thứ ba đang bật (CAM-20) | MVP |
| CAM-09 | **Zoom tay.** Khi góc nhìn thứ ba tắt, cuộn chuột không đổi size và kéo chuột không dịch camera ở MVP. Trong Hazard Trial và khi góc nhìn thứ ba trên arena đang bật, cuộn chuột zoom vào theo CAM-16, CAM-20. \[Could] Zoom bằng cuộn chuột và kéo chuột giữa trên arena (MSE-09), size kẹp trong [camera_size_frontline, camera_size_overview] | COULD |
| CAM-10 | **Phím WASD theo ngữ cảnh.** Đổi ngữ cảnh (Tab, mở vòng chọn, intro boss) xóa input đang giữ (INP-07) để không bị trôi nhân vật hay trôi camera. Trong intro boss và khi có hộp thoại hệ thống WASD không làm gì | MVP |
| CAM-12 | **Picking và aim theo camera hiện tại.** Khi góc nhìn thứ ba tắt, raycast chuột (MSE-01, MSE-02) dùng camera đang hoạt động trong frame đó, nên dịch camera không làm sai chọn slot hay hướng đánh. Trong Hazard Trial và khi góc nhìn thứ ba đang bật, aim dùng tia qua tâm camera (CAM-18, CAM-20). Xuyên thấu (MSE-05) áp theo chỉ huy, không theo focus camera | MVP |
| CAM-13 | **Rung màn hình** (FBK-03) cộng vào vị trí camera sau khi kẹp, biên độ có trần, không đưa camera ra ngoài camera_bounds quá 0.3 m | MVP |
| CAM-14 | **Chiếu sáng và bóng.** Camera Frontline thấy ít vùng hơn nên tắt render, animation và âm thanh vị trí của quân ngoài khung theo LOD (\[Should], mục 3.7) nhưng **không** giảm logic AI hay tấn công | SHOULD |
| CAM-16 \[MVP] | **Camera Hazard Trial.** Vào phòng: cắt sang Camera3D perspective riêng, FOV mặc định 60°, bám pivot cao 1.4 m trên chân chỉ huy, lệch vai phải 1 m và ngẩng tầm ngắm 10°. Yaw khởi đầu theo camera arena, pitch -45°; chuột bị khóa và ẩn, di chuột xoay yaw tự do và pitch kẹp [-70°, +30°]. Khoảng cách mặc định 9 m ở pitch -15°, nội suy về 6 m khi nhìn xuống -70° và 3 m khi nhìn lên +30°; camera luôn cao hơn sàn ít nhất 0.5 m. Cuộn chuột zoom vào từng nấc 10%, tối thiểu 35%, tối đa 100%, làm mượt 0.08 s thời gian thực; bật Giảm chuyển động thì đổi ngay. Tâm ngắm nhỏ ở giữa màn hình khi khóa chuột. Con trỏ theo INP-13; Pause hoặc hộp thoại thì hiện con trỏ và ngừng xoay nhưng camera vẫn bám chỉ huy. Không dịch camera bằng WASD, C không tác dụng. Các thông số nằm ở hazard_room và được đưa cho bộ điều khiển orbit dùng chung. Rời phòng: Hero về đúng chỗ đã vào, camera về khung của chế độ hiện tại (góc nhìn thứ ba nếu đang bật trước khi vào), phát camera_frame_changed với frame HAZARD_TRIAL khi vào phòng (EVB-35) | MVP |
| CAM-17 \[MVP] | **Hướng ngắm theo camera trong góc nhìn thứ ba.** Khi góc nhìn thứ ba đang bật, kể cả khi con trỏ hiện, hướng ngắm (aim) theo hướng ngang của camera, không theo con trỏ; xoay camera không làm chỉ huy quay mặt. Mặt chỉ huy theo hướng di chuyển như điều khiển thường: W tiến theo camera, A/D đi ngang, S lùi, chỉ huy quay mặt về hướng đang đi và chạy bằng hoạt ảnh chạy xuôi; đứng yên thì giữ nguyên hướng mặt. Dodge đi theo hướng di chuyển như thường; không bấm hướng thì lùi về sau hướng ngắm. Khi đánh thường, tung skill thì chỉ huy quay về hướng ngắm lấy tại lúc bắt đầu đòn hoặc skill (hướng camera tại frame đó) và giữ hướng ấy suốt hoạt ảnh, xoay camera giữa chừng không làm chỉ huy quay theo; sau đòn giữ hướng đó tới khi chỉ huy di chuyển. Trạng thái này lấy từ camera_view_changed (THIRD_PERSON hoặc TOP_DOWN), độc lập với mouse_mode. Khi góc nhìn thứ ba tắt dùng điều khiển cũ | MVP |
| CAM-18 \[MVP] | **Điểm ngắm trong Hazard Trial.** Tính aim_point từ tia qua tâm màn hình cắt mặt phẳng ngang ở chân chỉ huy. Khi camera hướng lên trên và tia không cắt mặt phẳng, aim_point = INF; Firebomb rơi tại tầm tối đa theo hướng camera. Khi con trỏ hiện, hướng và điểm ngắm vẫn theo camera, không theo vị trí con trỏ; nhân vật di chuyển thì điểm ngắm được tính lại | MVP |
| CAM-19 \[MVP] | **Nền phòng Hazard Trial.** Khối cầu bán kính 60 m bám theo camera, dùng shader unshaded, chỉ hiển thị trong phòng. Nửa dưới tạo vòng mây quanh camera, nửa trên tạo các dải mây mờ dần lên đỉnh. Vật liệu đặt ở art/materials/hazard_sky.tres | MVP |
| CAM-20 \[MVP] | **Góc nhìn thứ ba trên arena.** T bật tắt giữa camera orthographic và góc nhìn thứ ba (cùng bộ điều khiển orbit như CAM-16) ở Frontline và Commander; không tác dụng trong intro boss, Hazard Trial, khi Pause hoặc mở hộp thoại hệ thống. Bật hoặc tắt là cắt cứng, không nội suy: bật thì camera đặt ngay sau chỉ huy, yaw khởi đầu nhìn về phía lối spawn chính, pitch và zoom về mặc định; tắt thì camera orthographic đứng ở vị trí chỉ huy (kẹp trong camera_bounds) với size đúng ngữ cảnh. Lựa chọn được nhớ qua đổi chế độ và qua Hazard Trial; PREP có điều kiện và intro boss không đổi góc nhìn (CAM-21). Đầu run camera mặc định góc trên xuống; sau đó game không tự đổi góc nhìn nữa (không tự bật góc nhìn thứ ba khi rời PREP hay sang wave), chỉ T đổi. Khi bật, WASD và C không dịch camera, Tab, Deploy và Recall không nội suy camera, con trỏ theo INP-13, chỉ huy ngắm theo tâm màn hình còn mặt vẫn quay theo hướng di chuyển (CAM-17, CAM-18). Ở Commander tâm xoay là chỉ huy ở độ cao thật. Camera phát camera_view_changed (TOP_DOWN hoặc THIRD_PERSON) khi đổi; camera_frame_changed giữ nguyên. Thông số nằm ở data/config/corridor_chase_camera.tres; T đọc theo phím vật lý như Alt, không qua InputMap | MVP |
| CAM-15 | **Settings.** \[Should] Tốc độ dịch camera (0.5x đến 2x), bật tắt edge-pan, bật tắt look-ahead. MVP dùng giá trị mặc định | SHOULD |
| CAM-21 \[MVP] | **Camera trong intro boss.** Camera không lia tới boss và không đổi khung: giữ nguyên góc nhìn và vị trí lúc boss xuất hiện trong suốt lúc trận dừng (mục 3.8, SCR-22); input camera (WASD, chuột xoay, T, C) bị chặn trong 2 s intro; Esc vẫn mở Pause. Hết intro thì camera chạy tiếp theo khung hiện tại, không nội suy | MVP |

## 4.3 Cảnh báo và thông báo

Thông báo thu gọn: HUD tự báo khi được (vòng XP, icon đầu lâu, viền thanh máu, billboard), toast chỉ dùng cho tin không có chỗ hiện trên HUD. Toast tier 2 và tier 3 cũ gộp thành **một loại toast**: một cột ở góc dưới phải (1545, 793), một kiểu hộp, một cỡ chữ; tier chỉ còn quyết định thứ tự chờ và màu viền.

| **Loại** | **Ví dụ** | **Hiển thị** | **Âm thanh** |
| --- | --- | --- | --- |
| **Banner (T1, nghiêm trọng)** | Boss cuồng nộ | Banner giữa màn hình 3 s (742, 266, 611×87) | Còi, không bị nhạc lấn |
| **Toast cam (T2, cần chú ý)** | Boss sắp cuồng nộ, thành bị tấn công khi Hero ở Hazard, đổi vũ khí đang hồi | Cột toast góc dưới phải, sống 6,5 s | Chuông ngắn |
| **Toast vàng (T3, tin thường)** | Nhận vũ khí, thêm lượt sửa, rời Hazard, gọi wave kế tiếp | Cột toast góc dưới phải, sống 6,5 s | Không hoặc nhẹ |
| **Tại thanh HP** | Chỉ huy hoặc Thành dưới 25% | Viền thanh đỏ phập phồng (HUD-27) | Không |

| **ID** | **Điều kiện** | **Loại** | **Nội dung mẫu** |
| --- | --- | --- | --- |
| ALR-03 | Boss chạm mốc cảnh báo cuồng nộ (T-30) | Toast cam | "Boss sắp cuồng nộ", dòng phụ "Còn {seconds} giây" |
| ALR-04 | Boss Cuồng nộ (T-0) | Banner | "Boss đã vào trạng thái cuồng nộ", dòng phụ "Nhanh hơn và đánh mạnh hơn cho tới khi bị hạ" |
| ALR-05 | \[ĐÃ XÓA v1.8] | | |
| ALR-06 | \[ĐÃ XÓA v1.8] | | |
| ALR-07 | Một hoặc nhiều tower bị phá | Tại ô xây | Công trình chuyển thành đổ nát. Người chơi chọn ô để xem giá xây lại. Không có toast trụ bị phá |
| ALR-11 | Lưu thất bại | Banner | Hộp thoại |
| ALR-19 | Nhận vũ khí từ boss (WPN-14) | Toast vàng | "Nhận vũ khí {name}." (không còn dòng đổi ở giai đoạn chuẩn bị), đi kèm thẻ vũ khí bay vào ô F (HUD-28) |
| ALR-22 \[MVP] | Rời phòng Hazard Trial (rời, diệt hết nhóm hoặc chết trong phòng, mục 3.15) | Toast vàng | Dòng chính "Đã rời tháp", dưới đó tổng thưởng đã nhận trong lượt vào, mỗi loại một dòng phụ: "+{mithril} Mithril", "+{gold} vàng", "+{xp} XP" (tối đa 3 dòng phụ) |
| ALR-23 \[MVP] | Hero đang ở Hazard Trial và Fortress mất máu | Toast cam | "Thành đang bị tấn công", tối đa 1 lần mỗi hazard_fortress_alert_cooldown (10 s) |
| ALR-24 \[MVP] | Hạ boss ngoài map được cộng 1 lượt sửa thành (mục 3.6.1) | Toast vàng | "Sửa khẩn cấp +1 ({value}/{max})"; nút tròn sửa thành lóe sáng 0,3 s |
| ALR-25 \[MVP] | Bấm nút wave kế tiếp (HUD-32) | Toast vàng | "Wave kế tiếp đã được gọi" |
| ALR-26 | Bấm đổi vũ khí khi đang hồi chiêu (INP-11) | Toast cam | "Đổi vũ khí đang hồi", dòng phụ "Chờ hết 30 giây hồi chiêu". Người làm có thể bỏ toast này nếu chỉ rung ô F là đủ |

| **ID** | **Luật** |
| --- | --- |
| ALR-13 | Tối đa **1 banner** và **3 toast**. Cột toast xếp dọc từ đáy lên, các toast cách nhau 12 px và không bao giờ đè nhau; toast mới trượt vào từ phải, toast cũ nhất bị đẩy ra khi vượt 3. Hàng chờ xếp theo tier (cam trước vàng) rồi thời gian. Banner chen được toast |
| ALR-14 | Cùng loại không hiện lại trong 5 s (trừ số đếm từ T-10 và ALR-23 theo nhịp riêng) |
| ALR-15 | Hiển thị và thời gian sống theo **thời gian thực** |
| ALR-16 | Không che arena giữa màn hình và nút kỹ năng. \[Should] Toast tắt được trong Settings (tab Gameplay), MVP luôn bật. **Banner không tắt được** |
| ALR-21 | Mỗi toast cùng một kiểu hộp: nền tối, viền 3 px, bo góc 8, dấu màu bên trái theo tier kèm biểu tượng (tam giác "!" cho cam, vòng tròn "i" cho vàng, UI-05), một dòng chính ngắn và một dòng phụ khi cần (giá, số giây, gợi ý); riêng toast rời Hazard Trial có tối đa 3 dòng phụ (ALR-22), một cỡ chữ. Không dùng câu có dấu chấm câu trong cảnh báo, trừ chữ đã chốt ở bảng trên. Banner rộng tối đa 611 px (khung 1920), dài hơn thì xuống dòng |

**Đã bỏ hoặc thay bằng hiệu ứng trên HUD:** lên cấp (vòng XP neon và "LV UP", HUD-26), wave tới có boss (icon đầu lâu đỏ, HUD-30), trạm hồi cạn và trạm hồi sắp cạn (billboard, HUD-37), lộ lõi boss (FBK-07), hết giờ chuẩn bị (hộp xác nhận vẫn tự đóng theo SCR-24), tự hạ tốc độ (vẫn tự hạ, TIME), gợi ý "bấm E để vào" của cổng Hazard (billboard), toast kết quả thắng hay thua Hazard (thay bằng ALR-22), hoàn tác bán, Fortress và chỉ huy nguy cấp (viền thanh HP, HUD-27).

## 4.4 Phản hồi và hiệu ứng

| **ID** | **Đặc tả** |
| --- | --- |
| FBK-01 | Số sát thương nổi: trắng (thường), xám kèm "RESIST", "IMMUNE", đỏ (chỉ huy nhận), xanh lục (hồi). Lệch ngẫu nhiên ±0.3 m |
| FBK-02 | Gộp số sát thương của tower lên cùng mục tiêu trong 0.2 s. Tối đa 60 số nổi (pool). \[Should] Có thể tắt (SET-03), MVP luôn bật |
| FBK-03 | Rung màn hình cho: chỉ huy trúng đòn nặng, Stomp, Fortress nhận sát thương lớn, Cuồng nộ boss. Biên độ có trần. Giảm hoặc tắt được (ACC-05) |
| FBK-04 | Flash trắng 0.1 s khi chỉ huy trúng đòn, bỏ nếu "Giảm nhấp nháy" |
| FBK-05 | **Không dùng hit stop toàn cục**. Cảm giác va chạm bằng đóng băng animation riêng thực thể 0.05 s, chớp trắng shader và âm thanh. Dừng trận trong intro boss không phải hit stop (mục 3.8) |
| FBK-06 | Telegraph Stomp (đặt ở điểm chùy nện, BOSS-45; mỗi nhát của Stomp x3 một vòng), Shell \[Should]: vòng đỏ viền đậm có họa tiết (không chỉ màu), chiếu sát mặt đất (quân và công trình đứng trên vòng), không che đè lên tường hay chỉ huy. Telegraph phải nổi hơn nền đỏ của thời tiết Trăng máu (mục 3.16) |
| FBK-07 | Boss chuyển pha: hơi nước, giáp bay, lõi sáng, giảm nhạc 0.5 s. Không còn banner hay toast "Lộ lõi" |
| FBK-08 | Tower bị phá: khói, mảnh vỡ, đống đổ nát. Xây xong: hiệu ứng dựng 0.5 s |
| FBK-09 | Giới hạn hạt theo preset (Thấp 500, Trung bình 1500, Cao 3000), gồm cả hạt thời tiết (SET-07). Vượt thì bỏ hiệu ứng thứ yếu trước, không bỏ telegraph |
| FBK-10 | Slow motion 0.2x cuối run là hiệu ứng thời gian thực trên hoạt cảnh, sau khi RunState đóng băng |
| FBK-11 \[MVP] | Cuồng nộ boss: lõi đỏ phát sáng, hơi nước, giảm nhạc 0.5 s, rung màn hình theo ACC-05, viền thanh máu boss đỏ thẫm neon (HUD-36) |
| FBK-12 \[MVP] | Trạm hồi phục: thanh giữ E chạy dưới chữ của billboard (HUD-37), tia sáng từ trạm sang chỉ huy khi đang hồi, số nổi xanh lục (FBK-01) gộp 0.5 s, trạm cạn: khói và hiệu ứng như FBK-08. Giảm nhấp nháy theo ACC-06 |
| FBK-13 \[MVP] | Hiệu ứng vũ khí: mỗi vũ khí có VFX riêng trên lưỡi kiếm; Frost hiện lớp băng trên quân bị chậm, Chain Lightning vẽ tia giữa các mục tiêu, Burn hiện lửa trên quân đang cháy, Rampage đổi ánh kiếm theo bậc máu kèm biểu tượng (UI-05), Swift có vệt chém nhanh. Giảm nhấp nháy theo ACC-06 |
| FBK-14 \[MVP] | Quân mới: Assassin vẽ ở độ mờ stealth_opacity qua material (không hardcode, EN-20); Knight bất tử có lớp giáp sáng; Undead chờ hồi sinh có hiệu ứng xương; Suicide Squad có telegraph trước nổ (FBK-06) |
| FBK-15 \[MVP] | **Số nổi last-hit của Hero.** Khi đòn kết liễu đến từ Hero (mục 3.9), số nổi vàng và XP dùng kiểu đặc biệt (cỡ lớn hơn, màu và viền riêng, kèm icon) để người chơi nhận ra khác với phần vàng nhận khi trụ kết liễu. Kiểu đặt trong theme, màu ghi vào `art/palette.md` |
| FBK-16 \[MVP] | **Viền quân tồn đọng.** Khi wave mới spawn mà quân của wave cũ còn sống, quân cũ có viền theo độ cũ so với wave mới nhất: vàng khi cũ hơn một wave, cam khi cũ hơn hai wave, đỏ khi cũ hơn ba wave trở lên (mục 3.3). Viền chỉ dùng cho việc này. Màu đặt trong `art/materials/` và ghi vào `art/palette.md`. Nhìn rõ ở cả camera góc trên xuống và góc nhìn thứ ba |
| FBK-17 \[MVP] | **Dấu hiệu quân mang thẻ nguyền rủa** (mục 3.7): hào quang dưới chân hoặc icon trên đầu theo màu thẻ nguyền rủa, không dùng viền; vẫn phân biệt được khi quân đó đang bị viền tồn đọng (FBK-16). Giữ từ 50 fps trở lên với 70 quân (UI-06) |
| FBK-18 \[MVP] | **Số đỏ nổi "-1 Mithril"** khi sửa thành (HUD-29, PNL-18) và sửa vũ khí (PNL-21): căn giữa nút vừa bấm, bay lên khoảng 46 px trong 0,9 s rồi mờ dần, thời gian thực |

## 4.5 Âm thanh

| **Bus** | **Nội dung** | **Mặc định** |
| --- | --- | --- |
| Master | Tổng | 80% |
| Music | Nhạc nền | 60% |
| SFX | Tiếng gameplay, âm nền thời tiết | 80% |
| UI | Nhấp nút, cảnh báo | 70% |

| **Lúc** | **Nhạc** |
| --- | --- |
| MainMenu, MetaShop | Vòng lặp nhạc menu |
| Trong trận (đếm ngược trước wave 1, wave thường, PREP có điều kiện) | MVP: một vòng lặp nhạc chiến đấu chạy liên tục, không đổi nhạc khi PREP bắt đầu hay kết thúc. \[Should] Nhạc theo lớp: thêm lớp khi enemies_alive vượt 20 và 45 |
| Wave boss | Nhạc boss riêng từ lúc boss xuất hiện tới khi boss chết, rồi crossfade về nhạc chiến đấu. \[Should] Pha lõi thêm lớp, T-30 tăng tempo |
| HAZARD_TRIAL | Dùng nhạc chiến đấu (nhạc boss nếu nhóm có boss) |
| Màn thắng (SCR-23) | Sting chiến thắng riêng, rồi nhạc chiến đấu khi panel đóng và trận sang endless |
| RunEnd | Sting thua rồi nhạc nền lặng. RunEnd endless dùng sting riêng nhẹ hơn |

| **ID** | **Đặc tả** |
| --- | --- |
| AUD-01 | Khi tua x2, x3: **không đổi tốc độ và pitch** của nhạc và SFX. Nhạc không bị ảnh hưởng bởi time_scale |
| AUD-02 | Tối đa 32 SFX, tối đa 4 lần phát cùng một âm. Ưu tiên T1 > chỉ huy > boss > tower > quân. T1 không bao giờ bị loại. Âm nền thời tiết không tính vào 32 SFX |
| AUD-03 | Cùng một âm không phát quá một lần trong 50 ms (80 ms ở x3) |
| AUD-04 | **\[Should]** Panning theo vị trí trên màn hình, giảm âm theo khoảng cách tới tâm camera. Ngoài màn hình giảm 50%. MVP: phát stereo, không định vị |
| AUD-05 \[Should] | Ducking: T1 hạ Music 6 dB trong 1.5 s (cần để T1 "không bị nhạc lấn", mục 4.3). MVP: không ducking, âm T1 đặt to hơn nhạc nền |
| AUD-06 | Crossfade nhạc 1.5 s (thời gian thực). Pause: nhạc giảm 50%, SFX gameplay dừng, SFX UI chạy. **\[Should]** Thêm lọc thông thấp cho nhạc khi Pause |
| AUD-07 | Âm báo quan trọng có kiểu riêng phân biệt: Stomp wind-up, Shell rơi \[Should], Cuồng nộ boss, boss xuất hiện (dải giới thiệu), lên cấp, thẻ thưởng xuất hiện, rút bộ bài wave, wave mới bắt đầu, tower bị phá, bắt đầu hồi ở Trạm hồi phục (nhịp nhẹ) và trạm cạn, Fortress trúng đòn nặng |
| AUD-08 | Mất focus: tắt tiếng Master (tùy chọn, mặc định bật). Lấy lại focus fade-in 0.5 s |
| AUD-09 | Nhạc .ogg (stream), SFX ngắn .wav (preload). Chuẩn hóa -14 LUFS (nhạc), -12 (SFX) |
| AUD-10 | Không lồng tiếng ở MVP |
| AUD-11 \[MVP] | **Âm nền thời tiết** (mục 3.16), vòng lặp trên bus SFX: Mưa (mưa lặp, sấm xa ngẫu nhiên), Sương mù (gió nhẹ, im ắng), Bão cát (gió rít mạnh), Trăng máu (chuông ngân chậm). Đổi thời tiết thì crossfade cùng nhịp chuyển dần của hình. Tắt trong phòng Hazard Trial; map chính giữ thời tiết khi Hero ở Hazard. Âm lấy từ nguồn CC BY phải ghi vào `audio/CREDITS.md` và màn Credits |

## 4.6 Settings

Lưu trong user://settings.cfg, tách khỏi save. Áp dụng ngay, riêng Video cần xác nhận.

| **Tab** | **Mục** |
| --- | --- |
| Gameplay \[Should] | Tự pause khi mất focus (mặc định bật), khóa con trỏ, hiển thị số sát thương, bật/tắt toast, Xem lại hướng dẫn, Ngôn ngữ. MVP: các giá trị này cố định theo mặc định, chưa có tab. \[Should] Tốc độ dịch camera, edge-pan, look-ahead (CAM-15) |
| Điều khiển \[Should] | Bảng phím chỉ đọc (gồm F đổi vũ khí, phím vòng chọn tại slot, R sửa thành, V panel Nhân vật, Alt con trỏ). Rebind toàn bộ, Khôi phục mặc định (INP-05) |
| Âm thanh | Master, Music, SFX, UI, tắt tiếng khi mất focus |
| Đồ họa | Chế độ cửa sổ, độ phân giải, VSync, giới hạn FPS (60, 120, không), preset chất lượng, chất lượng bóng, giới hạn hạt, kiểu xuyên thấu. \[Should] UI scale 80-150% |
| Tiếp cận | Mục 5.2 |
| Dữ liệu \[Should] | Mở thư mục save, Xóa tiến trình (SAV-16), Xuất log lỗi |
| Tài khoản | Đăng nhập, đăng xuất, đồng bộ ngay, trạng thái đồng bộ, tên hiển thị (mục 3.13) |

| **ID** | **Luật** |
| --- | --- |
| SET-01 | Đổi độ phân giải hoặc chế độ cửa sổ: “Giữ thiết lập hiển thị mới?” kèm dòng đếm giây và thanh thời gian giảm trong 10 giây thực. Không xác nhận thì hoàn về cũ |
| SET-02 | Preset chỉ là bộ giá trị. Đổi từng mục thì thành "Tùy chỉnh". Mặc định theo GPU (không phát hiện được thì Trung bình) |
| SET-03 | Tắt số sát thương chỉ ẩn số của tower và quân, **không** ẩn sát thương chỉ huy nhận và số nổi last-hit của Hero (FBK-15) |
| SET-04 | settings.cfg hỏng: dùng mặc định, không ảnh hưởng save, giữ tệp hỏng .corrupt |
| SET-05 | Mở Settings từ Pause: Run vẫn đóng băng. \[Should] Đổi ngôn ngữ áp dụng ngay |
| SET-06 | Lưu khi **thoát màn Settings**, không lưu từng thay đổi |
| SET-07 \[MVP] | **Thời tiết theo giới hạn hạt.** Số hạt thời tiết (mưa, bụi) và số lớp sương mù theo mục giới hạn hạt của tab Đồ họa (FBK-09); preset thấp vẫn phải nhận ra được kiểu thời tiết (mục 3.16) |

## 4.7 Hướng dẫn (tutorial)

Tutorial **chạy một lần theo tài khoản**: chạy ở run có start_wave = 1 khi profile.flags.tutorial_done = false. Phần lõi là hướng dẫn xây **hai trụ đầu** (một Tháp cung, một Tháp pháo) miễn phí ở hai slot mặc định trong dữ liệu (starter_arrow_slot là ô G_3_4 của grid arena, starter_cannon_slot là W2). Xây xong cả hai thì ghi tutorial_done = true vào profile, ghi save (SAV-20) và đồng bộ theo tài khoản (ACCT-04); các run sau game tự xây hai trụ này ở cùng chỗ khi bắt đầu run (mục 3.2.1). Gợi ý ngữ cảnh khác trong wave 1-3 mỗi gợi ý hiện một lần trong run đó. Mọi gợi ý viết dạng mục tiêu (TUT-20). **MVP có TUT-01, TUT-03, TUT-14, TUT-18, TUT-20**; TUT-04, TUT-05, TUT-06, TUT-07, TUT-12, TUT-13, TUT-19 là \[Should]. Mô tả kỹ năng xem ở tab Kỹ năng của panel Nhân vật (PNL-22), không làm bằng hệ tutorial.

| **ID** | **Wave / Lúc** | **Gợi ý (tiêu đề / các bước)** | **Điều kiện qua bước** |
| --- | --- | --- | --- |
| TUT-01 | Đầu run, trước wave 1 | "Xây Tháp cung đầu tiên" / "Tới ô sáng trên mặt đất và giữ phím vòng chọn" / "Hoặc bấm Tab sang Chỉ huy rồi click ô sáng" / "Chọn Tháp cung (miễn phí)" | Xây Tháp cung ở starter_arrow_slot (BLD-11) |
| TUT-14 | Trước wave 1, sau TUT-01 | "Xây Tháp pháo trên tường" / "Chọn slot sáng trên tường thành" / "Chọn Tháp pháo (miễn phí)" | Xây Tháp pháo ở starter_cannon_slot (BLD-11) |
| TUT-03 | Wave 1, khi quân đầu tiên spawn | "Tự tay hạ quân" / "WASD di chuyển, chuột trái đánh, Space né" / "Hero kết liễu nhận đủ vàng, trụ kết liễu chỉ nhận một phần" | Hero kết liễu 1 quân |
| TUT-04 \[Should] | Wave 2 | "Đổi sang Chỉ huy" / "Bấm Tab để chuyển sang Commander" | Chuyển được |
| TUT-05 \[Should] | Wave 2, ở Commander | "Chỉnh mục tiêu ưu tiên" / "Click một tower" / "Bấm nút ưu tiên mục tiêu ở đáy panel" | Đổi được |
| TUT-06 \[Should] | Wave 3, khi Fortress bị thương và có Mithril | "Sửa thành" / "Đứng gần thành hoặc ở Chỉ huy" / "Bấm R khi còn lượt sửa và có Mithril" | Không bắt buộc |
| TUT-19 \[Should] | Wave 2, khi Hero ở Frontline lần đầu tới gần cổng Hazard | "Vào Hazard Trial" / "Bấm E tại cổng để vào phòng thử thách" / "Diệt quân trong phòng nhận vàng, XP nhân hệ số của wave" / "Mỗi wave vào được một lần" | Vào phòng hoặc bỏ qua |
| TUT-07 \[Should] | Wave 4, khi icon đầu lâu đỏ hiện | Giới thiệu boss: pha giáp, miễn nhiễm (dưới thanh máu boss), đồng hồ Cuồng nộ, vũ khí sẽ rơi | Xem ít nhất 2 s |
| TUT-13 \[Should] | Wave 3, khi đã có Trạm hồi phục và HP chỉ huy dưới 50% | "Hồi máu ở trạm" / "Đứng cạnh Trạm hồi phục, đứng yên" / "Giữ E để hồi máu" | Hồi được ít nhất 1 lần |

| **ID** | **Luật** |
| --- | --- |
| TUT-08 | Nút **Bỏ qua** luôn có. Bỏ qua khi chưa xây xong hai trụ thì game tự xây ngay những trụ còn thiếu ở slot mặc định (như run sau), ghi tutorial_done = true |
| TUT-09 | Gợi ý không chặn gameplay, trừ việc giữ đếm ngược trước wave 1 cho tới khi xây xong hai trụ (TUT-18). TUT-01 chờ tối đa 30 s rồi nhắc lại |
| TUT-10 | Thoát giữa chừng trước khi xây xong hai trụ: tutorial_done vẫn false, run sau chạy lại tutorial. Sau khi đã xong: gợi ý còn lại không tự hiện ở run sau. Có "Xem lại hướng dẫn" ở Settings (tab Gameplay \[Should]), chỉ hiện lại gợi ý, không đặt lại tutorial_done |
| TUT-11 | Tutorial không đổi kịch bản wave hay chỉ số. Hai trụ xây theo tutorial giống hệt trụ có sẵn: cấp 1, invested_gold = 0, khóa bán tới wave starter_sell_unlock_wave (3) (SELL-09), không có Thu hồi |
| TUT-12 \[Should] | Gợi ý Aura Tiền tuyến ở wave 3 ("Đứng gần tower khi đang chiến đấu để tăng sát thương cho chúng") |
| TUT-17 | Tài khoản đã có tutorial_done = true đăng nhập trên máy mới: sau khi đồng bộ (ACCT-05), run kế tiếp có trụ có sẵn, không chạy tutorial. Run đang chơi lúc đăng nhập không đổi |
| TUT-18 \[MVP] | **Đếm ngược trước wave 1 trong run tutorial.** Khi tutorial chạy, đồng hồ opening_countdown (30 s, mục 3.3) chưa chạy cho tới khi xây xong cả hai trụ (hoặc bấm Bỏ qua); nút wave kế tiếp xám kèm lý do "Làm theo hướng dẫn" trong lúc đó (HUD-32). Xây xong cả hai thì ghi tutorial_done = true ngay, đồng hồ bắt đầu chạy và nút wave kế tiếp dùng được để vào sớm |
| TUT-20 \[MVP] | **Dạng gợi ý.** Khối gợi ý 553×300 ở (3, 336), nền tối, viền trái vàng. Viết dạng mục tiêu: dòng tiêu đề là mục tiêu, in đậm; bên dưới là các bước. Mỗi bước đứng sau một icon gồm hai hình vuông lồng nhau (một để thẳng, một xoay 45°), không dùng gạch đầu dòng bằng ký tự. Cỡ chữ đủ dễ đọc (khởi điểm tiêu đề 32, bước 25 ở 1920x1080). Chữ qua tr() |
# 5. YÊU CẦU PHI CHỨC NĂNG

## 5.1 Hiệu năng và nghiệm thu kỹ thuật

| **ID** | **Chỉ tiêu** | **Điều kiện đo** |
| --- | --- | --- |
| ACP-01 | **60 FPS** ổn định (percentile 1% không dưới 45) | 70 quân, 6 tower, 200 projectile, x1, preset Trung bình, máy yếu nhất của nhóm (ghi rõ cấu hình). Đo riêng chi phí quét mục tiêu của 6 tower, mục tiêu dưới 1 ms/frame (TWR-15) |
| ACP-02 | Không dưới 30 FPS quá 3 s ở x3, nếu có thì tự hạ x2 | Cùng điều kiện |
| ACP-03 | RunLoading dưới 5 s | SSD, lần đầu và lần sau |
| ACP-04 | Bộ nhớ khoảng 1.5 GB cho toàn game | Sau 30 phút chơi liên tục |
| ACP-05 | Không rò rỉ: sau 10 run liên tiếp, node và bộ nhớ không tăng quá 5% | Performance monitors |
| ACP-06 | Ghi save dưới 50 ms | SAV-20 |
| ACP-07 | UI tối đa 10% thời gian frame | UI-06 |
| ACP-08 | Đồng bộ cloud và tải bảng xếp hạng chạy bất đồng bộ, không làm percentile 1% FPS thấp hơn ACP-01, không chặn UI quá 100 ms; mất mạng không làm chậm RunEnd hay shop | Mạng chậm 1 s và mất mạng, ở MainMenu, RunEnd, MetaShop |
| ACP-09 | **Hiệu ứng mới của v3.0 giữ từ 50 FPS trở lên** trên cả bản PC và bản web: thời tiết đang bật (hạt, sương, lớp phủ, mục 3.16), viền quân tồn đọng và dấu hiệu quân mang thẻ nguyền rủa trên tới 70 quân (mục 3.3, 3.7), luồng lật và bay của bộ bài wave, ba lá thẻ thưởng và thẻ vũ khí rơi từ boss (mục 4.1), dải tên boss (mục 3.8) | 70 quân, thời tiết nặng nhất (theo giới hạn hạt của preset), máy yếu nhất của nhóm; bản web đo trên trình duyệt chính của nhóm |
| ACP-10 | **Shader chạy đúng trên bản web.** Không dùng `instance uniform` trong shader (bản web đọc ra 0); tham số riêng từng đối tượng truyền qua material riêng hoặc uniform thường. Áp cho shader viền quân, hào quang thẻ nguyền rủa, thẻ bài, thời tiết | Bản web, so ảnh với bản PC |

**Biện pháp hiệu năng:** giới hạn ~70 quân, cập nhật path theo timer 0.3 s, tower quét theo scan_interval, object pool cho projectile, số nổi, thanh máu. Nếu ACP-01 không đạt, giảm giới hạn thanh máu (40) và số nổi (60) trước khi đụng tới logic. Nếu ACP-09 không đạt, giảm số hạt và số lớp sương của thời tiết theo giới hạn hạt trong tab Đồ họa trước, rồi mới bỏ hiệu ứng phụ (lấp lánh của đốm sáng, blur của dải tên boss).

## 5.2 Khả năng tiếp cận

| **ID** | **Đặc tả** |
| --- | --- |
| ACC-01 | **\[Should]** Mù màu: ba preset (Deuteranopia, Protanopia, Tritanopia) cho HUD và telegraph. **MVP:** chỉ cần thỏa UI-05, tức thông tin quan trọng luôn có kênh thứ hai ngoài màu (biểu tượng, họa tiết, chữ) |
| ACC-02 | \[Should] UI scale 80-150%. MVP: chữ tối thiểu 14 px ở 1080p |
| ACC-03 | **\[Should]** Độ tương phản cao cho telegraph và viền công trình (tùy chọn) |
| ACC-04 | Tùy chọn giữ-hoặc-bật cho Shift và các phím giữ |
| ACC-05 | Giảm rung màn hình: Bình thường, Giảm 50%, Tắt |
| ACC-06 | Giảm nhấp nháy: tắt flash trắng, viền cảnh báo tĩnh, không nhấp nháy quá 3 lần/giây. Giới hạn 3 lần/giây áp dụng cho mọi hiệu ứng nhấp nháy ngay cả khi tùy chọn đang tắt |
| ACC-08 | Chơi được chỉ bằng chuột và phím bên trái bàn phím, không yêu cầu hai phím xa nhau cùng lúc |
| ACC-09 | Không có thông tin quan trọng nào chỉ truyền bằng âm thanh. MVP: tiếng Stomp chuẩn bị nện đất có telegraph vòng đỏ kèm họa tiết và thanh đếm wind-up 1.0 s (UI-05); banner ở T-30 và T-0 kèm hiệu ứng cuồng nộ (ALR-03, ALR-04, ENR-05); còi T1 có chỉ báo thị giác tương ứng, gồm viền đỏ phập phồng của thanh HP chỉ huy và thanh HP Thành (HUD-27). Âm thời tiết (mưa, gió, chuông) đi kèm hình thời tiết nhìn thấy được (mục 3.16). \[Should] Tùy chọn Settings "Chỉ báo thị giác thay âm thanh" thêm biểu tượng hướng và viền màn hình theo loại sự kiện |
| ACC-10 | **Hồi chiêu trên HUD kèm số.** Hồi chiêu skill chủ động, đổi vũ khí (ô F) và sửa thành (nút tròn sửa khẩn cấp) hiện lớp tối hình quạt kèm số giây (mục 4.1). Ngoại lệ có chủ đích, không hiện số: cửa sổ Thu hồi (lớp phủ quét trong vòng chọn, vạch dưới nút trong panel Tháp, mục 3.6.4), nhịp báo wave sắp ra (khối số wave nháy, mục 3.3) và độ bền vũ khí trên ô F (viền progress; số độ bền nằm trong panel vũ khí). HUD không có đồng hồ đếm ngược tới wave kế. F1 ẩn toàn bộ HUD |

## 5.3 Ngôn ngữ

| **ID** | **Đặc tả** |
| --- | --- |
| LOC-01 | **Tiếng Việt** (MVP, ngôn ngữ duy nhất khi phát hành). **\[Should]** Tiếng Anh (mặc định nếu OS không phải vi). CSV, khóa theo ngữ cảnh (hud.wave, shop.fort_hp.desc), không dùng câu tiếng Anh làm khóa. Cột tiếng Anh có thể để trống ở MVP. Kiến trúc tr() và CSV theo khóa vẫn là MVP để thêm ngôn ngữ sau không phải sửa code |
| LOC-02 | **Font hỗ trợ đầy đủ dấu tiếng Việt** (ằ, ẫ, ộ, ữ, đ), kiểm tra cả in đậm. Chốt font ở tuần 1 |
| LOC-03 | Chừa 40% dư chiều rộng, dùng autowrap và clip_text, không cắt giữa từ |
| LOC-04 | Số, thời gian, đơn vị định dạng độc lập ngôn ngữ (dấu chấm thập phân, mm:ss) |
| LOC-05 | Chuỗi tham số dùng chỗ giữ chỗ có tên ({gold}, {tower}), không nối chuỗi |
| LOC-06 | **\[Should]** Kiểm thử bằng pseudo-localization |

## 5.4 Độ tin cậy và toàn vẹn dữ liệu

- Ghi save atomic và có bản sao lưu (mục 3.12). Không có trạng thái mà cả ba tệp đều không đọc được (SAV-13).
- Mất mạng, hết hạn phiên hay máy chủ lỗi không làm mất tiến trình cục bộ và không chặn lối chơi (ACCT-07, ACCT-12). Bản cục bộ luôn được ghi trước khi gửi lên cloud.
- Mọi giao dịch (xây, nâng, bán, Thu hồi, dọn đổ nát, sửa thành, sửa vũ khí, đổi vũ khí, mua) nguyên tử (BLD-12, GLD-01, MTH-11, SHP-05; mục 3.6.4, 3.6.1, 3.5.13). Giao dịch làm trong combat kiểm lại điều kiện ở lúc xác nhận (vàng, Mithril, ô grid còn trống quân, trụ chưa được dùng), không dựa vào trạng thái lúc mở panel hay vòng chọn.
- Sự kiện thua và thưởng xử lý đúng một lần (is_dead, boss_enraged, END-01). Thưởng PREP cộng một lần mỗi lần PREP bắt đầu; Mithril, vàng, XP của một quân cộng một lần khi quân chết (mục 3.3, 3.9).
- Kết quả sinh wave xác định theo run_seed và wave_index, gồm lối spawn của wave, thẻ nguyền rủa và hệ số thưởng Hazard Trial của wave.
- Không có tình huống bế tắc: quân lẻ có FRENZY, boss luôn hạ được (kiếm gây ≥ 60%, ENR-06), kẹt có thang xử lý (không xóa quân ngay), giới hạn cứng 300 s tính riêng cho từng wave từ lần spawn cuối của wave đó; wave boss luôn kết thúc nhịp bằng PREP 30 s sau khi boss chết và map sạch (mục 3.3). \[Should] Thêm watchdog cấp wave.

## 5.5 Khả năng bảo trì và kiểm thử

- Toàn bộ chỉ số nằm trong Resource hoặc CSV (GameConfig, CharacterStats, TowerData, EnemyData, BossData, ScaleConfig, WaveTable, WaveScript, WaveRewardTable, WeaponData, WaveModifierData, WeatherData, StartPack, ShopItem). Số liệu cân bằng sinh từ `balance/balance.xlsx` bằng một lệnh, có runner kiểm config (mục 6.10).
- Autoload EventBus cho tín hiệu chung. Mỗi người sở hữu scene riêng.
- Ghi log cho các sự kiện bất thường (kẹt, hủy quân, quân bị cull, giá trị vô lý, số quân tồn đọng vượt trần max_alive).
- Seed cố định cho phép tái hiện lỗi wave.

# 6. YÊU CẦU DỮ LIỆU

## 6.1 Nguyên tắc sở hữu dữ liệu

| **ID** | **Nguyên tắc** |
| --- | --- |
| DAT-01 | Mỗi tham số có đúng một Resource sở hữu. Hệ thống khác đọc qua tham chiếu, không chép giá trị. Số liệu ghi ở nhiều mục của SRS (ví dụ 12 slot Fortress ở 3.6.1 và 3.7.4) thì mục thứ hai chỉ trỏ về tên biến |
| DAT-02 | Quy tắc chọn chỗ: (1) mô tả một thực thể hoặc một loại thực thể thì thuộc Resource của thực thể đó. (2) Luật toàn cục dùng chung nhiều hệ thống, hoặc số chỉnh nhịp game thì thuộc GameConfig. (3) Bảng, công thức theo wave, mốc, cấp thì thuộc ScaleConfig, WaveTable, StartPack, ShopItem |
| DAT-03 | Resource chỉ đọc khi chạy. Giá trị đã cộng meta (max HP Fortress, max HP chỉ huy, mức hồi sửa thành, gold_pct_meta, tỉ lệ hoàn khi bán) được tính một lần ở RunLoading và lưu vào RunConfig, không ghi ngược vào Resource (APL-01, APL-02) |
| DAT-04 | Tham số dạng tỷ lệ (*_pct, *_ratio) lưu trong khoảng 0.0 đến 1.0 (60% ghi 0.6). Mục tiêu đơn vị: mét, giây game time. Giá trị thời gian thực ghi rõ trong ghi chú |
| DAT-05 | Cùng một khái niệm không được dùng một tên cho nhiều giá trị. Biến cấu hình (Resource) và biến trạng thái (RunState) phải khác tên |
| DAT-06 | Nguồn chuẩn của giá trị: bảng ở các mục 3.5.1, 3.6.1, 3.6.2 (GridData), 3.6.3, 3.7.1, 3.7.5 (gồm WaveModifierData), 3.7.6, 3.8.2, 3.10.1, 3.11.1, 3.16 (WeatherData) cho Resource tương ứng, mục 6.3 cho GameConfig. Mục 6.4 đến 6.7 là bản tra cứu nơi lưu. Hai nơi lệch nhau thì sửa theo nguồn chuẩn và ghi vào Phụ lục D. **Từ v2.0, với số liệu cân bằng (mục 6.10) nguồn chuẩn là bảng cân bằng**; số trong SRS chỉ là khởi điểm |
| DAT-07 | File `.tres` do công cụ dịch sinh ra không sửa tay (BAL-03). Muốn đổi số thì sửa bảng rồi chạy lại công cụ. Tham số không thuộc bảng (luật GameConfig, thời gian UI, camera...) vẫn sửa tay như cũ |

## 6.2 Danh mục Resource

| **Resource** | **Sở hữu** | **Mục tham chiếu** | **Vai phụ trách** |
| --- | --- | --- | --- |
| GameConfig | Luật toàn cục, nhịp game, kinh tế, giới hạn hiệu năng, chống kẹt | 6.3 | Chia theo nhóm, mỗi nhóm một vai |
| CharacterStats | Mọi chỉ số riêng của chỉ huy. Sinh từ bảng cân bằng (v2.0) | 3.5.1, 6.4 | Player & Combat |
| FortressStats | Mọi chỉ số riêng của Fortress | 3.6.1, 6.5 | Tower & Build |
| GridData | Bố cục ô grid của một level: gốc, số cột, hàng (row_offsets), khoảng cách ô, danh sách ô bỏ trống. Hàm đổi (cột, hàng) sang vị trí và cell_id; hàm thuần kiểm chặn kín đường (GRID-07). Map chính dùng `levels/arena/arena_grid_data.tres` (9 cột × 9 hàng, bỏ 13 ô quanh ReturnZone, còn 68 ô) | 3.6.2 | Level (người làm Level), Tower & Build |
| TowerData | Bốn loại tower (Arrow, Cannon, Barricade, Trạm hồi phục), mỗi loại 36 cấp và 3 scene model theo bậc. Dữ liệu theo cấp sinh từ bảng cân bằng | 3.6.3, 3.6.6, 6.6 | Tower & Build |
| EnemyData | Chỉ số gốc, trait và thưởng gốc theo loại quân (10 loại MVP), Sinh từ bảng cân bằng | 3.7.1, 3.7.8, 3.9.3, 6.6 | Enemy & Wave |
| BossData | Bulwark \[MVP], Skeletal Centipede \[MVP], Barrage \[Should] | 3.8.2, 6.6 | Enemy & Wave |
| ScaleConfig | Công thức scale endless | 3.7.6, 6.6 | Enemy & Wave |
| WaveTable | Trọng số và trần sinh quân (dùng từ wave 31) | 3.7.5, 6.6 | Enemy & Wave |
| WaveScript \[MVP] | Kịch bản wave 1-30: loại quân, số lượng, hộ tống, spawn_duration, hp_mult, dmg_mult, speed_mult mỗi wave. Sinh từ bảng cân bằng | 3.7.5, 3.7.6, 6.10 | Enemy & Wave |
| WaveRewardTable \[MVP] | Thưởng theo wave 1-30: gold_mult, xp_mult. Sinh từ bảng cân bằng. Cột mithril_reward bỏ ở v3.0 (Mithril rơi theo quân, mục 3.9.3) | 3.9, 6.10 | Tower & Build (kinh tế) |
| WeaponData \[MVP] | Kiếm thường và 5 vũ khí: range_mult, model, VFX, hiệu ứng và tham số trong params, gồm max_durability (v3.0, kiếm thường không có). Sinh từ bảng cân bằng | 3.5.13, 6.10 | Player & Combat |
| WaveModifierData \[MVP] | Thẻ nguyền rủa (modifier wave), một tệp `.tres` mỗi thẻ trong `data/waves/`: id, tên, icon thẻ, hệ số tốc độ, hệ số sát thương nhận từ trụ và từ Hero. Sửa tay. Thay WaveModifier \[Should] của v2.0 | 3.7.5, 6.6 | Enemy & Wave |
| WeatherData \[MVP] | Một tệp `.tres` mỗi kiểu thời tiết trong `data/`: id, tên, chỉ số gameplay, tham chiếu hình và âm. Sửa tay | 3.16, 6.6 | Art / Level / Audio (hình, âm), Enemy & Wave và Tower & Build (đọc chỉ số) |
| StartPack \[Should] | Gói xuất phát theo mốc | 3.11.1 | UI/UX & Meta |
| ShopItem | Giá, số cấp, tác dụng mỗi cấp (6 mục MVP, thêm SELL_REFUND ở v3.0), một tệp mỗi mục trong data/config/meta_shop/. Sửa tay | 3.10.1, 6.6 | UI/UX & Meta |
| SkillData \[MVP] | Skill và thẻ stat: id, loại ACTIVE / PASSIVE / STAT, max_level, bảng giá trị theo level, icon, damage_type, tag, trọng số. Bảng giá trị sinh từ bảng cân bằng | 3.5.12, 6.6 | Player & Combat (nội dung), Tower & Build (RewardOfferGenerator) |

## 6.3 GameConfig

**Run và wave**

| **Tham số** | **Giá trị** | **Ghi chú** |
| --- | --- | --- |
| starting_gold | 0 | GLD-06. MVP cố định (v2.0, trước là 150) |
| victory_wave | 30 | END-11. Wave mốc thắng; công thức scale dùng từ victory_wave + 1 (SCL-06) |
| victory_rank_a_time / victory_rank_b_time | 1320 s / 1680 s | SCR-23. Trần run_elapsed của hạng A và B. Giá trị khởi điểm |
| endless_rank_waves | 30, 35, 40, 50, 60 | SCR-21. Wave thấp nhất của A+, S, S+, SS, SSS. Giá trị khởi điểm |
| starter_arrow_slot / starter_cannon_slot | G_3_4 (ô grid hàng giữa của arena, cột hợp lệ gần Fortress nhất, ngoài vùng bỏ trống quanh ReturnZone và vùng cấm quanh boss_melee_point, GRID-08) / W2 | mục 3.2.1, BLD-11. Vị trí mặc định của hai trụ có sẵn; cell_id khai theo GridData của map |
| starter_sell_unlock_wave | 3 | Trụ có sẵn bán được từ lúc wave này bắt đầu spawn (mục 3.6.4). v3.0 đổi mốc từ PREP sang lúc wave bắt đầu |
| max_alive | 70 | WAVE-01. Trần cứng số quân sống trên map chính; quá trần thì quân mới xếp hàng chờ |
| wave_max_enemy_types | 5 | SPN-14. Đếm cả boss |
| opening_countdown | 30 s | Đếm ngược trước wave 1 khi vào trận (PREP mở đầu, không điều kiện, không thưởng PREP). Bấm nút wave kế tiếp để vào sớm (mục 3.3) |
| wave_clock_extra | 30 s | Đồng hồ wave thường = spawn_duration + wave_clock_extra (wave 1-30 khoảng 45 đến 59,5 s), tính từ lúc wave bắt đầu spawn; hết giờ thì wave sau spawn dù quân cũ còn. Từ v3.0 par_time chỉ dùng làm đồng hồ wave (bỏ clear_mult) |
| next_wave_min_age | 30 s | Nút wave kế tiếp hiện sau khi wave thường đã chạy chừng này giây. Wave boss: ẩn suốt wave boss (cả pha hộ tống trước khi boss ra) và khi đang chờ map sạch sau boss, hiện ngay khi PREP sau boss bắt đầu (mục 3.3) |
| wave_warning_window | 5 s | Game time. Khoảng cuối của đồng hồ (đồng hồ wave thường, opening_countdown, post_boss_prep) mà khối số wave nháy mỗi giây một lần. Gọi wave sớm không có nhịp báo |
| post_boss_prep | 30 s | PREP sau boss: bắt đầu khi boss đã chết và map sạch (kể cả quân wave cũ), bảo đảm đủ 30 s, có thưởng PREP; hết giờ thì wave kế spawn. Không có đếm ngược chạy ngay lúc boss chết (mục 3.3) |
| boss_wave_interval* | 5 | BOSS-22: wave boss khi w chia hết cho giá trị này |
| weapon_drop_waves | 5, 10, 15, 20, 25 | WPN-14 |
| straggler_marker_time* / frenzy_time* / wave_hard_cap | 60 / 240 / 300 s | Thang quân lẻ, tính riêng cho từng wave từ lần spawn cuối của wave đó (giá trị ở nhóm Quân và aggro, Chống kẹt) |

*Viền quân tồn đọng (mục 3.3) chia theo độ cũ của wave: cũ hơn 1 wave, 2 wave, từ 3 wave trở lên. Ngưỡng là quy tắc cố định; màu đặt trong `art/materials/` và ghi ở `art/palette.md`, không thuộc GameConfig.*

**Hazard Trial (v3.0)**

| **Tham số** | **Giá trị** | **Ghi chú** |
| --- | --- | --- |
| hazard_mult_min / hazard_mult_max | 2 / 5 | Hệ số thưởng của wave, rút một số nguyên trong khoảng này lúc wave bắt đầu theo RNG của wave. Nhân vàng, XP và tỉ lệ rơi Mithril của quân thường trong phòng (mục 3.15) |
| hazard_group_min / hazard_group_max | 5 / 10 | Số quân của nhóm: hệ số min cho group_min, hệ số max cho group_max, tăng đều ở giữa (làm tròn gần nhất). Wave boss: boss của wave cộng (N − 1) quân thường |
| hazard_hp_mult_step | 0.5 | Máu quân trong phòng nhân 1 + hazard_hp_mult_step × (hệ số − 1): x2 là 1.5 lần, x5 là 3 lần |
| hazard_damage_mult_step | 0.15 | Sát thương quân trong phòng nhân 1 + hazard_damage_mult_step × (hệ số − 1): x2 là 1.15 lần, x5 là 1.6 lần. Giá trị khởi điểm, chỉnh khi chơi thử (HZT-22) |
| hazard_hp_penalty_pct | 0.30 | Phạt máu bên ngoài khi chết hoặc rời phòng: trừ (làm tròn xuống) tỉ lệ này của tổng sát thương bản sao đã nhận trong lượt vào; máu bên ngoài tối thiểu 1 |
| hazard_fortress_alert_cooldown | 10 s | Game time. Toast cam "Thành đang bị tấn công" khi chỉ huy ở trong phòng, tối đa một lần mỗi khoảng này |

**Kinh tế**

| **Tham số** | **Giá trị** | **Ghi chú** |
| --- | --- | --- |
| tower_last_hit_gold_pct | 0.35 | Vàng của quân khi đòn kết liễu đến từ trụ, Barricade hoặc nguồn khác không phải Hero (khoảng 30-40%, chỉnh khi cân bằng). Hero kết liễu (kiếm, skill, sát thương theo thời gian của Hero) nhận đủ 100% (mục 3.9.1). Thay frontline_gold_mult |
| gold_reward_growth_per_wave* | 0.04 | RWD-07, dùng cho cả boss_gold từ wave 31; wave 1-30 dùng gold_mult(w) của WaveRewardTable |
| boss_gold_base* | 100 |  |
| boss_prestige | 15 |  |
| wave_prestige_base* / wave_prestige_step* | 2 / 5 | wave_prestige(w) = base + floor(w / step). Từ v3.0 chỉ cộng khi PREP bắt đầu, cho wave cao nhất vừa clear (mục 3.3) |
| conversion_rate | 0.30 |  |
| sell_refund_pct | 0.90 | Tỉ lệ hoàn khi Bán, trên tổng vàng đã bỏ vào trụ. Cộng thêm từ mục shop SELL_REFUND (mục 3.10.1). v2.0 là 0.60 |
| sell_refund_cap | 0.95 | Trần tỉ lệ hoàn khi Bán sau khi cộng meta; Bán luôn mất ít nhất 5%. Không áp cho Thu hồi (100%) |
| boss_mithril_drop | 5 | Số Mithril boss ngoài map luôn rơi khi chết; boss trong phòng Hazard Trial không rơi |
| mithril_drop_pct_basic | 0.01 | Tỉ lệ rơi 1 Mithril của Grunt và Archer (mục 3.9.3) |
| mithril_drop_pct_other | 0.02 | Tỉ lệ rơi 1 Mithril của các loại quân khác (mục 3.9.3) |

**Sửa thành (thay nhóm Emergency repair)**

| **Tham số** | **Giá trị** | **Ghi chú** |
| --- | --- | --- |
| emg_repair_charges_max | 3 | Hằng số, meta và buff không đổi được (APL-04) |
| emg_repair_charges_start* | 3 | Mọi mốc xuất phát |
| emg_repair_base_heal_pct* | 0.20 | Mức hồi gốc mỗi lần sửa thành. Bonus +0.03 mỗi cấp nằm ở ShopItem EMG_REPAIR. Thay mithril_repair_pct |
| emergency_repair_cooldown | 60 s | Hằng số, game time, chạy xuyên wave |
| emg_repair_boss_refund | 1 | BRW-10. Cộng khi boss ngoài map chết; boss trong phòng Hazard Trial không cộng |
| repair_mithril_cost | 1 | Số Mithril mỗi lần sửa thành (mục 3.6.1). Vùng gần thành là ReturnZone của level (bán kính 5 m, dữ liệu scene, không thuộc GameConfig) |

**Vũ khí (v3.0)**

| **Tham số** | **Giá trị** | **Ghi chú** |
| --- | --- | --- |
| weapon_repair_per_mithril | 10 | Độ bền hồi mỗi lần sửa vũ khí (tốn 1 Mithril), kẹp ở max_durability của WeaponData (mục 3.5.13) |
| weapon_swap_cooldown | 30 s | Game time (TimeManager). Hồi chiêu sau mỗi lần đổi vũ khí bằng F, vòng chọn hoặc panel vũ khí. Tự về kiếm thường khi hư hỏng và nhận vũ khí từ boss không kích hoạt |

**Thẻ nguyền rủa và thời tiết (v3.0)**

| **Tham số** | **Giá trị** | **Ghi chú** |
| --- | --- | --- |
| curse_min_wave | 21 | Wave đầu tiên có thể rút thẻ nguyền rủa (mục 3.7.5). Wave boss không rút; áp cả endless |
| curse_chance | 0.10 | Tỉ lệ một wave thường rút một thẻ nguyền rủa, cố định, theo RNG của wave. Mỗi wave tối đa 1 thẻ |
| weather_start_wave / weather_interval | 6 / 5 | Thời tiết đổi khi wave thường ngay sau wave boss bắt đầu: 6, 11, 16… (mục 3.16). Wave 1-5 không có thời tiết |

**Trần giáp (APL-03)**

| **Tham số** | **Giá trị** | **Ghi chú** |
| --- | --- | --- |
| commander_armor_cap* | 0.75 | Kẹp lúc tính sát thương. armor_pct trong CharacterStats không tự kẹp |
| fortress_armor_cap* | 0.60 | Tương tự cho FortressStats |

**Tower chung**

| **Tham số** | **Giá trị** | **Ghi chú** |
| --- | --- | --- |
| max_projectiles | 200 | PRJ-04 |
| scan_interval | 0.2 s |  |
| retarget_delay | 0.3 s |  |
| prep_tower_heal_pct | 0.35 | Mọi tower hồi tỉ lệ này của máu tối đa, một lần khi PREP bắt đầu (mục 3.3). Trạm hồi phục không tự hồi. Thay tower_full_heal_on_prep |
| max_attackers_per_barricade | 5 | TWR-06 |
| max_attackers_per_tower* | 3 | Tower trên ô grid không phải Barricade, gồm cả Trạm hồi phục (HLT-10). Giá trị khởi điểm, cần playtest |
| reclaim_window | 30 s | Game time (đứng trong pause, kể cả intro boss). Thu hồi hoàn 100% trong khoảng này sau khi đặt, khi trụ chưa được dùng (mục 3.6.4) |
| build_enemy_clearance | 1.5 m | Xây trên ô grid giữa combat bị từ chối khi có quân trong ô hoặc trong khoảng này quanh ô; kiểm lại lúc xác nhận (mục 3.6.4) |
| slot_wheel_hold | 0.25 s | Giữ G (action slot_wheel) đủ lâu mới mở vòng chọn tại slot (BLD-17, INP-12) |
| slot_wheel_range | 2.5 m | Khoảng cách tối đa từ chân Hero tới tâm slot để mở vòng chọn ở Frontline (BLD-17, INP-12). Số tự đặt bằng một bước ô |
| weapon_wheel_hold | 0.25 s | Ngưỡng bấm hay giữ phím F: thả trước ngưỡng là bấm (đổi vũ khí kế tiếp), giữ từ ngưỡng trở lên là mở vòng chọn vũ khí (WPN-20, INP-11) |

**Grid**

| **Tham số** | **Giá trị** | **Ghi chú** |
| --- | --- | --- |
| grid_cell_size | 2 m | 3.6.2. Mỗi công trình chiếm 1 ô |
| grid_cell_gap | 0.5 m | 3.6.2. Khoảng trống giữa hai ô |
| max_ground_buildings | 3 | GRID-04. Trần cố định; ô RUINED cũng chiếm chỗ. Cộng 4 WALL là 7 |
| path_check_min_width | 3.2 m | GRID-07. Bề rộng đường tối thiểu khi kiểm chặn kín, bằng đường kính agent lớn. Áp cho cả đường tới cổng và đường tới boss_melee_point |
| boss_point_clear_radius | 3.2 m | GRID-08. Bán kính cấm sinh ô grid quanh boss_melee_point, đo tới điểm gần nhất của ô; bằng hai lần bán kính nav_layer_large (1.6 m) |
| grid_min_gap_to_command_post* | 3 m | GRID-03, BOSS-08 |

**Quân và aggro**

| **Tham số** | **Giá trị** | **Ghi chú** |
| --- | --- | --- |
| retarget_interval | 0.4 s | ETG-02 |
| path_update_interval | 0.3 s |  |
| aggro_duration | 4 s | AGG-01 |
| leash_distance | 25 m | AGG-05 |
| max_aggro_melee | 8 | AGG-06. Sức chứa slot đánh chỉ huy |
| bat_max_per_target* | 6 | CRD-06 \[Should]. Số Bat tối đa cùng đánh một mục tiêu |
| enemy_windup_time* | 0.4 s | Trạng thái ATTACK, chung mọi loại quân |
| enemy_stagger_time* | 0.4 s | STAGGER |
| enemy_knockback_immunity_time* | 2 s | AI-04 |
| retarget_batch_size* | 8 | ETG-08 \[Should]. Số quân retarget tối đa mỗi physics frame sau sự kiện hàng loạt |
| spawn_grace_max_time* | 10 s | EN-04. Trần thời gian bất tử khi mới sinh |
| frenzy_speed_mult* | 1.5 | EN-02 |
| straggler_marker_time* | 60 s | EN-01. Tính riêng từng wave từ lần spawn cuối của wave đó |
| frenzy_time* | 240 s | EN-02. Tính như straggler_marker_time |

*Sức chứa slot đánh Fortress (12) thuộc FortressStats, không lặp ở đây.*

**Chống kẹt và đám đông (MVP)**

| **Tham số** | **Giá trị** | **Ghi chú** |
| --- | --- | --- |
| stuck_detect_time | 3 s | NAV-01 |
| stuck_progress_min | 0.5 m | NAV-01 |
| stuck_escalate_time* | 3 s | Thời gian giữa hai bậc (NAV-07, NAV-08). Khác stuck_detect_time |
| stuck_reset_time* | 10 s | NAV-02 |
| queue_block_distance* | 1.5 m | NAV-02 |
| commander_block_wait* | 2 s | NAV-05 |
| recycle_max | 2 | NAV-08 |
| wave_hard_cap | 300 s | NAV-13, tính riêng từng wave từ lần spawn cuối của wave đó. Quân bị cull tính như đã chết cho việc clear wave, không tính kill |
| boss_stuck_time | 5 s | BOSS-04 |
| boss_stuck_step_time* | 5 s | Khoảng giữa các bậc của boss |
| boss_hop_radius | 6 m |  |
| crowd_claim_distance* / crowd_wait_ring* | 6 m / 3 m | CRD-01 |
| crowd_wait_retarget_time* / crowd_full_target_ignore_time* | 3 s / 5 s | CRD-02 |
| crowd_slot_audit_interval* | 2 s | CRD-04 |

\[Should] (chưa làm thì để trống): wave_stall_timeout 45 s, hop_radius 3 m, hop_max_advance 4 m, no_damage_timeout 10 s.

**Boss chung**

| **Tham số** | **Giá trị** | **Ghi chú** |
| --- | --- | --- |
| boss_intro_duration* | 2 s | Thời gian thực có thể pause. Dải tên boss chạy và cả trận đóng băng suốt thời gian này (lý do pause BOSS_INTRO của TimeManager: Hero và input gameplay, tower, quân, boss, mọi đồng hồ gameplay, cả phòng Hazard Trial nếu chỉ huy đang ở đó), không bỏ qua được (mục 3.8). v2.0 là 4 s và có boss_intro_skip_delay (đã bỏ) |

| boss_transition_time* | 2.5 s | Pha TRANSITION |
| boss_timer_base* / _step* / _max* | 90 / 3 / 120 s | boss_timer(n) = min(max, base + step × (n−1)), n = w / 5 |
| enrage_warn_time* | 30 s | BTM-04 |
| enrage_countdown_time* | 10 s | BTM-04 |
| enrage_speed_mult* / enrage_attack_rate_mult* / enrage_damage_mult* | 1.3 / 1.3 / 1.5 | ENR-02 |
| enrage_reward_mult* | 0.5 | BRW-02 |

**Vòng lặp Frontline và Skill \[MVP]**

| **Tham số** | **Giá trị** | **Ghi chú** |
| --- | --- | --- |
| frontline_aura_radius* | 12 m | FRT-01 |
| frontline_aura_dmg_bonus* | 0.20 | FRT-01 |
| xp_commander_pct* / xp_tower_only_pct* | 1.25 / 0.4 | XP-02. Chỉnh 24/11 theo bot (balance/BALANCE_LOG.md); nằm trong GameConfig, không sinh từ balance.xlsx |
| xp_base* / xp_step* | 5 / 4 | XP-04 |
| tower_max_level | 36 | UPG-03 |
| tower_tier2_level / tower_tier3_level | 13 / 25 | TWR-17. Cấp đầu bậc model 2 và 3 |
| tower_gate_tier2* / tower_gate_tier3* | 4 / 8 | FRT-03. Cấp Chỉ huy cần để nâng lên cấp 13 và cấp 25 (thay tower_gate_lv2/lv3) |
| skill_max_level* | 3 | SKL-02, \[Should] 5 |
| skill_slots_active* / skill_slots_passive* | 3 / 3 | SKL-01 |
| stat_max_stacks* | 3 | SKL-04 |
| rerolls_per_run* | 1 | RWP-03 |
| reward_weight_owned* / _new* / _stat* | 40 / 30 / 20 | RWP-07 |

Nút cân bằng ưu tiên khi chỉnh (không sửa code): tower_gate_tier2/tier3 trước, bonus Aura sau, xp_tower_only_pct cuối (Phụ lục C #15, #26).

**Thời gian**

| **Tham số** | **Giá trị** | **Ghi chú** |
| --- | --- | --- |
| fps_downscale_floor* / fps_downscale_duration* | 30 FPS / 3 s | TIME-06. Hiện chỉ định nghĩa hạ x3 về x2 |
| max_physics_steps_per_frame | 8 (đề xuất) | Là Project Setting của Godot (Physics > Common), không phải Resource. SRS chưa ghi giá trị, 8 là mặc định của Godot |

**Trạm hồi phục, camera, tài khoản**

| **Tham số** | **Giá trị** | **Ghi chú** |
| --- | --- | --- |
| heal_tower_cost / heal_tower_hp | 120 gold / 300 (cấp 1) | HLT-01, HLT-21. Giá trị cấp 1; 36 cấp của Trạm hồi phục sinh từ sheet towers (BAL), bảng cân bằng là nguồn chuẩn |
| heal_range / heal_drain_rate / heal_rate_base | 3 m / 20 HP/s / 10 HP/s | HLT-06. heal_rate tăng 5 HP/s mỗi level SKL-26 |
| heal_tower_max_count / heal_tower_limit_lv | 2 / 6 | HLT-02. heal_tower_limit_lv chỉ dùng khi làm HLT-12 \[Should] |
| heal_tower_dmg_norm_exp | 0.5 | HLT-09 |
| camera_size_frontline / camera_size_overview | theo CAM-01 (12-14 m mỗi bên) / chốt ở tuần 1 | CAM-01, CAM-02. Chỉnh bằng mắt trên map thật |
| camera_follow_smooth / camera_pan_speed | 0.15 s / chốt ở tuần 1 | CAM-01, CAM-03. Thời gian thực |
| camera_lookahead | 2 m | \[Should] CAM-06 |
| online_enabled / backend_url | true / để trống trong repo | ACCT-12. Không đưa khóa riêng vào repo |
| sync_timeout / lbd_top_n | 10 s / 50 | ACCT-07, LBD-08 |
| hover_info_delay | 0.3 s (thời gian thực) | MSE-06 |
| lbd_min_seconds_per_wave | 15 s | LBD-06. Phải ≤ spawn_duration nhỏ nhất của mọi wave (SPN-15, BAL-05) |
| lbd_elapsed_tolerance | 1 s | LBD-06. Sai số tổng do làm tròn frame |
| display_name_min_len / display_name_max_len | 3 / 16 | LBD-09 |


**Giới hạn UI, cảnh báo, âm thanh**

| **Nhóm** | **Giá trị** | **Nguồn** |
| --- | --- | --- |
| Thanh máu quân, số nổi | tối đa 40 thanh, 60 số, gộp số trong 0.2 s | HUD-09, FBK-02 |
| Cảnh báo | tối đa 1 banner, 3 toast trong một cột (tier 2 và 3 gộp một kiểu, màu cam hoặc vàng), không lặp trong 5 s, toast sống 6.5 s | ALR-13, ALR-14, 4.3 |
| Nhấp nháy | tối đa 3 lần/giây mọi hiệu ứng; nhịp báo wave sắp ra 1 lần/giây | ACC-06, wave_warning_window |
| Phím giữ | slot_wheel_hold và weapon_wheel_hold = 0.25 s: giữ G (slot, Frontline) hoặc F lâu hơn thì mở vòng chọn, thả sớm hơn là bấm (F đổi sang vũ khí kế tiếp); giữ nút ưu tiên mục tiêu cũng dùng mốc này để mở danh sách | mục 4.2, 3.6.4, 3.5.13 |
| Màn thắng | victory_panel_time = 5 s: panel thắng tự đóng sau khoảng này (hoặc khi bấm nút bỏ qua), không pause | mục 3.2.4, 4.1 |
| SFX | tối đa 32, tối đa 4 lần cùng âm, chống lặp 50 ms (80 ms ở x3) | AUD-02, AUD-03 |
| Ducking \[Should], crossfade | T1 hạ nhạc 6 dB trong 1.5 s, crossfade nhạc 1.5 s | AUD-05, AUD-06 |
| Thời gian UI (thời gian thực) | khóa nút giao dịch 0.15 s, fade chuyển màn 0.25 s, xác nhận độ phân giải 10 s | PNL-08, SCR-15, SET-01 |

*Âm lượng mặc định bus (Master 80%, Music 60%, SFX 80%, UI 70%) và giới hạn hạt theo preset (500, 1500, 3000) thuộc settings.cfg, không thuộc GameConfig. Số hạt và số lớp sương của thời tiết đọc giới hạn hạt này (ACP-09).*

*Bỏ khỏi GameConfig ở v3.0 (liệt kê ở Phụ lục E): summary_auto_advance, clear_mult_fast / clear_mult_normal / clear_mult_slow, clear_fast_threshold / clear_slow_threshold, par_time_boss_ratio, prestige_buffer_ratio, frontline_gold_mult, tower_full_heal_on_prep, sell_undo_window, boss_intro_skip_delay, hazard_enemy_count, hazard_boss_escorts, hazard_damage_cap_pct.*

## 6.4 CharacterStats

Từ v2.0 CharacterStats sinh từ sheet character của bảng cân bằng (mục 6.10); bảng dưới là giá trị khởi điểm.

| **Tham số** | **Giá trị** | **Ghi chú** |
| --- | --- | --- |
| commander_max_hp | 100 | HP gốc cấp 0. HP hiệu dụng gồm HP theo cấp, CMD_HP từ RunLoading và thẻ Thể lực |
| armor_pct | 0.0 | 0 gốc. Nguồn cộng duy nhất ở MVP: passive Armored (SKL-14). Trần lấy từ commander_armor_cap (GameConfig) |
| prep_heal_pct | 0.10 | Hồi máu chỉ huy khi PREP bắt đầu (thưởng PREP, mục 3.3), theo máu tối đa, không vượt max. v3.0 hạ từ 0.35 vì PREP chỉ có khi dọn sạch map. Áp cho cả hai chế độ |
| commander_slow_pct* / commander_slow_max_duration* | 0.40 / 3 s | Slow lên chỉ huy (nguồn MVP: vũng độc của Centipede, mục 3.5.7). Không cộng dồn, giữ cường độ mạnh nhất, làm mới thời gian, kẹp ở tối đa |
| max_stun_duration* / stun_immunity_duration* | 1.5 s / 3 s | Stun lên chỉ huy (Bulwark Stomp) và thời gian miễn stun sau khi hết (mục 3.5.7) |
| heal_hold_time* | 1.0 s | Game time. Thời gian giữ E để được phép hồi ở Trạm hồi phục (HLT-20). commander_regen_pct_per_sec đã xóa ở v1.9 |
| commander_low_hp_warning_pct* | 0.25 | HUD-27, DEAD-07 |
| move_speed | 6 m/s |  |
| dodge_distance / dodge_iframe / dodge_cooldown | 4 m / 0.3 s / 1.5 s |  |
| sword_damage / sword_damage_type | 20 / SLASH |  |
| sword_range / sword_arc_deg | 2.2 m / 120 |  |
| sword_max_targets | 3 | CMB-09 |
| skill_sword_wave_speed* | 20 m/s | SKL-11 |
| skill_firebomb_cast_range* | 10 m | SKL-12 |
| attack_interval / combo_hit3_mult | 0.45 s / 1.5 |  |
| skill_cooldown | 12 s | Battle Cry |
| mode_switch_cooldown | 5 s | Cả hai chiều |
| Tham số kỹ thuật khác* | combo\_\*, input_buffer_time, skill_animation_time, battle_cry\_\*, recall_time\_\*, deploy\_* (gồm deploy_clear_radius, deploy_shockwave_*), fall_damage_pct | Cùng thuộc CharacterStats, giá trị ở bảng mục 3.5.1. retreat_fade_time còn sót trong code phải gỡ cùng action retreat (mục 4.2) |

## 6.5 FortressStats

| **Tham số** | **Giá trị** | **Nguồn** |
| --- | --- | --- |
| fortress_max_hp | 1000 | Giá trị gốc. HP thực = 1000 × (1 + 0.05 × cấp FORT_HP), tính ở RunLoading |
| fortress_armor_pct | 0.0 | Luôn 0 ở MVP. Trần lấy từ fortress_armor_cap (GameConfig) |
| fortress_melee_slots | 12 | Nguồn duy nhất của số 12 (3.7.4 trỏ về đây) |
| low_hp_warning_pct | 0.25 | Ngưỡng viền đỏ của thanh HP Thành. UI đọc từ đây (FORT-07, HUD-27) |

*mithril_repair_pct bỏ ở v3.0: sửa thành hồi theo emg_repair_heal_pct (RunConfig) và tốn repair_mithril_cost (GameConfig), mục 3.6.1.*

## 6.6 Các Resource còn lại

Bảng giá trị đầy đủ nằm ở mục đã trỏ. Bảng này chỉ ghi phần giá trị đã có trong SRS nhưng chưa có chỗ đặt.

| **Resource** | **Giá trị nằm ở** | **Bổ sung** |
| --- | --- | --- |
| TowerData | 3.6.3 | arrow_projectile_speed* = 30 m/s (PRJ-01). cannon_falloff_edge* = 0.5 (sát thương nổ ở mép, PRJ-02). default_priority*: Arrow = First, Cannon = Nearest. Dữ liệu 36 cấp của bốn loại (cost, chỉ số, hp; kho của Trạm hồi phục, cấp 1 là heal_tower_hp* = 300 và heal_tower_cost* = 120) sinh từ sheet towers (BAL). Giá cấp 1 dùng ở vòng Xây và panel Xây: Tháp cung 20, Tháp pháo 50, Barricade 80, Trạm hồi 120. model_tier_scenes: 3 scene model theo bậc (TWR-17). Trạm hồi phục không có target_priority. Tower không có trường riêng cho chậm bắn: hệ số chậm bắn là hiệu ứng trạng thái nhân vào hồi bắn lúc chạy (mục 3.6.5) |
| EnemyData | 3.7.1, RWD-05, 3.9.3 | xp_value: Grunt 1, Archer 2, Brute 5 (XP-01). resist_table tùy chọn (FRT-05 \[Should]). Archer: projectile_speed* = 20 m/s (AI-02). Trait của quân mới (mục 3.7.1, 3.7.8) và chỉ số của 7 loại mới sinh từ sheet enemies (BAL). avoid_radius và avoid_priority đã bỏ (EN-16). **v3.0:** tỉ lệ rơi Mithril không nằm ở EnemyData mà ở GameConfig (mithril_drop_pct_basic 0.01 cho Grunt và Archer, mithril_drop_pct_other 0.02 cho các loại còn lại; quân hộ tống tính như quân thường). Sniper: tower_fire_slow_pct* = 0.30, tower_fire_slow_duration* = 5 s (đòn trúng tower làm tower chậm bắn, mục 3.6.5, EN-19) |
| BossData | 3.8.2 | xp_value = 30 (XP-01). Boss rơi Mithril theo boss_mithril_drop (GameConfig), không theo mithril_drop_pct_basic hay mithril_drop_pct_other. Skeletal Centipede: vũng độc làm chỉ huy đứng trong vũng bị Slow theo commander_slow_pct (CharacterStats), làm mới theo tick của vũng. nav_radius* = 1.6 m (BOSS-03). resist_table pha TRANSITION = ×1.5 và EXPOSED = ×1.25 cho mọi loại, không miễn nhiễm (3.8.4). Bộ đòn Bulwark (mục 3.8.2.1): stomp_forward_offset_heights = 1.25, fallback_model_height* = 3.17 m; ai_front_arc_deg = 120°, ai_turn_rate_deg = 90°/s, hazard_turn_rate_mult = 2, triple_stomp_cooldown = 8 s, commander_stomp_cooldown = 6 s, combo_hp_threshold = 0.5, commander_leash = 8 m; điểm số (BOSS-46): ai_think_interval = 0.3 s, tie_margin = 0.1, stickiness = 1.15, weight_normal = 1, weight_combo = 1, weight_commander_stomp = 0.9, weight_triple_stomp = 1.1, weight_chase = 0.5, weight_face = 0.5, weight_push = 1.5, push_base = 0.2, push_after = 2.5 s, push_ramp = 1.5 s, reach_reset_time = 1 s, push_commit_time = 4 s; attack_recovery = 0.6 s, heavy_attack_recovery = 1.75 s, triple_stomp_unlock_appearance = 2, combo_unlock_appearance = 3, hazard_appearance_offset = 1; normal_attack_damage = 18; combo_slash_* (15, 3.2 m, 120°, clip 1.57 s, chạm 0.55 s), combo_stab_* (20, hộp 3.8 × 1.2 m, knockback 1.5 m, clip 1.40 s, chạm 0.75 s), combo_slam_* (×0.75 Stomp, chạm 1.0 s, clip 2.83 s); triple_stomp_clip_cut = 0.75, triple_stomp_hit_time = 0.97 s, triple_stomp_radius_mults = [1, 1.5, 2.2], triple_stomp_damage_mults = [0.5, 0.5, 0.75] |
| ScaleConfig | 3.7.6 | scale_soft_cap_wave = 40. budget_soft_cap_factor* = 0.5 (SCL-02) |
| WaveTable | 3.7.5 | archer_max_ratio* = 0.40 (SPN-05). support_max_ratio* = 0.20 (SPN-06). support_min_combat* = 3 (SPN-07). group_count = clamp(2 + floor(w/5), 2, 6). Khoảng cách spawn trong nhóm 0.4 đến 0.8 s, nghỉ giữa nhóm 3 s. spawn_overlap_radius* = 1 m, spawn_retry_delay* = 0.2 s, spawn_retry_timeout* = 3 s (SPN-03). escort_budget_ratio* = 0.5 (SPN-10). intro_count*: Archer 2, Bat 2, Brute 1 (bước 2 của thuật toán mục 3.7.5) |
| ShopItem | 3.10.1 | Trường: id (trùng khóa trong meta.levels của save), name_key, effect_key, note_key (ghi chú giới hạn, có thể trống), costs (giá từng cấp, số phần tử là số cấp tối đa), effect_base (giá trị ở cấp 0), effect_step (cộng thêm mỗi cấp). Mục lặp dùng `repeatable`, `first_cost`, `cost_step` để tính giá và áp dụng `effect_base + rank × effect_step` cho mọi lượt mua. `effect_base` và `effect_step` tính theo đơn vị hiển thị: FORT_HP +5 (%), GOLD_PCT +4 (%), CMD_HP +10 (HP), EMG_REPAIR gốc 20 và +3 (điểm %), trong đó gốc 20 phải khớp emg_repair_base_heal_pct (0.20); SELL_REFUND (Hoàn vốn, v3.0) gốc 90 và +1 (điểm %), 5 cấp, trong đó gốc 90 phải khớp sell_refund_pct (0.90) và kết quả kẹp ở sell_refund_cap (0.95); giá danh vọng từng cấp chốt khi cân bằng. Hệ thống áp meta chia 100 cho các mục tính theo %. \[Should]: SLOT_ACTIVE, SLOT_PASSIVE, REROLL_PLUS, SKILL_UNLOCK_*, BUFF_CHARGE, UNLOCK_TRAP. STARTER_KIT và UNLOCK_WAND đã bỏ ở v2.0 |
| WeaponData | 3.5.13 | frost_slow_pct* = 0.20, frost_duration* = 3 s; chain_damage_pct* = 0.20, chain_max_targets* = 3, chain_radius* = 2 m, chain_cooldown* = 5 s; burn_total_pct* = 0.50, burn_duration* = 5 s; rampage bậc (0.8, 0.5, 0.3) và bonus (0.10, 0.25, 0.50); swift_attack_speed_mult* = 1.5, swift_range_mult* = 0.7. **v3.0:** max_durability = 40 trong params của cả 5 vũ khí (kiếm thường không có trường này, không hao). Sinh từ sheet weapons (BAL) |
| WaveScript | 3.7.5, SPN-13 | Mỗi wave 1-30: danh sách {enemy_type, count, is_escort}, spawn_duration, hp_mult, dmg_mult, speed_mult. Sinh từ sheet waves (BAL). spawn_duration cũng là phần chính của đồng hồ wave thường (par_time = spawn_duration + wave_clock_extra) |
| WaveRewardTable | 3.9.1 | Mỗi wave 1-30: gold_mult, xp_mult. Sinh từ sheet wave_rewards (BAL). Cột mithril_reward bỏ ở v3.0 |
| WaveModifierData | 3.7.5 | Hai thẻ MVP. swift (Linh hoạt): speed_mult = 1.25. armored (Bền bỉ): tower_damage_taken_mult = 0.80 (sát thương từ trụ và mọi nguồn không phải Hero), hero_damage_taken_mult = 0.90. Trường khác: id, name_key, desc_key, icon. Hệ số tốc độ nhân với hệ số tốc độ theo wave, Frost và thời tiết |
| WeatherData | 3.16 | Bốn kiểu: rain (Mưa) burn_duration_mult = 0.5; fog (Sương mù) tower_range_mult = 0.85 cho mọi tower; sandstorm (Bão cát) tower_range_mult = 0.90 chỉ cho Tháp cung, enemy_speed_mult = 0.90; blood_moon (Trăng máu) enemy_damage_mult = 1.10, enemy_speed_mult = 1.10. Trường không dùng mang giá trị 1.0. Trường khác: id, name_key, icon, màu ánh sáng (ghi ở `art/palette.md`), tham chiếu scene hạt hoặc lớp phủ, âm lặp. Hệ số nhân với hệ số khác, áp cho mọi quân trên map chính kể cả boss, không áp trong Hazard Trial |
| SkillData | 3.5.12 | Một Resource cho mỗi skill, bảng giá trị theo level tại 3.5.12.1 đến 3.5.12.3. Trọng số reward lấy từ GameConfig (reward_weight_*) SKL-26 (Trạm hồi phục): bảng heal_rate theo level 10, 15, 20, 25 HP/s (3.6.6). |

## 6.7 Dữ liệu chạy (không phải Resource)

| **Đối tượng** | **Chứa** | **Ghi chú** |
| --- | --- | --- |
| RunConfig | start_wave, starting_gold, start_mult (MVP cố định, chỉ đổi khi có \[Should] chọn wave khởi đầu), run_seed và các giá trị gốc đã cộng meta: fortress_max_hp, commander_max_hp, commander_level_cap, emg_repair_heal_pct, gold_pct_meta, sell_refund_pct_eff | Tạo ở RunLoading, bất biến suốt run (APL-01). emg_repair_heal_pct = emg_repair_base_heal_pct + 0.03 × cấp EMG_REPAIR. sell_refund_pct_eff = min(sell_refund_cap, sell_refund_pct + 0.01 × cấp SELL_REFUND) |
| RunState | Theo bảng 3.2.2, gồm emg_repair_charges, emg_repair_cd, wave_index, gold, mithril, owned_weapons, equipped_weapon, chain_cd, hazard_used, hazard_session, victory_reached, is_starter theo slot, ruined_type và ruined_level theo slot (slot WALL và ô grid), xp, commander_level, pending_picks, active_slots, passive_slots, stat_stacks, rerolls_left, reward_rng, boss_enraged, thống kê run... **v3.0 thêm:** wave_timer (thời gian còn lại của đồng hồ đang chạy và loại đồng hồ: OPENING_COUNTDOWN, WAVE, POST_BOSS_PREP), prep_active, waves_cleared theo clear tuần tự, số quân còn sống theo từng wave (để clear tuần tự, thẻ nguyền rủa rời xấp và bộ bài), modifier_by_wave (id thẻ nguyền rủa của wave đang có quân), weather_id, weapon_durability (Dictionary weapon_id -> int), weapon_swap_cd, hazard_reward_mult của wave hiện tại, hazard_damage_taken của lượt vào đang mở (tổng sát thương bản sao đã nhận, để tính phạt), theo slot: tổng vàng đã bỏ vào trụ (tính tiền Bán), placed_time và tower_used (cửa sổ Thu hồi). **v3.0 bỏ:** wave_gold_base, wave_prestige_buffer (vàng và uy tín từ quân cộng ngay khi giết) | Không ghi xuống đĩa giữa run (RUN-01). Thêm heal_phase, heal_hold, heal_station_built (3.2.2) và HP kho của từng Trạm hồi phục theo slot. Độ bền vũ khí, Mithril, hệ số Hazard mất khi hết run |
| Dữ liệu trên từng quân (lúc chạy) | wave_label (số wave của quân, gắn lúc spawn từ hàng đợi spawn; quân trong Hazard Trial không có), modifier_id (thẻ nguyền rủa của wave, nếu có), nguồn đòn cuối (Hero hay không) cho vàng last-hit, độ bền vũ khí và Mithril | Gắn lúc spawn, giữ tới khi chết. Không phải Resource |
| Dữ liệu trong scene (Marker3D, Area3D) | Map chính arena (`levels/arena/arena_level.tscn`): ba vùng spawn Area3D box trong group spawn_zone (SpawnMain cũng trong group spawn_zone_main, hộp 8 × 10 m trước hang; SpawnNorth và SpawnSouth 8 × 6 m sát hai bờ sông) kèm dấu hiệu báo lối của từng vùng, return_zone (trụ bán kính 5 m trước cổng, vừa là vùng đổi chế độ nhanh vừa là vùng gần thành để sửa thành), 4 slot WALL (W1-W4, đặt lên pad của mô hình thành lúc nạp level), node GroundGrid (sinh ô grid từ GridData của arena), command_post, deploy_point, boss_melee_point (BOSS-40), boss_spawn_point (chỉ ở lối chính), lane_curve (từ miệng hang lối chính tới cổng, TWR-16), camera_bounds, hazard_portal (cổng Hazard Trial trên arena, HZT-17), hazard_room (khu vực phòng tách khỏi arena: điểm xuất hiện chỉ huy, các điểm sinh quái, thông số camera góc nhìn thứ ba và nền khối cầu, CAM-16, CAM-19). Hai scene cổng và phòng dùng chung với hành lang cũ | Cố định theo level, người làm Level sở hữu |

## 6.8 Cấu trúc save

Xem mục 3.12.1. settings.cfg là tệp riêng, cấu trúc ConfigFile của Godot, chứa âm lượng bus và cài đặt đồ họa (xem ghi chú cuối mục 6.3). user://auth.cfg là tệp riêng cho phiên đăng nhập (ACCT-03), không thuộc endlesswar_save.json và không đồng bộ. Các trường revision, updated_at, device_id nằm cạnh checksum (mục 3.12.1).

## 6.9 Danh mục tín hiệu EventBus

Danh mục này là nguồn chuẩn cho tên và payload tín hiệu của autoload EventBus (UI-04, mục 5.5). Quy ước: (1) tên snake_case, động từ ở thì quá khứ (gold_changed); (2) payload có kiểu tường minh, không truyền tham chiếu node, chỉ giá trị; (3) chỉ vai phát bởi mới được emit, vai khác chỉ lắng nghe; (4) thêm hoặc đổi tín hiệu phải sửa bảng này và ghi vào Phụ lục D trước khi merge; (5) giá trị StringName dùng đúng tên state và loại đã nêu trong SRS (PREP, HAZARD_TRIAL, COMBAT, BOSS_INTRO, BOSS_COMBAT, SUMMARY, REWARD_PICK, RUN_END; FRONTLINE, COMMANDER). Từ v3.0 enum pha giữ nguyên nhưng luồng chính không đi vào SUMMARY và REWARD_PICK (BOSS_INTRO dùng cho luồng và HUD của wave boss); PREP chỉ đánh dấu khoảng PREP có điều kiện (mục 3.3). Tín hiệu Retreat còn sót trong code (retreat_availability_changed, retreat_performed) và tín hiệu của màn đã bỏ (wave_summary_ready, reward_skip_requested) phải gỡ; mã bỏ ở v3.0 ghi ở Phụ lục E.

| **ID** | **Tín hiệu (payload)** | **Phát bởi, lắng nghe** |
| --- | --- | --- |
| EVB-01 | state_changed(new_state: StringName, old_state: StringName) | Enemy & Wave (wave FSM). Nghe: UI, Audio, thời gian |
| EVB-02 | wave_started(wave_index: int, is_boss: bool) | Enemy & Wave. Phát khi wave bắt đầu spawn, kể cả khi gọi sớm bằng nút wave kế tiếp. Nghe: UI (nhãn wave phóng to, bộ bài wave, icon đầu lâu), Audio, Hazard Trial (đặt lại hazard_used, rút hệ số), Save (ghi run_flag) |
| EVB-04 | enemy_count_changed(alive: int, queued: int, total: int) | Enemy & Wave. Nghe: UI (bộ bài wave), log |
| EVB-06 | gold_changed(new_gold: int, delta: int) | RunState. Nghe: UI, panel Tower |
| EVB-07 | fortress_hp_changed(new_hp: int, max_hp: int, delta: int) | Tower & Build (Fortress). Nghe: UI, cảnh báo ALR |
| EVB-08 | commander_hp_changed(new_hp: int, max_hp: int, delta: int) | Player & Combat. Nghe: UI, cảnh báo ALR |
| EVB-09 | commander_mode_changed(new_mode: StringName) | Player & Combat. Nghe: UI, camera, Audio |
| EVB-10 | commander_died(cause: StringName) | Player & Combat. Phát đúng một lần (DEAD-10). cause MVP: `ENEMY_DAMAGE`. Nghe: RunState (END-01) |
| EVB-11 | skill_cooldown_changed(skill_id: StringName, remaining: float, total: float) | Player & Combat. skill_id: battle_cry, dodge, mode_switch, emg_repair, skill_1, skill_2, skill_3, chain_lightning, weapon_swap (v3.0, hồi chiêu đổi vũ khí weapon_swap_cooldown, hiện trên ô F và chân panel vũ khí). Nghe: UI |
| EVB-12 | emg_repair_changed(charges: int, cooldown_left: float) | Player & Combat. Nghe: UI (nút tròn sửa khẩn cấp: chấm lượt và quạt hồi chiêu, panel Fortress) |
| EVB-13 | slot_changed(slot_id: StringName, slot_state: StringName, tower_type: StringName, level: int) | Tower & Build. Nghe: UI, panel Tower, Art |
| EVB-14 | target_priority_changed(slot_id: StringName, priority: StringName) | Tower & Build. Nghe: panel Tower |
| EVB-15 | boss_timer_changed(seconds_left: float) | Enemy & Wave (boss). Nghe: UI, cảnh báo ALR, Audio |
| EVB-16 | boss_phase_changed(new_phase: StringName) | Enemy & Wave (boss). Nghe: UI, Audio |
| EVB-17 | boss_enraged() | Enemy & Wave (boss). Nghe: UI, Audio, Player & Combat |
| EVB-18 | time_scale_changed(new_scale: int, locked: bool) | Thời gian (TimeManager). Nghe: UI (cụm nút tua), Audio |
| EVB-19 | pause_changed(is_paused: bool) | Thời gian (TimeManager). Nghe: UI, Audio |
| EVB-20 | alert_requested(tier: int, key: StringName, params: Dictionary) | Mọi vai. Nghe: UI (hàng đợi cảnh báo ALR, tier 1 đến 3) |
| EVB-21 | run_ended(end_type: StringName, stats: Dictionary) | RunState. stats có run_result (DEFEAT hoặc SURVIVED, mục 3.2.4). Nghe: UI (RunEnd), Save |
| EVB-22 | meta_changed(item_id: StringName, new_level: int, prestige: int) | UI/UX & Meta (shop). Nghe: UI |
| EVB-23 | settings_changed(section: StringName, key: StringName, value: Variant) | UI/UX & Meta (Settings). Nghe: Audio, camera, UI |
| EVB-24 | \[ĐÃ XÓA v1.8] retreat_zone_changed | Retreat không còn. Không dùng lại số này |
| EVB-26 | xp_changed(xp: float, level: int, to_next: float, pending_picks: int) | XpTracker. Nghe: RunState, UI (HUD-26). `to_next = 0` khi đạt trần. Phát trạng thái cấp mới trước mỗi `level_up`, sau đó phát XP dư của cấp hiện tại khi đã xử lý xong khoản XP. |
| EVB-27 | level_up(new_level: int, pending_picks: int) | RunState. Nghe: UI, Audio, panel Tower (UPG-06) |
| EVB-28 | reward_offered(cards: Array, rerolls_left: int) | Tower & Build (RewardOfferGenerator). Phát khi có lượt chọn chờ và khi chọn xong một lượt mà còn lượt kế (bộ 3 lá kế tiếp). Không dừng game. Nghe: UI (ba lá thẻ thưởng ở giữa đáy màn hình, mục 4.1) |
| EVB-29 | reward_picked(card_id: StringName, slot_kind: StringName, new_level: int) | UI (click chuột lên lá). Nghe: Player & Combat (StatBlock, SkillRunner), RunState, UI (lá bay vào ô skill hoặc avatar, tab Kỹ năng). Không có tín hiệu bỏ lượt |
| EVB-30 | skill_slots_changed(active: Array, passive: Array, levels: Dictionary) | Player & Combat. levels là cấp của từng skill đang nằm trong ô (id -> cấp). Nghe: UI (HUD-16, tab Kỹ năng của bảng nhân vật) |
| EVB-31 | aura_changed(active: bool) | Player & Combat. Nghe: UI (HUD-17), Tower & Build |
| EVB-32 | commander_low_hp_changed(is_low: bool) | Player & Combat. Phát khi HP chỉ huy xuống dưới commander_low_hp_warning_pct (is_low = true) hoặc lên lại (false), chỉ khi trạng thái đổi (DEAD-07). Nghe: UI (viền đỏ, nhịp tim), Audio (giảm nhạc nền) |
| EVB-33 | heal_state_changed(state: StringName, source_slot: StringName, hold_progress: float) | Player & Combat. state thuộc IDLE, HOLD, HEALING, CANCELLED, DEPLETED. Phát khi đổi state, hold_progress cập nhật tối đa 10 lần/giây. Nghe: UI (billboard của Trạm hồi phục, HLT-22), Audio (AUD-07), hiệu ứng (FBK-12) |
| EVB-34 | heal_tower_hp_changed(slot_id: StringName, new_hp: int, max_hp: int) | Tower & Build. Phát khi HP kho đổi, gộp tối đa 10 lần/giây. Nghe: UI (billboard của trạm HLT-22, HUD-37; panel Tháp PNL-17) |
| EVB-35 | camera_frame_changed(frame: StringName) | Art / Level / Audio (CameraRig). frame thuộc FRONTLINE, OVERVIEW, HAZARD_TRIAL (v3.0 bỏ khung BOSS_INTRO: camera giữ nguyên trong intro boss, CAM-21). Phát khi bắt đầu chuyển khung (CAM-05). Nghe: UI (HUD-10, tooltip phím), Audio |
| EVB-36 | sync_state_changed(state: StringName, detail: String) | UI/UX & Meta (SyncService). state thuộc GUEST, SYNCED, SYNCING, OFFLINE, ERROR (ACCT-07; CONFLICT là \[Should]). Nghe: UI (MainMenu, Settings) |
| EVB-39 | mithril_changed(new_mithril: int, delta: int) | RunState. Phát khi quân rơi Mithril, khi sửa thành và khi sửa vũ khí. Nghe: UI (hàng Gold · Mithril, panel Fortress, panel vũ khí, số nổi "-1 Mithril") |
| EVB-40 | hazard_trial_entered(wave_index: int, enemy_types: Array) | Enemy & Wave (HazardTrial). Nghe: UI (nút rời Hazard), camera (CAM-16), Audio, Player & Combat (tạo bản sao chỉ số, HZT-26), thời tiết (tắt trong phòng) |
| EVB-42 | weapon_gained(weapon_id: StringName) | RunState. Phát khi boss rơi vũ khí chưa có; vũ khí được tự cầm ngay sau đó (weapon_equipped), không kích hoạt weapon_swap_cooldown. Nghe: UI (thẻ vũ khí bay vào ô F, toast "Nhận vũ khí {name}.") |
| EVB-43 | weapon_equipped(weapon_id: StringName) | Player & Combat. Phát cả khi hệ thống tự chuyển về kiếm thường do hư hỏng và khi tự cầm vũ khí mới nhận từ boss. Nghe: UI (ô F, panel vũ khí, bảng nhân vật), Art (model, VFX) |
| EVB-44 | run_victory(wave_index: int, stats: Dictionary) | WaveManager. Phát một lần khi boss của victory_wave chết và mọi quân trên map đã chết theo, ngay trước khi hiện panel thắng (mục 3.2.4). stats là snapshot của RunState (gồm run_elapsed, run_kills, prestige_pending, commander_level). Không pause. Nghe: UI và Audio |
| EVB-45 | tutorial_completed() | UI/UX & Meta (tutorial). Phát khi ghi tutorial_done = true (TUT-08, TUT-18). Nghe: Save, SyncService |
| EVB-46 | victory_continue_requested() | UI/UX & Meta (panel thắng). Phát một lần khi panel đóng: hết victory_panel_time hoặc bấm nút bỏ qua. Nghe: Enemy & Wave (run sang endless, đếm ngược wave victory_wave + 1 như sau mọi wave boss) |
| EVB-47 | xp_gained(amount: float, from_commander: bool) | XpTracker. Phát lượng XP được nhận ngay trước xp_changed cuối của khoản XP. Quân trong wave xác định from_commander theo hit_by_commander (XP-01), XP phòng Hazard tính cho chỉ huy. Hiện UI không nghe (vòng XP của HUD-26 là một màu, không tách nguồn XP) |
| EVB-49 | hazard_trial_progress(remaining: int, total: int, gold: int, xp: float) | Enemy & Wave (HazardTrial). Phát mỗi khi một con trong nhóm chết; gold, xp, là tổng đã cộng trong lượt vào (thưởng cộng ngay theo từng quân). Nghe: UI |
| EVB-50 | hazard_enter_requested() | UI/UX & Meta (phím E ở billboard của cổng). Nghe: Enemy & Wave (kiểm lại điều kiện vào rồi vào phòng) |
| EVB-51 | hazard_leave_requested() | UI/UX & Meta (nút rời Hazard trên HUD). Nghe: Enemy & Wave (dọn quân còn lại, áp phạt máu, đưa chỉ huy về chỗ đã vào) |
| EVB-52 | heal_status_updated(state: StringName, block_reason: StringName, hold_progress: float, hold_remaining: float, heal_rate: float, alive_stations: int, total_stations: int) | Player & Combat (HealStatusReporter), nghe: billboard tương tác của Trạm hồi phục (v3.0 bỏ panel trạng thái hồi máu trên HUD, mục 4.1). Snapshot bổ sung cho heal_state_changed; giữ nguyên signal cũ cho VFX. state là phase IDLE/HOLD/HEALING; block_reason là lý do đầu tiên của HealChannel (rỗng khi sẵn sàng), DEAD khi chỉ huy chết, DEPLETED khi không còn trạm có kho thay cho NO_STATION_IN_RANGE. hold_progress thuộc 0..1; hold_remaining tính bằng giây game time (toàn bộ thời gian hold khi IDLE, phần còn lại khi HOLD, 0 khi HEALING); heal_rate là HP/giây game time qua StatBlock. alive_stations đếm trạm sống có kho dương; total_stations gồm trạm và đổ nát, không gồm slot đã bán/dọn. Phát heartbeat tối đa 10 lần/giây thực kể cả Pause để UI khởi tạo muộn vẫn nhận dữ liệu; khi reporter rời cây gửi thêm snapshot IDLE rỗng, số trạm 0/0 để xóa HUD cũ. |
| EVB-53 | wave_cleared(wave_index: int) | Enemy & Wave. Phát khi wave clear tuần tự: mọi quân của wave 1 tới wave_index đã chết hoặc bị cull (mục 3.3). Phát lần lượt theo thứ tự wave, mỗi wave đúng một lần; có thể muộn hơn nhiều so với lúc wave đó bắt đầu. Không mang dữ liệu tổng kết. Nghe: RunState (waves_cleared), UI, thẻ nguyền rủa |
| EVB-54 | enemy_died(enemy_type: StringName, wave_label: int, gold_reward: int, xp_reward: float, mithril_drop: int, world_pos: Vector3, killer_source: StringName, hit_by_commander: bool, in_hazard: bool) | Enemy & Wave. Phát một lần khi quân chết, sau khi đã tính thưởng. killer_source thuộc HERO (kiếm, skill, sát thương theo thời gian của chỉ huy), TOWER (tower, Barricade), OTHER (tự nổ, hết đường, cull; không có vàng kết liễu). gold_reward đã áp tỉ lệ last-hit (100% hay tower_last_hit_gold_pct, mục 3.9.1) và hệ số Hazard nếu có. wave_label = 0 với quân trong Hazard Trial. Nghe: UI (số nổi; kiểu đặc biệt khi killer_source = HERO), RunState (vàng, Mithril, kill, thống kê, số quân còn sống theo wave), XpTracker, độ bền vũ khí (trừ 1 khi killer_source = HERO và đang cầm vũ khí khác kiếm thường, ngoài Hazard Trial), bộ bài wave |
| EVB-55 | hazard_trial_exited(reason: StringName, kills: int, gold: int, xp: float, mithril: int) | Enemy & Wave (HazardTrial). reason thuộc CLEARED (diệt hết nhóm, phòng tự kết thúc), LEFT, DIED. gold, xp, mithril là tổng đã cộng trong lượt vào (cộng theo từng quân, không cộng lại lúc ra). Phát sau khi đã áp phạt máu hazard_hp_penalty_pct. Không còn kết quả thắng/thua. Nghe: UI (toast "Đã rời tháp" kèm tổng thưởng), camera, Audio, thời tiết (bật lại hình trên map chính) |
| EVB-56 | hazard_trial_offered(wave_index: int, reward_mult: int, group_size: int, enemy_types: Array) | Enemy & Wave (HazardTrial). Phát khi wave bắt đầu, sau khi rút hệ số thưởng của wave và đặt lại hazard_used. Nghe: UI (billboard của cổng: dòng "Thưởng x{n}") |
| EVB-57 | next_wave_requested() | UI/UX & Meta (nút wave kế tiếp). Nghe: Enemy & Wave (spawn wave kế ngay, đồng hồ tính lại; kết thúc PREP nếu đang PREP; từ chối khi nút đang ẩn) |
| EVB-58 | next_wave_available_changed(available: bool) | Enemy & Wave. Phát khi nút wave kế tiếp được hiện (PREP mở đầu, wave thường đã chạy next_wave_min_age, PREP sau boss bắt đầu) hoặc ẩn (wave mới bắt đầu, wave boss bắt đầu spawn). Nghe: UI |
| EVB-59 | wave_warning(next_wave_index: int, seconds_left: int) | Enemy & Wave. Phát mỗi giây một lần trong wave_warning_window cuối của đồng hồ đang chạy, seconds_left từ wave_warning_window xuống 1. Không phát khi gọi wave sớm. Nghe: UI (khối số wave nháy, không hiện số giây), dấu hiệu lối spawn |
| EVB-60 | prep_started(cleared_wave: int, prestige_gain: int, seconds_left: float) | Enemy & Wave. Phát một lần khi PREP có điều kiện bắt đầu (map sạch mà wave sau chưa spawn), sau khi đã cộng thưởng PREP. prestige_gain = uy tín hoàn thành wave của cleared_wave (0 với PREP mở đầu). Kèm state_changed(PREP). Nghe: UI, Audio, RunState |
| EVB-61 | boss_intro_started(boss_id: StringName, wave_index: int) | Enemy & Wave. Phát khi boss xuất hiện ở wave boss ngoài map (không phát cho boss trong phòng Hazard Trial). Nghe: UI (dải tên boss), TimeManager (lý do pause BOSS_INTRO trong boss_intro_duration), camera, Audio |
| EVB-62 | wave_preview_ready(wave_index: int, composition: Dictionary, is_boss: bool, modifier_id: StringName) | Enemy & Wave. Phát khi wave bắt đầu spawn. composition là loại quân và số lượng (tối đa 5 loại); modifier_id rỗng khi wave không rút thẻ nguyền rủa. Nghe: UI (bộ bài wave rút thẻ) |
| EVB-63 | weapon_durability_changed(weapon_id: StringName, value: int, max_value: int) | RunState. Phát khi độ bền đổi (hao, sửa, nhận vũ khí mới). Nghe: UI (viền ô F, vòng chọn vũ khí, panel vũ khí, bảng nhân vật) |
| EVB-64 | weapon_repaired(weapon_id: StringName, value: int) | RunState. Phát sau khi sửa thành công (đã trừ 1 Mithril). Nghe: UI (số nổi "-1 Mithril" trên nút Sửa), Audio |
| EVB-65 | fortress_repaired(amount: int, charges_left: int) | Tower & Build (hàm sửa thành dùng chung). Phát sau khi trừ lượt, trừ Mithril, hồi máu và bắt đầu hồi chiêu. Nghe: UI (nút tròn, panel Fortress, số nổi "-1 Mithril"), Audio |
| EVB-66 | fortress_repair_denied(reasons: Array) | Tower & Build. reasons là mọi lý do thiếu cùng lúc, thuộc NO_CHARGE (hết lượt hoặc đang hồi), NO_MITHRIL, NOT_NEAR_FORTRESS, PAUSED, FORTRESS_DOWN, FORTRESS_FULL. Từ chối không trừ gì. Nghe: UI (nút rung, bảng dòng thiếu) |
| EVB-67 | tower_reclaimed(slot_id: StringName, refund: int) | Tower & Build. Phát khi Thu hồi thành công (hoàn 100%). Bán vẫn báo qua slot_changed và gold_changed. Nghe: UI, Audio |
| EVB-68 | hazard_fortress_attacked() | Tower & Build (Fortress). Phát khi Fortress mất máu trong lúc chỉ huy ở Hazard Trial, tối đa một lần mỗi hazard_fortress_alert_cooldown. Nghe: UI (toast cam "Thành đang bị tấn công") |
| EVB-69 | status_effect_changed(target_kind: StringName, target_id: StringName, effect_id: StringName, active: bool, duration: float) | Chủ thể nhận hiệu ứng (component hiệu ứng trạng thái). target_kind thuộc COMMANDER, TOWER; target_id là slot_id với TOWER, rỗng với COMMANDER. effect_id thuộc SLOW, STUN, FIRE_SLOW. Phát khi hiệu ứng bật, làm mới hoặc hết. Nghe: UI (icon trạng thái), VFX |
| EVB-70 | weather_changed(weather_id: StringName, wave_index: int) | Art / Level / Audio (WeatherController). Phát khi kiểu thời tiết mới bắt đầu chuyển (weather_id rỗng khi không có thời tiết). Nghe: Enemy & Wave và Tower & Build (áp chỉ số WeatherData), UI (icon thời tiết), Audio |
| EVB-71 | wave_lane_chosen(wave_index: int, lane: StringName) | Enemy & Wave. Phát khi chốt lối của một wave (SPN-17): lúc vào trận cho wave đầu, rồi mỗi khi một wave bắt đầu spawn cho wave kế. lane là tên vùng spawn (SPN-16). Nghe: Art / Level / Audio (dấu hiệu báo lối) |
| EVB-72 | weapon_wheel_requested(open: bool, commit: bool) | Player & Combat (phím F, INP-11). open = true khi giữ đủ weapon_wheel_hold; open = false khi đóng: commit = true là người chơi thả F (vòng chọn trang bị ô đang rê rồi đóng), commit = false là bị hủy (Pause, mất focus, hộp thoại, intro boss, chết, stun). Nghe: UI (vòng chọn vũ khí, PNL-24) |
| EVB-73 | weapon_swap_denied(reason: StringName, remaining: float) | Player & Combat. Phát khi bấm F lúc đang hồi chiêu đổi vũ khí; reason = COOLDOWN, remaining là số giây còn lại. Nghe: UI (ô F rung, ALR-26) |

## 6.10 Bảng cân bằng Excel và công cụ dịch sang config \[MVP]

Từ v2.0 mọi số liệu cân bằng lấy từ một bảng Excel và được dịch sang `.tres` của game bằng công cụ, không sửa tay trong `.tres`. Mục đích: người cân bằng chỉnh số ở một chỗ, nhìn được cả 36 cấp và 30 wave cùng lúc, và game luôn đọc dữ liệu đã qua kiểm tra.

| **Sheet** | **Nội dung** | **Sinh ra** |
| --- | --- | --- |
| character | Chỉ số nhân vật (CharacterStats, mục 3.5.1 và 6.4), gồm xp_base, xp_step | `data/config/commander_stats.tres` |
| skills | Bảng giá trị theo level của skill chủ động, bị động và thẻ stat (mục 3.5.12) | `data/skills/*.tres` (SkillData) |
| towers | Giá và chỉ số 36 cấp của Arrow, Cannon, Barricade, Trạm hồi phục (mục 3.6.3, 3.6.6), một dòng mỗi loại mỗi cấp | `data/towers/<loại>.tres` và `data/towers/<loại>_l<n>.tres` (TowerData và dữ liệu theo cấp) |
| weapons | Kiếm thường và 5 vũ khí: range_mult, tham số hiệu ứng, max_durability (v3.0, để trống ở kiếm thường) (mục 3.5.13) | `data/weapons/*.tres` (WeaponData) |
| enemies | Chỉ số gốc, trait, thưởng gốc, xp_value của mọi loại quân (mục 3.7.1, 3.7.8) | `data/enemies/*.tres` (EnemyData) |
| waves | Kịch bản wave 1-30: mỗi wave một dòng mỗi loại quân (loại, số lượng, là hộ tống hay không), spawn_duration, hp_mult, dmg_mult, speed_mult (SPN-13, mục 3.7.6) | `data/waves/wave_script.tres` (WaveScript) |
| wave_rewards | Thưởng theo wave 1-30: gold_mult, xp_mult (RWD-07, XP-01). Cột mithril_reward bỏ ở v3.0 | `data/waves/wave_rewards.tres` (WaveRewardTable) |

| **ID** | **Đặc tả** |
| --- | --- |
| BAL-01 | **Nguồn gốc duy nhất.** Bảng `balance/balance.xlsx` là nguồn chuẩn của mọi số liệu trong bảng trên (DAT-06). Mỗi nhóm số liệu một sheet, tên sheet và tên cột cố định như bảng trên để công cụ đọc được |
| BAL-02 | **Công cụ dịch.** Script Python trong `tools/balance/` dùng thư viện `openpyxl` đọc thẳng file Excel; **một lệnh** sinh lại mọi `.tres` ở cột "Sinh ra". Yêu cầu Python 3.13 và `pip install openpyxl`. Script không cần Godot để chạy |
| BAL-03 | **File sinh tự động.** Mỗi `.tres` sinh ra có dòng chú thích đầu file ghi rõ là file sinh tự động, sửa bảng chứ không sửa file. Chạy lại công cụ với cùng bảng cho ra cùng nội dung (thứ tự khóa ổn định) để diff trong git gọn |
| BAL-04 | **Phạm vi sinh.** Chỉ các Resource ở bảng trên. GameConfig (gồm các số Hazard Trial, sửa thành, vũ khí, thẻ nguyền rủa, thời tiết của v3.0), FortressStats, BossData, ScaleConfig, WaveTable (dùng từ wave 31), GridData, ShopItem, WaveModifierData, WeatherData và tham số UI giữ cách sửa tay. Từ wave 31 vẫn dùng công thức scale của ScaleConfig (mục 3.7.6) |
| BAL-05 | **Runner kiểm config.** Runner `tests/test_balance_config_runner.tscn` đọc các `.tres` đã sinh và kiểm: đủ cấp 1 đến tower_max_level (36) cho cả bốn loại tower; đủ wave 1 đến victory_wave (30) trong WaveScript và WaveRewardTable; mỗi wave không quá wave_max_enemy_types (5) loại quân kể cả boss; wave boss (w chia hết cho 5) có đúng một boss và ít nhất 1 hộ tống; spawn_duration mỗi wave ≥ lbd_min_seconds_per_wave (SPN-15, LBD-06); mọi loại quân trong kịch bản có EnemyData; không có ô trống, không có số âm. Từ v3.0 kiểm thêm: 5 vũ khí có max_durability > 0, kiếm thường không có; mithril_drop_pct_basic và mithril_drop_pct_other trong GameConfig nằm trong 0.0 đến 1.0. Runner chạy headless và nằm trong bộ runner chuẩn của mục 7 |
| BAL-06 | **Lỗi bảng.** Bảng thiếu ô, sai kiểu hoặc có số âm thì công cụ báo dòng và cột lỗi rồi dừng, không ghi file nào (không để bộ `.tres` nửa cũ nửa mới) |
| BAL-07 | **Không sửa tay.** Sửa tay một `.tres` sinh ra sẽ bị ghi đè ở lần chạy sau (DAT-07). Review PR kiểm `.tres` cân bằng đi kèm thay đổi tương ứng của `balance.xlsx` |

# 7. KIỂM CHỨNG VÀ NGHIỆM THU

## 7.1 Test case bắt buộc

Từ v2.0 đã bỏ các test của đếm ngược PREP kiểu cũ, sửa Fortress bằng gold, 8 Barricade sát no_build_lane, di chuyển và hoán đổi tower (MOV) và STARTER_KIT. Từ v3.0 bỏ hoặc viết lại các test của nút Bắt đầu wave, PREP bắt buộc không tự kết thúc, SUMMARY và bộ đếm 10 s, state BOSS_INTRO và camera lia tới boss, clear_mult và par_time_boss, gold cộng ở SUMMARY, thắng và thua trong Hazard Trial, Mithril khi thắng Hazard, kẹp sát thương 10% trong Hazard, sửa Fortress chỉ ở PREP, Emergency repair miễn phí và chỉ ở Commander, REWARD_PICK dừng game và nút Bỏ qua, đổi vũ khí chỉ ở PREP, wave_prestige_buffer, hoàn tác bán \[Should] và số đo của hành lang cũ (23.5 m, 9 hàng ô, làn 4 m). Nhóm HZ, WP, VC, TU viết lại theo luật v3.0; thêm các nhóm WF (luồng wave liền mạch), BD (xây trong trận), RC (thẻ thưởng), MT (vàng last-hit, Mithril, uy tín), ST (hiệu ứng trạng thái), MD (thẻ nguyền rủa), WT (thời tiết), SP (nhiều điểm spawn), HD (HUD và panel mới), EV (tín hiệu và hiệu năng) ở cuối mục. Mã trong cột "Liên quan" là mã của v3.0; mã đã bỏ tra ở Phụ lục E.

**Flow, wave, thời gian**

1. Cùng run_seed và wave_index: danh sách quân và boss sinh ra giống hệt qua nhiều lần chạy. Wave 1-30 có đúng thành phần của WaveScript, không phụ thuộc run_seed (SPN-13).
2. Bảng scale mục 3.7.6 và bảng boss mục 3.8.10 khớp công thức (hp_mult và dmg_mult chưa làm tròn, làm tròn gần nhất một lần) ở wave 31 trở lên; wave 1-30 đọc hệ số từ WaveScript (SCL-06). Từ wave 31 mỗi wave có tối đa 5 loại kể cả boss (SPN-14).
3. Vượt max_alive (70, tính chung mọi wave đang có quân): quân dư chờ trong queue theo thứ tự wave, không bị hủy, mọi wave vẫn clear được (WAVE-01, SPN-19).
4. FRENZY ở giây 240 và giới hạn cứng ở giây 300, tính riêng từng wave từ lần spawn cuối của wave đó: quân cuối của wave luôn chết hoặc bị cull, wave không treo; quân bị cull tính như đã chết cho clear, không tính kill (EN-02, EN-30, NAV-13, WAVE-21). Quân kẹt thật ở giây 250 bị recycle vẫn giữ FRENZY, đi thẳng Fortress với tốc độ x1.5; nếu không kịp thì bị cull ở giây 300 có log cờ frenzy (NAV-08).
5. Tua x1/x2/x3 không làm sai đồng hồ wave, đếm ngược trước wave đầu và sau boss, cooldown, combo, đồng hồ boss, cửa sổ Thu hồi, telegraph, projectile (TIME-04, TIME-07).
6. Wave clear cùng frame Fortress sập: thua đè thắng, không bắt đầu PREP, không phát thưởng PREP và uy tín hoàn thành wave (WAVE-02, WAVE-23, PRS-09).
7. Nhấn Play ở MainMenu vào thẳng RunLoading, start_wave = 1, starting_gold = 0; tutorial_done = true thì có Arrow cấp 1 ở starter_arrow_slot và Cannon cấp 1 ở starter_cannon_slot; đếm ngược opening_countdown (30 s) trước wave 1 bắt đầu, không có thưởng PREP (FLOW-06, WAVE-14, mục 3.2.1).
8. Intro boss (state BOSS_INTRO, 2 s): trong suốt boss_intro_duration chỉ huy (kể cả input gameplay), tower, quân, boss, đồng hồ wave, boss_timer, cooldown và cửa sổ Thu hồi đều đứng; Esc vẫn mở Pause, bỏ Pause thì intro chạy tiếp phần còn lại; không bỏ qua được; hết 2 s mọi thứ chạy lại cùng frame và tốc độ tua trả lại đúng mức đã chọn (TIME-02, TIME-12, TIME-14, BOSS-52, SCR-22).
9. Wave thường: để yên không làm gì, wave kế spawn đúng lúc đồng hồ wave (spawn_duration(w) + wave_clock_extra 30 s) hết, dù quân cũ còn sống. Không có nút Bắt đầu wave và không có phím tắt gọi wave (WAVE-15, WAVE-16).
10. Vào Run: chỉ huy ở Frontline tại deploy_point, HP đầy (mục 3.2.1).
11. Wave sinh 0 quân do bảng lỗi: ép tối thiểu 1 Grunt, ghi cảnh báo, wave vẫn chạy và kết thúc (WAVE-08).

**Chỉ huy**

1. Recall bị hủy khi nhận sát thương, không tốn cooldown (MODE-01).
2. Deploy khi cổng kín quân không làm chỉ huy kẹt (MODE-02).
3. Dodge xuyên quân nhưng bị Barricade chặn (CMB-06).
4. Chỉ huy đứng yên ở điểm hẹp nhất trên đường từ lối chính tới cổng, không đánh: quân không chặn được hoàn toàn, vẫn còn đường đi và không có quân bị recycle chỉ vì chỉ huy (GRID-07, NAV-05, NAV-15).
5. Battle Cry kéo Grunt và Archer, không kéo boss (AGG-02).
6. Ở Commander, không gì có thể nhắm được chỉ huy (ETG-01).
7. Ở Commander mode, chỉ huy không nhận sát thương từ bất kỳ nguồn nào: đạn Archer đang bay, Stomp và AoE, \[Should] Shell nổ tại command_post. HP không đổi, không knockback (CMD-10).
8. Recall hoàn tất đúng frame đạn trúng: đạn trước frame Arriving gây sát thương bình thường, từ Arriving trở đi bị hủy (MODE-05).
9. Chỉ huy và Fortress chết cùng frame ghi FORTRESS_DESTROYED (END-01).
10. Cleave: đặt 6 Grunt trong hình quạt 120 độ, tầm 2.2 m. Mỗi đòn chỉ trúng đúng 3 quân gần chỉ huy nhất, mỗi quân nhận sát thương một lần, đòn 3 chỉ knockback 3 quân đó. Hòa khoảng cách chọn theo góc lệch nhỏ hơn, rồi entity_id (CMB-01, CMB-09).
11. Deploy khi deploy_point bị 10 quân vây: chỉ huy xuất hiện ở ứng viên hợp lệ đầu tiên theo thứ tự vòng 1, 2, 3, 4 m, kết quả giống nhau qua nhiều lần chạy cùng kịch bản. Kín cả 4 m thì dùng điểm mặc định kèm shockwave (MODE-02).
12. Intro boss bắt đầu giữa lúc Recall hoặc Deploy: kênh đóng băng nguyên trạng trong 2 s rồi chạy tiếp phần còn lại, không bị hủy (MODE-10).
13. Đổi chế độ đúng frame wave mới bắt đầu spawn, PREP bắt đầu hoặc kết thúc, boss chết: hoàn tất bình thường (MODE-09).
14. Cooldown skill chạy trong PREP có điều kiện và trong lúc ba lá thẻ thưởng đang hiện; chỉ đứng khi Pause và trong intro boss (CMB-11).

**Fortress, tower**

1. Xây, nâng, bán từng loại tower: tổng gold khớp TowerData sinh từ bảng cân bằng. Bán hoàn floor(sell_refund_pct 0.90 × invested_gold). Trụ có sẵn hoàn 0 + 90% phần gold nâng cấp (SELL-01, SELL-04, SELL-09). \[Should] Tower từ StartPack hoàn 0.
2. Bán và Thu hồi ở mọi cấp đều hiện hộp xác nhận trong dock; game không dừng khi hộp mở. Tower bị phá trong lúc hộp mở: hộp tự đóng hoặc xác nhận bị từ chối, gold và slot giữ nguyên. Không có hoàn tác sau khi bán (SELL-08, BLD-12, BLD-19, SCR-24).
3. Bấm xác nhận Xây đúng frame một quân đi vào ô, đúng frame Pause, hoặc đúng frame chỉ huy vào Hazard: giao dịch kiểm lại mọi điều kiện lúc xác nhận, bị từ chối thì không mất gold, không có tower ma (BLD-12, BLD-13, BLD-15).
4. Chặn kín đường: dựng bố cục thử trên GridData có một điểm hẹp, xây công trình thứ ba ở ô làm mất đường rộng 3.2 m thì bị từ chối với BLOCKS_PATH, gold không đổi; ô khác vẫn xây được. Đống đổ nát và Barricade tính là vật cản. Bố cục thử thứ hai: công trình thứ ba còn để đường rộng 3.2 m tới cổng nhưng làm mất đường tới boss_melee_point thì cũng bị từ chối với BLOCKS_PATH. Với 3 công trình ở mọi bố cục hợp lệ, quân từ cả ba vùng spawn tới được cổng và Bulwark tới được boss_melee_point; công trình chỉ chặn đường từ SpawnNorth hoặc SpawnSouth cũng bị từ chối (GRID-07, BLD-10, BOSS-03, SPN-16).
5. Hai priority MVP (First, Nearest) chọn đúng mục tiêu trong kịch bản cố định 5 quân, kết quả xác định (TGT-01). \[Should] Thêm Highest HP, Lowest HP.
6. Sửa thành khi Fortress thiếu ít hơn lượng hồi: HP kẹp ở max, vẫn tốn 1 lượt, 1 Mithril và bắt đầu hồi chiêu (FORT-03, CMD-13, REP-08).
7. Nổ Cannon không gây sát thương cho chỉ huy và tower (PRJ-03).
8. Slot Fortress: 20 quân đến cùng lúc, đúng 12 đánh, 8 chờ, slot giải phóng khi quân chết (CRD-01 đến 04). Quân không va chạm nhau nhưng vẫn giữ đúng số slot (EN-16).
9. Tower cấp 14 bị phá: slot RUINED nhớ loại và cấp. Trong trận, "Xây lại" tạo đúng tower cấp 14 với giá là tổng cost cấp 1 đến 14 theo TowerData, không phụ thuộc gold đã đầu tư, model bậc 2. Hoàn bán tower xây lại là 90% số gold đã trả; trong 30 s đầu sau khi xây lại mà chưa dùng thì Thu hồi hoàn 100%; priority về mặc định (SLOT-08, BLD-07, TWR-03, TWR-17, CMD-06, SELL-10).
10. Slot RUINED không đủ gold: nút "Xây lại" xám kèm số thiếu, vẫn xây thường cấp 1 được. Xây thường hoặc xây loại khác thì slot quên cấp cũ. Bấm "Xây lại" khi có quân trong ô hoặc trong build_enemy_clearance (1.5 m): từ chối ENEMY_IN_CELL, không mất gold, không có tower ma (BLD-07, BLD-12, BLD-15).
11. Trụ có sẵn bị phá ở wave 1 rồi xây lại: giữ cấp, trả giá thường, giá trị đầu tư bằng gold đã trả, is_starter = false nên bán được ngay ở wave 2, hoàn 90% (TWR-13, SELL-01, SELL-09).
12. Nổ Cannon trúng cụm 10 Grunt đang đánh Barricade: không quân nào vào STAGGER hay bị knockback, slot đánh giữ nguyên (PRJ-08, CRD-03).
13. nav_progress thống nhất: quân đi bộ và quân bay cùng hình chiếu trên lane_curve có nav_progress bằng nhau (sai số dưới 0.01 m). Quân đi bộ vòng qua Barricade không làm thứ tự First đảo ngược so với quân bay. Quân bay vượt lên trước thì Arrow ở priority First chọn quân bay (TWR-16, cần Bat nên là \[Should]). Ba lối spawn: quân từ SpawnNorth, SpawnSouth đi theo lane_curve của lối mình; quân cùng nav_remaining có cùng nav_progress dù khác lối (TWR-16).
14. Đủ 3 công trình trên grid (kể cả ô RUINED): mục xây trên ô EMPTY xám kèm lý do "Đã đủ 3 công trình trên mặt đất", không xây được công trình thứ 4; xây trên ô RUINED vẫn được. Bán một công trình thì xây thêm được một (GRID-04, BLD-08).
15. Nạp level arena: có đúng 4 slot WALL W1-W4 đặt trên bệ của mô hình thành; GridData arena 9 cột × 9 hàng, bước 2.5 m (ô 2.0 m, khe 0.5 m), trừ 13 ô bỏ trống quanh ReturnZone còn đúng 68 ô (trừ ô bị bỏ thêm theo GRID-03, GRID-08), không ô nào nằm trong ba vùng spawn, return_zone hay vùng cấm quanh boss_melee_point; slot_id không trùng; bấm vào mép giữa hai ô chỉ chọn một ô (GRID-02, GRID-03, GRID-05, GRID-08, SLOT-05).
16. Sang run mới mọi ô grid về EMPTY, cell_id không đổi (SLOT-05). (Test Overload phá ô grid của v1.7 đã xóa cùng TWR-08.)
17. \[MVP] Dọn đổ nát trong trận (kể cả khi boss còn sống): slot RUINED về EMPTY ngay, không có hộp thoại, gold không đổi, mất mục "Xây lại". Dọn đống đổ nát Barricade thì obstacle mất. Grid đang đủ 3 (có ô RUINED): dọn một ô thì ground_used còn 2 (trần vẫn 3) và xây được trên ô EMPTY khác. Khi Pause hoặc chỉ huy ở Hazard Trial: từ chối (CLR-05, CLR-02 đến CLR-04, GRID-04, BLD-13).
18. Nâng cấp 36 cấp: Arrow cấp 12 nâng lên 13 khi commander_level = 3 bị chặn kèm "Yêu cầu chỉ huy: cấp 4"; ở cấp 4 thì nâng được và model đổi sang bậc 2; cấp 13 lên 24 không cần thêm điều kiện; lên 25 cần cấp 8; cấp 36 hiện "MAX" (FRT-03, UPG-01, UPG-03, UPG-06, TWR-17).
19. Trụ có sẵn: trước khi wave 3 bắt đầu spawn, nút Bán trong panel Tháp và ô Bán của vòng chọn khóa kèm "Bán được từ wave 3"; wave 3 bắt đầu spawn thì bán được (kể cả khi wave 3 được gọi sớm). Trụ có sẵn không Thu hồi được. Arrow có sẵn nâng lên cấp 2 rồi bán: hoàn floor(0.9 × cost cấp 2) (SELL-09, SELL-04, SELL-10).
20. Trạm hồi phục cấp 1 còn 120/300 kho, nâng lên cấp 2: kho tăng đúng phần max_hp tăng thêm, không hồi đầy. Bị phá ở cấp 2 rồi xây lại: giữ cấp 2, kho đầy theo cấp 2 (HLT-07, HLT-21, UPG-02).
21. \[MVP] Vùng cấm và điểm đứng của Bulwark, nghiệm thu trên map thật: (a) nạp level thì không có ô grid nào có điểm gần nhất cách boss_melee_point dưới boss_point_clear_radius (3.2 m), starter_arrow_slot nằm ngoài vùng đó; (b) bố cục xấu nhất: runner thử mọi tập 3 ô mà GRID-07 chấp nhận (xây lần lượt) trong các ô cách boss_melee_point không quá 10 m, chọn tập có khe hẹp nhất trên đường tới boss_melee_point theo hàm kiểm của GridData, đặt Barricade ở cả 3 ô, 4 slot WALL có tower; (c) sinh Bulwark wave 5 ở x1 và x3, không cho tower và chỉ huy gây sát thương: Bulwark dừng trong 0.3 m quanh boss_melee_point, không kích hoạt bậc 2 hay bậc 3 của BOSS-04, quay mặt về Fortress và Stomp đầu tiên làm fortress_hp giảm (GRID-07, GRID-08, BOSS-03, BOSS-32, BOSS-40).

**Kẻ địch**

1. Grunt chọn Barricade trước tower, chuyển sang chỉ huy khi bị khiêu khích, trở lại bảng gốc sau 4 s (ETG-05).
2. Archer ưu tiên tower rồi người chơi rồi Barricade, dừng đúng tầm 11 m.
3. Quân melee không nhắm tower WALL.
4. Quân trong bất kỳ vùng spawn nào (SpawnMain, SpawnNorth, SpawnSouth) không bị tower nhắm, chỉ huy không vào được (SPN-02, SPN-16, EN-04).
5. Thưởng (gold, XP, uy tín, Mithril) chỉ tính một lần khi hai sát thương chí mạng cùng frame; nguồn kết liễu là đòn được xử lý trước theo thứ tự frame (RWD-06, RWD-07).
6. Kẹt giả lập (khóa quân bằng vật cản): đi đúng bậc 1, rồi bậc 3 (recycle), rồi bậc 4 (cull); mỗi bậc chỉ kích hoạt khi bậc trước không gỡ được, bộ đếm reset sau 10 s tiến triển (NAV-06, NAV-08, NAV-09). \[Should] Có thêm bậc 2 hop (NAV-07).
7. \[Should] Hop cục bộ không vượt qua Barricade, tower hoặc tường, không tiến quá 4 m về phía Fortress (NAV-07).
8. Quân không va chạm nhau: 10 Grunt đi qua nhau không chen, không có ca kẹt do đồng đội; quân ở WAIT không bị tính kẹt (EN-16, NAV-02). \[Should] Quân ATTACK hụt 3 đòn liên tiếp chọn lại mục tiêu (NAV-10).
9. Cull chỉ xảy ra sau khi recycle đủ 2 lần, không thưởng, không tính kill, có log (NAV-08, NAV-09, RWD-03).
10. Sau 300 s kể từ lần spawn cuối của một wave, mọi quân của wave đó đã chết hoặc bị cull nên wave đó clear được khi các wave trước đã clear (NAV-13, EN-30, WAVE-20). \[Should] Watchdog: giữ 5 quân bất động ngoài tầm mọi tower, sau 45 s bị recycle (NAV-11).
11. Kiểm tra kẹt MVP: chạy tay hoặc script ít nhất 20 wave ở x3 với seed khác nhau, mọi wave kết thúc, quân bị cull dưới 0.1% (NAV-14). \[Should] Soak test bằng bot 200 wave ở x3.
12. \[Should] Spawn_queue rỗng, còn hai Healer là quân cuối: cả hai chuyển hành xử Archer và wave kết thúc. Còn một Healer cùng một Grunt thì chưa chuyển (EN-10).
13. \[Should] Sát thương lên quân thường: BUFF_FURY cùng Armored, raw 20 gây đúng 20 (1.25 × 0.8, không phải 21 như khi cộng chung); raw 1 gây 1. Lên boss không có sàn 1 (DMG-06, DMG-04).

**Boss**

1. Bulwark pha 1: Arrow không bắn, Cannon 100%, kiếm 60% (DMG-02). \[Should] Barrage: ngược lại.
2. armor_hp về 0 chuyển pha đúng một lần, sát thương dư bị bỏ (BOSS-09, BOSS-10).
3. TRANSITION: boss không di chuyển, không tấn công, nhận x1.5, đồng hồ không dừng (BOSS-11).
4. Bulwark bị Barricade chặn đường quá 5 s: đặt vật cản làm mục tiêu bắt buộc rồi phá đường. Boss không bao giờ bị recycle hay cull (BOSS-04, NAV-12).
5. Bulwark tới Fortress dừng đúng boss_melee_point, Stomp chạm tường, không chiếm melee_slot. Thiếu marker thì dùng điểm dự phòng và ghi log (BOSS-32, BOSS-40).
6. Boss biến mất khỏi danh sách quân sống khi đồng hồ boss chưa về 0 (lỗi giả lập): coi như boss chết, chờ map sạch rồi vào PREP 30 s sau boss, không Cuồng nộ, có log (BOSS-39, BOSS-21, WAVE-19).
7. \[Should] Barrage tiến vào 18 m của Arrow cấp 1 (tầm 14 m): vẫn bắn nhưng tiếp tục ADVANCE, dừng ở 13 m rồi bị Arrow bắn trả. Barrage không dừng và không bắn khi còn trong vùng spawn chính dù có tower trong 18 m; spawn_grace tự hết sau tối đa 10 s (BOSS-41, EN-04).
8. Tua x2/x3 dùng được suốt wave boss, không có khóa theo đồng hồ boss; khi intro boss bắt đầu tốc độ về x1, hết intro tự trả lại đúng mức đã chọn (TIME-12).
9. Tâm Stomp nằm 1.25 chiều cao boss phía trước: chỉ huy đứng ngay sau lưng boss không trúng Stomp, đứng cách điểm chùy nện 2 m thì trúng. Xoay boss trong lúc wind-up không đổi chỗ trúng, telegraph vẽ đúng điểm đó (BOSS-45, FBK-06).
10. Chọn hành động (BOSS-46): chỉ huy trước mặt trong tầm, boss đầy máu: luôn Đánh thường. Ở hông hoặc sau lưng: Stomp x3, rồi quay về phía chỉ huy trong 8 s cooldown, không vung vào khoảng trống. Boss dưới 50% máu, chỉ huy trước mặt, Combo đã mở: Combo chiếm khoảng 50% qua nhiều lần rút; cùng seed thì cùng dãy lựa chọn. Chỉ huy ở xa và chưa đánh boss: boss tiến lên, mục tiêu là Fortress thì luôn Stomp. Chỉ huy chạy vòng quanh boss hết tốc độ, dừng lại chém: boss bỏ chỉ huy đi phá công trình, và trong push_commit_time bị chém thêm cũng không quay lại. Trong Hazard Trial cùng tình huống đó: boss không bỏ chỉ huy, quay 180°/s và đánh trúng được. Tower hoặc Fortress lệch 90° so với hướng boss: boss quay tại chỗ rồi Stomp trúng, không rời boss_melee_point. Đuổi chỉ huy ra khỏi lane không tính là kẹt (BOSS-04).
11. Mở khóa (BOSS-48): Bulwark ở wave 5 (lần 1) không có Stomp x3 và Combo (sau lưng thì Stomp); ở wave 15 (lần 2) có Stomp x3, chưa có Combo; ở wave 25 (lần 3) có cả hai. Boss trong Hazard Trial của wave 25 không có Combo. Skeletal Centipede ở wave 10 (lần 1) có Spit, chưa có Roll và Dash; ở wave 20 (lần 2) có Roll và Dash; ở wave 30 (lần 3) có thêm Charge Roll.
12. Stomp x3: mỗi nhát phát lại clip đập đất từ đầu, dài 75% clip, bán kính 3, 4.5, 6.6 m; trong suốt chuỗi đòn boss khóa hướng và không di chuyển (BOSS-47). Ăn trọn Stomp x3 hoặc Combo ở wave 5 không giết chỉ huy 100 HP (BOSS-50).
13. Sau Stomp x3 và Combo boss nghỉ 1.75 s, sau Đánh thường 0.6 s (BOSS-49). Vỡ giáp, mất mục tiêu hoặc boss chết giữa chuỗi thì chuỗi dừng ngay (BOSS-50). Runner tự động `tests/test_bulwark_combo_runner.tscn`; xem và chỉnh bằng mắt ở `tests/test_bulwark_attacks.tscn`.

Các test Overload, Retreat, ép x1 ở T-20, cảnh báo y% và retarget sau Overload của v1.7 đã xóa. Test Cuồng nộ, kháng boss với skill và đường thắng nằm ở nhóm "Frontline, XP, Skill, Cuồng nộ" (F10 đến F12, F14).

**Kinh tế, shop, save**

1. Wave 1 mặc định: 0 gold và hai trụ có sẵn (tutorial_done = true) hoặc tutorial xây hai trụ (tutorial_done = false). Gold cộng ngay khi từng quân chết, khớp WaveRewardTable, số quân diệt và nguồn kết liễu (GLD-06, GLD-12, RWD-07).
2. Tua tốc độ không đổi lượng gold. gold_pct_total chỉ áp lên gold từ quân và boss. Không có khoản gold cuối wave.
3. Thua giữa wave: gold và uy tín đã cộng theo từng quân giữ nguyên (không có phần chờ cộng hay buffer), không có uy tín hoàn thành wave của wave đang dở, waves_cleared không tăng (GLD-15, PRS-07).
4. prestige_gain với start_mult 1.0 khớp công thức, làm tròn xuống một lần. \[Should] Với start_mult 0.6 cũng khớp.
5. Shop MVP hiện 6 mục (FORT_HP, GOLD_PCT, CMD_HP, EMG_REPAIR, CMD_LEVEL_CAP, SELL_REFUND). Bốn mục hữu hạn của v2.0 tốn tổng cộng 1 720 danh vọng; SELL_REFUND 5 cấp giá 30 / 50 / 70 / 100 / 140. Nâng trần cấp mua lặp được, giá theo cấu hình (SHP-11, SHP-14, mục 3.10.1).
6. Mua từng cấp: không nhảy cấp, không mua khi thiếu tiền, bấm liên tục chỉ trừ một lần. Ghi save lỗi thì hoàn tác (SHP-05 đến 08).
7. Gold Hazard Trial cộng ngay khi từng quân trong phòng chết, nhân hệ số thưởng của wave; gold quân trên arena cũng cộng ngay khi chết; rời phòng không mất phần đã cộng (GLD-12, GLD-14, HZT-27).
8. \[Should] Nạp 2 buff, kích hoạt 1: kho trừ đúng 1, hết run hoàn lượt còn lại.
9. \[Should] BUFF_WARD bật, ép fortress_armor_pct = 60% bằng công cụ debug: raw 100 gây ceil(100 × 0.4 × 0.75) = 30. TRUE (cú rơi khỏi map) không bị giảm (DMG-05, mục 3.6.1, APL-03).
10. \[Should] Mở mốc 10 sau khi hoàn thành wave 10. Chơi từ mốc 10 lên wave 20 mở mốc 20 và ghi best_by_start\["10"] riêng.
11. Mất điện giữa wave 7 (hoặc khi đang ở Hazard Trial trong wave 7): lần mở sau tự chốt run theo waves_cleared và prestige_pending của lần ghi run_flag gần nhất (lúc wave 7 bắt đầu spawn, hoặc lúc boss chết nếu muộn hơn), thông báo một lần (FLOW-08, PRS-08, SAV-20).
12. Xóa endlesswar_save.json giữa lúc chơi: nạp từ endlesswar_save.bak. Hỏng cả hai: thông báo, giữ .corrupt.
13. Sửa checksum: chuyển .bak. save_version lớn hơn: từ chối nạp, không ghi đè (SAV-09). \[Should] Migrate không mất dữ liệu (SAV-07, SAV-08).
14. RunEnd: run_kills, run_gold_earned, bosses_defeated và loại tower gây nhiều sát thương nhất khớp số liệu chơi. run_kills và bosses_defeated cộng vào profile.stats, tăng profile.stats.total_runs thêm 1, đúng một lần, run_gold_earned và damage_by_tower_type không lưu (mục 3.2.4, BRW-06).
15. Mở hai phiên bản game cùng lúc: bản ghi sau thắng, không lỗi, save không hỏng (SAV-15).
16. Đổi đồng hồ hệ thống lùi và tiến giữa Run: cooldown, đồng hồ boss, timestamp save không bị ảnh hưởng (SAV-18).

**UI, input, âm thanh, tiếp cận**

1. Esc theo chuỗi: hộp thoại, panel, hủy chọn, Pause (INP-03).
2. Space khi nút UI còn focus: là Dodge, không kích hoạt nút (INP-04). Tab trong Run đổi chế độ (trừ trong Hazard Trial). E gần cổng Hazard vào phòng, gần trạm hồi là hold hồi máu, dùng được ở mọi lúc trong trận khi điều kiện đạt (HZT-18, HLT-20, HUD-37).
3. WASD theo vị trí phím vật lý (physical_keycode trong InputMap), đúng trên bố cục AZERTY. Esc và F1 không gán được. Tab Điều khiển hiển thị bảng phím chỉ đọc. \[Should] Rebind trùng phím hiện hộp thoại hoán đổi.
4. Slot sau tường vẫn click được ở Commander, tường mờ khi chỉ huy đứng sau. Aim đúng ở địa hình cao.
5. Ở x3 cảnh báo T1 hiện đủ thời gian thực. Tối đa 1 banner và 3 toast trong một cột ở góc dưới phải; toast sống 6.5 s, toast thứ tư đẩy toast cũ nhất ra, các toast không đè nhau (ALR-13, ALR-15).
6. Thanh máu quân không vượt 40 với 70 quân. Nhạc không đổi pitch ở x3, SFX lặp bị giới hạn.
7. \[Should] Cảnh báo T1 vẫn nghe rõ khi nhạc đang phát (ducking, AUD-05). MVP: âm T1 to hơn nhạc nền.
8. Đổi độ phân giải không xác nhận: tự hoàn sau 10 s. settings.cfg hỏng: game chạy mặc định, save nguyên vẹn.
9. Chữ tiếng Việt đúng dấu, không tràn khung ở 1280x720 đến 3840x2160 (LOC-02, LOC-03). \[Should] Đổi ngôn ngữ giữa Pause: chữ đổi ngay, không tràn khung.
10. Telegraph vẫn nhận biết bằng họa tiết (UI-05, FBK-06). Giảm nhấp nháy bật: không flash trắng, viền cảnh báo tĩnh. Mọi hiệu ứng không nhấp nháy quá 3 lần/giây (ACC-06). \[Should] Ba preset mù màu (ACC-01).
11. Chạy 30 phút liên tục: FPS và bộ nhớ trong ngưỡng ACP-01, ACP-04, ACP-05.
12. Bấm nút tua ba lần từ x1: tốc độ lần lượt là x2, x3 rồi x1. Phím 1–3 dùng cho kỹ năng.
13. Nút tua khóa khi Pause và trong intro boss; khi mở lại phải hiển thị đúng tốc độ thực (HUD-14).
14. Crossfade nhạc 1.5 s thời gian thực khi boss xuất hiện (nhạc chiến đấu sang nhạc boss) và khi đổi thời tiết (âm nền): không ngắt, không đổi pitch, chạy đúng khi Pause và ở x3 (AUD-06, AUD-11).
15. Tắt hết âm thanh vẫn nhận biết đủ: telegraph Stomp (vòng đỏ có họa tiết, thanh wind-up), hiệu ứng Cuồng nộ và banner ở T-30 và T-0 (ACC-09, ALR-03, ALR-04, ENR-05).
16. Mọi tín hiệu ở mục 6.9 tồn tại trong EventBus đúng tên và kiểu payload. HUD vẫn chạy khi chỉ nhận tín hiệu, không đọc trực tiếp node gameplay (UI-04, EVB-01 đến EVB-71; mã đã bỏ ở Phụ lục E). Không còn tín hiệu retreat_availability_changed, retreat_performed, summary_continue_requested, wave_start_requested.
17. Ở Commander, click một slot trống để mở panel Xây trong dock, click slot khác đổi mục tiêu, click lại đúng ô, trụ, trạm hoặc Thành (hoặc dấu ✕) để đóng panel đang xem; mỗi lúc chỉ một panel. Bấm V (hoặc avatar) rồi Esc để xem và đóng panel Nhân vật, nhân vật vẫn điều khiển được trong lúc xem (BLD-16, PNL-19, PNL-22).
18. Kiểm tra nút nâng cấp khi đủ vàng và thiếu vàng, nút Bán và Thu hồi khi được phép và khi bị khóa. Đọc được hành động, giá và lý do khóa ở 1280×720. Rê nút Nâng cấp thì số sẽ đổi hiện màu xanh chanh. Nâng cấp áp dụng ngay, Bán và Thu hồi yêu cầu xác nhận. Kiểm tra cùng trạng thái trên trạm hồi phục (PNL-17).
19. Cho Chỉ huy và Thành cùng xuống dưới 25% rồi hồi máu riêng từng đối tượng: viền mỗi thanh HP sáng đỏ phập phồng và tắt độc lập. Phá nhiều trụ cùng lúc chỉ để lại đổ nát. Hút cạn kho trạm thì billboard trạm đổi sang "Trạm hồi đã cạn", không có toast (HUD-27, HLT-22, HUD-37).

**Sửa thành (ba điều kiện, giới hạn lượt)**

1. Xuất phát ở wave 1: luôn 3/3 lượt, emg_repair_cd = 0. Run mới sau khi khôi phục run gián đoạn cũng 3/3 (STR-08, RUN-01). \[Should] Xuất phát ở mốc muộn cũng 3/3.
2. Đủ ba điều kiện (còn lượt, có Mithril, gần thành), dùng lần 1: còn 2/3, Mithril giảm 1, HP Fortress tăng emg_repair_heal_pct, hồi chiêu 60 s. Bấm R trong 60 s: từ chối với dòng "Không đủ lượt sửa", không tốn lượt, không tốn Mithril (REP-08, REP-09, CMD-11).
3. Cooldown chạy xuyên wave (dùng ngay trước khi wave mới spawn, sang wave sau vẫn còn), chạy cả trong PREP, đứng khi Pause và intro boss, không đổi khi tua x1/x2/x3 (theo game time).
4. Dùng hết 3 lượt: 0/3, nút tròn mờ, tooltip hiện "Không đủ lượt sửa" dù cooldown đã về 0 (REP-08, REP-09).
5. Fortress đầy HP: R và nút trong panel Fortress bị từ chối (FORTRESS_FULL), không tốn lượt, Mithril hay cooldown; panel hiện dòng cam "Thành đang đầy máu" (REP-10). Fortress thiếu ít hơn lượng hồi: tốn 1 lượt và 1 Mithril, HP kẹp ở max (CMD-13, FORT-03).
6. Từ 0/3 boss trên arena chết bằng bất kỳ cách nào: thành 1/3 ngay lúc boss chết, kể cả khi quân hộ tống và quân wave cũ còn sống (wave boss chưa clear); toast vàng "Sửa khẩn cấp +1 (1/3)". Boss bị Cuồng nộ rồi mới chết vẫn +1. Boss trong phòng Hazard chết: không cộng. Wave thường: không đổi (REP-11, BRW-10, ALR-24).
7. Đang 3/3 boss chết: vẫn 3/3, không bảo lưu. Đang 2/3 boss chết: 3/3. Lượt thưởng không reset emg_repair_cd (REP-11, BRW-10, BRW-08).
8. Thua đúng frame boss chết: không cộng lượt (WAVE-02, BRW-10). \[Should] Xuất phát ở mốc muộn: không tính bù các boss đã bỏ qua (STR-08).
9. Meta EMG_REPAIR cấp 0/1/2/3 hồi 20/23/26/29%. Không đổi được số lượt hay cooldown, không thể mua cấp vượt 3 (SHP-13, APL-04).
10. Từng điều kiện riêng: 0 Mithril thì từ chối với "Không đủ mithril (0)". Frontline đứng ngoài ReturnZone (bán kính 5 m) thì từ chối với "Hãy di chuyển đến gần thành trì để sửa chữa", bước vào vùng thì sửa được. Commander mode luôn tính là gần thành dù command_post cách tâm vùng khoảng 7.5 m. Chỉ huy trong Hazard Trial không gần thành. Thiếu cả ba điều kiện: tooltip, panel Fortress và fortress_repair_denied trả đủ ba lý do, không trừ gì. Pause hoặc intro boss: từ chối, không tốn gì (CMD-11, CMD-12, REP-09, REP-10, REP-12, EVB-66).
11. Nút tròn R và nút Sửa thành trong panel Fortress luôn cùng trạng thái và cùng kết quả (một hàm chung); bấm thành công thì một chấm lượt chuyển rỗng và số đỏ nổi "-1 Mithril" bay lên (REP-08, HUD-29, PNL-18, FBK-18).
12. Sửa thành theo % máu: Fortress 1050 HP, meta EMG_REPAIR cấp 0: một lần hồi floor(0.2 × 1050) = 210 HP và tốn đúng 1 Mithril (REP-08, mục 1.4).

**Frontline, XP, Skill, Cuồng nộ \[MVP]** (nhóm test mới của v1.8)

| # | Test | Liên quan |
| --- | --- | --- |
| F1 | Tower giết quân chưa bị chỉ huy đánh: nhận 40% xp_value. Chỉ huy đánh 1 đòn rồi tower giết: 125%. Chỉ huy giết: 125%. Quân bị cull: 0 XP | XP-02, XP-03 |
| F2 | Battle Cry và shockwave Deploy không bật cờ hit_by_commander. Tick vùng cháy Firebomb bật cờ ở tick đầu | XP-03, CMB-10 |
| F3 | Đường cong XP: xp_to_level(1..4) = 5, 9, 13, 17, cộng dồn ra tích lũy 5, 14, 27, 44, khớp xp_to_level (XP dư chuyển cấp, lên nhiều cấp liền thì nhiều lượt chờ, chọn lần lượt) | XP-04 |
| F4 | Aura: chỉ huy Frontline ở 11 m một Arrow, Arrow nhận sát thương nhân 1.2 (dealt_mult 1.2). Ở 13 m: không. Vào Commander: tắt trong ≤ 1 scan_interval. Stunned, Recalling, Deploying: tắt | FRT-01, FRT-04 |
| F5 | Vàng last-hit: Grunt wave 1 (gold_reward 8) do chỉ huy kết liễu (kiếm, skill, tick Burn hay Firebomb của chỉ huy) cho 8; tower hoặc Barricade kết liễu cho 8 × 0.35 = 2.8 vào gold_carry, ví tăng theo phần nguyên; Suicide Squad tự nổ, quân bị cull: 0. Ở Commander mode mọi kill tính như nguồn khác (0.35). Chỉ huy kết liễu có số nổi vàng và XP kiểu đặc biệt | FRT-07, FRT-08, RWD-07, GLD-11, GLD-12 |
| F6 | Nâng tower theo bậc: Cấp Chỉ huy 3 thì Arrow cấp 12 không nâng lên cấp 13 được (nút xám "Yêu cầu chỉ huy: cấp 4"), nhưng cấp 1 lên 12 không bị chặn. Cấp 4: nâng được tới cấp 24, cấp 25 xám tới cấp 8. Chỉ huy cấp 8, tower cấp 25 bị phá: xây lại RUINED cấp 25 được (BLD-07 không kiểm gating). Xây tạm cấp 1 rồi nâng lại cũng được vì cấp Chỉ huy không giảm | FRT-03, UPG-06, BLD-07 |
| F7 | Thẻ thưởng: RNG theo run_seed cho cùng 3 thẻ; không có hai thẻ trùng; skill đã max không xuất hiện; pool rỗng thì không hiện lá và lượt chờ bị bỏ; \[Should] Reroll không tốn lượt. Không có nút Bỏ qua | RWP-02, RWP-03, RWP-05 đến RWP-07, RWP-12 |
| F8 | Skill: phím 1-3 chỉ chạy ở Frontline; ở Commander không làm gì; cooldown đúng ở x1/x2/x3; Whirlwind 30 SLASH bán kính 3 m, Sword Wave 35, Firebomb (12/s BLAST) đúng bảng level; skill hủy recovery đòn kiếm | SKL-05, SKL-06, SKL-10..12 |
| F9 | StatBlock: Sharpness L3 +24% sát thương, Armored L3 armor 22% (trần 75% giữ), Lifesteal L3 hồi 3.5% commander_max_hp mỗi kill, \[Should] Focus L3 −18% cooldown skill chủ động | SKL-13..15 |
| F10 | Bulwark pha 1: Firebomb (BLAST) gây 100%, kiếm và Whirlwind 60%, Arrow không bắn (IMMUNE), Cannon 100% | DMG-01, DMG-02 |
| F11 | Cuồng nộ: boss_timer về 0 thì boss_enraged = true một lần, tốc độ × 1.3, nhịp × 1.3, sát thương × 1.5; không có sát thương TRUE, không tower nào thành RUINED, chỉ huy Commander HP không đổi. Diệt sau Cuồng nộ: boss_gold và boss_prestige × 0.5, vẫn +1 lượt sửa thành và 5 Mithril | ENR-01..06, BRW-02, BRW-10, BRW-12 |
| F12 | Boss chết đúng frame T=0: không Cuồng nộ. Fortress sập cùng frame: FORTRESS_DESTROYED | ENR-04, BOSS-27, BOSS-28 |
| F13 | Chiến lược AFK (bot đứng Commander, nâng tower tối đa có thể): đến wave 12 không vượt quá cấp tower cho phép bởi FRT-03, và Cấp Chỉ huy ≤ 0.65 × Cấp của bot Frontline cùng seed; tỷ lệ sống sót đến wave 15 thấp hơn bot Frontline ít nhất 20 điểm phần trăm (mục tiêu cân bằng, chỉnh qua tham số) | FRT-01..03, XP-02 |
| F14 | Đường thắng: tắt mọi tower, chỉ huy Frontline vẫn hạ được Bulwark wave 5 trong 2 × boss_timer (sau Cuồng nộ có thể thua, ghi lại tỉ lệ) | mục 2.8 |
| F15 | Làm tròn máu và DoT: Lifesteal cấp 1 với commander_max_hp 100 hồi cộng dồn 1.5 mỗi kill: HP hiển thị +1 sau kill đầu, +3 sau kill thứ hai. Firebomb cấp 1 ở level chỉ huy 0 với Tinh thông +12% gây tổng 53 sau 4 tick (13.44 mỗi tick, không phải 52). \[Should] Thẻ Bền thành tăng fortress_max_hp và hồi đúng lượng tăng | DMG-06, SKL-15, mục 1.4 |

**Pause, trần armor, tải quét (v1.3, cập nhật v3.0)**

1. Pause ở Commander mode: panel Tháp chỉ đọc, nút ưu tiên mục tiêu xám kèm tooltip, bấm không có tác dụng. Bỏ Pause rồi đổi: áp dụng sau retarget_delay 0.3 s (TIME-13, CMD-04, PNL-20).
2. Pause trong PREP có điều kiện và trong đếm ngược trước wave đầu: panel cũng chỉ đọc, không xây, nâng, bán, Thu hồi, sửa thành, chọn thẻ hay gọi wave kế tiếp được; ngoại lệ panel vũ khí theo TIME-13 (TIME-13, PNL-20).
3. Frontline, không Pause: vòng chọn tại slot không có ô ưu tiên mục tiêu; đổi ưu tiên chỉ qua panel Tháp ở Commander (CMD-01, TGT-03).
4. Trần armor: ở MVP chỉ có bị động Armored cộng armor chỉ huy (tối đa 22%), armor Fortress luôn 0%. Ép giá trị 90% bằng công cụ debug: kẹp về 75% cho chỉ huy và 60% cho Fortress (APL-03).
5. Tải quét: 7 tower và 70 quân ở x1, chi phí quét mục tiêu dưới 1 ms/frame, tower không gọi tính đường. Quân đổi nav_progress thì priority First đổi theo trong một chu kỳ quét (TWR-15, ACP-01).

**Camera (v1.9)**

| # | Test | Liên quan |
| --- | --- | --- |
| CM1 | Frontline: chỉ huy đứng giữa khung, thấy 12 đến 14 m mỗi bên. Chỉ huy chạy tới mép arena: camera bám có smoothing và không vượt camera_bounds của arena | CAM-01, CAM-04 |
| CM2 | Commander (camera góc trên xuống): WASD dịch camera, nhân vật không nhúc nhích. Dịch tới các mép arena: thấy được Fortress và cả ba lối spawn, giữ phím tiếp cũng không đi quá camera_bounds | CAM-02, CAM-03, CAM-04 |
| CM3 | Dịch camera ở Commander, Tab sang Frontline rồi Tab về Commander: camera ở focus mặc định, không giữ vị trí dịch cũ. C đưa focus về mặc định trong 0.3 s | CAM-07, CAM-08 |
| CM4 | Giữ W lúc Tab: sau khi đổi ngữ cảnh không có nhân vật trôi hay camera trôi cho đến khi nhấn lại. Khi vòng chọn tại slot, vòng chọn vũ khí hoặc hộp thoại đang mở, WASD không làm gì | CAM-10, INP-07 |
| CM5 | Chuyển khung mất 0.5 s thời gian thực ở x1, x2, x3 và không đổi khi Pause. Dịch camera vẫn hoạt động khi Pause | CAM-03, CAM-05, TIME-10 |
| CM6 | Sau khi dịch camera, bấm slot và aim bằng chuột vẫn trúng đúng vị trí dưới con trỏ | CAM-12, MSE-01, MSE-02 |
| CM7 | Intro boss: camera giữ nguyên khung, không lia tới boss; input camera (WASD, chuột ở góc nhìn thứ ba) bị chặn trong 2 s intro rồi chạy lại; T không tác dụng trong intro | CAM-21, CAM-20, BOSS-51, BOSS-52 |
| CM8 | Frontline ở Fortress bị đánh: HUD-10 hiện mũi tên mép khung chỉ về Fortress. Boss chưa vào khung: mũi tên boss | HUD-10 |
| CM9 | Vào Run: camera mặc định góc trên xuống và game không tự đổi góc nhìn sau đó (rời PREP hay sang wave đều giữ nguyên). T đổi sang góc nhìn thứ ba ở Frontline và Commander; vào rồi rời Hazard Trial thì về đúng lựa chọn trước khi vào, khung theo chế độ hiện tại | CAM-20, CAM-16 |

**Trạm hồi phục (v1.9)**

| # | Test | Liên quan |
| --- | --- | --- |
| HT1 | Hold: giữ E 1.0 s game time cạnh trạm có kho khi chỉ huy thiếu máu thì vào Healing. Ở x3, hold đủ sau khoảng 0.33 s thời gian thực. Nhả E trước 1.0 s: hold về 0 | HLT-20, TIME-10 |
| HT2 | Mỗi hành động hủy đều ngắt hold và ngắt Healing (di chuyển, Dodge, đánh, skill, Tab, nhận sát thương kể cả AoE, knockback, rời tầm, Pause). Sau khi hủy phải nhả rồi nhấn lại E mới hold lại. HP đã hồi giữ nguyên | HLT-04 |
| HT3 | Điều kiện: hold được ở mọi lúc trong trận, kể cả PREP có điều kiện; không hold được ở Commander mode, khi đầy máu, khi quá 3 m, khi trạm 0 HP, khi Pause hoặc trong Hazard Trial. Mở vòng chọn tại slot hoặc vòng vũ khí thì hủy hold. Billboard trạm hiện đúng trạng thái | HLT-20, HLT-04, HUD-37 |
| HT4 | Công thức: chưa có SKL-26, thiếu 100 HP, 300 kho: sau 10 s chỉ huy +100, trạm −200 (k 0.5). SKL-26 level 2 (20 HP/s, k 1.0): chỉ huy +200, trạm −200 sau 10 s. Kết quả giống nhau ở x1, x2, x3 (sai lệch dưới 1 HP) | HLT-06 |
| HT5 | Gần đầy máu: thiếu 3 HP ở k 0.5 thì trạm chỉ mất 6 HP, không hao thừa. Chỉ huy dừng ở commander_max_hp và Healing tự kết thúc | HLT-05, HLT-06 |
| HT6 | Kho về 0 (do hút hoặc do quân đánh): trạm thành RUINED, kênh dừng; hút cạn thì billboard đổi sang "Trạm hồi đã cạn" / "Không còn khả năng phục hồi", không có toast; bị phá chỉ hiện đổ nát theo ALR-07. Xây lại trạm cấp 1: 120 gold, kho đầy 300 | HLT-07, HLT-22, BLD-07 |
| HT7 | Không tự hồi: trạm 120 HP khi PREP có điều kiện bắt đầu vẫn 120 HP (thưởng PREP không hồi trạm), sang wave sau vẫn 120 HP. Sửa thành không đổi HP trạm. Trạm không xóa Slow hay Stun của chỉ huy | HLT-21, TWR-18, REP-13, CMB-15 |
| HT8 | Chuẩn hóa: ở wave 10 (dmg_mult 1.5265), đòn raw 17 gây 14. Ở wave 20 (2.3965), raw 40 gây 26. Hút máu không bị chuẩn hóa. Tối thiểu 1 | HLT-09 |
| HT9 | Giới hạn: xây trạm thứ ba bị từ chối kèm lý do. Hai trạm đều RUINED vẫn chiếm chỗ. Bán hoặc dọn một trạm RUINED thì xây được. Không đặt được trên slot WALL | HLT-01, HLT-02, BLD-09 |
| HT10 | Hai trạm cùng trong tầm: hút trạm gần nhất. Hết kho thì kênh dừng, phải hold lại để hút trạm còn lại | HLT-05, HLT-14 |
| HT11 | Tập trung quân: Grunt, Archer, Bulwark nhắm trạm theo bảng ETG như tower thường. Mỗi trạm tối đa 3 quân cận chiến đánh cùng lúc | HLT-10, CRD-01 |
| HT12 | Panel Tháp dùng cho trạm: ô ATK thay bằng hồi máu mỗi giây, không có ưu tiên mục tiêu; có Nâng cấp (cấp 36 hiện "MAX"), Bán, Thu hồi. Bán trạm còn 150/300 HP hoàn bằng một nửa mức hoàn của trạm đầy | PNL-17, UPG-03, SELL-05 |
| HT13 | Bỏ regen: Commander mode giữ nguyên HP (bất khả xâm phạm); PREP có điều kiện bắt đầu thì hồi prep_heal_pct (10%) commander_max_hp một lần, không có PREP thì không hồi. Passive Lifesteal vẫn hồi khi giết quân | CMD-10, WAVE-23, 3.5.7 |
| HT14 | Thẻ SKL-26 chỉ vào pool thưởng sau khi đã xây ít nhất một trạm trong run; sau đó không bị loại kể cả khi trạm bị phá hoặc bán | SKL-26, RWP-06, RUN |

**Tài khoản và bảng xếp hạng \[MVP rút gọn] (v1.9)**

| # | Test | Liên quan |
| --- | --- | --- |
| AC1 | Không mạng, hoặc online_enabled = false: game khởi động và chơi trọn vẹn như khách, nút online ẩn hoặc báo không kết nối, không lỗi console | ACCT-02, ACCT-12 |
| AC2 | Đăng nhập, đóng game, mở lại: phiên được khôi phục từ auth.cfg. Đăng xuất xóa auth.cfg. endlesswar_save.json không chứa token | ACCT-03, ACCT-04 |
| AC3 | Hai máy lệch revision: lấy bản revision cao hơn, hiện thông báo, bản kia giữ ở save.conflict.bak. \[Should] Hộp thoại chọn bản. Không tự gộp | ACCT-06 |
| AC4 | Ngắt mạng giữa lúc RunEnd: RunEnd và shop vẫn hoàn tất, yêu cầu gửi lại ở RunEnd hoặc mua shop kế tiếp, biểu tượng đúng trạng thái | ACCT-05, ACCT-07 |
| AC5 | Không gửi đồng bộ trong run (chỉ ở RunEnd và khi mua ở shop). Ghi save cục bộ vẫn dưới 50 ms khi đang đồng bộ | ACCT-05, ACP-06, ACP-08 |
| AC6 | Xếp hạng: hai tài khoản cùng waves_cleared thì run_elapsed nhỏ hơn xếp trên; trùng cả hai thì gửi trước xếp trên. Hạng của chính mình hiện dòng riêng khi ngoài top 50 | LBD-04, LBD-08 |
| AC7 | Không được tính điểm: tài khoản khách, run bắt đầu từ wave > 1, run khôi phục sau gián đoạn. Điểm lấy từ RunState, sửa max_wave_cleared trong endlesswar_save.json không đổi hạng | LBD-02, LBD-05 |
| AC8 | Máy chủ từ chối điểm vô lý (ví dụ 40 wave trong 100 s) và dữ liệu của tài khoản khác | LBD-06, ACCT-09 |
| AC9 | Lượt chơi thật nhanh nhất không bị từ chối: công cụ debug cho sát thương vô hạn, chơi wave 1 đến 10 ở x3, bấm wave kế tiếp ngay khi nút hiện, có vào Hazard Trial và Pause giữa trận. run_elapsed bằng tổng game time của cả run trừ lúc Pause và intro boss (sai số dưới 0.1 s), vẫn tăng khi ở Hazard Trial và trong PREP; chạy lại ở x1 với cùng run_seed thì run_elapsed lệch dưới 1 s so với lần x3. Máy chủ chấp nhận điểm. Gửi tay run_elapsed thấp hơn sàn của LBD-06 thì bị từ chối | RUN-03, WAVE-16, LBD-04, LBD-06 |

**Hazard Trial \[MVP] (v2.0)**

| # | Test | Liên quan |
| --- | --- | --- |
| HZ1 | Cổng luôn có trên arena. Chỉ huy tới gần cổng thì billboard E hiện kèm "Thưởng xN"; bấm E thì vào. Ở Commander, khi Pause, trong intro boss, khi vòng chọn hoặc hộp thoại đang mở, hoặc trong đếm ngược trước wave 1: không vào được. Vào rồi ra trong wave 4 thì billboard ghi "Đã dùng ở wave này", ô E mờ; wave 5 bắt đầu spawn (kể cả do bấm wave kế tiếp) thì vào lại được | HZT-17, HZT-18, HZT-19, HUD-37 |
| HZ2 | Hệ số thưởng: rút khi wave bắt đầu spawn, phân bố đều trên 2..5 qua nhiều seed, cùng run_seed và wave_index cho cùng hệ số; billboard hiện đúng hệ số trước khi vào | HZT-20, EVB-56 |
| HZ3 | Nhóm quân: x2, x3, x4, x5 lần lượt 5, 7, 8, 10 quân; wave có 3 loại thì nhóm có đủ cả 3 loại; cùng seed cùng nhóm. Máu quân nhân 1.5, 2, 2.5, 3 so với quân cùng loại ngoài map; sát thương nhân 1.15, 1.3, 1.45, 1.6 (hazard_damage_mult_step 0.15). Không sinh thêm quân sau nhóm đầu | HZT-21, HZT-22 |
| HZ4 | Không kẹp sát thương: đòn kiếm 80 lên quân trong phòng gây đủ 80 (nhân taken_mult như ngoài map) | HZT-25 |
| HZ5 | Thưởng theo từng quân: mỗi quân chết thì gold và XP (× hệ số) cộng ngay vào ví và thanh XP, Mithril rút theo mithril_drop_pct_basic hoặc mithril_drop_pct_other × hệ số. Rời phòng sau khi giết 2 con: giữ thưởng của 2 con, quân còn lại bị dọn ngay, toast vàng "Đã rời tháp" với ba dòng phụ "+m Mithril", "+g vàng", "+x XP" | HZT-27, HZT-28, GLD-14, XP-08, MTH-08, ALR-22 |
| HZ6 | Quân trong phòng không mang nhãn wave: không ảnh hưởng clear tuần tự, run_kills, prestige_pending hay độ bền vũ khí. Wave thật vẫn có đủ số quân của WaveScript | HZT-24, SPN-19 |
| HZ7 | Wave boss: nhóm gồm boss của wave và (N − 1) quân thường. Boss trong phòng không có dải tên, không có boss_timer; chết thì không rơi Mithril, không rơi vũ khí, không +1 lượt sửa thành; gold và XP nhân hệ số | HZT-23, BOSS-54, BRW-12 |
| HZ8 | Chết trong phòng: không phát commander_died, run không kết thúc; chỉ huy được đưa ra đúng chỗ đã vào, quân trong phòng bị dọn, thưởng đã nhận giữ nguyên. Máu ngoài = max(1, máu ngoài lúc ra − floor(0.30 × tổng sát thương bản sao đã nhận trong lượt)). Rời phòng lúc thấp máu cũng bị trừ cùng công thức | DEAD-13, HZT-28, HZT-29 |
| HZ9 | Trận chính chạy tiếp khi chỉ huy ở phòng: đồng hồ wave, quân và tower vẫn chạy; thanh HP Thành vẫn hiện; Fortress mất máu thì toast cam "Thành đang bị tấn công" tối đa 1 lần mỗi 10 s; Fortress vỡ khi chỉ huy ở phòng: thua FORTRESS_DESTROYED như thường | HZT-30, FORT-08, ALR-23, WAVE-25 |
| HZ10 | Intro boss bắt đầu khi chỉ huy ở phòng: phòng đứng cùng trận chính 2 s. Pause dừng cả phòng và trận chính | HZT-30, BOSS-52, HZT-12 |
| HZ11 | Trong phòng Tab không làm gì; không xây, Thu hồi, sửa vũ khí; đổi vũ khí được (F hoặc panel vũ khí) và ra phòng vẫn cầm cây đã đổi; chuột xoay góc nhìn thứ ba, pitch kẹp [-70°, +30°], cuộn chuột chỉ zoom vào đến 35%, camera không xuống dưới sàn. Esc mở Pause, không rời phòng. Bấm nút rời Hazard (84×84 cạnh nút tua) thì về đúng chỗ đã vào; nút rời không gọi wave kế tiếp | HZT-10, HZT-11, CAM-16, CAM-17, CAM-18, HUD-33 |
| HZ12 | Hiệu ứng trạng thái: Stun hay Slow nhận trong phòng nằm trên bản sao, không mang ra ngoài; phòng không có thời tiết và chỉ số thời tiết; Sniper trong phòng bắn chỉ huy, không gây chậm bắn. Lá thẻ thưởng hiện và chọn được trong phòng, tác dụng áp lên trạng thái bên ngoài | HZT-26, HZT-31, CMB-16, HZT-14, RWP-13 |
| HZ13 | Captain là con cuối trong phòng: nổ không giết bản sao thì phòng tự kết thúc (CLEARED) sau khi nổ xong; nổ đưa HP bản sao về 0 thì DIED với phạt máu của HZ8, thưởng của Captain vẫn giữ. Undead là con cuối đang nằm chờ hồi sinh: phòng chưa kết thúc cho tới lần chết thứ hai. hazard_trial_exited phát đúng một lần với reason CLEARED, LEFT hoặc DIED | HZT-28, HZT-16, EN-23, EN-26, EVB-55 |

**Vũ khí \[MVP] (v2.0)**

| # | Test | Liên quan |
| --- | --- | --- |
| WP1 | Đầu run chỉ có kiếm thường. Diệt Bulwark wave 5: ngay lúc boss chết owned_weapons có 2 cây và cây mới được tự cầm, thẻ vũ khí bay vào ô F, toast vàng "Nhận vũ khí X.", không kích hoạt hồi chiêu đổi vũ khí. Đến wave 25 có đủ 5 cây khác nhau; boss wave 30 không rơi gì. Cùng run_seed cho cùng thứ tự rơi. Thua đúng frame boss chết: không nhận | WPN-02, WPN-14, BRW-11, ALR-19, HUD-28 |
| WP2 | Trong combat bấm F: đổi sang cây kế tiếp trong túi, bỏ qua cây 0 độ bền; hồi chiêu 30 s bắt đầu. Bấm F lần nữa trong 30 s: từ chối, nút rung. Hết hồi chiêu thì đổi được. Giữ F ≥ 0.25 s: vòng chọn vũ khí có số ô bằng số vũ khí đang có, thả F trên ô nào thì chọn cây đó; thả ngoài ô hoặc chọn lại cây đang cầm thì không đổi, không tốn hồi chiêu. Mở panel vũ khí từ ô vũ khí của bảng nhân vật và trang bị: dùng chung hồi chiêu với F. Trong Hazard Trial đổi được như ngoài phòng; ra phòng vẫn cầm cây đã đổi | WPN-13, WPN-19, WPN-20, INP-11, PNL-21, PNL-24 |
| WP3 | Frost: đòn trúng làm chậm 20% trong 3 s, đánh lại làm mới thời gian, không cộng dồn. Lên Bulwark pha 1 bằng kiếm (SLASH 0.6) vẫn làm chậm | WPN-06, WPN-05, BOSS-01 |
| WP4 | Chain Lightning: 4 Grunt đứng cách nhau 1.5 m, đòn trúng con đầu thì 3 con nhận 20% sát thương cơ bản, con thứ tư không; đòn trong 5 s kế không mở chuỗi; không con nào trúng hai lần | WPN-07 |
| WP5 | Burn: tổng 50% sát thương cơ bản trong 5 s qua 5 tick; trúng lại ở giây 3 làm mới về 5 s, không cộng dồn lượng. Tick dùng dot_remainder | WPN-08, DMG-06 |
| WP6 | Rampage: HP 90%, 70%, 40%, 30% lần lượt cho dealt_mult +0, +0.10, +0.25, +0.50; cộng cùng Sharpness, áp cho kiếm và cả ba skill chủ động | WPN-09, DMG-06 |
| WP7 | Swift: attack_interval 0.45 s thành 0.30 s, sword_range 2.2 m thành 1.54 m, combo_window vẫn 0.35 s | WPN-10, CHAR-07 |
| WP8 | Sát thương hiệu ứng tính hit_by_commander và tính là đòn của chỉ huy khi xét kết liễu, mang damage_type của đòn kích hoạt; boss đang có resist = 0 với loại đó thì hiệu ứng không áp. Tia Chain và tick Burn không kích hoạt hiệu ứng lần nữa | WPN-04, WPN-05, XP-03, FRT-07 |
| WP9 | Độ bền: cây mới rơi có max_durability (40); mỗi quân chỉ huy kết liễu bằng cây đang cầm trừ đúng 1; quân do tower, Barricade giết hoặc quân tự nổ không trừ; kiếm thường không có độ bền; trong Hazard Trial không hao | WPN-15, WPN-16 |
| WP10 | Hư hỏng: độ bền về 0 thì tự về kiếm thường ngay, weapon_equipped phát với kiếm thường, không kích hoạt hồi chiêu; cây hư vẫn trong owned_weapons, F bỏ qua nó, vòng chọn hiện ô mờ có ổ khóa, panel vũ khí trang bị bị từ chối kèm "Vũ khí đã hư hỏng: sửa bằng Mithril trước khi trang bị." | WPN-17, PNL-21, PNL-24 |
| WP11 | Sửa: cây 0/40 với 2 Mithril, bấm Sửa hai lần: 10/40 rồi 20/40, Mithril 0, số đỏ nổi "-1 Mithril" mỗi lần. Cây 35/40 sửa thì kẹp 40/40. Cây đầy: từ chối "Độ bền đã đầy", không trừ Mithril. 0 Mithril: từ chối "Không đủ Mithril". Trong Hazard Trial: từ chối. Sửa được cây đang cầm | WPN-18, MTH-10, MTH-11, FBK-18 |
| WP12 | Ô F trên HUD: viền ô là thanh độ bền của cây đang cầm, khớp giá trị trong RunState, không hiện số; ô xám khi cây hư. Panel vũ khí hiện "hiện tại/tối đa" dưới icon (cam khi ≤ 30%, đỏ khi 0, kiếm thường "∞") | HUD-28, PNL-21 |
| WP13 | Độ bền chỉ trong run: run mới mọi cây (nếu có) không mang sang; run gián đoạn không khôi phục độ bền | WPN-12, RUN-01 |

**Quân mới và va chạm \[MVP] (v2.0)**

| # | Test | Liên quan |
| --- | --- | --- |
| NE1 | Assassin: tower không bao giờ chọn Assassin làm mục tiêu dù trong tầm; nổ Cannon nhắm con khác vẫn trúng Assassin trong vùng nổ; chỉ huy thấy ở opacity 0.5 và đánh được | EN-20 |
| NE2 | Suicide Squad tới tầm Barricade thì nổ sau wind-up: Barricade, tower và chỉ huy trong bán kính mất máu, quân khác không; quân nổ không cho gold, XP, kill. Bị giết trước khi nổ: không nổ, thưởng bình thường | EN-22 |
| NE3 | Captain bị diệt thì nổ tại chỗ và vẫn thưởng; bị cull thì không nổ | EN-23 |
| NE4 | Knight: đòn làm HP xuống 45% thì bất tử 5 s (tower bỏ mục tiêu, kiếm hiện IMMUNE), sau đó nhận sát thương bình thường; không bất tử lần hai. Đòn từ 60% về 0: chết luôn | EN-24 |
| NE5 | Brute ủi thẳng tới Fortress: không đổi mục tiêu khi bị Battle Cry hay khiêu khích; va Barricade trên đường gây impact_damage một lần rồi đi vòng tiếp; va chỉ huy hất văng, Dodge thì miễn | EN-25 |
| NE6 | Undead chết lần đầu: không có enemy_died, không thưởng, hồi sinh sau revive_delay với đầy máu và sát thương tăng; chết lần hai mới thưởng và tính kill | EN-26 |
| NE7 | Tắt va chạm: 20 Grunt cùng đi qua một điểm không đẩy nhau, vẫn chỉ 12 con đánh Fortress (slot đánh giữ nguyên). Sniper đứng ngoài tầm Arrow cấp 1 vẫn bắn được | EN-16, EN-19, CRD-01 |
| NE8 | Mỗi wave không quá 5 loại kể cả boss ở wave 1-30 (WaveScript) và ở wave 31-40 (thuật toán, nhiều seed) | SPN-14, EN-17 |

**Thắng, endless, tutorial và trụ có sẵn \[MVP] (v2.0)**

| # | Test | Liên quan |
| --- | --- | --- |
| VC1 | Boss wave 30 chết: mọi quân còn trên arena chết theo ngay (không rơi vàng, XP, uy tín, Mithril, không tính run_kills), victory_reached = true, run_victory phát một lần; panel thắng hiện, game không dừng, tự đóng sau 5 s hoặc khi bấm nút bỏ qua, đóng thì phát victory_continue_requested đúng một lần và trận sang endless (PREP 30 s sau boss tới wave 31). Panel có thời gian, danh vọng, hạ gục, cấp chỉ huy và hạng C/B/A theo thời gian hoàn thành; không có nút Chơi tiếp, không có dòng vũ khí. Không có thêm uy tín hay danh vọng | END-11, BOSS-55, SCR-23, PRS-02, EVB-44, EVB-46 |
| VC2 | Chết ở wave 30: RunEnd thua (DEFEAT), waves_cleared 29, panel thua tông đỏ "Thất bại ở wave 30", dòng lý do, năm ô số liệu và một mẹo chiến thuật. Fortress sập đúng frame boss wave 30 chết: thua đè thắng, không hiện màn thắng | END-08, WAVE-02, SCR-11 |
| VC3 | Chết ở wave 34 sau khi thắng: panel hết endless tông xanh "Bạn đã sống sót tới wave 34", không có dòng lý do và ô mẹo, có hạng A+ đến SSS theo số wave và ô kỷ lục ("Kỷ lục mới!" khi new_record), waves_cleared 33, run_result SURVIVED. Abandon ở wave 32 cũng là SURVIVED. Bảng xếp hạng nhận waves_cleared như thường | END-10, SCR-21, LBD-04 |
| VC4 | Đổi victory_wave trong GameConfig thành 10: thắng khi boss wave 10 chết, công thức scale dùng từ wave 11 | END-11, SCL-06 |
| VC5 | Boss wave 30 chết khi có 2 lượt chọn đang chờ: panel thắng và ba lá thẻ thưởng cùng hiện, game không dừng; chọn được thẻ cả trong lúc panel mở; panel tự đóng sau 5 s dù chưa chọn; lượt chờ giữ nguyên tới khi chọn. run_victory và victory_continue_requested mỗi tín hiệu phát đúng một lần, kể cả khi bấm nút bỏ qua đúng frame hết 5 s | END-11, SCR-23, RWP-10, RWP-12, EVB-44, EVB-46 |
| VC6 | Hạng màn thắng: run_elapsed 1320 s là A, 1321 s là B, 1680 s là B, 1681 s là C. Hạng endless: wave 30 và 34 là A+, 35 là S, 40 là S+, 50 là SS, 60 là SSS | SCR-23, SCR-21 |
| TU1 | Save mới (tutorial_done = false): run đầu không có trụ có sẵn, chỉ hai slot mặc định sáng, xây Arrow rồi Cannon miễn phí, đếm ngược trước wave 1 chỉ chạy sau khi xây xong hai trụ, tutorial_done = true được ghi save ngay. Gợi ý viết dạng mục tiêu (tiêu đề in đậm, các bước) | TUT-01, TUT-14, TUT-18, TUT-20, BLD-11, SAV-20 |
| TU2 | Run sau (tutorial_done = true): vào đếm ngược trước wave 1 đã có Arrow và Cannon cấp 1 ở đúng hai slot mặc định, 0 gold, không có gợi ý xây | mục 3.2.1, FLOW-06 |
| TU3 | Bỏ qua tutorial khi mới xây Arrow: game tự xây Cannon, tutorial_done = true. Thoát game trước khi xây xong: run sau chạy lại tutorial | TUT-08, TUT-10 |
| TU4 | Đăng nhập tài khoản đã có tutorial_done = true trên máy mới: sau đồng bộ, run kế tiếp có trụ có sẵn, không chạy tutorial | ACCT-04, TUT-17 |

**Bảng cân bằng \[MVP] (v2.0)**

| # | Test | Liên quan |
| --- | --- | --- |
| BL1 | Chạy công cụ dịch hai lần với cùng `balance.xlsx`: bộ `.tres` giống hệt, mỗi file có dòng chú thích sinh tự động | BAL-02, BAL-03 |
| BL2 | Xóa một ô trong sheet towers hoặc ghi số âm: công cụ báo đúng dòng, cột và không ghi file nào | BAL-06 |
| BL3 | Runner `test_balance_config_runner` pass với bảng chuẩn: đủ 36 cấp mỗi loại tower, đủ wave 1-30, mỗi wave ≤ 5 loại kể cả boss, wave boss có đúng một boss và ít nhất 1 hộ tống, spawn_duration mọi wave ≥ 15 s, năm vũ khí có max_durability > 0 (kiếm thường không có), không ô trống, không số âm. Sửa tay một `.tres` để thiếu cấp 36, hoặc đặt spawn_duration một wave 12 s: runner fail | BAL-05 |
| BL4 | Wave 31 trở đi đọc ScaleConfig, không đọc WaveScript; hệ số wave 30 của bảng khởi điểm và công thức ở wave 31 liền mạch | BAL-04, SCL-06 |

**Luồng wave liền mạch \[MVP] (v3.0)**

| # | Test | Liên quan |
| --- | --- | --- |
| WF1 | Vào Run: đếm ngược opening_countdown (30 s game time) trước wave 1, nút wave kế tiếp hiện ngay; bấm nút thì wave 1 spawn ngay. Để yên thì wave 1 spawn đúng lúc hết 30 s. Đếm ngược này không có thưởng PREP | WAVE-14, WAVE-16 |
| WF2 | Đồng hồ wave thường = spawn_duration(w) + wave_clock_extra (30 s): wave 1 (spawn_duration 15 s) có đồng hồ 45 s, wave thường có spawn_duration 29.5 s có đồng hồ 59.5 s. Hết giờ mà quân cũ còn sống: wave kế spawn, quân cũ vẫn đi tiếp | WAVE-15, SPN-15 |
| WF3 | Nút wave kế tiếp ở wave thường: ẩn khi wave_elapsed < 30 s, hiện từ giây 30; bấm thì wave kế spawn ngay, đồng hồ tính lại từ đầu theo wave mới, toast vàng "Wave kế tiếp đã được gọi"; không cộng gold, XP hay uy tín; bấm nhiều lần liên tiếp mỗi lần gọi đúng một wave. Bấm đúng frame đồng hồ hết: chỉ một wave spawn | WAVE-16, HUD-32, ALR-25, EVB-57, EVB-58 |
| WF4 | Bấm wave kế tiếp trong PREP có điều kiện: PREP kết thúc ngay, thưởng PREP đã nhận giữ nguyên; trong Pause hoặc intro boss nút không bấm được | WAVE-16, WAVE-23, TIME-13 |
| WF5 | Báo wave sắp ra: 5 s cuối của đồng hồ wave thường (kể cả khi đang PREP), của đếm ngược trước wave 1 và của PREP 30 s sau boss, khối số wave nháy đúng 5 nhịp, wave_warning phát 5 lần (seconds_left 5..1); gọi sớm thì không nháy và không phát. Mỗi lần sang wave mới (kể cả gọi sớm) nhãn "Wave N / 30" phóng to rồi thu về một lần. HUD không có đồng hồ đếm ngược | WAVE-17, HUD-30, EVB-59 |
| WF6 | Wave boss: không dùng đồng hồ wave; nút wave kế tiếp ẩn suốt wave boss (kể cả pha hộ tống trước khi boss ra) và khi đang chờ map sạch sau boss; hộ tống spawn trải theo spawn_duration; boss xuất hiện tại BossSpawnPoint ngay sau hộ tống thứ ceil(N/2); không wave nào spawn khi boss còn sống dù chờ quá 300 s | WAVE-18, SPN-18, BOSS-53 |
| WF7 | Boss chết khi map sạch: PREP sau boss 30 s bắt đầu ngay, có thưởng PREP, nút wave kế tiếp hiện ngay. Boss chết khi còn hộ tống hoặc quân wave cũ: không có đếm ngược nào chạy, nút wave kế tiếp ẩn; quân cuối chết thì PREP sau boss bắt đầu với đủ 30 s. Hết 30 s PREP thì wave kế spawn | WAVE-19, WAVE-22, BOSS-53 |
| WF8 | Intro boss đóng băng tất cả: trong 2 s intro, vị trí chỉ huy, quân, boss, đồng hồ wave, boss_timer, cooldown skill, hồi chiêu sửa thành, hồi chiêu đổi vũ khí và cửa sổ Thu hồi không đổi; input gameplay bị bỏ; Esc mở Pause; run_elapsed không tăng; tốc độ về x1 rồi hết intro tự trả lại đúng mức đã chọn (x2 hoặc x3). Dải chạy đủ 2 s | BOSS-51, BOSS-52, TIME-12, TIME-14, RUN-03, SCR-22 |
| WF9 | Nhãn wave và clear tuần tự: còn 1 quân wave 1 thì wave 2 chưa clear dù quân wave 2 đã chết hết; quân wave 1 chết thì wave 1 và wave 2 clear cùng lúc, wave_cleared phát theo thứ tự 1 rồi 2, mỗi wave đúng một lần. waves_cleared luôn bằng wave cao nhất đã clear, không nhảy cóc | WAVE-20, EN-29, EVB-53 |
| WF10 | Quân lẻ theo từng wave: quân wave 3 còn sống khi wave 5 đang chạy được tính mốc 60/240/300 s từ lần spawn cuối của wave 3, không phải wave 5; cull ở 300 s chỉ áp quân wave 3 | WAVE-21, EN-30, NAV-13 |
| WF11 | PREP có điều kiện: quân cuối trên map chết khi đồng hồ wave còn 9 s thì 9 s đó là PREP và prep_started phát một lần; còn 1 s cũng là PREP. Wave clear trong lúc wave sau đã có quân trên map: không có PREP | WAVE-22, EVB-60 |
| WF12 | Thưởng PREP nhận một lần khi PREP bắt đầu: chỉ huy hồi 10% commander_max_hp, mọi tower (trừ trạm hồi và slot RUINED) hồi 35% max_hp, uy tín hoàn thành wave 2 + floor(w/5) của wave cao nhất vừa clear. Gọi wave kế tiếp rồi lại dọn sạch trong cùng đồng hồ mới: thưởng theo PREP mới, không nhân đôi cho cùng wave đã clear | WAVE-23, TWR-18, PRS-09, HLT-21 |
| WF13 | Viền quân tồn đọng: wave 4 spawn khi còn quân wave 1, 2, 3: quân wave 3 viền vàng, wave 2 viền cam, wave 1 viền đỏ; quân của wave đang spawn không viền. Màu đọc từ material trong art/materials | WAVE-24, EN-31, FBK-16 |
| WF14 | Ghi run_flag: khi wave bắt đầu spawn (kể cả gọi sớm) và khi boss trên arena chết; không ghi khi wave clear hay khi PREP bắt đầu; mỗi lần ghi không làm khựng khung hình | FLOW-08, SAV-20 |
| WF15 | run_elapsed tính game time cả run (kể cả PREP và lúc chỉ huy ở Hazard), không tăng khi Pause và trong intro boss | RUN-03, LBD-04 |

**Xây dựng trong trận \[MVP] (v3.0)**

| # | Test | Liên quan |
| --- | --- | --- |
| BD1 | Xây, nâng cấp, bán, Thu hồi, dọn đổ nát được trong combat và khi boss còn sống; khi Pause, trong intro boss hoặc khi chỉ huy ở Hazard Trial thì từ chối, không tốn gold | BLD-13, CLR-05, SELL-08 |
| BD2 | Xây trên ô grid khi có quân đứng trong ô hoặc trong 1.5 m quanh ô: từ chối ENEMY_IN_CELL. Quân đi vào ô sau khi mở vòng Xây nhưng trước khi xác nhận: kiểm lại lúc xác nhận và từ chối, gold không đổi | BLD-15, BLD-12 |
| BD3 | Commander: click slot trống mở panel Xây trong dock, click tower mở panel Tháp, click slot đổ nát mở panel Xây với dòng "<tên> <bậc> · xây lại" đứng đầu (giá bằng tổng giá các cấp) và nút "Dọn đổ nát · Miễn phí". Frontline: click không mở panel | BLD-16, MSE-11, PNL-16 |
| BD4 | Frontline: đứng cách tâm slot trong slot_wheel_range và giữ G ≥ slot_wheel_hold (0.25 s) thì vòng 4 ô hiện; đứng xa hơn hoặc nhả trước 0.25 s thì không. Slot trống: chỉ ô Xây dùng được, Nâng cấp, Bán, Thu hồi khóa (mờ, ổ khóa, ẩn số vàng). Slot có tower: ô Xây khóa. Slot đổ nát: ô Xây vẫn ghi "Xây", ô Bán đổi thành "Dọn đổ nát", Nâng cấp và Thu hồi khóa. Tower cấp 36: ô Nâng cấp khóa. Thiếu gold: ô Nâng cấp khóa | BLD-17, PNL-23, INP-12 |
| BD5 | Vòng Xây: bốn ô Tháp cung, Tháp pháo, Barricade, Trạm hồi kèm giá cấp 1 (20, 50, 80, 120 theo dữ liệu khởi điểm); loại không đủ gold hoặc không hợp loại slot thì mờ, có ổ khóa, ẩn giá; rê vào ô hiện vòng tầm xem trước; giữa vòng ghi "Xây trụ" và số gold đang có; bấm ô giữa quay lại vòng chính; Esc đóng vòng | BLD-18, PNL-23 |
| BD6 | Góc nhìn thứ ba: có tâm ngắm giữa màn hình; mở vòng thì con trỏ hiện, đóng vòng thì con trỏ khóa lại | INP-13, PNL-23 |
| BD7 | Bán: tower đầu tư 100 gold bán được 90; mua SELL_REFUND cấp 1..5 thì 91..95; không vượt 95% dù ép cấp 6 bằng công cụ debug. Thu hồi không đổi theo Hoàn vốn | SELL-01, SHP-14, APL-02 |
| BD8 | Thu hồi: xây Tháp cung 20 gold, trong 30 s chưa bắn phát nào: Thu hồi hoàn 20. Tháp đã bắn một phát, hoặc quá 30 s, hoặc Barricade đã mất HP: ô Thu hồi khóa (lớp phủ biến mất, ổ khóa). Nâng cấp trong cửa sổ rồi Thu hồi: hoàn đủ invested_gold. Cửa sổ đứng khi Pause và intro boss. tower_reclaimed phát một lần | SELL-10, PNL-17, EVB-67 |
| BD9 | Ô Thu hồi trong vòng chọn: lớp phủ quét từ mép ngoài vào trong 30 s, không hiện số giây; panel Tháp có vạch mảnh dưới nút Thu hồi chạy hết 30 s thì nút biến mất | PNL-23, PNL-17, ACC-10 |
| BD10 | Trụ có sẵn bán được từ lúc wave 3 bắt đầu spawn (kể cả khi gọi sớm); không bao giờ Thu hồi được | SELL-09, SELL-10 |
| BD11 | Thưởng PREP hồi 35% max_hp của Tháp cung đang 40/200 thành 110/200; tower đầy máu giữ nguyên; trạm hồi không đổi | TWR-18, HLT-21 |
| BD12 | Hai tổng công trình: đủ 3 công trình trên grid và 4 tower WALL thì tổng 7; Thu hồi một công trình trên grid thì trả lại chỗ, xây thêm được một | GRID-04, TWR-15, HLT-02 |

**Thẻ thưởng \[MVP] (v3.0)**

| # | Test | Liên quan |
| --- | --- | --- |
| RC1 | Lên cấp trong combat: game không dừng, ba lá úp nhô lên nửa lá ở giữa đáy màn hình rồi lật lần lượt; không có số lượt chờ trên HUD; vòng XP sáng neon và dòng "LV UP" hiện trên avatar, không có toast lên cấp | RWP-10, XP-07, HUD-26, HUD-35 |
| RC2 | Rê chuột vào lá thì lá nâng lên hết cỡ; click lá chủ động thì lá bay vào đúng ô skill ghi trên lá ("Chủ động · ô N"), ô lóe sáng, skill dùng được ngay; click lá bị động thì lá bay vào avatar; hai lá còn lại rút xuống. Phím 1-3 không chọn lá | RWP-11, SKL-27, INP-06 |
| RC3 | Lên 3 cấp liền: chọn xong lượt đầu thì bộ 3 lá của lượt kế nhô lên ngay, lần lượt đủ 3 lượt. Không có nút Bỏ qua; để yên 10 phút game time lượt chờ vẫn còn | RWP-10, RWP-12 |
| RC4 | Khi Pause lá chỉ đọc (không chọn, không Reroll); Esc mở Pause, không đóng lá. Lá vẫn hiện và chọn được khi chỉ huy ở Hazard Trial. Thanh máu boss nằm ngay trên các lá, lá luôn vẽ trước thanh máu kể cả khi đang hạ | RWP-13, HUD-35, HUD-36 |
| RC5 | Góc nhìn thứ ba: Alt hiện con trỏ để click lá; đóng mọi panel cần con trỏ thì con trỏ tự khóa lại; Alt khóa lại được cả khi panel đang mở | RWP-11, INP-13 |
| RC6 | Tab Kỹ năng của panel Nhân vật: nhóm Chủ động và Bị động (thẻ chỉ số nằm trong Bị động, cấp theo ba chấm); bấm một dòng mở mô tả và chỉ số cấp hiện tại, chỉ số đổi ở cấp kế tiếp hiện "→ giá trị" xanh chanh; kỹ năng hợp nhất có dòng "Hợp nhất từ A + B". Nhận kỹ năng mới thì danh sách cập nhật ngay, không pause | SKL-28, PNL-22 |

**Vàng last-hit, Mithril, uy tín \[MVP] (v3.0)**

| # | Test | Liên quan |
| --- | --- | --- |
| MT1 | Nguồn kết liễu: kiếm, skill, tick Burn và vùng cháy Firebomb của chỉ huy → HERO; Tháp cung, Tháp pháo, Barricade → TOWER; Suicide Squad tự nổ, quân bị cull, quân chết theo boss wave 30 → OTHER, không có vàng kết liễu. enemy_died mang killer_source và gold_reward đã áp tỉ lệ | GLD-11, RWD-07, EVB-54 |
| MT2 | gold_carry: 10 Grunt (gold_reward 4) bị tower kết liễu cho tổng 14 gold (10 × 1.4), không phải 10 × floor(1.4) = 10; ví tăng ngay theo từng quân | GLD-12, mục 1.4 |
| MT3 | Gold boss theo last-hit: boss_gold 100, chỉ huy hay tower kết liễu đều cho 100; sau Cuồng nộ nhân thêm 0.5; nhân (1 + gold_pct_total) sau cùng | GLD-13, BRW-01, BRW-02 |
| MT4 | Uy tín từ quân và boss cộng ngay khi chết; uy tín hoàn thành wave chỉ cộng khi PREP bắt đầu, một lần, theo wave cao nhất vừa clear; wave clear mà không có PREP thì không có khoản này | PRS-07, PRS-09, WAVE-23 |
| MT5 | Mithril rơi: mỗi boss trên arena và trong phòng Hazard rơi đúng 3. Qua 10 000 lần rút với nhiều seed, Grunt và Archer rơi khoảng 1%, loại khác khoảng 2% (sai số thống kê); cùng run_seed và wave cho cùng kết quả; quân tự nổ và quân bị cull không rút; trong Hazard tỉ lệ nhân hệ số của wave | MTH-08, RWD-08, BRW-12 |
| MT6 | Giao dịch Mithril nguyên tử: bấm sửa thành và sửa vũ khí cùng frame khi chỉ có 1 Mithril: đúng một giao dịch thành công, Mithril không âm, mithril_changed phát đúng | MTH-11, MTH-09, MTH-10 |
| MT7 | Mithril chỉ trong run: run mới bắt đầu với 0 Mithril; save không chứa Mithril | MTH-01, RUN-01 |
| MT8 | Save cũ không có khóa SELL_REFUND: nạp được, cấp mặc định 0 | SHP-14, SAV-20 |

**Hiệu ứng trạng thái \[MVP] (v3.0)**

| # | Test | Liên quan |
| --- | --- | --- |
| ST1 | Chỉ huy đứng trong vũng độc Centipede: tốc độ giảm 40%; rời vũng thì Slow hết sau tối đa 3 s; đứng lâu trong vũng chỉ làm mới, không cộng dồn | CMB-12, CMB-13 |
| ST2 | Hai nguồn cùng hiệu ứng khác cường độ: giữ cường độ mạnh nhất; thời gian làm mới khi thời lượng mới dài hơn thời gian còn lại; luôn kẹp ở tối đa | CMB-12 |
| ST3 | Stomp làm chỉ huy Stun tối đa 1.5 s, hết Stun thì miễn 3 s; Stomp trúng lại trong lúc miễn: không Stun | CMB-14 |
| ST4 | Dodge, trạm hồi, đổi vũ khí, chuyển chế độ không xóa Slow hay Stun. Commander mode không nhận hiệu ứng mới | CMB-15, HLT-21 |
| ST5 | Sniper bắn trúng Tháp cung: tốc bắn giảm 30% trong 5 s; trúng lại chỉ làm mới thời gian; Sniper bắn chỉ huy, Barricade hay Fortress: không gây hiệu ứng | TWR-19, EN-28 |
| ST6 | Hiệu ứng chạy theo game time: đúng ở x1, x2, x3, đứng khi Pause và intro boss. status_effect_changed phát khi bật và tắt; HUD hiện icon trạng thái của chỉ huy kèm quạt đếm ngược | CMB-17, HUD-38, EVB-69 |
| ST7 | Test Frost, Burn của vũ khí và Stun hiện có vẫn pass | WPN-06, WPN-08, CMB-14 |

**Thẻ nguyền rủa \[MVP] (v3.0)**

| # | Test | Liên quan |
| --- | --- | --- |
| MD1 | Trước wave 21 không bao giờ rút thẻ nguyền rủa; wave boss không bao giờ rút; từ wave 21 (kể cả endless) tỉ lệ khoảng 10% qua nhiều seed; mỗi wave tối đa 1 thẻ; cùng run_seed và wave cho cùng kết quả; hai thẻ có cơ hội bằng nhau | MOD-01 |
| MD2 | Chỉ quân của wave rút được thẻ mang modifier, gắn lúc spawn, giữ tới khi chết; quân wave khác đang trên map không đổi; boss, hộ tống và quân Hazard không bao giờ mang | MOD-03 |
| MD3 | Linh hoạt: tốc độ quân +25% (nhân cùng speed_mult, Frost, thời tiết). Bền bỉ: đòn từ tower gây 80% sát thương, đòn của chỉ huy gây 90% | MOD-04, DMG-06 |
| MD4 | Quân mang modifier có hào quang dưới chân hoặc icon trên đầu theo màu thẻ, vẫn phân biệt được khi đồng thời bị viền tồn đọng; không có toast | MOD-05, FBK-17 |
| MD5 | Thẻ nguyền rủa lật sau cùng trong lượt rút của bộ bài, ghi số wave, không gộp với thẻ cùng loại của wave khác, rời xấp khi quân cuối của wave đó chết | MOD-06, HUD-31 |

**Thời tiết \[MVP] (v3.0)**

| # | Test | Liên quan |
| --- | --- | --- |
| WT1 | Wave 1-5 không có thời tiết. Thời tiết đổi khi wave 6, 11, 16, 21, 26 bắt đầu spawn, chọn ngẫu nhiên không trùng kiểu vừa có (RNG theo run_seed và wave_index, cùng seed cho cùng chuỗi); đổi chuyển dần, không giật cảnh; weather_changed phát một lần mỗi lần đổi | WTH-01, WTH-02, EVB-70 |
| WT2 | Mưa: Burn của Xích Tiêu Kiếm kéo dài 2.5 s thay 5 s, sát thương mỗi tick giữ nguyên. Sương mù: tầm mọi tower × 0.85. Bão cát: tầm Tháp cung × 0.90, tốc độ quân × 0.90. Trăng máu: sát thương và tốc độ quân × 1.10. Hết kiểu thì mọi chỉ số về như cũ | WTH-04, TWR-20 |
| WT3 | Chỉ số áp cho mọi quân trên arena kể cả boss; nhân với Frost, Linh hoạt và cấp tower, không thay thế | WTH-03, WTH-04, SCL-05 |
| WT4 | Vào Hazard Trial: phòng không có thời tiết và không có chỉ số thời tiết; arena vẫn giữ thời tiết; rời phòng thì hiệu ứng hình và âm của arena như cũ | WTH-03, HZT-31, AUD-11 |
| WT5 | Bật thời tiết nặng nhất với 70 quân: vẫn ≥ 50 FPS trên PC và web; telegraph vẫn nổi hơn nền Trăng máu; số hạt và lớp sương theo giới hạn hạt trong tab Đồ họa | WTH-07, ACP-09, FBK-06, SET-07 |

**Nhiều điểm spawn \[MVP] (v3.0)**

| # | Test | Liên quan |
| --- | --- | --- |
| SP1 | test_arena_layout: arena có đúng 3 vùng spawn trong group spawn_zone (SpawnMain cũng trong spawn_zone_main), mỗi vùng nằm trên phần đi được; Grunt sinh ở mọi vùng đều tới cổng; không đường nào vượt tường thành | SPN-16 |
| SP2 | Wave 1-3 chỉ sinh ở lối chính; từ wave 4 mỗi wave thường sinh toàn bộ ở một lối theo RNG của wave, cùng run_seed cho cùng lối; wave boss: boss và hộ tống chỉ ở lối chính | SPN-17 |
| SP3 | Dấu hiệu báo lối của wave tới bật trong lúc đồng hồ wave hiện tại chạy (kể cả PREP, PREP mở đầu và PREP sau boss), tắt khi wave đó sinh xong quân | SPN-17 |
| SP4 | Hai wave sinh cùng lúc (gọi sớm khi wave trước chưa sinh xong): hai spawn_queue chạy song song, mỗi quân mang đúng nhãn wave của mình, tổng quân sống không vượt 70 | SPN-19, EN-29 |

**HUD, panel và thông báo mới \[MVP] (v3.0)**

| # | Test | Liên quan |
| --- | --- | --- |
| HD1 | Chỉ Pause (USER), panel vũ khí và intro boss đặt lý do pause; panel thắng, thẻ thưởng, hộp xác nhận Bán/Thu hồi, dock panel, vòng chọn không dừng game | UI-08, TIME-14 |
| HD2 | Hai thanh HP: số máu chỉ hiện khi rê chuột lên thanh; mất máu thì thanh nhảy ngay, phần chênh lệch phủ lớp trắng rồi trượt; dưới 25% viền thanh sáng đỏ phập phồng; cả hai thanh vẫn hiện khi chỉ huy ở Hazard Trial | HUD-27 |
| HD3 | Nút tròn sửa thành: đủ ba điều kiện thì sáng; thiếu thì mờ, rê chuột hiện tên "Sửa thành (R)", chỉ các dòng điều kiện còn thiếu và dòng giá; thành đầy thì dòng giá đổi thành "Thành đang đầy máu". Bấm khi thiếu: nút rung, bảng hiện thêm 2.2 s. Ở Commander dòng "gần thành" không bao giờ hiện | HUD-29, PNL-18, REP-09 |
| HD4 | Icon cạnh số wave: đầu lâu trắng ở wave thường; đầu lâu đỏ hai sừng từ wave ngay trước wave boss tới hết wave boss; mọi chữ hiển thị là "Wave", không "Đợt" | HUD-30, UI-03 |
| HD5 | Bộ bài wave: wave bắt đầu spawn thì thẻ loại quân rút ra (tối đa 5), lật cách nhau khoảng 0.45 s, bay vào xấp; không chặn di chuyển, đánh hay xây; bấm bỏ qua chỉ còn đốm sáng bay vào. Thẻ cùng loại với thẻ cũ thì cộng số vào thẻ cũ; số trên thẻ là số quân loại đó còn lại (đang sống hoặc chờ spawn), giảm khi quân chết, về 0 thì thẻ rời xấp; danh sách khi rê tối đa 8 thẻ, quá 8 thì bỏ thẻ nguyền rủa cũ nhất. Thông tin khớp wave thật | HUD-31, EVB-62 |
| HD6 | Dock bên phải: mỗi lúc một panel (Fortress, Xây, Tháp, Nhân vật), không có hàng tab, mỗi panel có dấu ✕; panel Tháp theo thứ tự máu, tên kèm bậc La Mã, cấp, ATK/Máu tối đa/Tầm, Nâng cấp, Bán và Thu hồi, ưu tiên mục tiêu; bấm nhanh nút ưu tiên đổi vòng FIRST/NEAREST, giữ khoảng 0.25 s mở danh sách | PNL-17, PNL-19 |
| HD7 | Billboard E: cổng Hazard ghi "Hazard Trial" / "Vào phòng thử thách" và hệ số thưởng, đã dùng thì "Đã dùng ở wave này"; trạm hồi ghi "Giữ để hồi máu" và kho còn lại, giữ E thì thanh giữ chạy dưới chữ; chỉ hiện khi chỉ huy tới gần. Không còn panel trạng thái trạm trên HUD | HUD-37, HLT-22 |
| HD8 | Toast: một cột góc dưới phải, cam là cần chú ý, vàng là tin thường, tối đa 3, mỗi toast sống 6.5 s. Không còn toast lên cấp, wave boss sắp tới, lộ lõi, trạm cạn, hết giờ chuẩn bị, tự hạ tốc độ | ALR-13, ALR-22 đến ALR-26 |
| HD9 | Banner Boss cuồng nộ hiện 3 s khi boss_timer về 0; toast cam "Boss sắp cuồng nộ" ở mốc cảnh báo; viền thanh máu boss đổi đỏ thẫm phát sáng khi Cuồng nộ; icon miễn nhiễm dưới thanh máu boss | ALR-03, ALR-04, ENR-05, HUD-36, BOSS-13 |
| HD10 | Icon trạng thái, icon thời tiết (tooltip ghi chỉ số) và dấu hiệu PREP có điều kiện có trên HUD khi có (vị trí theo Phụ lục C) | HUD-38, HUD-39, HUD-40 |
| HD11 | Số nổi: chỉ huy kết liễu thì số vàng và XP có kiểu riêng; sửa thành và sửa vũ khí hiện số đỏ "-1 Mithril"; tắt số nổi trong Settings vẫn giữ số last-hit của chỉ huy | FBK-15, FBK-18, SET-03 |
| HD12 | test_alerts_and_wave_preview, test_run_flow_screens, test RunEnd, test_fortress_panel và test panel vũ khí sửa theo bố cục mới và pass | SCR-11, SCR-21, SCR-23, PNL-18, PNL-21 |

**Tín hiệu, dữ liệu và hiệu năng \[MVP] (v3.0)**

| # | Test | Liên quan |
| --- | --- | --- |
| EV1 | fortress_repair_denied trả đủ mọi lý do thiếu cùng lúc (NO_CHARGE, NO_MITHRIL, NOT_NEAR_FORTRESS) và lý do khác (PAUSED, FORTRESS_DOWN, FORTRESS_FULL) | EVB-66, REP-09, REP-10 |
| EV2 | GameConfig nạp đủ tham số mới với giá trị khởi điểm (opening_countdown 30, wave_clock_extra 30, next_wave_min_age 30, post_boss_prep 30, boss_intro_duration 2, sell_refund_pct 0.90, prep_heal_pct 0.10 ở CharacterStats...); không còn đọc clear_mult, mithril_repair_pct, hazard_damage_cap_pct | 6.3, 6.4, DAT-05 |
| EV3 | ACP-09: thời tiết nặng nhất, 70 quân có viền tồn đọng và hào quang thẻ nguyền rủa, bộ bài wave đang rút, ba lá thẻ thưởng: ≥ 50 FPS trên PC và bản web | ACP-09 |
| EV4 | Không file `*.gdshader` nào dùng `instance uniform` | ACP-10 |

## 7.2 Định nghĩa "Hoàn thành" (Definition of Done)

Chạy đúng ở x1, x2, x3; có test case tương ứng; không lỗi console; giá trị chỉnh được qua Resource hoặc CSV; không chuỗi viết cứng.

## 7.3 Lịch nghiệm thu

| **Tuần** | **Mốc chức năng** | **Chính** |
| --- | --- | --- |
| 1-5 | Đã hoàn thành: repo, scene, EventBus, GameConfig, blockout, combat cơ bản, Grunt/Archer/Brute, 14 slot, Arrow/Cannon/Barricade, luồng xây, Battle Cry, aggro | Cả nhóm |
| 6 (19-25/10) | Họp chốt v1.9 và bảng phân công v3. TimeManager, input edge, chết/hồi, sinh wave theo bảng, targeting 2 priority, AttackSlot, Aura Tiền tuyến, panel Tower, thanh máu quân, số sát thương nổi. Kéo sớm: bỏ regen và prep_heal 35%, lõi kênh hồi máu (trạm giả), backend xác thực, SaveRepository, camera_bounds, hộp thoại, HUD-18 | Cả nhóm |
| 7 (26/10-1/11) | **Mốc A:** vòng lặp wave PREP-COMBAT-SUMMARY chơi được wave 1-4: Commander mode, Recall/Deploy, xây/nâng/bán, dọn đổ nát, XP và Cấp Chỉ huy, camera (CAM-01 đến CAM-05, 07, 08), AudioManager | Combat, Enemy, Tower, UI, Art |
| 8 (2-8/11) | SkillData, thanh XP trên HUD, SkillRunner và Whirlwind, RewardOfferGenerator, cổng cấp tower, kinh tế gold, HUD đủ vùng, Crowd, khung Bulwark, model Bulwark, Trạm hồi phục phần Tower và panel (HLT, PNL-14), màn Login nối backend | Combat, Tower, UI, Enemy, Art |
| 9 (9-15/11) | **Mốc B1:** chơi đến hết Bulwark đầu: pha giáp, Cuồng nộ, kháng boss, Sword Wave, Firebomb, màn REWARD_PICK nhặt được 3 skill chủ động. **v2.0 (đề xuất):** bảng cân bằng và công cụ dịch cùng runner BAL (bảng khởi điểm từ số v1.9), PREP không đếm ngược và nút Bắt đầu wave, grid 3 + 3 và GRID-07, starting_gold 0 và trụ có sẵn | Cả nhóm |
| 10 (16-22/11) | **Mốc B2:** vòng skill hoàn chỉnh (4 bị động gồm SKL-26, 2 stat), RunConfig/RunState/RunEnd data, save atomic, MetaShop 4 mục, thưởng boss, thang kẹt MVP, HUD skill/XP, Trạm hồi phục phần 2, API đồng bộ và bảng xếp hạng. **v2.0 (đề xuất):** Hazard Trial và Mithril, tower 36 cấp và 3 bậc model, vũ khí và rơi từ boss, tắt va chạm giữa quân | Cả nhóm |
| 11 (23-29/11) | **Đóng băng gameplay (29/11):** RunEnd (thua, endless) và màn thắng, Pause, Settings (Âm thanh, Đồ họa, Tiếp cận, Tài khoản), tutorial một lần theo tài khoản (TUT-01, TUT-03, TUT-14, TUT-15), 7 loại quân mới và Brute sửa, kịch bản wave 1-30, khôi phục run, SyncService và nộp điểm, cân bằng lần 1, accessibility, playtest ngoài nhóm | Cả nhóm |
| 12 (30/11-6/12) | **Đóng băng toàn bộ tính năng (6/12).** **v3.0 (Update 1, bản diễn tập):** sửa SRS lên v3.0 trước (03/12), rồi làm tầng 1: đồng hồ wave và nút wave kế tiếp, luật wave boss, bỏ tổng kết wave, nhãn wave, clear tuần tự và PREP có điều kiện, intro boss dừng trận, gỡ khóa PREP cho xây và sửa thành ba điều kiện, vòng chọn tại slot, thẻ thưởng không dừng game, Hazard Trial mới, cân bằng 70/30 và vàng last-hit, đổi tên game. Hoàn thiện online, test AC1..AC9 và các nhóm test v2.0 (HZ, WP, NE, VC, TU, BL), cân bằng cuối trong bảng cân bằng (SCL-04, FRT, boss 60-75%, Trạm hồi phục, wave 1-30), đo ACP-01..08, build Windows, playtest vòng 2 | Cả nhóm |
| 13 (7-14/12) | Tầng 2 của Update 1 nếu tầng 1 đã ổn (Mithril rơi và độ bền vũ khí, Hoàn vốn, thẻ nguyền rủa, thời tiết, hiệu ứng trạng thái, nhiều điểm spawn); phần chưa xong thì ẩn và đưa vào slide Hướng phát triển. Test theo mục 7.1 (gồm các nhóm WF, BD, RC, MT, ST, MD, WT, SP, HD, EV của v3.0), sửa lỗi, báo cáo, video demo. 14/12 đóng băng bản nộp. 15 và 16/12 dự phòng. 17/12 diễn tập bằng bản Update 1. Mục tiêu hoàn thành 80-90% tổng phạm vi (MVP 100% gồm online rút gọn, SHOULD chọn lọc) | Cả nhóm |

Từ v1.9, tuần 10 đến 12 mỗi người làm 3 buổi mỗi tuần (khoảng 18 giờ), các tuần khác 2 buổi (12 giờ). Trễ mốc B1 (15/11) thì không làm mục \[Should] nào và cắt theo thứ tự ở Phụ lục C mục 17. Online (mục 3.13, 3.14) là MVP rút gọn và chỉ bị cắt khi vẫn trễ sau Mốc B2 (ACCT-11). Giao diện SaveRepository (ACCT-01) làm từ tuần 6. Chi tiết phân công từng người xem `ASSIGNMENTS.md` và bảng phân công. Thiết kế v2.0 đã duyệt (05/11); riêng phần v2.0 trong lịch trên (các ô ghi "đề xuất") và phân vai v2.0 ở Phụ lục B vẫn là đề xuất, chờ bảng phân công cập nhật (Phụ lục C mục 60).

**Update 1 (v3.0).** Mọi phần của v3.0 là MVP và đều được giao làm xong; tầng 1 làm trước, tầng 2 làm sau khi tầng 1 chạy ổn. Khi buộc phải ẩn bớt thì cắt theo thứ tự ở mục 2.7 (thẻ nguyền rủa, Hoàn vốn, thời tiết, hiệu ứng trạng thái, nhiều điểm spawn, rồi độ bền vũ khí; nếu phải cắt phần Mithril thì cắt độ bền trước, giữ Mithril rơi vì sửa thành cần Mithril). Phân công task Update 1 chưa có trong `ASSIGNMENTS.md` (Phụ lục C mục 100).

# 8. PHỤ LỤC

## Phụ lục A. Bảng tiền tố ID

| **Tiền tố** | **Nội dung** | **Mục** |
| --- | --- | --- |
| FLOW | Luồng ứng dụng | 3.1 |
| END | Kết thúc Run | 3.2.4 |
| RUN | Trạng thái Run | 3.2.2 |
| WAVE | Wave (đồng hồ wave, nút wave kế tiếp, wave boss, clear tuần tự, PREP có điều kiện) | 3.3 |
| TIME | Điều khiển thời gian | 3.4 |
| CHAR, CMB, CMD, MODE, AGG, DEAD | Chỉ huy | 3.5 |
| FRT | Vòng lặp Frontline (Aura, gold chỉ huy, cổng cấp tower) | 3.5.10 |
| XP | XP và Cấp Chỉ huy | 3.5.11 |
| SKL | Skill của chỉ huy | 3.5.12 |
| RWP | Thẻ thưởng 3 chọn 1 (ba lá bài, không dừng game) | 3.3.6 |
| FORT, REP | Fortress, sửa thành (ba điều kiện) | 3.6.1 |
| SLOT | Build slot | 3.6.2 |
| GRID | Ô grid mặt đất (zone GROUND) | 3.6.2 |
| TWR, TGT, PRJ | Tower, targeting, projectile | 3.6.3, 3.6.5 |
| BLD, UPG, SELL, CLR | Xây, nâng (UPG-06 giới hạn bậc theo Cấp Chỉ huy), bán, Thu hồi (SELL-10), vòng chọn tại slot, dọn đổ nát. MOV đã bỏ ở v2.0, không dùng lại | 3.6.4 |
| HLT | Trạm hồi phục | 3.6.6 |
| AI, ETG, CRD, NAV | Kẻ địch | 3.7 |
| SPN, SCL, EN, RWD | Spawner (ba lối spawn từ v3.0), scale, thưởng, quân mới v2.0 (EN-16 trở đi) | 3.7, 3.7.8 |
| MOD | Thẻ nguyền rủa (modifier wave, v3.0) | 3.7.9 |
| BOSS, DMG, BTM, ENR, BRW | Boss, Cuồng nộ (OVL và RET đã xóa ở v1.8, không dùng lại) | 3.8 |
| GLD, PRS | Gold, uy tín | 3.9 |
| MTH | Mithril (v2.0; rơi khi diệt quân từ v3.0) | 3.9.3 |
| WPN | Vũ khí (v2.0; độ bền và đổi trong trận từ v3.0) | 3.5.13 |
| HZT | Hazard Trial (v2.0, viết lại ở v3.0) | 3.15 |
| WTH | Thời tiết (v3.0) | 3.16 |
| SHP, BUF | Meta shop, buff | 3.10 |
| STR, APL | Wave khởi đầu, áp dụng meta | 3.11 |
| SAV | Save/Load | 3.12 |
| ACCT | Tài khoản, đồng bộ \[MVP rút gọn] | 3.13 |
| LBD | Bảng xếp hạng \[MVP rút gọn] | 3.14 |
| UI, SCR, HUD, PNL | Giao diện | 4.1 |
| INP, MSE | Input, chuột | 4.2.1, 4.2.2 |
| CAM | Camera | 4.2.3 |
| ALR | Cảnh báo | 4.3 |
| FBK | Phản hồi | 4.4 |
| AUD | Âm thanh | 4.5 |
| SET | Settings | 4.6 |
| TUT | Tutorial | 4.7 |
| ACP | Nghiệm thu kỹ thuật | 5.1 |
| ACC | Tiếp cận | 5.2 |
| LOC | Ngôn ngữ | 5.3 |
| DAT | Sở hữu và nguồn chuẩn của dữ liệu | 6.1 |
| EVB | Danh mục tín hiệu EventBus | 6.9 |
| BAL | Bảng cân bằng Excel và công cụ dịch (v2.0) | 6.10 |

Mã bị bỏ ở v2.0 và v3.0 liệt kê ở Phụ lục E, không dùng lại số cho nghĩa mới.

## Phụ lục B. Phân vai

| **Vai** | **Phụ trách** |
| --- | --- |
| Player & Combat | Nhân vật, vũ khí, chuyển chế độ, HP và damage system dùng chung. Từ v1.8: Aura Tiền tuyến, SkillRunner, StatBlock, nội dung SkillData. Từ v1.9: heal_channel (HLT-03 đến HLT-06). Phía máy chủ của tài khoản và bảng xếp hạng (ACCT-10) |
| Enemy & Wave | State machine, target priority, spawner, scale, boss (Bulwark, Cuồng nộ), XpTracker (XP, cờ hit_by_commander). Từ v1.9: thang xử lý kẹt (NAV), TIME-06 tự hạ x2, nhắm Trạm hồi phục theo ETG (HLT-10). Từ v2.0 (đề xuất): kịch bản wave 1-30 và WaveScript, 7 loại quân mới, Brute sửa, tắt va chạm giữa quân (EN-16 trở đi), Hazard Trial phần sinh nhóm quái, state HAZARD_TRIAL và nút Bắt đầu wave ở wave FSM |
| Tower & Build | Slot, ô grid (GroundGrid sinh slot từ GridData, trần max_ground_buildings), đặt/nâng cấp (kèm cổng cấp UPG-06), targeting priority, projectile, RewardOfferGenerator (hàm thuần, test bằng GUT). Từ v1.9: Trạm hồi phục (kho HP, RUINED, giới hạn số lượng, HLT-01, HLT-02, HLT-07 đến HLT-09), save/load và SaveRepository (ACCT-01). Từ v2.0 (đề xuất): grid 3 + 3 và GRID-07, tower 36 cấp và bậc model, trụ có sẵn (SELL-06), Mithril và sửa Fortress (MTH), WaveRewardTable, công cụ dịch bảng cân bằng và runner BAL (sở hữu data/config) |
| UI/UX & Meta | HUD (gồm thanh XP, ô skill), panel Commander, màn RewardPick, shop 4 mục, tổng kết. Từ v1.9: HUD-18, PNL-14, màn Login, Leaderboard, SyncService (ACCT, LBD phía client). \[Should] menu chọn wave và nạp buff. Từ v2.0 (đề xuất): HUD-19 đến HUD-23, PNL-15, màn thắng SCR-20 và RunEnd endless SCR-21, tutorial một lần theo tài khoản |
| Art / Level / Audio | Camera (CAM, CameraRig, CAM-16), blockout và dựng map (từ v3.0 map chính là arena: ba lối spawn và dấu hiệu báo lối, GridData arena, lane_curve cho từng lối), boss_melee_point (BOSS-40, GRID-08), hazard_portal và hazard_room, 3 model bậc cho mỗi tower, model vũ khí và quân mới, prop, VFX, âm thanh, tích hợp asset, shader xuyên thấu |

Phân vai trên là của v2.0. Phần v3.0 (Update 1) giao theo bảng phân công khi nhóm chia task; mỗi mảng mới đi theo vai đang giữ module tương ứng.

## Phụ lục C. Vấn đề còn mở

Đã duyệt mục 38 đến 61 ngày 05/11. Mục 62 đến 66 (sửa theo review nhất quán 05/11) đã chốt. Có sửa: mục 39 (vào qua Tháp Hazard Trial, không phải cổng), mục 43 (trần 10% với boss chỉ tính core_hp), mục 47 (Cannon ở W2, Arrow ở ô đất hàng giữa), mục 61 (hành lang rộng 23.5 m, 9 hàng ô). Cách trang bị vũ khí (WPN-02, WPN-03, WPN-11) giữ như đã viết.

Mục 1 đến 71 là lịch sử đến v2.0, giữ để truy vết; chỗ mâu thuẫn với mục 3 đến 7 của v3.0 (ví dụ mục 38, 42, 44, 48, 50, 52, 57, 65, 66 nói về PREP bắt buộc, SUMMARY, thắng phòng Hazard và nút Bắt đầu wave) thì theo mục 3 đến 7. Vấn đề của v3.0 ở mục 72 trở đi.

| **#** | **Vấn đề** | **Đề xuất** |
| --- | --- | --- |
| 1 | Toàn bộ con số là giá trị khởi điểm | Cân bằng theo SCL-04, mục tiêu boss 60-75%, nhịp danh vọng (mục 3.9.2). Chỉnh boss_timer trước, HP sau. Chỉnh conversion_rate trước, giá shop sau |
| 2 | \[Đã chốt v1.5] Xây lại tower bị phá: mất cấp hay giữ cấp | Chốt giữ 100% cấp, giá bằng tổng cost cấp 1 đến cấp cũ theo TowerData, hệ số 1.00 (SLOT-08, BLD-07). Chỉ để người chơi khỏi bấm nâng lại, tổng gold không đổi nên không ảnh hưởng cân bằng. Xem lại nếu playtest thấy phạt khi tower bị phá quá nhẹ: khi đó thêm phụ phí xây lại |
| 3 | Line-of-sight cho Archer, Shell (tower đã chốt không cần, TGT-07) | MVP bỏ qua, thêm ở Should nếu phi lý |
| 4 | \[ĐÃ XÓA v1.8] Retreat không còn | |
| 5 | Mặc định chọn mốc cao nhất (STR-03) có thể khiến bỏ qua giai đoạn đầu (chỉ xét khi làm StartSelect \[Should]) | Hạ start_mult (mốc 10 từ 0.6 xuống 0.5) thay vì khóa tính năng |
| 6 | Adds khi chuyển pha boss, boss thứ 3 (boss bay, cần Bat) | \[Could] |
| 7 | Số slot đánh của tower thường (3) là ước tính | Kiểm chứng bằng playtest |
| 8 | Góc camera và bố cục hành lang | Art thử ở tuần 1, nếu che nhau nhiều thì giảm yaw về 0 |
| 9 | Phím tắt build | Nếu xây chậm, thêm Z, X, C (phím số 1-3 là skill chủ động từ v1.8) |
| 10 | Gamepad, hoàn tác bán (PNL-10) | Gamepad là Could. PNL-10 đã chuyển sang Should từ v1.4 |
| 11 | Tên game, logo, palette, font | Art chốt trước tuần 3 |
| 12 | \[ĐÃ CHỐT v1.8] 3 chọn 1 là MVP, dùng XP. Không có gói gold | RWP-06 |
| 13 | Sửa thành chỉ còn 3 lượt/run, +1 mỗi boss ngoài map (tối đa 1 lượt hồi mỗi 5 wave) và mỗi lần tốn 1 Mithril nên nguồn hồi Fortress khan hiếm hơn nhiều | Playtest theo dõi HP Fortress giữa hai boss. Nếu hao quá nhanh, chỉnh emg_repair_heal_pct hoặc emg_repair_charges_max trước, không đụng cooldown 60 s |
| 14 | Thang xử lý kẹt (NAV-01 đến NAV-14) dùng ngưỡng ước tính: 3 s phát hiện, 3 m hop, 2 lần recycle, 45 s watchdog | MVP: chạy tay hoặc script ít nhất 20 wave ở x3 (tuần 10), chỉnh ngưỡng theo log STUCK_CULL. Mục tiêu cull dưới 0.1%. Bot soak 200 wave là Should |
| 15 | Commander mode bất khả xâm phạm: người chơi có thể ở Commander gần như cả run | **Sửa v1.8:** Commander mode vẫn bất khả xâm phạm nhưng có giá rõ ràng: XP 40% (v2.0, 24/11; v1.8 là 50%), không Aura, không gold chỉ huy, không skill, tower chậm lên cấp (CMD-10, FRT-01..03). Theo dõi test F13. Nếu AFK vẫn thống trị: tăng frontline_aura_dmg_bonus lên 0.30, tăng tower_gate_tier2/tier3 lên 5/10, hoặc giảm xp_tower_only_pct xuống 0.35 (chỉnh qua Resource, không sửa code) |
| 16 | \[Cập nhật v3.0] Sửa thành tốn Mithril và hồi theo % máu: mỗi lần sửa hồi emg_repair_heal_pct (20%) fortress_max_hp nên FORT_HP làm Fortress bền hơn và mỗi lần sửa hồi nhiều HP hơn | Theo dõi sức mạnh meta FORT_HP khi playtest. Nếu quá mạnh, giảm mỗi cấp từ 5% xuống 4% hoặc giảm emg_repair_base_heal_pct |
| 17 | Nếu sau v1.4 nhóm vẫn quá tải | **Sửa v1.9:** Các mục cắt cũ (Reroll, ducking AUD-05, tab Dữ liệu và Điều khiển, TUT-04/05, thẻ Bền thành, bị động Focus và Lightstep) đã chuyển sang \[Should] từ v1.9. Ứng viên cắt tiếp theo, theo thứ tự: (1) Firebomb (giữ Whirlwind, Sword Wave), (2) edge-pan và look-ahead camera, (3) HLT-12, (4) bảng xếp hạng, (5) đồng bộ tài khoản. Quyết định cuối tuần 9 |
| 18 | Chỉ phát hành tiếng Việt | Nếu giảng viên hoặc người chấm yêu cầu tiếng Anh, thêm cột tiếng Anh vào CSV và bật mục Ngôn ngữ trong Settings (kiến trúc tr() đã sẵn) |
| 19 | Di chuyển trong lúc đánh thường chưa có tốc độ riêng (CMB-03 chỉ nói di chuyển không hủy đòn) | MVP: giữ tốc độ đầy đủ. Nếu playtest thấy đánh bị "trượt" quá nhiều, thêm attack_move_speed_mult* (ví dụ 0.5) vào CharacterStats |
| 20 | Các mặc định mới của v1.5 chưa được nhóm xác nhận: chỉ huy xuất phát ở Frontline (mục 3.2.1), Pause được ở mọi state kể cả BOSS_INTRO và SUMMARY (TIME-02), early_call_bonus cộng ở SUMMARY (GLD-09, đã bỏ ở v2.0), "tower dùng nhiều nhất" tính theo sát thương (mục 3.2.4) | Nhóm rà soát ở buổi họp kế tiếp. Chọn khác thì sửa đúng ID đã nêu và ghi vào Phụ lục D |
| 21 | Các giá trị mới của v1.6 chưa được nhóm xác nhận: sword_max_targets = 3 (CMB-09), Cannon không knockback (PRJ-08), boss_melee_point cách tường 1.6 đến 2.0 m (BOSS-40), retarget_batch_size = 8 (ETG-08 \[Should]), deploy_clear_radius = 0.8 m (MODE-02), lane_curve làm gốc cho nav_progress (TWR-16) | Nhóm xác nhận ở buổi họp kế tiếp. sword_max_targets là nút cân bằng Frontline: tăng nếu quét cụm quá yếu, giảm nếu Frontline lấn át tower. Chọn khác thì sửa đúng ID đã nêu và ghi vào Phụ lục D |
| 22 | \[Cập nhật v2.0] Gold dư ở endless: khi 7 công trình (4 WALL + 3 trên grid) đã cấp 36, gold chỉ còn dùng để xây lại (GLD-04 không lãi, không trần; sửa Fortress dùng Mithril) | Theo dõi khi playtest từ wave 30 trở lên. Giá 36 cấp trong bảng cân bằng nên giữ khan hiếm gold tới wave 30, gold còn dùng để xây lại tower bị phá. Nếu gold dư thật, ứng viên \[Could] là buff mua bằng gold; không thêm ở MVP |
| 23 | Save scumming: người chơi chép thư mục user:// để quay lại bản cũ (checksum chỉ phát hiện hỏng tệp, mục 3.12.1) | Chấp nhận ở MVP vì game offline. Trạng thái Run không ghi giữa chừng (RUN-01) nên chỉ quay lại được profile. Không thêm timestamp hay cơ chế chống gian lận |
| 24 | \[Đã chốt v1.7, cập nhật v2.0] Ô grid RUINED không bán được (SLOT-08) nên chiếm 1 trong 3 chỗ của max_ground_buildings | Chốt: Dọn đổ nát ở PREP (CLR-01: miễn phí, ô về EMPTY, trả lại 1 chỗ trong trần, trần vẫn 3, mất ruined_type và ruined_level). Hoán đổi với đống đổ nát (MOV-02) đã bỏ cùng MOV ở v2.0. Ô RUINED vẫn tính vào trần cho tới khi được dọn hoặc xây lên |
| 25 | \[ĐÃ BỎ v2.0] Di chuyển và hoán đổi tower (MOV) | Bỏ ở v2.0: người chơi tự chọn loại và slot khi xây. Đổi bố cục thì bán (60%) rồi xây lại. Xem Phụ lục E |
| 26 | Các giá trị mới của v1.8 chưa được nhóm xác nhận: frontline_aura_radius 12 m và bonus 0.20, frontline_gold_mult 1.25, tower_gate_lv2/lv3 = 4/8 (v2.0 đổi thành tower_gate_tier2/tier3, cổng ở cấp 13 và 25), xp_tower_only_pct 0.5, enrage_* (1.3/1.3/1.5/0.5), level skill tối đa 3, 3+3 ô | Họp chốt 19/10. Mọi giá trị nằm trong Resource, đổi không sửa code. Nút cân bằng ưu tiên: tower_gate_tier2/tier3 trước, bonus Aura sau |
| 27 | Cuồng nộ có thể làm boss "vượt tầm kiểm soát" nếu người chơi yếu | MVP chấp nhận: thua boss sau Cuồng nộ là hậu quả cố ý. Nếu playtest thấy mục tiêu 60-75% người mới diệt Bulwark không đạt, chỉnh boss_timer trước, enrage_damage_mult sau (không chỉnh HP trước) |
| 28 | Wave 1-30 chỉ có hai boss luân phiên, từ wave 31 chỉ Bulwark lặp nên có thể nhàm | MVP chấp nhận; Barrage \[Should] làm ngay khi MVP xong, ưu tiên cao hơn mọi mục Should khác |
| 29 | Firebomb dùng BLAST để tái dùng bảng kháng, nên Bulwark (BLAST 1.0) chịu Firebomb 100% | Giữ. Nếu Firebomb quá mạnh vs Bulwark, giảm sát thương gốc chứ không thêm loại sát thương |
| 30 | Mọi giá trị Trạm hồi phục (80 gold, kho 300, 10 đến 25 HP/s, hold 1.0 s, e = 0.5, tối đa 2 trạm) là khởi điểm | Theo dõi ở playtest: tỉ lệ run có dùng trạm, số lần cạn kho, có trở thành máu vô hạn hay vô dụng không. Chỉnh kho và giá trước, rồi đến e |
| 31 | SELL-05 (bán Trạm hồi phục hoàn tiền theo HP kho còn lại) do bản v1.9 thêm để khớp logic, chưa ai đề xuất | Nhóm xác nhận. Nếu không đồng ý thì hoàn nguyên giá như tower thường |
| 32 | Camera: camera_size_overview và camera_bounds chưa thử trên map thật. Nếu hành lang dài hơn khung nhìn quá nhiều thì dịch camera mệt | Art và Level thử ở tuần 1 và tuần 7, chỉnh size và tốc độ dịch trước khi đổi thiết kế |
| 33 | Backend dùng gói miễn phí có thể bị giới hạn hoặc tạm dừng khi ít hoạt động, ảnh hưởng buổi demo | Giữ ACCT-12 để game không phụ thuộc mạng. Kiểm tra backend trước buổi demo, chuẩn bị bản demo ngoại tuyến |
| 34 | Bảng xếp hạng chỉ chống gian lận ở mức rẻ (LBD-06). Bộ lọc tên hiển thị phản cảm và chức năng báo cáo chưa có (LBD-09) | Chấp nhận ở phạm vi đồ án. Nếu công khai rộng thì làm thêm |
| 35 | Chưa đặc tả xóa tài khoản và xóa dữ liệu trên máy chủ (quyền riêng tư) | Làm nếu dùng ngoài lớp. Hiện chỉ có đăng xuất |
| 36 | Người nhận phần máy chủ (ACCT-10) | Đã chốt ở v1.9: phần máy chủ giao vai Player & Combat, phần client giao vai UI/UX & Meta. Đóng mục này |
| 37 | Thứ tự cắt khi trễ (bổ sung cho mục 17) | Đã gộp vào mục 17 từ bảng phân công v3. Đóng mục này |

**Quyết định tự đặt ở v2.0** (bản xem trước chưa ghi; trạng thái: đã duyệt 05/11)

| **#** | **Vấn đề** | **Đề xuất** |
| --- | --- | --- |
| 38 | Hazard Trial nằm ở đâu trong wave FSM | State riêng HAZARD_TRIAL: PREP sang HAZARD_TRIAL rồi về PREP cùng wave; ra phòng không chạy lại hồi 35% và hồi tower đầu PREP (mục 3.3.1) |
| 39 | Ở PREP nhân vật đứng yên (CAM-02) nên không đi tới Tháp được | Vào bằng phím E (action riêng hazard_enter) hoặc bấm chuột vào cổng; phòng là khu vực riêng hazard_room trong level, camera góc nhìn thứ ba trong phòng (HZT-01, HZT-11, CAM-16, mục 70) |
| 40 | Bản sao chỉ số gồm những gì | Chép cả cooldown hiện tại; trạng thái ngoài đóng băng trong lúc ở phòng; tua x1/x2/x3 dùng như COMBAT (HZT-06, HZT-10) |
| 41 | Cách chọn 5 quái và AI trong phòng | Mỗi loại ít nhất 1, phần còn lại rút theo tỷ lệ số lượng trong wave, RNG riêng; quái trong phòng chỉ nhắm chỉ huy (HZT-02, HZT-14) |
| 42 | Boss trong phòng | Không BOSS_INTRO, không boss_timer và Cuồng nộ; có boss_gold và XP boss; không Mithril, không uy tín, không +1 lượt sửa thành, không rơi vũ khí, không tính kill (HZT-03, HZT-04) |
| 43 | "Máu tối đa của con nhiều máu nhất" | Chốt lúc tạo nhóm; boss chỉ tính core_hp (chốt 05/11); kẹp áp sau mọi hệ số sát thương (HZT-05) |
| 44 | Gold phòng, Mithril, sửa thừa | Gold phòng cộng ngay theo từng quân khi quân chết, không nhân clear_mult (GLD-14); Mithril rơi theo tỉ lệ (MTH-08) và boss trong phòng không rơi; Fortress thiếu dưới 20% vẫn sửa được và tốn 1 Mithril (CMD-13) |
| 45 | Cột của bảng thưởng và kịch bản wave | WaveRewardTable có gold_mult(w) (thay 1 + 0.04(w−1)), xp_mult(w), không thêm thưởng hoàn thành wave; WaveScript chứa thêm hp_mult, dmg_mult, speed_mult, spawn_duration với khởi điểm bằng công thức v1.9. SCL-02 (soft cap wave 40) giữ vì thuộc công thức v1.9 dùng từ wave 31 |
| 46 | Trạm hồi phục 36 cấp | Chỉ giá và kho theo cấp; nâng cấp cộng phần kho tăng thêm, không hồi đầy; cổng bậc FRT-03 áp cho cả bốn loại tower (HLT-01, HLT-08) |
| 47 | Slot mặc định của trụ có sẵn | **Chốt 05/11:** Cannon ở W2; Arrow ở ô grid hàng giữa (hàng 4), cột hợp lệ gần Fortress nhất, tính vào 3 chỗ đất (starter_arrow_slot, starter_cannon_slot trong GameConfig); trụ có sẵn bị phá rồi xây lại là tower thường, bán được ngay (TWR-13, SELL-06) |
| 48 | Luồng tutorial | Chỉ hai slot mặc định xây được và nút Bắt đầu wave khóa tới khi xây xong; tutorial_done ghi ngay khi xây xong; Bỏ qua thì game tự xây trụ còn thiếu; thoát trước khi xong thì run sau chạy lại (BLD-11, TUT-08, TUT-10, TUT-15) |
| 49 | STARTER_KIT, StartPack, Trượng phép mâu thuẫn với v2.0 | Bỏ STARTER_KIT (SHP-01 đến SHP-04) vì trùng trụ có sẵn và dùng bố cục cũ; bỏ Trượng phép và UNLOCK_WAND vì mọi vũ khí là biến thể kiếm; StartPack mốc 5 đến 20 soạn lại khi làm StartSelect |
| 50 | Nhận và trang bị vũ khí | Có kiếm thường không hiệu ứng; vũ khí rơi được cộng tự động ở SUMMARY cùng điều kiện BRW-07, không tự trang bị, RNG riêng (WPN-02, WPN-11) |
| 51 | Chi tiết hiệu ứng vũ khí | Kích hoạt cả với tick Firebomb; "sát thương cơ bản" là sword_damage qua StatBlock, không gồm hệ số đòn 3; hiệu ứng mang damage_type của đòn kích hoạt và không tự kích hoạt lại; làm chậm của Frost áp lên boss (ngoại lệ BOSS-01); một đòn cleave chỉ mở một chuỗi Chain (WPN-04 đến WPN-07) |
| 52 | Màn thắng và loại kết quả | Màn thắng hiện sau SUMMARY wave 30, chỉ một nút "Chơi tiếp", game dừng; run_result (DEFEAT, SURVIVED) tách khỏi end_type; bỏ ở Pause sau khi thắng cũng là SURVIVED (END-07, END-10, SCR-20) |
| 53 | Bản xem trước ghi "8 loại quân mới" nhưng bảng có 7 loại mới cộng Brute sửa | SRS ghi 7 loại mới cộng Brute sửa (8 dòng) |
| 54 | Hành vi chi tiết của quân mới | Suicide Squad nổ thì không thưởng; Captain nổ khi chết vẫn thưởng; bị cull không nổ; vụ nổ là BLAST có telegraph. Nổ Cannon vẫn trúng Assassin; Knight bất tử coi như kháng 0. Brute miễn khiêu khích và Battle Cry, va mỗi công trình một lần. Undead hồi sinh đầy máu, thưởng ở lần chết thứ hai (EN-19 đến EN-26) |
| 55 | Tắt va chạm giữa quân kéo theo thang kẹt | Áp cả boss; bỏ ally_phase (NAV-06) và bậc xuyên hộ tống của BOSS-04; thêm NAV-15 cho ca bị chặn kín |
| 56 | Cách kiểm chặn kín đường | Hàm thuần trên lưới GridData, coi ô có công trình hoặc đống đổ nát là vật cản, bề rộng tối thiểu path_check_min_width 3.2 m cho agent lớn (GRID-07) |
| 57 | Phím và khóa của nút Bắt đầu wave | Không có phím tắt; xám khi Pause, khi có hộp thoại giao dịch, khi tutorial chưa xong (WAVE-11, HUD-19) |
| 58 | Chi tiết công cụ và runner BAL | Tên sheet và đường dẫn `.tres` như mục 6.10; runner `tests/test_balance_config_runner.tscn` kiểm thêm wave boss có đúng một boss và mọi loại quân có EnemyData; bảng lỗi thì không ghi file nào (BAL-05, BAL-06) |
| 59 | Tín hiệu mới | EVB-38 đến EVB-45 (tên và payload ở mục 6.9) |
| 60 | Mục tiêu cân bằng, tag, phân vai, lịch | SCL-04: người thành thạo chạm wave 30. Mục mới v2.0 đều MVP trừ WAVE-12 và TUT-16. Phân vai v2.0 ở Phụ lục B (công cụ BAL giao Tower & Build vì sở hữu data/config) và phần v2.0 của lịch 7.3 chờ bảng phân công cập nhật |
| 61 | Hành lang mở rộng từ 16 m lên 23.5 m để có 9 hàng ô (chốt 05/11) | Level chỉnh lại theo bề rộng mới: navmesh, spawn_zone, return_zone, vị trí 3 slot WALL trên mặt tường, boss_melee_point, khung camera (CAM) để nhìn trọn bề ngang. Cập nhật khi dựng level |

**Sửa theo review nhất quán 05/11** (trạng thái: đã chốt 05/11)

| **#** | **Vấn đề** | **Đề xuất** |
| --- | --- | --- |
| 62 | Hazard Trial không có kết quả khi con cuối tự nổ; thứ tự khi nhiều điều kiện cùng frame | WON khi mọi con đã xử lý xong (bị diệt hẳn hoặc tự nổ) và chỉ huy còn sống; quân tự nổ vẫn 0 gold, 0 XP. Chốt cuối frame, ưu tiên DIED, rồi WON, rồi LEFT (tự chọn: bấm Rời tháp đúng frame thắng vẫn tính WON vì nhóm đã xong). Captain chờ nổ và Undead chờ hồi sinh chưa tính là xong (HZT-07, HZT-16, MTH-02, HUD-22, test HZ9 đến HZ11) |
| 63 | Gold Hazard Trial có thể nhân frontline_gold_mult hai lần | Một công thức chung: kill_gold = gold_reward(w) × cmd_mult định nghĩa một lần ở RWD-02, áp cho quân thường ở cả wave thật và phòng; boss dùng boss_gold(w) = boss_gold_base × gold_mult(w), không nhân hệ số chỉ huy. GLD-10 dùng cùng dạng hai floor như gold_gain, bỏ clear_mult (RWD-01, RWD-02, FRT-02, GLD-02, GLD-10, BRW-01, EVB-05, test HZ12) |
| 64 | GRID-07 chỉ giữ đường tới cổng, Bulwark có thể không tới được boss_melee_point | GRID-07 kiểm thêm đường tới boss_melee_point với path_check_min_width. Thêm GRID-08: vùng cấm boss_point_clear_radius 3.2 m (hai lần bán kính Bulwark 1.6 m). Tự chọn cách bỏ ô trong vùng ngay lúc nạp như GRID-03 thay vì khóa xây lúc chạy: hàm kiểm đơn giản hơn và người chơi không thấy ô không bao giờ dùng được. starter_arrow_slot phải ngoài vùng (SLOT-05, BOSS-03, BOSS-40, mục 6.3, test Fortress, tower 4 và 21). Level kiểm lại vị trí Arrow có sẵn sau khi đặt boss_melee_point theo hành lang 23.5 m |
| 65 | Thứ tự rời SUMMARY ở wave thắng không khớp giữa END-07 và EVB-37 | WAVE-13 là nguồn duy nhất: SUMMARY → màn thắng → REWARD_PICK nếu có lượt chờ → PREP, cho cả bấm Tiếp tục và hết 10 s. Wave FSM vẫn ở SUMMARY trong lúc màn thắng mở (không thêm state); run_victory phát lúc mở màn thắng; thêm EVB-46 victory_continue_requested; màn thắng không đếm ngược (END-07, mục 3.3.1, 3.3.4, EVB-37, EVB-44, EVB-46, SCR-20, test VC5) |
| 66 | Sàn run_elapsed của máy chủ có thể từ chối lượt chơi thật | RUN-02: run_elapsed là game time chỉ của COMBAT và BOSS_COMBAT (không tính PREP, HAZARD_TRIAL, BOSS_INTRO, SUMMARY, REWARD_PICK, màn thắng, Pause; tua x2, x3 không làm giảm). Tự chọn giữ sàn 15 s và thêm ràng buộc lịch sinh SPN-15 (quân cuối sinh không sớm hơn spawn_duration) thay vì hạ sàn, vì giữ được chống gian lận và làm par_time khớp thời lượng thật. Hệ quả: không wave nào xong trước spawn_duration game time. BAL-05 kiểm spawn_duration ≥ 15 s và wave boss có hộ tống; thêm lbd_elapsed_tolerance 1 s (LBD-04, LBD-06, mục 6.3, test AC9, BL3) |
| 67 | Quân kẹt trong khe giữa hai công trình ở ô kề nhau | Bake lại navmesh khi vật cản trên ô grid đổi (GRID-09), thay vì chỉ dựa vào né tránh. Đo 11/11: bake luồng phụ, luồng chính dưới 1 ms, xong sau khoảng 10 frame |

**Bộ đòn Bulwark 16/11** (trạng thái: đề xuất của Enemy & Wave, chờ nhóm duyệt)

| **#** | **Vấn đề** | **Đề xuất** |
| --- | --- | --- |
| 68 | Bulwark chỉ có Stomp nên trận đánh với chỉ huy Frontline đơn điệu; nhưng game là thủ thành và chỉ huy chết là hết run (COMMANDER_DIED), nên không thể làm boss kiểu soulsborne | Thêm Đánh thường, Stomp x3 và Combo, chỉ dùng khi đánh chỉ huy (mục 3.8.2.1); công trình và Fortress vẫn chỉ nhận Stomp. Giữ độ khó vừa phải bằng: hạ sát thương các chuỗi, khoảng nghỉ 1.75 s sau đòn lớn, mở khóa đòn theo lần xuất hiện, khóa di chuyển và hướng quay khi tung đòn (BOSS-47). Từ 17/11 chọn hành động bằng điểm số (BOSS-46) thay cho chuỗi luật, vì mỗi lỗi tìm được (chém vào khoảng trống sau lưng, thả diều ngay ngoài tầm, bị vòng sau lưng mà không bao giờ trúng) lại phải thêm một luật vá. Chỉ huy đứng ngoài tầm thì boss bỏ đi phá công trình, nên vòng sau lưng chém không còn miễn phí: muốn giữ boss lại phải ra trước mặt. Còn mở: sát thương boss nhân dmg_mult(w) (wave 25 khoảng ×3.9) trong khi HP chỉ huy chỉ tăng qua thẻ stat, nên BOSS-50 mới bảo đảm ở wave 5; cần đo số lần chỉ huy chết trong trận boss ở playtest (W11-KM4) rồi chỉnh trong BossData |
| 69 | Vòng Stomp đặt quanh tâm boss không khớp chỗ chùy nện trong animation | Tâm Stomp cách 1.25 chiều cao model về phía trước, chốt lúc telegraph hiện (BOSS-45). Hệ quả: đứng sát boss không trúng Stomp; BOSS-40 vẫn đúng vì boss đứng cách tường 1.6 đến 2.0 m và quay mặt vào tường |
### Camera Hazard Trial 22/11

| **#** | **Vấn đề** | **Quyết định** |
| --- | --- | --- |
| 70 | Camera cố định khung phòng khó theo dõi quái quanh chỉ huy trong phòng nhỏ | Hazard Trial chuyển sang góc nhìn thứ ba khóa chuột bám vai (CAM-16 đến CAM-19), còn hành lang giữ camera orthographic |
| 71 | Muốn dùng góc nhìn thứ ba ở hành lang như trong Hazard Trial | Camera góc thứ ba ở hành lang 25/11: F5 bật tắt ở Frontline và Commander (CAM-20); game không tự đổi góc nhìn khi rời PREP hay sang wave, chỉ F5 đổi; Hazard Trial không đổi |

### v3.0 (03/12)

Các mục dưới là chỗ plan Update 1 còn để mở, chỗ v3.0 tự đặt khi plan chưa nói, và chỗ mockup lệch plan. Trạng thái: chờ nhóm xác nhận; khi chưa xác nhận thì làm theo cột Đề xuất. Các mục 75, 77, 78, 79, 86 và 92, cùng ngưỡng hạng ở mục 76, đã chốt khi gộp luật từ bản 2.1 (03/12) và không còn là đề xuất.

| **#** | **Vấn đề** | **Đề xuất** |
| --- | --- | --- |
| 72 | Vị trí icon hiệu ứng trạng thái trên HUD (Slow, Stun của chỉ huy; chậm bắn trên tower) chưa có trong plan HUD và mockup | Hàng icon nhỏ gần hai thanh HP, mỗi icon có quạt đếm ngược như ô skill; tower chậm bắn dùng icon nhỏ hoặc hiệu ứng trên thân tower. Chốt khi dựng HUD (CMB-17, HUD-38, TWR-19) |
| 73 | Vị trí icon thời tiết trên HUD | Icon kèm tooltip ghi chỉ số của kiểu đang có; chỗ đặt chốt khi dựng HUD. Có thể gắn thêm vào bộ bài wave sau (HUD-39, WTH-09) |
| 74 | Cách báo PREP có điều kiện và thưởng PREP trên HUD | HUD vẫn không có đồng hồ đếm ngược; hình thức báo lúc PREP bắt đầu và ba khoản thưởng chốt khi dựng HUD (HUD-40, WAVE-22, WAVE-23) |
| 75 | Phím giữ để mở vòng chọn tại slot ở Frontline và tầm tương tác | Giữ G (action slot_wheel) đủ slot_wheel_hold 0.25 s, cách slot không quá slot_wheel_range 2.5 m (một bước ô) (BLD-17, INP-12, SLOT-09) |
| 76 | Nội dung bộ mẹo chiến thuật (ngưỡng hạng xếp loại đã chốt) | Ngưỡng theo SCR-23, SCR-21 và mục 6.3, xem lại sau playtest. Bộ mẹo theo tám câu mẫu trong plan HUD, người cân bằng chốt chữ (SCR-11) |
| 77 | Giá danh vọng từng cấp của mục Hoàn vốn (SELL_REFUND) | Đã chốt theo bản 2.1: 30 / 50 / 70 / 100 / 140 (giá trị khởi điểm); trần 95% giữ cố định (SHP-14) |
| 78 | Sát thương quân Hazard theo hệ số x2 đến x5 | Plan chỉ nói sát thương tăng theo hệ số; v3.0 đặt hazard_damage_mult_step 0.15 (sát thương × (1 + 0.15(x − 1))) làm số khởi điểm, chỉnh bằng chơi thử (HZT-22) |
| 79 | Vàng kết liễu có áp cho boss_gold không | Plan nói vàng kết liễu chung, không tách boss; v3.0 không áp last-hit cho boss: boss luôn cho đủ 100% boss_gold dù ai kết liễu (GLD-13, BRW-01) |
| 80 | Quân chết theo khi boss wave 30 chết | Plan chỉ nói "chết theo"; v3.0 đặt quân chết theo không rơi vàng, XP, uy tín, Mithril và không tính run_kills (END-11, BOSS-55) |
| 81 | Tutorial khi không còn nút Bắt đầu wave | Đề xuất giữ ý cũ: trong run tutorial, đếm ngược trước wave 1 chỉ chạy sau khi xây xong hai trụ (TUT-18) |
| 82 | Nút wave kế tiếp khi chỉ huy đang ở Hazard Trial | Plan không nói; đề xuất nút theo cùng luật như ngoài phòng (HUD-32) |
| 83 | Banner Boss cuồng nộ: plan giữ banner giữa màn hình 3 s, mockup mới nhất (03/12) chỉ vẽ toast cam | v3.0 giữ banner theo plan; xem lại khi dựng (ALR-04) |
| 84 | Thưởng PREP khi chỉ huy đang ở Hazard Trial lúc PREP bắt đầu | Hồi 10% áp lên máu bên ngoài (trạng thái thật), không áp lên bản sao trong phòng (WAVE-23, HZT-26) |
| 85 | Chọn thẻ thưởng trong Hazard Trial | Plan nói chọn lúc nào cũng được; v3.0 cho chọn trong phòng, tác dụng áp lên trạng thái bên ngoài, bản sao trong phòng không đổi. Xem lại khi chơi thử (RWP-13, HZT-26) |
| 86 | Mốc boss xuất hiện giữa wave và tốc độ trong intro | Boss ra ngay sau hộ tống thứ ceil(N/2) (N là số hộ tống, không tính boss); wave boss chỉ có 1 hộ tống thì boss ra ngay sau hộ tống đó. Tốc độ tua về x1 khi intro bắt đầu và tự trả lại mức đã chọn khi hết intro (SPN-18, TIME-12) |
| 87 | Đổi vũ khí bằng F ở Commander mode | Plan nói "đổi trong trận"; v3.0 cho phép ở cả hai chế độ như v2.0 dù Commander không đánh (WPN-13) |
| 88 | Toast cam "Đổi vũ khí đang hồi" | Người làm quyết giữ hay bỏ theo hướng bớt toast; nút rung là đủ báo (ALR-26) |
| 89 | Hai lane_curve cho lối phụ và cách tính nav_progress cho priority First | Người dựng map thêm Curve3D cho SpawnNorth, SpawnSouth khi dựng ba lối; nav_progress đo theo lane của lối, giữ lane_ref_length (TWR-16, SPN-17) |
| 90 | Concept ba lối spawn và dấu hiệu báo lối | Concept cũ hang và miệng mộ đã bỏ; người dựng map chọn (vòng triệu hồi, cổng...), nếu là vòng dưới đất thì thêm dấu hiệu nhìn thấy từ xa cho góc nhìn thứ ba (SPN-17) |
| 91 | Nâng cấp hồi đầy HP tower giữa combat (UPG-02 giữ như v2.0) | Xem lại khi cân bằng 70% Hero / 30% tower |
| 92 | Cách chọn kiểu thời tiết | Chọn ngẫu nhiên, không trùng kiểu vừa có, RNG seed = hash(run_seed, "weather", wave_index) nên cùng run_seed cho cùng chuỗi (WTH-01) |
| 93 | Vào Hazard Trial trong đếm ngược trước wave 1 | v3.0 không cho (chưa có wave để rút hệ số và nhóm quân) (HZT-18) |
| 94 | Buff một wave \[Should] (mục 3.10.2) còn mô tả theo PREP và COMBAT của v2.0 | Viết lại thời điểm kích hoạt khi làm mục này |
| 95 | ACP-09 trên bản web chưa đo | Nếu dưới 50 FPS: giảm hạt thời tiết, lớp sương, hào quang thẻ nguyền rủa theo thứ tự ở mục 5.1 |
| 96 | Số quân còn lại (đang sống hoặc chờ spawn) theo loại cho thẻ của bộ bài wave | Mở rộng payload wave_preview_ready hay dùng enemy_died để trừ dần: người làm chọn (HUD-31, EVB-54, EVB-62) |
| 97 | Hình tạm trong mockup | Icon búa và đe của nút sửa vũ khí, logo avatar, ảnh trong hud_assets và ảnh boss của dải intro là ảnh tạm (một số do AI sinh), không dùng cho game; font Bangers của dải boss cần nhóm duyệt trước khi thêm vào dự án |
| 98 | Cân bằng 70% Hero / 30% tower | tower_last_hit_gold_pct trong khoảng 0.30 đến 0.40 (khởi điểm 0.35), nerf cung thủ đầu game, số cụ thể cho tower, chỉ huy và Archer chốt bằng chơi thử; "chưa đạt" nếu tower vẫn giết phần lớn quân |
| 99 | Quân tồn đọng dồn quá đông khi boss ra | Theo dõi khi chơi thử; nếu màn hình rối thì chỉnh wave_clock_extra, next_wave_min_age hoặc max_alive trước khi đổi luật |
| 100 | Phân công theo v3.0 | Đã xong 03/12: ASSIGNMENTS.md tuần 12 có task Update 1 và dùng mã của SRS v3.0 |
| 101 | Đổi vũ khí trong Hazard Trial | Đổi được như ngoài phòng (F, vòng chọn, panel vũ khí), vẫn không sửa vũ khí; cây đã đổi giữ nguyên khi ra phòng, hồi chiêu đổi vũ khí chạy tiếp. Xem lại khi chơi thử (WPN-13, HZT-10, HZT-26) |
| 102 | Phím bật tắt vòng sáng slot và lưới ô grid | Phím H (action slot_highlight_toggle); mặc định tắt khi vào run; panel Xây hoặc vòng chọn đang mở thì luôn hiện; ở Frontline slot trong slot_wheel_range vẫn sáng (SLOT-09, mục 4.2.1) |

## Phụ lục D. Nhật ký đồng bộ (so với các bản soạn Phần 1-7)

Các dòng 100 trở đi là v3.0 (khối đầu); dòng 99 trở về trước là lịch sử đến v2.0. Các dòng 1 đến 53 là lịch sử đến v1.7, giữ nguyên để truy vết; dòng 77 trở đi là v2.0. Một số nội dung trong đó (Overload, Retreat, ép x1 ở T-20, shop 5 mục, MOV là MVP) đã bị thay thế bởi các dòng 54 trở đi. Khi mâu thuẫn, mục 3 đến 7 của tài liệu này và các dòng 54 trở đi là nguồn đúng.

### v3.0 so với v2.0 (03/12/2026)

Nguồn: build plan Update 1 trong `docs/update1/` (nhánh `week12/update1-plan`, PR 281) và mockup `docs/update1/hud-rework/mockup_preview/hud_before_after_mockup.html` (03/12). Chỗ plan lệch nhau thì theo `docs/update1/core-update-rehearsal/design_core_update_rehearsal.md`; chỗ mockup mới nhất lệch plan thì theo mockup, trừ các điểm ghi ở dòng 116. Mã bỏ ở Phụ lục E (v3.0), vấn đề còn mở ở Phụ lục C mục 72 đến 100.

| **#** | **Thay đổi đã áp dụng vào bản hợp nhất** |
| --- | --- |
| 100 | **v3.0, luồng trận liền mạch** (`core-update-rehearsal/design_core_update_rehearsal.md` mục 3.1, 3.1a; SRS mục 1.3, 2.1, 2.2, 2.8, 3.1, 3.2, 3.3, 3.4, FLOW-08, RUN-03, END-11, WAVE-14 đến WAVE-25, TIME-12 đến TIME-14, test WF): bỏ PREP bắt buộc, nút Bắt đầu wave, SUMMARY, REWARD_PICK dạng màn chặn; thêm đếm ngược 30 s trước wave 1, đồng hồ wave (spawn_duration + 30 s), nút wave kế tiếp, báo wave sắp ra, luật wave boss (boss ra giữa hộ tống, không chồng wave, chờ map sạch rồi PREP 30 s sau boss), nhãn wave, clear tuần tự, PREP có điều kiện và thưởng PREP (chỉ huy 10%, tower 35%, uy tín hoàn thành wave), viền quân tồn đọng, thời điểm ghi save, run_elapsed cả run |
| 101 | **v3.0, intro boss** (`hud-rework/design_boss_intro.md`; SCR-22, BOSS-51, BOSS-52, CAM-21, TIME-14): dải tên boss 2 s chạy khi boss xuất hiện, đóng băng tất cả suốt 2 s bằng lý do pause BOSS_INTRO (cũng là state BOSS_INTRO của wave), không bỏ qua, camera không lia; miễn nhiễm chuyển xuống dưới thanh máu boss |
| 102 | **v3.0, thẻ thưởng** (`reward-pick/design_reward_pick.md`; mục 3.3.6, RWP-10 đến RWP-13, XP-07, SKL-27, SKL-28, HUD-35, PNL-22, test RC): ba lá bài ở giữa đáy màn hình, không dừng game, chọn bằng chuột, lượt dồn chọn lần lượt, bỏ nút Bỏ qua; mô tả chi tiết ở tab Kỹ năng |
| 103 | **v3.0, vàng last-hit và thưởng tức thì** (core mục 3.1b; FRT-07, FRT-08, RWD-06 đến RWD-08, GLD-11 đến GLD-15, PRS-07 đến PRS-09, test MT): chỉ huy kết liễu 100%, tower và nguồn khác 35%; gold, XP, uy tín, Mithril cộng ngay khi diệt; bỏ clear_mult, wave_gold_base, wave_prestige_buffer, frontline_gold_mult |
| 104 | **v3.0, xây trong trận, bán, Thu hồi, vòng chọn** (core mục 3.2; mục 3.6.4, BLD-12 đến BLD-19, SELL-08 đến SELL-10, CLR-05, SLOT-09, CMD-14, PNL-16, PNL-17, PNL-23, INP-12, MSE-11, SCR-24, SHP-14, test BD): thao tác theo chế độ (Commander click mở dock, Frontline giữ phím mở vòng 4 ô); từ chối xây khi có quân trong 1.5 m; bán 90% (Hoàn vốn tới 95%), Thu hồi 100% trong 30 s nếu chưa dùng, trụ có sẵn bán từ wave 3; hộp xác nhận không dừng game, không hoàn tác |
| 105 | **v3.0, sửa thành ba điều kiện** (`fortress-repair/design_fortress_repair.md`; mục 3.6.1, REP-08 đến REP-13, CMD-11 đến CMD-13, FORT-07, FORT-08, MTH-09, HUD-29, PNL-18, INP-14, BRW-10, ALR-24, EVB-65, EVB-66): gộp Emergency repair và sửa bằng Mithril; còn lượt, có Mithril, gần thành (ReturnZone 5 m, Commander luôn tính gần); 1 Mithril, hồi 20%, hồi chiêu 60 s; +1 lượt lúc boss trên arena chết |
| 106 | **v3.0, Mithril rơi và độ bền vũ khí** (`weapon-durability/design_weapon_durability.md`; mục 3.5.13, 3.9.3, MTH-08 đến MTH-11, WPN-13 đến WPN-20, BRW-11, BRW-12, HUD-28, PNL-21, PNL-24, INP-11, test WP9 đến WP13): boss trên map rơi 5 Mithril (boss trong phòng Hazard không rơi), quân thường 1% hoặc 2% (mithril_drop_pct_basic, mithril_drop_pct_other); độ bền 40, hao theo quân chỉ huy kết liễu, hư thì về kiếm thường, sửa 1 Mithril +10; đổi vũ khí trong trận bằng F, hồi chiêu 30 s, vũ khí boss tự cầm |
| 107 | **v3.0, Hazard Trial** (core mục 3.4; mục 3.15, HZT-17 đến HZT-31, DEAD-13, XP-08, GLD-14, ALR-22, ALR-23, HUD-33, HUD-37, test HZ): cổng luôn có trên arena với billboard E, mỗi wave vào một lần, hệ số thưởng x2 đến x5, nhóm 5 đến 10 quân, boss trong phòng ở wave boss, thưởng theo từng quân, bỏ thắng/thua và kẹp 10%, chết không thua run (phạt 30% tổng sát thương đã nhận), trận chính chạy tiếp |
| 108 | **v3.0, thẻ nguyền rủa** (`core-update-rehearsal/design_wave_modifier.md`; mục 3.7.9, MOD-01 đến MOD-06, FBK-17, test MD): từ wave 21, 10% mỗi wave thường, Linh hoạt và Bền bỉ, chỉ áp quân của wave rút được; bỏ bảng modifier \[Should] cũ và Horde, Fog thành thời tiết |
| 109 | **v3.0, thời tiết** (`weather/design_weather.md`; mục 3.16, WTH-01 đến WTH-09, TWR-20, AUD-11, SET-07, HUD-39, test WT): bốn kiểu, đổi ở wave 6 rồi mỗi 5 wave, tắt trong Hazard, mỗi kiểu một chỉ số gameplay nhẹ |
| 110 | **v3.0, hiệu ứng trạng thái** (`status-effects/design_status_effects.md`; mục 3.5.7, CMB-12 đến CMB-17, TWR-19, EN-28, HLT-21, HUD-38, EVB-69, test ST): Slow từ vũng độc Centipede, Stun của Bulwark, Sniper làm tower chậm bắn; không làm Debuffer và Weaken trong v3.0 |
| 111 | **v3.0, nhiều điểm spawn và map arena** (`multi-spawn/design_multi_spawn.md`; core mục 3.6; mục 1.2, 2.1, 3.6.2, 3.7.5, SPN-16 đến SPN-19, EN-29 đến EN-31, TWR-16, GRID-07, test SP): map chính là arena, ba lối spawn, wave 1-3 chỉ lối chính, boss chỉ lối chính; grid arena 68 ô bước 2.5 m; bỏ số đo hành lang cũ |
| 112 | **v3.0, bộ bài wave** (`wave-card-deck/design_wave_card_deck.md`; HUD-31, MOD-06): thay khung xem trước wave và bộ đếm quân; thẻ theo loại quân, số còn sống, gộp qua các wave |
| 113 | **v3.0, HUD và panel mới** (`hud-rework/design_main_hud_in_run.md`; mục 4.1 đến 4.4, 4.7, UI-08, UI-09, HUD-26 đến HUD-40, PNL-16 đến PNL-24, ALR-13, ALR-22 đến ALR-26, FBK-15 đến FBK-18, SCR-11, SCR-21, SCR-23, TUT-18 đến TUT-20, test HD): avatar và vòng XP, ô skill thoi và ô F, nút tròn sửa thành, số wave với đầu lâu, dock một panel, bảng nhân vật hai tab, panel vũ khí có độ bền, billboard E, toast gộp một cột, màn thắng tự đóng 5 s, màn thua và màn hết endless mới, gợi ý tutorial dạng mục tiêu |
| 114 | **v3.0, tên game, camera, số liệu** (core mục 3.6; PR 287): tên Tàn Dương Bất Diệt (Unyielding Twilight), mã tài liệu giữ SRS-EW; camera mặc định góc trên xuống, F5 sang góc nhìn thứ ba; giá tower cấp 1 theo dữ liệu (20, 50, 80, 120); ngưỡng cảnh báo máu thấp 25%; gỡ Retreat còn sót, phím F cho đổi vũ khí |
| 115 | **v3.0, dữ liệu, tín hiệu, hiệu năng** (mục 5.1, 5.2, 6.2 đến 6.10, ACP-09, ACP-10, ACC-10, EVB-53 đến EVB-70, test EV): tham số mới trong GameConfig và CharacterStats, WaveModifierData, WeatherData, max_durability, mithril_drop_pct_basic và mithril_drop_pct_other; ≥ 50 FPS với hiệu ứng mới, không dùng `instance uniform` |
| 116 | **v3.0, chỗ mockup lệch plan** (mockup `hud_before_after_mockup.html` và `core_update_rehearsal_features.html`, 03/12): tên tower theo tên trong game và giá theo dữ liệu (không theo số trong mockup); toast rời Hazard theo plan, mỗi loại thưởng một dòng phụ (mockup đang gộp một dòng); thêm toast "Wave kế tiếp đã được gọi"; độ bền tối đa giữ 40 (số trong mockup là minh họa); banner cuồng nộ giữ theo plan (Phụ lục C mục 83) |
| 117 | **v3.0, thứ tự làm** (core mục 4; mục 2.7, 7.3): tầng 1 (luồng liền mạch và cân bằng) làm trước, tầng 2 (Mithril rơi và độ bền, Hoàn vốn, thẻ nguyền rủa, thời tiết, hiệu ứng trạng thái, nhiều điểm spawn) làm sau; việc tầng 2 chưa xong thì ẩn |
| 118 | **v3.0, gộp luật từ bản 2.1** (03/12; mục 3.3, 3.5.13, 3.7, 3.8, 3.9, 3.15, 3.16, 4.1, 4.2, 6.3, test WF, BD, HZ, WT, MD): đồng hồ wave = spawn_duration + 30 s (wave_clock_extra); intro boss 2 s đóng băng tất cả, BOSS_INTRO vừa là state vừa là lý do pause, tốc độ tua được nhớ rồi trả lại; sau boss chờ map sạch rồi PREP 30 s bảo đảm (post_boss_prep); nút wave kế tiếp ẩn tới khi PREP sau boss bắt đầu; boss rơi 5 Mithril, boss trong phòng Hazard không rơi; tỉ lệ Mithril của quân thường nằm trong GameConfig; thời tiết chọn ngẫu nhiên theo seed; phạt máu khi ra Hazard tính trên tổng sát thương đã nhận (làm tròn xuống); số trên thẻ bộ bài gồm quân chờ spawn; boss ra sau hộ tống thứ ceil(N/2); thẻ nguyền rủa rút cùng lúc chốt thành phần wave kế; billboard E hiện khi chỉ huy đến gần; boss luôn cho đủ 100% boss_gold; phím G mở vòng chọn slot (slot_wheel_hold, slot_wheel_range); sát thương quân Hazard 1 + 0.15 × (x − 1); camera không tự đổi góc nhìn sau đầu run; vòng sáng slot do người chơi bật (action slot_highlight_toggle); đổi tên tham số theo bản 2.1 (Phụ lục E) |
| 119 | **v3.0, bản sửa nóng v0.8 trên main** (30/11, PR 278; mục 2.4, 3.1, SKL-29, test F5, HT8): bản Web là nền tảng phụ (Compatibility, không instance uniform, biên dịch shader sau màn hình trắng ở lần đầu vào Run, spinner HTML, không giải nén phản hồi hai lần); spinner khi chuyển từ cảnh ra cửa vào Run; skill vùng đo tới thân boss lớn (SKL-27 của bản v2.0 trên main, ở đây đánh số SKL-29 vì SKL-27 đã dùng); số của test F5 (Grunt 8 gold) và HT8 theo main. Phần camera của bản sửa nóng (mỗi wave bắt đầu ở góc nhìn thứ ba) không lấy: v3.0 giữ góc trên xuống từ đầu run và chỉ F5 đổi (CAM-20) |
| 120 | **v3.0, đối chiếu sau khi gộp** (03/12): lấy v3.0 làm bản SRS duy nhất, bỏ tệp bản 2.1; ghi ngưỡng hạng (SCR-21, SCR-23, mục 6.3, test VC5) và giá Hoàn vốn đã chốt ở bản 2.1 (mục 3.10.1); thêm wave_lane_chosen (EVB-71, SPN-17); đổi tham chiếu HZT-04 đã bỏ thành HZT-23 (BRW-12, MTH-08); chia đủ cột cho BLD-12, BLD-13, BLD-15 đến BLD-19, TWR-19, TWR-20; sửa dòng Trạng thái và Phụ lục C mục 76, 77, 100 |
| 122 | **v3.0, tín hiệu đổi vũ khí** (03/12; mục 6.9, EVB-72, EVB-73): thêm weapon_wheel_requested và weapon_swap_denied để phím F nối với vòng chọn và ô vũ khí trên HUD |
| 121 | **v3.0, phím góc nhìn thứ ba** (03/12; mục 2.2, 3.1, 3.2.3, bảng phím, INP-01, mục 4.2.3, CAM-20, CAM-21, CM7, CM9): nút bật tắt góc nhìn thứ ba đổi từ F5 sang T; các dòng lịch sử viết trước đó giữ nguyên F5 |

### v2.0 và trước

| **#** | **Thay đổi đã áp dụng vào bản hợp nhất** |
| --- | --- |
| 1 | **TIME-03:** thêm ép x1 từ T-20 s của đồng hồ boss và khóa đến hết wave. Làm rõ mức tốc độ chỉ giữ từ PREP sang COMBAT trong một wave vì SUMMARY luôn về x1 (bản soạn ghi "giữ qua các wave" mâu thuẫn với quy tắc về x1 ở SUMMARY) |
| 2 | **TIME-05** chốt theo AUD-01: không đổi pitch, giảm tần suất SFX |
| 3 | **Công thức danh vọng** dùng dạng có buffer: floor((pending + 0.5 × buffer) × rate × mult) |
| 4 | **FLOW-03:** run_flag thêm start_wave, start_mult. **FLOW-06:** bỏ qua StartSelect chỉ khi không có mốc mở và kho buff rỗng. **FLOW-05:** mặc định nằm ở Settings |
| 5 | **Thứ tự khởi tạo Run** hợp nhất theo Phần 6 (StartPack, STARTER_KIT, FORT_HP, CMD_HP, EMG_REPAIR, GOLD_PCT, buff) |
| 6 | **WAVE-09** chi tiết hóa theo OVL-05, BRW-02, BRW-05. Boss wave dùng par_time_boss |
| 7 | **Input:** thêm F, G, B, V, U, Delete, Shift, F1 vào bảng phím. **CHAR-03** thêm Retreat lên đầu ưu tiên trong 15 s cuối |
| 8 | **CMD-02:** cooldown lấy từ EMG_REPAIR. **CharacterStats:** commander_max_hp cộng CMD_HP. **FORT-04** thêm FORT_HP |
| 9 | **ETG-01 và Commander mode (3.5.4):** Sửa lại câu "Archer và boss" của Phần 2 để khớp Phần 5 |
| 10 | **TGT-04** khái quát thành DMG-02 (miễn nhiễm theo damage_type). Mọi nguồn sát thương có damage_type; DEAD-04 tham chiếu OVL-01, OVL-02, DMG-05 |
| 11 | **SLOT-03** bổ sung làn 4 m cho boss. **SELL-04** mở rộng cho StartPack. **SELL-02** thêm hoàn tác 3 s cho cấp 1 (PNL-10) |
| 12 | **RWD-01:** thưởng hiển thị tức thì, ví thật cộng ở SUMMARY (GLD-02). Số nổi hiển thị giá trị gốc |
| 13 | **Thanh máu quân** theo HUD-09 (tối đa 40). **EN-01** dùng HUD-10 |
| 14 | **BUFF\_WARD** không giảm sát thương TRUE (DMG-05, OVL-01). gold_pct_total áp lên boss_gold, clear_mult thì không |
| 15 | **SUMMARY** tự chuyển sau 10 s thời gian thực (Phần 1 ghi 10 s không nêu loại) |
| 16 | GLD-07: chi phí sửa Fortress (theo % máu thiếu) làm tròn lên; REP-01 làm tròn phần trăm sửa được theo gold có xuống |
| 17 | **v1.2, Commander mode bất khả xâm phạm** (mục 3.5.1, 3.5.2, 3.5.4, 3.5.7, CMD-10, MODE-05, AGG-03, DEAD-04, DEAD-09, DMG-05, OVL-01, BOSS-08, HUD-08, HUD-11): hoàn thiện các chỗ đã sửa dở. Không nguồn nào, kể cả TRUE, gây sát thương hoặc nhắm được chỉ huy ở Commander mode. Bỏ mode_mult khỏi công thức, regen 2%/s hồi liên tục. Sửa lỗi chính tả "xác thương" |
| 18 | **v1.2, Emergency repair giới hạn 3 lượt/run** (CMD-02, CMD-07 đến CMD-09, BRW-07, BRW-08, STR-08, APL-04, SHP-13, mục 3.2.1, 3.2.2, 3.3.4): giữ cooldown 60 s và miễn phí gold, +1 lượt khi hoàn thành wave boss (tối đa 3/3, kể cả Overload, không bảo lưu lượt thừa). Vì cooldown cố định, EMG_REPAIR đổi tác dụng từ "-5 s cooldown" sang "+3 điểm % lượng hồi mỗi cấp". Bỏ emergency_repair_min_cooldown và repair_cooldown |
| 19 | **v1.2, Nút tua nhanh** (TIME-01, TIME-03, TIME-09, HUD-14, INP-01, INP-02, INP-06): tua chỉ điều khiển bằng cụm nút HUD x1/x2/x3, bấm để bật, bấm lại để tắt. Bỏ phím 1, 2, 3 và hành động speed_1..3 khỏi InputMap |
| 20 | **v1.2, Thiết kế lại xử lý kẹt** (WAVE-03 đến WAVE-05, NAV-01 đến NAV-14, BOSS-04, EN-02, RWD-03, mục 5.4, 6.2): phát hiện theo tiến độ dọc đường đi thay vì độ dịch chuyển, không tính kẹt cho quân xếp hàng hợp lệ. Thang 4 bậc (tính lại đường và xuyên đồng đội, hop cục bộ có giới hạn, recycle về spawn_zone, cull không thưởng). Thêm watchdog cấp wave, giới hạn cứng 300 s, log và soak test. Boss có thang riêng, không bao giờ bị xóa |
| 21 | **v1.2, giao diện và tham số** (HUD-13, PNL-04, PNL-13, mục 4.1.3, 6.1, 6.2): hiển thị n/3 lượt Emergency repair, lý do khóa, toast khi nhận lượt. Tách tham số Emergency repair và tham số kẹt thành các dòng riêng |
| 22 | **v1.2, test case và phụ lục C** (mục 7.1): thêm nhóm Emergency repair (10 mục), 2 mục Commander bất khả xâm phạm, 6 mục xử lý kẹt, 1 mục boss kẹt, 2 mục nút tua. Phụ lục C thêm mục 13-15 |
| 23 | v1.3, chi phí sửa Fortress (REP-01, GLD-07, mục 3.6.1, 3.10.1, 6.2): đổi repair_gold_per_hp (0.4 gold/HP) thành repair_gold_per_pct (4 gold cho 1% máu tối đa), giá không tăng theo FORT_HP nên meta HP không làm giá sửa lệch đi |
| 24 | v1.3, trần armor (mục 3.5.1, 3.6.1, APL-03): ghi rõ armor luôn 0% ở MVP, trần 75% và 60% chỉ để dự phòng cho relic, meta hoặc nâng cấp thành \[Could] |
| 25 | v1.3, Pause (TIME-08, CMD-01, CMD-04, PNL-07, PNL-12): ở COMBAT và BOSS_COMBAT Pause làm panel chỉ đọc, không đổi priority; PREP không giới hạn. Đổi priority chỉ ở Commander mode, thời gian thực |
| 26 | v1.3, tải quét mục tiêu (mục 3.6.5, TWR-15, ACP-01): nav_progress do quân cập nhật một lần, tower chỉ đọc; tower lệch pha theo slot_id; thêm chỉ tiêu quét dưới 1 ms/frame và phương án dự phòng hình chiếu x |
| 27 | v1.3, hoàn tác bán (PNL-10, SELL-02, ALR-12, BLD-02, test mục 7.1): hoàn tác 3 s thời gian thực, tự hủy khi PREP kết thúc, có giao dịch khác hoặc Abandon; khôi phục đủ trạng thái tower; thêm 9 mục test và Phụ lục C mục 16 |
| 28 | **v1.4, buff một wave và StartSelect sang \[Should]** (mục 2.2, 2.7, 3.1, FLOW-06, 3.2.1, 3.2.2, RUN-01, 3.3.2, 3.9.1, 3.10.1, 3.10.2, 3.11.1, 3.12.1, SAV-04, SCR-02, SCR-03, SCR-04, SCR-11, 4.1.3, HUD-07, PNL-06, 4.2.1, INP-01): MVP bấm Play vào thẳng RunLoading với start_wave = 1, starting_gold = 150; Chơi lại ở RunEnd vào RunLoading; shop còn 5 mục (tổng ≈ 2100 danh vọng); gold_pct_buff = 0. Giữ nguyên ID BUF-01..08, STR-01..08 |
| 29 | **v1.4, thang xử lý kẹt thu gọn** (mục 3.7.4, NAV-02, NAV-07, NAV-08, NAV-10, NAV-11, NAV-14, WAVE-03, BOSS-04, mục 5.4, 6.2, Phụ lục C mục 14, test 7.1): chuyển hop (NAV-07), NAV-10, watchdog (NAV-11), overlay debug và bot soak 200 wave sang \[Should]. Giữ lại recycle (NAV-08) và cull (NAV-09) vì cull ngay sau bậc 1 mâu thuẫn nguyên tắc "không xóa quân ngay" và làm mất thưởng người chơi. Nghiệm thu MVP: chạy tay hoặc script ≥ 20 wave ở x3, cull dưới 0.1%. Thang kẹt của boss độc lập với NAV-07 |
| 30 | **v1.4, migration save sang \[Should]** (mục 3.12.1, 3.12.3, SAV-07, SAV-08): chỉ bỏ migration và save.premigrate.bak. Giữ lại khôi phục run gián đoạn (3.12.4, PRS-05) vì FLOW-03 và run_flag phụ thuộc vào nó và chi phí thấp; giữ SAV-09 đến SAV-19 vì là hệ quả của checksum và quy trình ghi, không tốn thêm việc |
| 31 | **v1.4, hoàn tác bán sang \[Should]** (SELL-02, BLD-02, PNL-10, ALR-12, test 7.1, Phụ lục C mục 10): MVP xác nhận bán ở mọi cấp để bù cho việc không có hoàn tác |
| 32 | **v1.4, tiếng Anh sang \[Should]** (mục 2.7, LOC-01, LOC-06, mục 4.6, SET-05, test 7.1, Phụ lục C mục 18): MVP chỉ tiếng Việt, giữ kiến trúc tr(), CSV theo khóa, placeholder có tên, font và LOC-03 để thêm ngôn ngữ sau không phải sửa code |
| 33 | **v1.4, accessibility thu gọn** (ACC-01, ACC-03, mục 4.6, test 7.1): chuyển 3 preset mù màu và tương phản cao sang \[Should]. Giữ lại ACC-05 (giảm rung), ACC-06 (giảm nhấp nháy, giới hạn 3 lần/giây áp dụng mọi hiệu ứng) vì chi phí thấp và liên quan an toàn, cùng UI-05 làm kênh thay thế màu |
| 34 | **v1.4, âm thanh thu gọn** (mục 4.5, AUD-04, AUD-06): chuyển nhạc phân lớp, tăng tempo nhạc boss, panning, lọc thông thấp khi Pause sang \[Should]. Giữ lại ducking (AUD-05) vì mục 4.3 yêu cầu còi T1 "không bị nhạc lấn", và crossfade, quy tắc Pause cho SFX |
| 35 | **v1.4, rebind phím sang \[Should]** (INP-05, INP-09, mục 4.6, test 7.1): MVP phím cố định, tab Điều khiển chỉ đọc. Giữ lại SET-01 (xác nhận 10 s khi đổi độ phân giải) vì tránh kẹt màn hình sai độ phân giải |
| 36 | **v1.4, lịch và phụ lục** (mục 7.3, Phụ lục B, Phụ lục C mục 17, 18): lịch nghiệm thu viết lại theo bảng phân công mới, mốc boss chơi được là tuần 7, kiểm thử time scale ở tuần 6. Giữ nguyên 10 tuần, không kéo dài |
| 37 | v1.4, hộp thoại giao dịch và chuyển state (SCR-14, SELL-02, PNL-11, test 7.1): hộp thoại bán, sửa chỉ hợp lệ trong PREP, tự đóng không thực hiện khi PREP kết thúc, kiểm tra lại state lúc xác nhận, không dừng đồng hồ PREP. Lỗ hổng xuất hiện khi hoàn tác bán chuyển sang \[Should] và MVP dùng xác nhận thay thế |
| 38 | v1.4, giá xây lại công trình STARTER_KIT (TWR-13): gộp STARTER_KIT với StartPack, xây lại giá thường, giá trị đầu tư tính theo gold đã trả |
| 39 | v1.4, FRENZY và recycle (EN-02, EN-03, NAV-08, test 7.1): quân bị recycle giữ cờ FRENZY, đồng hồ giới hạn cứng không reset, cull ở giây 300 có log cờ frenzy |
| 40 | v1.5, xây lại tower bị phá (Phụ lục C mục 2, SLOT-01, SLOT-02, SLOT-08, BLD-07, TWR-02, TWR-03, TWR-13, SELL-03, SHP-04, PNL-01, ALR-07, mục 3.2.2, 3.3.4, 6.7, test 7.1): slot RUINED nhớ loại và cấp. Xây lại giữ 100% cấp, giá bằng tổng cost cấp 1 đến cấp cũ theo TowerData (hệ số 1.00, không theo invested_gold). Chỉ là tiện ích thao tác, tổng gold không đổi so với xây cấp 1 rồi nâng. Thay quy tắc "về cấp 1" của TWR-03 và mục 38 ở trên |
| 41 | v1.5, số liệu (mục 1.4, 3.7.6, 3.8.10): bảng boss tính lại từ hp_mult, dmg_mult chưa làm tròn (bản cũ dùng giá trị làm tròn 2 chữ số nên lệch vài đơn vị, ví dụ Stomp wave 5 là 57 không phải 58). Kiểm tra cân bằng thô wave 5 sửa pha lõi ~9 s thành ~14 s và tổng ~73 s. SCL-02 thêm công thức budget sau soft cap. Mục 1.4 ghi chiều làm tròn mặc định |
| 42 | v1.5, bổ sung chỗ thiếu định nghĩa (mục 3.2.1, 3.2.2, 3.2.4, TIME-02, TIME-06, GLD-09, RWD-01, SPN-10, WAVE-01, CharacterStats, UI-04, INP-01): chỉ huy xuất phát ở Frontline; Pause được ở mọi state; early_call_bonus cộng ở SUMMARY; RunState thêm thống kê run; "tower dùng nhiều nhất" định nghĩa theo sát thương; thêm commander_low_hp_warning_pct; UI-04 dùng state_changed khớp EventBus; INP-01 dùng toggle_hud, buff_menu |
| 43 | v1.5, sửa trình bày và tham chiếu: mã tài liệu SRS-EW và tên game ở mục 1.1 (bỏ SRS-EATD), bước 4 và 5 của mục 3.2.4 tách thành mục danh sách, tham chiếu Retreat ở mục 3.5.5 trỏ 3.8.8, Phụ lục A thêm RUN và DAT, mục 1.3 thêm 7 thuật ngữ, ghi chú CharacterStats cho commander_mode_damage_mult khớp mục 6.4 |
| 44 | v1.5, mục 6: dọn bản hợp nhất (hai mục 6.7 thành 6.7 và 6.8, bỏ tiêu đề và đoạn rỗng, bỏ 5 dòng trùng ở bảng Boss chung vì vi phạm DAT-01), thêm DAT-06 (nguồn chuẩn), thêm tham số còn thiếu (sell_undo_window, spawn_overlap_radius, spawn_retry_delay, spawn_retry_timeout, escort_budget_ratio, intro_count, commander_low_hp_warning_pct, thời gian UI). Các dòng cũ của nhật ký nhắc "mục 6.1, 6.2" trỏ về cấu trúc mục 6 trước v1.5 |
| 45 | v1.6, xử lý góp ý rà soát SRS v1.5. Bổ sung: CMB-09 và sword_max_targets (giới hạn cleave), TWR-16 (nav_progress thống nhất cho quân đi bộ và quân bay, đổi mô tả First ở mục 3.6.5), làm rõ REP-01 và thêm REP-06 (missing_pct là số thực, ví dụ 1050 HP còn 1033 tốn 7 gold), PRJ-08 (Cannon không knockback), BOSS-40 và boss_melee_point (mục 6.7), EN-10 (điều kiện chuyển hành xử Healer), MODE-02 (thuật toán chọn điểm hạ, thêm deploy_clear_radius), OVL-07 và retarget_batch_size (retarget theo lô), ACC-09 (chỉ báo thị giác thay âm thanh), mục 6.9 và tiền tố EVB (danh mục EventBus), phạm vi start_mult (mục 3.2.4), TIME-03 làm rõ PREP kế tiếp luôn ở x1, và 14 test case mới ở mục 7.1. Xóa commander_mode_damage_mult khỏi CharacterStats (mục 3.5.1, 6.4) vì bất khả xâm phạm dùng cờ chặn (CMD-10). Đã đối chiếu và không sửa: REP-01 và AGG-01 đến AGG-06 đã được định nghĩa ở mục 3.6.1 và 3.5.6 (góp ý báo thiếu là nhầm), AUD-05 đã có test (mục 7.1, nhóm UI mục 7). Phụ lục C mục 21 thêm các giá trị chờ xác nhận |
| 46 | v1.6, xử lý góp ý vòng hai. Sửa lỗi do bản v1.6 đầu: xóa dòng TWR-05 thừa ở cuối mục 6.9; thiếu dấu chấm ở test giá sửa mục 7.1. Bổ sung: deploy_shockwave_radius, deploy_shockwave_distance và sửa PRJ-08 cho khớp shockwave Deploy (mục 3.5.5); sword_max_targets ở mục 6.4; EVB-03 dùng summary_data; EVB-24 retreat_zone_changed; REP-01 và PNL-04 làm rõ sửa một phần khi thiếu gold; damage_by_tower_type và run_gold_earned chỉ dùng trong lượt chơi (mục 3.2.2, 7.1); TWR-16 đổi sang mét còn lại tới thành để so sánh giữa các lane; TGT-07 (tower không cần line-of-sight); CRD-06 và bat_max_per_target (Bat không chiếm melee_slot, \[Should]); bước 7 Overload làm rõ GONE bỏ hitbox; BOSS-40 làm rõ quân xếp hàng sau Bulwark không tính kẹt; Phụ lục C mục 22, 23. Đã đối chiếu và không sửa: Barricade RUINED giữ obstacle là chủ đích (SLOT-02, SLOT-03 vẫn giữ làn 4 m); Frontline không hồi máu là chủ đích (mục 3.5.5); lạm dụng i-frame Deploy không xảy ra vì mode_switch_cooldown 5 s áp dụng hai chiều và Deploy chỉ từ Commander (MODE-03) |
| 47 | v1.6, xử lý góp ý vòng ba và tự rà soát. Bổ sung: DMG-06 (công thức sát thương chung lên quân thường, dealt_mult cộng dồn, taken_mult nhân, làm tròn gần nhất; mục 1.4); ward_mult cho BUFF_WARD tách khỏi fortress_armor_pct nên không chịu trần APL-03 (mục 3.6.1, 3.10.2); WAVE-07 cho phép gọi wave sớm ở PREP boss với cùng trần 40 gold; NAV-05 ghi rõ chỉ huy không chặn kín được hành lang nhờ SLOT-03. Tự rà soát v1.6: OVL-07 bỏ mâu thuẫn "giữ nguyên vị trí" với "đòn hụt", ETG-03 trỏ OVL-07, GLD-07 dùng missing_pct, sai số test nav_progress đổi sang mét, glossary thêm nav_progress và lane_curve, sửa số test mới thành 14. Đã đối chiếu và không đổi cơ chế: chỉ huy bất tử chặn đường không khả thi vì làn 4 m, gọi wave sớm ở PREP boss chỉ đổi thời gian chuẩn bị lấy tối đa 40 gold |
| 48 | v1.6, xử lý góp ý vòng bốn. Bổ sung: BOSS-41 và barrage_hold_distance 13 m (Barrage bắn từ 18 m nhưng chỉ dừng khi nằm trong tầm Arrow cấp 1, trước đó không tower nào bắn trả được); EN-04 và spawn_grace_max_time 10 s (quân trong spawn_grace không tấn công, không hold, tự hết grace); khóa time_scale từ T-20 mở khi đồng hồ boss dừng chứ không chờ hết wave (TIME-03, BTM-04, HUD-14); bộ đếm hoàn tác bán dừng khi Pause (PNL-10, sell_undo_window); BRW-08 ghi rõ chủ đích cooldown Emergency repair không reset; 3 test mới. Đã đối chiếu và không đổi cơ chế: Emergency repair bị cooldown sau thưởng là chủ đích (BRW-08), thưởng vẫn là một lượt dự trữ. Bốn mục lặp lại từ vòng ba (chỉ huy chặn đường, công thức sát thương lên quân thường, BUFF_WARD với trần giáp, gọi wave sớm ở PREP boss) đã xử lý ở mục 47 |
| 49 | v1.6 sửa mâu thuẫn nội bộ của v1.6. DEAD-03, bảng state 3.5.2 (Deploying) và 3.5.5 (Deploy) ghi rõ bất tử trừ sát thương TRUE của Overload, khớp bước 3 mục 3.8.7 và OVL-02. Thanh kỹ năng (4.1.3) chuyển Retreat từ Commander sang Frontline, khớp RET-01 và RET-07. ETG-01 sửa "gần Fortress hơn" thành "xa Fortress hơn quân (đã đi qua)". Nút tua mở khóa khi đồng hồ boss dừng: sửa ô BOSS_COMBAT ở bảng HUD theo state và câu cuối HUD-14, khớp TIME-03. STARTER_KIT: giá trị đầu tư khởi đầu 0, cộng giá các lần nâng, bán hoàn 60% phần đó (SHP-01, SELL-04, PNL-10, test 1 nhóm Fortress, tower ở 7.1), khớp SELL-01. SPN-02: tower bỏ qua quân còn spawn_grace thay vì mọi quân trong spawn_zone, khớp EN-04. GLD-02: số nổi hiển thị gold_reward(w) theo RWD-02, khớp RWD-01; mục 12 của nhật ký này giữ nguyên làm lịch sử. Mục 2.8: mỗi boss miễn nhiễm hai loại sát thương ở pha 1, khớp 3.8.2. PNL-04: nút sửa xám khi gold không đủ trả ceil(min(1, missing_pct) × repair_gold_per_pct), khớp REP-01. Kết thúc Run (3.2.2, bước 4 mục 3.2.4): cộng total_runs thêm 1. |
| 50 | **v1.7, chuyển slot NEAR/FAR sang ô grid (mỗi ô là một slot sinh sẵn từ GridData).** Giữ 6 slot WALL W1-W6; N1-N4, F1-F4 thay bằng ô grid 2 m (bố cục ô do GridData của từng map khai báo), tối đa max_ground_buildings = 8 công trình nên tổng vẫn 14. Sửa: mục 1.2 (Won't), 1.3 (Build slot, thêm Ô grid, no_build_lane), 2.2, 2.7, 3.2.2 (RunState), 3.6.2 (viết lại, SLOT-01 đến SLOT-06, thêm GRID-01 đến GRID-06, tham số bố cục grid, ô tham chiếu), 3.5 (command_post), BOSS-08, TWR-08, TWR-15, bước 5 Overload (3.8.7), luồng xây 3.6.4, thêm BLD-08, SELL-03, 3.9.1, STARTER_KIT và StartPack (N1-N4 thành G_0_1, G_0_2, G_1_1, G_1_2), PNL-01, 4.2.1 (phím B), MSE-02, MSE-04, TUT-01, DAT-06, 6.2 (GridData), 6.3 (nhóm Grid), 6.7, EVB-13, EVB-14 (slot_id kiểu StringName), 7.1 (test 4 sửa, thêm test 14-16), 7.3 tuần 3, Phụ lục A (GRID), Phụ lục B, Phụ lục C mục 22 và thêm mục 24. Không đổi: luồng xây bằng menu gold, nâng cấp UPG, xây lại BLD-07, bán SELL, Overload chỉ phá công trình mặt đất, NAV-05 và BOSS-03 (vẫn dựa vào làn 4 m của SLOT-03) |
| 51 | v1.7, **di chuyển tower ở PREP** (mục 1.3, 2.2, 2.7, 3.6.4, 3.8 PREP boss, PNL-02, 4.2.1, INP-01, 6.9, 7.1, 7.3, Phụ lục A, C): thêm MOV-01 đến MOV-07 (chỉ PREP, tới slot EMPTY hợp lệ theo zone, giữ cấp, priority, giá trị đầu tư, tôn trọng trần grid, nguyên tử, miễn phí), phím M và action relocate, EVB-25 tower_moved, test 17-20, Phụ lục C mục 25 |
| 52 | v1.7, **hoán đổi tower và dọn đổ nát** (mục 1.3, 2.2, 2.7, SLOT-02, SLOT-08, GRID-04, 3.6.4, BLD-08, SELL-03, 3.8 PREP boss, PNL-01, PNL-02, EVB-25, 7.1, 7.3, Phụ lục A, C): di chuyển chỉ trong cùng nhóm vị trí (WALL với WALL, ô grid với ô grid), không còn WALL xuống ô grid hay ngược lại nên trần grid không đổi khi di chuyển; đích OCCUPIED thì hoán đổi hai tower, đích RUINED thì hoán đổi tower với đống đổ nát (MOV-01 đến MOV-07 viết lại). Thêm CLR-01 đến CLR-04: dọn slot RUINED về EMPTY ở PREP, miễn phí, trả lại 1 chỗ trên grid (ground_used giảm 1, trần vẫn 8). GRID-04 tách rõ trần max_ground_buildings với số chỗ đã dùng ground_used. EVB-25 thêm swap_kind. Test 17-19 viết lại, thêm test 21. Phụ lục C mục 24, 25 chốt. Thay quy tắc "chỉ tới slot EMPTY" và "WALL xuống ô grid" của mục 51 |
| 53 | v1.7, **gộp NEAR và FAR thành zone GROUND** (mục 1.3, 2.2, 2.7, 3.6.2, SLOT-05, GRID-01, GRID-03, 3.6.3, TWR-08, 3.7 TOWER_GROUND, max_attackers_per_tower, BOSS-04, bước 5 Overload, STARTER_KIT, StartPack, 6.2 GridData, 7.1, 7.3, Phụ lục A): NEAR và FAR không có luật nào khác nhau (cùng loại tower, chung trần 8, cùng nhóm mục tiêu, cùng bị Overload). cell_id đổi từ N_c_r, F_c_r sang G_c_r để không đổi khi chỉnh map; ô tham chiếu thành G_0_1, G_0_2, G_1_1, G_1_2. Cần luật riêng cho một phần mặt đất thì thêm trường zone trong GridData |
| 54 | **v1.8, vòng lặp Frontline** (mục 3.5.10, 3.5.11, 3.9.1, UPG-06, CMD-10, HUD-15..17, GameConfig mục 6.3): Aura Tiền tuyến, gold chỉ huy 1.25, XP 100%/50% theo hit_by_commander, giới hạn cấp tower theo Cấp Chỉ huy (4/8) để chặn chiến lược nâng tower rồi đứng yên |
| 55 | **v1.8, Skill Tree MVP** (mục 3.3.6, 3.5.12, RWP, SKL, SCR-17, EVB-26..31, INP-01, 4.2.1): REWARD_PICK chuyển từ \[Should] sang \[MVP], level tối đa 3, 3+3 ô, 3 chủ động, 5 bị động, 3 stat, Reroll 1. Merge, level 4-5, mở ô, kéo thả chuyển \[Should] |
| 56 | **v1.8, xóa Overload và Retreat, thêm Enrage** (mục 3.8.1, 3.8.4 đến 3.8.11, TWR-08/09, DEAD-04, MODE-08, BRW-02/05/07, BOSS-08/16/29/30/36, HUD-01/04/10/14, ALR-03..06, TIME-03, EVB-17/24, tham số GameConfig, test mục 7.1): bỏ 8 bước giải quyết trong một frame, sát thương TRUE lên Fortress, phá tower hàng loạt, Retreat Zone và phím F. Thay bằng ENR-01..06 |
| 57 | **v1.8, Emergency repair:** giữ 3 lượt, cooldown 60 s; +1 lượt chuyển từ "hoàn thành wave boss" sang "diệt boss" (BRW-07), gắn thưởng với chiến đấu trực tiếp |
| 58 | **v1.8, chuyển sang \[Should]:** Barrage, di chuyển và hoán đổi tower (MOV), STARTER_KIT (shop còn 4 mục), 2 priority nâng cao, PNL-05, HUD-10, UI scale, LOD, con trỏ động, TUT-06/07, tab Gameplay của Settings |
| 59 | **v1.8, test** (mục 7.1): xóa các test Overload, Retreat, ép x1 T-20; thêm F1..F15. Lịch 7.3 viết lại theo mốc A (W7), B1 (W9), B2 (W10), đóng băng (W11) |
| 60 | **v1.8, giả định kỹ thuật G1..G7:** phiên 6 giờ, tối đa 2 phiên mỗi người mỗi tuần; W5 đã Done; GridData đã dựng; Firebomb là BLAST; armor chỉ huy chỉ từ Armored; commander_level không giảm; Aura áp cả tower WALL |
| 61 | **v1.8, bản hợp nhất đầy đủ** (16/10/2026): toàn bộ thay đổi 54 đến 60 được áp thẳng vào văn bản của v1.7, không còn phải đọc kèm tệp "thay đổi". Quyết định khi hợp nhất: (a) commander_level bắt đầu ở 0 để khớp tích lũy 2n² + 3n của XP-04; (b) bảng boss mục 3.8.10 tính lại đúng công thức (wave 10 Bulwark armor_hp 2669, core_hp 2002, Stomp 77; bản thay đổi ghi gần đúng 2664/1998); (c) đổi tên BUFF_FURY từ "Cuồng nộ" sang "Nổi giận" để không trùng Enrage; (d) mục 2.7 MVP bỏ tab Gameplay của Settings (khớp bảng phân công), hành vi mặc định cố định; (e) ETG-08 (tên cũ OVL-07) và các tham chiếu cập nhật; (f) đưa bảng số liệu SKL-10..15 vào mục 3.5.12.1 đến 3.5.12.3 thay vì trỏ sang tệp ngoài |
| 62 | **v1.8, sửa mâu thuẫn W6 (TimeManager, input, chết và hồi):** (a) DEAD-01 chỉ áp ở Frontline, khớp 3.2.4 và DEAD-09; thêm DEAD-10 (`commander_died` đúng một lần, cause MVP là ENEMY_DAMAGE, phân biệt với end_type COMMANDER_DIED); (b) CHAR-04 trỏ sang CHAR-08: chỉ buffer dodge, skill, attack, không buffer mode_switch, 1 ô, ghi đè theo ưu tiên, xóa khi đổi ngữ cảnh; (c) CHAR-07: một timeline combo, bỏ combo_reset_time (mục 3.5.1, 3.5.3); (d) TIME-10 ba loại đồng hồ, TIME-11 Pause theo tập lý do (USER, REWARD_PICK), RunState mục 3.2.2; (e) END-01 xử lý điều kiện thua cuối frame; (f) EVB-10 ghi rõ cause và số lần phát. Chưa đổi `event_bus.gd`: cần PR riêng thêm tham số cho EVB-01, 08, 10, 18 |
| 63 | **v1.8, chết và hồi (W6):** thêm EVB-32 `commander_low_hp_changed(is_low)` cho DEAD-07; thêm tham số `fall_y_threshold` (CharacterStats) cho DEAD-06; chỉ huy bỏ qua mọi sát thương ở PREP và SUMMARY (DEAD-05) |
| 64 | **v1.9, camera** (mục 2.2, 2.5, 3.2.1, 3.3.2, 3.5.2, 4.2, MSE-08, HUD-10, EVB-35, test CM1..CM8): thêm 4.2.3 (CAM-01 đến CAM-15). Frontline bám nhân vật và zoom gần, Commander và PREP dịch bằng WASD trong camera_bounds do Level đặt tay, không nhớ vị trí dịch, C về giữa. HUD-10 bản rút gọn lên \[MVP]. Cuộn chuột và kéo chuột vẫn \[Could] |
| 65 | **v1.9, Trạm hồi phục** (mục 3.6.6 HLT-01 đến HLT-19, SKL-26, BLD-09, UPG-03, TWR-01, SELL-05, PNL-14, HUD-18, ALR-17, ALR-18, FBK-12, AUD-07, EVB-33, EVB-34, test HT1..HT14): tower thứ tư, không tấn công, kho HP 300, hút bằng E sau hold 1.0 s, tối đa 2, chỉ ô grid, không tự hồi, chuẩn hóa sát thương theo căn bậc hai dmg_mult |
| 66 | **v1.9, bỏ regen Commander** (mục 3.5.1, 3.5.7, HUD-11, 6.4): xóa commander_regen_pct_per_sec và HUD-11; Commander mode bất khả xâm phạm nên không cần hồi. prep_heal_pct hạ 60% xuống 35% |
| 67 | **v1.9, SKL-26 Trạm hồi phục** (SKL-04, RWP-06, 3.5.12.2): bị động thứ sáu, chỉ vào pool sau khi đã xây trạm (heal_station_built). Mỗi level +5 HP/s tốc độ hồi, drain cố định nên k tăng. Pool 6 bị động, 3 ô bị động nên trần vẫn 27 lượt chọn |
| 68 | **v1.9, tài khoản và đồng bộ (MVP rút gọn từ bảng phân công v3)** (mục 3.13 ACCT-01 đến ACCT-12, SAV-17, mục 3.12.1, 6.3, 6.8, SCR-02, SCR-18, SET, ACP-08, mục 5.4, EVB-36, test AC1..AC5): local-first qua SaveRepository, chơi khách, auth.cfg riêng, revision và device_id, xung đột do người chơi chọn |
| 69 | **v1.9, bảng xếp hạng (MVP rút gọn từ bảng phân công v3)** (mục 3.14 LBD-01 đến LBD-10, SCR-19, test AC6..AC8): một dòng tốt nhất mỗi tài khoản, xếp theo waves_cleared, run_elapsed, thời điểm gửi; top 50 và hạng của mình; kiểm tra hợp lý ở máy chủ |
| 70 | **v1.9, tham số và dữ liệu** (mục 6.2, 6.3, 6.4, 6.6, 6.7, 6.8): thêm nhóm Trạm hồi phục, camera, tài khoản; bảng EVB-33 đến EVB-36; test 18 cập nhật phạm vi EVB |
| 71 | **v1.9, tiền tố, vai, lịch, Phụ lục C** (Phụ lục A thêm HLT, CAM, ACCT, LBD; Phụ lục B; mục 7.3; Phụ lục C mục 30 đến 37): các điểm cần nhóm xác nhận gồm SELL-05, các giá trị khởi điểm, người làm máy chủ và rủi ro backend gói miễn phí |
| 72 | **v1.9, bảng phân công v3 và lịch** (mục 7.3, ACCT-10, ACCT-11, Phụ lục C mục 17, 36, 37): hạn cuối tuần 13 (14/12), diễn tập 17/12; tuần 10 đến 12 làm 3 buổi mỗi tuần; đóng băng gameplay 29/11 và toàn bộ tính năng 6/12; báo cáo và video dời sang tuần 13 |
| 73 | **v1.9, online lên MVP rút gọn** (mục 2.2, 2.7, 3.1, 3.13, 3.14, ACCT-02..12, LBD-01..10, SCR-02, SCR-05, SCR-18, SCR-19, 4.6, 5.4, EVB-36, test AC, Phụ lục A, B): rút gọn gồm không hàng đợi nền (thử lại ở RunEnd hoặc mua shop kế tiếp), không hộp thoại chọn bản (lấy bản revision cao hơn, giữ save.conflict.bak), bỏ trạng thái CONFLICT, lọc tên là \[Should]. Settings thêm tab Tài khoản |
| 74 | **v1.9, cắt khỏi MVP sang \[Should]** (mục 2.7, RWP-03, SKL-04, SKL-08, SKL-13, SKL-15, 3.5.12.2, 3.5.12.3, REP-06, AUD-05, TUT-04, TUT-05, SCR-05, SCR-17, 4.6, INP-05, test F7, F9, F15, mục 7 của nhóm UI): Reroll, ducking, tab Điều khiển và Dữ liệu, TUT-04/05, thẻ Bền thành, bị động Focus và Lightstep. Pool MVP còn 4 bị động và 2 thẻ stat, nhịp bão hòa 24 lượt chọn |
| 75 | **v1.9, đồng bộ phân vai với bảng phân công v3** (Phụ lục B, EVB-35): CameraRig chuyển từ Player & Combat sang Art / Level / Audio; SaveRepository và save/load thuộc Tower & Build; thang xử lý kẹt, TIME-06 và nhắm Trạm hồi phục thuộc Enemy & Wave. Không đổi yêu cầu chức năng |
| 76 | **v1.9, tín hiệu tiếp tục ở SUMMARY** (mục 3.3.4, 6.9, EVB-37, TIME-02): thêm summary_continue_requested, do SummaryPanel phát khi bấm Tiếp tục hoặc hết 10 s đếm ngược (thời gian thực, dừng khi Pause). Wave FSM nghe tín hiệu này để rời SUMMARY sang REWARD_PICK hoặc PREP, bỏ bộ đếm riêng đang tính theo game time. Không đổi yêu cầu chức năng |
| 77 | **v2.0, PREP và Hazard Trial** (mục 2.2, 2.8, 3.1, 3.2.3, 3.3.1, 3.3.2, 3.15, WAVE-11, WAVE-12, TIME-02, TIME-08, TIME-11, DEAD-11, XP-06, CAM-16, HUD-19, HUD-22, HUD-23, EVB-38, EVB-40, EVB-41, test HZ1 đến HZ8): bỏ đếm ngược PREP, gọi wave sớm và phím G; thêm nút Bắt đầu wave và state HAZARD_TRIAL. Nguồn: preview_srs_v2.0_hazard.md (chốt 05/11) |
| 78 | **v2.0, Mithril** (mục 3.6.1, 3.9, 3.9.3, MTH-01 đến MTH-07, REP-07, PNL-04, PNL-13, HUD-20, EVB-39, 6.5): sửa Fortress ở PREP chỉ bằng Mithril, mỗi viên 20%; bỏ sửa bằng gold (REP-01, REP-04 đến REP-06, GLD-07) |
| 79 | **v2.0, vũ khí** (mục 3.5.13, WPN-01 đến WPN-12, BRW-09, BOSS-01, HUD-21, PNL-15, FBK-13, EVB-42, EVB-43, test WP1 đến WP8): 5 biến thể kiếm, boss wave 5 đến 25 rơi cây chưa có; bỏ Trượng phép và UNLOCK_WAND |
| 80 | **v2.0, xây dựng** (mục 1.3, 2.7, 3.6.2 đến 3.6.6, SLOT-05, GRID-03, GRID-04, GRID-07, TWR-13, TWR-15, TWR-17, BLD-08, BLD-10, BLD-11, UPG-01 đến UPG-06, SELL-03 đến SELL-06, CLR-02, HLT-01, HLT-07, HLT-08, FRT-03, 6.3, test Fortress, tower): 3 WALL + 3 ô grid, lưới 9 hàng phủ hành lang 23.5 m (bản đầu ghi 6 hàng và 16 m, sửa theo Phụ lục C mục 61), bỏ no_build_lane và SLOT-03, tower 36 cấp với 3 bậc model, cổng bậc ở cấp 13 và 25, trụ có sẵn khóa bán tới wave 3; bỏ MOV-01 đến MOV-07, EVB-25 và phím M |
| 81 | **v2.0, đầu run, thắng và endless** (mục 1.2, 3.2.1, 3.2.2, 3.2.4, END-07 đến END-10, FLOW-01, FLOW-06, GLD-06, STR-06, SCR-11, SCR-20, SCR-21, 4.7, TUT-01, TUT-14 đến TUT-17, flags.tutorial_done, ACCT-04, EVB-21, EVB-44, EVB-45, test VC và TU): 0 gold, hai trụ có sẵn, tutorial một lần theo tài khoản, victory_wave 30 rồi endless; bỏ STARTER_KIT (SHP-01 đến SHP-04), TUT-02 và ALR-08 |
| 82 | **v2.0, quân địch** (mục 3.7.1, 3.7.3, 3.7.4, 3.7.5, 3.7.6, 3.7.8, EN-16 đến EN-27, SPN-13, SPN-14, SCL-06, NAV-02, NAV-06, NAV-15, BOSS-04, BOSS-40, test NE): 7 loại mới, Brute sửa, tắt va chạm giữa quân, tối đa 5 loại mỗi wave, kịch bản wave 1-30, công thức scale từ wave 31; bỏ WAVE-07 |
| 83 | **v2.0, bảng cân bằng** (mục 1.4, 5.5, 6.1, 6.2, 6.6, 6.10, DAT-06, DAT-07, BAL-01 đến BAL-07, test BL1 đến BL4): số liệu cân bằng sinh từ `balance/balance.xlsx` bằng script Python và `openpyxl`, có runner kiểm config. Phụ lục E thêm danh sách mã bỏ; Phụ lục C thêm mục 38 đến 60 (quyết định tự đặt, sau đó đã duyệt 05/11) |
| 84 | **05/11: sửa theo review nhất quán (7 mục)** (HZT-07, HZT-16, MTH-02, HUD-22, RWD-01, RWD-02, FRT-02, GLD-02, GLD-10, BRW-01, EVB-05, GRID-07, GRID-08, SLOT-05, BOSS-03, BOSS-40, END-07, WAVE-13, mục 3.3.1, 3.3.4, EVB-37, EVB-44, EVB-46, SCR-20, RUN-02, SPN-15, LBD-04, LBD-06, BAL-05, mục 6.3, Phụ lục B, trang đầu, mục 2.5, 7.3, test HZ9 đến HZ12, Fortress và tower 4 và 21, VC5, AC9, BL3): (1) kết thúc Hazard Trial khi quân tự nổ và cùng frame; (2) một công thức gold cho phòng, hệ số chỉ huy áp một lần; (3) giữ đường và vùng cấm xây quanh boss_melee_point; (4) thứ tự rời SUMMARY ở wave thắng; (5) định nghĩa run_elapsed và lịch sinh trải đủ spawn_duration để sàn máy chủ không từ chối điểm thật; (6) Phụ lục B và nhật ký dòng 80 đổi bố cục 6 hàng thành 9 hàng, hành lang 23.5 m; (7) trang đầu tách thiết kế đã duyệt với lịch và phân vai chờ chốt, 13 tuần khớp mục 7.3. Quyết định tự đặt ghi ở Phụ lục C mục 62 đến 66 |
| 85 | **07/11: đồng bộ theo code UI tuần 9** (HUD-20, EVB-30): ô Mithril có nút "Sửa thành" mở panel Fortress (trước đây chỉ là dấu gợi ý); skill_slots_changed thêm tham số levels để thanh slot của màn REWARD_PICK đọc cấp skill thay vì tự nhớ |
| 86 | **11/11: bake lại navmesh quanh công trình grid** (GRID-06, GRID-07, GRID-09, mục 3.7.4, Phụ lục C mục 67) |
| 87 | **11/11: đồng bộ theo code UI tuần 10** (mục 4.1.3, HUD-15, HUD-16, HUD-17, HUD-21, HUD-24, ACC-07, WPN-02, PNL-15, EVB-47): thêm nút mũi tên ẩn/hiện kỹ năng (HUD-24, \[Should]) chỉ ẩn phần hiển thị, phím 1-3 vẫn dùng được, ACC-07 ghi ngoại lệ khi người chơi tự ẩn; đổi tên "kiếm gốc" thành "kiếm thường" ở mọi chỗ cho khớp tên trong game; bỏ dòng vùng "Dưới trái, trên thanh HP chỉ huy" vì mâu thuẫn với HUD-15 (thanh HP chỉ huy nằm ở trên trái); thanh XP và biểu tượng Aura đặt ở trên trái cạnh HP chỉ huy, hai hàng ô skill và ô vũ khí ở dưới trái trên ô Emergency repair; thêm xp_gained để thanh XP tô riêng phần XP từ chỉ huy và từ tower |
| 88 | **12/11: đồng bộ theo code UI Hazard Trial và cảnh báo tuần 10** (HUD-22, HUD-23, HZT-01, HZT-07, ALR-18, ALR-20, mục 3.6.6, EVB-48 đến EVB-51): chữ hiển thị cho người chơi gọi Hazard Trial là "tháp" (nút "Rời tháp", nhãn "Chỉ số trong tháp không mang ra ngoài", toast "Đã rời tháp", kết quả thua ghi "Thất bại"); thêm heal_store_low_pct (0.20) cho cảnh báo kho Trạm hồi phục sắp cạn; thêm bốn tín hiệu cho Hazard Trial: nhóm quái và thưởng ở Tháp, tiến độ trong tháp, yêu cầu vào và yêu cầu rời |
| 89 | **12/11: đồng bộ theo code UI cửa hàng và bảng xếp hạng tuần 10** (SHP-06, LBD-08, mục 6.2, 6.6): thiếu danh vọng thì số còn thiếu nằm ở dòng giá trên nút Mua (nút xám), vì chữ trên nút xám khó đọc; ghi rõ các trường của ShopItem, đơn vị hiển thị của effect_base và effect_step, nơi đặt tệp; ghi API fetch_leaderboard và dạng dữ liệu trả về |
| 90 | **12/11: đồng bộ theo code UI panel Xây, Tháp và Trạm hồi phục tuần 10** (BLD-10, GRID-07, UPG-06, PNL-02, FRT-03, ALR-19, mục 3.5.13, 7.1 mục 18, F6): chữ lý do chặn kín đường đổi thành "Đường đi sẽ bị chặn"; chữ khóa nâng cấp đổi thành "Yêu cầu chỉ huy: cấp N"; bảng vũ khí và ví dụ ALR-19 ghi tên hiển thị tiếng Việt kèm tên hiệu ứng (Hàn Sương Kiếm, Lôi Kiếm, Xích Tiêu Kiếm, Nộ Kiếm, Truy Phong Kiếm) |
| 91 | **16/11: bộ đòn và AI của Bulwark** (mục 3.8.2, 3.8.2.1, BOSS-06, BOSS-07, BOSS-40, BOSS-44 đến BOSS-50, HZT-14, PRJ-08, FBK-06, mục 6.6, test Boss 9 đến 13, Phụ lục C mục 68, 69): thêm Đánh thường, Stomp x3 và Combo khi đánh chỉ huy; chọn đòn theo hướng của chỉ huy và máu boss; mở khóa đòn theo lần xuất hiện; khoảng nghỉ sau đòn lớn; tâm mọi Stomp dời tới điểm chùy nện, 1.25 chiều cao phía trước. Cập nhật 17/11: chọn hành động bằng điểm số (utility) thay cho chuỗi luật, thêm hành động bỏ chỉ huy để tiến lên đập công trình khi chỉ huy đứng ngoài tầm, boss trong Hazard Trial quay nhanh gấp đôi, boss quay về phía công trình trước khi Stomp, khiêu khích không khóa cứng mục tiêu, đuổi chỉ huy không tính là kẹt (bảng thứ tự mục tiêu của Bulwark, BOSS-04, BOSS-46, BOSS-47, HZT-14, mục 6.6, test Boss 10, Phụ lục C mục 68). Trạng thái: đề xuất, chờ nhóm duyệt |
| 92 | **16/11: đồng bộ theo code UI tuần 11** (mục 3.2.4, mục 3.3.2, ACCT-05, ALR-02, PNL-05, END-10, SCR-11, SCR-21, VC3, ENR-01, ALR-03, ALR-04, ALR-07, ALR-09, ALR-21, HUD-25, MSE-06, mục 6.3): tiêu đề RunEnd dùng "đợt quái thứ N" thay cho "wave N"; cảnh báo boss gọi "Boss" thay cho "Mech" và banner Cuồng nộ ghi "Boss đã vào trạng thái cuồng nộ"; tower bị phá trong 2.5 s (bằng thời gian sống của toast) dùng chung một toast được cập nhật số lượng (tower_ruined_merge_seconds); cảnh báo boss ở đợt kế một lần mỗi wave; thêm ALR-21 (biểu tượng theo tầng, dòng chính và dòng phụ, không dấu chấm câu); thêm HUD-25 (xem trước đợt quái ở PREP, nút ">" / "<" bên trái ẩn hiện cả khung như HUD-24); ô đếm đợt quái trong COMBAT có hai dòng riêng "Quân địch:" và "Thời gian:", tên căn phải và số căn trái để dấu hai chấm thẳng hàng; banner và toast ở giữa rộng tối đa 440 px rồi xuống dòng; hover quân hiện trait; thêm tham số tower_ruined_merge_seconds và hover_info_delay; ALR-02 dùng tín hiệu máu thấp của chỉ huy và có banner "Chỉ huy sắp gục"; xem trước wave boss ở mục 3.3.2 theo HUD-25 (tên boss, "(Boss)", vũ khí sẽ rơi), miễn nhiễm pha 1 và boss_timer chuyển sang \[Should]; PNL-05 là bản đầy đủ của HUD-25; ACCT-05 không đồng bộ trong suốt run |
| 93 | 21/11/2026. Đồng bộ HUD và panel trong run. B/V bật tắt bảng, bảng trượt giữa cạnh phải, ba ô chủ động trên HUD, bị động và vũ khí trong bảng Chỉ huy. Cụm tốc độ chung khung tài nguyên. Cảnh báo máu ở thanh HP, bỏ toast mất trụ. Cập nhật giao diện nâng cấp, bán, sửa và dọn, mục 4.1–4.3 và ca nghiệm thu liên quan. |
| 94 | 21/11/2026. Đồng bộ luồng chọn kiếm và quay về bảng Chỉ huy, lý do tạm dừng WEAPON_PICK, hộp thoại khôi phục lượt chơi, xác nhận bỏ cuộc hoặc thoát và xác nhận thiết lập hiển thị. |

| 93 | **22/11: cập nhật camera Hazard Trial** (HZT-11, CAM-09, CAM-16 đến CAM-19, MSE-01, MSE-10, HZ7, Phụ lục C mục 39 và 70): góc nhìn thứ ba bám vai, chuột xoay, cuộn chuột zoom vào, giữ Alt để bấm HUD; chỉ huy quay và di chuyển theo camera; aim theo tâm màn hình, nền phòng là khối cầu 60 m |
| 95 | 24/11/2026. Kịch bản wave 1-30: Bulwark ở wave 5, 15, 25 và Skeletal Centipede ở wave 10, 20, 30 (mục 3.8.2, 3.8.10, BOSS-22); lần xuất hiện của boss đếm theo từng boss thay vì wave_index / boss_wave_interval, nên Stomp x3 mở ở Bulwark wave 15 và Combo ở wave 25 (BOSS-48, test Boss 11). SCL-04 bỏ mốc người mới thua ở wave 8-12. |
| 96 | 24/11/2026. Cân bằng XP lần 1 theo bot (balance/BALANCE_LOG.md): xp_commander_pct 1.0 lên 1.25, xp_tower_only_pct 0.5 xuống 0.4 (bảng XP mục 3.5.11, XP-06, CMD-10, FRT-03, mục 6.3, test F1, Phụ lục C mục 15). Hai giá trị nằm trong GameConfig, không sinh từ balance.xlsx. |
| 97 | 25/11/2026. Camera góc thứ ba ở hành lang: F5 bật tắt ở Frontline và Commander (mục 2.2, 3.1, 3.2.3, MSE-01, MSE-10, mục 4.2.3, bảng phím, CAM-09, CAM-12, CAM-17, CAM-20, INP-01, Phụ lục C mục 71). Hazard Trial không đổi. Cập nhật 26/11: góc nhìn thứ ba chỉ khóa hướng ngắm, mặt chỉ huy theo hướng di chuyển (3.5.3, CAM-17, CAM-20). |
| 98 | 29/11/2026. Slot WALL tăng từ 3 lên 4 (W1-W4), tổng công trình tối đa từ 6 lên 7 (mục 2.2, 2.7, 3.2.2, 3.6.2, SLOT-02, 7.1, Phụ lục C mục 22). Map arena mới có 4 ô vuông trên thành cho slot WALL. W2 vẫn là starter_cannon_slot. Số liệu cân bằng theo 6 công trình cần chạy lại với 7 |
| 99 | 29/11/2026. Giao diện quán rượu và quầy hàng (PR 271): Play cho chỉ huy ra cửa rồi vào thẳng Run, Run nạp nền nên bỏ màn chờ RunLoading khi đi từ MainMenu (mục 3.2, SCR-02); trạng thái đồng bộ chuyển từ MainMenu sang tab Tài khoản (ACCT-07); nút Mua vẫn bấm được khi thiếu danh vọng và báo số còn thiếu trong hộp kết quả, bỏ dòng số dư sau khi mua (SHP-06, SHP-09); tab Điều khiển chỉ đọc vào MVP (SCR-05, INP-05) |

## Phụ lục E. Mã đã bỏ

### v2.0

Các mã dưới đây đã xóa khỏi bảng của mục 3 đến 7. Số mã không được dùng lại cho nghĩa mới.

| **Mã** | **Nội dung cũ** | **Lý do bỏ** |
| --- | --- | --- |
| WAVE-07 | Gọi wave sớm liên tục để bơm gold | Bỏ gọi wave sớm và thưởng gọi sớm; PREP kết thúc bằng nút Bắt đầu wave (WAVE-11) |
| GLD-07 | Chi phí sửa Fortress bằng gold | Sửa Fortress ở PREP chỉ bằng Mithril (MTH-03) |
| GLD-09 | early_call_bonus cộng ở SUMMARY | Bỏ thưởng gọi wave sớm |
| REP-01 | Sửa bằng gold +10%, +25%, đầy HP | Thay bằng sửa bằng Mithril (MTH-03, REP-07) |
| REP-04 | Đầy HP thì từ chối, không trừ gold | Thay bằng MTH-04 |
| REP-05 | Không sửa bằng gold trong COMBAT | Thay bằng MTH-05 |
| REP-06 | Giá sửa không đổi theo cấp FORT_HP | Hết giá sửa bằng gold; FORT-04 vẫn giữ phần meta |
| SLOT-03 | Làn thông thoáng 4 m bảo đảm bằng no_build_lane | Bỏ no_build_lane; đường đi bảo đảm bằng luật cấm chặn kín (GRID-07) |
| MOV-01 đến MOV-07 | Di chuyển và hoán đổi tower \[Should] | Bỏ di chuyển tower; người chơi chọn loại và slot khi xây |
| EVB-25 | tower_moved | Đi cùng MOV |
| SHP-01 đến SHP-04 | Luật STARTER_KIT \[Should] | Thay bằng hai trụ có sẵn đầu run (mục 3.2.1, SELL-06) |
| ALR-08 | Cảnh báo PREP còn 5 s | PREP không còn đếm ngược |
| TUT-02 | Gợi ý gọi wave sớm (G) | Bỏ phím G; thay bằng TUT-15 (bấm Bắt đầu wave) |

**Tham số, phím và mục bỏ theo** (không phải mã yêu cầu): prep_time_early, prep_time_late, prep_early_until_wave, prep_time_boss, early_call_gold_per_sec, early_call_cap, early_call_bonus (RunState), repair_gold_per_pct, repair_step_small_pct, repair_step_large_pct, no_build_lane_min_width, no_build_lane_min_ratio, ally_phase_time, avoid_radius và avoid_priority (EnemyData), tower_gate_lv2 và tower_gate_lv3 (đổi tên thành tower_gate_tier2, tower_gate_tier3), phím G (call_wave), phím M (relocate), slot W4 đến W6, mục shop STARTER_KIT và UNLOCK_WAND, Trượng phép, bảng chỉ số tower 3 cấp (thay bằng 36 cấp trong bảng cân bằng), bảng gold theo wave tham chiếu v1.7.

### v3.0 (03/12/2026)

Các mã dưới đây đã xóa khỏi bảng của mục 3 đến 7 ở v3.0 (luồng trận liền mạch của Update 1). Số mã không được dùng lại cho nghĩa mới; cơ chế mới mang mã mới ghi ở cột cuối.

| **Mã** | **Nội dung cũ** | **Lý do bỏ / thay bằng** |
| --- | --- | --- |
| FLOW-03 | run_flag ghi khi bắt đầu Run và ở mỗi SUMMARY | Không còn SUMMARY; ghi khi wave bắt đầu spawn và khi boss chết (FLOW-08) |
| RUN-02 | run_elapsed chỉ tính COMBAT và BOSS_COMBAT | Tính game time cả run trừ mọi lúc pause, kể cả intro boss (RUN-03) |
| END-07 | Thắng khi wave victory_wave vào SUMMARY; màn thắng dừng game, nút Chơi tiếp | Thắng khi boss wave 30 chết, quân trên map chết theo, panel tự đóng 5 s không pause (END-11) |
| WAVE-05 | Quân lẻ 60/240/300 s tính từ lần spawn cuối của wave đang chạy | Tính riêng từng wave theo nhãn wave, cull tính như chết cho clear (WAVE-21) |
| WAVE-09 | Wave boss kết thúc khi spawn_queue rỗng và hết quân | Wave boss theo boss_timer, không chồng wave, chờ map sạch rồi PREP 30 s sau boss (WAVE-18, WAVE-19) |
| WAVE-11 | PREP chỉ kết thúc khi bấm Bắt đầu wave | Bỏ PREP bắt buộc; đồng hồ wave và nút wave kế tiếp (WAVE-14, WAVE-15, WAVE-16) |
| WAVE-12 \[Should] | Công tắc tự bắt đầu wave | Wave đã tự chạy theo đồng hồ |
| WAVE-13 | Thứ tự rời SUMMARY (màn thắng, REWARD_PICK, PREP) | Không còn SUMMARY và REWARD_PICK dạng pha |
| RWP-01 | Vào REWARD_PICK khi pending_picks > 0, game dừng | Ba lá bài ở đáy màn hình, không dừng game (RWP-10) |
| RWP-04 | Bỏ qua lượt chọn có hộp xác nhận | Không có Bỏ qua (RWP-12) |
| RWP-08 | Pause trong REWARD_PICK, Esc không đóng màn | Lá bài chỉ đọc khi Pause (RWP-13) |
| TIME-03 | Tốc độ giữ từ PREP sang COMBAT, về x1 ở BOSS_INTRO và SUMMARY | Giữ suốt run, chỉ về x1 trong intro boss rồi tự trả lại đúng mức đã chọn (TIME-12) |
| TIME-08 | Pause thì panel chỉ đọc ở COMBAT, BOSS_COMBAT, HAZARD_TRIAL; PREP không giới hạn | Chỉ đọc ở mọi pha, ngoại lệ panel vũ khí (TIME-13) |
| TIME-11 | Tập lý do pause USER, REWARD_PICK, WEAPON_PICK, STRUCTURE_CONFIRM, VICTORY | Tập lý do mới, thêm lý do của intro boss (TIME-14) |
| CMB-08 | Cooldown chạy trong PREP và SUMMARY, dừng trong REWARD_PICK | Cooldown chạy suốt trận, chỉ đứng khi Pause và intro boss (CMB-11) |
| CMD-02 | Emergency repair miễn phí, chỉ ở Commander mode, 3 lượt, hồi chiêu 60 s | Gộp với sửa bằng Mithril thành một hành động ba điều kiện (CMD-11, CMD-12, REP-08) |
| CMD-05 | Trong PREP panel đổi target, xây, sửa Fortress, đổi vũ khí dùng ở cả hai chế độ | Bỏ khóa PREP, thao tác theo chế độ (CMD-14) |
| CMD-07 | Emergency repair khi Fortress đầy: từ chối | Gộp vào danh sách từ chối của sửa thành (CMD-11, REP-10) |
| CMD-08 | Hồi thừa vẫn tốn lượt và cooldown, tooltip "Hồi thừa" | Nay tốn cả Mithril, bỏ tooltip "Hồi thừa" (CMD-13) |
| CMD-09 | Điều kiện Emergency repair: Commander mode, còn lượt, cd = 0, chưa đầy, không Pause | Tập điều kiện mới: còn lượt, có Mithril, gần thành (CMD-11) |
| MODE-06 | Chuyển chế độ khi wave sang SUMMARY: hoàn tất bình thường | Không còn SUMMARY (MODE-09) |
| DEAD-05 | Chết trong PREP hoặc SUMMARY: không xảy ra | PREP có điều kiện, chết được trong PREP (DEAD-12) |
| DEAD-11 | HP về 0 trong Hazard: phòng kết thúc DIED, về PREP với đúng HP lúc vào | Không còn thắng/thua phòng; phạt 30% tổng sát thương đã nhận (DEAD-13) |
| FRT-02 | Gold chỉ huy: quân có hit_by_commander nhân frontline_gold_mult 1.25 | Vàng theo đòn kết liễu (FRT-07) |
| XP-05 | Thanh XP và số lượt chờ trên HUD, chọn ở REWARD_PICK | Thẻ không dừng trận, không hiện số lượt (XP-07) |
| XP-06 | XP Hazard tích trong phòng, cộng khi rời, chờ REWARD_PICK | Cộng ngay theo từng quân, nhân hệ số wave (XP-08) |
| WPN-03 | Đổi vũ khí chỉ trong PREP | Đổi trong trận bằng F hoặc panel, có hồi chiêu (WPN-13, WPN-19, WPN-20) |
| WPN-11 | Vũ khí rơi khi wave boss vào SUMMARY, không tự trang bị | Nhận ngay khi boss chết và tự cầm (WPN-14) |
| REP-02 | Emergency repair theo CMD-02, không tốn Mithril | Một hành động sửa thành ba điều kiện, tốn Mithril (REP-08) |
| REP-07 | Sửa trong PREP chỉ bằng Mithril | Bỏ khóa PREP (REP-08 đến REP-12) |
| FORT-06 | SUMMARY khi Fortress dưới 30%: gợi ý sửa bằng Mithril ở PREP kế | Bỏ SUMMARY và gợi ý theo pha; viền thanh HP dưới 25% (FORT-07) |
| SLOT-06 | Vòng sáng slot ở PREP, tắt ở COMBAT | Vòng sáng theo chế độ (SLOT-09) |
| TWR-01 | Tower hồi đầy đầu mỗi PREP | Thưởng PREP có điều kiện hồi 35% (TWR-18) |
| BLD-02 | Bấm Xây đúng frame PREP kết thúc, nguyên tử | Giao dịch nguyên tử trong trận, kiểm lại mọi điều kiện lúc xác nhận (BLD-12) |
| BLD-04 | Xây khi Pause: cho phép (ở PREP) | Điều kiện chung: không Pause, không ở Hazard (BLD-13) |
| BLD-05 | Bấm Bắt đầu wave hoặc vào Hazard khi menu xây mở | Không còn nút Bắt đầu wave (BLD-14) |
| SELL-02 | Bán chỉ ở PREP, hộp thoại SCR-14, hoàn tác \[Should] | Bán trong trận, hộp xác nhận trong dock không dừng game, không hoàn tác (SELL-08, BLD-19) |
| SELL-06 | Trụ có sẵn bán được từ PREP wave 3, hoàn 60% | Mở bán lúc wave 3 bắt đầu spawn, hoàn theo SELL-01 (SELL-09) |
| CLR-01 | Dọn đổ nát chỉ ở PREP | Dọn trong trận theo điều kiện chung (CLR-05) |
| PRJ-06 | Hủy projectile khi hết SUMMARY hoặc kết thúc Run | Không còn SUMMARY, wave chồng nhau (PRJ-09) |
| HLT-03 | Phím E và hold chỉ trong COMBAT, BOSS_COMBAT | Điều kiện theo Pause và Hazard, không theo pha (HLT-20) |
| HLT-08 | Không tự hồi; không dùng trạm ở PREP | Bỏ cấm dùng ở PREP, thêm không xóa hiệu ứng (HLT-21) |
| HLT-11 | Hiển thị bằng thanh kho trên HUD và toast ALR-18 | Billboard E thay panel HUD và toast (HLT-22) |
| HLT-16 | Hold đủ đúng frame wave sang SUMMARY | Không còn SUMMARY, bỏ không thay |
| SPN-01 | MVP một điểm spawn ở cực phải; \[Should] 2-3 điểm | Arena có 3 lối spawn ở MVP (SPN-16, SPN-17) |
| SPN-09 | Boss sinh ở giây 0 của BOSS_COMBAT | Boss xuất hiện khi đã sinh 50% hộ tống (SPN-18) |
| SPN-11 | Wave boss kết thúc khi spawn_queue rỗng và enemies_alive == 0 | Clear tuần tự theo nhãn wave (mục 3.3) |
| SCL-03 | par_time dùng thời lượng kế hoạch; queue dồn thì xuống Slow | Bỏ clear_mult; par_time chỉ còn là đồng hồ wave (mục 3.3) |
| RWD-01 | Thưởng hiện tức thì, ví thật cộng ở SUMMARY | Thưởng cộng ngay khi diệt (RWD-06) |
| RWD-02 | kill_gold = gold_reward × cmd_mult (frontline_gold_mult theo hit_by_commander) | Gold theo đòn kết liễu (RWD-07) |
| EN-15 | Quân sống sót qua PREP (lỗi): hủy khi vào PREP kế | PREP chỉ có khi map sạch; quân wave cũ tồn tại hợp lệ khi wave mới spawn |
| BTM-01 | boss_timer bắt đầu ở giây 0 của BOSS_COMBAT | Bắt đầu khi boss sinh giữa wave, đứng trong intro (BTM-05) |
| BOSS-17 | BOSS_INTRO 4 s, camera lia tới boss, hiện tên và miễn nhiễm | Dải tên boss 2 s khi boss xuất hiện, state BOSS_INTRO đóng băng tất cả (BOSS-51) |
| BOSS-18 | Khóa input, chỉ huy bất tử, cho Pause và Skip sau 1 s | Đóng băng tất cả 2 s, không bỏ qua, không cần bất tử (BOSS-52) |
| BOSS-19 | time_scale về x1, đồng hồ chưa chạy trong intro | Đồng hồ đứng theo lý do pause của intro (BOSS-52, BTM-05, TIME-12) |
| BOSS-20 | Hết intro thì boss và hộ tống sinh, đồng hồ chạy | Hộ tống sinh trước, boss sinh sau hộ tống thứ ceil(N/2) rồi mới intro (SPN-18, BTM-05) |
| BRW-04 | par_time_boss = 0.6 × boss_timer, mốc 0.7/1.3 | Bỏ clear_mult; wave boss không có đồng hồ wave |
| BRW-07 | +1 lượt Emergency repair khi vào SUMMARY với waves_cleared tăng | Cộng ngay lúc boss trên arena chết (BRW-10, REP-11) |
| BRW-09 | Vũ khí từ boss cùng thời điểm BRW-07, vào túi | Nhận ngay lúc boss chết và tự cầm (BRW-11) |
| GLD-02 | Số nổi gold; ví thật chỉ tăng ở SUMMARY | Gold cộng ngay khi quân chết (GLD-12) |
| GLD-03 | Thua giữa wave: gold chưa cộng bị hủy | Không còn gold chờ cộng (GLD-15) |
| GLD-08 | Gold ở SUMMARY cộng đúng một lần, thua cùng lúc không cộng | Cộng theo từng quân một lần (GLD-12, GLD-13) |
| GLD-10 | Gold Hazard Trial cộng khi rời phòng, có frontline_gold_mult | Cộng ngay từng quân, nhân hệ số thưởng (GLD-14) |
| PRS-04 | Kết thúc ở wave 1 chỉ có buffer 50% | Bỏ wave_prestige_buffer (PRS-07) |
| PRS-05 | Crash dùng prestige_pending ghi ở SUMMARY | Dùng run_flag ghi khi wave bắt đầu spawn và khi boss chết (PRS-08) |
| MTH-02 | Nguồn Mithril duy nhất là thắng Hazard Trial (mithril_reward(w)) | Mithril rơi khi diệt quân (MTH-08) |
| MTH-03 | Sửa Fortress bằng Mithril chỉ ở PREP, 20% mỗi viên | Sửa thành ba điều kiện (MTH-09, mục 3.6.1) |
| MTH-04 | Đầy HP thì từ chối; tooltip "thắng Hazard Trial để nhận" | Từ chối theo luật sửa thành (REP-09, REP-10) |
| MTH-05 | Không sửa bằng Mithril ngoài PREP | Giao dịch Mithril nguyên tử mọi lúc (MTH-11) |
| MTH-06 | Emergency repair không tốn Mithril | Gộp thành một hành động tốn Mithril (MTH-09) |
| SAV-04 | Thời điểm ghi gồm SUMMARY, không ghi trong COMBAT | Thời điểm ghi mới (SAV-20) |
| SAV-05 | Ghi ở SUMMARY xong trước màn tổng kết | Bỏ SUMMARY (SAV-20) |
| HZT-01 | Vào phòng chỉ trong PREP, từ xa bằng E | HZT-17, HZT-18 |
| HZT-02 | Nhóm 5 quân của wave sắp tới, boss cộng 4 | HZT-21, HZT-23 |
| HZT-03 | Chỉ số quân y như wave thật | Máu và sát thương nhân theo hệ số (HZT-22) |
| HZT-04 | Không đụng wave thật; boss trong phòng cho gold, XP, không Mithril | HZT-23, HZT-24 |
| HZT-05 | Kẹp sát thương chỉ huy 10% máu con nhiều máu nhất | Bỏ kẹp (HZT-25) |
| HZT-06 | Bản sao một chiều, về PREP với đúng trạng thái lúc vào | Có phạt máu, thưởng cộng ngay (HZT-26) |
| HZT-07 | Ba kết quả WON, LEFT, DIED, về PREP | CLEARED, LEFT, DIED, không thắng thua, về chỗ đã vào (HZT-28) |
| HZT-08 | Thưởng cộng khi rời phòng, WON có Mithril | Thưởng theo từng quân (HZT-27) |
| HZT-09 | Không vào lại tới PREP wave sau | Khóa tới khi wave mới bắt đầu spawn (HZT-19) |
| HZT-13 | Ngoài phòng bản đồ không có quân | Trận chính chạy tiếp (HZT-30) |
| SCR-09 | SummaryPanel tổng kết wave | Bỏ tổng kết wave (mục 3.3) |
| SCR-10 | BossIntro overlay tên boss và miễn nhiễm | Dải giới thiệu boss (SCR-22); miễn nhiễm dưới thanh máu boss (HUD-36) |
| SCR-14 | Hộp thoại giao dịch chỉ hợp lệ trong PREP, dừng game | Hộp xác nhận Bán/Thu hồi trong dock, không dừng game (SCR-24) |
| SCR-17 | Màn RewardPick có nút Bỏ qua, về PREP | Thẻ thưởng là phần HUD không dừng game (HUD-35) |
| SCR-20 | Màn thắng dừng game, nút Chơi tiếp | Panel tự đóng 5 s, hạng C/B/A, không pause (SCR-23) |
| HUD-01 | Fortress ≤ 30% nhãn NGUY CẤP | Viền thanh đỏ phập phồng dưới 25% (HUD-27) |
| HUD-02 | Thanh máu boss dưới giữa, icon miễn nhiễm cạnh tên | Thanh máu boss trên thẻ thưởng, icon miễn nhiễm dưới thanh (HUD-36) |
| HUD-03 | Bộ đếm quân enemies_alive và queue | Bộ bài wave thay (HUD-31) |
| HUD-13 | Ô Emergency repair n/3, chỉ Commander | Nút tròn sửa thành ba điều kiện (HUD-29) |
| HUD-15 | Thanh XP dưới HP chỉ huy, số lượt chọn chờ, toast lên cấp | Vòng XP quanh avatar, không số lượt, không toast (HUD-26) |
| HUD-18 | Panel trạng thái Trạm hồi phục cạnh HP chỉ huy | Billboard trạm (HUD-37) |
| HUD-19 | Nút Bắt đầu wave chỉ ở PREP | Nút wave kế tiếp (HUD-32) |
| HUD-20 | Ô Mithril có nút nhỏ "Sửa thành" ở PREP | Hàng Gold · Mithril và nút tròn (HUD-29) |
| HUD-21 | Ô vũ khí trong bảng Chỉ huy, đổi chỉ ở PREP | Ô F (HUD-28) và ô vũ khí trong panel Nhân vật (PNL-22) |
| HUD-22 | HUD trong phòng Hazard: bảng trên giữa, nút Rời tháp dưới giữa, toast kết quả | Nút rời Hazard cạnh nút tua (HUD-33), toast rời (ALR-22) |
| HUD-23 | Chỉ báo Tháp Hazard Trial trên map ở PREP | Billboard cổng (HUD-37) |
| HUD-25 \[Should] | Khung xem trước đợt quái ở PREP | Bộ bài wave (HUD-31, MVP) |
| PNL-01 | Panel Build mở ở PREP | Panel Xây trong trận ở Commander (PNL-16) |
| PNL-02 | Panel Tower (PREP hoặc COMBAT) | Panel Tháp thứ tự mới, có Bán và Thu hồi, gồm trạm hồi (PNL-17) |
| PNL-03 | Panel priority riêng | Gộp vào panel Tháp, nút chữ FIRST/NEAREST (PNL-17) |
| PNL-04 | Panel Fortress sửa bằng Mithril ở PREP | Một nút sửa ba điều kiện (PNL-18) |
| PNL-05 \[Should] | Wave preview đầy đủ | Bộ bài wave có thẻ nguyền rủa và thẻ boss (HUD-31) |
| PNL-07 | COMBAT không Nâng cấp, Bán; priority chỉ Commander | Mọi giao dịch làm trong trận (mục 3.6.4) |
| PNL-10 \[Should] | Hoàn tác bán 3 s | Không có hoàn tác sau khi bán (BLD-19) |
| PNL-11 | Panel tự đóng khi vào COMBAT | Luật tự đóng mới (PNL-19) |
| PNL-12 | Panel khi Pause: PREP cho thao tác, COMBAT chỉ đọc | Pause luôn chỉ đọc (PNL-20) |
| PNL-13 | Panel Fortress chỉ hiển thị Emergency repair, không nút | Một nút sửa chung (PNL-18) |
| PNL-14 | Panel Trạm hồi phục riêng | Dùng chung panel Tháp (PNL-17) |
| PNL-15 | Panel vũ khí đổi chỉ ở PREP, có tầm đánh | Độ bền, nút sửa, trang bị trong trận (PNL-21) |
| CAM-11 | BOSS_INTRO camera lia tới boss 4 s | Camera giữ nguyên khi trận đóng băng 2 s (CAM-21) |
| ALR-01 | Fortress nguy cấp, T1 tại thanh HP | Viền thanh HP (HUD-27) |
| ALR-02 | Chỉ huy máu thấp, NGUY CẤP | Viền thanh HP (HUD-27) |
| ALR-09 | Toast wave kế là boss | Icon đầu lâu đỏ cạnh số wave (HUD-30) |
| ALR-10 | Toast tự hạ tốc độ | Bỏ toast, vẫn tự hạ (TIME-06) |
| ALR-12 \[Should] | Toast hoàn tác bán | Không có hoàn tác |
| ALR-17 | Toast trạm hồi bị hút cạn | Billboard trạm (HUD-37) |
| ALR-18 | Toast trạm hồi sắp cạn | Billboard trạm (HUD-37) |
| ALR-20 | Toast kết quả Hazard (Thắng / Đã rời / Thất bại) | Hazard không còn thắng thua; toast rời (ALR-22) |
| TUT-15 | Bấm Bắt đầu wave, nút xám chờ hai trụ | Bỏ nút Bắt đầu wave; đếm ngược trước wave 1 chờ hai trụ (TUT-18) |
| TUT-16 \[Should] | Gợi ý Hazard "5 quái của wave sắp tới, nhận Mithril" | Luật Hazard đổi (TUT-19) |
| ACC-07 | Đồng hồ và cooldown luôn kèm số; hồi chiêu vũ khí trong bảng Chỉ huy | Có ngoại lệ không số (Thu hồi, báo wave, độ bền ô F) (ACC-10) |
| EVB-03 | wave_cleared(wave_index, clear_time, summary_data) | wave_cleared(wave_index) theo clear tuần tự (EVB-53) |
| EVB-05 | enemy_died với gold theo hit_by_commander × frontline_gold_mult | enemy_died mang nguồn kết liễu, nhãn wave, Mithril rơi (EVB-54) |
| EVB-37 | summary_continue_requested() | Bỏ SUMMARY |
| EVB-38 | wave_start_requested() | next_wave_requested() (EVB-57) |
| EVB-41 | hazard_trial_exited(result WON/LEFT/DIED, ...) | Reason CLEARED/LEFT/DIED (EVB-55) |
| EVB-48 | hazard_trial_offered(wave_index, enemy_types, mithril) phát đầu PREP | Hệ số thưởng mỗi wave, cổng luôn có (EVB-56) |

**Tham số, phím và mục bỏ theo ở v3.0** (không phải mã yêu cầu): nút Bắt đầu wave và state SUMMARY, REWARD_PICK trong luồng chính (enum giữ trong code), summary_auto_advance (bộ đếm 10 s của SUMMARY), clear_mult (Fast 1.25, Normal 1.00, Slow 0.80), clear_mult_fast, clear_mult_normal, clear_mult_slow, clear_fast_threshold, clear_slow_threshold, par_time_boss_ratio, wave_gold_base, wave_prestige_buffer và prestige_buffer_ratio, frontline_gold_mult, tower_full_heal_on_prep, sell_undo_window, boss_intro_skip_delay, hazard_enemy_count, hazard_boss_escorts, hazard_damage_cap_pct, mithril_reward(w) (cột của WaveRewardTable), mithril_repair_pct (FortressStats), retreat_fade_time (CharacterStats), action retreat (phím F, nay dùng cho đổi vũ khí), action build_toggle, tín hiệu retreat_availability_changed, retreat_performed, wave_summary_ready, reward_skip_requested, lý do pause REWARD_PICK, STRUCTURE_CONFIRM, VICTORY, khóa chữ hud.emg.commander_only, panel.fortress.prep_only, alert.hazard.won, alert.hazard.died, panel trạng thái trạm hồi (heal_status), khung xem trước wave (wave_preview), gợi ý góc nhìn 5 s đầu trận, bảng modifier wave \[Should] cũ (Swift, Armored, Horde, Fog và công thức p = clamp(0.1 + 0.02w, 0, 0.5); Horde bỏ, Fog thành thời tiết Sương mù), Resource WaveModifier \[Should] (thay bằng WaveModifierData). **Gộp luật từ bản 2.1 (03/12):** bỏ boss_intro_freeze_time (mốc 2,65 s), boss_clear_countdown (đếm ngược sau boss, thay bằng post_boss_prep), boss_spawn_progress (boss ra sau hộ tống thứ ceil(N/2)), mithril_drop_chance (trong EnemyData, thay bằng mithril_drop_pct_basic và mithril_drop_pct_other trong GameConfig), boss_mithril_drop = 3 (nay 5, boss trong phòng Hazard không rơi), hazard_dmg_slope (đổi tên thành hazard_damage_mult_step, giá trị 0.15), hazard_hp_slope (hazard_hp_mult_step), fortress_repair_mithril_cost (repair_mithril_cost), wheel_hold_time (tách thành slot_wheel_hold cho phím G và weapon_wheel_hold cho phím F), slot_interact_range (slot_wheel_range), first_wave_countdown (opening_countdown), par_time_offset 15 s (wave_clock_extra 30 s), next_wave_button_delay (next_wave_min_age), wave_warning_time (wave_warning_window), modifier_start_wave và modifier_chance (curse_min_wave, curse_chance), last_hit_tower_gold_pct (tower_last_hit_gold_pct), loại đồng hồ FIRST_COUNTDOWN và BOSS_CLEAR (OPENING_COUNTDOWN, POST_BOSS_PREP), luật thời tiết xoay thứ tự cố định, last-hit nhân vào boss_gold, đếm ngược 30 s chạy ngay lúc boss chết, vòng sáng slot tự hiện theo chế độ.

Hết tài liệu SRS-EW-3.0.
