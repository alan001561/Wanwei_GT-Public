extends SceneTree
## 检查渡内实际步道、遮挡、海床、接驳位与原航线。不依靠可见性判断碰撞。
var cases:=0
var failures:=0
func expect(ok:bool,what:String) -> void:
	cases+=1
	if not ok:
		failures+=1
		if failures<10:push_error(what)

func _initialize() -> void:run.call_deferred()
func run() -> void:
	var g=load("res://voyage/harbor.tscn").instantiate()
	g.automated=true
	g.save_path="user://journey_test_site_%d.cfg"%Time.get_ticks_usec()
	root.add_child(g)
	await physics_frame
	await physics_frame
	var f=g.market
	var sea_max:=-INF
	var count:=0
	var nearest:=INF
	for x in range(-290,-221):
		for z in range(90,111):
			var h:float=g.soundings.bed(x,z)
			expect(is_finite(h) and h<0,"水街区域需保持海底 "+str(Vector2(x,z)))
			count+=1
			sea_max=maxf(sea_max,h)
	for i in g.trips.size():
		var route:PackedVector3Array=g.Navigation.outbound(g.sea.route_manifest(),i,g.MOORING)
		for j in range(1,route.size()):
			for x in range(-290,-221):
				for z in [90,110]:
					var point:=Vector3(x,0,z)
					nearest=minf(nearest,Geometry3D.get_closest_point_to_segment(point,route[j-1],route[j]).distance_to(point))
	print("DECK sea_max=",sea_max," centre=",g.soundings.bed(-256,100)," depth_points=",count," nearest_route=",nearest)
	expect(nearest>22.,"航线间距不足")
	var a:Array=f.anchors()
	var names:={}
	expect(a.size()==13 and g.island.anchors().size()==561,"新增十三个可达点")
	for target in a:
		var p:Vector3=target.position
		expect(not names.has(target.id),"挂点不重复")
		names[target.id]=1
		expect(g.safe_walk(p).is_equal_approx(p),"步行挂点受阻 "+target.id)
		expect(not g.safe_walk(Vector3(p.x,0,p.z)).is_finite(),"水面不能当甲板 "+target.id)
	for low in [false,true]:
		f.set_low_detail(low)
		g._place(f.LANDING,g.WALK,0.,-.07)
		expect(f.in_market() and f.visible,"甲板在场")
		for i in 9:
			var point:Vector3=f.actor_pos(i)
			var basis:=Basis(Vector3.UP,f.AZ[i])
			expect(not g.safe_walk(point).is_finite(),"灶内不可穿人")
			expect(not g.safe_walk(point+basis*Vector3(0,0,1.18)).is_finite(),"摊位实体碰撞")
			g._place(f.service(i),g.WALK,f.AZ[i],-.15)
			expect(f.who_near()==i,"可面向交谈 "+str(i))
			g.yaw+=PI
			expect(f.who_near()!=i,"背对不可交谈")
		for s in [-1.,1.]:
			for z in 7:
				var p:Vector3=f.CENTER+Vector3(f.SIDEBOARD.x+(z-3)*.655*-s,0,4.31*s)
				g._place(p,g.WALK,0 if s<0 else PI,0.)
				expect(f.dessert_near()==z+(0 if s<0 else 7),"南北食案的名字应逐格对上")
			expect(not g.safe_walk(f.CENTER+Vector3(f.SIDEBOARD.x,0,f.SIDEBOARD.z*s)).is_finite(),"食案不可穿")
		for edge in [Vector3(26.2,0,0),Vector3(-26.1,0,0),Vector3(0,0,9.03),Vector3(0,0,-8.91),f.TABLE]:
			expect(not g.safe_walk(f.CENTER+edge).is_finite(),"护栏和桌子有实体")
		for z in range(-8,9,2):
			for x in range(-26,32,3):
				var test:=Vector3(-256+x,0,100+z)
				if not f.hull(test):continue
				for angle in [0.,PI*.25,PI*.5]:
					expect(not g.pilot.clear(test,angle),"船不能驶入灶船或泊船 "+str(test)+" at "+str(angle))
		expect(g.pilot.clear(g.MOORING,PI/2),"本港泊位依然可用")
		g._place(g.VIEWS[1],g.VIEW,0.,0.)
		for tick in 100:
			if f.people.is_empty() and f._pending<0:break
			await process_frame
		expect(not f.visible and f.people.is_empty(),"离开后释放渡上演员")
		expect(not g.pilot.clear(Vector3(-256,0,100),.475),"远处仍拒绝不安全船位")
		g._place(f.LANDING,g.WALK,0.,0.)
		for tick in 240:
			if f.people.has(8):break
			await process_frame
		expect(f.people.has(8) and f.visible,"回渡口可重见余晚")
		print("DECK low=",low," dishes=",f.dishes.size()," residents=",f.sweets.size()," post_lights=",f.stars.size()," anchors=",names.size()," active=",f.people.size())
	print("LIUHUO DECK ","PASS" if failures==0 else "FAIL"," checks=",cases," failures=",failures)
	g.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)
