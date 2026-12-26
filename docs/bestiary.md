# Sổ tay Tàn Dương Bất Diệt

Mục lục:
- Sổ tay quân địch
- Sổ tay Boss
- Sổ tay công trình
- Sổ tay vũ khí
- Sổ tay kỹ năng
- Sổ tay tiền tệ
- Hướng dẫn chơi

---

## Sổ tay quân địch

Nguồn số liệu: `data/enemies/*.tres` (sinh từ `balance/balance.xlsx`) và luật trong SRS v3.0 mục 3.7.
Mọi chỉ số là **chỉ số gốc ở wave 1**; các wave sau nhân theo hệ số scale (máu, sát thương, tốc độ).

Thưởng khi diệt quân (SRS v3.0):
- **Vàng ghi ở từng loại là mức khi Chỉ huy kết liễu** (đòn kiếm, skill, hiệu ứng vũ khí, vùng cháy). Tháp, Rào chắn hay nguồn khác kết liễu thì chỉ được **35%** số vàng đó.
- Uy tín và XP không phụ thuộc ai kết liễu (XP vẫn theo luật 125% / 40%, xem Sổ tay tiền tệ). Mọi phần thưởng cộng ngay lúc quân chết.
- **Mithril rơi:** mỗi quân bị diệt có 1% (Lính bộ, Cung thủ) hoặc 2% (các loại khác) rơi 1 Mithril, ai kết liễu cũng được.
- Quân sinh từ một trong **ba lối spawn** của arena; wave 1-3 chỉ dùng lối chính.

Quy ước đơn vị:
- **Sát thương**: sát thương mỗi đòn, kèm nhịp đánh (giây/đòn) và DPS xấp xỉ.
- **Tốc độ**: m/s. **Tầm đánh**: m.
- **Loại sát thương**: Vật lý (PHYSICAL), Phép (MAGIC). Sát thương của tháp không có loại.

Ưu tiên mục tiêu dùng chung:
- **Kiểu cận chiến** (Lính bộ, Kỵ binh, Sát thủ, Lính cảm tử, Đội trưởng cảm tử, Hiệp sĩ, Xác sống): Rào chắn → Tháp mặt đất gần nhất → Thành. Bị Chỉ huy đánh trúng thì quay sang đuổi Chỉ huy trong tầm aggro (10 m). Không nhắm được tháp trên tường.
- **Kiểu tầm xa** (Cung thủ, Xạ thủ): trong tầm bắn: Tháp (cả mặt đất lẫn trên tường) → Chỉ huy → Rào chắn → Thành. Tiến tới khi có mục tiêu trong tầm thì đứng lại bắn.

---

### Lính bộ (`grunt`)

- **Đặc tính:** —
- **Lore:** Lính bộ sinh ra từ những ổ xương của quỷ giới, là lực lượng đông đảo và hung hãn nhất của Quân đoàn Ác mộng. Chúng không biết sợ và không biết lùi.
- **Máu:** 40
- **Sát thương:** 5 / đòn, 1.0 s/đòn (≈ 5 DPS)
- **Loại sát thương:** Vật lý
- **Tốc độ:** 3.5
- **Tầm đánh:** 1.5 (cận chiến)
- **Ưu tiên mục tiêu:** Rào chắn → Tháp mặt đất → Thành; bị đánh thì đuổi Chỉ huy
- **Đặc điểm:** Quân xương cơ bản, rẻ (cost 1), đi thành bầy. **Tinh anh:** chém nón 120° rồi đâm thẳng.
- _Thưởng:_ 9 vàng · 1 uy tín · 1 XP

### Cung thủ (`archer`)

- **Đặc tính:** —
- **Lore:** Cung thủ cũng sinh ra từ những ổ xương ấy. Cùng với Lính bộ, chúng là lực lượng chủ chốt của Quân đoàn Ác mộng: Lính bộ xông lên phía trước, Cung thủ bắn yểm trợ từ phía sau.
- **Máu:** 30
- **Sát thương:** 6 / phát, 1.5 s/phát (≈ 4 DPS)
- **Loại sát thương:** Vật lý
- **Tốc độ:** 3.0
- **Tầm đánh:** 11 (tầm xa, đạn 20 m/s)
- **Ưu tiên mục tiêu:** Tháp (cả trên tường) → Chỉ huy → Rào chắn → Thành, trong tầm 11 m
- **Đặc điểm:** Đứng xa bắn tên cong vào vị trí mục tiêu lúc bắn, không tự dẫn, Dodge né được, Rào chắn không chặn được tên. Bắn được tháp trên tường mà quân cận chiến không với tới. Máu thấp. **Tinh anh:** mưa tên trong vòng 3.5 m, 4 nhịp, mỗi nhịp bằng một phát thường, tại chỗ Chỉ huy đứng lúc bắt đầu.
- _Thưởng:_ 10 vàng · 2 uy tín · 2 XP

### Xạ thủ (`sniper`)

- **Đặc tính:** —
- **Lore:** Xạ thủ là những Cung thủ ưu tú hơn, đổi cung thường lấy trường cung. Chúng đứng xa hơn, bắn chậm hơn, nhưng mỗi phát đều nặng tay.
- **Máu:** 24
- **Sát thương:** 11 / phát, 2.5 s/phát (≈ 4.4 DPS)
- **Loại sát thương:** Vật lý
- **Tốc độ:** 2.6
- **Tầm đánh:** 17 (tầm xa, đạn 30 m/s), xa hơn tầm tháp Arrow cấp 1
- **Ưu tiên mục tiêu:** Như Cung thủ, trong tầm 17 m
- **Đặc điểm:** Bắn tỉa từ ngoài tầm tháp Arrow cấp 1, phát chậm nhưng đau. Máu thấp nhất trong đám. Bắn trúng Tháp cung hoặc Tháp pháo thì tháp đó **chậm bắn 30% trong 5 s** (trúng lại chỉ làm mới thời gian, không cộng dồn). Trúng Chỉ huy, Rào chắn, Trạm hồi phục hay Thành thì chỉ gây sát thương. **Tinh anh:** tụ lực 2.5 s, 1.5 s đầu dải đỏ xoay theo Chỉ huy, 1 s cuối khóa hướng rồi bắn thẳng.
- _Thưởng:_ 9 vàng · 2 uy tín · 3 XP

### Kỵ binh (`rider`)

- **Đặc tính:** —
- **Lore:** Kỵ binh là những tên Lính bộ ưu tú, thuần thục yên cương và điêu luyện binh khí. Chúng thường là toán quân đầu tiên áp sát phòng tuyến.
- **Máu:** 55
- **Sát thương:** 8 / đòn, 1.0 s/đòn (≈ 8 DPS)
- **Loại sát thương:** Vật lý
- **Tốc độ:** 6.0 (nhanh nhất)
- **Tầm đánh:** 1.5 (cận chiến)
- **Ưu tiên mục tiêu:** Như Lính bộ
- **Đặc điểm:** Xương cưỡi ngựa, chạy nhanh nhất trong các loại quân, áp sát rất sớm. Ngắm thẳng Chỉ huy rồi húc tới, vòng lại và chém quạt 170°. **Tinh anh:** húc được nửa đường thì gọi một bóng ma kỵ sĩ húc theo.
- _Thưởng:_ 8 vàng · 2 uy tín · 2 XP

### Sát thủ (`assassin`)

- **Đặc tính:** Tàng hình
- **Lore:** Sát thủ cũng là Lính bộ, nhưng sinh ra từ những ổ xương tăm tối hơn. Sức mạnh và sức bền của chúng đều vượt xa Lính bộ thông thường, và chúng di chuyển lẩn khuất trong bóng tối.
- **Máu:** 25
- **Sát thương:** 9 / đòn, 0.8 s/đòn (≈ 11 DPS)
- **Loại sát thương:** Vật lý
- **Tốc độ:** 4.0
- **Tầm đánh:** 1.5 (cận chiến)
- **Ưu tiên mục tiêu:** Như Lính bộ
- **Đặc điểm:** Cách Chỉ huy quá 6 m thì tàng hình: mờ nhòe, tháp không nhắm được và không tính là quân trong tầm. Trong 6 m thì hiện rõ, tháp bắn được, và nó lướt chém Chỉ huy rồi đi tiếp tới Thành. Nổ lan của Cannon vẫn trúng nó khi tàng hình. **Tinh anh:** lướt chém 2 lần liên tiếp.
- _Thưởng:_ 10 vàng · 3 uy tín · 3 XP

### Lính cảm tử (`suicide_squad`)

- **Đặc tính:** Tự nổ
- **Lore:** Lính cảm tử là lũ quái vật khát máu, hoàn toàn không màng tới mạng sống của chính mình. Mục tiêu duy nhất trong đời chúng là gây ra càng nhiều hủy diệt càng tốt.
- **Máu:** 30
- **Sát thương:** Không đánh thường; vụ nổ 40, bán kính 3 m
- **Loại sát thương:** Vật lý
- **Tốc độ:** 4.0
- **Tầm đánh:** 1.5 (tới tầm thì châm ngòi)
- **Ưu tiên mục tiêu:** Như Lính bộ
- **Đặc điểm:** Cõng bom, cách mục tiêu 5 m thì khuỵu xuống rồi nhảy tới, chạm đất là nổ (vòng đỏ báo ở điểm rơi), trúng Chỉ huy (Frontline), tháp kể cả trên tường, Thành trong bán kính. Nổ xong thì chết **không cho thưởng**. Giết được trước khi chạm đất thì không nổ và thưởng bình thường. Dodge né được. **Tinh anh:** để lại vùng cháy 4 s.
- _Thưởng (khi bị giết trước lúc nổ):_ 9 vàng · 2 uy tín · 2 XP

### Đội trưởng cảm tử (`captain`)

- **Đặc tính:** Tự nổ
- **Lore:** Đội trưởng cảm tử là kẻ liều mạng nhất và cũng mạnh nhất trong đám cảm tử. Hắn cầm kiếm xông lên trước cả đội, và khi gục xuống thì quả bom trên lưng hắn vẫn phát nổ.
- **Máu:** 120
- **Sát thương:** 12 / đòn, 1.2 s/đòn (≈ 10 DPS); nổ khi chết 50, bán kính 3 m
- **Loại sát thương:** Vật lý
- **Tốc độ:** 3.2
- **Tầm đánh:** 1.5 (cận chiến)
- **Ưu tiên mục tiêu:** Như Lính bộ
- **Đặc điểm:** Vừa cầm kiếm vừa cõng bom. Đánh tay như Lính bộ; khi hết máu thì nổ tại chỗ sau 1 s, vẫn cho thưởng bình thường. Đừng đứng sát lúc nó gục. Ở khoảng 4-9 m thì ném bom lửa, chỗ rơi cháy 3 s. **Tinh anh:** xen kẽ bom lửa và bom hột nhãn (nổ tung thành 6 quả nhỏ).
- _Thưởng:_ 17 vàng · 4 uy tín · 4 XP

### Hiệp sĩ (`knight`)

- **Đặc tính:** Bất tử một lần
- **Lore:** Hiệp sĩ là những tên Lính bộ sử dụng binh khí thượng thừa hơn hẳn đồng loại. Lực chiến của chúng vượt trội, và chúng cũng tàn bạo hơn.
- **Máu:** 260
- **Sát thương:** 14 / đòn, 1.5 s/đòn (≈ 9 DPS)
- **Loại sát thương:** Vật lý
- **Tốc độ:** 2.4
- **Tầm đánh:** 1.8 (cận chiến)
- **Ưu tiên mục tiêu:** Như Lính bộ
- **Đặc điểm:** Giáp toàn thân, miễn đẩy lùi. Lần đầu máu tụt dưới 50% thì bất tử 5 s (giáp phát sáng, đòn trúng hiện "IMMUNE", tháp bỏ qua nó). Chỉ một lần mỗi con. Một đòn đủ mạnh hạ thẳng từ trên 50% về 0 thì vẫn chết, không kịp bất tử. Đồng minh trong vòng 5 m hồi 2% máu tối đa mỗi giây, nhiều Hiệp sĩ không cộng dồn và không hồi cho nhau. **Tinh anh:** lúc vào trạng thái bất tử, cho đồng minh trong vùng một lớp khiên chặn 1 đòn.
- _Thưởng:_ 24 vàng · 6 uy tín · 6 XP

### Xác sống (`undead`)

- **Đặc tính:** Hồi sinh
- **Lore:** Xác sống không sinh ra từ quỷ giới. Chúng là thân xác của những người đã ngã xuống dưới tay Quân đoàn, bị chiếm đoạt rồi đứng dậy chiến đấu cho kẻ thù.
- **Máu:** 90
- **Sát thương:** 10 / đòn, 1.2 s/đòn (≈ 8 DPS); sau hồi sinh 15 / đòn (×1.5)
- **Loại sát thương:** Vật lý
- **Tốc độ:** 3.0
- **Tầm đánh:** 1.8 (cận chiến)
- **Ưu tiên mục tiêu:** Như Lính bộ
- **Đặc điểm:** Xương cầm lưỡi hái. Lần chết đầu tiên nằm xuống 3 s (không bị nhắm), rồi đứng dậy đầy máu và đánh mạnh hơn ×1.5. Chỉ tính thưởng ở lần chết thứ hai. Không tự nổ. **Tinh anh:** ném lưỡi hái bay thẳng qua chỗ Chỉ huy rồi quay về, nhanh lúc rời tay và chậm dần ở đầu xa.
- _Thưởng (lần chết thứ hai):_ 14 vàng · 4 uy tín · 4 XP

### Lực sĩ (`brute`)

- **Đặc tính:** Ủi thẳng
- **Lore:** Lực sĩ là những Lính bộ mạnh nhất về thể chất, được tuyển chọn kỹ càng và chỉ được Quân đoàn dùng tới trong những cuộc xâm lược tổng lực.
- **Máu:** 200
- **Sát thương:** 18 / đòn, 2.0 s/đòn (≈ 9 DPS); va công trình 15; va Chỉ huy hất văng (lực 2)
- **Loại sát thương:** Vật lý
- **Tốc độ:** 2.0
- **Tầm đánh:** 2.0 (cận chiến)
- **Ưu tiên mục tiêu:** Chỉ Thành, không đổi mục tiêu (không chịu khiêu khích, Battle Cry)
- **Đặc điểm:** Ủi thẳng dọc đường về Thành. Va tháp hoặc Rào chắn trên đường thì gây 15 sát thương (một lần mỗi công trình) rồi đi vòng tiếp, không dừng lại đánh. Va Chỉ huy (Frontline) thì đánh và hất văng, tối đa 2 s một lần. Miễn đẩy lùi và choáng. Tới Thành mới đứng đánh. **Tinh anh:** khi Chỉ huy ở trong 8 m thì dựng khiên nửa vòng tròn trước mặt 3 s, chặn 1 đòn của Chỉ huy rồi phản lại bằng một đường chấn động 8 x 2 m sau 1 s.
- _Thưởng:_ 20 vàng · 5 uy tín · 5 XP

---

### Bảng tóm tắt

| Quân | Máu | ST/đòn | Nhịp (s) | DPS | Loại ST | Tốc độ | Tầm | Đặc tính |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Lính bộ | 40 | 5 | 1.0 | 5 | Vật lý | 3.5 | 1.5 | — |
| Cung thủ | 30 | 6 | 1.5 | 4 | Vật lý | 3.0 | 11 | — |
| Xạ thủ | 24 | 11 | 2.5 | 4.4 | Vật lý | 2.6 | 17 | — |
| Kỵ binh | 55 | 8 | 1.0 | 8 | Vật lý | 6.0 | 1.5 | — |
| Sát thủ | 25 | 9 | 0.8 | 11.3 | Vật lý | 4.0 | 1.5 | Tàng hình |
| Lính cảm tử | 30 | nổ 40 | — | — | Vật lý | 4.0 | 1.5 | Tự nổ |
| Đội trưởng cảm tử | 120 | 12 (+nổ 50) | 1.2 | 10 | Vật lý | 3.2 | 1.5 | Tự nổ |
| Hiệp sĩ | 260 | 14 | 1.5 | 9.3 | Vật lý | 2.4 | 1.8 | Bất tử một lần |
| Xác sống | 90 | 10 (→15) | 1.2 | 8.3 | Vật lý | 3.0 | 1.8 | Hồi sinh |
| Lực sĩ | 200 | 18 | 2.0 | 9 | Vật lý | 2.0 | 2.0 | Ủi thẳng |

---

## Sổ tay Boss

Nguồn số liệu: `data/bosses/*.tres`, `common/boss_data.gd`, `common/centipede_boss_data.gd`,
`data/waves/wave_script.tres` (hệ số máu và sát thương theo wave) và SRS v3.0 mục 3.8.
Sát thương ghi là giá trị gốc ở wave 1; vào trận được nhân hệ số sát thương của wave.

Luật chung của mọi boss:
- **Xuất hiện giữa wave:** wave boss mở đầu bằng quân hộ tống, boss ra ngay sau khi một nửa số hộ tống đã xuất hiện, luôn ở lối chính. Lúc boss ra, dải tên boss chạy 2 s và cả trận đóng băng trong 2 s đó (không bỏ qua được).
- **Không chồng wave:** boss còn sống thì wave kế không ra, nút wave kế tiếp ẩn. Boss chết thì chờ dọn sạch map rồi có 30 s Chuẩn bị bảo đảm.
- **Hai thanh máu:** Giáp (pha 1, ARMORED) rồi Lõi. Giáp vỡ thì boss choáng 2.5 s (TRANSITION), sau đó lộ lõi (EXPOSED, nhanh hơn 20% và đánh nhanh hơn 30%). Sát thương dư lúc vỡ giáp bị bỏ, giáp không hồi.
- **Đồng hồ Cuồng nộ:** hết giờ mà boss còn sống thì Cuồng nộ vĩnh viễn: nhanh ×1.3, đánh nhanh ×1.3, sát thương ×1.5, lõi đỏ rực. Hạ boss sau Cuồng nộ vẫn được đủ vàng và uy tín.
- **Thưởng** (nhận ngay lúc boss chết, không chờ hết wave): 100 vàng × hệ số wave (luôn đủ 100% dù ai kết liễu), 15 uy tín, 30 XP, **5 Mithril**, +1 lượt Sửa thành, và (wave 5-25) một vũ khí mới được tự cầm lên tay ngay.
- Biểu tượng loại sát thương boss kháng hiện ngay dưới thanh máu boss.
- Miễn đẩy lùi, khiêu khích, hồi máu. Mọi đòn có thời gian vung báo trước, Dodge né được.
- Bộ đòn mở dần theo **lần xuất hiện** của chính boss đó (lần 1, 2, 3…). Boss trong Hazard Trial dùng bộ đòn của lần xuất hiện trước đó, không có đồng hồ Cuồng nộ, không rơi vũ khí, Mithril hay lượt Sửa thành.

Kháng: mỗi boss kháng một loại sát thương. Loại bị kháng nhận 30% khi còn giáp và 80% khi hết giáp (choáng và lộ lõi); loại kia luôn nhận đủ. Không boss nào miễn nhiễm. Tháp không có loại sát thương nên luôn gây đủ.

---

### Bulwark (`bulwark`)

#### Tổng quan

- **Danh hiệu:** Pháo Đài Bất Diệt
- **Lore:** Bulwark là con Lính bộ mạnh nhất trong lịch sử, một trong hai đại tướng của Quân đoàn Ác mộng. Cả đời hắn chưa từng nếm mùi thất bại, trong đầu chỉ còn bạo lực và chém giết. Hắn là pháo đài đúng nghĩa của Quân đoàn.
- **Tên và ngoại hình:** Phá Thành (wave 5: búa công thành, cọc gãy trên lưng), Thiết Bích (wave 15: khiên cổng thành, áo choàng), Đồ Tể (wave 25: kiếm cắm lưng, rìu lớn)
- **Đợt xuất hiện:** Wave 5, 15, 25 (từ wave 31, mọi wave boss đều là một trong ba con này)
- **Máu giáp:** 900 gốc (wave 5: 1231 · wave 15: 2437 · wave 25: 4183)
- **Máu lõi:** 700 gốc (wave 5: 958 · wave 15: 1896 · wave 25: 3254)
- **Đồng hồ Cuồng nộ:** 90 s (wave 5) · 96 s (wave 15) · 102 s (wave 25)
- **Kháng:** Phép

| | Vật lý | Phép |
| --- | --- | --- |
| Còn giáp | 1.0 | 0.3 |
| Hết giáp | 1.0 | 0.8 |

- Chỉ số khác: tốc độ 1.6 m/s, rất to (bán kính 1.6 m), ưu tiên Chỉ huy → Rào chắn → Tháp mặt đất → Thành.

#### Đòn đánh và chiến thuật

| Đòn | Sát thương gốc | Mô tả | Mở từ |
| --- | --- | --- | --- |
| Nện chùy (Stomp) | 30 | Nện chùy xuống đất trước mặt, vùng tròn 3 m, báo trước 1 s bằng vòng đỏ, hất văng 3 m, có thể làm Chỉ huy choáng (tối đa 1.5 s, sau đó miễn choáng 3 s). Dùng lên công trình và Thành, nhịp 3 s | Lần 1 |
| Chém thường | 14 | Chém một tay vào hình quạt 120° trước mặt (tầm 3.2 m) | Lần 1 |
| Nện chùy đơn lên Chỉ huy | 30 | Chỉ huy đứng trước mặt nhưng ngoài tầm chém mà trong vòng nện: nện một phát, hồi 6 s | Lần 1 |
| Nện chùy ×3 | 15 / 15 / 22.5 | Chỉ huy đứng bên hông hoặc sau lưng: ba cú nện, vòng lan rộng dần 3 m → 4.5 m → 6.6 m. Hồi 8 s. Lần 1 thì chỉ nện một cú | Lần 2 |
| Combo | 12 + 16 + 22.5 | Khi máu dưới 50%: chém quạt 120°, đâm thẳng (tầm 3.8 m, hất 1.5 m), kết bằng cú nện chùy | Lần 3 |

- **Chiến thuật:**
  - Kháng Phép: dùng Kiếm thường, Nộ Kiếm và skill Vật lý để phá giáp; tháp luôn gây đủ.
  - Boss đứng yên và giữ hướng khi đang vung đòn: lách sang hông hoặc ra sau lưng để né. Boss quay chậm (90°/s) giữa hai đòn.
  - Sau Nện chùy ×3 và Combo boss nghỉ 1.75 s: đó là lúc đánh trả.
  - Đứng ngoài tầm quá lâu (sau lưng hoặc chạy vòng) thì boss bỏ Chỉ huy, tiến lên đập công trình.
  - Ăn trọn một chuỗi đòn ở wave 5 không giết được Chỉ huy đầy máu.

---

### Skeletal Centipede (`skeletal_centipede`)

#### Tổng quan

- **Danh hiệu:** Lưỡi Dao Đêm
- **Lore:** Skeletal Centipede là đại tướng thứ hai, đứng bên cạnh Bulwark. Hắn là con bài tẩy của Quân đoàn, chỉ được tung ra khi chúng muốn tận diệt, không chừa một ai sống sót. Nơi hắn đi qua, ánh dương không còn trở lại.
- **Đợt xuất hiện:** Wave 10, 20, 30
- **Máu giáp:** 1000 gốc (wave 10: 1963 · wave 20: 3603 · wave 30: 5843)
- **Máu lõi:** 800 gốc (wave 10: 1570 · wave 20: 2882 · wave 30: 4674)
- **Đồng hồ Cuồng nộ:** 93 s (wave 10) · 99 s (wave 20) · 105 s (wave 30)
- **Kháng:** Vật lý

| | Vật lý | Phép |
| --- | --- | --- |
| Còn giáp | 0.3 | 1.0 |
| Hết giáp | 0.8 | 1.0 |

- Lõi pha lê trên ngực sáng lên khi vỡ giáp.
- Chỉ số khác: tốc độ 1.8 m/s, nhịp đánh 2.4 s, ưu tiên Chỉ huy → Rào chắn → Tháp mặt đất → Thành.

#### Đòn đánh và chiến thuật

| Đòn | Sát thương gốc | Mô tả | Mở từ |
| --- | --- | --- | --- |
| Chém lưỡi hái | 14 (nhát 3: 22) | Vung lưỡi hái khi Chỉ huy ở trong vùng 120° trước mặt; chỉ trúng chỗ lưỡi hái thật sự quét qua. Chỉ huy bên phải ăn nhát 1, bên trái ăn nhát 2, đứng giữa ăn nhát 3 nặng (hất văng, hồi 4 s) | Lần 1 |
| Combo | 10 nhát × 4 + nhát cuối 12 | Chuỗi 11 nhát vừa chém vừa bước tới, hai lưỡi hái thay nhau vung, nhát cuối vung cả hai lưỡi cùng lúc và hất văng. Chủ yếu dùng khi máu dưới 50%. Hồi 8 s; Chỉ huy chạy xa quá 2.6 m thì chuỗi bị hủy | Lần 1 |
| Phun độc | 3 mỗi 0.3 s trong 3 s | Phun tia độc hình quạt (góc 40°) về phía trước, để lại vũng độc bán kính 3 m (4 mỗi 0.5 s, tồn tại 5 s). Đứng trong vũng bị làm chậm 40% (tối đa 3 s sau khi rời vũng). Hồi 30 s | Lần 1 |
| Lăn | 30, hất văng 4 m | Cuộn tròn lăn thẳng tới (tối đa ~21 m, 11 m/s). Hồi 30 s | Lần 2 |
| Nhảy né (Dash) | — | Nhảy sang trái, phải hoặc tới trước để đổi vị trí; sau khi nhảy ưu tiên quay mặt, phun độc, lăn. Hồi 20 s | Lần 1 |
| Lăn đuổi | 26 | Lăn bám theo Chỉ huy trong 4.5 s, bẻ lái gắt hơn, dừng ngay sau khi trúng. Dùng chung hồi 30 s với Lăn | Lần 3 |

- **Chiến thuật:**
  - Kháng Vật lý: dùng kiếm Phép (Hàn Sương, Lôi, Xích Tiêu, Truy Phong) và skill Phép để phá giáp; tháp luôn gây đủ.
  - Đứng giữa trước mặt là ăn nhát chém thứ ba nặng nhất; lệch sang một bên an toàn hơn.
  - Ra khỏi vũng độc ngay, vũng tồn tại 5 s.
  - Càng bắt boss quay mặt liên tục (chạy vòng) hoặc đánh dồn dập, boss càng hay Lăn và quay lại nhanh hơn; đánh xong một nhịp nên lùi ra.
  - Bị công trình chặn đường khi đang đuổi Chỉ huy hơn ~0.85 s thì boss quay sang đập công trình đó.

---

## Sổ tay công trình

Nguồn số liệu: `data/towers/*_l1..l36.tres` (sinh từ `balance/balance.xlsx`), `autoload/game_config.gd`
và SRS v3.0 mục 3.6. Số liệu là chỉ số gốc, chưa tính Aura Tiền tuyến của Chỉ huy.

Quy ước chung:
- Mọi công trình có **cấp 1 đến 36**, xây mới luôn ở cấp 1, nâng từng cấp một. Xây, nâng, bán, Thu hồi, dọn đổ nát làm được **ngay trong trận, ở mọi lúc** (kể cả khi boss còn sống), miễn là không tạm dừng và Chỉ huy không ở Hazard Trial.
- **Cách thao tác:** ở vị trí chỉ huy, bấm thẳng vào tháp hoặc ô để mở bảng bên phải. Ở Tiền tuyến, chạy tới gần ô (trong 2.5 m) rồi giữ **G** để mở vòng chọn 4 ô: Xây, Nâng cấp, Bán, Thu hồi.
- **Ba bậc model:** cấp 1-12 bậc 1, cấp 13-24 bậc 2, cấp 25-36 bậc 3.
- **Điều kiện mở bậc** (chung cho cả 4 loại): nâng lên cấp 13 (bậc 2) cần **Chỉ huy cấp 4**; nâng lên cấp 25 (bậc 3) cần **Chỉ huy cấp 8**. Trong cùng một bậc không có điều kiện.
- **Giá nâng** ở bảng là giá để lên cấp đó (cấp 1 là giá xây).
- **Bán** hoàn **90%** tổng đã bỏ (tới 95% với mục Hoàn vốn ở Cửa hàng), qua hộp xác nhận không dừng game, không hoàn tác. **Thu hồi:** trong 30 s đầu sau khi đặt, công trình chưa được dùng (tháp chưa bắn phát nào, Rào chắn và Trạm chưa mất máu) thì hoàn đủ 100%.
- Công trình bị phá không hoàn tiền; xây lại giữ nguyên cấp, giá bằng tổng đã bỏ. Đống đổ nát dọn miễn phí.
- **Nơi đặt:** 4 slot **trên tường** (WALL) và lưới **mặt đất** (tối đa 3 công trình trên đất). Tháp trên tường chỉ bị quân tầm xa, boss tầm xa và sát thương lan đánh tới; công trình trên đất bị mọi loại quân đánh. Không xây được lên ô mặt đất khi có quân địch đứng trong ô hoặc cách mép ô dưới 1.5 m.
- Khi map sạch quân trước lúc wave sau ra (giai đoạn Chuẩn bị), mọi tháp hồi **35%** máu tối đa (trừ Trạm hồi phục). Nâng cấp vẫn hồi đầy máu.
- Mỗi run có sẵn một Tháp cung và một Tháp pháo. Hai trụ này chỉ bán được từ wave 3 và không Thu hồi được.
- Thời tiết có thể giảm tầm bắn (Sương mù −15% mọi tháp, Bão cát −10% Tháp cung).

---

### Tháp cung (`arrow`)

- **Lore:** Mọi tòa tháp đều được dựng theo những bản vẽ di sản của tộc người lùn: vũ khí tự vận hành mà họ để lại cho hậu thế, hi vọng cuối cùng để chống lại Quân đoàn Ác mộng. Tháp cung là loại cơ bản nhất trong số đó, với một cây cung tự nhắm theo sát khí của mục tiêu.
- **Vai trò:** Tháp đánh đơn mục tiêu, bắn nhanh, tầm xa. Bắn được cả mục tiêu bay.
- **Loại sát thương:** Không có loại (boss không kháng được)
- **Mục tiêu bay:** Có
- **Nơi đặt:** Trên tường hoặc mặt đất
- **Giá xây:** 20 vàng
- **Điều kiện mở bậc:** Bậc 2 (cấp 13) cần Chỉ huy cấp 4; bậc 3 (cấp 25) cần Chỉ huy cấp 8
- **Mẹo:**
  - Không nhắm được Sát thủ (tàng hình) và Hiệp sĩ đang bất tử.
  - Xạ thủ bắn trúng thì tháp chậm bắn 30% trong 5 s.
  - Tháp tự kết liễu quân chỉ cho 35% vàng; để Chỉ huy ra đòn cuối thì được đủ.
  - Ưu tiên mặc định: Đầu đoàn (con đi xa nhất).

| Cấp | Sát thương | Tốc bắn | Tầm bắn | Máu | Giá nâng |
| --- | --- | --- | --- | --- | --- |
| 1 | 8 | 1.0 phát/s | 14 m | 120 | 20 |
| 12 | 32 | 1.4 phát/s | 16 m | 740 | 150 |
| 24 | 120 | 1.4 phát/s | 17 m | 1805 | 485 |
| 36 | 320 | 1.4 phát/s | 18 m | 3220 | 870 |

### Tháp pháo (`cannon`)

- **Lore:** Tháp pháo cũng là một bản vẽ di sản của tộc người lùn. Khẩu pháo trên tháp tự xoay nòng về phía kẻ địch và bắn ra những quả đạn nổ tung khi chạm đất. Nó bắn chậm hơn tháp cung, nhưng mỗi phát đều trúng cả một vùng.
- **Vai trò:** Bắn đạn nổ gây sát thương lan, chậm nhưng dọn đám đông. Có tầm bắn tối thiểu 4 m.
- **Loại sát thương:** Không có loại (boss không kháng được)
- **Mục tiêu bay:** Không (chỉ mặt đất)
- **Nơi đặt:** Trên tường hoặc mặt đất
- **Giá xây:** 45 vàng
- **Điều kiện mở bậc:** Bậc 2 (cấp 13) cần Chỉ huy cấp 4; bậc 3 (cấp 25) cần Chỉ huy cấp 8
- **Mẹo:**
  - Quân đứng sát chân tháp (dưới 4 m) thì pháo không bắn được.
  - Sát thương giảm dần ra mép vùng nổ (mép còn 50%).
  - Nổ lan vẫn trúng Sát thủ nếu nó đứng gần mục tiêu khác.
  - Đánh đủ 100% lên Bulwark lúc còn giáp.
  - Xạ thủ bắn trúng thì tháp chậm bắn 30% trong 5 s.
  - Ưu tiên mặc định: Gần nhất.

| Cấp | Sát thương | Tốc bắn | Tầm bắn | Vùng nổ | Máu | Giá nâng |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 35 | 0.4 phát/s | 4-12 m | 2.5 m | 150 | 45 |
| 12 | 122 | 0.5 phát/s | 4-14 m | 3.5 m | 805 | 175 |
| 24 | 1084 | 0.5 phát/s | 4-15 m | 4 m | 1910 | 505 |
| 36 | 2906 | 0.5 phát/s | 4-16 m | 4.5 m | 3375 | 910 |

### Rào chắn (`barricade`)

- **Lore:** Rào chắn được chế tạo từ một loại khoáng thạch nằm rất sâu trong lòng đất. Ở giữa rào gắn một ngọn đèn linh hồn, ánh sáng của nó thu hút lũ quái vật, khiến chúng dừng lại đánh vào rào thay vì tiến thẳng về Thành.
- **Vai trò:** Công trình chặn đường, không tấn công. Thu hút quân cận chiến đánh vào nó thay vì đi tiếp, đỡ đòn cho tháp và Thành.
- **Loại sát thương:** — (không tấn công)
- **Mục tiêu bay:** — (quân bay bay qua được)
- **Nơi đặt:** Chỉ mặt đất
- **Giá xây:** 80 vàng
- **Điều kiện mở bậc:** Bậc 2 (cấp 13) cần Chỉ huy cấp 4; bậc 3 (cấp 25) cần Chỉ huy cấp 8
- **Mẹo:**
  - Quân cận chiến ưu tiên đánh Rào chắn trước tháp và Thành; cấp càng cao sức hút càng mạnh (×1 → ×2), quân ở xa hơn vẫn bị kéo về.
  - Mỗi Rào chắn chỉ có 5 chỗ đứng đánh, quân dư phải đứng chờ.
  - Lực sĩ ủi thẳng qua Rào chắn (gây sát thương va chạm) và không dừng lại đánh.
  - Không được chặn kín đường đi của quân.
  - Tên Cung thủ bay qua Rào chắn.

| Cấp | Máu | Giá nâng |
| --- | --- | --- |
| 1 | 300 | 80 |
| 12 | 3490 | 125 |
| 24 | 8845 | 250 |
| 36 | 15970 | 780 |

### Trạm hồi phục (`heal_station`)

- **Lore:** Trạm hồi phục là một tòa tháp mang ma lực của thần linh, có khả năng chữa lành cho những linh hồn quả cảm. Điểm kết nối với thần lực nằm ngay giữa tâm tháp. Nó không cần nguồn năng lượng nào: chừng nào người cầm kiếm còn muốn chiến đấu, nó sẽ còn phát sáng.
- **Vai trò:** Không tấn công. Chỉ huy (Frontline) đứng trong tầm 3 m để hồi máu ngay giữa trận, đổi máu trong kho của trạm lấy máu Chỉ huy. Nguồn hồi máu trong wave duy nhất ngoài Hút máu.
- **Loại sát thương:** — (không tấn công)
- **Mục tiêu bay:** —
- **Nơi đặt:** Chỉ mặt đất, tối đa 2 trạm
- **Giá xây:** 110 vàng
- **Điều kiện mở bậc:** Bậc 2 (cấp 13) cần Chỉ huy cấp 4; bậc 3 (cấp 25) cần Chỉ huy cấp 8
- **Mẹo:**
  - Kho máu **không bao giờ tự hồi**, không hồi khi vào Chuẩn bị, không sửa bằng Mithril. Cạn kho hoặc bị phá là thành đổ nát; xây lại là cách duy nhất có kho đầy.
  - Đến gần trạm sẽ hiện bảng nổi: ô phím E, dòng "Giữ để hồi máu" và kho máu còn lại. Giữ E 1 s rồi hồi liên tục, dùng được cả lúc Chuẩn bị.
  - Hồi 10 HP/s cho Chỉ huy, trạm mất 20 HP/s, tức 2 máu kho đổi 1 máu Chỉ huy. Kỹ năng Trạm hồi phục nâng tỉ lệ này (Lv3: 25 HP/s, đổi lời).
  - Nâng cấp chỉ cộng phần kho chênh lệch giữa hai cấp, không làm đầy lại kho.
  - Xây trạm đầu tiên thì thẻ kỹ năng Trạm hồi phục mới bắt đầu xuất hiện.
  - Dưới 20% kho thì thanh kho trên bảng nổi đổi hình dạng để cảnh báo; cạn kho thì bảng ghi "Trạm hồi đã cạn".
  - Bán trạm chỉ hoàn theo phần kho còn lại, nên không có cách mua, hút máu rồi bán lại để lời.

| Cấp | Kho máu | Giá nâng |
| --- | --- | --- |
| 1 | 300 | 110 |
| 12 | 3490 | 205 |
| 24 | 8130 | 460 |
| 36 | 14315 | 1040 |

---

### Phụ lục: bảng đủ 36 cấp

"Giá nâng" là giá để lên cấp đó; "Tổng đã bỏ" là tổng vàng từ lúc xây đến cấp đó (bằng giá xây lại khi bị phá; bán được 90% số này, Thu hồi trong 30 s đầu được 100%).

#### Tháp cung

| Cấp | Bậc | Sát thương | Tốc bắn (phát/s) | Tầm bắn (m) | Máu | Giá nâng | Tổng đã bỏ |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 1 | 8 | 1 | 14 | 120 | 20 | 20 |
| 2 | 1 | 10 | 1.2 | 15 | 140 | 25 | 45 |
| 3 | 1 | 10 | 1.4 | 16 | 165 | 30 | 75 |
| 4 | 1 | 11 | 1.4 | 16 | 195 | 35 | 110 |
| 5 | 1 | 13 | 1.4 | 16 | 235 | 40 | 150 |
| 6 | 1 | 13 | 1.4 | 16 | 275 | 50 | 200 |
| 7 | 1 | 18 | 1.4 | 16 | 325 | 60 | 260 |
| 8 | 1 | 20 | 1.4 | 16 | 380 | 70 | 330 |
| 9 | 1 | 24 | 1.4 | 16 | 450 | 85 | 415 |
| 10 | 1 | 26 | 1.4 | 16 | 530 | 105 | 520 |
| 11 | 1 | 28 | 1.4 | 16 | 630 | 125 | 645 |
| 12 | 1 | 32 | 1.4 | 16 | 740 | 150 | 795 |
| 13 | 2 | 38 | 1.4 | 17 | 1000 | 180 | 975 |
| 14 | 2 | 42 | 1.4 | 17 | 1055 | 195 | 1170 |
| 15 | 2 | 46 | 1.4 | 17 | 1115 | 215 | 1385 |
| 16 | 2 | 52 | 1.4 | 17 | 1175 | 235 | 1620 |
| 17 | 2 | 58 | 1.4 | 17 | 1240 | 260 | 1880 |
| 18 | 2 | 64 | 1.4 | 17 | 1310 | 285 | 2165 |
| 19 | 2 | 70 | 1.4 | 17 | 1380 | 315 | 2480 |
| 20 | 2 | 78 | 1.4 | 17 | 1455 | 345 | 2825 |
| 21 | 2 | 88 | 1.4 | 17 | 1535 | 380 | 3205 |
| 22 | 2 | 96 | 1.4 | 17 | 1620 | 420 | 3625 |
| 23 | 2 | 108 | 1.4 | 17 | 1710 | 465 | 4090 |
| 24 | 2 | 120 | 1.4 | 17 | 1805 | 485 | 4575 |
| 25 | 3 | 138 | 1.4 | 18 | 2255 | 510 | 5085 |
| 26 | 3 | 148 | 1.4 | 18 | 2330 | 535 | 5620 |
| 27 | 3 | 160 | 1.4 | 18 | 2405 | 560 | 6180 |
| 28 | 3 | 172 | 1.4 | 18 | 2485 | 590 | 6770 |
| 29 | 3 | 186 | 1.4 | 18 | 2565 | 620 | 7390 |
| 30 | 3 | 202 | 1.4 | 18 | 2650 | 650 | 8040 |
| 31 | 3 | 218 | 1.4 | 18 | 2740 | 685 | 8725 |
| 32 | 3 | 234 | 1.4 | 18 | 2830 | 720 | 9445 |
| 33 | 3 | 254 | 1.4 | 18 | 2920 | 755 | 10200 |
| 34 | 3 | 274 | 1.4 | 18 | 3020 | 790 | 10990 |
| 35 | 3 | 296 | 1.4 | 18 | 3120 | 830 | 11820 |
| 36 | 3 | 320 | 1.4 | 18 | 3220 | 870 | 12690 |

#### Tháp pháo

| Cấp | Bậc | Sát thương | Tốc bắn (phát/s) | Tầm bắn (m) | Vùng nổ (m) | Máu | Giá nâng | Tổng đã bỏ |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 1 | 35 | 0.4 | 4-12 | 2.5 | 150 | 45 | 45 |
| 2 | 1 | 40 | 0.45 | 4-13 | 3 | 175 | 55 | 100 |
| 3 | 1 | 48 | 0.5 | 4-14 | 3.5 | 205 | 65 | 165 |
| 4 | 1 | 52 | 0.5 | 4-14 | 3.5 | 235 | 70 | 235 |
| 5 | 1 | 58 | 0.5 | 4-14 | 3.5 | 275 | 80 | 315 |
| 6 | 1 | 64 | 0.5 | 4-14 | 3.5 | 320 | 90 | 405 |
| 7 | 1 | 72 | 0.5 | 4-14 | 3.5 | 375 | 100 | 505 |
| 8 | 1 | 80 | 0.5 | 4-14 | 3.5 | 435 | 110 | 615 |
| 9 | 1 | 88 | 0.5 | 4-14 | 3.5 | 510 | 125 | 740 |
| 10 | 1 | 98 | 0.5 | 4-14 | 3.5 | 595 | 140 | 880 |
| 11 | 1 | 110 | 0.5 | 4-14 | 3.5 | 690 | 155 | 1035 |
| 12 | 1 | 122 | 0.5 | 4-14 | 3.5 | 805 | 175 | 1210 |
| 13 | 2 | 146 | 0.5 | 4-15 | 4 | 1080 | 195 | 1405 |
| 14 | 2 | 174 | 0.5 | 4-15 | 4 | 1140 | 210 | 1615 |
| 15 | 2 | 210 | 0.5 | 4-15 | 4 | 1200 | 225 | 1840 |
| 16 | 2 | 252 | 0.5 | 4-15 | 4 | 1265 | 240 | 2080 |
| 17 | 2 | 302 | 0.5 | 4-15 | 4 | 1330 | 260 | 2340 |
| 18 | 2 | 362 | 0.5 | 4-15 | 4 | 1400 | 285 | 2625 |
| 19 | 2 | 436 | 0.5 | 4-15 | 4 | 1475 | 315 | 2940 |
| 20 | 2 | 522 | 0.5 | 4-15 | 4 | 1555 | 345 | 3285 |
| 21 | 2 | 626 | 0.5 | 4-15 | 4 | 1635 | 380 | 3665 |
| 22 | 2 | 752 | 0.5 | 4-15 | 4 | 1725 | 420 | 4085 |
| 23 | 2 | 902 | 0.5 | 4-15 | 4 | 1815 | 460 | 4545 |
| 24 | 2 | 1084 | 0.5 | 4-15 | 4 | 1910 | 505 | 5050 |
| 25 | 3 | 1246 | 0.5 | 4-16 | 4.5 | 2390 | 530 | 5580 |
| 26 | 3 | 1346 | 0.5 | 4-16 | 4.5 | 2465 | 560 | 6140 |
| 27 | 3 | 1454 | 0.5 | 4-16 | 4.5 | 2545 | 585 | 6725 |
| 28 | 3 | 1570 | 0.5 | 4-16 | 4.5 | 2625 | 615 | 7340 |
| 29 | 3 | 1696 | 0.5 | 4-16 | 4.5 | 2710 | 645 | 7985 |
| 30 | 3 | 1830 | 0.5 | 4-16 | 4.5 | 2795 | 680 | 8665 |
| 31 | 3 | 1978 | 0.5 | 4-16 | 4.5 | 2885 | 715 | 9380 |
| 32 | 3 | 2136 | 0.5 | 4-16 | 4.5 | 2975 | 750 | 10130 |
| 33 | 3 | 2306 | 0.5 | 4-16 | 4.5 | 3070 | 785 | 10915 |
| 34 | 3 | 2490 | 0.5 | 4-16 | 4.5 | 3170 | 825 | 11740 |
| 35 | 3 | 2690 | 0.5 | 4-16 | 4.5 | 3270 | 865 | 12605 |
| 36 | 3 | 2906 | 0.5 | 4-16 | 4.5 | 3375 | 910 | 13515 |

#### Rào chắn

| Cấp | Bậc | Máu | Sức hút quân | Giá nâng | Tổng đã bỏ |
| --- | --- | --- | --- | --- | --- |
| 1 | 1 | 300 | 1 | 80 | 80 |
| 2 | 1 | 375 | 1.2 | 85 | 165 |
| 3 | 1 | 470 | 1.5 | 85 | 250 |
| 4 | 1 | 585 | 1.5 | 90 | 340 |
| 5 | 1 | 730 | 1.5 | 95 | 435 |
| 6 | 1 | 915 | 1.5 | 95 | 530 |
| 7 | 1 | 1145 | 1.5 | 100 | 630 |
| 8 | 1 | 1430 | 1.5 | 105 | 735 |
| 9 | 1 | 1790 | 1.5 | 110 | 845 |
| 10 | 1 | 2235 | 1.5 | 115 | 960 |
| 11 | 1 | 2795 | 1.5 | 120 | 1080 |
| 12 | 1 | 3490 | 1.5 | 125 | 1205 |
| 13 | 2 | 4730 | 1.75 | 130 | 1335 |
| 14 | 2 | 5010 | 1.75 | 140 | 1475 |
| 15 | 2 | 5300 | 1.75 | 145 | 1620 |
| 16 | 2 | 5610 | 1.75 | 155 | 1775 |
| 17 | 2 | 5940 | 1.75 | 165 | 1940 |
| 18 | 2 | 6290 | 1.75 | 175 | 2115 |
| 19 | 2 | 6655 | 1.75 | 185 | 2300 |
| 20 | 2 | 7045 | 1.75 | 195 | 2495 |
| 21 | 2 | 7460 | 1.75 | 210 | 2705 |
| 22 | 2 | 7895 | 1.75 | 220 | 2925 |
| 23 | 2 | 8355 | 1.75 | 235 | 3160 |
| 24 | 2 | 8845 | 1.75 | 250 | 3410 |
| 25 | 3 | 11055 | 2 | 275 | 3685 |
| 26 | 3 | 11430 | 2 | 300 | 3985 |
| 27 | 3 | 11820 | 2 | 330 | 4315 |
| 28 | 3 | 12220 | 2 | 365 | 4680 |
| 29 | 3 | 12640 | 2 | 400 | 5080 |
| 30 | 3 | 13065 | 2 | 440 | 5520 |
| 31 | 3 | 13510 | 2 | 485 | 6005 |
| 32 | 3 | 13970 | 2 | 530 | 6535 |
| 33 | 3 | 14445 | 2 | 585 | 7120 |
| 34 | 3 | 14935 | 2 | 645 | 7765 |
| 35 | 3 | 15445 | 2 | 705 | 8470 |
| 36 | 3 | 15970 | 2 | 780 | 9250 |

#### Trạm hồi phục

| Cấp | Bậc | Kho máu | Giá nâng | Tổng đã bỏ |
| --- | --- | --- | --- | --- |
| 1 | 1 | 300 | 110 | 110 |
| 2 | 1 | 375 | 125 | 235 |
| 3 | 1 | 470 | 130 | 365 |
| 4 | 1 | 585 | 140 | 505 |
| 5 | 1 | 730 | 145 | 650 |
| 6 | 1 | 915 | 155 | 805 |
| 7 | 1 | 1145 | 160 | 965 |
| 8 | 1 | 1430 | 170 | 1135 |
| 9 | 1 | 1790 | 175 | 1310 |
| 10 | 1 | 2235 | 185 | 1495 |
| 11 | 1 | 2795 | 195 | 1690 |
| 12 | 1 | 3490 | 205 | 1895 |
| 13 | 2 | 4680 | 220 | 2115 |
| 14 | 2 | 4920 | 235 | 2350 |
| 15 | 2 | 5175 | 250 | 2600 |
| 16 | 2 | 5440 | 270 | 2870 |
| 17 | 2 | 5720 | 290 | 3160 |
| 18 | 2 | 6015 | 310 | 3470 |
| 19 | 2 | 6325 | 330 | 3800 |
| 20 | 2 | 6650 | 355 | 4155 |
| 21 | 2 | 6995 | 375 | 4530 |
| 22 | 2 | 7355 | 405 | 4935 |
| 23 | 2 | 7735 | 430 | 5365 |
| 24 | 2 | 8130 | 460 | 5825 |
| 25 | 3 | 10125 | 495 | 6320 |
| 26 | 3 | 10445 | 530 | 6850 |
| 27 | 3 | 10780 | 565 | 7415 |
| 28 | 3 | 11125 | 605 | 8020 |
| 29 | 3 | 11480 | 650 | 8670 |
| 30 | 3 | 11850 | 695 | 9365 |
| 31 | 3 | 12230 | 740 | 10105 |
| 32 | 3 | 12620 | 795 | 10900 |
| 33 | 3 | 13025 | 850 | 11750 |
| 34 | 3 | 13440 | 910 | 12660 |
| 35 | 3 | 13870 | 975 | 13635 |
| 36 | 3 | 14315 | 1040 | 14675 |

---

## Sổ tay vũ khí

**Lore chung:** Mọi thanh kiếm đều do người lùn rèn, kể cả thanh kiếm sắt bình thường nhất. Nhưng kiếm của những anh hùng elf đời trước, sau bao lần uống máu kẻ thù và thấm ma lực của chủ nhân, đã trở thành huyền kiếm: những thanh kiếm mang ma lực ngay trong lưỡi. Khi các anh hùng ấy hi sinh, huyền kiếm cũng thất lạc theo. Ma lực và sát ý còn lại trong chúng mạnh tới mức lũ quỷ không thể nào cầm lên nổi.

Nguồn số liệu: `data/weapons/*.tres` (sinh từ `balance/balance.xlsx`), `common/weapon_data.gd`,
`data/locale/strings.csv` và SRS v3.0 mục 3.5.13.

Luật chung:
- Mọi vũ khí là biến thể của kiếm: cùng kiểu cầm, hoạt ảnh, combo và skill chủ động. Đòn kiếm luôn là sát thương Chém.
- **Cách nhận:** run bắt đầu với Kiếm thường. Hạ boss ở wave 5, 10, 15, 20, 25 thì nhận ngay một cây chưa có, chọn ngẫu nhiên (đến wave 25 là đủ 5 cây). Không cần nhặt; cây mới **tự cầm lên tay ngay** (không tính là đổi nên không bị hồi chiêu). Boss trong Hazard Trial không rơi vũ khí; Thành sập cùng lúc boss chết thì không nhận.
- **Đổi vũ khí:** bất cứ lúc nào trong trận, ở cả hai chế độ, miễn phí. Bấm **F** để đổi sang cây kế tiếp, giữ F để mở vòng chọn vũ khí, hoặc chọn trong bảng vũ khí. Sau mỗi lần đổi có **hồi chiêu 30 s**.
- **Độ bền:** mỗi cây rơi từ boss có **40 độ bền**. Mỗi quân (kể cả boss) do Chỉ huy kết liễu khi đang cầm cây đó trừ 1 độ bền; tháp kết liễu thì không trừ, trong Hazard Trial không hao. Hết độ bền thì tự về Kiếm thường, cây hỏng không cầm được tới khi sửa. **Sửa:** 1 Mithril được +10 độ bền, làm được lúc nào trong trận (trừ khi ở Hazard Trial), kể cả cây đang cầm. Kiếm thường không có độ bền.
- Vũ khí và độ bền mất khi hết run (không lưu, không có trong Cửa hàng).
- **Hiệu ứng** kích hoạt ở mọi đòn trúng có sát thương của kiếm và skill chủ động (kể cả từng tick Bom lửa). Sát thương do chính hiệu ứng gây ra (tia sét, tick thiêu đốt) không kích hoạt hiệu ứng lần nữa.
- "Sát thương cơ bản" = sát thương kiếm của Chỉ huy (đã gồm cấp và Sắc bén), không gồm hệ số đòn thứ 3 của combo. Sát thương hiệu ứng tính là của Chỉ huy (ăn 125% XP, kết liễu bằng hiệu ứng vẫn được đủ vàng) và mang loại sát thương của đòn kích hoạt.
- Hiệu ứng có tác dụng lên boss (kể cả làm chậm). Kiếm Thường và Nộ Kiếm gây sát thương Vật lý; Hàn Sương Kiếm, Lôi Kiếm, Xích Tiêu Kiếm, Truy Phong Kiếm gây sát thương Phép (cả hiệu ứng của chúng).

---

### Kiếm thường (`sword_base`)

- **Lore:** Một thanh kiếm sắt do người lùn rèn, di sản họ để lại cho Cáo. Nó không mang ma lực nào, chỉ là một lưỡi thép tốt.
- **Tên hiệu ứng:** Không hiệu ứng
- **Mô tả hiệu ứng:** Kiếm cơ bản, không có hiệu ứng.
- **Tầm so với kiếm thường:** 100%
- **Cách nhận:** Có sẵn từ đầu run, luôn chọn lại được
- **Độ bền:** Không có (không hao, không hỏng)

### Hàn Sương Kiếm (`frost`)

- **Lore:** Quanh lưỡi kiếm vẫn bao bọc lớp hàn khí mà một anh hùng elf từng làm chủ khi còn sống. Mỗi nhát chém mang theo cái lạnh thấu xương của vùng đất phương bắc, quê nhà của người.
- **Tên hiệu ứng:** Làm chậm
- **Mô tả hiệu ứng:** Đòn trúng làm chậm kẻ địch 20% trong 3 s. Trúng lại chỉ làm mới thời gian, không cộng dồn, không hồi chiêu.
- **Tầm so với kiếm thường:** 100%
- **Cách nhận:** Rơi ngẫu nhiên khi hạ boss wave 5-25
- **Độ bền:** 40, sửa bằng Mithril (+10 mỗi viên), mất khi hết run
- Ghi chú: làm chậm được cả boss; khi boss Cuồng nộ thì làm chậm nhân với tốc độ Cuồng nộ.

### Lôi Kiếm (`chain_lightning`)

- **Lore:** Không ai còn nhớ tên chủ nhân của Lôi Kiếm, chỉ biết đó là một anh hùng quả cảm. Cơn thịnh nộ của người vẫn còn tích tụ trong lưỡi kiếm, hóa thành những tia sét. Mỗi lần kiếm vung lên, cơn thịnh nộ của một ngàn cơn bão vung theo.
- **Tên hiệu ứng:** Giật sét
- **Mô tả hiệu ứng:** Đòn trúng phóng sét lan qua tối đa 3 kẻ địch (kể cả con đầu) đứng cách nhau trong 2 m, mỗi con nhận 20% sát thương cơ bản. Hồi 5 s.
- **Tầm so với kiếm thường:** 100%
- **Cách nhận:** Rơi ngẫu nhiên khi hạ boss wave 5-25
- **Độ bền:** 40, sửa bằng Mithril (+10 mỗi viên), mất khi hết run
- Ghi chú: sét nhảy sang con gần nhất chưa bị giật trong chuỗi. Một đòn trúng nhiều con (Lốc xoáy) cũng chỉ mở một chuỗi.

### Xích Tiêu Kiếm (`burn`)

- **Lore:** Anh hùng kiêu hãnh từng cầm thanh kiếm này đã chiến đấu tới hơi thở cuối cùng. Ngay cả khi người đã tắt thở, ngọn lửa của người vẫn chưa bao giờ tắt, và lưỡi kiếm tới giờ vẫn còn cháy đỏ mối nợ máu ngàn năm với lũ quỷ. Ai cầm thanh kiếm lên cũng thấy chiến ý trong mình bùng cháy.
- **Tên hiệu ứng:** Thiêu đốt
- **Mô tả hiệu ứng:** Đòn trúng thiêu đốt tổng 50% sát thương cơ bản, chia đều mỗi giây trong 5 s.
- **Tầm so với kiếm thường:** 100%
- **Cách nhận:** Rơi ngẫu nhiên khi hạ boss wave 5-25
- **Độ bền:** 40, sửa bằng Mithril (+10 mỗi viên), mất khi hết run
- Ghi chú: không cộng dồn; trúng lại khi đang cháy chỉ làm mới thời gian về 5 s. Thời tiết Mưa giảm một nửa thời gian cháy (còn 2.5 s), sát thương mỗi tick giữ nguyên nên tổng sát thương giảm một nửa.

### Nộ Kiếm (`rampage`)

- **Lore:** Nộ Kiếm từng thuộc về một anh hùng đã bại trận. Trước khi chết, máu của chính người thấm đẫm lưỡi kiếm, nhuộm nó một màu đỏ vĩnh hằng của chiến ý. Người cầm nó càng gần cái chết, thanh kiếm như càng nhớ hơi ấm của chủ cũ, và nỗi uất hận trong lưỡi kiếm lại càng sắc bén.
- **Tên hiệu ứng:** Cuồng hóa
- **Mô tả hiệu ứng:** Máu càng thấp đánh càng mạnh (cộng vào sát thương kiếm và mọi skill chủ động):

| Máu Chỉ huy | Sát thương thêm |
| --- | --- |
| Trên 80% | +0% |
| Từ 80% trở xuống | +10% |
| Từ 50% trở xuống | +25% |
| Từ 30% trở xuống | +50% |

- **Tầm so với kiếm thường:** 100%
- **Cách nhận:** Rơi ngẫu nhiên khi hạ boss wave 5-25
- **Độ bền:** 40, sửa bằng Mithril (+10 mỗi viên), mất khi hết run
- Ghi chú: lưỡi kiếm rực dần và trên đầu Chỉ huy hiện 1-3 dấu mũi tên theo từng mốc máu.

### Truy Phong Kiếm (`swift`)

- **Lore:** Trong tay chủ cũ, một anh hùng elf, mỗi đường kiếm của Truy Phong như một nét bút vẽ ngang bầu trời; mỗi lần kiếm vung lên, không gian như lặng đi để lắng nghe. Người ta kể rằng vào ngày người hi sinh để đẩy lùi cuộc tấn công của Quân đoàn Ác mộng năm xưa, bầu trời xanh đến lạ.
- **Tên hiệu ứng:** Thần tốc
- **Mô tả hiệu ứng:** Tốc độ đánh ×1.5, đổi lại tầm đánh ngắn hơn.
- **Tầm so với kiếm thường:** 70%
- **Cách nhận:** Rơi ngẫu nhiên khi hạ boss wave 5-25
- **Độ bền:** 40, sửa bằng Mithril (+10 mỗi viên), mất khi hết run
- Ghi chú: hoạt ảnh chém nhanh hơn cùng tỉ lệ; thời gian giữ combo không đổi.

---

### Bảng tóm tắt

| Vũ khí | Hiệu ứng | Số liệu | Tầm | Độ bền |
| --- | --- | --- | --- | --- |
| Kiếm thường | Không | — | 100% | Không có |
| Hàn Sương Kiếm | Làm chậm | −20% tốc độ, 3 s | 100% | 40 |
| Lôi Kiếm | Giật sét | 3 con, 20% mỗi con, lan 2 m, hồi 5 s | 100% | 40 |
| Xích Tiêu Kiếm | Thiêu đốt | 50% trong 5 s | 100% | 40 |
| Nộ Kiếm | Cuồng hóa | +10% / +25% / +50% khi máu ≤ 80% / 50% / 30% | 100% | 40 |
| Truy Phong Kiếm | Thần tốc | Tốc đánh ×1.5 | 70% | 40 |

---

## Sổ tay kỹ năng

Nguồn số liệu: `data/skills/*.tres` (sinh từ `balance/balance.xlsx`), `data/config/reward_pool.tres`,
`data/config/merge_blade_tempest.tres`, `systems/skill/*` và SRS v3.0 mục 3.5.12, 3.3.6.

Quy ước chung:
- Skill lấy từ **thẻ thưởng 3 chọn 1** mỗi lần Chỉ huy lên cấp: ba lá bài nhô lên ở giữa đáy màn hình, chọn bằng chuột lúc nào cũng được, game không dừng, không có nút Bỏ qua. Chọn lại thẻ đã có thì lên cấp; đủ Lv3 thì thẻ không ra nữa. Chi tiết skill đang giữ xem ở tab Kỹ năng của bảng Nhân vật (V).
- **3 ô chủ động** (phím 1, 2, 3) và **1 ô bị động**. Thẻ **Chỉ số** không chiếm ô, cộng dồn tối đa 3 lần.
- Skill chủ động chỉ dùng được ở chế độ Frontline, nhắm theo chuột, hồi chiêu theo thời gian game.
- Sát thương skill còn được nhân thêm theo cấp Chỉ huy, Sắc bén, Tinh thông và kháng của boss.
- Mô tả bên dưới là chữ đang dùng trong game (`data/locale/strings.csv`), sửa lại tùy ý.

---

### Lốc xoáy (`whirlwind`)

- **Loại:** Chủ động
- **Mô tả:** Xoay vũ khí gây sát thương chém lên mọi kẻ địch xung quanh.
- **Loại sát thương:** Vật lý
- **Hồi chiêu:** 6 / 5.5 / 5 giây
- **Điều kiện xuất hiện:** Luôn có trong thẻ thưởng khi còn ô chủ động trống (hoặc đã có và chưa Lv3)

| Chỉ số | Lv1 | Lv2 | Lv3 |
| --- | --- | --- | --- |
| Sát thương | 30 | 38 | 46 |
| Bán kính | 3 m | 3 m | 3 m |
| Hồi chiêu | 6 s | 5.5 s | 5 s |

- **Công thức ghép:** Lốc xoáy (Lv3) + Kiếm khí (Lv3) = Bão Kiếm

### Kiếm khí (`sword_wave`)

- **Loại:** Chủ động
- **Mô tả:** Chém ra một luồng kiếm khí gây sát thương lên mọi kẻ địch trên đường bay.
- **Loại sát thương:** Vật lý
- **Hồi chiêu:** 5 giây
- **Điều kiện xuất hiện:** Luôn có trong thẻ thưởng khi còn ô chủ động trống (hoặc đã có và chưa Lv3)

| Chỉ số | Lv1 | Lv2 | Lv3 |
| --- | --- | --- | --- |
| Sát thương | 35 | 42 | 50 |
| Bề rộng | 3 m | 3.5 m | 4 m |
| Tầm bay | 4 m | 4 m | 4 m |

- Ghi chú: kiếm khí lưỡi liềm bay thẳng về phía chuột (20 m/s), dừng khi chạm tường, Rào chắn hoặc rìa vùng spawn.
- **Công thức ghép:** Lốc xoáy (Lv3) + Kiếm khí (Lv3) = Bão Kiếm

### Bom lửa (`firebomb`)

- **Loại:** Chủ động
- **Mô tả:** Ném bom lửa tạo vùng cháy gây sát thương mỗi giây lên kẻ địch trong vùng.
- **Loại sát thương:** Phép
- **Hồi chiêu:** 8 giây
- **Điều kiện xuất hiện:** Luôn có trong thẻ thưởng khi còn ô chủ động trống (hoặc đã có và chưa Lv3)

| Chỉ số | Lv1 | Lv2 | Lv3 |
| --- | --- | --- | --- |
| Sát thương mỗi giây | 12 | 15 | 18 |
| Bán kính vùng cháy | 2.5 m | 3 m | 3.5 m |
| Thời gian cháy | 4 s | 4 s | 4 s |

- Ghi chú: ném tới vị trí chuột trong tầm 10 m. Tổng sát thương một lần ném lên một con đứng yên trong vùng: 48 / 60 / 72. Là sát thương Nổ nên đánh đủ 100% lên Bulwark lúc còn giáp.
- **Công thức ghép:** — (dự kiến: Bom lửa + Focus = Inferno, chưa làm)

### Bão Kiếm (`blade_tempest`)

- **Loại:** Chủ động (skill ghép, viền icon màu lửa)
- **Mô tả:** Xoay kiếm nhanh quanh bản thân, phóng kiếm khí ra và gây sát thương lên kẻ địch xung quanh.
- **Loại sát thương:** Vật lý
- **Hồi chiêu:** 8 giây
- **Điều kiện xuất hiện:** Chỉ ra dưới dạng **thẻ ghép** khi có cả Lốc xoáy và Kiếm khí ở Lv3. Ghép xong, hai skill gốc biến mất và không ra lại tới hết run; Bão Kiếm vào ô của nguyên liệu ở Lv1, sau đó chỉ ra dưới dạng thẻ nâng cấp.

| Chỉ số | Lv1 | Lv2 | Lv3 |
| --- | --- | --- | --- |
| Thời gian xoay | 3 s | 3 s | 3 s |
| Sát thương vòng xoay (mỗi nhịp) | 25 | 25 | 25 |
| Nhịp đánh vòng xoay | 1 s | 0.7 s | 0.55 s |
| Bán kính vòng xoay | 3 m | 3 m | 3 m |
| Sát thương mỗi luồng kiếm khí | 24 | 24 | 24 |
| Nhịp phóng kiếm khí | 0.17 s | 0.12 s | 0.095 s |
| Số luồng kiếm khí mỗi lần | 15 | 20 | 26 |
| Tầm / bề rộng kiếm khí | 4 m / 4 m | 4 m / 4 m | 4 m / 4 m |

- Ghi chú: trong 3 s xoay, một con đứng trong vòng ăn khoảng 3 / 5 / 6 nhịp. Kiếm khí bắt đầu phóng sau 0.3 s, xoay vòng theo 5 hướng cố định.
- **Công thức ghép:** Lốc xoáy (Lv3) + Kiếm khí (Lv3) = **Bão Kiếm**. Bão Kiếm không làm nguyên liệu ghép tiếp.

### Sắc bén (`sharpness`)

- **Loại:** Bị động
- **Mô tả:** Tăng sát thương kiếm và kỹ năng chủ động.
- **Loại sát thương:** —
- **Hồi chiêu:** —
- **Điều kiện xuất hiện:** Luôn có trong thẻ thưởng khi còn ô bị động trống (hoặc đã có và chưa Lv3)

| Chỉ số | Lv1 | Lv2 | Lv3 |
| --- | --- | --- | --- |
| Sát thương kiếm | +8% | +16% | +24% |
| Sát thương skill chủ động | +8% | +16% | +24% |

- **Công thức ghép:** —

### Giáp cứng (`armored`)

- **Loại:** Bị động
- **Mô tả:** Tăng giáp của chỉ huy.
- **Loại sát thương:** —
- **Hồi chiêu:** —
- **Điều kiện xuất hiện:** Luôn có trong thẻ thưởng khi còn ô bị động trống (hoặc đã có và chưa Lv3)

| Chỉ số | Lv1 | Lv2 | Lv3 |
| --- | --- | --- | --- |
| Giáp (giảm sát thương nhận) | 8% | 15% | 22% |

- Ghi chú: nguồn giáp duy nhất hiện có, trần giáp 75%.
- **Công thức ghép:** —

### Hút máu (`lifesteal`)

- **Loại:** Bị động
- **Mô tả:** Hồi máu khi hạ địch bằng kiếm hoặc kỹ năng.
- **Loại sát thương:** —
- **Hồi chiêu:** —
- **Điều kiện xuất hiện:** Luôn có trong thẻ thưởng khi còn ô bị động trống (hoặc đã có và chưa Lv3)

| Chỉ số | Lv1 | Lv2 | Lv3 |
| --- | --- | --- | --- |
| Hồi mỗi quân bị diệt | 1.5% máu tối đa | 2.5% máu tối đa | 3.5% máu tối đa |

- Ghi chú: chỉ tính quân do Chỉ huy diệt bằng kiếm hoặc skill, không tính tháp giết. Frontline vốn không tự hồi máu.
- **Công thức ghép:** —

### Trạm hồi phục (`heal_station`)

- **Loại:** Bị động
- **Mô tả:** Tăng tốc độ hồi máu của chỉ huy tại Trạm hồi phục.
- **Loại sát thương:** —
- **Hồi chiêu:** —
- **Điều kiện xuất hiện:** Chỉ ra sau khi đã xây ít nhất một Trạm hồi phục trong run (trạm bị phá hay bị bán vẫn tính)

| Chỉ số | Lv1 | Lv2 | Lv3 |
| --- | --- | --- | --- |
| Tốc độ hồi thêm | +5 HP/s | +10 HP/s | +15 HP/s |
| Tốc độ hồi tổng (gốc 10 HP/s) | 15 HP/s | 20 HP/s | 25 HP/s |

- Ghi chú: không tăng kho máu của trạm, không tăng tầm hồi, trạm vẫn không tự hồi. Hồi nhanh hơn thì kho cạn nhanh hơn.
- **Công thức ghép:** —

### Thể lực (`vitality`)

- **Loại:** Chỉ số (không chiếm ô, cộng dồn tối đa 3 lần)
- **Mô tả:** Tăng máu tối đa.
- **Loại sát thương:** —
- **Hồi chiêu:** —
- **Điều kiện xuất hiện:** Luôn có trong thẻ thưởng tới khi đủ 3 lần

| Chỉ số | Lần 1 | Lần 2 | Lần 3 |
| --- | --- | --- | --- |
| Máu tối đa Chỉ huy (tổng) | +15 | +30 | +50 |

- Ghi chú: cộng phẳng và hồi ngay đúng lượng vừa tăng.
- **Công thức ghép:** —

### Tinh thông (`mastery`)

- **Loại:** Chỉ số (không chiếm ô, cộng dồn tối đa 3 lần)
- **Mô tả:** Tăng sát thương kỹ năng chủ động.
- **Loại sát thương:** —
- **Hồi chiêu:** —
- **Điều kiện xuất hiện:** Luôn có trong thẻ thưởng tới khi đủ 3 lần

| Chỉ số | Lần 1 | Lần 2 | Lần 3 |
| --- | --- | --- | --- |
| Sát thương skill chủ động (tổng) | +12% | +24% | +36% |

- **Công thức ghép:** —

---

### Bảng tóm tắt

| Kỹ năng | Loại | Loại ST | Hồi chiêu | Lv1 → Lv3 | Điều kiện |
| --- | --- | --- | --- | --- | --- |
| Lốc xoáy | Chủ động | Chém | 6 → 5 s | 30 → 46 ST, bán kính 3 m | Luôn có |
| Kiếm khí | Chủ động | Chém | 5 s | 35 → 50 ST, rộng 3 → 4 m | Luôn có |
| Bom lửa | Chủ động | Nổ | 8 s | 12 → 18 ST/s, vùng 2.5 → 3.5 m, 4 s | Luôn có |
| Bão Kiếm | Chủ động (ghép) | Chém | 8 s | xoay 25 ST mỗi 1 → 0.55 s; 15 → 26 kiếm khí × 24 ST | Ghép Lốc xoáy Lv3 + Kiếm khí Lv3 |
| Sắc bén | Bị động | — | — | +8% → +24% ST kiếm và skill | Luôn có |
| Giáp cứng | Bị động | — | — | Giáp 8% → 22% | Luôn có |
| Hút máu | Bị động | — | — | Hồi 1.5% → 3.5% máu mỗi kill | Luôn có |
| Trạm hồi phục | Bị động | — | — | +5 → +15 HP/s tại trạm | Đã xây Trạm hồi phục |
| Thể lực | Chỉ số | — | — | +15 / +30 / +50 máu tối đa | Luôn có |
| Tinh thông | Chỉ số | — | — | +12% → +36% ST skill | Luôn có |

---

## Sổ tay tiền tệ

Nguồn: SRS v3.0 mục 3.9 (Kinh tế), 3.5.11 (XP), 3.10 (Meta shop), `autoload/game_config.gd`,
`data/config/commander_stats.tres`, `common/fortress_stats.gd`, `data/waves/wave_rewards.tres`,
`data/config/meta_shop/*.tres`.

---

### Vàng

- **Mô tả:** Vàng là thứ giữ cho phòng tuyến đứng vững. Mỗi tòa tháp dựng theo bản vẽ của người lùn đều cần vàng để xây và nâng cấp. Vàng thu được từ chiến trường, và không bao giờ đủ để lo cho mọi thứ cùng lúc.
- **Phạm vi:** Trong run. Bắt đầu mỗi run với 0 vàng (đã có sẵn hai trụ Arrow và Cannon). Hết run thì mất, không mang sang run sau, không quy đổi.
- **Kiếm từ đâu:**
  - Diệt quân: vàng theo loại quân × hệ số wave. **Chỉ huy kết liễu** (đòn kiếm, skill, hiệu ứng vũ khí, vùng cháy) được đủ 100%; tháp, Rào chắn hay nguồn khác kết liễu chỉ được 35%. Quân tự nổ hay bị dọn không cho vàng.
  - Diệt boss: 100 × hệ số wave, luôn đủ 100% dù ai kết liễu (kể cả khi boss đã Cuồng nộ).
  - Hazard Trial: vàng từng quân nhân hệ số thưởng của wave (x2 đến x5).
  - Bán công trình: hoàn 90% tổng đã đầu tư (tới 95% với mục Hoàn vốn). Thu hồi trong 30 s đầu: hoàn 100%.
- **Công dụng:** Xây, nâng cấp công trình, ngay trong trận.
- **Mẹo:**
  - Vàng cộng vào ví **ngay khi quân chết**; số nổi có kiểu riêng khi Chỉ huy là người kết liễu.
  - Ra đòn cuối bằng tay để nhận gần gấp ba vàng so với để tháp giết.
  - Không còn thưởng vàng theo tốc độ dọn wave.
  - Meta "Tay buôn giỏi" cộng % vàng từ quân và boss, nhưng không áp lên tiền bán hay Thu hồi.

### Mithril

- **Mô tả:** Mithril là khoáng thạch quý hiếm rơi ra từ xác quân địch. Khác với vàng dùng cho tháp canh, Mithril dùng để sửa Thành và sửa những thanh huyền kiếm đã mòn; mỗi viên chỉ tiêu được vào một việc.
- **Phạm vi:** Trong run. Bắt đầu mỗi run với 0 Mithril. Hết run thì mất, không mang sang run sau, không quy đổi thành Danh vọng, không mua được bằng vàng hay Danh vọng.
- **Kiếm từ đâu** (cộng thẳng vào kho, không cần nhặt):
  - Boss trên map: luôn rơi **5 Mithril** (kể cả sau Cuồng nộ).
  - Quân thường: mỗi con bị diệt có **1%** (Lính bộ, Cung thủ) hoặc **2%** (loại khác) rơi 1 Mithril, ai kết liễu cũng được. Quân tự nổ hay bị dọn không rơi.
  - Hazard Trial: tỉ lệ rơi của quân thường nhân hệ số thưởng của wave (x2 đến x5). Boss trong phòng không rơi Mithril.
  - Ước tính: quân thường cho khoảng 8 Mithril mỗi run, 6 boss cho 30, chưa tính Hazard Trial.
- **Công dụng:**
  - **Sửa Thành** (phím R hoặc nút Sửa thành trong bảng Thành): tốn 1 Mithril và 1 lượt sửa, hồi **20% máu tối đa** của Thành, hồi chiêu 60 s. Chỉ chạy khi đủ ba điều kiện: còn lượt sửa (và hết hồi chiêu), có Mithril, Chỉ huy ở **gần Thành** (vị trí chỉ huy luôn tính là gần; ở Tiền tuyến phải đứng trong vùng 5 m trước cổng). Làm được ngay trong trận, ở cả hai chế độ.
  - **Sửa vũ khí** (trong bảng vũ khí): 1 Mithril được +10 độ bền.
  - Không dùng để sửa tháp hay Trạm hồi phục.
- **Mẹo:**
  - Thành thiếu ít hơn 20% máu vẫn sửa được và vẫn tốn đủ lượt, Mithril; Thành đầy máu thì không sửa được và không mất gì.
  - Mỗi run có 3 lượt sửa (tối đa 3), hạ boss trên map được thêm 1 lượt.
  - Nâng cấp **Thành kiên cố** ở Cửa hàng tăng máu tối đa của Thành, nên lượng máu hồi mỗi lần sửa cũng tăng theo (từ 200 HP gốc lên tối đa 250 HP ở cấp 5).
  - Phải chọn giữa giữ Thành và giữ huyền kiếm: Mithril không đủ cho cả hai.

### Uy tín

- **Mô tả:** Uy tín là những gì người ta ghi nhận về chỉ huy qua từng trận: bao nhiêu quân địch đã ngã xuống, bao nhiêu đợt tấn công đã bị đẩy lùi. Khi lượt chơi kết thúc, uy tín được quy đổi thành Danh vọng.
- **Phạm vi:** Trong run, chờ quy đổi khi run kết thúc.
- **Kiếm từ đâu:**
  - Diệt quân: cố định theo loại (Lính bộ 1, Cung thủ 2, Kỵ binh 2, Xạ thủ 2, Lính cảm tử 2, Sát thủ 3, Đội trưởng cảm tử 4, Xác sống 4, Lực sĩ 5, Hiệp sĩ 6).
  - Diệt boss: 15 (kể cả khi boss đã Cuồng nộ).
  - Hoàn thành wave: 2 + (số wave / 5, làm tròn xuống), chỉ nhận khi dọn sạch map trước lúc wave sau ra (lúc vào giai đoạn Chuẩn bị). Wave chồng lên nhau mà không sạch map thì không có khoản này.
  - Không có uy tín từ Hazard Trial, bán, Thu hồi, sửa Thành hay sửa vũ khí.
- **Công dụng:** Quy đổi thành Danh vọng khi run kết thúc (30%).
- **Mẹo:**
  - Uy tín từ quân và boss cộng ngay khi chúng chết, không phụ thuộc ai kết liễu.
  - Lính cảm tử tự nổ thì không cho uy tín, phải giết nó trước khi nổ.
  - Thắng ở wave 30 không thưởng thêm uy tín.

### Danh vọng

- **Mô tả:** Danh vọng là tiếng tăm chỉ huy để lại sau mỗi lần cầm kiếm ra trận. Nó không mất đi khi lượt chơi kết thúc, mà được giữ lại để đổi lấy những nâng cấp lâu dài ở Cửa hàng.
- **Phạm vi:** Vĩnh viễn, lưu trong hồ sơ, không có trần.
- **Kiếm từ đâu:** Quy đổi từ Uy tín khi run kết thúc (thua, bỏ cuộc hay sống sót đều như nhau):
  `Danh vọng = Uy tín × 30%`, làm tròn xuống.
- **Công dụng:** Mua nâng cấp ở Cửa hàng.
- **Mẹo:**
  - Bỏ cuộc giữa chừng vẫn quy đổi như thua, không thiệt.
  - Ước tính cũ (qua 5 wave khoảng 23, 10 wave khoảng 65, 20 wave khoảng 217 danh vọng) chỉ còn để tham khảo: uy tín hoàn thành wave giờ phụ thuộc việc bạn có dọn sạch map trước wave sau hay không.
  - Món rẻ nhất (30-40) mua được sau 1-2 run.

### XP

- **Mô tả:** Kinh nghiệm chỉ huy tích lũy qua từng trận đánh trong một lượt chơi. Mỗi lần lên cấp, chỉ huy khỏe hơn và học thêm được một kỹ năng mới. XP không phải tiền tệ, không mua bán được.
- **Phạm vi:** Trong run. Bắt đầu ở cấp 0, hết run thì mất.
- **Kiếm từ đâu:**
  - Diệt quân và boss (boss 30 XP). Mỗi loại quân có XP riêng, wave 1-30 nhân thêm hệ số theo wave.
  - Chỉ huy tự giết, hoặc tháp giết quân từng bị Chỉ huy đánh trúng: 125% XP.
  - Tháp tự giết quân chưa bị Chỉ huy đụng: 40% XP.
  - Hazard Trial: XP 125% nhân hệ số thưởng của wave (x2 đến x5), cộng ngay khi từng quân chết.
  - XP cộng ngay khi quân chết, không chờ hết wave.
- **Công dụng:**
  - Lên cấp Chỉ huy: XP cần cho cấp n là 5 + 4 × (n − 1) (cấp 1 cần 5, cấp 2 cần 9, ...).
  - Mỗi cấp cho 1 lượt chọn thẻ kỹ năng (3 chọn 1), hiện ở đáy màn hình, chọn lúc nào cũng được.
  - Cấp cao tăng máu và sát thương Chỉ huy, và mở giới hạn nâng cấp tháp.
  - Trần cấp mặc định 30, mua thêm ở Cửa hàng.
- **Mẹo:**
  - Đánh trúng quân một phát trước khi tháp kết liễu là đủ ăn 125% XP (nhưng vàng vẫn chỉ 35% nếu tháp ra đòn cuối).
  - Đạt trần thì XP dư bị bỏ.

### Cửa hàng

- **Mô tả:** Cửa hàng ở menu chính, nơi chỉ huy đổi Danh vọng lấy những nâng cấp vĩnh viễn. Mọi thứ mua ở đây có hiệu lực từ lượt chơi kế tiếp.
- **Phạm vi:** Vĩnh viễn, áp từ run kế tiếp.
- **Kiếm từ đâu:** Trả bằng Danh vọng.
- **Công dụng:**

| Món | Hiệu ứng mỗi cấp | Số cấp | Giá từng cấp (danh vọng) |
| --- | --- | --- | --- |
| Thành kiên cố | +5% máu tối đa của Thành | 5 | 40, 70, 110, 160, 230 |
| Tay buôn giỏi | +4% vàng từ quân và boss | 4 | 60, 100, 160, 240 |
| Thể chất chỉ huy | +10 máu tối đa của Chỉ huy | 3 | 40, 80, 140 |
| Sửa chữa hiệu quả | Mỗi lần sửa Thành hồi thêm 3% máu Thành (gốc 20%) | 3 | 50, 90, 150 |
| Trần cấp chỉ huy | +1 cấp trần Chỉ huy (gốc 30) | Không giới hạn | 80, rồi mỗi lần +40 |
| Hoàn vốn | +1% tỉ lệ hoàn khi Bán công trình (90% lên tối đa 95%) | 5 | 30, 50, 70, 100, 140 |

- **Mẹo:**
  - "Sửa chữa hiệu quả" chỉ tăng lượng hồi; vẫn tối đa 3 lượt sửa mỗi run, mỗi lần vẫn tốn 1 Mithril và hồi chiêu 60 s không đổi.
  - "Hoàn vốn" không ảnh hưởng Thu hồi (luôn 100%) và dọn đổ nát (miễn phí).

---

## Hướng dẫn chơi

Khung theo màn Bách khoa toàn thư: mỗi mục gồm một hoặc nhiều trang, mỗi trang có ô **Minh họa** ở trên và đoạn **Mô tả** ở dưới.

---

### Mục tiêu

- **Minh họa:** —
- **Mô tả:**

  Quân đoàn Ác mộng sẽ kéo tới theo từng đợt, từ ba lối vào của chiến trường, để đánh vào Thành. Nhiệm vụ của bạn là bảo vệ Thành.

  Cách bảo vệ Thành tốt nhất là tiêu diệt kẻ địch trước khi chúng tới được cổng: cầm kiếm xông ra tiền tuyến và dựng tháp dọc đường đi.

  Lượt chơi kết thúc khi máu Thành về 0, hoặc khi chỉ huy ngã xuống lúc đang ở tiền tuyến.

  Hạ boss đợt 30 là chiến thắng: mọi quân còn lại trên chiến trường gục theo. Sau đó bạn có thể chơi tiếp không giới hạn, xem mình còn giữ được bao lâu.

---

### Vòng một đợt

#### Trang 1: Đồng hồ đợt

- **Minh họa:** —
- **Mô tả:**

  Trận đánh chạy liền mạch, không có màn dừng giữa các đợt. Vào trận có 30 giây đếm ngược để đặt trụ đầu tiên trước khi đợt 1 kéo tới.

  Mỗi đợt có một đồng hồ chạy ngầm (thời gian ra quân của đợt cộng 30 giây). Hết giờ thì đợt sau kéo tới, dù quân đợt trước vẫn còn trên chiến trường. Năm giây cuối, số đợt trên HUD nháy để báo.

  Sau 30 giây kể từ khi đợt bắt đầu, nút hai thanh kiếm chéo cạnh số đợt hiện ra: bấm để gọi đợt sau tới ngay. Gọi sớm không có thưởng.

  Quân của đợt cũ còn sống khi đợt mới tới sẽ có viền: vàng (cũ một đợt), cam (hai đợt), đỏ (ba đợt trở lên). Dùng các nút tốc độ trên HUD để tua x1, x2 hoặc x3.

#### Trang 2: Chuẩn bị

- **Minh họa:** —
- **Mô tả:**

  Dọn sạch chiến trường trước khi đồng hồ hết giờ thì phần thời gian còn lại là giai đoạn Chuẩn bị, dù chỉ còn một giây.

  Vào Chuẩn bị bạn nhận thưởng: chỉ huy hồi 10% máu, mọi tháp hồi 35% máu (trừ Trạm hồi phục), và uy tín hoàn thành đợt. Đợt tiếp theo tới khi hết giờ hoặc khi bạn bấm nút gọi đợt.

  Xây, nâng cấp, bán, sửa Thành, đổi vũ khí đều làm được lúc nào cũng được, không cần chờ Chuẩn bị.

  Vàng, uy tín, XP và Mithril từ quân cộng ngay khi quân chết, không có bảng tổng kết cuối đợt.

#### Trang 3: Chọn thưởng

- **Minh họa:** —
- **Mô tả:**

  Mỗi lần chỉ huy lên cấp, ba lá bài nhô lên ở giữa đáy màn hình: chọn 1 trong 3 thẻ kỹ năng bằng chuột. Trận vẫn chạy trong lúc bạn chọn.

  Chọn lại thẻ đã có thì kỹ năng đó lên cấp, tối đa Lv3. Chỉ huy có 3 ô kỹ năng chủ động và 1 ô kỹ năng bị động.

  Không có nút Bỏ qua: lượt chờ giữ tới khi bạn chọn, kể cả qua nhiều đợt. Lên nhiều cấp liền thì chọn lần lượt từng bộ bài.

  Xem lại kỹ năng đang giữ ở tab Kỹ năng của bảng Nhân vật (phím V).

#### Trang 4: Bộ bài đợt

- **Minh họa:** —
- **Mô tả:**

  Khi một đợt bắt đầu, các thẻ loại quân của đợt đó lật ra rồi vào xấp bài trên HUD, kèm số quân còn sống. Thẻ có biểu tượng đặc tính (tàng hình, tự nổ, bất tử một lần, hồi sinh, ủi thẳng).

  Trước đợt boss một đợt, biểu tượng cạnh số đợt đổi thành đầu lâu đỏ.

  Lối spawn của đợt sắp tới được đánh dấu trên chiến trường. Đợt 1-3 và mọi đợt boss chỉ ra từ lối chính.

---

### Hai chế độ chỉ huy

#### Trang 1: Tiền tuyến

- **Minh họa:** —
- **Mô tả:**

  Ở Tiền tuyến, chỉ huy cầm kiếm trực tiếp ra trận: di chuyển, chém, lướt né, dùng kỹ năng chủ động.

  Có mặt ở tiền tuyến cũng giúp cả phòng tuyến: tháp trong vòng 12 m quanh chỉ huy gây thêm 20% sát thương.

  Chỉ huy tự tay kết liễu quân thì nhận đủ vàng; tháp kết liễu chỉ được 35%. Quân từng bị chỉ huy đánh trúng vẫn cho đủ 125% XP dù tháp kết liễu.

  Ở tiền tuyến, xây và nâng cấp bằng cách chạy tới ô rồi giữ G để mở vòng chọn.

  Đổi lại, chỉ huy có thể bị đánh. Máu về 0 ở tiền tuyến là thua. Khi máu thấp, đứng yên trong tầm Trạm hồi phục và giữ E để hồi máu.

#### Trang 2: Chỉ huy

- **Minh họa:** —
- **Mô tả:**

  Bấm Tab để lui về vị trí chỉ huy trên tường thành. Ở đây chỉ huy không thể bị tấn công.

  Từ trên cao, bạn quan sát chiến trường, bấm thẳng vào tháp hoặc ô để xây, nâng cấp, bán và đổi mục tiêu ưu tiên, và dùng Sửa thành (R).

  Sửa thành hồi 20% máu Thành, tốn 1 Mithril và 1 lượt; có 3 lượt cho cả lượt chơi, hồi chiêu 60 giây, hạ boss được thêm 1 lượt. Ở vị trí chỉ huy luôn tính là gần Thành; ở tiền tuyến phải đứng trước cổng mới sửa được.

  Cái giá: chỉ huy không đánh, không dùng kỹ năng, tháp mất phần sát thương cộng thêm, mọi quân chết chỉ cho 35% vàng và quân do tháp tự hạ chỉ cho 40% XP.

---

### Xây dựng

- **Minh họa:** —
- **Mô tả:**

  Mọi công trình xây, nâng cấp, bán được ngay trong trận, lúc nào cũng được. Mỗi lượt chơi bắt đầu với 0 vàng và hai tháp có sẵn: một Tháp cung và một Tháp pháo (chỉ bán được từ đợt 3).

  Có 4 ô trên tường thành và tối đa 3 công trình trên mặt đất. Công trình trên mặt đất không được chặn kín đường đi của quân địch, và không xây được khi có quân địch đứng sát ô.

  Ở vị trí chỉ huy: bấm vào tháp hoặc ô để mở bảng bên phải, U để nâng cấp, Delete để bán. Ở tiền tuyến: chạy tới ô rồi giữ G để mở vòng chọn Xây, Nâng cấp, Bán, Thu hồi. Giữ Shift để xem tầm bắn của mọi tháp.

  Bán được hoàn 90% số vàng đã bỏ ra. Đặt nhầm thì Thu hồi trong 30 giây đầu, khi tháp chưa bắn phát nào, được hoàn đủ 100%. Bán và Thu hồi đều qua hộp xác nhận, trận vẫn chạy và không hoàn tác.

  Tháp lên tới cấp 36 và đổi hình dạng ở cấp 13 và 25. Muốn vượt hai mốc này, chỉ huy cần đạt cấp 4 và cấp 8.

  Tháp bị phá sẽ thành đống đổ nát. Bạn có thể xây lại đúng cấp cũ ngay, hoặc dọn đổ nát miễn phí để lấy lại chỗ.

---

### Hazard Trial

- **Minh họa:** —
- **Mô tả:**

  Hazard Trial là phòng thử thách sau cánh cổng đứng gần Thành. Cổng luôn mở: mỗi đợt được vào một lần, lúc nào trong đợt cũng được (trừ lúc đếm ngược trước đợt 1), khi chỉ huy đang ở Tiền tuyến. Tới gần cổng và bấm E để vào.

  Mỗi đợt có một hệ số thưởng ngẫu nhiên từ x2 đến x5, ghi trên bảng nổi ở cổng. Hệ số càng cao, nhóm quân càng đông (5 đến 10 con, lấy từ chính đợt đang chạy), máu và sát thương của chúng càng cao, nhưng thưởng cũng nhân lên tương ứng. Đợt boss thì trong phòng có cả boss.

  Mỗi quân bị diệt trong phòng cộng ngay vàng và XP nhân hệ số, và có cơ hội rơi Mithril cao hơn bên ngoài. Boss trong phòng không rơi Mithril hay vũ khí.

  Trận chính vẫn chạy trong lúc bạn ở trong phòng: quân vẫn tới, tháp tự giữ Thành. Thành bị đánh thì có thông báo; Thành vỡ thì vẫn thua.

  Chỉ huy vào phòng với một bản sao chỉ số. Phòng kết thúc khi dọn hết nhóm quân, khi bấm nút rời, hoặc khi bản sao ngã xuống; ngã trong phòng không thua lượt chơi. Ra khỏi phòng với bất kỳ lý do nào, chỉ huy bên ngoài mất 30% tổng sát thương bản sao đã nhận (không bao giờ về 0).

---

### Boss và Cuồng nộ

#### Trang 1: Giáp

- **Minh họa:** —
- **Mô tả:**

  Cứ 5 đợt lại có một boss. Boss ra giữa đợt, sau khi một nửa quân hộ tống đã tới; lúc đó tên boss lướt qua màn hình và cả trận dừng 2 giây. Boss còn sống thì đợt sau không tới.

  Boss có hai thanh máu: lớp giáp bên ngoài và phần lõi bên trong.

  Mỗi boss kháng một loại sát thương, biểu tượng có vòng đỏ dưới thanh máu boss cho biết loại đó. Khi còn giáp, loại bị kháng mất phần lớn sát thương; hết giáp thì chỉ mất một phần nhỏ. Không boss nào miễn nhiễm. Sát thương của tháp không có loại nên luôn gây đủ.

  Bulwark kháng Phép. Skeletal Centipede kháng Vật lý. Đổi kiếm và kỹ năng theo boss để phá giáp nhanh hơn.

#### Trang 2: Choáng

- **Minh họa:** —
- **Mô tả:**

  Khi lớp giáp vỡ, boss bị choáng 2.5 giây: đứng yên, không tấn công.

  Trong lúc choáng, loại bị kháng chỉ còn mất 20% sát thương.

  Đây là lúc dồn hết kỹ năng chủ động.

#### Trang 3: Lõi

- **Minh họa:** —
- **Mô tả:**

  Hết choáng, lõi boss phát sáng. Boss di chuyển nhanh hơn và đánh dồn dập hơn.

  Ở pha này loại bị kháng chỉ còn mất 20% sát thương.

  Các đòn lớn của boss đều có dấu hiệu báo trước. Lướt né (Space) tránh được mọi đòn.

#### Trang 4: Cuồng nộ

- **Minh họa:** —
- **Mô tả:**

  Mỗi trận boss có một đồng hồ chạy ngầm, khoảng 90 giây cho boss đầu tiên. Trước khi hết giờ 30 giây sẽ có cảnh báo.

  Hết giờ mà boss còn sống, boss Cuồng nộ: nhanh hơn 30%, đánh nhanh hơn 30% và mạnh hơn 50% tới khi chết.

  Hạ boss đã Cuồng nộ vẫn qua được đợt và nhận đủ vàng, uy tín từ boss.

  Hạ boss nhận ngay 5 Mithril và thêm 1 lượt Sửa thành. Boss ở đợt 5 đến 25 còn rơi một thanh kiếm mới, chỉ huy tự cầm lên ngay.

  Hạ xong boss, dọn sạch chiến trường thì có 30 giây Chuẩn bị trước đợt sau.

---

### Thời tiết và thẻ nguyền rủa

#### Trang 1: Thời tiết

- **Minh họa:** —
- **Mô tả:**

  Từ đợt 6, cứ 5 đợt chiến trường đổi thời tiết một lần (đợt 6, 11, 16, 21, 26...), chọn ngẫu nhiên và không lặp kiểu vừa có. Biểu tượng thời tiết trên HUD cho biết chỉ số đang áp.

  Mưa: thời gian thiêu đốt của Xích Tiêu Kiếm giảm một nửa. Sương mù: tầm bắn mọi tháp giảm 15%. Bão cát: tầm Tháp cung giảm 10%, quân địch chậm đi 10%. Trăng máu: quân địch mạnh hơn và nhanh hơn 10%.

  Thời tiết áp lên mọi quân trên chiến trường kể cả boss, nhưng không có trong Hazard Trial.

#### Trang 2: Thẻ nguyền rủa

- **Minh họa:** —
- **Mô tả:**

  Từ đợt 21, mỗi đợt thường có 10% khả năng mang một thẻ nguyền rủa. Thẻ lật ra sau cùng trong bộ bài đợt, và quân mang thẻ có hào quang dưới chân.

  Linh hoạt: quân của đợt đó chạy nhanh hơn 25%. Bền bỉ: chúng nhận ít hơn 20% sát thương từ tháp và 10% từ chỉ huy.

  Thẻ chỉ áp lên quân của đúng đợt đó, không bao giờ áp lên boss và đợt boss.

#### Trang 3: Hiệu ứng trạng thái

- **Minh họa:** —
- **Mô tả:**

  Làm chậm: đứng trong vũng độc của Skeletal Centipede, chỉ huy chậm đi 40%, kéo dài tối đa 3 giây sau khi rời vũng.

  Choáng: cú nện chùy của Bulwark có thể làm chỉ huy choáng tối đa 1.5 giây; hết choáng thì miễn choáng 3 giây.

  Chậm bắn: Xạ thủ bắn trúng tháp thì tháp đó bắn chậm 30% trong 5 giây.

  Biểu tượng hiệu ứng của chỉ huy hiện trên HUD kèm đồng hồ quét. Lướt né, hồi máu ở trạm hay đổi vũ khí không xóa hiệu ứng.

---

### Loại sát thương

#### Trang 1: Vật lý

- **Minh họa:** —
- **Mô tả:**

  Vật lý là sát thương của Kiếm thường, Nộ Kiếm, các kỹ năng Kiếm khí, Toàn Phong Trảm, Thiên Đao Giáng, Toàn Phong Bạo, Tam Liên Đột, Kiếm Vũ, và đòn đánh của quân địch.

  Skeletal Centipede kháng Vật lý.

#### Trang 2: Phép

- **Minh họa:** —
- **Mô tả:**

  Phép là sát thương của Hàn Sương Kiếm, Lôi Kiếm, Xích Tiêu Kiếm, Truy Phong Kiếm và các kỹ năng Bom lửa, Lốc Hút, Trọng Lực Cầu, Chấn Địa.

  Bulwark kháng Phép.

  Sát thương của tháp không thuộc loại nào, nên không bị kháng.

---

### Bảng phím

#### Trang 1: Lối chơi

- **Minh họa:** —
- **Mô tả:**

  Tab: đổi giữa Tiền tuyến và vị trí chỉ huy.

  Nút hai thanh kiếm chéo cạnh số đợt: gọi đợt sau tới ngay.

  Các nút tốc độ trên HUD: tua x1, x2, x3.

  E: vào Hazard Trial khi đứng gần cổng (ở Tiền tuyến, mỗi đợt một lần).

  Chuột trái vào lá bài ở đáy màn hình: chọn thẻ thưởng.

  Esc: đóng bảng đang mở, hoặc tạm dừng.

#### Trang 2: Camera

- **Minh họa:** —
- **Mô tả:**

  W A S D: dịch camera khi ở vị trí chỉ huy.

  C: đưa camera về giữa (ở vị trí chỉ huy).

  T: bật tắt góc nhìn thứ ba.

  Ở góc nhìn thứ ba và trong Hazard Trial: di chuột để xoay, cuộn chuột để zoom, giữ Alt để hiện con trỏ.

#### Trang 3: Nhân vật

- **Minh họa:** —
- **Mô tả:**

  W A S D: di chuyển.

  Chuột trái: đánh thường.

  Space: lướt né.

  Q: Battle Cry.

  1, 2, 3: kỹ năng chủ động.

  F: đổi sang vũ khí kế tiếp. Giữ F: mở vòng chọn vũ khí.

  Giữ E: hồi máu khi đứng trong tầm Trạm hồi phục.

#### Trang 4: Công trình

- **Minh họa:** —
- **Mô tả:**

  Giữ G: mở vòng chọn Xây, Nâng cấp, Bán, Thu hồi tại ô gần nhất (ở Tiền tuyến).

  Chuột trái vào tháp hoặc ô: mở bảng xây, bảng tháp (ở vị trí chỉ huy).

  U: nâng cấp tháp đang chọn (ở vị trí chỉ huy).

  Delete: bán tháp đang chọn (ở vị trí chỉ huy).

  Giữ Shift: hiện tầm bắn của mọi tháp.

  R: Sửa thành (cả hai chế độ, cần còn lượt, có Mithril và ở gần Thành).

  Chuột phải: hủy, bỏ chọn.

#### Trang 5: Khác

- **Minh họa:** —
- **Mô tả:**

  V: mở hoặc đóng bảng Chỉ huy.

  Esc: đóng bảng, hoặc tạm dừng.

  F1: ẩn hoặc hiện HUD.
