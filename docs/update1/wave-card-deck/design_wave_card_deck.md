# Bộ bài wave

## Tóm tắt
Tài liệu thiết kế cho bộ bài thông tin wave hiện khi mỗi wave bắt đầu (Excel Should 38): mỗi loại quái của wave là một thẻ. Mockup: tab "Bộ bài wave" trong `docs/update1/hud-rework/mockup_preview/hud_before_after_mockup.html`; vị trí xấp bài trên HUD theo `docs/update1/hud-rework/design_main_hud_in_run.md`.

## Nội dung chính
- Khi mỗi wave bắt đầu spawn, mỗi loại quái của wave đó xuất hiện như một thẻ bài được rút ra (tối đa 5 thẻ, giống giới hạn 5 loại mỗi wave), rồi gom thành một xấp trên HUD để xem lại.
- Mỗi thẻ gồm **loại quái và số lượng loại đó**; xấp bài thay cho bộ đếm số quân trên HUD. Thông tin của riêng một wave (số thứ tự wave) chỉ hiện lúc thẻ được lật, không phải trên xấp bài.
- **Gộp theo loại:** wave sau có loại quái đã có thẻ trong xấp thì cộng số lượng vào thẻ cũ (thẻ cũ nháy nhẹ), không tạo thẻ trùng; loại mới thì thêm thẻ mới.
- Wave dính modifier thì có thêm một **thẻ nguyền rủa**, lật sau cùng; việc dính modifier được rút từ lúc chốt wave kế nhưng thẻ chỉ lật khi wave đó bắt đầu, không báo trước (xem `docs/update1/core-update-rehearsal/design_wave_modifier.md`). Thẻ nguyền rủa chỉ áp lên quân của chính wave đó nên không bao giờ gộp.
- Dùng lại dữ liệu sẵn có của khung xem trước wave, không tính lại thành phần wave. Khung xem trước wave cũ bỏ, bộ bài thay thế (chốt 02/12).

## Hiện tại
`ui/hud/parts/wave_preview.gd` (HUD-25) hiện tối đa 5 loại quân, số lượng, đặc điểm, cảnh báo vũ khí rơi ở wave boss; nhận dữ liệu qua signal `wave_preview_ready(wave_index, composition, is_boss)`. PNL-05 [Should] là bản đầy đủ có modifier và cảnh báo boss.

## Luồng
1. Wave bắt đầu: tiêu đề "Wave N" hiện ở giữa màn hình, bên dưới là hàng thẻ loại quái úp (thẻ 200×280, xếp hàng giữa màn hình, giữa đáy là chỗ của 3 lá bài thưởng) rồi lật mặt lần lượt, mỗi thẻ cách nhau khoảng 0,45 s; thẻ nguyền rủa (nếu có) lật sau cùng.
2. Các thẻ dừng đủ lâu để đọc (khoảng 1,4 s sau thẻ cuối).
3. Các thẻ tan thành đốm sáng neon lấp lánh, bay vào xấp bài trên HUD; xấp bài nháy khi nhận, thẻ cùng loại với thẻ cũ thì cộng số vào thẻ cũ.
4. Rê chuột vào xấp bài trên HUD để xem lại danh sách các thẻ đang giữ (hiện dạng hàng thẻ nhỏ thả xuống dưới xấp).
5. Bấm bỏ qua: bỏ phần lật và dừng, chỉ còn đốm sáng bay vào.

## Nội dung thẻ
- **Thẻ loại quái:** hình quái, tên, số lượng (dạng "×8"), đặc điểm (như dòng quân của khung xem trước wave cũ). Wave boss thì thẻ boss có viền riêng, kèm cảnh báo vũ khí sẽ rơi. Trong xấp bài, mỗi loại chỉ có một thẻ với số lượng đã gộp. **Số lượng là số quân loại đó còn lại, gồm cả quân đang sống và quân chờ spawn** (chốt 02/12, sửa 03/12): mỗi quân chết thì trừ 1, về 0 thì thẻ rời xấp; wave sau có cùng loại thì cộng thêm vào số còn lại.
- **Thẻ nguyền rủa (modifier):** khung tím khác hẳn thẻ quái, có chip "Thẻ nguyền rủa", icon, tên modifier (Linh hoạt, Bền bỉ) và một dòng tác dụng; trong xấp bài ghi thêm wave của thẻ. Mỗi thẻ nguyền rủa là một thẻ riêng, không gộp dù cùng loại. Thẻ rời xấp khi quân cuối cùng của wave đó chết (chốt 02/12).
- **Xấp bài trên HUD:** ba thẻ chồng lệch nhau; số trên xấp là số thẻ đang giữ. Danh sách khi rê chuột tối đa 8 thẻ; quá 8 thì bỏ thẻ nguyền rủa cũ nhất trước.
- Thời tiết hiện bằng icon trên HUD, gắn thêm vào bộ bài sau nếu cần.

## Phong cách
Khung và icon theo kiểu riêng của game (gỗ, đá, giấy da, chữ Cormorant SC), không chép khung bài thương mại. Lá boss có viền khác hẳn lá thường. Màu ghi vào `art/palette.md`.

## Yêu cầu
- Toàn bộ hiệu ứng xong trong khoảng 2-3 s, không chặn thao tác trong trận (vẫn đánh, xây, di chuyển camera được).
- Chữ qua `tr()` với khóa trong `strings.csv`.
- Giữ từ 50 fps trở lên; không dùng `instance uniform` trong shader (bản web đọc ra 0).

## Phần người khác
Vị trí xấp bài trong HUD mới: (652, 86) cạnh khối số wave, chốt theo mockup (02/12); phần HUD làm theo vị trí này. Khung `wave_preview` hiện tại được thay bằng bộ bài (đã chốt).

## Xong khi
Mỗi wave thấy đủ một thẻ cho mỗi loại quái (và thẻ nguyền rủa khi có), đủ luồng lật, dàn hàng, bay vào; loại quái trùng gộp vào thẻ cũ; bỏ qua được; rê chuột xem lại được; thông tin khớp với wave thật; `test_alerts_and_wave_preview` vẫn pass (sửa theo khi bỏ khung xem trước cũ).

## Ảnh hưởng SRS
Sửa HUD-25 và PNL-05 theo dạng lá bài.

