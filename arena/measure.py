"""Scale measurement command for 50 / 100 / 200 soldiers per side.

WRITTEN BUT NOT RUN during development — run manually when profiling hardware.

Measures:
  - simulated ticks per wall second
  - frame/tick time spikes (p50, p95, p99, max ms)
  - peak memory (OS RSS high-water mark + Godot static peak memory when reported)
  - first-contact order delay placeholder / hook

    python3 -m arena.measure
    python3 -m arena.measure --sizes 50,100,200 --mode headless --seconds 45
    python3 -m arena.measure --sizes 50,100,200 --mode both --out measure.json
"""
import argparse
import json
import subprocess
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FIGHT = ROOT / "fight"


def _build_army(name, count, team_tag):
    """Build a valid balanced army JSON with exactly `count` soldiers per side."""
    shares = [
        ("shield", 0.24, 0.0, 8.0, 1.05, "line_shield"),
        ("pike", 0.20, 0.0, 9.5, 1.05, "line_pike"),
        ("sword", 0.20, -10.0, 10.5, 1.25, "flank_sword"),
        ("archer", 0.20, 0.0, 16.0, 1.6, "bows"),
        ("horse", 0.16, 16.0, 13.0, 1.9, "riders"),
    ]
    units = []
    remaining = count
    for i, (kind, frac, x, z, gap, group) in enumerate(shares):
        n = remaining if i == len(shares) - 1 else max(1, round(count * frac))
        if n > remaining:
            n = remaining
        if n <= 0:
            continue
        remaining -= n
        # Split into <=40 chunks to match fight.gd / fightroom.py entry bounds.
        chunk_idx = 0
        left = n
        while left > 0:
            take = min(40, left)
            left -= take
            chunk_idx += 1
            units.append({
                "type": kind,
                "group": f"{group}_{chunk_idx}" if chunk_idx > 1 else group,
                "x": x,
                "z": z + (chunk_idx - 1) * 2.5,
                "count": take,
                "gap": gap,
            })
    return {
        "commander": f"{name} ({team_tag})",
        "says": f"Scale measurement army ({count} a side).",
        "expects": "Steady tick measurement.",
        "advance_after": 2,
        "units": units,
        "rules": [
            {"who": "all", "do": "advance"},
        ],
    }


def _read_vm_hwm_kb(pid):
    try:
        for line in Path(f"/proc/{pid}/status").read_text().splitlines():
            if line.startswith("VmHWM:"):
                return int(line.split()[1])
    except (OSError, ValueError, IndexError):
        return None
    return None


def _parse_measure(stdout):
    for line in stdout.splitlines():
        if line.startswith("MEASURE "):
            try:
                return json.loads(line.removeprefix("MEASURE ").strip())
            except ValueError:
                return {"raw": line}
    return None


def run_one(godot_cmd, size, mode, seconds, seed):
    with tempfile.TemporaryDirectory(prefix=f"towers-measure-{size}-") as tmp:
        red = Path(tmp) / f"red_{size}.json"
        blue = Path(tmp) / f"blue_{size}.json"
        red.write_text(json.dumps(_build_army("Red Measure", size, "red")))
        blue.write_text(json.dumps(_build_army("Blue Measure", size, "blue")))
        cmd = [godot_cmd]
        if mode == "headless":
            cmd += ["--headless", "--fixed-fps", "30"]
        cmd += [
            "--path", str(FIGHT),
            "--",
            "--quick",
            f"--seed={seed}",
            "--map=meadow",
            f"--size={'large' if size >= 200 else 'medium'}",
            f"--measure={seconds}",
            str(red),
            str(blue),
        ]
        t0 = time.monotonic()
        proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        peak_kb = None
        while proc.poll() is None:
            hwm = _read_vm_hwm_kb(proc.pid)
            if hwm is not None:
                peak_kb = max(peak_kb or 0, hwm)
            time.sleep(0.1)
        out, err = proc.communicate()
        wall_s = round(time.monotonic() - t0, 3)
        parsed = _parse_measure(out)
        return {
            "per_side": size,
            "total_men": size * 2,
            "mode": mode,
            "seed": seed,
            "seconds_cap": seconds,
            "returncode": proc.returncode,
            "wall_s": wall_s,
            "os_peak_rss_mb": round(peak_kb / 1024.0, 2) if peak_kb is not None else None,
            "godot_measure": parsed,
            "stderr_tail": err.splitlines()[-5:] if err else [],
        }


def main():
    parser = argparse.ArgumentParser(prog="python3 -m arena.measure")
    parser.add_argument("--sizes", default="50,100,200", help="comma-separated soldiers per side")
    parser.add_argument("--mode", choices=("headless", "rendered", "both"), default="headless")
    parser.add_argument("--seconds", type=int, default=45, help="battle seconds cap per run")
    parser.add_argument("--seed", type=int, default=7)
    parser.add_argument("--godot", default="godot", help="Godot executable name or path")
    parser.add_argument("--out", type=Path, help="optional JSON output file")
    args = parser.parse_args()

    sizes = [int(s.strip()) for s in args.sizes.split(",") if s.strip()]
    modes = ("headless", "rendered") if args.mode == "both" else (args.mode,)
    results = []
    for mode in modes:
        for size in sizes:
            print(f"Measuring {size} a side ({mode}, cap {args.seconds}s, seed {args.seed})...", flush=True)
            row = run_one(args.godot, size, mode, args.seconds, args.seed)
            results.append(row)
            gm = row.get("godot_measure") or {}
            print(
                f"  rc={row['returncode']} wall={row['wall_s']}s "
                f"tps={gm.get('ticks_per_sec')} "
                f"p99_ms={gm.get('frame_p99_ms')} max_ms={gm.get('frame_max_ms')} "
                f"rss_mb={row['os_peak_rss_mb']} static_peak_mb={gm.get('static_peak_mb')}"
            )
    payload = {"results": results}
    if args.out:
        args.out.write_text(json.dumps(payload, indent=2))
        print(f"Wrote {args.out}")


if __name__ == "__main__":
    main()
