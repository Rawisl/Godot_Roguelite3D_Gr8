# Bộ bài đợt quái

## Tóm tắt
Tài liệu thiết kế cho lá bài thông tin đợt quái hiện khi mỗi wave bắt đầu (Excel Should 38). Chưa có mockup; vị trí ô bộ bài trên HUD theo bố cục HUD mới của Mạnh.

## Nội dung chính
- Khi mỗi wave bắt đầu (trận không còn PREP), thông tin đợt đó xuất hiện như một lá bài được rút ra, rồi gom thành một xấp trên HUD để xem lại.
- Dùng lại dữ liệu sẵn có của khung xem trước đợt, không tính lại thành phần wave.

## Hiện tại
`ui/hud/parts/wave_preview.gd` (HUD-25) hiện tối đa 5 loại quân, số lượng, đặc điểm, cảnh báo vũ khí rơi ở wave boss; nhận dữ liệu qua signal `wave_preview_ready(wave_index, composition, is_boss)`. PNL-05 [Should] là bản đầy đủ có modifier và cảnh báo boss.

## Luồng
1. Wave bắt đầu: lá bài úp hiện ở giữa màn hình (giữa đáy là chỗ của 3 lá bài thưởng) rồi lật mặt.
2. Lá bài trượt lên giữa màn hình, dừng đủ lâu để đọc.
3. Lá bài tan thành đốm sáng neon lấp lánh, bay vào ô bộ bài trên HUD.
4. Rê chuột vào xấp bài trên HUD để xem lại lá của đợt hiện tại.
5. Bấm bỏ qua: bỏ phần lật và trượt, chỉ còn đốm sáng bay vào.

## Nội dung lá
Số và tên đợt, hình quái chính, các dòng quân (tối đa 5 loại, giống HUD-25), modifier của đợt, thời tiết nếu có, cảnh báo boss và vũ khí sẽ rơi. Bản đầu chỉ cần quân và cảnh báo boss; lá modifier và thời tiết gắn thêm sau.

## Phong cách
Khung và icon theo kiểu riêng của game (gỗ, đá, giấy da, chữ Cormorant SC), không chép khung bài thương mại. Lá boss có viền khác hẳn lá thường. Màu ghi vào `art/palette.md`.

## Yêu cầu
- Toàn bộ hiệu ứng xong trong khoảng 2-3 s, không chặn thao tác trong trận (vẫn đánh, xây, di chuyển camera được).
- Chữ qua `tr()` với khóa trong `strings.csv`.
- Giữ từ 50 fps trở lên; không dùng `instance uniform` trong shader (bản web đọc ra 0).

## Phần người khác
Vị trí ô bộ bài trong HUD mới (Mạnh); có thay khung `wave_preview` hiện tại hay không cần thống nhất với Mạnh và WhoKeng.

## Xong khi
Mỗi wave thấy đủ luồng lật, trượt, bay vào; bỏ qua được; rê chuột xem lại được; thông tin khớp với wave thật; `test_alerts_and_wave_preview` vẫn pass.

## Ảnh hưởng SRS
Sửa HUD-25 và PNL-05 theo dạng lá bài.

## Cần chốt
- Bộ bài thay hẳn khung `wave_preview` hiện tại, hay hai cái cùng tồn tại.
