"""R5: validate the exact shipped game and exercise it with a clean user profile."""
from pathlib import Path, PurePosixPath
import hashlib
import json
import os
import re
import subprocess
import sys
import time

READY = "01c74f8b3c67f4f60d277f3b4776192cc45f0c0bedd18705a02b6c533656c897"
CASES = {
    "import": None,
    "check": r"VOYAGE PASS failures=0\b",
    "journey": r"JOURNEY PASS failures=0\b",
    "sea_trial": r"SEA TRIAL PASS\b",
    "recovery_test": r"RECOVERY PASS cases=[1-9][0-9]* failures=0\b",
}
BAD = re.compile(r"ERROR:|WARNING:|SCRIPT ERROR|SHADER ERROR|FAILED TO LOAD|CANNOT OPEN|MISSING RESOURCE", re.I)


def require(test, reason):
    if not test:
        raise RuntimeError(reason)


def checksum(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def verify(play, fresh=True):
    require(play.is_dir() and not play.is_symlink(), "invalid game directory")
    actual = set()
    for path in play.rglob("*"):
        rel = path.relative_to(play).as_posix()
        require(not path.is_symlink() and not getattr(path, "is_junction", lambda: False)(),
                "linked entry")
        if path.is_file():
            require(path.stat().st_nlink == 1, "shared files")
            if fresh or not rel.startswith(".godot/"):
                actual.add(rel)
        else:
            require(path.is_dir(), "special file")
    manifest = play / "ready.json"
    require(checksum(manifest) == READY, "different release manifest")
    meta = json.loads(manifest.read_bytes())
    require(meta["version"] == "2.2.0" and not meta["pending"], "not ready")
    names = {"ready.json"}
    total = 0
    for item in meta["files"]:
        rel = item["path"]
        require(rel in actual and rel not in names and ".." not in PurePosixPath(rel).parts,
                "missing or repeated file")
        path = play / rel
        require(path.stat().st_size == item["bytes"] and checksum(path) == item["sha256"],
                "wrong game file")
        names.add(rel)
        total += item["bytes"]
    require(len(names) == 1227 and total == 298466132 and actual == names, "unexpected inventory")
    print("FILES PASS", len(names) - 1, "bytes", total, flush=True)


def run(engine, play, output, before=None):
    verify(play)
    output.mkdir(parents=True, exist_ok=False)
    user = output / "profile"
    user.mkdir()
    # Windows Known Folders must still resolve. Only redirect application data,
    # cache and scratch space; an empty fake profile breaks system folder lookup.
    env = {k: v for k, v in os.environ.items()
           if k.upper() in {"PATH", "SYSTEMROOT", "WINDIR", "COMSPEC", "LANG", "LC_ALL",
                            "HOME", "USERPROFILE", "HOMEDRIVE", "HOMEPATH", "PATHEXT"}}
    for k in ("APPDATA", "LOCALAPPDATA", "GODOT_USER_PATH",
              "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "TEMP", "TMP", "TMPDIR"):
        env[k] = str(user)
    for case, expected in CASES.items():
        if before:
            before(case)
        log = output / (case + ".log")
        args = [str(engine), "--headless", "--audio-driver", "Dummy", "--path", str(play),
                "--log-file", str(log)]
        if case == "import":
            args += ["--import", "--max-fps", "30"]
        else:
            args += ["--fixed-fps", "60", "--script", f"res://voyage/{case}.gd"]
        start = time.monotonic()
        result = subprocess.run(args, cwd=output, env=env, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, timeout=170,
                                creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        data = result.stdout.decode("utf-8", "replace")
        (output / (case + ".txt")).write_bytes(result.stdout)
        entries = (data + "\n" + log.read_text(encoding="utf8", errors="replace")).splitlines()
        diagnostics = [entry for entry in entries if BAD.search(entry)]
        print(case, "exit", result.returncode, "diagnostics", len(diagnostics),
              "seconds", round(time.monotonic() - start, 2), flush=True)
        if diagnostics:
            # The CI checkout contains public game files only. Show a small,
            # bounded sample, never a log dump or a workflow command.
            for line in list(dict.fromkeys(diagnostics))[:5]:
                sample = line.replace(str(play), "<game>").replace(str(output), "<temporary>")
                sample = sample.replace("::", ":").replace("##[", "[")
                if not re.search(r"(?:@|\b[a-z]:[\\/]|/home/|token|secret|password|key=)", sample, re.I):
                    print("R5-CI " + re.sub(r"[^\x20-\x7e]", "?", sample)[:200], flush=True)
            native = set()
            for entry in entries:
                location = re.search(r"\bat: ([A-Za-z0-9_]+) \(([a-z0-9_/.-]+\.cpp:\d+)\)", entry)
                if location and not location[2].startswith(("/", ".")):
                    native.add((location[1], location[2]))
            for method, source in sorted(native)[:6]:
                print("R5-CI location", method, source, flush=True)
        require(not result.returncode and not diagnostics, "game diagnostics: " + case)
        if expected:
            found = re.search("^" + expected + ".*$", data, re.M)
            require(found, "no success marker: " + case)
            print(found[0][:150], flush=True)
    verify(play, fresh=False)
    print("R5 RESTORE PASS", flush=True)


if __name__ == "__main__":
    run(*(Path(arg).absolute() for arg in sys.argv[1:]))
