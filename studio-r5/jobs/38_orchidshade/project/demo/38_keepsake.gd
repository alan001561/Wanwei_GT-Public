extends SubViewport

## 随身成品的局部观赏镜头，和园地分开。首次开包时才建立，收好后停绘。
var handle:Node3D
var item:MeshInstance3D
var framing:Camera3D
var angle:=-.22
var pitch:=.15

func present(zone):
	if handle==null:
		own_world_3d=true
		transparent_bg=true
		render_target_update_mode=SubViewport.UPDATE_DISABLED
		gui_disable_input=true
		handle=Node3D.new()
		add_child(handle)
		item=MeshInstance3D.new()
		item.name="38_折荷蜜脯包"
		item.position=Vector3(0,-.092,0)
		handle.add_child(item)
		framing=Camera3D.new()
		framing.name="38_果脯近看"
		framing.near=.01
		framing.far=2.
		framing.fov=36.
		add_child(framing)
		framing.position=Vector3(0,.174,.478)
		framing.look_at(Vector3.ZERO)
		framing.current=true
		var env:=Environment.new()
		env.background_mode=Environment.BG_COLOR
		env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color=Color(.94,.897,.803)
		env.ambient_light_energy=.72
		framing.environment=env
		for sun in [[Vector3(-43.,-26.,0.),Color(1.,.887,.714),1.31],[Vector3(-21.,139.,0.),Color(.66,.854,1.),.87]]:
			var light:=DirectionalLight3D.new()
			light.rotation_degrees=sun[0]
			light.light_color=sun[1]
			light.light_energy=sun[2]
			light.shadow_enabled=false
			add_child(light)
	var side:=352 if zone.low_detail else 640
	size=Vector2i(side,side)
	item.mesh=zone.forms.mesh("pouch_1" if zone.low_detail else "pouch_0")
	angle=-.22
	pitch=.15
	turn(Vector2.ZERO)

func turn(change:Vector2):
	angle=wrapf(angle+change.x,-PI,PI)
	pitch=clampf(pitch+change.y,-.6,.95)
	handle.basis=Basis(Vector3.RIGHT,pitch)*Basis(Vector3.UP,angle)
	render_target_update_mode=SubViewport.UPDATE_ONCE

func stow():
	render_target_update_mode=SubViewport.UPDATE_DISABLED
