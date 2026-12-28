extends RefCounted
## 工坊母件直读，无插件，无外部路径。轴和绕序由工坊处理，灯具与鱼群共享网格。
const PATH:="res://districts/glass_deep/25_moonpool/25_workshop.w25"
const STRIDE:=44
var library:={}
var count:={}
var report:={}

func prepare(material: ShaderMaterial) -> bool:
	var f:=FileAccess.open(PATH,FileAccess.READ)
	if f==null: return false
	if f.get_buffer(4).get_string_from_ascii()!="MP25" or f.get_32()!=1: return false
	var total:=f.get_32()
	if total!=13: return false
	for number in total:
		var length:=f.get_32()
		var vc:=f.get_32()
		var ic:=f.get_32()
		if length>100 or vc>60000 or ic>200000 or ic%3!=0: return false
		var id:=f.get_buffer(length).get_string_from_ascii()
		if not id.begins_with("25_") or library.has(id): return false
		var data:=f.get_buffer(vc*STRIDE)
		var idx:=f.get_buffer(ic*4).to_int32_array()
		if idx.size()!=ic or data.size()!=vc*STRIDE: return false
		var p:=PackedVector3Array()
		var n:=PackedVector3Array()
		var c:=PackedColorArray()
		var u:=PackedVector2Array()
		var v:=PackedVector2Array()
		p.resize(vc)
		n.resize(vc)
		c.resize(vc)
		u.resize(vc)
		v.resize(vc)
		for j in vc:
			var b:=j*STRIDE
			p[j]=Vector3(data.decode_float(b),data.decode_float(b+4),data.decode_float(b+8))
			n[j]=Vector3(data.decode_float(b+12),data.decode_float(b+16),data.decode_float(b+20))
			u[j]=Vector2(data.decode_float(b+24),data.decode_float(b+28))
			v[j]=Vector2(data.decode_float(b+32),data.decode_float(b+36))
			c[j]=Color8(data[b+40],data[b+41],data[b+42],data[b+43])
			if not p[j].is_finite() or absf(n[j].length()-1.0)>.01: return false
		for i in idx:
			if i<0 or i>=vc: return false
		var a: Array=[]
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX]=p
		a[Mesh.ARRAY_NORMAL]=n
		a[Mesh.ARRAY_TEX_UV]=u
		a[Mesh.ARRAY_TEX_UV2]=v
		a[Mesh.ARRAY_COLOR]=c
		a[Mesh.ARRAY_INDEX]=idx
		var out:=ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		out.surface_set_material(0,material)
		out.surface_set_name(0,id)
		out.resource_name=id
		library[id]=out
		count[id]=0
		report[id]={"vertices":vc,"faces":ic/3,"bounds":out.get_aabb()}
	return f.get_position()==f.get_length()

func make(parent: Node,short_name: String,pos: Vector3,angle:=0.0,unit:=1.0,limit:=105.0) -> MeshInstance3D:
	var id:="25_"+short_name
	var m:=MeshInstance3D.new()
	m.name=id+"_"+str(count[id])
	m.mesh=library[id]
	count[id]+=1
	m.position=pos
	m.rotation.y=angle
	m.scale=Vector3.ONE*unit
	m.visibility_range_end=limit
	m.visibility_range_end_margin=.09*limit
	parent.add_child(m)
	return m

func on_floor(parent: Node,short_name: String,pos: Vector3,angle:=0.0,unit:=1.0,limit:=105.0) -> MeshInstance3D:
	var mesh: ArrayMesh=library["25_"+short_name]
	return make(parent,short_name,pos-Vector3.UP*mesh.get_aabb().position.y*unit,angle,unit,limit)
