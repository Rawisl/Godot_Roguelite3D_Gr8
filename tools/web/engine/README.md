# Template web đã sửa

Chỉ người sửa engine cần đọc. Người export chỉ cần [../README.md](../README.md).

`web_template.patch` là bốn thay đổi trên Godot **4.7.2** (renderer Compatibility). Game chạy được y như vậy trên template gốc.

1. **Biên dịch shader ở nền** (`KHR_parallel_shader_compile`). Trong quy trình export hiện tại phần này được **tắt** bằng `window.godotShadersSync = true`, vì `../lazy_shaders.js` làm cùng việc đó và làm thêm được nhiều hơn (bỏ qua shader không ai vẽ, biên dịch cả trong trận, trả lại bộ nhớ). `../patch_web_build.py` tự bật công tắc này.
2. **Gộp các polygon 2D đứng cạnh nhau vào một draw call** (phần lớn draw call của HUD và menu). Tắt để so sánh: `window.godotCanvasNoMerge = true`.
3. **Sửa cập nhật index buffer của mesh** trên WebGL (`mesh_surface_update_index_region`).
4. **Không biên dịch các phiên bản shader không bao giờ dùng tới.**

## Build lại

Cần mã nguồn `godot-4.7.2-stable.tar.xz`, Emscripten SDK 4.0.20 và SCons. Trong thư mục mã nguồn đã giải nén, sau khi nạp `emsdk_env`:

    git apply <repo>/tools/web/engine/web_template.patch
    scons platform=web target=template_release production=yes optimize=size

Lệnh trên build engine **đa luồng**, dùng cho `pack_itch_da_luong.cmd`. Muốn một template đã sửa cho bản 1 luồng thì thêm `threads=no`.

Kết quả: `bin/godot.web.template_release.wasm32.zip`. Thử trước bằng `WEB_TEMPLATE=<đường dẫn zip> tools/web/pack_itch.sh multi <godot>`.

## Phát hành cho cả nhóm

Binary không nằm trong git (CI cũng chặn file `.zip`). Mỗi template là một file đính kèm của một GitHub Release.

1. Đổi tên zip thành `godot-4.7.2-web-template.zip`.
2. Tạo Release với tag mới, ví dụ `web-template-4.7.2-2`:

        gh release create web-template-4.7.2-2 godot-4.7.2-web-template.zip --title "Web export template 4.7.2 (2)" --notes "Godot Engine 4.7.2 (MIT) with tools/web/engine/web_template.patch"

3. Sửa `RELEASE` và `SHA256` trong [../web_template.py](../web_template.py) (`sha256sum <file>`), rồi commit cùng patch mới.

Đổi phiên bản Godot thì phải build lại: sửa thêm `GODOT_VERSION` và `FILE`. Trong lúc chưa có template mới, export vẫn chạy bằng template gốc và in cảnh báo.

Godot Engine phát hành theo giấy phép MIT, © Godot Engine contributors, Juan Linietsky và Ariel Manzur.
