"""Run the coast probes in a private copy, with a private Godot profile."""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

TOOLS = Path(__file__).resolve().parent
ROOT = TOOLS.parents[1]
OUT = ROOT / "build/coast-r5"
BASE = ROOT / "play"
EXE = ROOT.parents[1] / ".tools/godot-4.8/Godot_v4.8-stable_win64_console.exe"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("mode", choices=["baseline", "still", "validate", "compile", "stress",
                                         "original", "walk", "cold", "render", "stream"])
    parser.add_argument("name")
    parser.add_argument("--godot", type=Path, default=EXE)
    parser.add_argument("--base",type=Path,default=BASE)
    parser.add_argument("--shots", default="")
    args = parser.parse_args()
    assert re.fullmatch(r"[a-zA-Z0-9_-]+", args.name)
    result = OUT / args.name
    result.mkdir(parents=True, exist_ok=False)
    app = result / "snapshot"
    base=args.base.resolve(strict=True)
    if result.is_relative_to(base) or not (base/"project.godot").is_file():
        parser.error("需要独立的 Godot 项目")
    shutil.copytree(base,app,ignore=shutil.ignore_patterns(".godot"))
    profile = result / "profile"
    profile.mkdir(exist_ok=True)
    env = dict(os.environ,**{k:str(profile) for k in
               ("APPDATA","LOCALAPPDATA","GODOT_USER_PATH","XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME")})
    cmd = [str(args.godot.resolve()), "--path", str(app), "--audio-driver", "Dummy",
           "--log-file", str(result / "godot.log")]
    if args.mode in ("compile", "cold"):
        cmd += ["--headless", "--editor", "--quit"]
    else:
        imported=subprocess.run(cmd[:-2]+["--headless","--import"],cwd=app,env=env,
                                capture_output=True,timeout=420)
        log=imported.stdout+b"\n"+imported.stderr
        (result/"import.log").write_bytes(log)
        if imported.returncode or re.search(rb"ERROR:|WARNING:|SCRIPT ERROR|SHADER ERROR",log):
            sys.exit("海岸独立冷导入失败")
        if args.mode in ("validate", "walk"):
            cmd += ["--headless"]
        else:
            cmd += ["--position","-1800,-1400","--resolution", "1280x720", "--disable-vsync", "--windowed"]
        cmd += ["--script", str(TOOLS / "probe.gd"), "--", args.mode,
                str(result), args.shots]
    print(subprocess.list2cmdline(cmd), flush=True)
    proc = subprocess.run(cmd, cwd=app, env=env, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT, timeout=300)
    text = proc.stdout.decode("utf-8", "replace")
    (result / "console.log").write_text(text, encoding="utf-8")
    print(text[-4000:])
    if proc.returncode or re.search(r"ERROR:|WARNING:|SCRIPT ERROR|SHADER ERROR", text):
        sys.exit(proc.returncode or 2)
    if args.mode not in ("compile", "cold") and "COAST PASS" not in text:
        sys.exit(3)


if __name__ == "__main__":
    main()
