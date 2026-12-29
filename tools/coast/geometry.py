"""Independent checks on the ArrayMesh buffers actually emitted in Godot."""
import argparse
from collections import defaultdict
import json

import numpy as np
from survey import BUILD, DIRS, edge, real_rim, survey


def read_mesh(path, key):
    data = path.read_bytes()
    nv, ni, join = map(int, np.frombuffer(data, "<u4", 3))
    assert len(data) == 12+nv*24+ni*4 and join % 3 == ni % 3 == 0
    vectors = np.frombuffer(data, "<f4", nv*6, 12).reshape(2, nv, 3).astype(float)
    v, n = vectors
    v[:, [0, 2]] -= (np.array(key)-64)*256
    idx = np.frombuffer(data, "<i4", ni, 12+nv*24)
    assert np.isfinite(vectors).all() and abs(np.linalg.norm(n, axis=1)-1).max() < .001
    assert idx.min() >= 0 and idx.max() < nv
    assert (idx[ni-join:] == np.arange(nv-join, nv)).all()
    assert np.all((v[:, [0, 2]] >= 0) & (v[:, [0, 2]] <= 256))
    return v[:nv-join], n[:nv-join], idx[:ni-join].reshape(-1, 3), v[nv-join:]


def estimate(h, v):
    x, y, z = v.T
    i, j = np.minimum(255, x.astype(int)), np.minimum(255, z.astype(int))
    u, w = x-i, z-j
    return ((1-w)*((1-u)*h[j, i]+u*h[j, i+1])+w*((1-u)*h[j+1, i]+u*h[j+1, i+1]))*.001


def topology(v, faces, kind):
    """Only tile borders and the submerged cut may have a single incident face."""
    a, b, c = v[faces].transpose(1, 0, 2)
    assert np.all((b[:, 0]-a[:, 0])*(c[:, 2]-a[:, 2]) > (c[:, 0]-a[:, 0])*(b[:, 2]-a[:, 2]))
    links = np.stack([faces.ravel(), np.roll(faces, -1, axis=1).ravel()])
    packed = links.min(axis=0).astype(np.int64)*len(v)+links.max(axis=0)
    edges, count = np.unique(packed, return_counts=True)
    assert count.max() == 2
    border = edges[count == 1]
    u, w = v[border//len(v)], v[border % len(v)]
    valid = (np.maximum(u[:, 1], w[:, 1]) <= -3.9999)
    for ax in (0, 2):
        valid |= ((u[:, ax] == w[:, ax]) & np.isin(u[:, ax], [0, 256]))
    assert valid.all(), (kind, u[~valid][:5], w[~valid][:5])
    return a, b, c


def test_surface(h, v, faces, kind):
    a, b, c = topology(v, faces, kind)
    assert abs(estimate(h, v)-v[:, 1]).max() < .00002
    samples = np.concatenate([(a+b+c)/3, (a+b)*.5, (b+c)*.5, (a+c)*.5])
    bed = estimate(h, samples)
    error = abs(bed-samples[:, 1])
    assert not np.any((bed <= -1.2) & (samples[:, 1] >= 0))
    if kind == "near":
        # On a 1 m bilinear cell, the diagonal error is |mixed|/4.
        # Four triangles through the cell centre reduce it to |mixed|/16.
        mixed = np.abs(np.diff(np.diff(h, axis=0), axis=1))
        special = v[v[:, 0] % 1 == .5]
        centers = np.zeros((256, 256), dtype=bool)
        centers[special[:, 2].astype(int), special[:, 0].astype(int)] = True
        assert np.max(mixed[~centers][h[:-1, :-1][~centers] >= 0], initial=0) <= 40
        folds = v[v[:, 0] % 1 == .0625]
        bound = np.where(centers, mixed/16000, mixed/4000)
        j, i = folds[:, 2].astype(int), folds[:, 0].astype(int)
        bound[j, i] = mixed[j, i]/128000
        assert np.max(bound[h[:-1, :-1] >= 0], initial=0) <= .010
        assert error.max() < .01002
    return {"samples": len(error), "max_error": float(error.max()),
            "at_tide": float(error[abs(bed) <= 1.2].max(initial=0)), "triangles": len(faces)}


def rim_check(seam, key, side, h, rim):
    axis = 0 if side < 2 else 2
    fixed = 256*(side % 2)
    strip = seam[seam[:, axis] == fixed]
    # Every metre of the stitch must have exactly the area between the two
    # surveyed curves, including a sign reversal inside the interval.
    diff = rim[:, 0].astype(np.float32).astype(float) - edge(h, side)*.001
    u, v = diff[:-1], diff[1:]
    expected = (abs(u)+abs(v))*.5
    change = u*v < 0
    expected[change] = .5*(u[change]**2+v[change]**2)/(abs(u[change])+abs(v[change]))
    a, b, c = strip.reshape(-1, 3, 3).transpose(1, 0, 2)
    x = 2-axis
    areas = .5*abs((b[:, x]-a[:, x])*(c[:, 1]-a[:, 1])-(c[:, x]-a[:, x])*(b[:, 1]-a[:, 1]))
    seq = np.minimum.reduce((a[:, x], b[:, x], c[:, x])).astype(int)
    sums = np.bincount(seq, weights=areas, minlength=256)
    valid = np.maximum(edge(h, side)[:-1], edge(h, side)[1:]) >= -3999
    discrepancy = abs(expected-sums)[valid].max(initial=0)
    assert discrepancy < .001, (key, discrepancy)
    return int(valid.sum()), float(discrepancy)


def main():
    cli = argparse.ArgumentParser()
    cli.add_argument("directory")
    cli.add_argument("--rims")
    args = cli.parse_args()
    directory, base = [(BUILD / p).resolve() for p in (args.directory, args.rims or args.directory)]
    assert directory.is_relative_to(BUILD) and base.is_relative_to(BUILD)
    tiles, fields, aprons, sources, _ = survey(directory/"snapshot")
    assert sources == json.loads((base / "survey.json").read_bytes())["sources"]
    rims = {k: np.array(v) for k, v in json.loads((base / "rims.json").read_bytes()).items()}
    stats = defaultdict(list)
    edges = {}
    joints = []
    for key in aprons:
        t, h = tiles[key], fields[key]
        if h.max() < -4000:
            continue
        for kind in ("near", "far"):
            v, n, faces, seam = read_mesh(directory / (t["id"]+"_"+kind+".tri"), key)
            stats[kind].append(test_surface(h, v, faces, kind))
            for side, (dx, dz) in enumerate(DIRS):
                other = key[0]+dx, key[1]+dz
                axis = 0 if side < 2 else 2
                ix = np.flatnonzero((v[:, axis] == 256*(side % 2)) & (v[:, 1] >= -4.))
                ix = ix[v[ix, 2-axis].argsort()]
                expected = np.flatnonzero(edge(h, side) >= -4000)
                assert np.array_equal(v[ix, 2-axis], expected), (key, side, kind)
                if ix.size == 0:
                    continue
                pair = tuple(sorted((key, other)))
                line = np.c_[v[ix, 1], n[ix]]
                if pair in edges:
                    assert np.allclose(line, edges[pair], atol=.0001), pair
                edges[pair] = line
                if tiles[other]["source"] == "site":
                    joints.append(rim_check(seam, key, side, h, real_rim(rims[t["owner"]], key, side)))
    result = {k: {"tiles": len(r), "probes": sum(v["samples"] for v in r),
                  "triangles": sum(v["triangles"] for v in r),
                  "max_error_m": max(v["max_error"] for v in r),
                  "max_tide_error_m": max(v["at_tide"] for v in r)} for k, r in stats.items()}
    result.update({"edges": len(edges), "tested_stitch_metres_both": sum(j[0] for j in joints),
                   "max_area_error_m2": max(j[1] for j in joints), "source_hashes": len(sources)})
    expected_draws=sum(int(fields[key].max()>=-4000) for key in aprons)
    assert len(stats["near"]) == len(stats["far"]) == expected_draws and expected_draws>0
    (directory / "geometry.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
    print("GEOMETRY PASS", result)


if __name__ == "__main__":
    main()
