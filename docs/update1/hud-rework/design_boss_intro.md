# Màn giới thiệu boss: dải chém chéo (bản chốt 30/11)

## Tóm tắt
Tài liệu thiết kế cho màn giới thiệu boss, tách riêng khỏi tài liệu làm lại HUD (`design_main_hud_in_run.md`); chưa đưa vào Godot.

## Nội dung chính
- Thay thẻ nhỏ hiện tại (tên boss + dòng miễn nhiễm) bằng một dải chéo kiểu truyện tranh ngang giữa màn hình.
- Ảnh boss bên phải, chữ "BOSS" và tên boss bên trái; bỏ dòng miễn nhiễm (thông tin này chuyển xuống dưới thanh máu boss, xem tài liệu HUD).
- Theme VFX, chuyển động khoảng 3,4 s và ảnh boss dùng trong mockup.
- Chạy khi boss xuất hiện giữa wave boss (lúc đã spawn khoảng một nửa số quái của wave đó), không dừng game và không chặn thao tác.

## Thiết kế
Mockup: `mockup_preview/boss_intro_mockup.html` (trỏ tới ảnh trong `mockup_preview/boss_intro_assets/`, nên mở bằng trình duyệt phải giữ thư mục ảnh đi kèm).
- Hiện tại trong game: thẻ nhỏ khoảng 415-440×145 ở giữa trên màn hình, gồm tên boss và dòng "Miễn nhiễm: …" (`ui/screens/boss_intro.tscn`), hiện suốt state BOSS_INTRO, không chặn chuột. Luồng trận mới không còn đi vào BOSS_INTRO trước wave boss.
- Mới: một dải chéo phong cách truyện tranh ngang giữa màn hình (rộng toàn màn, cao 420 px ở 1920×1080, nghiêng 8°), gồm ảnh boss bên phải lấp đầy chiều cao dải: đỉnh đầu chạm mép trên, chỉ sừng được nhô ra khỏi dải; mép dưới cắt ngang thân nên chỉ thấy phần thân trên (ảnh rộng khoảng 800 px) và chữ "BOSS" đỏ + tên boss trắng nét cọ bên trái. Bỏ dòng miễn nhiễm.
- Theme VFX: nền sáng có chấm halftone, đường tốc độ mực đen/tím dồn từ trái, vệt mực bắn, vệt cọ tím, gạch đỏ dưới tên, quầng tím sau boss, màn hình phía sau tối lại.
- Chuyển động (khoảng 3,4 s): vệt chém sáng quét từ phải sang trái (0-0,34 s), dải mở ra theo vệt chém từ phải sang trái, model boss lóe trắng rồi hiện màu (từ 0,42 s), chữ BOSS và tên đập vào (0,6-1 s), giữ tới 3 s, rồi dải thu lại trượt sang trái.
- Miễn nhiễm: bỏ cả toast "kiểm tra miễn nhiễm" lẫn dòng miễn nhiễm ở đây; thông tin miễn nhiễm chuyển xuống dưới thanh máu boss (chốt 01/12).
- Ảnh boss trong mockup: bản vẽ kiểu manga do Codex sinh từ ảnh chụp model trong game (`mockup_preview/boss_intro_assets/art_*.png`, 1254 px nền trong suốt; mockup dùng bản `_800`). Ảnh do AI sinh, cần nhóm duyệt trước khi đưa vào game.
