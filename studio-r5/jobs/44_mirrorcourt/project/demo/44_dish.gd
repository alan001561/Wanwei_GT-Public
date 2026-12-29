extends SubViewportContainer

## 只在来客主动端详时打开。单独的小视口只放漆盘和这一碟糕，不复制主场景或演员。
var window44:SubViewport
var lens44:Camera3D
var plate:MeshInstance3D
var tray:MeshInstance3D
var angle:=0.0
var inclination:=.91
var close_up:=false
var flavor:=-1

func serve(area) -> void:
	name="44_掌中一席"
	anchor_left=.5
	anchor_top=.5
	anchor_right=.5
	anchor_bottom=.5
	offset_left=-364
	offset_right=364
	offset_top=-254
	offset_bottom=176
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	focus_mode=Control.FOCUS_NONE
	stretch=true
	stretch_shrink=2 if area.display.low else 1
	window44=SubViewport.new()
	window44.name="44_看糕"
	window44.own_world_3d=true
	window44.transparent_bg=true
	window44.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
	window44.gui_disable_input=true
	add_child(window44)
	lens44=Camera3D.new()
	lens44.name="44_看糕镜头"
	lens44.near=.025
	lens44.far=3
	lens44.fov=32
	lens44.environment=Environment.new()
	lens44.environment.background_mode=Environment.BG_COLOR
	lens44.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	lens44.environment.ambient_light_color=Color("d4e2dd")
	lens44.environment.ambient_light_energy=.67
	window44.add_child(lens44)
	lens44.current=true
	for row in [[Vector3(-49,-39,0),Color("ffe0b6"),1.13],[Vector3(-25,147,0),Color("a3dce0"),.51]]:
		var light:=DirectionalLight3D.new()
		light.rotation_degrees=row[0]
		light.light_color=row[1]
		light.light_energy=row[2]
		window44.add_child(light)
	tray=MeshInstance3D.new()
	tray.name="44_髹漆托"
	tray.mesh=area.library.form("44_tray",1 if area.display.low else 0)
	window44.add_child(tray)
	plate=MeshInstance3D.new()
	plate.name="44_影青碟"
	plate.mesh=area.library.form("44_cake",1 if area.display.low else 0)
	tray.add_child(plate)
	plate.position=Vector3(0,.022,0)
	flavor=area._held
	plate.material_override=area.library.colors[flavor]
	area.trim_cake(plate,flavor)
	orbit(Vector2.ZERO)

func orbit(delta:Vector2) -> void:
	angle=wrapf(angle+delta.x,-PI,PI)
	inclination=clampf(inclination+delta.y,.36,1.46)
	plate.rotation.y=angle
	var arm:=.747 if close_up else 1.027
	var target:=Vector3.UP*(.106 if close_up else .062)
	lens44.position=target+Vector3(0,sin(inclination),cos(inclination))*arm
	lens44.look_at(target)

func magnify() -> void:
	close_up=not close_up
	orbit(Vector2.ZERO)
