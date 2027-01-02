#!/usr/bin/env python3
"""Drills: short battles with a commander's orders written down, to see what the men really do.

  scripts/drill.py                 all of drills/drills.json; print only what changed since the baseline
  scripts/drill.py hold redirect   only drills whose name contains one of these
  scripts/drill.py --full          print everything
  scripts/drill.py --save          make this run the baseline
  scripts/drill.py --favorite      the same drills on the build you kept (scripts/favorite.sh keep)
  scripts/drill.py --look hold     pictures of one drill, one sheet (headless sway, never your screen)
  scripts/drill.py --report DIR    play a kept F9 moment again and compare full state

No model is called and nothing goes to your battle logs. A number that changed is a question to
look at, not a pass or a fail, and none of it says the game is fun. The design is Codex's:
docs/audit/2026-12-29-codex-proving-ground.md. How to work with it: docs/PIPELINE.md.
"""
import argparse, concurrent.futures, json, os, shutil, subprocess, sys, tempfile, time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FIGHT = ROOT / "fight"
DRILLS = ROOT / "drills" / "drills.json"
BASE = ROOT / "drills" / "baseline.json"
GODOT = os.environ.get("GODOT", "godot")
sys.path.insert(0, str(Path(__file__).resolve().parent))
import report as report_mod


def env(tmp):
    return {**os.environ, "TOWERS_NO_MODELS": "1", "XDG_DATA_HOME": str(tmp)}


def ensure_imported(tmp):
    """A fresh worktree has no class cache: godot then prints parse errors and never quits."""
    cache = FIGHT / ".godot" / "global_script_class_cache.cfg"
    newest = max(p.stat().st_mtime for p in FIGHT.glob("*.gd"))
    if not cache.exists() or cache.stat().st_mtime < newest:
        subprocess.run([GODOT, "--headless", "--path", str(FIGHT), "--import"],
                       env=env(tmp), capture_output=True, timeout=600)
        if cache.exists():
            os.utime(cache)


def command(d, plan_file, tmp, extra=()):
    red = d.get("red", "res://armies/wall.json")
    blue = d.get("blue", "res://armies/hammer.json")
    return [*extra, "--captains", f"--seed={d.get('seed', 7)}", f"--map={d.get('map', 'meadow')}",
            f"--general={d.get('general', 'none')}", f"--drill={plan_file}", red, blue]


def run(name, d):
    with tempfile.TemporaryDirectory(prefix="towers-drill-") as tmp:
        plan = Path(tmp) / "plan.json"
        plan.write_text(json.dumps(d))
        cmd = [GODOT, "--headless", "--path", str(FIGHT), "--fixed-fps", "30", "--",
               *command(d, plan, tmp, ["--quick"])]
        try:
            out = subprocess.run(cmd, env=env(tmp), capture_output=True, text=True, timeout=300)
        except subprocess.TimeoutExpired:
            return name, {"error": "did not finish in 300 s"}
    text = out.stdout + out.stderr
    errors = [line for line in text.splitlines() if "ERROR" in line]
    for line in text.splitlines():
        if line.startswith("DRILL "):
            got = json.loads(line[6:])
            if errors:
                got["error"] = f"{len(errors)} errors, first: {errors[0]}"
            return name, got
    return name, {"error": errors[0] if errors else "no result"}


def flat(got):
    out = {}
    for key, value in got.items():
        if key == "companies":
            for company, row in value.items():
                out[company] = " ".join(f"{k}={v}" for k, v in row.items())
        else:
            out[key] = json.dumps(value) if isinstance(value, dict) else str(value)
    return out


def show(name, got, old, full):
    new, was = flat(got), flat(old) if old else {}
    lines = []
    for key, value in new.items():
        if full or (old and was.get(key) != value) or key == "error":
            lines.append(f"  {key}: {value}")
            if old and not full and key in was:
                lines.append(f"    was: {was[key]}")
    lines += [f"  gone: {key}" for key in was if key not in new]
    if not old:
        print(f"{name}: new" + ("" if full or lines else " (no baseline yet)"))
    elif not lines:
        print(f"{name}: same")
        return
    else:
        print(f"{name}:")
    print("\n".join(lines), end="\n" if lines else "")


def look(name, d, out_dir):
    """Draw it under a headless sway, one picture per time in "shots", and lay them on one sheet."""
    out_dir.mkdir(parents=True, exist_ok=True)
    for old in out_dir.glob("v2-*.png"):
        old.unlink()
    seconds = float(d.get("seconds", 30))
    d = {**d, "shots": d.get("shots") or [round(seconds * i / 6, 1) for i in range(1, 7)],
         "camera": d.get("camera", "commander"), "seconds": seconds + 2}
    with tempfile.TemporaryDirectory(prefix="towers-look-") as tmp:
        t = Path(tmp)
        os.chmod(t, 0o700)
        plan = t / "plan.json"
        plan.write_text(json.dumps(d))
        conf = t / "sway.conf"
        conf.write_text("output * resolution 1280x720\n")
        senv = {**env(t), "XDG_RUNTIME_DIR": str(t), "WLR_BACKENDS": "headless", "WLR_LIBINPUT_NO_DEVICES": "1"}
        for key in ("WAYLAND_DISPLAY", "DISPLAY", "SWAYSOCK"):
            senv.pop(key, None)
        sway = subprocess.Popen(["sway", "-c", str(conf)], env=senv, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        try:
            for _ in range(50):
                sockets = [p for p in t.glob("wayland-*") if not p.name.endswith(".lock")]
                if sockets:
                    break
                time.sleep(0.2)
            else:
                sys.exit("sway did not start; nothing was drawn")
            cmd = [GODOT, "--display-driver", "wayland", "--path", str(FIGHT), "--resolution", "1280x720", "--",
                   *command(d, plan, t, [f"--shot={out_dir}"])]
            game = subprocess.Popen(cmd, env={**senv, "WAYLAND_DISPLAY": sockets[0].name},
                                    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            # a drawn godot can stay up after quit() here, so stop it once the last picture is written
            end = time.time() + 600
            while game.poll() is None and time.time() < end and len(list(out_dir.glob("v2-*.png"))) < len(d["shots"]):
                time.sleep(1)
            time.sleep(2)
            game.kill()
            game.wait()
        finally:
            sway.terminate()
            sway.wait(timeout=20)
    pics = sorted(out_dir.glob("v2-*.png"), key=lambda p: int(p.stem[3:]))
    if not pics:
        sys.exit("no pictures came out")
    sheet = out_dir / f"{name}-sheet.png"
    subprocess.run(["montage", *map(str, pics), "-tile", "2x", "-geometry", "640x360+2+2", str(sheet)], check=True)
    print(sheet)


def from_report(folder):
    """A kept moment: the same armies, seed and orders, run up to the tick F9 was pressed."""
    rep = report_mod.load_report(folder)
    if not isinstance(rep.get("armies"), list) or len(rep["armies"]) < 2 or not isinstance(rep.get("inputs"), list):
        print(report_mod.format_explanation(report_mod.explain_report(rep)))
        return 2
    if report_mod._num(rep.get("tick")) and int(rep["tick"]) > 120:
        capture_at = max(0.0, int(rep["tick"]) * report_mod.TICK_S - 4.0 - 1e-4)
    elif report_mod._num(rep.get("seconds")):
        capture_at = max(0.0, float(rep["seconds"]) - 1e-4)
    else:
        print(report_mod.format_explanation(report_mod.explain_report(rep)))
        return 2
    with tempfile.TemporaryDirectory(prefix="towers-report-") as tmp:
        t = Path(tmp)
        files = []
        for i, army in enumerate(rep["armies"]):
            files.append(t / f"{i}.json")
            files[i].write_text(json.dumps({**army, "advance_after": army.get("advance_after", 0)}))
        (t / "inputs.json").write_text(json.dumps({"inputs": rep["inputs"]}))
        d = {"seed": rep["seed"], "map": rep["map"], "red": str(files[0]), "blue": str(files[1]),
             "capture_at": capture_at, "seconds": capture_at + 0.5, "where": True}
        plan = t / "plan.json"
        plan.write_text(json.dumps(d))
        cmd = [GODOT, "--headless", "--path", str(FIGHT), "--fixed-fps", "30", "--", "--quick",
               f"--seed={d['seed']}", f"--map={d['map']}", f"--size={rep['size']}",
               f"--replay={t / 'inputs.json'}", f"--drill={plan}", d["red"], d["blue"]]
        out = subprocess.run(cmd, env=env(t), capture_output=True, text=True, timeout=600)
        kept = None
        for line in out.stdout.splitlines():
            if line.startswith("KEPT "):
                p = Path(line[5:].strip()) / "report.json"
                if p.exists():
                    kept = json.loads(p.read_text())
    if kept is None:
        print("INCOMPLETE: replay produced no capture report.json; refusing headcount-only verdict")
        return 2
    res = report_mod.compare_reports(rep, kept, replay_echoes_inputs=False)
    print(f"replay of t={rep.get('seconds', capture_at):.2f} s (tick {rep.get('tick')}, build {rep.get('build')})")
    print(report_mod.format_diagnosis(res))
    return report_mod.exit_code(res["verdict"])


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("names", nargs="*")
    ap.add_argument("--full", action="store_true")
    ap.add_argument("--save", action="store_true")
    ap.add_argument("--look", action="store_true")
    ap.add_argument("--report")
    ap.add_argument("--favorite", action="store_true")
    ap.add_argument("--out", default=str(ROOT / "drills" / "pictures"))
    ap.add_argument("-j", type=int, default=min(6, max(2, (os.cpu_count() or 4) // 2)))
    a = ap.parse_args()
    global FIGHT
    if a.favorite:
        data = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share")
        FIGHT = data / "towers-favorite" / "fight"
        if not (FIGHT / "drill.gd").exists():
            sys.exit("no kept build that knows drills: scripts/favorite.sh keep")
        a.out = a.out + "-favorite"
        if a.save:
            sys.exit("the baseline is the newest build's, not the favorite's")
    with tempfile.TemporaryDirectory(prefix="towers-import-") as tmp:
        ensure_imported(tmp)
    if a.report:
        sys.exit(from_report(a.report))
    every = json.loads(DRILLS.read_text())
    picked = {k: v for k, v in every.items() if not a.names or any(n in k for n in a.names)}
    if not picked:
        sys.exit("no drill of that name: " + ", ".join(every))
    if a.look:
        for name, d in picked.items():
            look(name, d, Path(a.out) / name)
        return
    old = json.loads(BASE.read_text()) if BASE.exists() else {}
    began = time.time()
    # Longest sim first so fumbling/fumbling-ford/bridge do not start at the end as a tail.
    ordered = sorted(picked.items(), key=lambda kv: -float(kv[1].get("seconds", 40)))
    with concurrent.futures.ThreadPoolExecutor(max_workers=a.j) as pool:
        results = dict(pool.map(lambda kv: run(*kv), ordered))
    for name in picked:
        show(name, results[name], old.get(name), a.full)
    if a.save:
        BASE.write_text(json.dumps({**old, **results}, indent=1, sort_keys=True) + "\n")
        print("baseline saved")
    print(f"{len(results)} drills in {time.time() - began:.0f} s")
    if any("error" in got for got in results.values()):
        sys.exit(1)


if __name__ == "__main__":
    main()
