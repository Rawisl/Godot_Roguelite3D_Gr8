# Bộ bài đợt quái

## Tóm tắt
Tài liệu thiết kế cho bộ bài thông tin đợt quái hiện khi mỗi wave bắt đầu (Excel Should 38): mỗi loại quái của wave là một lá. Chưa có mockup; vị trí ô bộ bài trên HUD theo bố cục HUD mới của Mạnh.

## Nội dung chính
- Khi mỗi wave bắt đầu (trận không còn PREP), mỗi loại quái của wave đó xuất hiện như một lá bài được rút ra (tối đa 5 lá, giống giới hạn 5 loại mỗi wave), rồi gom thành một xấp trên HUD để xem lại.
- Wave dính modifier thì có thêm một lá bài bẫy, rút sau cùng (xem `docs/update1/core-update-rehearsal/design_wave_modifier.md`).
- Dùng lại dữ liệu sẵn có của khung xem trước đợt, không tính lại thành phần wave.

## Hiện tại
`ui/hud/parts/wave_preview.gd` (HUD-25) hiện tối đa 5 loại quân, số lượng, đặc điểm, cảnh báo vũ khí rơi ở wave boss; nhận dữ liệu qua signal `wave_preview_ready(wave_index, composition, is_boss)`. PNL-05 [Should] là bản đầy đủ có modifier và cảnh báo boss.

## Luồng
1. Wave bắt đầu: các lá loại quái úp hiện ở giữa màn hình (giữa đáy là chỗ của 3 lá bài thưởng) rồi lật mặt lần lượt; lá bẫy (nếu có) lật sau cùng.
2. Các lá dàn hàng giữa màn hình, dừng đủ lâu để đọc.
3. Các lá tan thành đốm sáng neon lấp lánh, bay vào ô bộ bài trên HUD.
4. Rê chuột vào xấp bài trên HUD để xem lại các lá của những wave đang có quân trên map.
5. Bấm bỏ qua: bỏ phần lật và trượt, chỉ còn đốm sáng bay vào.

## Nội dung lá
- **Lá loại quái:** hình quái, tên, số lượng trong wave, đặc điểm (như dòng quân của HUD-25). Wave boss thì lá boss có viền riêng, kèm cảnh báo vũ khí sẽ rơi.
- **Lá bẫy (modifier):** khung khác hẳn lá quái, icon và một dòng tác dụng.
- Số đợt hiện trên xấp bài, không cần lá riêng. Thời tiết hiện bằng icon trên HUD, gắn thêm vào bộ bài sau nếu cần.

## Phong cách
Khung và icon theo kiểu riêng của game (gỗ, đá, giấy da, chữ Cormorant SC), không chép khung bài thương mại. Lá boss có viền khác hẳn lá thường. Màu ghi vào `art/palette.md`.

## Yêu cầu
- Toàn bộ hiệu ứng xong trong khoảng 2-3 s, không chặn thao tác trong trận (vẫn đánh, xây, di chuyển camera được).
- Chữ qua `tr()` với khóa trong `strings.csv`.
- Giữ từ 50 fps trở lên; không dùng `instance uniform` trong shader (bản web đọc ra 0).

## Phần người khác
Vị trí ô bộ bài trong HUD mới (Mạnh); có thay khung `wave_preview` hiện tại hay không cần thống nhất với Mạnh và WhoKeng.

## Xong khi
Mỗi wave thấy đủ một lá cho mỗi loại quái (và lá bẫy khi có), đủ luồng lật, dàn hàng, bay vào; bỏ qua được; rê chuột xem lại được; thông tin khớp với wave thật; `test_alerts_and_wave_preview` vẫn pass.

## Ảnh hưởng SRS
Sửa HUD-25 và PNL-05 theo dạng lá bài.

## Cần chốt
- Bộ bài thay hẳn khung `wave_preview` hiện tại, hay hai cái cùng tồn tại.
