# Thời tiết sân đấu

## Tóm tắt
Tài liệu thiết kế phần hình ảnh và âm thanh của thời tiết. Chỉ số gameplay của từng kiểu (tầm, tốc...) nằm ở phần modifier wave của Mạnh, không ở đây.

## Nội dung chính
- Mỗi kiểu thời tiết nhìn và nghe khác hẳn nhau, người chơi nhận ra ngay mà không cần đọc HUD.
- Cách làm (texture overlay chạy trước camera, hạt, fog...) do người làm tự chọn; yêu cầu là kết quả nhìn thấy và hiệu năng.
- Fog chuyển từ modifier wave sang thời tiết.
- Thời tiết đổi khi wave thường ngay sau wave boss bắt đầu (wave 6, 11, 16…).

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

## Phần người khác
- Chỉ số của từng kiểu qua modifier (Mạnh).
- Icon thời tiết trên HUD theo bố cục mới (Mạnh); lá thời tiết trong bộ bài đợt quái (Kim, xem `wave-card-deck`).

## Xong khi
Mỗi kiểu nhìn là nhận ra; quân và tower vẫn nhìn rõ; giữ từ 50 fps trở lên; vào Hazard Trial thì thời tiết tắt; bản web hiện đúng.

## Ảnh hưởng SRS
Thêm mục thời tiết; bỏ Fog khỏi bảng modifier 3.7.5; thêm màu vào `art/palette.md` và nguồn âm vào CREDITS.

## Cần chốt
- Có 4 hay 6 kiểu (roadmap ghi "6 kiểu, 5 wave" nhưng mô tả mới có 4).

## Credit
Âm thanh mới (mưa, gió, chuông) nếu lấy từ nguồn CC BY thì phải ghi vào `audio/CREDITS.md` và màn Credits.
