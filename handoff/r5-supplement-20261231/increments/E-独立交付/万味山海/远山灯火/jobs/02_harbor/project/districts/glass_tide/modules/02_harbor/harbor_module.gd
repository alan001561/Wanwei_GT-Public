extends Node3D

const Profile = preload("res://districts/glass_tide/modules/02_harbor/terrain_profile.gd")
const Hills = preload("headlands.gd")
const ReefLife = preload("res://districts/glass_tide/modules/02_harbor/reef_life.gd")
const Contact = preload("res://districts/glass_tide/modules/02_harbor/pad_contact.gd")
const REEF_TILE := Vector2i(63,64)
const UPPER_TILE := Vector2i(64,63)

const GROUND_SHADER = preload("res://districts/glass_tide/modules/02_harbor/tidal_stone.gdshader")
const CLIFF_STONE = preload("res://districts/glass_tide/modules/03_streets/surfaces/rock_face_03/Diffuse.jpg")
const WATER_SHADER = preload("res://districts/glass_tide/modules/02_harbor/cove_water.gdshader")

@export_enum("4:4","8:8","16:16") var terrain_step_m: int = 8
@export var build_runtime_mesh := true

const FirGroves = preload("groves.gd")
var groves:Node3D
var focus := Vector3.ZERO
var night_amount := 0.0
var low_detail := false
var _terrain_material: ShaderMaterial
var _water_material: ShaderMaterial
var _grids := {}
var _cold_axes := {}
var _shared_ocean := false
var _sea_only: Array[MeshInstance3D] = []
var _terrain_group := -1
var _tiles: Array[Dictionary] = []
var _reef_tile: Node3D
var _reef_paving := PackedVector2Array()
var _colonies: MeshInstance3D

func _ready() -> void:
	if build_runtime_mesh:
		_init_materials()
		if _terrain_group == -1:
			_prepare_tiles()
			for i in _tiles.size():
				_sample_tile(i,_tiles)
			finish_terrain_sampling()

func set_focus(p: Vector3) -> void:
	focus = p
	if groves and groves.has_method("track"):groves.track(p)
	if _terrain_material:
		_terrain_material.set_shader_parameter("focus_xz", Vector2(p.x,p.z))

func set_night(amount: float) -> void:
	night_amount = clampf(amount, 0.0, 1.0)
	if groves:
		groves.material.set_shader_parameter("night",night_amount)
		groves.hamlets.material.set_shader_parameter("night",night_amount)
	if is_instance_valid(_colonies):
		_colonies.mesh.surface_get_material(0).set_shader_parameter("night",night_amount)
	for material in [_terrain_material, _water_material]:
		if material:
			material.set_shader_parameter("night", night_amount)

func set_low_detail(enabled: bool) -> void:
	low_detail = enabled
	if groves:groves.detail(low_detail)
	_update_reef_detail()
	for material in [_terrain_material, _water_material]:
		if material:
			material.set_shader_parameter("low_detail", enabled)

func _update_reef_detail() -> void:
	if not is_instance_valid(_reef_tile):
		return
	if not low_detail and not _reef_paving.is_empty():
		_colonies = ReefLife.new().build(_grids[REEF_TILE],_reef_paving,night_amount)
		_reef_paving = PackedVector2Array()
		if _colonies:
			_reef_tile.add_child(_colonies)
	if is_instance_valid(_colonies):
		_colonies.visible = not low_detail

func floor_height(p: Vector3) -> float:
	if not Profile.in_bounds(p):
		return -INF
	var key := Vector2i(floori(p.x / 256.0) + 64, floori(p.z / 256.0) + 64)
	# 加载中不查询连续曲面：它在台阶与粗网格陡岸之间不等于脚下三角形。
	var ready_grid := _grids.has(key)
	var grid: Dictionary
	if ready_grid:
		grid = _grids[key]
	else:
		var axis_key := Vector3i(key.x,key.y,terrain_step_m)
		if not _cold_axes.has(axis_key):
			_cold_axes[axis_key] = {"xs":_axis(key.x,true),"zs":_axis(key.y,false)}
		grid = _cold_axes[axis_key]
	var xs: PackedFloat32Array = grid.xs
	var zs: PackedFloat32Array = grid.zs
	var col := maxi(0, xs.bsearch(p.x) - 1)
	var row := maxi(0, zs.bsearch(p.z) - 1)
	var tx := inverse_lerp(xs[col], xs[col+1], p.x)
	var tz := inverse_lerp(zs[row], zs[row+1], p.z)
	var i := row * xs.size() + col
	var j := i + xs.size()
	if not ready_grid:
		var a := Vector2(xs[col],zs[row])
		if key==UPPER_TILE and Contact.contains(a):
			return Contact.cold_height(a,Vector2(p.x,p.z))
		var h10 := _land(Vector2(xs[col+1],zs[row])).x
		var h01 := _land(Vector2(xs[col],zs[row+1])).x
		if tx+tz<=1.0:
			return _land(a).x*(1.0-tx-tz)+h10*tx+h01*tz
		return _land(Vector2(xs[col+1],zs[row+1])).x*(tx+tz-1.0)+h01*(1.0-tx)+h10*(1.0-tz)
	var v: PackedVector3Array = grid.vertices
	if key==UPPER_TILE and grid.patches.has(i):
		return Contact.height(grid.patches[i],v,Vector2(p.x,p.z))
	if tx + tz <= 1.0:
		return v[i].y * (1.0-tx-tz) + v[i+1].y * tx + v[j].y * tz
	return v[j+1].y * (tx+tz-1.0) + v[j].y * (1.0-tx) + v[i+1].y * (1.0-tz)

static func _land(p:Vector2)->Vector4:
	return Hills.sample(p,Profile.surface(p))

static func _land_normal(p:Vector3)->Vector3:
	var pos:=Vector2(p.x,p.z)
	return Vector3(_land(pos-Vector2.RIGHT).x-_land(pos+Vector2.RIGHT).x,2.,_land(pos-Vector2.DOWN).x-_land(pos+Vector2.DOWN).x).normalized()

func blocked(p: Vector3) -> bool:
	if groves and groves.blocked(p):return true
	if Profile.blocked(p):return true
	if p.y<=.04 or not Profile.in_bounds(p):return false
	if p.x>=-175. and p.z>=-172. and p.z<=147.:return false
	var h:=floor_height(p)
	if not is_finite(h) or p.y>h+2. or h<1.42:return false
	if absf(h-Profile.floor_height(p))<.12:return false
	var dx:=floor_height(p+Vector3.RIGHT*.5)-floor_height(p-Vector3.RIGHT*.5)
	var dz:=floor_height(p+Vector3.BACK*.5)-floor_height(p-Vector3.BACK*.5)
	return dx*dx+dz*dz>1.16

func anchors() -> Array:
	return Profile.anchors()

func use_shared_ocean(shared: bool) -> void:
	_shared_ocean = shared
	if _water_material:
		_water_material.set_shader_parameter("river_only",shared)
	for tide in _sea_only:
		if is_instance_valid(tide):
			tide.visible = not shared

func _init_materials() -> void:
	_terrain_material = ShaderMaterial.new()
	_terrain_material.shader = GROUND_SHADER
	_terrain_material.set_shader_parameter("cliff_stone",CLIFF_STONE)
	_water_material = ShaderMaterial.new()
	_water_material.shader = WATER_SHADER
	use_shared_ocean(_shared_ocean)
	set_night(night_amount)
	set_low_detail(low_detail)
	set_focus(focus)

func _prepare_tiles() -> void:
	for ix in range(Profile.TILE_FIRST, Profile.TILE_LAST + 1):
		var xs := _axis(ix,true)
		for iz in range(Profile.TILE_FIRST, Profile.TILE_LAST + 1):
			_tiles.append({"ix":ix,"iz":iz,"xs":xs,"zs":_axis(iz,false)})

func begin_terrain_sampling() -> void:
	if not build_runtime_mesh or _terrain_group!=-1 or not _grids.is_empty() or OS.has_feature("web") or OS.get_processor_count()<4:
		return
	_prepare_tiles()
	_terrain_group=WorkerThreadPool.add_group_task(_sample_tile.bind(_tiles),_tiles.size(),1,false,"Harbor terrain")
	if _terrain_group==-1:
		_tiles.clear()

func finish_terrain_sampling() -> bool:
	var overlapped := _terrain_group!=-1
	if overlapped:
		WorkerThreadPool.wait_for_group_task_completion(_terrain_group)
		_terrain_group=-1
	for i in _tiles.size():
		add_child(_build_tile(_tiles[i]))
		_tiles[i]={}
	_tiles.clear()
	_cold_axes.clear()
	if not groves and _grids.size()==64:
		groves=FirGroves.new();groves.name="岬湾松岭";add_child(groves);groves.build(self)
		groves.detail(low_detail)
		set_night(night_amount)
		set_focus(focus)
	return overlapped

# 同轴相邻块始终使用同一排顶点；细分不依赖相机位置，不产生 T 形裂缝。
func _axis(tile: int, east: bool) -> PackedFloat32Array:
	var coords := PackedFloat32Array()
	var start := int(tile * Profile.TILE_SIZE_M + Profile.TILE_ORIGIN_M)
	for m in range(start,start + 256):
		var fine := (m >= -176 and m <= 104) if east else (m >= -16 and m <= 128)
		var upper := (m >= 120 and m <= 224) if east else (m >= -180 and m <= -24)
		if fine or (upper and m % 2 == 0) or m % terrain_step_m == 0:
			coords.append(m)
		if east and m >= -82 and m < -66:
			coords.append(m + 0.25)
		if east and m == -71:
			coords.append(-70.25)
	coords.append(start + 256)
	return coords

static func _sample_tile(index: int, tiles: Array[Dictionary]) -> void:
	var tile := tiles[index]
	var xs: PackedFloat32Array=tile.xs
	var zs: PackedFloat32Array=tile.zs
	var stride := xs.size()
	var vertices := PackedVector3Array()
	var water := PackedVector3Array()
	var normals := PackedVector3Array()
	var paving := PackedVector2Array()
	var depths := PackedVector2Array()
	var indices := PackedInt32Array()
	var wet := PackedInt32Array()
	var cells := PackedInt32Array()
	var upper := Vector2i(tile.ix,tile.iz)==UPPER_TILE
	for z in zs:
		for x in xs:
			var s := _land(Vector2(x,z))
			vertices.append(Vector3(x,s.x,z))
			water.append(Vector3(x,s.y,z))
			paving.append(Vector2(s.z,s.w))
			depths.append(Vector2(s.y - s.x,s.w))
	for row in zs.size():
		for col in stride:
			var i := row * stride + col
			var j := i + stride
			if col == 0 or row == 0 or col == stride - 1 or row == zs.size() - 1:
				normals.append(_land_normal(vertices[i]))
			else:
				var dx := vertices[i+1] - vertices[i-1]
				var dz := vertices[j] - vertices[i-stride]
				normals.append(dz.cross(dx).normalized())
			if col == stride - 1 or row == zs.size() - 1:
				continue
			if upper and Contact.contains(Vector2(xs[col],zs[row])):
				cells.append(i)
				continue
			# Godot 正面顺时针；可见表面与单面碰撞共享同一索引。
			var cell := PackedInt32Array([i,i+1,j, i+1,j+1,j])
			indices.append_array(cell)
			# 沿同一条对角线裁掉全干半格，不能由另一半的湿点替它出水。
			if depths[i+1].x > 0 or depths[j].x > 0:
				wet.append_array(cell)
			elif depths[i].x > 0 or depths[j+1].x > 0:
				if depths[i].x > 0:
					wet.append_array(PackedInt32Array([i,i+1,j]))
				if depths[j+1].x > 0:
					wet.append_array(PackedInt32Array([i+1,j+1,j]))
	tiles[index]={"ix":tile.ix,"iz":tile.iz,"xs":xs,"zs":zs,"vertices":vertices,"water":water,
		"normals":normals,"paving":paving,"depths":depths,"indices":indices,"wet":wet,"patches":{}}
	if not cells.is_empty():
		Contact.append_cells(tiles[index],cells)

func _build_tile(tile: Dictionary) -> Node3D:
	var key:=Vector2i(tile.ix,tile.iz)
	var root := Node3D.new()
	root.name = "Tile_%03d_%03d" % [key.x,key.y]
	var vertices: PackedVector3Array = tile.vertices
	var normals: PackedVector3Array = tile.normals
	var water: PackedVector3Array = tile.water
	var paving: PackedVector2Array = tile.paving
	var depths: PackedVector2Array = tile.depths
	var indices: PackedInt32Array = tile.indices
	var wet: PackedInt32Array = tile.wet
	_grids[key] = {"xs":tile.xs, "zs":tile.zs, "vertices":vertices,"patches":tile.patches}
	var ground := _mesh(vertices,normals,paving,depths,indices,_terrain_material)
	ground.name = "Ground"
	root.add_child(ground)
	var body := StaticBody3D.new()
	body.name = "Collision"
	var collision := CollisionShape3D.new()
	collision.shape = ground.mesh.create_trimesh_shape()
	body.add_child(collision)
	root.add_child(body)
	if not wet.is_empty():
		var up := PackedVector3Array()
		up.resize(water.size())
		up.fill(Vector3.UP)
		var tide := _mesh(water,up,depths,paving,wet,_water_material)
		tide.name = "TidalWater"
		tide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# 纯海面块由总装的海洋独占。混合块仍由河口着色器按片元衔接。
		var sea_only := true
		for k in wet:
			if water[k].y>=0.025:
				sea_only = false
				break
		if sea_only:
			_sea_only.append(tide)
			tide.visible = not _shared_ocean
		root.add_child(tide)
	if key == REEF_TILE:
		_reef_tile = root
		_reef_paving = paving
		_update_reef_detail()
	return root

func _mesh(points: PackedVector3Array, normals: PackedVector3Array, uv: PackedVector2Array,
		uv2: PackedVector2Array, indices: PackedInt32Array, material: Material) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0,material)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	return instance
