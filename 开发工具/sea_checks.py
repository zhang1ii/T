"""Run the original MANA tests and the ocean/boat checks in a private user directory.

Import the project with Godot 4.8 first. No render rate is inferred from headless
runs. Use --graphics for real scene screenshots, not for performance measurements.
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BASE = {
    "checks": "SCENE CHECK  []", "pilot": "ROUTES ", "offshore": "OFFSHORE ",
    "fish_book": "FISH BOOK ", "fish_fight": "FIGHT ", "fish_model": "FISH RIG ",
    "fishing": "FISHING ", "story": "RESULT ", "tern": "TERN ", "beach": "RESULT ",
    "surf_motion": "SURF MOTION ", "surf": "SURF RESULT ", "surf_port": "SURF PORT ",
    "surf_rig": "RIG RESULT ", "cue": "muted true",
}
ADDED = {
    name: name.upper().replace("_", " ") + " "
    for name in ("ocean_swell", "ocean_grid", "ocean_fold", "ocean_lod", "ocean_fields", "ocean_columns", "water_pair",
                 "drift_navigation", "ocean_routes", "boat_motion", "boat_impact", "boat_wake", "boat_epoch",
                 "boat_camera", "boat_sight", "boat_scene", "boat_restore", "port_reflection", "surf_tricks", "surf_pose",
                 "surf_effects", "weather_system", "weather_fx", "ocean_audio", "pier_lighting", "wood_map")
}
FIXED = {"fishing", "story", "tern", "beach", "surf", "surf_port", "surf_rig", "boat_scene", "boat_restore"}
GRAPHICS = {k: BASE[k] for k in ("story", "tern", "surf", "surf_port")}
BENCH_SHOTS = {"ocean_gust": 3, "boat_occlusion": 30, "weather_views": 28, "surf_tricks_views": 24}
GRAPHICS.update(boat_scene=ADDED["boat_scene"], ocean_gpu="OCEAN GPU ", seat="seat 4 ", sun="image sea72 ",
                fishing_views="FISHING VIEWS ")
GRAPHICS.update({key: f"SEA shots {count} cases, 0 failures" for key, count in BENCH_SHOTS.items()})
IMAGE_COUNTS = {"seat": 4, "sun": 9, "boat_scene": 10, "fishing_views": 12, **BENCH_SHOTS}
PROBLEM = re.compile(r"\b[1-9]\d* (issues|problems|failed|failures|bumps)\b")


def run_case(executable, name, marker, root, graphics, env):
    folder = root / name
    folder.mkdir()
    log = folder / "stdout.txt"
    argv = [executable, "--path", str(ROOT), "--log-file", str(folder / "godot.log")]
    if graphics:
        argv += ["--resolution", "1600x900"]
    else:
        argv.append("--headless")
    if name == "water_pair":
        argv += ["--fixed-fps", "60"]
    elif name in FIXED or name in {"sun", "seat"}:
        argv += ["--fixed-fps", "30"]
    if name in BENCH_SHOTS:
        argv += ["--script", f"开发工具/{name}.gd"]
    elif name != "checks":
        argv += ["--script", f"开发工具/{name}_test.gd"]
    argv += ["--", "sandbox"]
    if name in BENCH_SHOTS:
        argv += ["shots", str(folder)]
    elif name == "checks":
        argv += ["checks"]
    elif name == "water_pair":
        argv += ["logic"]
    elif name in {"tern", "cue", "ocean_audio"} or (graphics and name != "ocean_gpu"):
        argv.append(str(folder))
    started = time.monotonic()
    with log.open("wb") as f:
        try:
            process = subprocess.run(argv, cwd=ROOT, env=env, stdout=f,
                                     stderr=subprocess.STDOUT, timeout=360)
            code = process.returncode
        except subprocess.TimeoutExpired:
            code = 124
    lines = log.read_text(encoding="utf-8", errors="replace").splitlines()
    result = next((s for s in reversed(lines) if s.startswith(marker)), "")
    errors = []
    for i, line in enumerate(lines):
        # macOS in a restricted sandbox can deny enumeration of system CAs.
        # Retain the raw message. Exempt only this specific startup call.
        if ('Condition "ret != noErr"' in line and i + 1 < len(lines)
                and "get_system_ca_certificates" in lines[i+1]):
            continue
        if "ERROR:" in line or line.startswith(("ISSUE ", "FAIL ", "OCEAN FAIL ")):
            errors.append(line)
    if name == "ocean_gpu" and "samples, RMS" not in result:
        errors.append("No completed GPU readback")
    pictures = list(folder.glob("*.png"))
    if graphics and name != "ocean_gpu" and not pictures:
        errors.append("No images")
    for p in pictures:
        if p.stat().st_size < 1024:
            errors.append("Invalid image " + p.name)
    if graphics and name in IMAGE_COUNTS and len(pictures) != IMAGE_COUNTS[name]:
        errors.append("Screenshot count mismatch")
    ok = code == 0 and not errors and bool(result) and not PROBLEM.search(result)
    elapsed = round(time.monotonic() - started, 2)
    print("OK" if ok else "FAIL", name, result, errors[:2] or "", flush=True)
    return dict(ok=ok, exit_code=code, seconds=elapsed, summary=result,
                diagnostics=errors[:20], screenshots=len(pictures))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot", help="Godot 4.8 executable")
    parser.add_argument("--output", type=Path, help="parent directory for a new test run")
    parser.add_argument("--graphics", action="store_true", help="run the real display suite")
    parser.add_argument("--only", nargs="+", help="select a subset of script names")
    args = parser.parse_args()
    executable = shutil.which(args.godot)
    if not executable:
        parser.error(f"Cannot find {args.godot}")
    cases = GRAPHICS if args.graphics else {**BASE, **ADDED}
    if args.only and not set(args.only).issubset(cases):
        parser.error(f"Choose from {list(cases)}")
    if args.output:
        args.output.mkdir(parents=True, exist_ok=True)
    root = Path(tempfile.mkdtemp(prefix="mana-check-", dir=args.output)).resolve()
    print(root, flush=True)
    home = root / "home"
    home.mkdir()
    env = dict(os.environ, HOME=str(home), CFFIXED_USER_HOME=str(home),
               XDG_DATA_HOME=str(home/"data"), XDG_CONFIG_HOME=str(home/"config"),
               XDG_CACHE_HOME=str(home/"cache"), APPDATA=str(home/"AppData"),
               LOCALAPPDATA=str(home/"LocalAppData"))
    results = {}
    for name in dict.fromkeys(args.only or cases):
        results[name] = run_case(str(Path(executable).resolve()), name, cases[name], root, args.graphics, env)
        (root / "summary.json").write_text(json.dumps(results, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")
    failed = [name for name, result in results.items() if not result["ok"]]
    print(f"{len(results) - len(failed)}/{len(results)} passed", failed)
    return int(bool(failed))


if __name__ == "__main__":
    raise SystemExit(main())
