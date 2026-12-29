"""Bootstrap a changed terrain source without trusting or editing last release."""
import argparse
import json
import os
from pathlib import Path
import tempfile
import uuid
import numpy as np
from coast import bake

import assemble
import atlas
from playtest import GODOT, ROOT, EVIDENCE, run
from survey_input import PLAN_FILE, read, sites


def stage(path):
    seen = set()
    for owner, rel, source in sorted(assemble.sources()):
        if source.is_relative_to(atlas.OUT):
            continue  # No dependency on a stale survey or even a working play/.
        if any(part.startswith(".") for part in rel.parts) or source.suffix in {".tmp",".log",".bak"}:
            continue
        key = rel.as_posix().casefold()
        if key in seen or source.is_symlink() or not source.resolve().is_relative_to(ROOT/"jobs"/owner):
            raise ValueError(f"重复或不安全的采样源件 {rel}")
        seen.add(key)
        dest = path/rel
        if not dest.resolve().is_relative_to(path):
            raise ValueError(f"采样目标越界 {rel}")
        dest.parent.mkdir(exist_ok=True,parents=True)
        dest.write_bytes(assemble.contents(source))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot",default=os.environ.get("GODOT_BIN",str(GODOT)))
    args = parser.parse_args()
    folder = EVIDENCE/("survey-"+uuid.uuid4().hex[:12])
    samples = folder/"samples"
    samples.mkdir(parents=True)
    print(folder.name,flush=True)
    expected = len(sites(read(PLAN_FILE)))
    with tempfile.TemporaryDirectory(dir=folder,prefix="import-") as tmp:
        stage(Path(tmp))
        engine = [args.godot,"--headless","--path",tmp]
        run(folder,"import",engine+["--editor","--quit"])
        rims = folder/"rims.json"
        run(folder,"survey",engine+["--script",str(ROOT/"tools/survey.gd"),"--",str(samples),str(rims)],
            f"SURVEY PASS samples={expected}")
    install(folder)


def install(folder):
    samples=folder/"samples"
    rims=folder/"rims.json"
    def coastline(candidate):
        borders = {k: np.array(v) for k,v in read(rims).items()}
        if set(borders)!={"02","06","07","08"} or any(not np.isfinite(v).all() for v in borders.values()):
            raise ValueError("缺少实测沿岸剖面")
        data, report = bake.bake(borders,candidate)
        (folder/"bake.json").write_text(json.dumps(report,indent=2),encoding="utf-8")
        return bake.TARGET/"shoals.bin",data
    atlas.pack(samples,coastline=coastline)


if __name__=="__main__":
    main()
