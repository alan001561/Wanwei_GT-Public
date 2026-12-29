extends RefCounted

const POOL=preload("shaders/39_pool.gdshader")
const SPRAY=preload("shaders/39_spray.gdshader")
const JET=preload("shaders/39_jet.gdshader")
var sheets:Array=[]
var mats:Array=[]
var pools:Array=[]
var flickers:Array=[]
var low:=false
var night:=.0
var rain:=.0
var serial:=0

func _shade(shader:Shader,caption:String,params:Dictionary) -> ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=shader
	m.resource_name="39_"+caption
	m.set_shader_parameter("night",night)
	for k in params:m.set_shader_parameter(k,params[k])
	mats.append(m)
	return m

func _skin(parent:Node3D,name:String,p:Vector3,verts:PackedVector3Array,uv:PackedVector2Array,inds:PackedInt32Array,normals:PackedVector3Array,m:ShaderMaterial,cut:float) -> MeshInstance3D:
	var data:Array=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=verts
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_INDEX]=inds
	data[Mesh.ARRAY_NORMAL]=normals
	if m.shader==POOL:
		# 汤面与池面的 UV 正向为 +X、+Z，法线纹理也用这一切线系。
		var tangents:=PackedFloat32Array()
		tangents.resize(verts.size()*4)
		for i in verts.size():
			tangents[i*4]=1.
			tangents[i*4+3]= -1.
		data[Mesh.ARRAY_TANGENT]=tangents
	var mesh:=ArrayMesh.new()
	mesh.resource_name="39_"+name
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.surface_set_material(0,m)
	var item:=MeshInstance3D.new()
	item.name="39_"+name+"_%03d"%serial
	serial+=1
	item.mesh=mesh
	item.material_override=m
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.position=p
	item.visibility_range_end=cut
	item.extra_cull_margin=.44
	parent.add_child(item)
	return item

func _indices(sides:int,levels:int,reverse:=false,disk:=false) -> PackedInt32Array:
	var indices:=PackedInt32Array()
	for k in range(levels):
		for j in range(sides):
			var a:=k*(sides+1)+j
			var b:=a+1
			var c:=b+sides+1
			var d:=a+sides+1
			if not disk or k>0:
				indices.append_array(PackedInt32Array([a,b,c] if reverse else [a,c,b]))
			indices.append_array(PackedInt32Array([a,c,d] if reverse else [a,d,c]))
	return indices

func pool(parent:Node3D,p:Vector3,rad:Vector2,soup:=false,impact:=.0,source:=Vector2(.5,.5)) -> MeshInstance3D:
	var verts:=PackedVector3Array()
	var maps:=PackedVector2Array()
	var normals:=PackedVector3Array()
	var n:=32 if soup else 56
	var count:=3 if soup else 12
	for j in range(count+1):
		for i in range(n+1):
			var u:=TAU*i/n
			var v:=Vector2(sin(u),cos(u))*float(j)/count
			verts.append(Vector3(rad.x*v.x,0,rad.y*v.y))
			normals.append(Vector3.UP)
			maps.append(v*.5+Vector2(.5,.5))
	var params:={"scale_m":rad.x,"impact":impact,"rain":rain,"source_uv":source}
	if soup:
		params.merge({"soup":1.,"wave":.00038,"deep":Color("aa6236"),"shoal":Color("e9bb67")})
	var mat:=_shade(POOL,"汤面" if soup else "矿泉",params)
	var item:=_skin(parent,"盏中" if soup else "池面",p,verts,maps,_indices(n,count,true,true),normals,mat,36. if soup else 235.)
	if not soup:pools.append(mat)
	return item

func stream(parent:Node3D,p:Vector3,delta:Vector3,r:float,into_bowl:=false) -> MeshInstance3D:
	var vertices:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var normals:=PackedVector3Array()
	var n:=12
	var count:=18
	var across:=(delta*Vector3(1,0,1)).normalized()
	if across.length()<.01:across=Vector3.BACK
	var side:=across.cross(Vector3.UP).normalized()
	for j in range(count+1):
		var t:=float(j)/count
		var center:=delta*Vector3(t,t*t,t)
		var dir:=(delta*Vector3(1,2.*maxf(.01,t),1)).normalized()
		if into_bowl:
			# 末梢收直，尾环与器内水平面平行。纵向缩放时保持兽口和落点的横向位置。
			center.z=delta.z*t*(2.-t)
			center.x=delta.x*t*(2.-t)
			dir=(delta*Vector3(1.-t,maxf(.01,t),1.-t)).normalized()
		var second:=side.cross(dir).normalized()
		for i in range(n+1):
			var angle:=TAU*i/n
			var axis:=side*cos(angle)+second*sin(angle)
			vertices.append(center+axis*r*(1.-.38*t+.042*sin(5.*angle+12.*t)))
			uv.append(Vector2(float(i)/n,t))
			normals.append(axis)
	var mat:=_shade(JET,"衔泉",{})
	return _skin(parent,"泉注",p,vertices,uv,_indices(n,count,true),normals,mat,134.)

func mist(parent:Node3D,p:Vector3,width:float,height:float,strength:=.45,kind:="steam",layers:=2) -> Node3D:
	var holder:=Node3D.new()
	holder.name="39_气流%03d"%serial
	holder.position=p
	parent.add_child(holder)
	var heat:=kind=="fire"
	var light:=kind=="light"
	for k in range(layers):
		var verts:=PackedVector3Array()
		var uv:=PackedVector2Array()
		var ns:=PackedVector3Array()
		var angle:=float(k)*PI/layers+.155*sin(serial*.174)
		var right:=Vector3(cos(angle),0,sin(angle))
		var forward:=right.cross(Vector3.UP)
		for j in 7:
			var v:=j/6.
			for i in 5:
				var u:=i/4.
				var s:float=width*(u-.5)*(.63+.43*v)
				verts.append(right*s+Vector3.UP*(v*height)+forward*(.17*width*(u-.5)*(u-.5)))
				ns.append(forward)
				uv.append(Vector2(u,1.-v))
		var m:=_shade(SPRAY,"天井光" if light else ("灶焰" if heat else "汤汽"),{"strength":strength,"phase":serial*.732,"fire":float(heat),"curtain":float(light),"drift":width*(.024 if light else .132),"tint":Color("ffdda0") if light else Color("cceae4")})
		var item:=_skin(holder,"热浪",Vector3.ZERO,verts,uv,_indices(4,6),ns,m,141. if width>1 else 29.)
		item.visible=not low or k==0
		sheets.append([item,k])
		if heat:flickers.append(item)
	return holder

func intensity(node:Node3D,value:float) -> void:
	node.visible=value>.005
	if not node.visible:return
	for child in node.get_children():child.material_override.set_shader_parameter("strength",value)

func set_low_detail(enabled:bool) -> void:
	low=enabled
	for layer in sheets:layer[0].visible=not low or layer[1]==0

func set_night(value:float) -> void:
	night=value
	for m in mats:m.set_shader_parameter("night",value)

func set_rain(value:float) -> void:
	rain=value
	for m in pools:m.set_shader_parameter("rain",rain)
