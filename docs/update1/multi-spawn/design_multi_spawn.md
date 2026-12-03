# Nhiều điểm spawn trên map arena

## Tóm tắt
Tài liệu thiết kế cho việc thêm lối sinh quái trên map arena. Người làm map viết tài liệu này; người làm logic sinh quái theo đúng các quy ước ở mục "Quy ước cho logic". Vị trí vùng spawn theo mục Bố cục.

## Nội dung chính
- Map arena có 3 lối sinh quái: lối chính hiện tại (vùng trước hang) và 2 lối mới ở hai bên bờ sông. Concept của lối (hang, miệng mộ, vòng triệu hồi, cổng...) không cố định trong tài liệu này: người dựng map tự quyết (ghi chú ở mục Phần map).
- Mỗi wave thường chọn một lối; boss và hộ tống wave boss chỉ ra ở lối chính (đã chốt). Boss ra giữa wave, ngay sau khi hộ tống thứ ceil(N/2) đã ra (N là số hộ tống, không tính boss).
- Mỗi lối có dấu hiệu báo trước khi tới lượt wave đó, nhìn map là biết hướng quái; hình thức do người dựng map quyết.

## Hiện tại
- Arena có một `SpawnZone` (box 8 × 4 × 10 m, tâm x 37.5, z -0.75) trước hang `EnemyCave` (miệng hang x ≈ 42.6); `BossSpawnPoint` ở x 34.5.
- `systems/wave/wave_manager.gd` chỉ lấy `get_first_node_in_group(&"spawn_zone")`, tức chỉ đọc một vùng.
- Navmesh arena nằm giữa hai bờ sông (|z| ≤ 24.25), từ cổng (x -18.75) tới miệng hang (x 47).

## Bố cục (chốt 03/12, chỉnh sau bằng wave bot)
| Lối | Tâm vùng spawn | Kích thước | Ghi chú |
|---|---|---|---|
| `SpawnMain` | x 37.5, z -0.75 (giữ nguyên) | 8 × 10 m | Lối chính; boss chỉ ra lối này |
| `SpawnNorth` | x 24, z -18 | 8 × 6 m | Lối mới sát bờ sông Bắc |
| `SpawnSouth` | x 24, z 18 | 8 × 6 m | Lối mới sát bờ sông Nam |

Lối phụ gần cổng hơn lối chính (khoảng 43 m so với 55 m) vì quái phải đi chéo về lane giữa. Con số cuối cùng chỉnh sau khi chạy thử wave bot.

## Quy ước cho logic
- Mọi vùng spawn là `Area3D` có `CollisionShape3D` dạng box, nằm trong group `spawn_zone`, giống vùng hiện có.
- Lối chính có thêm group `spawn_zone_main`. Boss và hộ tống wave boss chỉ sinh ở vùng này; `BossSpawnPoint` giữ nguyên.
- Thành phần, lối spawn và việc có thẻ nguyền rủa của wave w + 1 được chốt cùng lúc khi wave w bắt đầu spawn (wave 1 chốt khi vào trận), bằng RNG của wave; thẻ nguyền rủa chỉ lật khi wave đó bắt đầu.
- Mỗi wave thường chọn một vùng theo RNG của wave. Wave 1-3 chỉ dùng lối chính để phần hướng dẫn không rối (chốt 03/12).
- Map bảo đảm từ mọi vùng có đường navmesh tới cổng; logic không cần tự kiểm tra.

## Phần map
- **Ghi chú cho chủ art:** concept lối sinh quái ở ngoài map (hang, miệng mộ) của bản đề xuất cũ đã bỏ. Khi dựng map, người làm art tự quyết concept cho cả ba lối, ví dụ vòng triệu hồi dưới đất, cổng.
- Dấu hiệu báo trước của lối bật lên cho lối của wave tới trong lúc đồng hồ wave hiện tại đang chạy (kể cả lúc PREP, kể cả PREP 30 s sau boss) và tắt khi wave đó sinh xong quái; hình thức theo concept đã chọn. Nếu chọn vòng tròn dưới đất thì thêm một dấu hiệu nhìn thấy từ xa cho góc nhìn thứ ba.
- Bake lại `arena_navmesh.tres` và `arena_navmesh_large.tres`; kiểm tra `arena_grid_data.tres` không có ô trùng vùng spawn; mở rộng camera bounds nếu cần.

## Xong khi
- `test_arena_layout` mở rộng: có đúng 3 vùng spawn, mỗi vùng nằm trên đường đi được và có dấu hiệu lối theo concept của map, Grunt sinh ở mọi vùng đều tới cổng, không đường nào vượt city wall.
- Trong game thấy dấu hiệu báo trước đúng lối của wave tới.

## Ảnh hưởng SRS
SPN-01 chuyển phần [Should] sang làm: ghi 3 lối và quy tắc boss chỉ ra lối chính; thêm dòng changelog.

## Cần chốt
- Concept lối sinh quái: chủ art quyết khi dựng map.
