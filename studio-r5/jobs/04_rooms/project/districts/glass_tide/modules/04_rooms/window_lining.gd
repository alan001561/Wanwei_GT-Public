extends "joinery.gd"

const AMBER := preload("tableware/amber.gdshader")

func _pane(r: Dictionary, p: Vector3, size: Vector2, yaw: float, power: float, paper := false, floor_ray := false) -> void:
	var face := MeshInstance3D.new()
	var card := QuadMesh.new()
	card.size = size
	var effect := ShaderMaterial.new()
	effect.shader = AMBER
	effect.resource_name = "潮窗透纸" if paper else "格影"
	effect.set_shader_parameter("paper",paper)
	effect.set_shader_parameter("floor_ray",floor_ray)
	effect.set_shader_parameter("strength",power)
	effect.set_shader_parameter("mirror",-1.0 if yaw>0 else 1.0)
	card.material = effect
	face.mesh = card
	face.name = "透纸" if paper else ("潮窗斜光" if floor_ray else "格影")
	face.position = p
	face.rotation.y = yaw
	if floor_ray:
		face.rotation.x = -PI*0.5
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.visibility_range_end = 15.0
	r.node.add_child(face,true)
	r.glazing.append({"light":effect,"face":face,"strength":power,"paper":paper,"floor_ray":floor_ray})

func install(r: Dictionary) -> void:
	var side := 1.0 if r.spec.window_side=="right" else -1.0
	var yaw := -side*PI*0.5
	var height := float(r.spec.window_height)-0.128
	var width := float(r.spec.window_width)
	var center: Vector3 = r.window-Vector3.RIGHT*side*0.223
	begin(r.node)
	# 两扇压在窗台内侧的窄竹格。中间留出窗宽一半，内层沿用现有灯火状态。
	for sign_z: float in [-1,1]:
		var c := center+Vector3.BACK*sign_z*(width*0.5-0.37)
		plank(c,Vector3(0.021,height,0.60),"dark")
		_pane(r,c-Vector3.RIGHT*side*0.013,Vector2(0.56,height-0.045),yaw,0.86,true)
		for s: float in [-1,1]:
			plank(c+Vector3.BACK*s*0.30,Vector3(0.063,height,0.04),"cedar")
			plank(c+Vector3.UP*s*(height*0.5-0.013),Vector3(0.064,0.026,0.58),"honey")
		var front := c-Vector3.RIGHT*side*0.028
		ring(front,0.18,0.015,"honey",Vector3.RIGHT,32)
		ring(front,0.199,0.006,"gold",Vector3.RIGHT,32)
		for s: float in [-1,1]:
			for t: float in [-1,1]:
				var foot := front+Vector3.BACK*t*0.097
				rail(foot+Vector3.UP*s*0.168,foot+Vector3.UP*s*(height*0.5-0.02),0.014,0.014,"cedar")
			plank(front+Vector3.UP*s*(height-0.045)*0.3,Vector3(0.021,0.02,0.57),"cedar")
		var corner := Vector3(sign_z*(r.half-0.079),r.spec.height/2,-r.depth+0.079)
		plank(corner,Vector3(0.16,r.spec.height,0.16),"cedar")
		for y: float in [0.32,0.39,2.86,2.93]:
			plank(Vector3(corner.x,y,corner.z),Vector3(0.171,0.032,0.171),"bronze")
	finish("内窗竹格")
	var lattice := r.node.get_node("内窗竹格") as MeshInstance3D
	lattice.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lattice.visibility_range_end = 17.0
	_pane(r,Vector3(side*(r.half-0.021),1.01,center.z),Vector2(width+0.7,1.44),yaw,0.31)
	_pane(r,Vector3(side*(r.half-2.05),1.84,-r.depth+0.012),Vector2(3.81,2.45),0.0,0.27)
	_pane(r,Vector3(side*(r.half-2.48),0.012,center.z+0.36),Vector2(width*1.37,4.35),yaw,0.28,false,true)
