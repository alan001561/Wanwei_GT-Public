"""Read-only, full-grid audit against the measured mesh edges dumped by probe.gd."""
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
SURVEY = ROOT / "jobs/01_assembly/survey"
BUILD = ROOT / "build/coast-r5"


def sha(b):
    return hashlib.sha256(b).hexdigest()


def survey(source=None):
    root = SURVEY if source is None else source
    raw = (root / "tiles_index.json").read_bytes()
    table = json.loads(raw)
    assert (table["tile_size_m"], table["height_sampling_m"]) == (256, 1)
    sources = {"tiles_index.json": sha(raw)}
    tiles, heights = {}, {}
    for i, t in enumerate(table["tiles"]):
        c = t["ix"], t["iz"]
        assert c == (i % 128, i // 128) and t["id"] == "x%03d_z%03d" % c
        tiles[c] = t
        if t["source"] == "open":
            continue
        assert t["path"] == "tiles/" + t["id"]
        rel = t["path"] + "/height_mm.i32"
        f = (root / rel).read_bytes()
        sources[rel] = sha(f)
        assert len(f) == 257 * 257 * 4 and sha(f) == t["height_sha256"]
        heights[c] = np.frombuffer(f, "<i4").reshape(257, 257)
    assert len(tiles) == 16384
    aprons = {c for c, t in tiles.items() if t["source"] == "apron"}
    sites = {c for c, t in tiles.items() if t["source"] == "site"}
    ring = {(x+i, z+j) for x, z in sites for i in (-1, 0, 1) for j in (-1, 0, 1)} - sites
    assert aprons == ring
    grid = (root / "sea_lattice.i32").read_bytes()
    sources["sea_lattice.i32"] = sha(grid)
    assert sha(grid) == table["sea"]["sha256"]
    return tiles, heights, sorted(aprons), sources, np.frombuffer(grid, "<i4").reshape(513, 513)


def edge(a, side):
    return (a[:, 0], a[:, -1], a[0, :], a[-1, :])[side]


DIRS = ((-1, 0), (1, 0), (0, -1), (0, 1))


def real_rim(points, key, side):
    x, z = (np.array(key)-64)*256
    axis = side // 2
    fixed = [x, z][axis] + 256*(side % 2)
    row = points[points[:, axis] == fixed]
    start = [z, x][axis]
    row = row[row[:, 1-axis].argsort()]
    along = row[:, 1-axis]-start
    assert along[0] <= 0 and along[-1] >= 256
    return np.stack([np.interp(np.arange(257), along, r) for r in row[:, 2:].T], axis=1)


def deep(mm, key, side):
    x, z = np.array(key)*256
    u = x + (np.arange(257) if side >= 2 else 256*(side % 2))
    v = z + (np.arange(257) if side < 2 else 256*(side % 2))
    i, j = u//64, v//64
    t = np.clip(((u+v) % 64 - 1)/62, 0, 1)
    t = t*t*(3-2*t)
    return -np.rint(mm[j, i]*(1-t) + mm[j+int(side < 2), i+int(side >= 2)]*t)


def audit(rims, out, snapshot):
    tiles, heights, aprons, sources, sea = survey(snapshot)
    assert sources["tiles_index.json"] == sha((SURVEY/"tiles_index.json").read_bytes()), "过期快照"
    boundaries = Counter()
    errors = {id_: [] for id_ in rims}
    summary = []
    for x, z in aprons:
        key = x, z
        t, a = tiles[key], heights[key]
        summary.append([t["id"], t["owner"], int(a.min()), int(a.max()), int((a > 0).sum())])
        for side, (dx, dz) in enumerate(DIRS):
            other = x+dx, z+dz
            kind = tiles[other]["source"]
            if kind == "apron" and key > other:
                continue
            boundaries[kind] += 1
            b = edge(a, side)
            compare = deep(sea, key, side) if kind == "open" else edge(heights[other], side ^ 1)
            assert np.array_equal(b, compare), (key, other)
            if kind == "site" and t["owner"] in rims:
                rim = real_rim(rims[t["owner"]], key, side)
                errors[t["owner"]].extend(abs(b * .001 - rim[:, 0]))
    differences = {id_: dict(max_m=max(e), over_1cm=int((np.array(e) > .01).sum()),
                             over_10cm=int((np.array(e) > .1).sum())) for id_, e in errors.items()}
    report = dict(sources=sources, apron=summary, unique_edges=boundaries, samples=257*sum(boundaries.values()),
                  positive_tiles=sum(r[3] > 0 for r in summary), rim_gap_before_stitch=differences)
    out.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(boundaries, report["samples"], report["positive_tiles"], differences)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("directory", type=Path, help="coast-r5 result with rims.json")
    args = p.parse_args()
    d = args.directory.resolve()
    assert d.is_relative_to(BUILD)
    audit({k: np.array(v) for k, v in json.loads((d / "rims.json").read_bytes()).items()}, d / "survey.json",d/"snapshot")
