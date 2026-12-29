extends RefCounted
# 局部米制，次序 XYZ。定机位用实际地面高程，不能从桥面直接减固定高度代替桥下落脚。
const Sight=preload("41_sightlines.gd")
const CASES=[
	["开场红帷", Vector3.ZERO, Vector3(-4.67,2.84,-14.12), ["stall"], "entry"],
	["开场案面", Vector3.ZERO, Vector3(-4.67,1.02,-13), ["stall"], "entry"],
	["桂柱遮挡对照", Vector3.ZERO, Vector3(-4.67,2.84,-14.12), ["portico"], "blocked"],
	["沿街看摊", Vector3(0,0,-2.4), Vector3(-4.67,2.84,-14.12), ["stall"], "street"],
	["渠边看水轮", Vector3(10.15,0,-29), Vector3(13,2.18,-45.416), ["41_wheel"], "street"],
	["磨坊看石磨", Vector3(4,0,-38), Vector3(4,1.246,-45.4), ["grinder","41_mill_runner"], "street"],
	["穹顶看窑口", Vector3(-25,0,-62), Vector3(-25,1.306,-73.4), ["oven"], "street"],
	["剧场望长台", Vector3(-84,0,-43.89), Vector3(-103,.94,-46.183), ["supper","41_bread"], "street"],
	["北桥上沿渠", Vector3(-38,-1,-300), Vector3(-41.86,-.65,-316), ["waterway_north"], "street"],
	["北谷望券", Vector3(-57,-31,-338), Vector3(-38,-8,-349), ["waterway_north"], "street"],
	["东桥上沿渠", Vector3(316,-1.5,45), Vector3(346,-1.15,48.86), ["waterway_east"], "street"],
	["东谷望券", Vector3(346,-33,66), Vector3(334,-9,45), ["waterway_east"], "street"]
]
var sight:=Sight.new()
var issues: Array[String]=[]
var records:=[]
var tests:=0

func check(ok: bool, label: String) -> void:
	tests+=1
	if not ok:
		issues.append(label)
		print("【视线异常】",label)

static func frame(game, row: Array) -> Dictionary:
	var city=game.city
	var floor_pos: Vector3=city.ORIGIN+row[1]
	var y: float=city.floor_height(floor_pos+Vector3.UP*.36)
	if not is_finite(y) or absf(y-floor_pos.y)>.42:return {}
	floor_pos.y=y
	if city.blocked(floor_pos):return {}
	var entry: bool=row[4]=="entry"
	var eye: Vector3=game.pawn.lens.global_position if entry else floor_pos+Vector3.UP*1.5
	var aim: Vector3=city.ORIGIN+row[2]
	var basis: Basis=game.pawn.lens.global_basis if entry else Basis.looking_at(aim-eye,Vector3.UP)
	return {"foot":floor_pos,"eye":eye,"basis":basis,"aim":aim}

static func xyz(p: Vector3) -> Array:
	return [snappedf(p.x,.0001),snappedf(p.y,.0001),snappedf(p.z,.0001)]

func hits_between(city, eye: Vector3, target: Vector3, nearby: Array=[]) -> Array:
	var a: Vector3=eye-city.ORIGIN
	var b: Vector3=target-city.ORIGIN
	var hits:=[]
	var candidates:=nearby if not nearby.is_empty() else sight._visible_near(city,eye,eye.distance_to(target)+.25)
	for rec in candidates:
		var bounds: AABB=rec[3]
		if not bounds.has_point(a) and bounds.intersects_segment(a,b)==null:continue
		var inverse: Transform3D=rec[2]
		var hit: Dictionary=rec[1].intersect_segment(inverse*a,inverse*b)
		if hit.is_empty():continue
		var loc: Vector3=inverse.affine_inverse()*hit.position
		hits.append({"mesh":rec[0],"meters":a.distance_to(loc),"local":xyz(loc)})
	hits.sort_custom(func(x,y):return x.meters<y.meters)
	return hits

func _measure(game, id: int, low: bool) -> void:
	var city=game.city
	var row: Array=CASES[id]
	var label: String=("低档" if low else "近景")+"·"+row[0]
	var f:=frame(game,row)
	check(not f.is_empty(),label+" 机位脚下无路或被挡")
	if f.is_empty():return
	city.set_focus(f.foot)
	var from_floor:=PhysicsRayQueryParameters3D.create(f.foot+Vector3.UP*.42,f.foot-Vector3.UP*.32,1,[game.pawn.get_rid()])
	from_floor.hit_back_faces=true
	var floor_hit: Dictionary=game.pawn.get_world_3d().direct_space_state.intersect_ray(from_floor)
	check(not floor_hit.is_empty() and absf(floor_hit.position.y-f.foot.y)<.01,label+" 物理落点不符")
	var rel: Vector3=f.basis.inverse()*(f.aim-f.eye)
	var half_height: float=-rel.z*tan(deg_to_rad(game.pawn.lens.fov*.5))
	var screen:=Vector2(.5+rel.x/(2.0*half_height*(16.0/9.0)),.5-rel.y/(2.0*half_height))
	check(rel.z<-.09 and Rect2(.04,.04,.92,.92).has_point(screen),label+" 目标在镜框外")
	var hits:=hits_between(city,f.eye,f.aim)
	var nearest: String=hits[0].mesh if not hits.is_empty() else "无"
	check(nearest.trim_suffix("_lo") in row[3] and hits[0].meters>1.0,label+" 首个命中 "+nearest)
	if row[4]=="blocked":
		check(hits.size()>1 and hits[1].mesh.trim_suffix("_lo")=="stall",label+" 负对照未找到柱后的市摊")
	records.append({"id":id,"title":label,"mode":row[4],"island_foot":xyz(f.foot),"island_eye":xyz(f.eye),
		"local_target":xyz(row[2]),"direction":xyz(-f.basis.z),"viewport_16_9":[snappedf(screen.x,.0001),snappedf(screen.y,.0001)],
		"first_two":hits.slice(0,2)})
	print(label,"  视线首个命中 ",nearest,"  眼位 ",xyz(f.eye-city.ORIGIN))

func survey(game) -> void:
	var city=game.city
	var start: Vector3=game.pawn.position
	var odo: float=game.pawn.step_total
	var original: bool=city.low_detail
	check(start==city.ORIGIN and game.pawn.lens.current,"未使用实际入口镜头")
	for low in [false,true]:
		city.set_low_detail(low)
		for id in CASES.size():_measure(game,id,low)
		sight.tables.clear()
	city.set_low_detail(original)
	city.set_focus(start)
	check(records.size()==CASES.size()*2 and sight.issues.is_empty(),"视线样本不全或网格读取失败")
	check(game.pawn.position==start and game.pawn.step_total==odo,"定机位影响行走计数")
	print("前向视线  ",records.size()," 个样本  异常 ",issues.size())
