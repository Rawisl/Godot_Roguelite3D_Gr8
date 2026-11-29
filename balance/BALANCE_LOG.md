# Nhật ký cân bằng

Mỗi lần đổi tham số cân bằng ghi một mục: ngày, tham số (file, giá trị cũ -> mới), lý do, số liệu dùng để quyết.
Số liệu quân, kịch bản wave và thưởng theo wave sửa trong `balance.xlsx` rồi chạy `tools/balance/generate.py`;
`GameConfig`, `ScaleConfig`, `WaveTable`, `BossData` sửa tay (xem `tools/balance/README.md`).

Công cụ đo: bot tự chơi `tests/wave_bot.tscn` (chạy hàng loạt bằng `tests/run_wave_bot.ps1`, tóm tắt bằng
`tests/wave_bot_report.py`).

---

## 2026-11-24: lần 1, XP chỉ huy (Kiệt)

### Mục tiêu
- Người chơi chủ động (đánh ở Frontline) đạt cấp 4 ở wave 4 ± 1 và cấp 8 ở wave 8 ± 1.
- Chiến lược AFK (đứng Commander, để tower giết): ở wave 12 cấp chỉ huy ≤ 0.65 × cấp của người chơi Frontline
  cùng seed, nên không mở được bậc tower 3 (cần cấp 8) sớm như người chơi chủ động.

### Số liệu trước khi đổi
- Mô hình theo kịch bản wave hiện tại (XP gốc của quân × xp_mult của wave; cần 5 + 4 × (n − 1) XP cho cấp n):

| xp_commander_pct / xp_tower_only_pct | Frontline (70% kill có chỉ huy) cấp ở wave 4 / 8 / 12 | AFK cấp ở wave 12 | Tỉ lệ AFK / Frontline |
| --- | --- | --- | --- |
| 1.0 / 0.5 (cũ) | 3 / 7 / 11 | 8 | 0.73 |
| 1.25 / 0.4 (mới) | 4 / 8 / 11 | 7 | 0.64 |

- Bot soak AFK (3 seed, 20 wave): cấp 8 ở wave 12, cấp 13 ở wave 20.
- Bot soak Frontline có skill (2 seed, 20 wave): cấp 3 / 7 / 10 ở wave 4 / 8 / 12. Tỉ lệ AFK / Frontline ở wave 12 = 0.80.

### Thay đổi
| Tham số | File | Cũ | Mới |
| --- | --- | --- | --- |
| `xp_commander_pct` | `autoload/game_config.gd` | 1.0 | 1.25 |
| `xp_tower_only_pct` | `autoload/game_config.gd` | 0.5 | 0.4 |

### Số liệu sau khi đổi
Bot soak, 2 seed mỗi chế độ, wave 1-12 ở x3:

| Chế độ | Cấp ở wave 4 / 8 / 12 | Tower cao nhất ở wave 12 |
| --- | --- | --- |
| Frontline (có skill) | 3 / 7 / 11 | 36 (soak đủ gold) |
| AFK | 2 / 4 / 7 | 24 (dừng ở cổng bậc 3, cần cấp 8) |

Tỉ lệ AFK / Frontline ở wave 12 = 7 / 11 = 0.64 (giới hạn 0.65). Frontline đạt mục tiêu cấp 4 ± 1 ở wave 4 và
8 ± 1 ở wave 8 (ở mép dưới: bot giết bằng chỉ huy ít hơn người chơi thật).

### Chưa đổi, cần xem tiếp
- Cả bot AFK lẫn bot Frontline (không soak) đều thua ở wave 5: Bulwark phá Fortress khi chỉ có 2 trụ có sẵn và khoảng
  50-85 gold mỗi wave. Mục tiêu là người mới thua ở wave 8-12. Bot còn thô (không né, không đánh boss tốt) nên chưa đủ để
  kết luận; cần một lượt chơi tay ở wave 5 trước khi giảm máu Bulwark hay tăng gold đầu game. Để lại cho kịch bản wave
  (W11-MH11) và lần cân bằng sau.
- Cổng bậc tower (cấp 4 cho bậc 2, cấp 8 cho bậc 3), Aura (+20%, 12 m) và gold chỉ huy (×1.25) giữ nguyên: chưa có số liệu
  bot qua được wave 5 để đo ảnh hưởng.

## 2026-11-28: tăng trưởng chỉ huy và trần cấp

- Sheet `character` đặt HP gốc 100 ở cấp 0, 500 ở cấp 30 theo cấp số nhân, thêm 15 HP mỗi cấp sau mốc và làm tròn
  theo bội 5. Damage gốc kiếm và skill tăng tuyến tính 2% mỗi cấp. Thể lực và meta cộng HP sau bước làm tròn.
- Shop nâng trần mặc định 30 thêm một cấp mỗi lần. Giá lượt đầu 80 Danh vọng, tăng 40 mỗi lượt tiếp theo.
- Bot Frontline dùng gold thực trên seed 11/22/33 qua boss wave 5 ở 1/3 run trước thay đổi và 0/3 run sau thay đổi.
  AFK thua ở wave 5 ở cả hai phía. Thử ưu tiên Cannon vẫn thua. Phương án tăng HP và damage Cannon cấp 2–7 trong bộ
  nhớ cải thiện damage ở một số seed nhưng không cải thiện tỷ lệ qua wave 5, nên số liệu thử đó không được đưa vào bảng.
- Frontline soak đạt cấp 3/3/4 ở wave 4, cấp 7 ở wave 8 và cấp 10 ở wave 12 trên ba seed ở cả hai phiên bản. Bản mới
  hạ Bulwark wave 5 trong 73,5–88,5 giây game time. Soak cấp thêm gold và giữ Cáo cùng Fortress sống, nên các mốc này
  chỉ dùng để kiểm tiến trình. Chưa đo được tỷ lệ cấp AFK/Frontline ở wave 12 trong run thường.
- Soak wave 40, seed 11. Cả hai lượt đạt cấp 25 ở wave 30. Đến wave 40, trần 30 dừng ở cấp 30, còn trần 35 đạt cấp 33.
  Cả hai hoàn thành 40 wave, không cần bot kết liễu boss lúc Cuồng nộ.
- Mô phỏng kinh tế tower đạt cả M1–M6. Biểu đồ DPS thiếu HP Skeletal Centipede. Nghiệm thu độ khó còn thiếu playtest
  không hỗ trợ từ Bulwark wave 5 đến victory wave và phép so thời gian hạ boss có hoặc không có tower theo F14.

### Kiểm tra lại Bulwark wave 5

Ca kiểm tra bắt đầu tại wave 5 với chỉ huy cấp 4, Sword Wave và Firebomb cấp 1. So cùng seed ở hai bố cục,
một bên dọn hết tower, bên kia có Arrow cấp 1 và Cannon cấp 3. Bot dùng hành vi Frontline hiện có và dừng
ở tối đa hai lần thời lượng đồng hồ boss. Thời gian bên dưới là game time từ lúc bắt đầu combat đến khi thua.

| Seed | Không tower | Có tower | Sát thương từ tower trong wave |
| --- | --- | --- | ---: |
| 11 | Chỉ huy chết ở 10,5 s | Fortress sập ở 83,2 s | 431 |
| 22 | Chỉ huy chết ở 8,3 s | Chỉ huy chết ở 26,8 s | 499 |
| 33 | Chỉ huy chết ở 8,7 s | Fortress sập ở 75,1 s | 365 |

Cả hai bố cục đều hạ boss 0/3, nên chưa có thời gian hạ boss để so và F14 chưa đạt trong ca bot này.
Chưa xác nhận F13 trong run thường hoặc đường đi tới victory wave. Giữ số cân bằng hiện tại để đối chiếu với playtest có người chơi.
