"""Run a reproducible build and fail on missing sentinels or engine diagnostics."""
import argparse
import datetime
import os
from pathlib import Path
import re
import subprocess
import sys
import uuid

ROOT = Path(__file__).resolve().parents[1]
EVIDENCE = Path(os.environ.get("WANWEI_EVIDENCE",ROOT/"build")).resolve()
GODOT = ROOT.parents[1]/".tools/godot-4.8/Godot_v4.8-stable_win64_console.exe"
PROBES = {"check":"VOYAGE PASS failures=0","sea_trial":"SEA TRIAL PASS","recovery_test":"RECOVERY PASS",
          "journey":"JOURNEY PASS failures=0","sound_check":"SOUND PASS failures=0",
          "trail_test":"TRAIL PASS failures=0","fair_test":"FIVE FAIRS PASS imprints=31",
          "neighbor_test":"GUESTS PASS met=14 styles=15","doors_test":"STREETS PASS doors=12",
          "hill_test":"STREETS PASS doors=8"}
DIAGNOSTICS = re.compile(r"(?:ERROR:|SCRIPT ERROR|WARNING:|Failed to load|Shader compilation failed)", re.I)


def run(folder,label,cmd,expected=None):
    print("RUN",label,flush=True)
    user = folder.resolve()/"isolated_user"
    user.mkdir(exist_ok=True)
    env=os.environ.copy()
    for name in ("GODOT_USER_PATH","APPDATA","LOCALAPPDATA","XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME"):
        env[name]=str(user)
    proc = subprocess.run(cmd,cwd=ROOT,env=env,timeout=1200,stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT,encoding="utf-8",errors="replace",check=False)
    (folder/(label+".log")).write_text(proc.stdout,encoding="utf-8")
    if proc.returncode or DIAGNOSTICS.search(proc.stdout) or (expected and expected not in proc.stdout):
        issues = [s for s in proc.stdout.splitlines() if DIAGNOSTICS.search(s)]
        print("\n".join(issues[:6]), proc.stdout[-1200:],flush=True)
        raise SystemExit(f"FAIL {label} exit={proc.returncode} expected={expected}")
    print(proc.stdout.strip().splitlines()[-1:] if not expected else proc.stdout.strip().splitlines()[-1],flush=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("scripts",nargs="*",default=["check"])
    parser.add_argument("--godot",default=os.environ.get("GODOT_BIN",str(GODOT)))
    parser.add_argument("--import-first",action="store_true")
    parser.add_argument("--no-build",action="store_true")
    args = parser.parse_args()
    folder = EVIDENCE/("playtest-"+datetime.datetime.now(datetime.UTC).strftime("%H%M%S")+"-"+uuid.uuid4().hex[:6])
    folder.mkdir(parents=True)
    print(folder.name,flush=True)
    build = [sys.executable,"-X","utf8","tools/assemble.py"]
    engine = [args.godot,"--headless","--path","play"]
    if not args.no_build:
        run(folder,"assemble",build,"Verified ")
    if args.import_first:
        run(folder,"import",engine+["--editor","--quit"])
        if not args.no_build:
            run(folder,"metadata",build,"Verified ")
    for script in args.scripts:
        if script not in PROBES:
            parser.error("unknown test: "+script)
        timing = ["--max-fps","120"] if script=="sound_check" else ["--fixed-fps","60"]
        run(folder,script,engine+timing+["--quit-after","40000","--script",
                                  "res://voyage/"+script+".gd"],PROBES[script])


if __name__=="__main__":
    main()
