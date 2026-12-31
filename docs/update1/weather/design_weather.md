# Thời tiết sân đấu

## Tóm tắt
Tài liệu thiết kế thời tiết: hình ảnh, âm thanh và chỉ số gameplay của từng kiểu.

## Nội dung chính
- Mỗi kiểu thời tiết nhìn và nghe khác hẳn nhau, người chơi nhận ra ngay mà không cần đọc HUD.
- Cách làm (texture overlay chạy trước camera, hạt, fog...) do người làm tự chọn; yêu cầu là kết quả nhìn thấy và hiệu năng.
- Fog chuyển từ modifier wave sang thời tiết.
- Thời tiết đổi khi wave thường ngay sau wave boss bắt đầu (wave 6, 11, 16…). Có 4 kiểu; wave 1 tới 5 không có thời tiết. Kiểu mới chọn ngẫu nhiên, không trùng kiểu vừa có, bằng RNG seed theo `hash(run_seed, "weather", wave_index)`; vẫn đổi ở wave 6, 11, 16…, kể cả chế độ vô tận. Không có thứ tự cố định.
- Mỗi kiểu có một chỉ số gameplay nhẹ (chốt 03/12), bảng ở mục Chỉ số gameplay.

## Yêu cầu chung
- Đổi thời tiết chuyển dần, không giật cảnh.
- Tắt trong Hazard Trial. Map chính vẫn giữ thời tiết khi Commander đang ở Hazard (trận chính vẫn chạy).
- Chạy mượt, không giật lag: bật thời tiết vẫn giữ từ 50 fps trở lên trên máy nhóm, cả bản PC lẫn bản web.

## Từng kiểu (đề xuất)
| Kiểu | Cảm giác cần có | Âm |
|---|---|---|
| Mưa | Mưa rơi xiên, cảnh tối và ướt, ánh sáng xanh xám `#7D8A99` | Mưa lặp, sấm xa ngẫu nhiên |
| Sương mù | Vật ở xa mờ dần, sương trôi sát đất, ánh sáng trắng sữa `#C9CED1` | Gió nhẹ, im ắng |
| Bão cát | Bụi bay ngang, cảnh vàng nâu `#B8925A`, mặt trời mờ | Gió rít mạnh |
| Trăng máu | Trời tối, đèn đỏ `#9E2B2B`, trăng to trên panorama | Chuông ngân chậm |

Đỏ trăng máu là màu nền; telegraph vẫn phải nổi hơn (palette: đỏ cảnh báo chỉ dùng cho nguy hiểm).

## Chỉ số gameplay (chốt 03/12)
| Kiểu | Chỉ số |
|---|---|
| Mưa | Tổng sát thương Burn của Xích Tiêu Kiếm giảm một nửa (thời gian cháy làm tròn lên giây chẵn) |
| Sương mù | Không đổi chỉ số; ẩn quân thường ở xa |
| Bão cát | Tốc độ đi của quân địch giảm 10% |
| Trăng máu | Quân địch đi nhanh hơn 25%, đánh mạnh hơn 10% |

## Hiểm họa

Số liệu nằm trong `data/weather/*.tres`; sét và lốc chỉ chạy khi đang đánh, không có trong Hazard Trial.

- **Mưa, sét:** vòng đỏ báo trước, trúng thì chỉ huy mất 25% máu tối đa và choáng; quân thường mất một lượng cố định nhỏ hơn và choáng; boss không choáng; trụ và thành không bị.
- **Bão cát, lốc:** lốc hút chỉ huy; bị giữ quá lâu thì mù. Chạy ngang hướng lốc hoặc lướt để thoát.
- **Sương:** quân thường ngoài vùng quang quanh chỉ huy bị ẩn; trụ vẫn bắn được.
- **Trăng máu:** quân có khói đỏ sẫm bao quanh.

- Chỉ số chỉ áp trên map chính, áp cho mọi quân trên map kể cả boss, và đổi cùng lúc với hình. Trong Hazard Trial không có thời tiết nên không có chỉ số thời tiết.
- Hệ số thời tiết nhân với các hệ số khác (Frost, thẻ nguyền rủa Linh hoạt, cấp trụ), không thay thế chúng.
- Số liệu đặt trong một Resource `.tres` cho từng kiểu thời tiết trong `data/`, không ghi trong script.

## Phần người khác
- Tầm bắn trụ và tốc độ, sát thương của quân đọc hệ số thời tiết: chủ module tower, enemy và vũ khí (Burn).
- Icon thời tiết trên HUD theo bố cục mới; lá thời tiết trong bộ bài wave (xem `wave-card-deck`).

## Xong khi
Mỗi kiểu nhìn là nhận ra; quân và tower vẫn nhìn rõ; giữ từ 50 fps trở lên; vào Hazard Trial thì thời tiết tắt; bản web hiện đúng. Runner kiểm mỗi kiểu áp đúng chỉ số trong bảng, hết kiểu thì chỉ số trả về như cũ, và trong Hazard không có chỉ số thời tiết.

## Ảnh hưởng SRS
Thêm mục thời tiết gồm cả chỉ số; bỏ Fog khỏi bảng modifier 3.7.5; thêm màu vào `art/palette.md` và nguồn âm vào CREDITS.

## Cần chốt
Không còn mục nào.

## Credit
Âm thanh mới (mưa, gió, chuông) nếu lấy từ nguồn CC BY thì phải ghi vào `audio/CREDITS.md` và màn Credits.
