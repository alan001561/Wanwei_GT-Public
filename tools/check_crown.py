"""Read-only glTF leaf UV coverage check against the actual embedded albedo."""
import io
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image


def measure(path):
    raw = path.read_bytes()
    size = struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:20+size])
    data = memoryview(raw)[28+size:]

    def array(index, width):
        a = doc["accessors"][index]
        buf = doc["bufferViews"][a["bufferView"]]
        dtype = {5123:"<u2", 5125:"<u4", 5126:"<f4"}[a["componentType"]]
        return np.ndarray((a["count"],width),dtype,buffer=data,
                          offset=buf.get("byteOffset",0)+a.get("byteOffset",0))

    parts = doc["meshes"][0]["primitives"]
    assert len(parts)==3
    for p in parts:
        mat = doc["materials"][p["material"]]
        info = mat["pbrMetallicRoughness"]
        assert "normalTexture" in mat and "metallicRoughnessTexture" in info
        tex = doc["textures"][info["baseColorTexture"]["index"]]
        if not mat["name"].endswith("_leaves"):
            continue
        assert mat["doubleSided"]
        img = doc["images"][tex["source"]]
        buf = doc["bufferViews"][img["bufferView"]]
        start = buf.get("byteOffset",0)
        image = np.asarray(Image.open(io.BytesIO(data[start:start+buf["byteLength"]])).convert("RGB"))
        uv = array(p["attributes"]["TEXCOORD_0"],2)
        triangles = uv[array(p["indices"],1).reshape(-1,3)]
        assert np.isfinite(uv).all() and uv.min()>=0 and uv.max()<1
        black = total = 0
        for i in range(9):
            for j in range(9-i):
                xy = (triangles[:,0]*i + triangles[:,1]*j + triangles[:,2]*(8-i-j))/8
                x,y = (xy * image.shape[1::-1]).astype(int).T
                black += int(np.count_nonzero(image[y,x].max(axis=1)<14))
                total += len(y)
        print(path.parent.name,path.stem,len(triangles),black,total,"black",round(black/total,6))
        return black/total
    raise AssertionError("leaf material not found")


if __name__=="__main__":
    results = [measure(Path(name)) for name in sys.argv[1:]]
    sys.exit(int(not results or max(results)>.001))
