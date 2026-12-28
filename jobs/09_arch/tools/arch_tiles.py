"""Export only Whale Gate in a disposable Godot project. Never run atlas.pack()."""
import argparse
import json
import shutil
import struct
import subprocess
import sys
import tempfile
import uuid
from contextlib import contextmanager
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
JOB = TOOLS.parent
ROOT = JOB.parents[1]
WORK = ROOT / "build/arch-r2"
ASSEMBLY = ROOT / "jobs/01_assembly/survey/tiles"
sys.path.insert(0, str(ROOT / "tools"))
import atlas

# Independent of the incoming filenames and their declared origins.
ORIGINS = {(ix, iz): ((ix - 64) * 256, (iz - 64) * 256)
           for iz in (65, 66) for ix in (103, 104)}


def tile_id(ix, iz):
    return f"x{ix:03d}_z{iz:03d}"


def find_godot():
    for parent in (ROOT, *ROOT.parents):
        exe = parent / ".tools/godot-4.8/Godot_v4.8-stable_win64_console.exe"
        if exe.is_file():
            return exe
    return "godot"


def run_godot(project, godot, script, marker, *args):
    result = subprocess.run(
        [godot, "--headless", "--path", project, "--log-file", project / "engine.log",
         "--script", "res://" + script, "--quit-after", "120", "--", *args],
        cwd=project, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        encoding="utf-8", errors="replace", timeout=90)
    print(result.stdout, end="")
    if (result.returncode or marker not in result.stdout.splitlines()
            or "ERROR:" in result.stdout or "FAIL" in result.stdout):
        raise RuntimeError(f"{script} failed (exit {result.returncode})")


def sample(project, godot):
    shutil.copyfile(ROOT / "tools/survey.gd", project / "survey.gd")
    shutil.copyfile(TOOLS / "sample_arch.gd", project / "sample_arch.gd")
    # survey.gd preloads these even when only the arch branch runs.
    for dependency in ("02_harbor/terrain_profile.gd", "05_celadon/shore.gd",
                       "07_glacier/basin.gd", "08_kiln/ring.gd", "10_abyss/reef_layout.gd"):
        relative = Path("districts/glass_tide/modules") / dependency
        source = ROOT / "jobs" / Path(dependency).parent / "project" / relative
        (project / relative).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, project / relative)
    plan = [[ix, iz, x, z] for (ix, iz), (x, z) in ORIGINS.items()]
    run_godot(project, godot, "sample_arch.gd", "09_arch survey: PASS", json.dumps(plan))


def require_names(paths, expected):
    actual = {path.name for path in paths}
    if actual != expected:
        raise ValueError(f"Missing: {sorted(expected - actual)}, unexpected: {sorted(actual - expected)}")


def pack(project, tiles):
    require_names(project.glob("*.bin"), {f"09_{tile_id(*pos)}.bin" for pos in ORIGINS})
    for pos, origin in ORIGINS.items():
        name = tile_id(*pos)
        data = (project / f"09_{name}.bin").read_bytes()
        if len(data) != 259 * 259 * 4:
            raise ValueError(f"{name}: incomplete survey ({len(data)} bytes)")
        padded = struct.unpack("<67081i", data)
        record = dict(version=1, tile_id=name, has_ground=True, origin_xz_m=origin,
                      edges=atlas.edges(padded, *pos))
        folder = tiles / name
        folder.mkdir()
        # Strip just the halo. Rows are little-endian int32 with X varying fastest.
        raw = b"".join(data[4 * (z * 259 + 1):4 * (z * 259 + 258)] for z in range(1, 258))
        (folder / "height_mm.i32").write_bytes(raw)
        (folder / "edges.json").write_bytes((json.dumps(record, indent=2) + "\n").encode())


def check_seams(grids, records):
    for (ix, iz), heights in grids.items():
        for side, other, neighbor in (("E", "W", (ix+1, iz)), ("S", "N", (ix, iz+1))):
            if neighbor not in grids:
                continue
            border = heights[256::257] if side == "E" else heights[-257:]
            adjacent = grids[neighbor][::257] if side == "E" else grids[neighbor][:257]
            if border != adjacent or records[ix, iz][side] != records[neighbor][other]:
                raise ValueError(f"Seam mismatch {tile_id(ix, iz)} {side} / {tile_id(*neighbor)} {other}")


def verify(tiles, reference=None):
    require_names(tiles.iterdir(), {tile_id(*pos) for pos in ORIGINS})
    grids, records = {}, {}
    for pos, origin in ORIGINS.items():
        name = tile_id(*pos)
        folder = tiles / name
        require_names(folder.iterdir(), {"height_mm.i32", "edges.json"})
        raw = (folder / "height_mm.i32").read_bytes()
        if len(raw) != 257 * 257 * 4:
            raise ValueError(f"{name}: bad grid length {len(raw)}")
        meta = (folder / "edges.json").read_bytes()
        record = json.loads(meta)
        if (not isinstance(record, dict) or record.get("tile_id") != name
                or record.get("origin_xz_m") != list(origin)):
            raise ValueError(f"{name}: wrong tile_id or origin_xz_m")
        edges = record.get("edges")
        if not isinstance(edges, dict) or set(edges) != {"N", "S", "E", "W"}:
            raise ValueError(f"{name}: incomplete edge records")
        grids[pos] = struct.unpack("<66049i", raw)
        records[pos] = edges
        if reference is None:
            continue
        expected = (reference / name / "height_mm.i32").read_bytes()
        if len(expected) != len(raw):
            raise ValueError(f"{name}: reference has {len(expected)} height bytes")
        if raw != expected:
            index = next(i for i, (a, b) in enumerate(zip(raw, expected)) if a != b) // 4
            x, z = origin[0] + index % 257, origin[1] + index // 257
            other = struct.unpack_from("<i", expected, index * 4)[0]
            raise ValueError(f"{name}/height_mm.i32 world ({x}, {z}): {grids[pos][index]} vs {other} mm")
        if meta != (reference / name / "edges.json").read_bytes():
            raise ValueError(f"{name}/edges.json differs from {reference}")
    check_seams(grids, records)
    # 36 m channel, plus the bow and stern over the full 172 m sweep.
    depths = [-grids[x//256+64, z//256+64][z%256 * 257 + x%256]
              for x in range(10222, 10259) for z in range(416, 609)]
    if len(depths) != 7141 or min(depths) < 8000:
        raise ValueError(f"Channel: {len(depths)} samples, minimum depth {min(depths)} mm")
    return min(depths)


@contextmanager
def survey(godot):
    if WORK.resolve() != WORK:
        raise ValueError(f"Unexpected redirected workspace {WORK}")
    WORK.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=WORK) as scratch:
        project = Path(scratch) / "project"
        shutil.copytree(JOB / "project", project, ignore=shutil.ignore_patterns(".godot", "*.log"))
        sample(project, godot)
        shutil.copyfile(TOOLS / "check_arch.gd", project / "check_arch.gd")
        run_godot(project, godot, "check_arch.gd", "09_arch local seabed including halo: 268324 samples: PASS")
        tiles = Path(scratch) / "tiles"
        tiles.mkdir()
        pack(project, tiles)
        yield project, tiles


def generate(destination, godot):
    if destination.exists() or destination.is_symlink():
        raise FileExistsError(f"Refusing to replace {destination}")
    destination = destination.resolve()
    if WORK not in destination.parents:
        raise ValueError(f"Choose a new directory under {WORK}")
    with survey(godot) as (_, tiles):
        depth = verify(tiles)
        print(f"Channel: 7141 samples, minimum depth {depth} mm")
        destination.parent.mkdir(parents=True, exist_ok=True)
        tiles.rename(destination)
        print(f"09_arch tiles: {destination}")


def validate(candidate, godot):
    with survey(godot) as (project, tiles):
        if candidate is not None:
            verify(candidate, tiles)
            print(f"09_arch export matches current source: {candidate}")
        depth = verify(tiles, ASSEMBLY)
        print(f"Channel: 7141 samples, minimum depth {depth} mm")
        run_godot(project, godot, "tools/validation_runner.gd", "09_arch validation: PASS")
        run_godot(project, godot, "demo/demo_smoke.gd", "09_arch demo scene: PASS")
        print("09_arch assembly: 4 tiles, 1056784 height bytes, 16 edge records: PASS")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    export = commands.add_parser("generate")
    export.add_argument("--output", type=Path, default=WORK / f"tiles-{uuid.uuid4().hex}")
    check = commands.add_parser("validate")
    check.add_argument("--tiles", type=Path)
    for command in (export, check):
        command.add_argument("--godot", type=Path)
    args = parser.parse_args()
    godot = find_godot()
    if args.godot:
        godot = Path(shutil.which(str(args.godot)) or args.godot).resolve()
    if args.action == "generate":
        generate(args.output, godot)
    else:
        validate(args.tiles, godot)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError, subprocess.TimeoutExpired) as error:
        sys.exit(f"09_arch FAIL: {error}")
