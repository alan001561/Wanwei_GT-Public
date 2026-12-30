extends Node3D
## 归灯宴来客。出生点与对话站位都在街道一侧，保留街心给通行。
const MODELS := "res://voyage/characters/"
const Attention := preload("res://voyage/attention.gd")
const IDS := ["youtiao","hongshu","guokui","zongzi","lvdou","taohua","ciba","guihua",
	"tangyuan","hetao","xueli","tuanzi","tangou","tanghulu"]
const NAMES := ["油条","烤红薯","锅盔烧饼","粽叶粽","绿豆糕","桃花酥","红糖糍粑","桂花糕",
	"芝麻汤圆","红枣核桃","冰糖雪梨","抹茶团子","桂花糖藕","糖葫芦"]
const SAY := [
	"趁着船还没靠岸，先来半根脆的？","把热薯揣在袖里，海风就吹不透了。",
	"这炉烧饼敲起来，比驿站的铜铃还响。","我给归船留了一条粽叶，结要朝着家。",
	"绿豆淘了三遍，才有这么细的一口。","花瓣落进酥皮，春天就多住了一晚。",
	"你听，一杵一声，隔着雾都找得到我。","第一屉桂花糕，给走得最远的人。",
	"别咬得太急，芝麻还烫着呢。","一枣藏一仁，航路上的口粮就齐了。",
	"夜里喊过船号，回来喝盏梨汤吧。","茶末过了细筛，团子才有这一抹青。",
	"藕孔灌满糯米，封好，慢火等一潮。","冰壳照得见港灯。想看看我另一身行头吗？"]
const POSTS := [
	Vector3(-71,2.4,66.38),Vector3(-58,2.46,58.83),Vector3(-47,2.55,59.02),
	Vector3(-53,4.2,99),Vector3(-35,2.67,49.94),Vector3(-7,3.05,45.22),
	Vector3(17,3.78,39.48),Vector3(37,4.39,34.05),Vector3(-14,3.0,53),
	Vector3(-37,4.2,96.58),Vector3(-18,3.68,78),Vector3(-56,3.62,84.6),
	Vector3(-41,5.2,119.4),Vector3(-62,2.43,64.82)]
const FACING := [PI,.36,3.5,-PI/2,.36,3.37,3.37,3.37,-PI/2,PI,PI/2,-PI/2,0.,3.5]
const PLACES := ["栈桥东口","抵港长街","绞糖桥西","仓巷西口","鱼市道口","客栈东街","跨街灯架",
	"石阶驿亭","客栈南街","海仓横巷","南街坡道","潮阶上口","海仓南街","出港灯下"]
const AGAIN := [
	"你一回头，我就知道该下第二锅了。","潮水又涨了半尺，烤炉也该添炭了。",
	"今天的饼沿烙了灯纹，带给船上的伙伴吧。","粽绳打个活结，单手也能解。",
	"这块压了叶脉的，留着配新茶。","桥那头吹来一阵花香，你也闻到了？",
	"刚舂好的糍粑，蘸点红糖才不粘手。","你看这簇金桂，蒸过一回还带着香。",
	"数到第三回水开，汤圆才算熟透。","带枣出海记得封紧口，别让潮气钻进去。",
	"梨汤还温着，先坐一会儿再赶路。","新摘的茶叶有点苦，正好配甜团子。",
	"桂花撒得早了留不住香，等出锅再放。","你再猜猜，这串糖衣里藏了几颗山楂？"]
var game
var feet:Array[Vector3]=[]
var live:Dictionary={}
var pending:Dictionary={}
var talking:=-1
var until:=0.
var current:=-1
var lock_until:=0.
var incoming:=""
var loaded:=0
var _focus:=Vector3.INF
var _last_radius:=-1.
var _inflight:=-1
var changing:=false
var changed_at:=-10.
var spoken:=""

func bind(host:Node3D) -> void:
	game=host
	for post:Vector3 in POSTS:
		var y:float=game.island.floor_height(post)
		feet.append(Vector3(post.x,y,post.z))
	refresh()

func asset(i:int) -> String:
	var variant:="" if i!=13 else ("_winter" if game.winter!=changing else "_spring")
	return MODELS+IDS[i]+variant+".glb"

func blocked(p:Vector3) -> bool:
	if absf(p.x)>85. or p.z<24. or p.z>124.:
		return false
	for i in feet.size():
		var diff:Vector3=p-feet[i]
		if absf(diff.y)>.96 or diff.length_squared()>1.55:
			continue
		var d:=diff.rotated(Vector3.UP,-FACING[i])
		if Vector2(d.x,d.z).length_squared()<.61**2:
			return true
		if absf(d.x)<.87 and d.z>0. and d.z<.58:
			return true
	return false

func _radius() -> float:
	var max_d:=19. if game.low else 34.
	if game.mode==game.VIEW:
		max_d*=1.3
	if game.mode==game.SAIL:
		max_d=0.
	return max_d

func refresh() -> void:
	if not game:
		return
	_focus=game.pos
	var max_d:=_radius()
	_last_radius=max_d
	pending.clear()
	for i in feet.size():
		var d:=feet[i].distance_to(_focus)
		if i==13 and changing and (max_d==0. or d>max_d or not live.has(i)):
			changing=false
		if live.has(i) and (d>max_d+4. or max_d==0.):
			live[i].node.hide()
			live[i].node.queue_free()
			live.erase(i)
		if (not live.has(i) or live[i].file!=asset(i)) and d<=max_d and max_d>0.:
			pending[i]=d
	if _inflight>=0 and (not pending.has(_inflight) or asset(_inflight)!=incoming):
		_inflight=-1
	if talking>=0 and feet[talking].distance_to(_focus)>4.5:
		talking=-1
	set_process(true)

func mount(i:int,model:PackedScene) -> bool:
	pending.erase(i)
	if _try_mount(i,model):
		return true
	load_failed(i)
	return false

func _has_visible_mesh(actor:Node3D) -> bool:
	for part in actor.find_children("*","MeshInstance3D",true,false):
		var mesh:=part as MeshInstance3D
		if not mesh.mesh or mesh.mesh.get_surface_count()<1:
			continue
		var ancestor:Node=mesh
		while ancestor and ancestor!=actor:
			if ancestor is Node3D and not ancestor.visible:
				break
			ancestor=ancestor.get_parent()
		if ancestor==actor:
			return true
	return false

func _try_mount(i:int,model:PackedScene) -> bool:
	if not model or not model.can_instantiate() or (live.has(i) and live[i].file==asset(i)):
		return false
	var raw:=model.instantiate()
	if not (raw is Node3D):
		if raw:
			raw.free()
		return false
	var node:=raw as Node3D
	var anim:=node.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if not anim or not anim.has_animation("idle") or not anim.has_animation("greet"):
		node.free()
		return false
	var rigs:=node.find_children("*","Skeleton3D",true,false)
	if rigs.size()!=1 or not node.visible or not _has_visible_mesh(node):
		node.free()
		return false
	var rig:=rigs[0] as Skeleton3D
	var attention:=Attention.new()
	attention.name="听潮"
	rig.add_child(attention)
	if not attention.setup(i):
		node.free()
		return false
	anim.get_animation("idle").loop_mode=Animation.LOOP_LINEAR
	anim.get_animation("greet").loop_mode=Animation.LOOP_NONE
	var previous=live.get(i)
	if previous:
		previous.node.name=IDS[i]+"_old"
	node.name=IDS[i]
	node.position=feet[i]
	node.rotation.y=previous.node.rotation.y if previous else FACING[i]
	add_child(node)
	anim.play("idle")
	anim.seek(fposmod(i*.71,anim.get_animation("idle").length),true)
	live[i]={"node":node,"anim":anim,"file":asset(i),"attention":attention}
	if previous:
		previous.node.hide()
		previous.node.queue_free()
		if i==13 and changing:
			if talking==i:
				talking=-1
			game.winter=not game.winter
			changing=false
			changed_at=game.running_time
			node.scale=Vector3(1.025,.935,1.025)
			node.create_tween().tween_property(node,"scale",Vector3.ONE,.33).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			var label:="糖葫芦 · "+("冬装" if game.winter else "双髻红裙")
			game.chart.flash(label if game.save_game() else "换装未写入 · 按 F6 重试")
	loaded+=1
	return true

func greet() -> void:
	if current<0 or not live.has(current):
		game.chart.flash("走到来客跟前，再按 Q 问候")
		return
	if game.running_time<lock_until or changing:
		return
	var fresh:bool=(game.met & (1<<current))==0
	game.met|=1<<current
	talking=current
	spoken=SAY[current] if fresh else AGAIN[current]
	if game.chart.tracked==current:
		game.chart.tracked=-1
	var player:AnimationPlayer=live[current].anim
	game.score.cue(fresh)
	player.clear_queue()
	if player.current_animation=="greet":
		player.seek(0.,true)
	else:
		player.play("greet",.19)
	player.queue("idle")
	player.set_blend_time("greet","idle",.28)
	until=game.running_time+4.3
	lock_until=game.running_time+1.
	if fresh and not game.save_game():
		game.chart.flash("已相识 · 航记写入失败，按 F6 重试")

func change_outfit() -> void:
	if changing or game.running_time-changed_at<.44:
		return
	if current!=13 or not live.has(13) or (game.met & (1<<13))==0:
		game.chart.flash("先到糖葫芦面前按 Q 问候")
		return
	changing=true
	game.score.cue()
	refresh()

func load_failed(i:int) -> void:
	if i==13 and changing:
		changing=false
		game.chart.flash("新装未到 · 保留原装，按 V 重试")

func can_see(i:int,delta:Vector3) -> bool:
	var forward:=Vector3.BACK.rotated(Vector3.UP,game.yaw)
	if forward.dot(delta.normalized())<.59 or game.pitch>.59 or game.pitch< -1.08:
		return false
	# 房间墙壁使用街面的米制碰撞，和行走保持相同的高度判定。
	for k in range(1,ceili(delta.length()/.19)):
		if game.island.blocked(feet[i]+delta.normalized()*(.19*k)):
			return false
	return true

func count_met() -> int:
	var count:=0
	for i in feet.size():
		count+=int((game.met & (1<<i))!=0)
	return count

func _process(dt:float) -> void:
	if _radius()!=_last_radius or game.pos.distance_squared_to(_focus)>2.25 or (changing and feet[13].distance_to(game.pos)>_last_radius):
		refresh()
	if incoming!="":
		var state:=ResourceLoader.load_threaded_get_status(incoming)
		if state!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var file:=incoming
			var slot:=_inflight
			_inflight=-1
			incoming=""
			var model:=ResourceLoader.load_threaded_get(file) as PackedScene
			if slot>=0 and pending.has(slot) and asset(slot)==file:
				if not mount(slot,model):
					push_warning("未能装入 "+file)
	if incoming=="" and not pending.is_empty():
		var pick:int=pending.keys()[0]
		for i:int in pending:
			if pending[i]<pending[pick]:
				pick=i
		incoming=asset(pick)
		if ResourceLoader.load_threaded_request(incoming,"PackedScene")!=OK:
			load_failed(pick)
			push_error("无法读取 "+incoming)
			incoming=""
			pending.erase(pick)
		else:
			_inflight=pick
	current=-1
	if game.mode!=game.WALK or game.traveling:
		return
	var best:=2.86
	for i:int in live:
		var delta:Vector3=game.pos-feet[i]
		var dist:=delta.length()
		var angle:float=atan2(delta.x,delta.z)
		var diff:=angle_difference(FACING[i],angle)
		var turn:=clampf(diff*.28,-.33,.33)*(1.-smoothstep(1.8,4.3,dist))*(1.-smoothstep(1.2,1.88,absf(diff)))
		var actor:Node3D=live[i].node
		actor.rotation.y=lerp_angle(actor.rotation.y,FACING[i]+turn,1.-exp(-dt*3.2))
		var pose:Attention=live[i].attention
		pose.active=dist<(6. if game.low else 10.)
		if pose.active:
			var reply:float=game.running_time-until+4.3 if talking==i and until>game.running_time else -1.
			pose.attend(diff,delta,angle_difference(FACING[i],actor.rotation.y),game.running_time,reply)
		if dist<best and absf(delta.y)<.76 and absf(diff)<1.91 and can_see(i,delta):
			best=dist
			current=i

func _exit_tree() -> void:
	if incoming!="":
		ResourceLoader.load_threaded_get(incoming)
		incoming=""
