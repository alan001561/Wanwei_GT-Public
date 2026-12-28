extends RefCounted

const Land = preload("res://districts/glass_deep/21_mossdelta/21_land.gd")
const O := Land.O
var zone
var faults := 0
var point := O
var walked := 0.
var segments := 0
var samples := 0
var peak_drift := 0.
var rays := 0
var enabled := true
var distance_counted := 0.
var counted_bins := {}
var owner_path := ""

func run(instance) -> bool:
	zone=instance
	var start:=Time.get_ticks_msec()
	print("21 · ",Engine.get_version_info().string,"  独立场景实走，同一 stride 函数，单步上限 0.165 米")
	var sum := 0.
	for id in Land.GATES:
		var approach:Array=zone.APPROACH[id].duplicate()
		var rows:Array=zone.land.roads[id]
		var path:=[]
		var done:bool=true
		for r in rows:
			if r.p.distance_to(rows[-1].p)<10.99: break
			path.append(Vector2(r.p.x,r.p.z))
		var last:Vector3=zone.land.landing[id]-Land.GATES[id][1]*.88
		path.append(Vector2(last.x,last.z))
		point=O
		walked=0
		done=follow(approach)
		print(id,"  入口至洞口 %.3f m"%walked)
		if not done:continue
		walked=0
		owner_path=id
		done=follow(path)
		owner_path=""
		if not done:continue
		var outbound:=walked
		sum+=walked
		var info:Dictionary=zone.context(point)
		if info.get("key","")!=id or not zone.act(point,id).ok:
			fail("未触发 "+id+" 终点 "+str(info))
		var beyond:Vector3=zone.stride(point,Land.GATES[id][1]*4.)
		if (beyond-O-zone.land.landing[id]).dot(Land.GATES[id][1])>-.20:
			fail("越过关闭边口 "+id)
		point=beyond
		path.reverse()
		approach.reverse()
		walked=0
		done=follow(path) and follow(approach)
		if point.distance_to(O)>.008:fail("未回到入口 "+id)
		print(id,"  洞口至绳前 %.3f m  返程至渡口 %.3f m  路径完成 %s"%[outbound,walked,done])
		if not done:break
	var state:Dictionary=zone.snapshot()
	for season in [false,true]:
		var season_state:=state.duplicate(true)
		season_state.wet=season
		zone.restore(season_state)
		if season:
			for id in Land.GATES:
				var way:Array=zone.APPROACH[id].duplicate()
				point=O
				walked=0.
				var pass_out:=follow(way)
				way.reverse()
				var pass_back:=pass_out and follow(way)
				print("丰水渡口连接 ",id," 往返 %.3f m"%walked," 抵达 ",pass_out," 归岸 ",pass_back)
		for path in [zone.SHORT,zone.COOK,zone.HIGH]:
			var p:Vector2=path[0]
			point=O+Vector3(p.x,zone.land.grid(p.x,p.y),p.y)
			walked=0
			if follow(path):
				print("丰水" if season else "枯水","短线路段 ",p," 到 ",path.back(),"  %.2f m"%walked)
	zone.restore(state)
	for b in zone.land.bridges:
		var a:Vector3=b.strip.front()
		point=O+a
		walked=0.
		follow([Vector2(b.x1,b.z),Vector2(b.x0,b.z)])
		print("桥上往返 Z=",b.z,"  %.3f m"%walked)
	for room in zone.land.huts:
		var p:Vector3=room.p
		point=O+p+Vector3.BACK*4.88
		walked=0.
		if follow([Vector2(p.x,p.z)]):
			if zone.context(point).get("key","")!=room.key:fail("进屋未找到器物 "+room.title)
			if follow([Vector2(p.x,p.z+4.88)]):print(room.title,"  进出 %.3f m"%walked)
	print("三条互不重合的洞内路线，仅计去程 %.3f m。主谷连接段、返回、短线、桥和棚舍均未计入。"%sum)
	print("移动采样 ",samples,"，地面射线 ",rays,"，最大高度差 %.6f m，异常 %d，耗时 %d ms"%[peak_drift,faults,Time.get_ticks_msec()-start])
	distance_counted=sum
	zone.set_focus(O)
	print("按米格交叉复核 ",counted_bins.size()," 格，检查不同岔路是否占用同格。")
	return faults==0 and sum>=6000 and rays>100

func follow(path:Array) -> bool:
	for target in path:
		var q:=Vector3(target.x,0,target.y)
		segments+=1
		var close:=0
		while true:
			var err:Vector3=q-(point-O)
			err.y=0.
			if err.length()<=.002:break
			var v:=err.limit_length(.154)
			var old:=point
			point=zone.stride(point,v,false)
			samples+=1
			if point==old:
				fail("受阻 目标 %s 停在 %s 下一步 %s 高 %.3f -> %.3f 深 %.3f 实体 %s 桥上 %s" % [q,old-O,v,old.y-O.y,zone.floor_height(old+v)-O.y,zone.foot_info(old+v).depth,zone.land.obstructed(old+v-O),zone.land.on_bridge(old-O)])
				return false
			walked+=point.distance_to(old)
			if owner_path!="":
				var addr:=Vector2i(floori(point.x),floori(point.z))
				if counted_bins.has(addr) and counted_bins[addr]!=owner_path:fail("路线里程交叠 "+str(addr))
				counted_bins[addr]=owner_path
			close+=1
			if close>2200:fail("未收敛");return false
			if enabled and samples%57==0:
				rays+=1
				var query:=PhysicsRayQueryParameters3D.create(point+Vector3.UP*.145,point-Vector3.UP*.15)
				var hit:Dictionary=zone.get_world_3d().direct_space_state.intersect_ray(query)
				if hit.is_empty():
					fail("走到无碰撞面点 "+str(point-O))
				else:
					var drift:float=absf(hit.position.y-point.y)
					peak_drift=maxf(peak_drift,drift)
					if drift>.04:fail("脚底碰撞偏离 "+str(point-O)+" / "+str(drift))
				zone.set_focus(point)
	return true

func fail(msg:String) -> void:
	faults+=1
	if faults<=16:print("异常 ",msg)
