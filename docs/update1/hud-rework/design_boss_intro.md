# Màn giới thiệu boss: dải tên boss (bản chốt 30/11, cập nhật 02/12)

## Tóm tắt
Tài liệu thiết kế cho màn giới thiệu boss, tách riêng khỏi tài liệu làm lại HUD (`design_main_hud_in_run.md`); chưa đưa vào Godot.

## Nội dung chính
- Thay thẻ nhỏ hiện tại (tên boss + dòng miễn nhiễm) bằng một dải chéo kiểu truyện tranh ngang giữa màn hình.
- Dải có tên boss rất lớn bên trái và ảnh boss bên phải; không còn chữ "BOSS", chữ "WARNING", icon cảnh báo hay dòng miễn nhiễm (thông tin miễn nhiễm chuyển xuống dưới thanh máu boss, xem tài liệu HUD).
- Chạy ngay khi boss vừa xuất hiện giữa wave boss (lúc đã spawn khoảng một nửa số quái của wave đó). Tổng đúng 3 giây, không bỏ qua được.
- **Dừng cả trận** (chốt 03/12): dải che tầm nhìn của người chơi nên mọi bên cùng đứng lại để công bằng. Hero (chặn cả input gameplay), trụ, quân và boss đứng từ lúc dải hiện tới lúc dải bắt đầu thu lại (2,65 s), rồi chạy lại cùng lúc. Mọi đồng hồ gameplay (đồng hồ wave, `boss_timer`, hồi chiêu, cửa sổ Thu hồi) cũng đứng. Esc vẫn mở menu Pause. Hero đang ở Hazard thì phòng Hazard cũng đứng theo. Luật đầy đủ ở `core-update-rehearsal/design_core_update_rehearsal.md`, mục 3.1.
- Bảng màu: tên boss đỏ viền đen, tia nền đen, lớp blur vàng hổ phách, ảnh boss tím nổi lên trên nền vàng.

## Thiết kế
Mockup: `mockup_preview/hud_before_after_mockup.html`, tab "Intro boss" (có nút phát với hai tên boss, một từ và hai từ). Bản 30/11 `mockup_preview/boss_intro_mockup.html` là thiết kế cũ, giữ để tham khảo; ảnh boss dùng chung trong `mockup_preview/boss_intro_assets/`.

- Hiện tại trong game: thẻ nhỏ khoảng 415-440×145 ở giữa trên màn hình, gồm tên boss và dòng "Miễn nhiễm: …" (`ui/screens/boss_intro.tscn`), hiện suốt state BOSS_INTRO, không chặn chuột. Luồng trận mới không còn đi vào BOSS_INTRO trước wave boss.
- **Dải:** rộng khoảng 110% màn hình (tràn hai mép), cao 380 px ở 1920×1080, đầu trên ở y = 330, nghiêng −5°. Viền đen gập khúc như tia sét (23 điểm, biên độ từ 0 đến 8% chiều cao dải, hài hòa chứ không quá dữ), bên trong là panel trắng dày viền khoảng 3% chiều cao.
- **Nền panel:** trắng, hơi ngả vàng nhạt ở rìa. Các tia gai đen (hình nêm mảnh, mũi nhọn) bắn từ tận mép xa của panel, kể cả mép trái, chạy xuyên qua vùng chữ và dồn về phía boss (mũi tia nằm sau ảnh boss), như hiệu ứng tia sáng của Pokémon. Tia chỉ có màu đen, được làm mờ nhẹ (blur khoảng 3 px ở 1920×1080), và phủ một lớp vàng hổ phách trong suốt đậm dần về phía phải. Blur và lớp vàng có sẵn từ khung hình đầu tiên, không có hiệu ứng quét.
- **Tên boss:** font riêng (Bangers, nếu không có thì Impact), chữ đỏ `#d4160f`, viền đen dày, bóng đen đổ xuống, giãn cách ký tự rộng (khoảng 22 px). Tên một từ ghi trên một dòng (cỡ tới khoảng 190 px); tên hai từ xuống dòng, mỗi từ một dòng (cỡ tới khoảng 140 px); cỡ tự thu cho vừa vùng chữ. Căn giữa trong phần bên trái của dải. Chữ có quầng sáng trắng mảnh để vẫn đọc được trên nền tia.
- **Ảnh boss:** rộng 30% chiều dài dải, lùi khỏi lề phải khoảng 13% (không dính mép). Đỉnh đầu chạm viền trên của panel, sừng nhô ra khỏi viền trên; phần dưới bị cắt theo đúng đường viền gập khúc phía dưới của dải nên không thò ra ngoài viền dưới.
- **Chuyển động (đúng 3 s):**
  - 0 đến 0,3 s: vệt chém đỏ quét từ phải sang trái và dải mở ra theo vệt từ phải sang trái; quầng viền màn hình màu vàng sậm mờ dần hiện ra (đậm nhất khoảng 0,45 đến 2,4 s rồi tắt).
  - Từ 0,5 s: ảnh boss lóe trắng rồi hiện màu.
  - 0,4 đến 1,4 s: tên boss hiện từng chữ cái; mỗi chữ chỉ mờ dần hiện ra (0,2 s), không phóng to, thu nhỏ hay nảy, và cả tên cũng không nhịp thở sau chữ cuối. Tổng thời gian hiện hết tên luôn là 1 s dù tên dài hay ngắn (khoảng cách giữa các chữ tự chia theo số chữ).
  - 2,65 đến 3 s: ảnh boss mờ đi và trượt nhẹ sang phải, dải thu lại trượt sang trái. Trận chạy lại ngay ở mốc 2,65 s, nên phần thu lại diễn ra khi Hero đã điều khiển được.
- Miễn nhiễm: bỏ cả toast "kiểm tra miễn nhiễm" lẫn dòng miễn nhiễm ở đây; thông tin miễn nhiễm chuyển xuống dưới thanh máu boss (chốt 01/12).
- Ảnh boss trong mockup: bản vẽ kiểu manga do Codex sinh từ ảnh chụp model trong game (`mockup_preview/boss_intro_assets/art_*.png`, 1254 px nền trong suốt; mockup dùng bản `_800`). Ảnh do AI sinh, chỉ dùng cho mockup, không dùng cho game.
- Font: Bangers là font mở (giấy phép OFL) tải ngoài; cần nhóm duyệt và thêm file font vào dự án (`ui/theme/`). Chưa có thì dùng font có sẵn của game.

## File game bị ảnh hưởng
`ui/screens/boss_intro.tscn`, `boss_intro.gd` (dựng lại thành dải); `systems/wave/wave_manager.gd` (phát `boss_intro_started` lúc boss spawn thay vì vào state BOSS_INTRO); `autoload/time_manager.gd` (thêm một lý do pause riêng cho intro boss, giữ 2,65 s; dải tên chạy ở chế độ process vẫn chạy khi cây đang pause); `art/vfx/boss_fx_manager.gd`; ảnh và tên boss lấy từ `BossData`.
