# Reward 3 chọn 1 dạng lá bài (optional)

## Tóm tắt
Tài liệu thiết kế cho màn chọn thưởng sau wave, dùng chung khung lá bài với bộ bài đợt quái (`wave-card-deck`). Việc này là optional, làm sau bộ bài đợt quái.

## Nội dung chính
- Ba lá úp, lật lần lượt; lá được chọn bay vào thanh skill.
- Chỉ đổi phần hiển thị; logic sinh thẻ giữ nguyên.

## Hiện tại
`ui/screens/reward_pick.gd`, `reward_card.gd`, `reward_slot.gd`, `reward_merge_hint.gd`; dữ liệu qua `reward_offered(cards, rerolls_left)`, chọn qua `reward_pick_requested`.

## Cần có
- Ba lá úp, lật lần lượt.
- Màu viền theo loại thẻ: chủ động, bị động, stat. Không chỉ dựa vào màu, có icon hoặc chữ loại.
- Lá được chọn bay vào thanh skill; hai lá còn lại mờ đi.
- Giữ gợi ý merge, reroll và bỏ qua như hiện tại.

## Yêu cầu
Giữ từ 50 fps trở lên; chữ qua `tr()`.

## Phần người khác
RewardService không đổi (kiezroth); file UI của WhoKeng, tag khi sửa.

## Xong khi
Các test reward hiện có vẫn pass; chọn, reroll, bỏ qua và merge vẫn đúng.
