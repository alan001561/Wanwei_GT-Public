extends SceneTree
## Counts live mesh references, not imported files or placements. Run on the built game.
const BASE:="res://districts/glass_tide/modules/"
const WHARF:="03_streets/wharf/"
const PLATES:="04_rooms/tableware/"
const SOURCES:={
	"Boulder":"rock_moss_set_01","Frond":"fern_02","Cask":"wooden_barrels_01","Hoop":"barrel_03",
	"Canopy":"island_tree_01","Copse":"island_tree_01","Pine":"pine_sapling_small",
	"Fir":"fir_sapling","Shrub":"shrub_03","Sorrel":"shrub_sorrel_01",
	"Tuft":"grass_bermuda_01","Sunray":"flower_empodium","Treasure":"flower_gazania"
}
const EXT:=["tea_set_01","antique_ceramic_vase_01","wooden_bowl_01","carved_wooden_plate",
	"yellow_onion","brass_pot_01","ceramic_pot"]
const HOUSE:=["osmanthus_rice","bamboo_steamer","hawthorn","weights","tide_bream"]
const SURFACES:=["dark_wooden_planks","patterned_slate_tiles","seaworn_stone_tiles",
	"rock_pitted_mossy","rock_face_03"]
var meshes:={}
var batches:={}
var types:={}
var texture_sets:={}
var materials:={}
var faults:=0
var game

func _initialize() -> void:
	run.call_deferred()

func check(value:bool,reason:String) -> void:
	if not value:
		faults+=1
		push_error(reason)

func register_asset(source:String,name:String) -> void:
	var scene:PackedScene=load(BASE+source+name+".glb")
	var temp:=scene.instantiate()
	for part:MeshInstance3D in temp.find_children("*","MeshInstance3D",true,false):
		meshes[part.mesh]=name
	temp.free()

func texture(tex:Texture2D) -> void:
	if not tex:
		return
	var p:=tex.resource_path
	if not p.begins_with(BASE+"03_streets/surfaces/"):
		return
	var key:=p.get_base_dir().get_file()
	if not texture_sets.has(key):
		texture_sets[key]={}
	texture_sets[key][p.get_file()]=true

func inspect_finish(mat:Material) -> void:
	if not mat or materials.has(mat):
		return
	materials[mat]=true
	if mat is BaseMaterial3D:
		texture(mat.albedo_texture)
		texture(mat.normal_texture)
		texture(mat.roughness_texture)
	elif mat is ShaderMaterial and mat.shader:
		for info in mat.shader.get_shader_uniform_list():
			if info.type==TYPE_OBJECT:
				var value=mat.get_shader_parameter(info.name)
				if value is Texture2D:
					texture(value)

func scan_tree() -> void:
	for draw:GeometryInstance3D in game.find_children("*","GeometryInstance3D",true,false):
		if not draw.is_visible_in_tree() or batches.has(draw.get_instance_id()):
			continue
		var mesh:Mesh
		var count:=1
		if draw is MeshInstance3D:
			mesh=draw.mesh
		elif draw is MultiMeshInstance3D and draw.multimesh:
			mesh=draw.multimesh.mesh
			count=draw.multimesh.visible_instance_count
			if count==-1:
				count=draw.multimesh.instance_count
		if not mesh or count<=0:
			continue
		batches[draw.get_instance_id()]=true
		var label:String=meshes.get(mesh,"")
		if not label.is_empty():
			types[label]=types.get(label,0)+count
		for i in mesh.get_surface_count():
			var mat:Material=draw.material_override
			if not mat:
				mat=draw.get_active_material(i) if draw is MeshInstance3D else mesh.surface_get_material(i)
			if not label.is_empty():
				check(mat!=null,label+" missing finish")
			inspect_finish(mat)

func run() -> void:
	game=load("res://voyage/harbor.tscn").instantiate()
	game.save_path="user://journey_test_art.cfg"
	root.add_child(game)
	for name in SOURCES:
		register_asset(WHARF,name)
	for name in EXT+HOUSE:
		register_asset(PLATES,name)
	for p in [game.SPAWN,Vector3(-92,1.25,64),game.INN,game.VIEWS[4]]:
		game.island.set_focus(p)
		scan_tree()
	for room in game.rooms.room_nodes.values():
		game.island.set_focus(room.position-Vector3(0,0,3))
		scan_tree()
	var unique:={}
	for key in SOURCES.keys()+EXT+HOUSE:
		check(types.get(key,0)>0,"not instantiated: "+key)
		if key in types and key not in HOUSE:
			unique[SOURCES.get(key,key)]=true
	for key in SURFACES:
		check(key in texture_sets,"missing bound textures: "+key)
	print("LIVE MESHES ",types)
	print("LIVE TEXTURES ",texture_sets)
	check(unique.size()==19,"external source count")
	game.queue_free()
	meshes.clear()
	materials.clear()
	await create_timer(.35).timeout
	print("ART ", "PASS" if not faults else "FAIL"," external=",unique.size()," surfaces=",texture_sets.size()," errors=",faults)
	quit(int(faults!=0))
