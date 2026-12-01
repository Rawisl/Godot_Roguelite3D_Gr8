# Chọn thưởng 3 chọn 1 dạng lá bài

## Tóm tắt
Tài liệu thiết kế cho việc chọn thẻ thưởng khi lên cấp, theo luồng trận liền mạch: không còn màn chọn sau wave, không dừng game. Dùng chung khung lá bài với bộ bài đợt quái (`wave-card-deck`).

## Nội dung chính
- Ba lá bài nằm ở giữa đáy màn hình, chỉ hiện khi có lượt chọn đang giữ; chọn bằng click chuột, lúc nào cũng được.
- Chỉ đổi cách hiện và thời điểm chọn; logic sinh thẻ giữ nguyên.

## Hiện tại
`ui/screens/reward_pick.gd`, `reward_card.gd`, `reward_slot.gd`, `reward_merge_hint.gd`; dữ liệu qua `reward_offered(cards, rerolls_left)`, chọn qua `reward_pick_requested`. Bảng chọn mở sau màn tổng kết wave và dừng game; lên cấp chỉ cộng lượt chọn.

## Cần có
- Không dừng game. Phím 1-2-3 đã dùng cho skill nên chỉ chọn bằng chuột.
- 3 lá nhô lên khoảng nửa lá từ mép dưới màn hình, mỗi lá có icon và tên kỹ năng. Hết lượt chọn thì cả 3 lá trượt xuống ẩn đi.
- Khi xuất hiện, 3 lá úp rồi lật lần lượt.
- Rê chuột vào lá nào thì lá đó nâng lên hết cỡ để đọc tên và mô tả ngắn; click để chọn: lá được chọn bay vào thanh skill, hai lá còn lại rút xuống.
- Lên cấp nhiều lần thì giữ dồn lượt, chọn lần lượt; số lượt còn chờ hiện bằng số nhỏ cạnh xấp bài (ví dụ ×2).
- Màu viền theo loại thẻ: chủ động, bị động, stat. Không chỉ dựa vào màu, có icon hoặc chữ loại.
- Giữ gợi ý merge, reroll và bỏ qua như hiện tại.
- Mô tả chi tiết xem ở tab mới trong bảng thông tin nhân vật (phím V, hoặc bấm avatar trên HUD mới).
- Góc nhìn thứ ba: ALT để hiện hoặc khóa con trỏ. Panel nào cần con trỏ thì mở ra là con trỏ hiện; mọi panel đó đóng hết thì con trỏ tự khóa lại. ALT khóa được cả khi panel đang mở.
- Thanh máu boss nằm sát ngay trên các lá; lá đang rê được phép đè tạm lên thanh máu.

## Yêu cầu
Giữ từ 50 fps trở lên; chữ qua `tr()`.

## Phần người khác
RewardService không đổi (kiezroth); file UI của WhoKeng, tag khi sửa. Vị trí trên HUD theo `docs/update1/hud-rework/design_main_hud_in_run.md`.

## Xong khi
Các test reward hiện có vẫn pass; chọn, reroll, bỏ qua và merge vẫn đúng; lên cấp trong trận không dừng game; chọn được ở cả hai góc nhìn.
