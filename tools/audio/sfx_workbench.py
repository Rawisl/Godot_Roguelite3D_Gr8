"""Workbench for the synthesized sound effects: tune a sound with sliders, listen, export to .ogg.

Run from the repo root:
  python tools/audio/sfx_workbench.py                      open the window
  python tools/audio/sfx_workbench.py --list               list the sounds and their parameters
  python tools/audio/sfx_workbench.py --export torrent_fall [--name torrent_fall] [--out audio/sfx/skills]
        [--set pitch=1.1 --set hiss=0.2 ...] [--preset file.json]
In the window: pick a sound, move the sliders (a sound plays when you let go of one if "Play on
release" is ticked), press Play, Reset, New seed, Save or Load a preset (.json of the values), and
Export to write the .ogg into the folder shown. The shape of the sound is drawn above the sliders.
Needs numpy, scipy (and ffmpeg for exporting). Playing uses winsound, so it works on Windows.
Sounds live in tools/audio/sfx_synth.py; a new one appears here by itself.
"""
import argparse
import json
import os
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfx_synth as synth

DEFAULT_OUT = os.path.join("audio", "sfx", "skills")


def parse_sets(items):
    out = {}
    for item in items or []:
        key, _, value = item.partition("=")
        out[key.strip()] = float(value)
    return out


def cli(args):
    if args.list:
        for name, sound in synth.SOUNDS.items():
            print(f"{name}  ({sound['label']})")
            for key, spec in {**sound["params"], **synth.COMMON}.items():
                print(f"    {key} = {synth.defaults(name)[key]}  [{spec['min']} .. {spec['max']}]  {spec['label']}")
        return 0
    values = {}
    if args.preset:
        with open(args.preset, encoding="utf-8") as f:
            values.update(json.load(f).get("values", {}))
    values.update(parse_sets(args.set))
    y = synth.render(args.export, values)
    path = os.path.join(args.out, (args.name or args.export) + ".ogg")
    print(path, synth.export_ogg(y, path) // 1024, "KB")
    return 0


def gui():
    import tkinter as tk
    from tkinter import filedialog, messagebox, ttk
    try:
        import winsound
    except ImportError:
        winsound = None

    root = tk.Tk()
    root.title("Sfx workbench")
    root.geometry("760x780")
    state = {"sound": next(iter(synth.SOUNDS)), "vars": {}, "audio": None, "y": None}
    play_on_release = tk.BooleanVar(value=True)
    out_dir = tk.StringVar(value=os.path.abspath(DEFAULT_OUT))
    file_name = tk.StringVar()
    status = tk.StringVar(value="Ready")

    top = ttk.Frame(root, padding=8)
    top.pack(fill="x")
    ttk.Label(top, text="Sound").pack(side="left")
    names = list(synth.SOUNDS)
    picker = ttk.Combobox(top, values=names, state="readonly", width=26)
    picker.set(state["sound"])
    picker.pack(side="left", padx=6)
    ttk.Checkbutton(top, text="Play on release", variable=play_on_release).pack(side="left", padx=12)

    canvas = tk.Canvas(root, height=120, bg="#101820", highlightthickness=0)
    canvas.pack(fill="x", padx=8)

    body = ttk.Frame(root, padding=8)
    body.pack(fill="both", expand=True)
    scroll = tk.Canvas(body, highlightthickness=0)
    bar = ttk.Scrollbar(body, orient="vertical", command=scroll.yview)
    sliders = ttk.Frame(scroll)
    sliders.bind("<Configure>", lambda _e: scroll.configure(scrollregion=scroll.bbox("all")))
    scroll.create_window((0, 0), window=sliders, anchor="nw")
    scroll.configure(yscrollcommand=bar.set)
    scroll.pack(side="left", fill="both", expand=True)
    bar.pack(side="right", fill="y")
    scroll.bind_all("<MouseWheel>", lambda e: scroll.yview_scroll(int(-e.delta / 120), "units"))

    def values():
        return {k: v.get() for k, v in state["vars"].items()}

    def draw():
        canvas.delete("all")
        y = state["y"]
        if y is None:
            return
        w = max(canvas.winfo_width(), 300)
        h = 120
        mono = abs(y).max(axis=1)
        step = max(len(mono) // w, 1)
        peaks = [mono[i:i + step].max() for i in range(0, len(mono), step)][:w]
        for x, peak in enumerate(peaks):
            canvas.create_line(x, h / 2 - peak * 54, x, h / 2 + peak * 54, fill="#5fb3ff")
        canvas.create_text(6, 6, anchor="nw", fill="#9fb3c8", text="%.2f s" % (len(y) / synth.SR))

    def build():
        state["y"] = synth.render(state["sound"], values())
        state["audio"] = synth.to_wav_bytes(state["y"])
        draw()
        status.set("%s: %.2f s" % (state["sound"], len(state["y"]) / synth.SR))

    def play(*_):
        build()
        if winsound is None:
            return
        # winsound cannot play from memory asynchronously, so the sound goes to a temp file; two
        # files take turns so a new play never rewrites the one still playing.
        state["slot"] = 1 - state.get("slot", 1)
        path = os.path.join(tempfile.gettempdir(), "sfx_workbench_%d.wav" % state["slot"])
        winsound.PlaySound(None, winsound.SND_PURGE)
        with open(path, "wb") as f:
            f.write(state["audio"])
        winsound.PlaySound(path, winsound.SND_FILENAME | winsound.SND_ASYNC)

    def release(_event=None):
        if play_on_release.get():
            play()
        else:
            build()

    def make_sliders():
        for child in sliders.winfo_children():
            child.destroy()
        state["vars"] = {}
        spec = {**synth.SOUNDS[state["sound"]]["params"], **synth.COMMON}
        start = synth.defaults(state["sound"])
        for row, (key, info) in enumerate(spec.items()):
            var = tk.DoubleVar(value=start[key])
            state["vars"][key] = var
            ttk.Label(sliders, text=info["label"], width=34).grid(row=row, column=0, sticky="w", pady=1)
            shown = tk.StringVar(value=f"{start[key]:.4g}")

            def moved(_v, var=var, shown=shown, key=key):
                value = var.get()
                if key == "seed":
                    value = round(value)
                    var.set(value)
                shown.set(f"{value:.4g}")

            scale = ttk.Scale(sliders, from_=info["min"], to=info["max"], variable=var, length=360, command=moved)
            scale.grid(row=row, column=1, padx=6)
            scale.bind("<ButtonRelease-1>", release)
            ttk.Label(sliders, textvariable=shown, width=10).grid(row=row, column=2, sticky="e")
        file_name.set(state["sound"])
        build()

    def pick(_e=None):
        state["sound"] = picker.get()
        make_sliders()

    def reset():
        make_sliders()

    def new_seed():
        import random
        state["vars"]["seed"].set(random.randint(0, 99999999))
        play()

    def save():
        path = filedialog.asksaveasfilename(defaultextension=".json", initialfile=state["sound"] + ".json",
                                            filetypes=[("Preset", "*.json")])
        if path:
            with open(path, "w", encoding="utf-8") as f:
                json.dump({"sound": state["sound"], "values": values()}, f, indent=2)
            status.set("Saved " + path)

    def load():
        path = filedialog.askopenfilename(filetypes=[("Preset", "*.json")])
        if not path:
            return
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
        if data.get("sound") in synth.SOUNDS:
            picker.set(data["sound"])
            state["sound"] = data["sound"]
            make_sliders()
        for key, value in data.get("values", {}).items():
            if key in state["vars"]:
                state["vars"][key].set(value)
        play()

    def choose_dir():
        path = filedialog.askdirectory(initialdir=out_dir.get())
        if path:
            out_dir.set(path)

    def export():
        build()
        path = os.path.join(out_dir.get(), file_name.get().strip() + ".ogg")
        if os.path.exists(path) and not messagebox.askyesno("Overwrite?", path + " exists. Overwrite it?"):
            return
        try:
            size = synth.export_ogg(state["y"], path)
        except Exception as error:
            messagebox.showerror("Export failed", str(error))
            return
        status.set("Exported %s (%d KB)" % (path, size // 1024))

    picker.bind("<<ComboboxSelected>>", pick)
    canvas.bind("<Configure>", lambda _e: draw())

    buttons = ttk.Frame(root, padding=8)
    buttons.pack(fill="x")
    for text, command in (("Play", play), ("Reset", reset), ("New seed", new_seed), ("Save preset", save), ("Load preset", load)):
        ttk.Button(buttons, text=text, command=command).pack(side="left", padx=3)
    export_row = ttk.Frame(root, padding=(8, 0, 8, 8))
    export_row.pack(fill="x")
    ttk.Label(export_row, text="File").pack(side="left")
    ttk.Entry(export_row, textvariable=file_name, width=20).pack(side="left", padx=4)
    ttk.Entry(export_row, textvariable=out_dir, width=46).pack(side="left", padx=4)
    ttk.Button(export_row, text="...", width=3, command=choose_dir).pack(side="left")
    ttk.Button(export_row, text="Export .ogg", command=export).pack(side="left", padx=6)
    ttk.Label(root, textvariable=status, padding=(8, 0, 8, 8)).pack(fill="x")

    make_sliders()
    if os.environ.get("SFX_WORKBENCH_SMOKE"):
        root.after(300, root.destroy)
    root.mainloop()
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--list", action="store_true")
    parser.add_argument("--export", choices=list(synth.SOUNDS))
    parser.add_argument("--name")
    parser.add_argument("--out", default=DEFAULT_OUT)
    parser.add_argument("--set", action="append")
    parser.add_argument("--preset")
    args = parser.parse_args()
    if args.list or args.export:
        return cli(args)
    return gui()


if __name__ == "__main__":
    sys.exit(main())
