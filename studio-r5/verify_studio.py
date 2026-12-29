"""Check a clean studio-r5 checkout without importing the game or following links."""
from pathlib import Path
import hashlib
import json
import os
import re
import stat
import sys
import unicodedata


def require(value, why):
    if not value:
        raise ValueError(why)


def member(name):
    require(type(name) is str and 0 < len(name) <= 450 and name == unicodedata.normalize("NFC", name),
            "invalid member name")
    for part in name.split("/"):
        require(part and not part.endswith((".", " ")) and
                not re.search(r'[\x00-\x1f\x7f:\\*?"<>|\u202a-\u202e]', part) and
                not re.match(r"(?i)^(?:CON|PRN|AUX|NUL|COM[0-9]|LPT[0-9])(?:\.|$)", part) and
                part.casefold() != ".git", "unsafe path")
    return name


def unique(items):
    result = dict(items)
    require(len(result) == len(items), "repeated field")
    return result


def plain(path, folder=False):
    info = path.lstat()
    require(not getattr(info, "st_file_attributes", 0) & 0x400 and
            (stat.S_ISDIR(info.st_mode) if folder else
             stat.S_ISREG(info.st_mode) and info.st_nlink == 1), "unexpected link or file")
    return info


def inventory(root):
    result = {}
    seen = set()
    for path in reversed([root, *root.parents]):
        plain(path, True)
    pending = [root]
    while pending:
        for path in pending.pop().iterdir():
            name = member(path.relative_to(root).as_posix())
            require(name.casefold() not in seen, "ambiguous filename")
            seen.add(name.casefold())
            require(len(seen) <= 100000, "unexpected inventory size")
            if stat.S_ISDIR(path.lstat().st_mode):
                plain(path, True)
                pending.append(path)
            else:
                plain(path)
                result[name] = path
    return result


def verify(root):
    paths = inventory(root)
    indices = sorted(s for s in paths if re.fullmatch(r"catalog/[a-z0-9-]{1,32}\.json", s))
    require(0 < len(indices) <= 512 and ".gitattributes" in paths, "metadata missing")
    require(plain(paths[".gitattributes"]).st_size == 8 and
            paths[".gitattributes"].read_bytes() == b"* -text\n", "file conversion changed")
    expected = {}
    for name in indices:
        require(plain(paths[name]).st_size <= 8*1024**2, "oversized catalog")
        rows = json.loads(paths[name].read_bytes(), object_pairs_hook=unique)
        require(type(rows) is list and 0 < len(rows) <= 50000, "invalid catalog")
        for row in rows:
            require(type(row) is dict and set(row) == {"path", "bytes", "sha256"}, "invalid fields")
            rel = member(row["path"])
            require(rel not in expected and not rel.startswith("catalog/") and rel != ".gitattributes",
                    "recursive or repeated record")
            require(type(row["bytes"]) is int and 0 <= row["bytes"] < 100*1024**2 and
                    type(row["sha256"]) is str and re.fullmatch("[0-9a-f]{64}", row["sha256"]),
                    "invalid size or checksum")
            expected[rel] = (row["bytes"], row["sha256"])
    require(set(paths) == set(expected) | set(indices) | {".gitattributes"}, "extra or missing files")
    total = 0
    for rel, (size, digest) in sorted(expected.items()):
        path = paths[rel]
        before = plain(path)
        require(before.st_size == size, "wrong length: "+rel)
        with path.open("rb") as stream:
            require(os.path.samestat(before, os.fstat(stream.fileno())), "identity changed")
            actual = hashlib.file_digest(stream, "sha256").hexdigest()
        require(actual == digest and os.path.samestat(before, plain(path)), "changed: "+rel)
        total += size
    jobs = {s.split("/")[1] for s in expected if s.startswith("jobs/")}
    require(sorted(name[:2] for name in jobs) == [f"{i:02}" for i in range(1, 46)],
            "missing or repeated job")
    return dict(files=len(expected), bytes=total, jobs=len(jobs), catalogs=len(indices),
                models=sum(s.endswith(".blend") for s in expected))


if __name__ == "__main__":
    try:
        require(len(sys.argv) == 1, "run this file without arguments")
        print("STUDIO PASS", json.dumps(verify(Path(__file__).absolute().parent), sort_keys=True))
    except (ValueError, OSError, RecursionError) as exc:
        raise SystemExit("STUDIO FAIL: "+str(exc)) from None
