extends "res://tests/44_traverse.gd"

## 补测短廊、南水榭与八园外环反向。进度不并入长路去重。
func _run() -> void:
	demo=load(GUEST).instantiate()
	root.add_child(demo)
	court=demo.court
	await physics_frame
	await physics_frame
	var data:Dictionary=court.library.terrain.paths
	var start:Array=[[0,0,0]]
	var east:Array=data.east_home.slice(0,6)
	var west:Array=data.west_home.slice(0,6)
	east.reverse()
	west.reverse()
	var garden:Array=start+data.upper+data.garden_short+data.ring_12.slice(2)+[[47,0,-12]]+east
	var inner:Array=start+data.upper+data.garden_return+[[-47,0,-34],[-47,0,-23.1]]+west
	var southern:Array=start+data.south_home+data.ring_45.slice(2)+data.ring_56+data.ring_67+west
	var green:Array=start+data.upper+[[0,0,-45.5],[0,0,-49.964],[5.033,0,-50.27],[7.71,0,-50.766]]
	for name in ["ring_12","ring_23","ring_34","ring_45","ring_56","ring_67","ring_78","ring_81"]:
		green.append_array(data[name])
	var reverse_bridge:Array=data.upper.duplicate()
	reverse_bridge.reverse()
	green.append_array([[-11.36,0,-48.6],[-10,0,-45.5],[0,0,-45.5]]+reverse_bridge+start)
	# 穿越原来的新旧台面交线，经过东侧两根新增柱脚与景石间隙。
	var southern_pier:Array=start+data.south_home.slice(0,3)+[[-1.42,0,30.423],[.83,0,30.68],[2.635,0,30.795],
		[4.419,0,30.875],[4.3,0,34.214],[1.417,0,34.255],[.16,0,34.202],[-2.966,0,34.31],
		[-3.236,0,33.477],[-2.766,0,31.944],[-3,0,30],[0,0,14],[0,0,8],[0,0,0]]
	var routes:Dictionary={"东侧短廊":garden,"西侧短廊":inner,"南榭回园":southern,"八庭外环":green,"南榭绕柱过接面":southern_pier}
	var success:=0
	for name in routes:
		if await _both_ways(routes[name],name):success+=1
		else:
			printerr("44 园路失败 ",name," ",reason)
			break
	print("短长联络  双向 ",success," / ",routes.size(),"  原始里程米 ",snappedf(total,.01),"  胶囊步 ",step_count)
	demo.queue_free()
	await process_frame
	await process_frame
	if success==routes.size():print("44_LOOPS_PASS")
	quit(0 if success==routes.size() else 1)
