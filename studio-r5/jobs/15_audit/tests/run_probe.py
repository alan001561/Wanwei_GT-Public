"""在独立的最小工程中无窗口加载本组场景；不执行编辑器导入。"""
import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

BASE = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(BASE / "runtime"), str(BASE)]
from acceptance_runner import DIAGNOSTIC


def run(godot: Path, source: Path = BASE) -> dict:
    godot = godot.resolve(strict=True)
    runtime = source / "runtime" if (source / "runtime/project").is_dir() else source
    module = Path("districts/glass_tide/modules/15_audit")
    with tempfile.TemporaryDirectory(prefix="gt15_probe_", dir=BASE) as scratch:
        work = Path(scratch)
        project = work / "probe"
        user = work / "isolated"
        user.mkdir()
        (project / module).mkdir(parents=True)
        for name in ("module.gd", "module.tscn"):
            shutil.copyfile(runtime / "project" / module / name, project / module / name)
        shutil.copyfile(source / "tests/r5_probe.godot", project / "project.godot")
        shutil.copyfile(source / "tests/r5_probe.gd", project / "r5_probe.gd")
        env = os.environ.copy()
        for key in ("APPDATA", "LOCALAPPDATA", "GODOT_USER_PATH", "XDG_DATA_HOME",
                    "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "TEMP", "TMP", "TMPDIR"):
            env[key] = str(user)
        args = ["--headless", "--audio-driver", "Dummy", "--path", ".", "--quit-after", "90",
                "--script", "res://r5_probe.gd"]
        proc = subprocess.run([str(godot), *args], cwd=project, env=env, capture_output=True, timeout=45,
                              creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
                              text=True, encoding="utf-8", errors="replace")
        stdout = proc.stdout.replace(str(work), "<probe>")
        stderr = proc.stderr.replace(str(work), "<probe>")
        matches = [line[9:] for line in stdout.splitlines() if line.startswith("R5_PROBE ")]
        marker = json.loads(matches[0]) if len(matches) == 1 else {}
        passed = (proc.returncode == 0 and not DIAGNOSTIC.search(stdout + "\n" + stderr)
                  and marker.get("failures") == [] and marker.get("display") == "headless"
                  and marker.get("cycles") == 2 and marker.get("checks") == 48)
        return {"status": "pass" if passed else "fail", "engine": godot.name, "args": args,
                "exit": proc.returncode, "marker": marker, "stdout": stdout, "stderr": stderr}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    result = run(parser.parse_args().godot)
    print(json.dumps(result, ensure_ascii=False, indent=2))
    raise SystemExit(0 if result["status"] == "pass" else 1)
