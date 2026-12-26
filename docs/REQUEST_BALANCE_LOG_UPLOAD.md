# Yêu cầu: đẩy log cân bằng của người chơi lên Supabase

> **Trạng thái:** Đã làm phía game và file SQL; chờ chạy `backend/008_balance_logs.sql` rồi `backend/009_guest_balance_logs.sql` trên dev và demo
> **Phụ trách:** TV3 (@kiezroth)
> **Duyệt:** TV1 (@Rawisl), phần `backend/` (bảng, file SQL, quyền RLS)
> **Liên quan:** `systems/economy/run_stats_recorder.gd`, `tests/wave_bot_export.py`, `balance/BALANCE_README.md` (mục 6, 7), `backend/`

---

## 1. Mục đích

Số cân bằng hiện được đo bằng bot và đối chiếu với mục tiêu của model. Để biết người chơi thật đi theo đường cấp, gold, thời gian hạ boss và damage vào thành ra sao, cần số liệu từ nhiều run của người chơi, vẽ thành đường "người chơi" cạnh đường bot trong báo cáo cân bằng.

Hiện log đã được ghi trong máy người chơi và gửi tay. Yêu cầu này thay bước gửi tay bằng việc game tự đẩy log lên Supabase cho người chơi đã đăng nhập.

## 2. Hiện trạng

- `RunStatsRecorder` (node con của `Gameplay` trong `main.tscn`) ghi số theo từng wave trong mọi trận.
- Hết run, nếu save được phép ghi, nó thêm một dòng JSON vào `user://balance_logs/runs.jsonl`.
- Một dòng gồm: `source`, `version`, `recorded_at`, `seed`, `result`, `waves_cleared`, `fortress_taken_by`, `hero_taken_by`, và `waves` (mảng, mỗi phần tử là một wave với các cột liệt kê ở `balance/BALANCE_README.md` mục 7).
- `tests/wave_bot_export.py --players <file...>` đọc các dòng này và vẽ đường người chơi.

## 3. Yêu cầu

**Ai gửi**
- Người chơi đã đăng nhập gửi theo tài khoản. Khách (guest) gửi không tài khoản theo mục 7.
- Không gửi từ scene cheat và scene bot (nơi save bị chặn ghi), giống điều kiện ghi file hiện tại.

**Gửi gì**
- Đúng một dòng log của run như mô tả ở mục 2, không thêm thông tin cá nhân. Người gửi được nhận ra qua `user_id` của phiên đăng nhập, không ghi tên hay email vào dữ liệu.

**Khi nào gửi**
- Khi run kết thúc (`run_ended`), sau khi dòng log đã được ghi vào file.
- Không gửi được (mất mạng, phiên hết hạn) thì giữ lại và gửi ở lần có mạng sau, giống cách đồng bộ save đang làm. Không mất run vì lỗi mạng.

**Lưu ở đâu**
- Bảng mới trong Supabase, tạo bằng một file SQL mới trong `backend/` theo quy ước đánh số, chạy trên cả dev và demo.
- Mỗi run một hàng: `user_id`, thời điểm nhận, phiên bản game, seed, kết quả, số wave đã qua, và toàn bộ dòng log trong một cột `jsonb`.

**Giữ bao nhiêu**
- Cả bảng giữ tối đa 100 run, tính chung cho mọi người chơi.
- Mỗi run thuộc một trong ba nhóm theo số wave đã qua (`waves_cleared`):

| Nhóm | Run | Hạn mức khi đủ 100 |
| --- | --- | --- |
| 1 | Thua trước wave 9 (dưới 9 wave) | 33 |
| 2 | Thua từ wave 9 tới trước wave 18 | 33 |
| 3 | Qua wave 18 trở lên (xong map) | 34 |

Mốc cũ là 15 và 30, dùng khi map còn 30 wave (`008`); `backend/011_balance_logs_buckets.sql` đổi sang 9 và 18.

- Chưa đủ 100 run thì mọi run mới đều được giữ, không quan tâm nhóm.
- Đủ 100 run thì mỗi run mới vẫn được ghi, rồi dọn đúng một run để về lại 100:
  - run mới thuộc nhóm đã đủ hạn mức: xóa run cũ nhất của chính nhóm đó;
  - run mới thuộc nhóm còn dưới hạn mức: xóa run cũ nhất của nhóm đang vượt hạn mức nhiều nhất.
- Việc dọn chạy phía server ngay sau khi ghi (trigger trong file SQL), dưới một khóa để hai run gửi cùng lúc không đếm sai. Người chơi không có quyền xóa.

**Quyền**
- Bật Row Level Security. Người chơi đã đăng nhập chỉ được thêm hàng của chính mình (`auth.uid() = user_id`).
- Người chơi không đọc, sửa hay xóa log (của mình hay của người khác) qua API của game.
- Nhóm đọc dữ liệu qua dashboard hoặc tài khoản quản trị để tải về làm báo cáo.

**Lấy số liệu ra**
- Xuất bảng ra file `.jsonl` (mỗi hàng là cột `jsonb`, một dòng) để đưa thẳng vào `tests/wave_bot_export.py --players`.

## 4. Dung lượng

Đo từ 100 run của bot, chỉ giữ các cột bộ ghi người chơi ghi:

| | Một run | Cả bảng (100 run) |
| --- | --- | --- |
| Gửi lên (JSON chưa nén) | 14–18 KB | |
| Lưu trong Postgres (`jsonb`, nén TOAST) | khoảng 4–6 KB | khoảng 0,5 MB |

Gói Free có 500 MB database và 5 GB băng thông ra mỗi tháng; trigger, function và `pg_cron` đều dùng được trên gói Free. Project Free tạm dừng sau 1 tuần không hoạt động: lúc đó việc gửi lỗi và run được giữ lại gửi sau, cho tới khi project được Restore.

## 5. Xong khi

- Một run của tài khoản đã đăng nhập tạo đúng một hàng trong bảng, kể cả khi run kết thúc lúc mất mạng (hàng xuất hiện sau khi có mạng lại).
- Khách, scene cheat và scene bot không tạo hàng nào.
- Tài khoản A không đọc, sửa hay xóa được hàng của mình hay của tài khoản B qua API công khai.
- Dữ liệu xuất ra từ bảng vẽ được đường người chơi bằng `tests/wave_bot_export.py --players`.
- Bảng không bao giờ vượt 100 hàng. Khi đã đủ 100, ghi thêm run của từng nhóm thì số hàng mỗi nhóm đi về hạn mức 33 / 33 / 34 đúng như luật dọn ở mục 3.

## 6. Đã làm

- `backend/008_balance_logs.sql`: bảng `balance_logs` (cột `bucket` tính từ `waves_cleared`), RLS chỉ cho người chơi đã đăng nhập thêm hàng của mình, không ai đọc, sửa, xóa qua API; trigger `balance_logs_trim` giữ bảng ở 100 hàng theo luật ở mục 3. Chạy file này trên cả dev và demo như các file SQL khác (`backend/README.md`).
- `systems/economy/balance_log_upload.gd`: hàng đợi `user://balance_logs/pending.jsonl` gắn với tài khoản; gửi khi run kết thúc và khi run sau bắt đầu; lỗi thì giữ lại theo thứ tự; run của tài khoản khác chờ tài khoản đó đăng nhập.
- `systems/economy/run_stats_recorder.gd`: hết run, đưa run vào hàng đợi gửi (bản sao `runs.jsonl` trên máy đã bỏ, xem mục 7).
- Test: `tests/test_balance_log_upload_runner.tscn` (API giả). Phần SQL chưa chạy trên Postgres thật.

## 7. Bổ sung: log của khách

Khách (chưa đăng nhập) cũng gửi run, ngầm và không đổi gì trên màn hình: không thông báo, không bắt đăng nhập.

- `backend/009_guest_balance_logs.sql`: `user_id` của `balance_logs` được để trống cho hàng của khách; thêm cột `install_id` và `is_guest`. Hàm `submit_guest_balance_log(p_install_id, p_row)` chỉ role `anon` gọi được; nó kiểm dữ liệu, giới hạn 5 run mỗi giờ cho một bản cài và 200 run mỗi giờ cho mọi khách, rồi thêm hàng. Hàng không hợp lệ hay vượt giới hạn bị bỏ mà không báo lỗi, để game không gửi lại mãi. Trigger dọn của 008 vẫn giữ bảng ở 100 hàng.
- `systems/economy/balance_log_upload.gd`: run của khách vào cùng hàng đợi, gửi bằng khóa công khai qua hàm trên, kèm mã ngẫu nhiên của bản cài (`user://balance_logs/install_id`, không gắn với người chơi). Run của khách gửi được bất cứ lúc nào, kể cả sau khi có người đăng nhập. Hàng đợi giữ tối đa 20 run, đầy thì bỏ run cũ nhất. Run thêm vào trong lúc đang gửi không bị mất.
- Lỗi mạng hay lỗi máy chủ chỉ ghi cảnh báo vào log và giữ run cho lần sau; request chạy nền với timeout của `GameConfig.sync_timeout`, không chặn game.
- Trong editor, run của khách chỉ được gửi khi mở game bằng F5 (main scene). Chạy riêng một scene (F6), runner và headless không gửi, để run test không vào bảng. Bản export luôn gửi.
- `systems/economy/run_stats_recorder.gd` không ghi `runs.jsonl` nữa: run chỉ đi qua hàng đợi lên server, để file trên máy người chơi không lớn dần (trên web còn làm chậm lần lưu cuối trận).
- Test: `tests/test_balance_log_upload_runner.tscn` thêm các case của khách. Phần SQL chưa chạy trên Postgres thật.
