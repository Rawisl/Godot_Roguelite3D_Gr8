# Nhiều điểm spawn trên map arena

## Tóm tắt
Tài liệu thiết kế cho việc thêm lối sinh quái trên map arena. Kim làm lại map và viết tài liệu này; Kiệt làm logic sinh quái theo đúng các quy ước ở mục "Quy ước cho logic". Hai bên chốt vị trí vùng spawn trước khi làm.

## Nội dung chính
- Map arena có 3 lối sinh quái: hang chính hiện tại và 2 miệng mộ mới ở hai bên bờ sông.
- Mỗi wave thường chọn một lối; boss và hộ tống wave boss chỉ ra ở lối chính (đã chốt).
- Lửa ma ở miệng mộ báo trước lối của wave tới, nhìn map là biết hướng quái.

## Hiện tại
- Arena có một `SpawnZone` (box 8 × 4 × 10 m, tâm x 37.5, z -0.75) trước hang `EnemyCave` (miệng hang x ≈ 42.6); `BossSpawnPoint` ở x 34.5.
- `systems/wave/wave_manager.gd` chỉ lấy `get_first_node_in_group(&"spawn_zone")`, tức chỉ đọc một vùng.
- Navmesh arena nằm giữa hai bờ sông (|z| ≤ 24.25), từ cổng (x -18.75) tới miệng hang (x 47).

## Bố cục (đề xuất, chốt với Kiệt)
| Lối | Tâm vùng spawn | Kích thước | Ghi chú |
|---|---|---|---|
| `SpawnMain` | x 37.5, z -0.75 (giữ nguyên) | 8 × 10 m | Hang chính; boss chỉ ra lối này |
| `SpawnNorth` | x 24, z -18 | 8 × 6 m | Miệng mộ mới sát bờ sông Bắc |
| `SpawnSouth` | x 24, z 18 | 8 × 6 m | Miệng mộ mới sát bờ sông Nam |

Lối phụ gần cổng hơn lối chính (khoảng 43 m so với 55 m) vì quái phải đi chéo về lane giữa. Con số cuối cùng chỉnh sau khi chạy thử wave bot.

## Quy ước cho logic (Kiệt)
- Mọi vùng spawn là `Area3D` có `CollisionShape3D` dạng box, nằm trong group `spawn_zone`, giống vùng hiện có.
- Lối chính có thêm group `spawn_zone_main`. Boss và hộ tống wave boss chỉ sinh ở vùng này; `BossSpawnPoint` giữ nguyên.
- Mỗi wave thường chọn một vùng theo RNG của wave. Đề xuất: wave 1-3 chỉ dùng lối chính để phần hướng dẫn không rối.
- Map bảo đảm từ mọi vùng có đường navmesh tới cổng; logic không cần tự kiểm tra.

## Phần map (Kim)
- Dựng 2 miệng mộ mới bằng đá có sẵn của `EnemyCave`, chất liệu `stone_material_static`.
- Lửa ma ở miệng mộ bật lên cho lối của wave tới trong lúc đồng hồ wave hiện tại đang chạy (trận không còn PREP).
- Bake lại `arena_navmesh.tres` và `arena_navmesh_large.tres`; kiểm tra `arena_grid_data.tres` không có ô trùng vùng spawn; mở rộng camera bounds nếu cần.

## Xong khi
- `test_arena_layout` mở rộng: có đúng 3 vùng spawn, mỗi vùng nằm trước một miệng hang hoặc mộ, Grunt sinh ở mọi vùng đều tới cổng, không đường nào vượt city wall.
- Trong game thấy lửa ma đúng lối của wave tới.

## Ảnh hưởng SRS
SPN-01 chuyển phần [Should] sang làm: ghi 3 lối và quy tắc boss chỉ ra lối chính; thêm dòng changelog.

## Cần chốt
- Vị trí và kích thước 3 vùng spawn (Kim và Kiệt).
- Wave 1-3 chỉ dùng lối chính hay random ngay từ đầu.
