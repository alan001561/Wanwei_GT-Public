"""Unpublished, isolated snapshots for art reviews during parallel production."""
import argparse
import hashlib
import json
from pathlib import Path
import uuid

import assemble
from playtest import GODOT, EVIDENCE, run, PROBES


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot",default=GODOT)
    parser.add_argument("--festivals",action="store_true")
    parser.add_argument("--capture",action="store_true")
    parser.add_argument("--camera",type=Path)
    parser.add_argument("tests",nargs="*")
    args = parser.parse_args()
    folder = EVIDENCE/("review-"+uuid.uuid4().hex[:9])
    project = folder/"snapshot"
    project.mkdir(parents=True)
    print(folder.name,flush=True)
    files=[]
    for owner,rel,path in sorted(assemble.sources()):
        # The orchard and the market share the bridge footprint; their
        # scripts are no longer optional, even during an isolated review.
        if path.is_symlink() or not (project/rel).resolve().is_relative_to(project):
            raise ValueError(path)
        (project/rel).parent.mkdir(exist_ok=True,parents=True)
        data=assemble.contents(path)
        (project/rel).write_bytes(data)
        files.append(dict(owner=owner,path=rel.as_posix(),bytes=len(data),sha256=hashlib.sha256(data).hexdigest()))
    # Bind the snapshot to its own survey. A review is never a release.
    manifest=dict(contract="GT-1.1",owner="01_assembly",version="review",files=files,
                  tests=[],pending=["review-only"],hydrography=assemble.hydrography())
    (project/"ready.json").write_text(json.dumps(manifest),encoding="utf-8")
    engine = [args.godot,"--path",str(project)]
    run(folder,"import",engine+["--headless","--editor","--quit"])
    for test in args.tests:
        if test not in PROBES:
            parser.error("unknown probe "+test)
        timing = ["--max-fps","120"] if test=="sound_check" else ["--fixed-fps","60"]
        run(folder,test,engine+["--headless",*timing,"--quit-after","40000",
                                "--script","res://voyage/"+test+".gd"],PROBES[test])
    if args.capture or args.camera:
        engine+=["--position","-1800,-1400","--resolution","1280x720","--audio-driver","Dummy"]
        if args.camera:
            run(folder,"camera",engine+["--script",str(args.camera.resolve()),"--",str(folder)],"REVIEW PASS")
        else:
            run(folder,"capture",engine+["--quit-after","250","--","--capture"])
            assert len(list((folder/"captures").glob("view*.png")))==13


if __name__=="__main__":
    main()
