"""无窗口复用被锁定的母件数学表达式；不载入 bpy、mathutils 或建模入口。"""
import ast
import hashlib
import math
import re
import functools
import numpy as np
from cast08 import SOURCE, HERE
import orbit08 as orbit


class Vector(np.ndarray):
    def __new__(cls, p):
        return np.asarray(p, dtype=float).view(cls)

    x = property(lambda p: p[0], lambda p, a: p.__setitem__(0, a))
    y = property(lambda p: p[1], lambda p, a: p.__setitem__(1, a))
    z = property(lambda p: p[2], lambda p, a: p.__setitem__(2, a))
    length = property(np.linalg.norm)

    def normalized(self):
        return self / self.length

    def cross(self, other):
        return Vector(np.cross(self,other))


def no_twist(axis, radians):
    """原 eye 的各笔画没有扭转；遇到不同版本的旋转笔画直接停测。"""
    assert radians == 0. and abs(axis.length-1.) < 1e-7
    return np.eye(3)


def diff_in_memory(original,reverse=False):
    """校验每个 hunk 的原始行号和上下文；不把处理结果写回原件。"""
    lines = original.splitlines()
    output = []
    last = 0
    patch = (HERE/"portrait.patch").read_text("utf-8").splitlines()
    offset = 2
    while offset < len(patch):
        m = re.fullmatch(r"@@ -(\d+),(\d+) \+(\d+),(\d+) @@.*", patch[offset])
        assert m, patch[offset]
        a, n, b, k = map(int, m.groups())
        offset += 1
        hunk = []
        while offset < len(patch) and not patch[offset].startswith("@@"):
            hunk.append(patch[offset])
            offset += 1
        src = [s[1:] for s in hunk if s[0] in " -"]
        dst = [s[1:] for s in hunk if s[0] in " +"]
        assert (len(src), len(dst)) == (n, k)
        if reverse:
            a,n,b,k,src,dst = b,k,a,n,dst,src
        assert src == lines[a-1:a-1+n], (a, src[0], lines.index(src[0])+1)
        output.extend(lines[last:a-1])
        assert len(output) == b-1
        output.extend(dst)
        last = a-1+n
    return "\n".join(output+lines[last:])+"\n"


def checked_text(name, expected):
    data = (SOURCE/"atelier"/name).read_bytes()
    assert hashlib.sha256(data).hexdigest() == expected, name+" 原件不匹配"
    return data.decode("utf-8-sig")


def context():
    """仅提取生成头部所需的纯函数、原 Loom 索引写入方法和变形段。"""
    tools = checked_text("atelier.py", "7d5209defa1f41597116e9630a7c6572e69c040f4414c0c1a6d72e25a3cfd376")
    source = checked_text("portrait.py", "3de1c15150cb49f2003c5506ce515213626f62df4c0dc0c2234e137695889486")
    patch = diff_in_memory(source)
    assert diff_in_memory(patch,True).splitlines() == source.splitlines()
    compile(patch, "portrait-patched", "exec")
    env = {k: getattr(math, k) for k in ("exp", "sqrt", "pi", "tau", "cos", "sin","atan2")}
    env.update(V=Vector, lru_cache=functools.lru_cache, orbit08=orbit, Quaternion=no_twist,
               X=Vector((1,0,0)), D=Vector((0,1,0)), Z=Vector((0,0,1)))
    def load(nodes):
        exec(compile(ast.Module(nodes, []), "pure-mesh", "exec"), env)
    for node in ast.parse(tools).body:
        if isinstance(node, ast.FunctionDef) and node.name in (
                "spline", "profile", "clamp", "smooth", "rgb", "blend", "paint", "Q",
                "curve","value","orth","tint"):
            load([node])
        if isinstance(node, ast.ClassDef) and node.name == "Loom":
            node.body = [m for m in node.body if isinstance(m, ast.FunctionDef) and
                         m.name in ("__init__", "vertex", "face", "join", "grid", "lathe","line","stroke")]
            load([node])
    for node in ast.parse(source).body:
        if isinstance(node, ast.Assign) and node.targets[0].id in ("FACE", "_guides"):
            load([node])
        if isinstance(node, ast.FunctionDef) and node.name in ("sculpt", "skin_d", "skin_tone", "bell","suffix"):
            load([node])
    for text, name in ((source, "old"), (patch, "new")):
        fn = next(n for n in ast.parse(text).body if isinstance(n, ast.FunctionDef) and n.name == "face")
        fn.name = name
        fn.body = [n for n in fn.body[:next(i for i,n in enumerate(fn.body) if isinstance(n, ast.For))]
                   if not isinstance(n, ast.Import)]
        if name == "new":
            fn.body[-1] = ast.copy_location(ast.Return(fn.body[-1].value), fn.body[-1])
        load([fn])
        eye = next(n for n in ast.parse(text).body if isinstance(n, ast.FunctionDef) and n.name == "eye")
        eye.name = name+"_eye"
        load([eye])
    return env


def before_after(env, winter):
    original = env["Loom"]()
    env["old"](original, winter)
    candidate = env["Loom"]()
    rings = env["new"](candidate, winter)
    return original, candidate, rings


def cm(g):
    return np.asarray(g.points)*[100., -100., 100.]


def weights(g):
    keys = ("head", "lidRise", "lidFall", "lidDepth")
    return np.array([[float(w == k) if isinstance(w, str) else w.get(k, 0.) for k in keys]
                     for w in g.bindings])


def tris(faces, alternate=False):
    q = np.asarray(faces, dtype=np.int32)
    if alternate:
        q = np.roll(q, -1, axis=1)
    return q[:, [0, 1, 2, 0, 2, 3]].reshape(-1, 3)


def quad_stats(tri, p):
    a, b, c = np.moveaxis(p[tri], 1, 0)
    cr = np.cross(b-a, c-a)
    double = np.linalg.norm(cr, axis=1)
    return cr/np.maximum(1e-14, double)[:, None], double/2


if __name__ == "__main__":
    env = context()
    base, mesh, rings = before_after(env, True)
    print("原/新顶点", len(base.points), len(mesh.points), "原/新面", len(base.faces), len(mesh.faces))
    w = weights(mesh)
    delta = w @ np.array([[0, 0, 0], [0, 1.7, 6], [0, 1.7, -6], [0, -4, 0]])
    for alt in (False, True):
        t = tris(mesh.faces[-orbit.SIZE*orbit.LEVELS:], alt)
        n0, _ = quad_stats(t, cm(mesh))
        for u in (0, .5, .9, 1):
            p = cm(mesh)+u*delta
            n, area = quad_stats(t, p)
            flip = (n*n0).sum(axis=1)
            print("对角", alt, u, "最小面积", area.min(), "翻面", (flip <= 0).sum(), "法线点积", flip.min())
            print("法线前分量(逐层最小/均值)", n[:, 1].reshape(orbit.LEVELS, -1).min(1).round(3),
                  n[:, 1].reshape(orbit.LEVELS, -1).mean(1).round(3))
