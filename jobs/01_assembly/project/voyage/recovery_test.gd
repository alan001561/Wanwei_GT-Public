extends SceneTree
## 只在全新测试目录注入故障。存档和海图均不写到发行版或玩家位置。
const Book = preload("res://voyage/logbook.gd")
const Water = preload("res://voyage/soundings.gd")
var game
var work := ""
var failures := 0
var cases := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	cases+=1
	if not ok:
		failures+=1
		push_error("RECOVERY "+label)

func write(path: String,bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()

func old_record(path: String,p: Vector3,mode: int) -> void:
	var cfg := ConfigFile.new()
	var values := {"version":2,"pos":p,"target_yaw":-.87,"target_pitch":-.26,
		"weather":2,"mode":mode,"site":0,"phase":2,"meals":4,"seen":129}
	for key in values:
		cfg.set_value("run",key,values[key])
	expect(cfg.save(path)==OK,"创建旧航记")

func saves() -> void:
	var path := work.path_join("old.cfg")
	game.save_path=path
	old_record(path,game.SPAWN,game.WALK)
	expect(game.restore() and game.meals==4 and game.phase==2 and game.seen==129,"恢复 v2")
	expect(is_equal_approx(game.yaw,-.87) and is_equal_approx(game.pitch,-.26),"旧档朝向")
	game.meals=5
	expect(game.save_game() and Book.read(path).get("version")==3,"v3 写入")
	var good := FileAccess.get_file_as_bytes(path)
	expect(Book.read(path+".bak").get("version")==2,"旧档备份")
	expect(DirAccess.make_dir_absolute(path+".new")==OK,"写入障碍")
	game.meals=6
	expect(not game.save_game() and good==FileAccess.get_file_as_bytes(path),"写入失败保留原档")
	expect(DirAccess.remove_absolute(path+".new")==OK,"解除障碍")
	expect(game.save_game() and Book.read(path+".bak").get("meals")==5,"轮换备份")
	var damaged := FileAccess.get_file_as_bytes(path)
	damaged[80]^=1
	write(path,damaged)
	expect(game.restore() and game.meals==5,"等长损坏回退")
	expect(game.save_game() and Book.read(path+".bak").get("meals")==5,"不以坏档更新备份")
	path=work.path_join("bad.cfg")
	game.save_path=path
	var before: Vector3 = game.pos
	for text in ["[run]\nversion=2\npos=Vector3(NaN,1,2)","GT3 0\nnot_json","[run]\nmode=13","[other]\n"]:
		write(path,text.to_utf8_buffer())
		expect(not game.restore() and game.pos==before and game.meals==5,"坏档不改玩家状态")
	old_record(path,Vector3(16384,0,0),game.SAIL)
	expect(not game.restore() and game.pos==before,"排除世界外")
	old_record(path,game.SPAWN*Vector3(1,0,1),game.SAIL)
	expect(not game.restore() and game.pos==before,"不把船放到陆地")
	old_record(path,game.store.position,game.WALK)
	expect(game.restore() and game.pos.distance_to(game.store.position)>.54 and game.safe_walk(game.pos).is_finite(),"摊位内安全恢复")
	expect(is_equal_approx(game.yaw,-.87),"修复落点保持朝向")

func ocean() -> void:
	var c := Water.new()
	var tile := Water.tile_path(Vector2i(63,64))
	var local := work.path_join(tile)
	DirAccess.make_dir_recursive_absolute(local.get_base_dir())
	for rel in ["ready.json","sea_lattice.i32","tiles_index.json"]:
		write(work.path_join(rel),FileAccess.get_file_as_bytes("res://"+rel))
	expect(c.load_chart(work),"载入隔离海图")
	var manifest := work.path_join("ready.json")
	var original := FileAccess.get_file_as_bytes(manifest)
	var info: Dictionary = JSON.parse_string(original.get_string_from_utf8())
	var addresses: String = info.hydrography
	for replacement in ["O","A","C","G","?"]:
		var mutated := addresses
		mutated[63+64*128]=replacement
		info.hydrography=mutated
		write(manifest,JSON.stringify(info).to_utf8_buffer())
		expect(not c.load_chart(work) and is_nan(c.bed(-120,64)),"拒绝伪造港口水深 "+replacement)
	write(manifest,original)
	expect(c.load_chart(work),"损坏海图复原")
	expect(is_nan(c.bed(-120,64)),"必需块缺失")
	expect(c.kind_at(c.cell(-7000,-7000))==Water.OPEN and c.bed(-7000,-7000)<=-12,"合法外海水深")
	var raw:=FileAccess.get_file_as_bytes("res://"+tile)
	raw[17]^=2
	write(local,raw)
	expect(c.load_chart(work) and is_nan(c.bed(-120,64)),"等长损坏")
	raw[17]^=2
	write(local,raw)
	expect(c.load_chart(work) and c.bed(-120,64)<-4,"修复后重载")
	expect(c.cell(-.01,-.01)==Vector2i(63,63) and c.cell(0,0)==Vector2i(64,64),"负坐标边界")
	expect(is_nan(c.bed(16384,0)) and is_nan(c.bed(-16384.1,0)),"世界边界")
	expect(not game.pilot.clear(Vector3(-16381,0,-1024),PI/2),"船头越界")
	expect(not game.pilot.clear(Vector3(-96,0,64),-PI/2),"船头接触栈桥")
	expect(game.pilot.clear(Vector3(10240,0,512),0) and game.pilot.overhead>28 and is_finite(game.pilot.overhead),"穿过鲸门")
	expect(not game.pilot.clear(Vector3(6,0,-9704.5),0) and game.pilot.overhead<=0,"低桥拦帆")

func width_at(z:float) -> float:
	var stations:Array=game.pilot.STATIONS
	for i in range(1,stations.size()):
		var a:Vector2=stations[i-1]
		var b:Vector2=stations[i]
		if -z>=a.x and -z<=b.x:
			return lerpf(a.y,b.y,inverse_lerp(a.x,b.x,-z))
	return 0.

# 从实际渲染网格取顶点，逐帧施加船体随浪纵摇、横摇与橹轴变换。
# 在泊位只改变操舵和海况，不用这些姿态测试冒充实航。
func rigging() -> void:
	var sea=game.sea
	var ship=sea.boat
	var paddles=ship.sculls
	for low:bool in [false,true]:
		sea.set_low_detail(low)
		var blade:PackedVector3Array=paddles.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var canvas:PackedVector3Array=ship._body.mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
		var hull:PackedVector3Array=ship._body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var tips:=PackedVector3Array()
		for points:PackedVector3Array in [hull,canvas]:
			for p:Vector3 in points:
				if p.y>7.95:
					tips.append(p)
		expect(tips.size()>1 and blade.size()>50,"桅顶和双橹网格非空")
		for velocity:float in [0.,3.9,-3.5,12.5]:
			paddles.reset()
			var nearest:=INF
			var outer:=0.
			var highest:=-INF
			var deepest:=INF
			var sample:=Vector3.ZERO
			var contacts:=[0,0]
			var limits:=Vector2(INF,-INF)
			for frame in 168:
				var yaw:=PI*.5+.68*sin(frame*.044)
				sea.set_boat_pose(game.MOORING,yaw,velocity)
				sea.ocean_surface.advance(1./60.)
				sea._float_boat()
				paddles.advance(1./60.,ship.transform*ship._body.transform,velocity,yaw,sea.ocean_surface)
				var body:Transform3D=ship._body.transform
				for p:Vector3 in tips:
					highest=maxf(highest,(body*p).y+ship.position.y)
				for side in 2:
					if paddles.contacts[side].is_finite():
						contacts[side]+=1
					var to_ship:Transform3D=body*paddles.poses[side]
					for p:Vector3 in blade:
						var v:=to_ship*p
						var space:=width_at(v.z)-absf(v.x)
						limits.x=minf(limits.x,v.z)
						limits.y=maxf(limits.y,v.z)
						outer=maxf(outer,absf(v.x))
						deepest=minf(deepest,v.y+ship.position.y)
						if space<nearest:
							nearest=space
							sample=v
			print("RIG low=",low," speed=",velocity," x=",outer," z=",limits," min_m=",nearest," at=",sample," top=",highest," wet=",contacts," depth=",deepest)
			expect(nearest>=.025,"船舷保护不足 低档=%s 速度=%s 最近点=%s 余量=%s"%[low,velocity,sample,nearest])
			expect(deepest> -game.pilot.DRAFT,"桨尖不可低于保护吃水线")
			expect(highest<8.71,"帆桅超出检验高度")
			if absf(velocity)>0. and absf(velocity)<5.:
				expect(contacts[0]>0 and contacts[1]>0,"正倒两向实桨均应入水")
	sea.set_low_detail(false)
	paddles.reset()
	sea.set_boat_pose(game.MOORING,PI/2,0.)

func run() -> void:
	work="user://recovery_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(work)!=OK:
		quit(1)
		return
	game=load("res://voyage/harbor.tscn").instantiate()
	game.save_path=work.path_join("test.cfg")
	root.add_child(game)
	await physics_frame
	await physics_frame
	saves()
	ocean()
	rigging()
	var tile := work.path_join(Water.tile_path(Vector2i(63,64)))
	for path in [tile,tile.get_base_dir(),work.path_join("tiles"),work.path_join("old.cfg"),
			work.path_join("old.cfg.bak"),work.path_join("bad.cfg"),work.path_join("ready.json"),
			work.path_join("sea_lattice.i32"),work.path_join("tiles_index.json"),work]:
		expect(DirAccess.remove_absolute(path)==OK,"清理测试副本 "+path.get_file())
	print("RECOVERY ","PASS" if not failures else "FAIL"," cases=",cases," failures=",failures)
	quit(1 if failures else 0)
