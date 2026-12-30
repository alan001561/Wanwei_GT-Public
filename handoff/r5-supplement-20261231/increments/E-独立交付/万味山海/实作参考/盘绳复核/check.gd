extends SceneTree

# 只读取固定版本的两段几何生成器。无图形渲染或场景写入。
const BASE := "D:/AI项目工作区/万味山海-灯穗港环境-7e4766e9/play/districts/glass_tide/modules/03_streets/"
const OLD := "[left,right,left+SIDES,right,right+SIDES,left+SIDES]"
const NEW := "[left,left+SIDES,right,right,left+SIDES,right+SIDES]"

func read_pinned(path: String, sha: String) -> String:
    var bytes := FileAccess.get_file_as_bytes(BASE + path)
    var ctx := HashingContext.new()
    ctx.start(HashingContext.HASH_SHA256)
    ctx.update(bytes)
    if ctx.finish().hex_encode() != sha: return ""
    return bytes.get_string_from_utf8().replace("\r\n","\n")

func winding(obj, label: String) -> int:
    var same := 0
    var opposed := 0
    var degenerate := 0
    var lo := INF
    var hi := -INF
    for k in range(0,obj.indices.size(),3):
        var a: int = obj.indices[k]
        var b: int = obj.indices[k+1]
        var c: int = obj.indices[k+2]
        var ab: Vector3 = obj.points[b]-obj.points[a]
        var ac: Vector3 = obj.points[c]-obj.points[a]
        var face := ab.cross(ac)
        var vn: Vector3 = obj.normals[a]+obj.normals[b]+obj.normals[c]
        if face.length_squared()<1e-12 or vn.length_squared()<1e-12:
            degenerate+=1
            continue
        var d:=face.normalized().dot(vn.normalized())
        lo=minf(lo,d)
        hi=maxf(hi,d)
        if d>0.: same+=1
        elif d<0.: opposed+=1
    print(label, " verts=",obj.points.size()," positive=",same," negative=",opposed," degenerate=",degenerate," cos=[",lo,",",hi,"]")
    return opposed-same

func _initialize() -> void:
    var kit := read_pinned("joinery.gd","3a47412e4a2ef2c85b28202b6c9db3476e9d1723faa2aa6c5a1e12cc000c841a")
    var src := read_pinned("dockyard.gd","fa59079c545587513a2ad259b2c9cb28e867cfb4e3ad28993ad1e9f35d94a9da")
    if kit.is_empty() or src.is_empty() or src.count(OLD)!=1:
        print("STOP upstream version changed")
        quit(2)
        return
    var code := kit.left(kit.find("static func finish_material")) + kit.substr(kit.find("func quad("),kit.find("func bar(")-kit.find("func quad(")) + src.substr(src.find("func _spare_warp("))
    var original := GDScript.new()
    original.source_code = code
    var reversed := GDScript.new()
    reversed.source_code = code.replace(OLD,NEW)
    if original.reload() != OK or reversed.reload() != OK:
        quit(3)
        return
    var plane = original.new()
    plane.quad(Vector3(-96,1.25,72),Vector3(-83,1.25,72),Vector3(-83,1.25,56),Vector3(-96,1.25,56),Color.WHITE,8,16)
    var ref := winding(plane, "deck")
    var a = original.new()
    var b = reversed.new()
    for obj in [a,b]:
        obj._spare_warp(Vector3(-94.96,1.25,67.69))
    var before := winding(a,"original")
    var after := winding(b,"reverse")
    var same: bool = a.points==b.points and a.normals==b.normals and a.colors==b.colors and a.uv==b.uv and a.craft==b.craft
    for k in range(0,a.indices.size(),3):
        if a.indices[k]!=b.indices[k] or a.indices[k+1]!=b.indices[k+2] or a.indices[k+2]!=b.indices[k+1]: same=false
    print("attributes and triangle membership unchanged=",same)
    var passed: bool = same and ref==2 and before==-1500 and after==1500 and a.indices.size()==4500 and b.indices.size()==4500
    print("WINDING ", "PASS" if passed else "FAIL")
    quit(0 if passed else 1)
