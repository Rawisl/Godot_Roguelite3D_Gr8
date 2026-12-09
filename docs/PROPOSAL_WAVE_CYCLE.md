# Proposal: Chu Kỳ Wave Theo Thời Gian (Kiểu Cờ PvZ)

> **Người đề xuất:** TV2 (@Ender-Via)
> **Trạng thái:** Đề xuất, chờ team quyết
> **Vấn đề giải quyết:** feedback playtest "wave quái vẫn bị đứt quãng"

---

## 1. Vấn đề

Nhịp game hiện tại phụ thuộc vào việc **diệt hết quái**, nên vài con lạc hoặc bị kẹt là cả trận ngồi chờ.

Cách đang chạy (`systems/wave/wave_manager.gd`, `autoload/game_config.gd`):
- Mỗi wave có đồng hồ = `spawn_duration` (15–29.5s) + `wave_clock_extra` (30s). Hết đồng hồ thì wave sau tự đến.
- Map sạch thì vào PREP, đồng hồ vẫn chạy. Muốn gọi wave sớm phải chờ wave đã chạy đủ `next_wave_min_age` (30s).
- Quái nhả theo nhóm, có khoảng trống giữa các nhóm.
- Boss bị giữ lại tới khi một nửa quái hộ tống của wave boss đã ra.
- Quái lạc: hiện marker sau 60s, nổi điên (frenzy) sau **240s**, bị xóa sau 300s (`wave_hard_cap`).
- Quái kẹt bị gửi về vùng spawn (`recycle()`) và đi lại từ đầu lane.

Các khoảng chết trong trận:
1. Dọn sạch sớm rồi đứng chờ đồng hồ hoặc chờ đủ 30s mới gọi được wave.
2. Một hai con lạc hoặc bị gửi về spawn kéo dài wave.
3. Khoảng trống giữa các nhóm quái trong cùng một wave.

---

## 2. Đề xuất

### Chu kỳ 5 phút

Mỗi **chu kỳ** gồm 4 wave thường (gọi là **cờ**) và kết thúc bằng wave boss. 30 wave hiện tại = **6 chu kỳ**, khớp với `boss_wave_interval = 5`.

```
0:00 ─────────── cờ 1 ─────────── cờ 2 ─────────── cờ 3 ─────────── cờ 4 ──── 4:30 ──── 5:00
     quái nhả đều nền   ▲ đợt dồn        ▲ đợt dồn        ▲ đợt dồn        ▲ đợt dồn   ngừng nhả   BOSS
```

- **Quái nhả liên tục** từ 0:00, có **4 mốc cờ** là các đợt dồn quái (mỗi cờ ứng với một wave cũ trong `wave_script.tres`). Không nhả phẳng suốt 5 phút để giữ nhịp lên xuống.
- **4:30 ngừng nhả.** 30s cuối để dọn sân.
- **5:00 boss đến**, kèm quái của wave boss.

### Đồng hồ co giãn: diệt nhanh thì cờ sau tới sớm

5 phút là **giới hạn tối đa**, không cố định.
- Cờ hiện tại đã nhả xong và người chơi đã **giết ≥ 90%** số quái của cờ → cờ kế tiếp tới luôn sau 3–5s cảnh báo, không chờ mốc thời gian.
- **"Sạch" không phải là đúng 0 con.** Mấy con còn lại của cờ cũ đi tiếp và nhập vào cờ sau. Đằng nào đề xuất cũng đã cho quái dư ở lại.
- Lý do không đợi 0 con: nếu chờ sân chết sạch thì quãng đường quái mới chạy từ spawn tới thành khá xa, lại có khoảng trống, không tạo được cảm giác mệt vì đánh liên tục.
- Người giỏi dồn nhanh cả chu kỳ, có thể gặp boss ở 3:30.
- Người yếu vẫn bị đồng hồ đẩy đi: tới mốc là cờ sau tới, tới 5:00 là boss tới.

Không có đồng hồ co giãn thì sớm nhất cũng chỉ dọn xong sau 4:30 (vì quái nhả tới 4:30). Khoảng "dọn sớm" tối đa chỉ có 30s, người giỏi và người khá ăn thưởng gần như nhau.

### Dọn sớm: thưởng vàng và mithril

Giết ≥ 90% cờ 4 trước 5:00 → nhận thưởng theo **số giây còn dư**:

```
bonus_gold    = min(gold_cap,    gold_per_sec    × seconds_left)
bonus_mithril = min(mithril_cap, mithril_per_sec × seconds_left)
```

- **Không thưởng XP.** XP tăng chỉ số, nên thưởng XP sẽ tạo snowball có lợi: dọn càng sớm thì về sau càng mạnh, càng mạnh lại càng dọn sớm. Vàng thưởng lúc này chỉ phục vụ phần RNG, không có chuyện dọn càng sớm thì sau càng mạnh.
- `gold_per_sec`, `mithril_per_sec` tăng theo chu kỳ, đặt trong `balance.xlsx` để sinh ra như các số khác.
- HUD hiện trước phần thưởng đang chờ: "Dọn sớm: +X vàng, +Y mithril".
- Sau khi thưởng: boss tới sau 5s cảnh báo, có nút "Gọi boss ngay" cho ai muốn vào luôn. Quái dư (dưới 10%) của cờ 4 ở lại đánh chung với boss.

### Không dọn kịp: đánh chung, không phạt thêm

Tới 5:00 mà chưa giết đủ 90% cờ 4 → boss và quái wave boss vẫn đến, **quái dư ở lại**. Người chơi phải đánh cả ba nhóm cùng lúc. Đây là hình phạt duy nhất, không có trừ máu thành, trừ tiền hay buff boss.

### Sau boss
Giữ như hiện tại: PREP `post_boss_prep` (30s), tower hồi máu, mua bán, rơi vũ khí boss.

Thêm **nút "Bắt đầu ngay"** trong PREP 30s sau boss để vào chu kỳ kế tiếp mà không phải chờ hết 30s. Người đã mua bán xong không phải ngồi đợi.

---

## 3. Ảnh hưởng tới hệ thống hiện có

| Hệ thống | Thay đổi |
| :--- | :--- |
| `WaveManager` clock | Thêm loại đồng hồ chu kỳ (`Clock.CYCLE`); đồng hồ từng wave thành mốc cờ trong chu kỳ. |
| Dữ liệu wave | `wave_script.tres` giữ nguyên theo wave; mỗi wave = 1 cờ. `spawn_duration` thành độ dài đợt dồn của cờ. |
| Gọi wave sớm | Trong chu kỳ: nút "wave kế" bỏ đi, thay bằng tự động khi giết ≥ 90% cờ, cộng nút "Gọi boss ngay". Trong PREP sau boss: nút "Bắt đầu ngay". |
| Thưởng | Thêm thưởng dọn sớm (vàng + mithril) theo số giây còn dư. Không đụng tới XP. |
| Quái lạc | Marker hiện ở 4:30 cho quái còn trên sân. Frenzy và hard cap **không** xóa quái lúc boss tới, vì quái dư phải ở lại đánh chung. |
| Quái kẹt | Phải xử lý xong trước 4:30, nếu không người chơi bị phạt vì lỗi pathfinding. Đề xuất cho quái kẹt chết luôn thay vì gửi về spawn (xem `docs/PLAYTEST_ENEMY_FIXES.md` mục 3c). |
| Prestige mỗi wave | Trả theo cờ (như wave hiện tại). |
| Curse (wave 21+), thời tiết, hazard trial | Gắn theo cờ như đang gắn theo wave. Cần kiểm tra hazard trial: nếu người chơi đang trong phòng thử thách lúc boss tới thì xử lý thế nào. |
| HUD | Thanh tiến độ có 4 icon cờ và đầu lâu boss ở cuối; đồng hồ còn lại; thưởng dọn sớm đang chờ. Tái dùng đồng hồ wave vừa làm ở PR #320. |
| Save giữa trận | Lưu thêm thời gian chu kỳ và cờ hiện tại. |
| Tutorial | Chu kỳ đầu (wave 1–5) nên nhẹ hơn hoặc tắt đồng hồ co giãn khi tutorial đang khóa wave. |

Độ dài run: tối đa 6 × 5 phút + 6 × 30s PREP ≈ **33 phút**; người giỏi ngắn hơn nhờ đồng hồ co giãn.

---

## 4. Ưu điểm
- **Hết đứt quãng theo thiết kế:** thời gian và ngưỡng 90% quyết định nhịp, quái lạc không chặn được gì. Sân luôn có quái nên áp lực liên tục.
- **Áp lực dễ đọc:** thanh cờ chạy tới boss, nhìn là biết còn bao lâu và còn bao nhiêu quái.
- **Thưởng người chơi giỏi** bằng thời gian, vàng và mithril, mà không phạt thêm người yếu và không tạo snowball chỉ số.
- **Hợp với build/sell giữa trận** (PR #306): không cần pha chuẩn bị giữa các cờ vẫn xây được.
- Dữ liệu wave và bảng balance gần như dùng lại được.

## 5. Rủi ro
- **Vòng xoáy thua:** người đuối ở chu kỳ 2 phải gánh boss + quái dư, mất tower và máu thành, sang chu kỳ 3 còn đuối hơn. Đã chấp nhận vì đây là chủ ý thiết kế, nhưng cần đo qua playtest.
- **Chỉnh số khó:** lượng quái phải để người chơi trung bình dọn xong khoảng **4:40**, không sát nút 5:00. Cần dùng `tools/balance` và log playtest.
- **Quái kẹt** làm việc "chưa dọn kịp" không công bằng nếu chưa sửa mục 3 của file fix enemy.
- **Quái dư dồn lại:** mỗi cờ có thể để lại tới 10% quái, cộng dồn qua 4 cờ. Cần xem trong playtest lượng quái dư lúc boss tới có quá tay không.
- **Khối lượng code** ở `wave_manager.gd` (1500 dòng) khá lớn, đụng clock, PREP, straggler, boss pending, save.

---

## 6. Câu hỏi cho team
1. Đồng ý đồng hồ co giãn (diệt nhanh thì cờ sau tới sớm) hay đồng hồ cố định 5 phút?
2. Có giữ đợt dồn quái ở mỗi mốc cờ không, hay nhả phẳng?
3. Khi dọn sớm: boss tự tới sau 5s hay chờ người chơi bấm?
4. Số liệu thưởng: `gold_per_sec`, `mithril_per_sec`, mức trần mỗi chu kỳ là bao nhiêu?
5. Ai làm phần HUD thanh cờ?
