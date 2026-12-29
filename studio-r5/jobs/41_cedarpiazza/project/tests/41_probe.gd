extends SceneTree
const T = preload("res://districts/glass_deep/41_cedarpiazza/41_traveler.gd")
const R = preload("41_routes.gd")
const S = preload("res://districts/glass_deep/41_cedarpiazza/module.tscn")
var m
var p
func _initialize():call_deferred("run")
func walk(key: String, route: Array) -> bool:
	var begin:float=p.step_total
	for q in R.path(route):
		var target: Vector3=m.ORIGIN+Vector3(q.x,0,q.y)
		var offset: Vector3=target-p.position
		offset.y=0
		if not p.step_by(offset,false):
			print("中断 ",key," ",p.position-m.ORIGIN," 指向 ",q," 原因 ",p.stop_reason)
			return false
	print(key," ",snappedf(p.step_total-begin,.01),"m ",p.position-m.ORIGIN," 交互 ",m.nearest(p.position))
	return true
func run():
	m=S.instantiate();root.add_child(m)
	p=T.new();root.add_child(p);p.start(m)
	await physics_frame
	await physics_frame
	var route:=R.START+R.TO_MILL+R.TO_OVEN+R.TO_SIDE+R.TO_TABLE+R.HOME+[[0,0]]
	var north:Array=R.NORTH+m.city.paths.north
	var east:Array=R.EAST+m.city.paths.east
	var valley:Array=R.WEST+m.city.paths.valley+R.SOUTH
	var spring:Array=R.NORTH+m.city.paths.north.slice(0,10)+m.city.paths.orchard+m.city.paths.spring.slice(2)+R.rev(m.city.paths.east.slice(0,8))+R.rev(R.EAST)
	var ok:=true
	for row in [["市街",route],["北口",north+R.rev(north)],["东口",east+R.rev(east)],["谷底",valley],["果园",spring]]:
		# 每条独立诊断均从出生点重开，正式验收另做全程连续实走。
		p.position=m.ORIGIN
		if not walk(row[0],row[1]):ok=false
		await physics_frame
	quit(0 if ok else 2)
