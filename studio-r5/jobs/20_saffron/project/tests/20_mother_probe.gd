extends RefCounted
## 只在独立测试中读取母件导出副本。对实际 ArrayMesh 做局部米制核验，不依赖渲染帧。
const PREFIX := "20_saffron_"
const BED := Vector3(-3.14,.815,-7.55)
const TABLE := Vector3(4.86,0,-14.28)
const TOLERANCE := .00005
# 20_form.mjs 的工艺通道和母件着色。每个三角面按导出的顺时针顺序展开。
const CRAFT := {"leaf":9,"fern":9,"crocus":14,"lilac":14,"ivory":14,"stigma":14,"seed":13,
	"iron":4,"brass":4,"copper":4,"gold":4,"jade":5,"flame":7}
const TINT := {"leaf":"61783f","fern":"91aa62","crocus":"bd84ce","lilac":"f7b6da","ivory":"fff0d4",
	"stigma":"ff4219","seed":"ffbe27","iron":"61424a","brass":"dca151","copper":"bb6240",
	"gold":"ffcc62","jade":"268984","flame":"ffbf59"}
var masters := {}
var measured := ""
var control_checked := false

func read_masters() -> String:
	var path := ProjectSettings.globalize_path("res://").path_join("../sources/mothers/20_botany.json").simplify_path()
	if not FileAccess.file_exists(path):
		return "找不到本组 20_botany.json"
	var raw = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not raw is Dictionary or not raw.has_all(["crocus","lantern"]):
		return "缺少番红花或拢焰灯"
	for key in ["crocus","lantern"]:
		var item = raw[key]
		if not item is Dictionary or not item.has_all(["v","f"]) or not item.v is Array or not item.f is Array:
			return key+" 缺少顶点或三角面数组"
		var pts := PackedVector3Array()
		var kind := PackedInt32Array()
		var colors := PackedColorArray()
		var peak := 0.0
		if item.f.size()!=(892 if key=="crocus" else 1432):
			return key+" 母件面数与本版源件不符"
		for f in item.f:
			if not f is Array or f.size()!=4 or not CRAFT.has(f[3]):
				return key+" 源面或工艺缺失"
			for which in [0,2,1]:
				var id := int(f[which])
				if id<0 or id>=item.v.size():
					return key+" 顶点索引越界"
				var v = item.v[id]
				if not v is Array or v.size()!=3:
					return key+" 顶点坐标缺失"
				pts.append(Vector3(v[0],v[1],v[2]))
				peak = maxf(peak,v[1])
				kind.append(CRAFT[f[3]])
				colors.append(Color(TINT[f[3]]))
		masters[key] = {"points":pts,"kind":kind,"colors":colors,"peak":peak}
	print("母件 · 番红花 ",masters.crocus.points.size()/3," 面，拢焰灯 ",masters.lantern.points.size()/3," 面。")
	return ""

func _matches(a: Array,start: int,shape: Dictionary,base: Vector3,yaw: float,factor: float) -> String:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var color: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var src: PackedVector3Array = shape.points
	var types: PackedInt32Array = shape.kind
	var dyes: PackedColorArray = shape.colors
	if start<0 or start+src.size()>v.size():
		return "顶点不足"
	var basis := Basis(Vector3.UP,-yaw).scaled(Vector3.ONE*factor)
	for i in src.size():
		var j := start+i
		if not v[j].is_finite() or v[j].distance_to(base+basis*src[i])>TOLERANCE:
			return "第 %d 个顶点偏离母件" % i
		if uv[j]!=Vector2(types[i],0):
			return "第 %d 个顶点工艺通道不符" % i
		var diff := color[j]-dyes[i]
		if maxf(maxf(absf(diff.r),absf(diff.g)),maxf(absf(diff.b),absf(diff.a)))>.004:
			return "第 %d 个顶点颜料不符" % i
	return ""

func _flowers(a: Array,cut: bool) -> String:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var ref: Dictionary = masters.crocus
	var length: int = ref.points.size()
	var petal_count := 0
	for p in uv:
		if p.x==14:
			petal_count += 1
	var per_plant: int = ref.kind.count(14)
	var count := 4 if cut else 17
	if petal_count!=count*per_plant or v.size()<count*length:
		return "花瓣与柱头顶点 %d，应为 %d" % [petal_count,count*per_plant]
	for i in count:
		var start := i*length
		var top := BED.y
		for j in range(start,start+length):
			top = maxf(top,v[j].y)
		var factor: float = (top-BED.y)/ref.peak
		var yaw := .085+i*(1.25 if cut else .721)
		var base: Vector3 = v[start]-Basis(Vector3.UP,-yaw)*ref.points[0]*factor
		var offset := Basis(Vector3.UP,.085)*(base-BED)
		var x := i*.62-1 if cut else (i%6-2.5)*.414
		var z := -.32 if cut else (floorf(i/6.0)-1)*.32
		if absf(offset.y)>TOLERANCE or absf(offset.z-z)>TOLERANCE or absf(offset.x-x)>(TOLERANCE if cut else .0461):
			return "第 %d 株种植点不符" % (i+1)
		if (cut and absf(factor-.92)>TOLERANCE) or (not cut and (factor<1.0399 or factor>1.6401)):
			return "第 %d 株尺寸不符" % (i+1)
		var fault := _matches(a,start,ref,base,yaw,factor)
		if not fault.is_empty():
			return "第 %d 株 " % (i+1)+fault
	measured = "番红花 %d 株" % (petal_count/per_plant)
	return ""

func _lantern(a: Array,home: bool) -> String:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ref: Dictionary = masters.lantern
	var yaw := PI*.5 if home else .21
	var factor := 1.46 if home else .89
	var base := Vector3(2.72,1.49,7.6) if home else TABLE+Basis(Vector3.UP,-yaw)*Vector3(1.55,.919,.27)
	var first: Vector3 = base+Basis(Vector3.UP,-yaw)*ref.points[0]*factor
	var hits := 0
	var last_fault := "灯脚缺失"
	for j in v.size():
		if v[j].distance_to(first)>TOLERANCE:
			continue
		var fault := _matches(a,j,ref,base,yaw,factor)
		if fault.is_empty():
			hits += 1
		elif last_fault=="灯脚缺失":
			last_fault = fault
	if hits!=1:
		return ("归灯台" if home else "共桌")+"拢焰灯匹配 %d 件，" % hits+last_fault
	return ""

func _garland(a: Array) -> String:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var counts := [0,0,0,0,0,0,0]
	for i in v.size():
		if uv[i].x!=7:
			continue
		var pos := Basis(Vector3.UP,.21)*(v[i]-TABLE)
		var k := roundi(pos.x*7.0/5.34)+3
		if k<0 or k>6:
			return "小灯超出桌檐"
		var t := (k+.5)/7
		var base := Vector3((t-.5)*5.34,2.71-.64*t*(1-t)-.32,1.12)
		var d := pos-base
		if Vector2(d.x,d.z).length()>.091 or d.y<.042 or d.y>.186:
			return "第 %d 盏小灯悬挂位置不符" % (k+1)
		counts[k] += 1
	if counts.count(96)!=7:
		return "七盏小灯的灯罩顶点数不符 "+str(counts)
	return ""

func _control(flowers: Array,lamp: Array) -> String:
	# 只改复制的通道。保留原有名称、面数和场景状态，确保检测能找到同名实物内部的错误。
	var altered := flowers.duplicate()
	var vertices: PackedVector3Array = flowers[Mesh.ARRAY_VERTEX].duplicate()
	var k: int = masters.crocus.kind.find(14)
	if k<0:
		return "母件缺花瓣"
	vertices[k] += Vector3(.001,0,0)
	altered[Mesh.ARRAY_VERTEX] = vertices
	var petal := _flowers(altered,false)
	if not petal.contains("顶点偏离母件"):
		return "未发现花瓣副本偏移 1 毫米"
	altered = lamp.duplicate()
	var uv: PackedVector2Array = lamp[Mesh.ARRAY_TEX_UV].duplicate()
	k = uv.find(Vector2(7,0))
	if k<0:
		return "灯罩未使用发光工艺"
	uv[k] = Vector2(4,0)
	altered[Mesh.ARRAY_TEX_UV] = uv
	var shade := _lantern(altered,false)
	if not shade.contains("工艺通道不符"):
		return "未发现灯罩副本误用金属工艺"
	if not _flowers(flowers,false).is_empty() or not _lantern(lamp,false).is_empty():
		return "原网格复核失败"
	print("副本检测 · 花瓣偏移 1 毫米，",petal,"。灯罩由发光改作金属，",shade,"。原网格复核通过。")
	control_checked = true
	return ""

func inspect(area,cut: bool,served: bool,perfect: bool) -> String:
	measured = ""
	var target := {"bloom":not cut,"cut":cut,"feast":served,"garland":perfect,"first":true}
	var found := {}
	for ob in area._origin.get_children():
		if not ob is MeshInstance3D or not ob.is_visible_in_tree() or ob.is_queued_for_deletion():
			continue
		var id: String = ob.mesh.resource_name.trim_prefix(PREFIX)
		if not target.has(id):
			continue
		# first 的另外两档是市集附件，归灯台常设灯留在基础档。
		var idx: Variant = area._visual.find_key(ob)
		if idx==null:
			return id+" 出现未登记的重复实物"
		var g: Dictionary = area.index.groups[idx]
		if id=="first" and g.tier!=0:
			continue
		if found.has(id) or not target[id]:
			return id+" 出现重复或未解锁实物"
		if not ob.mesh is ArrayMesh or ob.mesh.get_surface_count()!=1 or ob.get_active_material(0)!=area._rock or area._rock.shader.resource_path!=area.BASE+"20_stone.gdshader":
			return id+" 网格或矿彩材质缺失"
		if ob.transform!=Transform3D.IDENTITY or area._origin.position!=area.ORIGIN:
			return id+" 落点变换异常"
		var a: Array = ob.mesh.surface_get_arrays(0)
		if a.size()!=Mesh.ARRAY_MAX or a[Mesh.ARRAY_VERTEX]==null or a[Mesh.ARRAY_TEX_UV]==null or a[Mesh.ARRAY_COLOR]==null:
			return id+" 无法取回顶点、工艺或颜料"
		for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR]:
			if a[channel].size()!=int(g.v):
				return id+" 通道长度与网格不符"
		found[id] = a
	for key in target:
		if target[key]!=found.has(key):
			return key+" 场景树中未找到预期实物"
	var error := _flowers(found["cut" if cut else "bloom"],cut)
	if error.is_empty():
		error = _lantern(found.first,true)
	if error.is_empty() and served:
		error = _lantern(found.feast,false)
	if error.is_empty() and perfect:
		error = _garland(found.garland)
	if error.is_empty() and served and not cut and not control_checked:
		error = _control(found.bloom,found.feast)
	if not error.is_empty():
		return error
	if area.flair.hot!=served:
		return "共桌热气与试味记录不一致"
	measured += "，共桌灯 %d，合味小灯 %d，归灯台灯 1" % [int(found.has("feast")),7 if found.has("garland") else 0]
	return ""
