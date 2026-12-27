"""Đưa main mới nhất thành bản Switch rồi chép vào thẻ nhớ. Chạy bằng cách bấm đúp CAP_NHAT_SWITCH.bat.

Cây mã của nhánh Switch luôn là: main + thư mục switch/ và tools/switch/ + các chỗ sửa trong PATCHES bên dưới.
Mỗi lần chạy, cây được dựng lại từ main nên không bao giờ có xung đột khi ghép. Vì vậy phần riêng cho Switch chỉ
được viết trong switch/, tools/switch/ hoặc PATCHES; sửa tay ở file khác của nhánh này sẽ không được mang theo.
"""
import argparse, datetime, hashlib, json, msvcrt, os, re, shutil, string, subprocess, sys, time
from pathlib import Path

TREE = Path(__file__).resolve().parents[2]
OUT = Path(os.environ.get("SWITCH_OUT", "D:/gr8_switch_xuat"))
GODOT = Path(os.environ.get("GODOT", "D:/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe"))
BRANCH = "build/switch-homebrew"
MAIN = "origin/main"
GODOT_VERSION = "4.7"
NAME = "unyielding_twilight"
PARTS = ["switch", "tools/switch"]
MAPS = ["campaign", "cave", "dark_point"]
GAME = OUT / "switch" / NAME
NEW = OUT / "moi"
WORK = OUT / "tam"
STATE = NEW / "ban.json"
GROUND_SOURCE = "levels/arena_blockout"
GROUND_STAMP = TREE / "switch/ground/nguon.txt"
STEPS = '(OS.has_feature("web") or OS.has_feature("switch"))'

# file, pattern, replacement, what the game loses on the Switch when main no longer has the place.
PATCHES = [
    ("autoload/screen_manager.gd", r'(?m)^(?!.*(?:use_html_spinner|JavaScriptBridge))(.*)OS\.has_feature\("web"\)', r'\1' + STEPS,
        "dựng shader từng ít một lúc nạp (dễ đứng hình lâu khi vào trận)"),
    ("ui/screens/boot.gd", r'if OS\.has_feature\("web"\):(\s+await _warm_up_web)', 'if ' + STEPS + r':\1',
        "dựng shader từng ít một lúc mở game"),
    ("art/warmup/run_preload.gd", r'return OS\.has_feature\("web_ios"\) or OS\.has_feature\("web_android"\)',
        'return OS.has_feature("web_ios") or OS.has_feature("web_android") or OS.has_feature("switch")',
        "các cắt giảm dành cho điện thoại (mưa, cát, độ nét 3D)"),
    ("ui/screens/quality_settings.gd", r'if OS\.has_feature\("web"\) and PhoneInput\.enabled:', 'if ' + STEPS + ' and PhoneInput.enabled:',
        "tự chọn đồ họa Thấp"),
    ("ui/screens/quality_settings.gd", r'const PHONE_SCALE := \d+', 'const PHONE_SCALE := 66', "độ nét 3D 66%"),
    ("ui/hud/parts/beginner_light.gdshader", r'void fragment\(\) \{\n', 'void fragment() {\n\tif (strength <= 0.0) {\n\t\tdiscard;\n\t}\n',
        "bỏ vẽ lớp phủ hướng dẫn khi nó đang tắt"),
]
PROJECT_KEYS = [
    ("autoload", 'SwitchSetup="*res://switch/switch_setup.gd"'),
    ("application", "run/flush_stdout_on_print.switch=true"),
    ("debug", "file_logging/enable_file_logging.switch=true"),
    ("physics", '3d/physics_engine.switch="GodotPhysics3D"'),
]
PATCHED = sorted({p[0] for p in PATCHES} | {"project.godot", "export_presets.cfg"})


class Stop(Exception):
    """Dừng lại với lời giải thích cho người dùng."""


ASK = True
warnings = []


def say(text=""):
    print(text, flush=True)


def warn(text):
    warnings.append(text)
    say("   [chú ý] " + text)


def ask(text, default=""):
    if not ASK:
        return default
    try:
        return input(text).strip().lower()
    except EOFError:
        return default


def git(*args, check=True, env=None):
    done = subprocess.run(["git", "-C", str(TREE), *args], capture_output=True, env=env)
    out = done.stdout.decode("utf8", "replace")
    if check and done.returncode:
        raise Stop("git %s bị lỗi:\n%s" % (args[0], done.stderr.decode("utf8", "replace").strip()))
    return out.strip() if check else (done.returncode, out.strip(), done.stderr.decode("utf8", "replace").strip())


def godot(what, jobs, limit):
    """Chạy một hay nhiều Godot cùng lúc, vừa chạy vừa đếm giây để cửa sổ không trông như bị treo.
    jobs: các bộ (tham số, file log, biến môi trường thêm). Trả về (mã thoát, nội dung log) của từng cái."""
    WORK.mkdir(parents=True, exist_ok=True)
    began = time.time()
    runs, logs = [], []
    try:
        for args, log, extra in jobs:
            logs.append(open(log, "wb"))
            env = dict(os.environ, TEMP=str(WORK), TMP=str(WORK), **extra)
            runs.append(subprocess.Popen([str(GODOT), *map(str, args)], stdout=logs[-1], stderr=subprocess.STDOUT, env=env, cwd=str(WORK)))
        while any(run.poll() is None for run in runs):
            seconds = int(time.time() - began)
            if seconds > limit:
                raise Stop("%s chạy quá %d phút nên đã dừng. Xem %s" % (what, limit // 60, jobs[0][1]))
            print("\r   %s... %d giây " % (what, seconds), end="", flush=True)
            time.sleep(0.5)
    finally:
        for run in runs:
            if run.poll() is None:
                run.kill()
                run.wait()
        for log in logs:
            log.close()
    print("\r   %s: xong sau %d giây      " % (what, time.time() - began), flush=True)
    return [(run.returncode, Path(job[1]).read_text("utf8", "replace")) for run, job in zip(runs, jobs)]


def script_errors(text):
    found = []
    for line in re.findall(r"(?m)^.*(?:SCRIPT ERROR|Parse Error).*$", text):
        if line.strip() not in found:
            found.append(line.strip())
    return found


def parts_hash():
    total = hashlib.sha256()
    for part in PARTS:
        for path in sorted((TREE / part).rglob("*")):
            if path.is_file() and "__pycache__" not in path.parts:
                total.update(path.relative_to(TREE).as_posix().encode() + b"\0" + path.read_bytes())
    return total.hexdigest()[:16]


def file_hash(path):
    total = hashlib.sha256()
    with open(path, "rb") as f:
        while block := f.read(1 << 20):
            total.update(block)
    return total.hexdigest()


# --- Cây mã ---

def check_tree():
    if not GODOT.exists():
        raise Stop("Không thấy Godot ở %s" % GODOT)
    if git("rev-parse", "--abbrev-ref", "HEAD") != BRANCH:
        raise Stop("Thư mục %s không còn ở nhánh %s." % (TREE, BRANCH))
    edited = []
    for line in git("status", "--porcelain", "--untracked-files=no").splitlines():
        path = line.strip().split(" ", 1)[1].split(" -> ")[-1].strip().strip('"')
        # Godot tự viết lại các file này mỗi lần mở dự án.
        rewritten = path.endswith((".import", ".uid")) or path in ("project.godot", "export_presets.cfg")
        if not path.startswith(tuple(p + "/" for p in PARTS)) and not rewritten:
            edited.append(path)
    if edited:
        say("   Có file đang sửa dở trong %s:" % TREE)
        for path in edited[:15]:
            say("     " + path)
        if ask("   Gõ c rồi Enter để cất phần sửa đó ra file riêng và làm tiếp, hoặc Enter để dừng: ") != "c":
            raise Stop("Đã dừng, chưa đổi gì.")
        keep_patch(["diff", "--binary", "HEAD", "--", *edited])


def keep_patch(args):
    """Cất một phần sửa ra file, để lần dựng lại từ main không làm mất nó."""
    done = subprocess.run(["git", "-C", str(TREE), *args], capture_output=True, check=True)
    path = OUT / ("sua_rieng_%s.patch" % datetime.datetime.now().strftime("%Y%m%d_%H%M%S"))
    path.write_bytes(done.stdout)
    warn("Phần sửa ngoài thư mục switch không được mang sang bản mới, mình cất ở %s" % path)


def set_key(text, section, line):
    key = line.split("=", 1)[0]
    text = re.sub(r"(?m)^%s=.*\n" % re.escape(key), "", text)
    head = "[%s]\n" % section
    if head not in text:
        return text.rstrip("\n") + "\n\n" + head + "\n" + line + "\n"
    return text.replace(head + "\n", head + "\n" + line + "\n", 1) if head + "\n" in text else text.replace(head, head + "\n" + line + "\n", 1)


def switch_preset(text):
    """Thêm mẫu xuất "Switch pack": danh sách file bỏ ra lấy theo mẫu Windows của chính main đó."""
    blocks = re.split(r"(?m)^(?=\[preset\.\d+\]\s*$)", text)
    blocks = [b for b in blocks if not re.search(r'(?m)^name="Switch pack"$', b)]
    source = next((b for b in blocks if re.search(r'(?m)^name="Windows Desktop"$', b)), None)
    if source is None:
        raise Stop("Main không còn mẫu xuất \"Windows Desktop\" nên không dựng được bản Switch.")
    used = [int(n) for n in re.findall(r"(?m)^\[preset\.(\d+)\]\s*$", "".join(blocks))]
    body = source.split("[preset.", 2)[1].split("]", 1)[1]
    for key, value in (("name", '"Switch pack"'), ("custom_features", '"switch"'), ("export_path", '""'), ("runnable", "false")):
        body = re.sub(r"(?m)^%s=.*$" % key, lambda _m: "%s=%s" % (key, value), body)
    n = max(used) + 1
    options = 'custom_template/debug=""\ncustom_template/release=""\ndebug/export_console_wrapper=0\n'
    return "".join(blocks).rstrip("\n") + "\n\n[preset.%d]%s[preset.%d.options]\n\n%s" % (n, body.rstrip("\n") + "\n\n", n, options)


def edit(path, change):
    full = TREE / path
    before = full.read_bytes().decode("utf8").replace("\r\n", "\n")
    after = change(before)
    full.write_bytes(after.encode("utf8"))
    return after != before


def lay_tree(old):
    """Dựng lại cây mã: main nguyên bản, thêm phần Switch, sửa các chỗ trong PATCHES."""
    base = git("merge-base", old, MAIN)
    own = [p for p in git("diff", "--name-only", base, old).splitlines()
        if p not in PATCHED and not p.startswith(tuple(q + "/" for q in PARTS))]
    if own:
        keep_patch(["diff", "--binary", base, old, "--", *own])
    kept = WORK / "phan_switch"
    shutil.rmtree(kept, ignore_errors=True)
    for part in PARTS:
        shutil.copytree(TREE / part, kept / part, ignore=shutil.ignore_patterns("__pycache__"))
    git("read-tree", "--reset", "-u", MAIN)
    put_parts_back()
    features = re.search(r'config/features=PackedStringArray\("([\d.]+)"', (TREE / "project.godot").read_text("utf8"))
    if features and features[1] != GODOT_VERSION:
        raise Stop("Main đã chuyển sang Godot %s, còn file chạy trên máy Switch là Godot %s. Cần file .nro mới trước." % (features[1], GODOT_VERSION))
    for path, pattern, new, loss in PATCHES:
        if not (TREE / path).exists() or not edit(path, lambda text: re.sub(pattern, new, text)):
            warn("Main đã đổi %s, bản này thiếu: %s" % (path, loss))

    def project(text):
        for section, line in PROJECT_KEYS:
            text = set_key(text, section, line)
        return text
    edit("project.godot", project)
    edit("export_presets.cfg", switch_preset)
    # Ghi nhận ngay, trước khi Godot mở dự án và viết thêm vào chúng.
    git("add", "--", *PATCHED)


def put_parts_back():
    for part in PARTS:
        kept = WORK / "phan_switch" / part
        for path in kept.rglob("*"):
            to = TREE / part / path.relative_to(kept)
            if path.is_dir():
                to.mkdir(parents=True, exist_ok=True)
            elif not to.exists() or to.read_bytes() != path.read_bytes():
                to.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(path, to)


def restore(old):
    say("   Đưa thư mục mã về như trước khi chạy.")
    git("read-tree", "--reset", "-u", old)
    put_parts_back()


def commit(old, main):
    git("add", "--", *PARTS)
    git("checkout-index", "-f", "--", *PATCHED)
    tree = git("write-tree")
    if tree == git("rev-parse", old + "^{tree}"):
        return
    parents = ["-p", old]
    if git("merge-base", old, main) != main:
        parents += ["-p", main]
    new = git("commit-tree", tree, *parents, "-m", "[build]: build the Switch version from main %s" % main[:8])
    git("update-ref", "-m", "switch build", "refs/heads/" + BRANCH, new, old)


# --- Đóng gói ---

def bake_ground(main):
    """Mặt đất map 1 được vẽ sẵn thành ảnh. Vẽ lại khi main đổi map đó."""
    source = git("rev-parse", "%s:%s" % (main, GROUND_SOURCE))
    if GROUND_STAMP.exists() and GROUND_STAMP.read_text().strip() == source:
        return
    [(code, text)] = godot("Vẽ lại mặt đất map 1", [(["--path", TREE, "--resolution", "320x180", "--script",
        "res://tools/switch/bake_arena_ground.gd"], OUT / "ve_dat.log", {})], 240)
    if code or text.count("error 0") < 2 or script_errors(text):
        warn("Không vẽ lại được mặt đất map 1, bản này dùng ảnh cũ. Xem %s" % (OUT / "ve_dat.log"))
        return
    GROUND_STAMP.write_text(source + "\n", newline="\n")


def build(main):
    godot("Đọc hình và model mới", [(["--headless", "--path", TREE, "--import"], OUT / "nhap.log", {})], 1800)
    bake_ground(main)
    NEW.mkdir(parents=True, exist_ok=True)
    pack = NEW / (NAME + ".pck")
    pack.unlink(missing_ok=True)
    [(_code, text)] = godot("Đóng gói game", [(["--headless", "--path", TREE, "--export-pack", "Switch pack", pack], OUT / "dong_goi.log", {})], 1200)
    if not pack.exists() or pack.stat().st_size < 50_000_000:
        raise Stop("Đóng gói không ra file. Xem %s" % (OUT / "dong_goi.log"))
    for line in script_errors(text)[:5]:
        warn("Lúc đóng gói: " + line)
    say("   Gói game: %.0f MB" % (pack.stat().st_size / 1e6))
    return pack


def clear_saves(home):
    """Lần thử nào cũng như người chơi mới, chỉ giữ shader đã dựng để lần sau nhanh hơn."""
    home.mkdir(parents=True, exist_ok=True)
    for path in list(home.rglob("*")):
        if path.is_file() and "shader_cache" not in path.parts:
            path.unlink()


def try_pack(pack):
    """Mở gói vừa đóng trên máy tính, mỗi map một cửa sổ với chỗ lưu riêng: menu, truyện, trận đấu, thoát trận."""
    jobs = []
    for map_name in MAPS:
        home = WORK / ("luu_thu_" + map_name)
        clear_saves(home)
        jobs.append((["--main-pack", pack, "--resolution", "960x540", "--audio-driver", "Dummy", "--script", TREE / "tools/switch/thu_goi.gd"],
            OUT / ("chay_thu_%s.log" % map_name), {"APPDATA": str(home), "LOCALAPPDATA": str(home), "THU_MAP": map_name}))
    good = True
    for _code, text in godot("Chạy thử trên máy tính (vài cửa sổ game sẽ tự mở rồi tự tắt)", jobs, 300):
        for line in re.findall(r"(?m)^THU (?!DAT).*$", text):
            say("     " + line[4:].strip())
        for line in script_errors(text)[:5]:
            warn("Lúc chạy thử: " + line)
        good = good and "THU DAT" in text
    return good


# --- Thẻ nhớ ---

def find_card():
    for letter in string.ascii_uppercase[3:]:
        root = Path(letter + ":/")
        try:
            if (root / "switch").is_dir() and ((root / "atmosphere").is_dir() or (root / "bootloader").is_dir()):
                return root
        except OSError:
            pass
    return None


def wait_for_card():
    card = find_card()
    while card is None:
        say()
        say("   Chưa thấy thẻ nhớ của Switch. Trên máy Switch:")
        say("     1. Giữ nút nguồn > Power Options > Restart để vào hekate.")
        say("     2. Chọn Tools > USB Tools > SD Card, rồi cắm cáp vào máy tính.")
        if ask("   Cắm xong bấm Enter. Muốn để sau thì gõ b rồi Enter: ", "b") == "b":
            return None
        card = find_card()
    return card


def take_logs(card):
    """Lấy log của lần chơi trước về máy tính, trước khi các lần chơi sau ghi đè lên."""
    data = card / "switch" / NAME / "data" / "logs"
    files = [p for p in data.glob("*") if p.is_file()] if data.is_dir() else []
    crashes = card / "atmosphere" / "crash_reports"
    if crashes.is_dir():
        files += sorted((p for p in crashes.glob("*.log")), key=lambda p: p.stat().st_mtime)[-5:]
    if not files:
        return
    to = OUT / "log_tu_may" / datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
    to.mkdir(parents=True)
    for path in files:
        shutil.copy2(path, to / path.name)
    say("   Đã lấy %d file log của lần chơi trước về %s" % (len(files), to))


def copy_checked(source, to):
    """Chép sang tên tạm rồi mới đổi tên, nên rút cáp giữa chừng vẫn còn bản cũ."""
    to.parent.mkdir(parents=True, exist_ok=True)
    half = to.with_name(to.name + ".dang_chep")
    size = source.stat().st_size
    room = shutil.disk_usage(to.parent).free
    if room < size + 20_000_000:
        raise Stop("Thẻ còn trống %.0f MB, cần %.0f MB." % (room / 1e6, size / 1e6 + 20))
    done = 0
    with open(source, "rb") as src, open(half, "wb") as dst:
        while block := src.read(4 << 20):
            dst.write(block)
            done += len(block)
            print("\r   Chép %s: %d%%  " % (to.name, 100 * done // size), end="", flush=True)
        dst.flush()
        os.fsync(dst.fileno())
    print()
    if file_hash(half) != file_hash(source):
        half.unlink()
        raise Stop("Chép %s bị sai, bản cũ trên thẻ vẫn còn nguyên. Chạy lại giúp mình." % to.name)
    os.replace(half, to)


def put_on_card(card):
    take_logs(card)
    there = card / "switch" / NAME
    for name in (NAME + ".nro", NAME + ".pck"):
        ours, theirs = GAME / name, there / name
        if theirs.exists() and theirs.stat().st_size == ours.stat().st_size and file_hash(theirs) == file_hash(ours):
            say("   %s trên thẻ đã đúng bản này." % name)
        else:
            copy_checked(ours, theirs)
            if name.endswith(".pck"):
                # Gói mới thì đo tốc độ một lần ở trận map 1 đầu tiên (switch/switch_bench.gd).
                (there / "data").mkdir(exist_ok=True)
                (there / "data" / "do_toc_do").write_text("1")


# --- Chạy ---

def main():
    global ASK
    options = argparse.ArgumentParser()
    options.add_argument("--khong-hoi", action="store_true", help="không hỏi gì, gặp chỗ phải hỏi thì chọn cách an toàn")
    options.add_argument("--lam-lai", action="store_true", help="đóng gói lại dù không có gì mới")
    options.add_argument("--khong-chep", action="store_true", help="không đụng tới thẻ nhớ")
    options = options.parse_args()
    ASK = not options.khong_hoi
    OUT.mkdir(parents=True, exist_ok=True)

    WORK.mkdir(parents=True, exist_ok=True)
    lock = open(WORK / "dang_chay", "w")
    try:
        msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
    except OSError:
        raise Stop("Đang có một cửa sổ khác chạy việc này rồi.")

    say("1. Lấy main mới nhất")
    check_tree()
    code, _out, error = git("fetch", "origin", "main", check=False)
    if code:
        warn("Không lấy được main từ GitHub nên dùng main đã tải lần trước. (%s)" % (error.splitlines() or ["không rõ lý do"])[-1])
    newest = git("rev-parse", MAIN)
    say("   Main: %s" % git("log", "-1", "--format=%h, %cd, %s", "--date=format:%d/%m %H:%M", newest))

    state = json.loads(STATE.read_text("utf8")) if STATE.exists() else {}
    ready = GAME / (NAME + ".pck")
    if not options.lam_lai and state.get("main") == newest and state.get("parts") == parts_hash() and ready.exists():
        say("2. Không có gì mới kể từ lần đóng gói trước, dùng lại gói đó.")
    else:
        old = git("rev-parse", "HEAD")
        done = False
        try:
            say("2. Gắn phần Switch vào main")
            lay_tree(old)
            say("3. Đóng gói")
            pack = build(newest)
            say("4. Chạy thử")
            if not try_pack(pack):
                say("   Gói này chạy thử KHÔNG đạt. Xem các file chay_thu_*.log trong %s" % OUT)
                if ask("   Gõ c rồi Enter nếu vẫn muốn dùng, hoặc Enter để dừng và giữ bản cũ: ") != "c":
                    raise Stop("Đã dừng. Bản cũ trên thẻ và trên máy tính vẫn còn nguyên.")
            commit(old, newest)
            done = True
        finally:
            if not done:
                restore(old)
        GAME.mkdir(parents=True, exist_ok=True)
        os.replace(pack, ready)
        STATE.write_text(json.dumps({"main": newest, "parts": parts_hash(), "pack": file_hash(ready)}, indent=1), "utf8")

    if options.khong_chep:
        return
    say("5. Chép vào thẻ nhớ")
    card = wait_for_card()
    if card is None:
        say("   Để sau. Lần tới chạy lại file này, nó sẽ chép luôn mà không phải đóng gói lại.")
        return
    say("   Thẻ nhớ ở %s" % card)
    put_on_card(card)
    say()
    say("XONG. Trên máy tính bấm Safely Remove ổ %s, rồi trên Switch: Close > Launch > CFW - emuMMC." % str(card)[:2])


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf8")
    result = 0
    try:
        main()
    except Stop as stop:
        say()
        say("DỪNG: %s" % stop)
        result = 1
    except KeyboardInterrupt:
        say("\nĐã dừng.")
        result = 1
    if warnings:
        say()
        say("Cần để ý:")
        for text in warnings:
            say(" - " + text)
    sys.exit(result)
