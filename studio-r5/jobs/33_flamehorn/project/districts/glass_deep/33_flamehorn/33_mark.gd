extends MeshInstance3D
const MAT:=preload("33_mark.gdshader")
var paint: ShaderMaterial
var ring_size:=1.

func _init():
	paint=ShaderMaterial.new();paint.shader=MAT
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override=paint

func shape(land,center: Vector3,dir: Vector3,design: int,tint: Color,inner:=0.,outer:=1.,angle:=PI,span:=0.,extent:=Vector2.ONE) -> void:
	paint.set_shader_parameter("design",design);paint.set_shader_parameter("tint",tint)
	paint.set_shader_parameter("radii",Vector2(inner,outer));paint.set_shader_parameter("span",span);paint.set_shader_parameter("angle",angle)
	position=center;rotation.y=atan2(dir.x,dir.z)
	var size:=1. if design in [3,4] else outer+.13
	var m:=ArrayMesh.new();var v:=PackedVector3Array();var u:=PackedVector2Array();var idx:=PackedInt32Array()
	var w:=maxi(1,ceili(2.*size*extent.x)) if land!=null else 1
	var h:=maxi(1,ceili((2.*size+span)*extent.y)) if land!=null else 1
	for row in range(h+1):
		for col in range(w+1):
			var pt:=Vector2(lerpf(-size,size,col/float(w)),lerpf(-size,size+span,row/float(h)))
			var p:=Vector3(pt.x*extent.x,.023,pt.y*extent.y)
			if land!=null:
				var q:=center+basis*p
				var y:float=land.sample(q.x,q.z)
				if is_finite(y):p.y+=y-center.y+.044
			v.append(p);u.append(pt)
			var k:=row*(w+1)+col
			if row<h and col<w:idx.append_array(PackedInt32Array([k,k+1,k+w+1,k+1,k+w+2,k+w+1]))
	var a:=[];a.resize(Mesh.ARRAY_MAX);a[Mesh.ARRAY_VERTEX]=v;a[Mesh.ARRAY_TEX_UV]=u;a[Mesh.ARRAY_INDEX]=idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a);mesh=m
	if design==3:paint.render_priority=-4
	elif design<3:paint.render_priority=5

func pressure(t: float, danger: float, fade:=1.) -> void:
	paint.set_shader_parameter("pulse",t);paint.set_shader_parameter("active",danger);paint.set_shader_parameter("fade",fade)
