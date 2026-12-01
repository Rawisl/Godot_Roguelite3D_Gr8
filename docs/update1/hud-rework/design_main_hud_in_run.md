# HUD chính trong run (bản chốt 30/11)

## Tóm tắt
Tài liệu thiết kế cho đợt làm lại toàn bộ HUD, chưa đưa vào Godot.

> **Chỉ là wireframe.** Mọi thiết kế trong tài liệu này chỉ chốt bố cục, vị trí, kích thước, nội dung và hành vi của từng khối. Màu, icon, logo, ảnh và hiệu ứng trong mockup đều là hình tạm để minh họa; phần hình ảnh của giao diện sẽ được cập nhật ở một tài liệu khác.

## Nội dung chính
- Góc trên trái: avatar Commander trong vòng tròn, viền ngoài là XP, hai thanh máu Commander (đỏ) và Thành (xanh lá) gắn ngang bên phải vòng.
- Góc dưới trái: ba ô skill hình thoi và ô đổi vũ khí (phím F, dùng được ngay trong trận; viền ô là thanh độ bền).
- Gold · Mithril chỉ còn icon và số; tua, sửa khẩn cấp, wave kế tiếp / rời Hazard thành nút icon.
- Thu gọn thông báo: gộp thành một cột toast cam/vàng (tối đa 3); lên cấp, wave boss, thấp máu báo bằng hiệu ứng trên HUD.
- Bỏ panel trạng thái hồi máu ở trạm, phần đó chuyển sang billboard tại trạm.
- Vị trí và kích thước mọi khối trên màn 1920×1080.
- Màn thắng thu gọn. Màn giới thiệu boss tách sang tài liệu riêng `design_boss_intro.md`.
- Theo luồng trận liền mạch (không còn PREP và tổng kết wave): chọn thưởng thành 3 lá bài ở giữa đáy màn hình, không che màn; thanh máu boss dời lên ngay trên các lá bài.
- Mỗi mục có ghi file game hiện tại sẽ bị ảnh hưởng và các lưu ý khi đưa vào code.

Mockup: `mockup_preview/main_hud_in_run_mockup.html`.

## Bố cục
- Avatar Commander cùng hai thanh HP ở góc trên trái; các ô skill và ô đổi vũ khí (hình thoi ghép) ở góc dưới trái.
- Vòng tròn chứa logo (avatar Commander, mockup tạm vẽ hình cáo; bán kính 88, vòng XP 103), viền vàng, nền đen phủ khe giữa avatar và vòng XP để che đầu các thanh HP.
- Vòng XP bao ngoài avatar, đầy theo chiều kim đồng hồ từ đỉnh; lên cấp thì vòng sáng neon (màu `--lvup-neon`) khoảng 1 giây, dòng "LV UP" kèm mũi tên lên hiện trên avatar rồi bay lên mờ dần, sau đó vòng đếm lại. Lên cấp chỉ báo bằng hiệu ứng này, bỏ toast tier 3 "lên cấp" ở góc dưới phải (hiện phát từ `ui/hud/parts/xp_bar.gd`; chốt 30/11).
- Hai thanh HP gắn ngang bên phải vòng, đầu trái lùi dưới vòng, hai thanh sát nhau không khe:
  - Trên: HP Commander, đỏ `#b3261e`, dài 420, cao 47 (đơn vị viewBox).
  - Dưới: HP Thành, xanh lá `#3d7a45`, dài 308, cao 31.
- Đầy từ trái sang phải; 0% là trống sát mép vòng.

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
- Khi dùng: icon tối đi, lớp tối hình quạt bắt đầu từ đỉnh theo chiều kim đồng hồ và rút dần; số giây ở giữa (số nguyên trên 3 s, một chữ số thập phân dưới 3 s). Hồi xong thì viền lóe sáng một cái.
- Nhãn phím: số nhỏ trong ô tròn tí hon ở mép dưới, luôn hiện.
- Icon skill trong mockup là hình vẽ tạm.

- Ô thứ tư ở dưới cùng khép kín hình thoi: nút đổi vũ khí. Không có hồi chiêu; bấm thì icon xoay một vòng và viền lóe sáng. Phím F, bấm được ngay trong trận (mockup còn ghi tạm "Q").
- Độ bền của vũ khí đang cầm hiện bằng hiệu ứng progress chạy theo viền ô đổi vũ khí, không hiện số; hết độ bền thì tự về kiếm thường (xem `docs/update1/weapon-durability/design_weapon_durability.md`).
- Trên màn hình game giả, khối bốn ô là một panel chung kéo dời và đổi cỡ được, có hiện số đo theo màn 1920×1080.

## Vị trí trên màn 1920×1080
Bố cục kiezroth xuất từ mockup ngày 01/12 (x, y là góc trên trái, tính theo pixel màn 1920×1080):

| Khối | x, y | Cỡ |
|---|---|---|
| Avatar và hai thanh HP | 10, 10 | rộng 638 (avatar khoảng 194) |
| Chế độ Frontline/Commander | 241, 24 | 443×49 |
| Tua (nút tròn) | 1751, 27 | 132×124 |
| Nút icon: hai kiếm chéo (wave kế tiếp) / cửa mở + → rời Hazard | 1139, 75 | 130×119 |
| Số wave (+ icon đầu lâu từ wave ngay trước wave boss tới hết wave boss) | 736, 80 | 388×114 |
| Sửa khẩn cấp (nút tròn, gần trong suốt ở Frontline) | 508, 162 | 80×80 |
| Gold · Mithril (icon + số, hàng ngang) | 243, 174 | 249×50 |
| Dock panel: Fortress, xây, tower, trạm hồi, nhân vật | 1541, 224 | 379×553 |
| Xem trước wave (khi đồng hồ wave sau sắp hết) | 1546, 231 | 374×549 (trùng chỗ dock panel) |
| Banner: Boss cuồng nộ (3 giây) | 742, 266 | 611×87 |
| Gợi ý Hazard Trial (khi Commander tới gần cổng) | 737, 273 | 604×75 (trùng chỗ banner, không cùng lúc) |
| Gợi ý tutorial | 3, 336 | 553×341 |
| Skill và đổi vũ khí | 34, 717 | rộng 342 (mỗi ô khoảng 171) |
| Toast gộp (cam: cần chú ý, vàng: tin thường; tối đa 3) | 1545, 793 | 375×257 |
| Thanh máu boss | 397, khoảng 800 (sát mép trên các lá bài thưởng) | 1127×53 |
| Lá bài thưởng (3 lá, khi có lượt chọn) | giữa đáy màn hình, nhô khoảng nửa lá | cỡ lá do người làm chọn |

> **Lưu ý khi đưa vào Godot:** tọa độ và kích thước trong các bảng là số đo từ wireframe, chỉ để tham khảo. Khi dựng trong game mà thấy lệch so với wireframe (khối đè nhau, sai vị trí tương đối, không khớp ghi chú ở mục khác) thì chỉnh lại cho khớp bố cục trong mockup. Mọi chỗ chỉnh phải có người chạy game, xem tận mắt và duyệt; không chốt chỉ dựa vào số liệu.

Màn che lớn:

| Khối | x, y | Cỡ |
|---|---|---|
| Thẻ giới thiệu boss | 740, 320 | 440×145 (thẻ cũ; thiết kế mới nằm ở `design_boss_intro.md`, không dừng game) |
| Màn thắng | 614, 262 | 720×580 |
| Panel vũ khí | 564, 261 | 816×486 |


## Khung HUD có sẵn trong game (vẽ nét đứt trong mockup)
- Lấy từ `ui/hud/hud.tscn` và các phần con (nhánh `week12/hot-fix-v08`, 30/11); kích thước phụ thuộc nội dung là ước lượng. SafeArea lề trái/phải 58, trên/dưới 32.
- Luôn hiện: số wave, khối Gold/Mithril/nút tua, Emergency repair, chỉ báo chế độ.
- Hiện theo lúc: gợi ý tutorial, xem trước wave, dock panel bên phải, cảnh báo tier 1-3, thanh máu boss, gợi ý Hazard, 3 lá bài thưởng, nút wave kế tiếp / rời phòng Hazard.
- Màn che lớn: màn thắng, panel vũ khí. Bỏ tổng kết wave; chọn thưởng không còn là màn che.
- Không vẽ: viền xanh chế độ Commander (cả màn hình), thanh máu địch và mũi tên ngoài màn hình (theo vị trí lúc chạy), nút Hazard Gate (vị trí do code đặt, chưa kiểm).
- Chỗ đụng nhau thấy được: Emergency repair (58, 990) nằm đè dưới khối skill; giữa đáy màn hình giờ có 3 lá bài thưởng và thanh máu boss ngay trên; gợi ý góc nhìn đã bỏ.
- Xóa panel trạng thái hồi máu có trạm (`ui/hud/parts/heal_status.tscn`, chốt 30/11). Panel này hiện đang hiện phím E, việc giữ E đang làm (thanh giữ khi hồi), số trạm còn HP, và phát hai thông báo "Trạm hồi cạn" (tier 2) và "Trạm hồi phục sắp cạn" (tier 3). Sau khi xóa, hai thông báo và thanh giữ E chuyển sang billboard tương tác của trạm (chốt 01/12).
- Emergency repair (chốt 30/11): thành nút tròn, đặt ngay cạnh Mithril trong hàng Gold · Mithril; chỉ còn nút (bỏ chữ, bỏ khung). Ở chế độ Frontline nút gần như trong suốt (vì ở Frontline chỉ huy không dùng được, game chỉ cho dùng ở Commander). Số lượt còn lại và thời gian hồi: xem mục "Đã chốt các câu còn mở (01/12)".
- Tách khối Gold/Mithril/nút tua (chốt 30/11): nút tua thành nút tròn riêng; Gold và Mithril chỉ còn icon + số hiện có, xếp một hàng ngang (bỏ nền panel, bỏ chữ phụ).
- Nút wave kế tiếp / rời Hazard thành nút icon, bỏ chữ: wave kế tiếp là icon hai cây kiếm bắt chéo nhau, mũi kiếm hướng lên; bấm thì gọi wave sau ngay, không có thưởng; wave thường chỉ hiện sau khi wave đã chạy 30 s, wave boss chỉ hiện sau khi boss chết; rời phòng Hazard Trial là icon cánh cửa mở kèm mũi tên sang phải. Chữ "Bắt đầu wave boss" không còn; wave boss báo bằng icon đầu lâu cạnh số wave. Lý do không bấm được (đang tạm dừng, hộp thoại mở, tutorial) vẫn cần chỗ hiện, đề xuất tooltip khi rê chuột.

## Thu gọn thông báo (chốt 30/11)
Mục tiêu: bớt toast, để HUD tự báo khi được.

| Thông báo | Hiện tại | Quyết định |
|---|---|---|
| Lên cấp (tier 3) | Toast "lên cấp" góc dưới phải (`ui/hud/parts/xp_bar.gd:88`) | Bỏ toast; vòng XP sáng neon và dòng "LV UP ↑" trên avatar |
| Wave tới có boss (tier 2) | Toast "Boss ở đợt quái thứ {wave}" + "Kiểm tra miễn nhiễm trước khi bắt đầu" (`ui/hud/parts/alert_sources.gd:51`) | Bỏ toast; từ wave ngay trước wave boss tới hết wave boss, hiện icon đầu lâu hai sừng thay cho nó, đặt cạnh số wave (trên giữa màn hình, `ui/hud/parts/wave_counter`) |
| Lộ lõi boss (tier 2) | Toast "Lộ lõi" (`art/vfx/boss_fx_manager.gd:154`) | Bỏ |
| Nhận vũ khí mới (tier 2) | "Nhận vũ khí {name}. Đổi ở giai đoạn chuẩn bị" (`ui/hud/parts/weapon_slot.gd:101`) | Chuyển sang tier 3; chữ chỉ còn "Nhận vũ khí {name}." |
| Trạm hồi cạn (tier 2) | "Trạm hồi phục này đã hỏng, không còn khả năng phục hồi" (`ui/hud/parts/heal_status.gd:170`) | Bỏ toast; billboard của trạm tự hiện trạng thái cạn (chốt 01/12) |
| Hết giờ chuẩn bị (tier 2) | "Hết giờ chuẩn bị" (`ui/screens/confirm_dialog.gd:136`) | Bỏ thông báo (hộp xác nhận vẫn tự đóng) |
| Tự hạ tốc độ (tier 2) | "Đã hạ về x2 để giữ ổn định" (`autoload/time_manager.gd:68`) | Bỏ thông báo (vẫn tự hạ tốc độ) |
| Boss sắp cuồng nộ (tier 2), Boss cuồng nộ (tier 1) | Như hiện tại | Giữ nguyên |

Chữ hiển thị sửa trong `data/locale/strings.csv` (`alert.weapon_gained`). File của người khác cần tag chủ file khi làm (xem CONTRIBUTING mục 2).

## Thông báo sau khi thu gọn (chốt 30/11)
Gộp tier 2 và tier 3 thành một loại toast: một cột, một kiểu hộp (nền tối, viền 3px, bo góc 8, dấu màu bên trái, dòng chính + dòng phụ), một cỡ chữ. Tier chỉ còn quyết định thứ tự chờ và màu viền: cam = cần chú ý, vàng = tin thường. Tối đa 3 toast cùng lúc. Vị trí cột: góc dưới phải (1545, 793), theo bố cục kiezroth xuất 01/12.

Còn giữ:
| Loại | Thông báo | Chữ | Khi nào |
|---|---|---|---|
| Banner giữa màn hình | Boss cuồng nộ | "Boss đã vào trạng thái cuồng nộ" / "Nhanh hơn và đánh mạnh hơn cho tới khi bị hạ" | Boss hết đồng hồ |
| Toast cam | Boss sắp cuồng nộ | "Boss sắp cuồng nộ" / "Còn {seconds} giây" | Đồng hồ boss chạm mốc cảnh báo |
| Toast vàng | Nhận vũ khí | "Nhận vũ khí {name}." | Boss rơi vũ khí chưa có |
| Toast vàng | Thêm lượt sửa khẩn cấp | "Sửa khẩn cấp +1 ({value}/{max})" | Hạ boss được thêm lượt |
| Toast vàng | Rời Hazard Trial | Dòng chính "Đã rời tháp". Dưới đó tổng thưởng đã nhận trong lượt vào, mỗi loại một dòng phụ: "+{mithril} Mithril", "+{gold} vàng", "+{xp} XP". Hazard không còn thắng/thua; chết trong Hazard thì vào màn thua run | Rời phòng Hazard |
| Toast cam | Thành bị tấn công | "Thành đang bị tấn công" | Commander đang ở Hazard Trial và thành mất máu; tối đa 1 lần mỗi 10 s |

Đã bỏ hoặc thay bằng hiệu ứng trên HUD: lên cấp (vòng XP neon + "LV UP ↑"), wave tới có boss (icon đầu lâu hai sừng cạnh số wave), trạm hồi cạn và trạm hồi sắp cạn (billboard của trạm), lộ lõi, hết giờ chuẩn bị, tự hạ tốc độ. Chỉ huy / Thành thấp máu vốn không hiện banner, báo bằng viền đỏ của thanh máu.

Lưu ý: toast hiện chỉ có một dòng phụ (`ui/hud/parts/alert_layer.tscn`, nhãn `Sub`), nên toast Hazard cần thêm chỗ cho tối đa 3 dòng phụ; khóa `alert.hazard.won` và `alert.hazard.died` không còn dùng, chỉ giữ `alert.hazard.left`; chữ hiện nằm ở khóa `alert.hazard.won|left|died` trong `data/locale/strings.csv` (gửi từ `ui/hud/parts/hazard_hud.gd:53`).

Lưu ý: hai thông báo trạm hồi đang được phát từ `ui/hud/parts/heal_status.gd`, file sẽ bị xóa cùng panel trạng thái hồi máu; hai thông báo này bỏ khỏi toast, billboard của trạm hiện thay (chốt 01/12).

## Đã chốt các câu còn mở (01/12)
- Sửa khẩn cấp (nút tròn): số lượt còn lại là các chấm nhỏ xếp theo cung dưới viền nút, chấm đặc là còn, chấm rỗng là đã dùng. Khi hồi chiêu thì hiện giống ô skill: lớp tối hình quạt rút dần từ đỉnh theo chiều kim đồng hồ, số giây ở giữa, hồi xong viền lóe sáng. Phím giữ R như game hiện tại.
- Nút đổi vũ khí: bấm được ngay trong trận, phím **F** (thay nhãn tạm "Q" trong mockup). Vũ khí 0 độ bền không chọn được cho tới khi sửa.
  - Lưu ý: tài liệu yêu cầu v2.0 đã xóa Retreat và phím F từ v1.8, nhưng code trên `main` vẫn còn sót: action `retreat` gán phím F trong `project.godot`, signal `retreat_availability_changed` / `retreat_performed` trong `autoload/event_bus.gd`, `can_retreat()` trong `entities/commander/commander.gd`, `retreat_fade_time` trong `common/character_stats.gd`. Khi gán F cho đổi vũ khí cần gỡ phần Retreat còn sót (file của chủ module commander và TV1 với `project.godot`).
- Thanh giữ E khi hồi máu ở trạm: không đặt trên HUD. Một task khác (người khác làm) sẽ thêm billboard tương tác hiện khi chỉ huy đến gần trạm, thanh giữ E nằm ở đó.
- Hai thông báo "Trạm hồi cạn" và "Trạm hồi phục sắp cạn": bỏ toast, để billboard của trạm tự hiện trạng thái cạn.
- Thông tin miễn nhiễm của boss (sau khi bỏ toast kiểm tra miễn nhiễm, và dòng miễn nhiễm ở thẻ giới thiệu theo `design_boss_intro.md`): hiện ngay dưới thanh máu boss, dạng icon loại sát thương bị miễn nhiễm.
- Logo avatar: dùng icon brand của game, chờ TV5 (@kimvux) vẽ; mockup giữ hình tạm tới khi có.

## Còn mở
- Chưa đưa vào Godot.

## Màn thắng (chốt 01/12)
Hiện tại trong game (`ui/screens/victory_screen.tscn`, script `victory_screen.gd`): tiêu đề, phụ đề có số wave, 8 dòng thống kê (đợt đã vượt, thời gian, quân đã diệt, vàng, uy tín đang tích, boss đã hạ, cấp Chỉ huy, vũ khí đã có) và nút "Chơi tiếp (endless)".

Sau khi thu gọn, panel chỉ còn:

| # | Phần | Chữ |
|---|---|---|
| 1 | Tiêu đề | Chiến thắng! (giữ) |
| 2 | Phụ đề | Chúc mừng bạn đã thành công đẩy lùi được làn sóng quái vật. Bóng tối ngủ yên sẽ được đánh thức, những thử thách lớn hơn đang chờ đợi phía trước, chúc bạn may mắn o(^_^)o |
| 3 | Thời gian hoàn thành | thời gian chạy, dạng mm:ss (giá trị như dòng thời gian cũ) |
| 4 | Uy tín hiện tại | vẫn là uy tín đang tích trong run, chưa quy đổi (chỉ đổi chữ) |
| 5 | Nút | Chơi tiếp (endless) (giữ) |

Bỏ: đợt quái đã vượt qua, quân đã diệt, vàng kiếm được, boss đã hạ, cấp Chỉ huy, vũ khí đã có.

Lưu ý khi đưa vào game:
- Phụ đề mới không còn số wave, nên khóa `victory.subtitle` bỏ tham số `{wave}`.
- Dòng thời gian đang dùng chung khóa `run_end.row.time` với màn thua; đổi thành "Thời gian hoàn thành" thì cần khóa riêng cho màn thắng để màn thua giữ chữ cũ. Dòng uy tín chỉ đổi chữ ở khóa `victory.row.prestige`.
- `tests/test_run_flow_screens.gd` đang kiểm các dòng bị bỏ (ví dụ dòng vũ khí), cần sửa theo.
- Thắng khi boss wave 30 chết: toàn bộ quân địch trên map chết theo rồi mới hiện màn thắng. Chừa chỗ cho một đoạn kết (outro) trước khi sang endless; bản đầu để trống.
