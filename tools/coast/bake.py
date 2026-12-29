"""Derive a small, indexed distant mesh and shared stitching data. No terrain authoring."""
import argparse
import json
import struct
import zlib

import numpy as np
if __package__:
    from .survey import BUILD, DIRS, ROOT, edge, real_rim, sha, survey
else:
    from survey import BUILD, DIRS, ROOT, edge, real_rim, sha, survey

TARGET = ROOT / "jobs/01_assembly/project/voyage/coast"
DEPTH = -4000
SIDE = 257


def hierarchy():
    # (a,b) is always the long edge. Two siblings and the triangle on the
    # other side share the split decision through the same lattice midpoint.
    a = np.array([0, 66048], dtype=np.int32)
    b = a[::-1].copy()
    c = np.array([256, 65792], dtype=np.int32)
    levels = []
    for _ in range(16):
        m = (a+b)//2
        levels.append((a, b, c, m))
        a, b, c = np.r_[c, b], np.r_[a, c], np.r_[m, m]
    return levels


LEVELS = hierarchy()


def simplify(mm):
    h = mm.ravel()
    split = np.zeros(h.size, bool)
    for a, b, c, m in reversed(LEVELS):
        x, z = m % SIDE, m // SIDE
        border = (x == 0) | (x == 256) | (z == 0) | (z == 256)
        tolerance = np.where(abs(h[m]) < 2400, 26, 115)
        required = (abs(h[a] + h[b] - 2*h[m]) > 2*tolerance) | border
        if a.size < 65536:
            required |= split[(a+c)//2] | split[(b+c)//2]
        np.logical_or.at(split, m, required)
    active, leaves = np.ones(2, bool), []
    for a, b, c, m in LEVELS:
        stop = active & ~split[m]
        leaves.append(np.stack((a[stop], c[stop], b[stop]), axis=1))
        more = active & split[m]
        active = np.r_[more, more]
    for u, v in ((c, a), (b, c)):
        leaves.append(np.stack((u[more], m[more], v[more]), axis=1))
    f = np.concatenate(leaves)
    return f[np.max(h[f], axis=1) >= DEPTH]


def borders(key, heights):
    """A common one metre neighbourhood on either side of every tile edge."""
    x, z = key
    y = np.pad(heights[key], 1, mode="edge")
    for i, (dx, dz) in enumerate(DIRS):
        if (x+dx, z+dz) in heights:
            a = heights[x+dx, z+dz]
            edge(y, i)[1:-1] = (a[:, -2], a[:, 1], a[-2], a[1])[i]
    n = np.stack([y[1:-1, :-2]-y[1:-1, 2:], np.full((257, 257), 2000),
                  y[:-2, 1:-1]-y[2:, 1:-1]], axis=2).astype(np.float32)
    return n / np.linalg.norm(n, axis=2, keepdims=True)


def seam_faces(key, rims, tiles, vertices):
    """Only close the actual gap on the vertical boundary plane. No footprint."""
    x, z = key
    strips = []
    gap = []
    for side, (dx, dz) in enumerate(DIRS):
        if tiles[x+dx, z+dz]["source"] != "site":
            continue
        rim = real_rim(rims[tiles[key]["owner"]], key, side)
        coast = edge(vertices, side).copy()
        land = coast.copy()
        land[:, 1] = rim[:, 0]
        delta = land[:, 1]-coast[:, 1]
        gap.append(float(np.abs(delta).max()))
        for j in range(256):
            if max(coast[j, 1], coast[j+1, 1], land[j, 1], land[j+1, 1]) < DEPTH*.001:
                continue
            a, b, c, d = coast[j], coast[j+1], land[j+1], land[j]
            if delta[j]*delta[j+1] < 0:
                q = a + (b-a)*(delta[j]/(delta[j]-delta[j+1]))
                strips.extend(((a, q, d), (q, b, c)))
            else:
                if delta[j]:
                    strips.append((a, b, d))
                if delta[j+1]:
                    strips.append((b, c, d))
    return np.asarray(strips, "<f4").reshape(-1, 3), max(gap, default=0.)


def bake(rims, source=None):
    tiles, fields, aprons, hashes, _ = survey(source)
    records = []
    chunks = bytearray()
    report = {}
    z, x = np.mgrid[:257, :257]
    for key in aprons:
        t = tiles[key]
        h = fields[key]
        owner = int(t["owner"])
        entry = dict(x=key[0], z=key[1], region=owner, source=t["height_sha256"])
        records.append(entry)
        if h.max() < DEPTH:
            continue
        assert t["owner"] in rims
        vertices = np.stack((x+(key[0]-64)*256, h*.001, z+(key[1]-64)*256), axis=2).astype("<f4")
        ns = borders(key, fields)
        seam, gap = seam_faces(key, rims, tiles, vertices)
        faces = simplify(h)
        ids, idx = np.unique(faces.ravel(), return_inverse=True)
        points = vertices.reshape(-1, 3)[ids]
        normals = ns.reshape(-1, 3)[ids]
        rim_ns = np.concatenate([edge(ns, side) for side in range(4)])
        # Compact row ranges avoid scanning the whole submerged grid on the worker.
        active = h >= DEPTH
        rows = []
        for j in range(256):
            xs = np.flatnonzero(active[j:j+2].any(axis=0))
            if len(xs):
                rows.extend([j, max(0, int(xs[0])-1), min(255, int(xs[-1]))])
        raw = b"".join((struct.pack("<4I", len(points), idx.size, len(seam), len(rows)),
                        points.tobytes(), normals.astype("<f4").tobytes(), idx.astype("<i4").tobytes(),
                        seam.tobytes(), rim_ns.astype("<f4").tobytes(), np.asarray(rows, "<i4").tobytes()))
        packet = zlib.compress(raw, 9)
        entry.update(offset=len(chunks), size=len(packet), raw=len(raw), digest=sha(packet))
        chunks.extend(packet)
        report[t["id"]] = dict(verts=len(points), triangles=len(faces), stitches=len(seam)//3,
                               max_gap_m=gap, bytes=len(packet))
    meta = json.dumps({"index": hashes["tiles_index.json"], "cells": records},
                      separators=(",", ":")).encode("ascii")
    data = b"COA5" + struct.pack("<I", len(meta)) + meta + chunks
    print("aprons", len(records), "render", len(report), "bytes", len(data),
          "triangles", sum(r["triangles"] for r in report.values()),
          "stitches", sum(r["stitches"] for r in report.values()), sha(data))
    return data, report


if __name__ == "__main__":
    cli = argparse.ArgumentParser()
    cli.add_argument("run", help="coast-r5 directory containing the original rims.json")
    cli.add_argument("--write", action="store_true")
    args = cli.parse_args()
    case = (BUILD / args.run).resolve()
    assert case.is_relative_to(BUILD)
    data, report = bake({k: np.array(v) for k, v in json.loads((case / "rims.json").read_bytes()).items()})
    path = TARGET / "shoals.bin"
    if args.write:
        TARGET.mkdir(exist_ok=True)
        path.write_bytes(data)
        (case / "bake.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    assert path.read_bytes() == data
