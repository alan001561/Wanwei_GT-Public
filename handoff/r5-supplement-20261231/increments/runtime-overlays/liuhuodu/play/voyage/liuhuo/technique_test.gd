extends "res://voyage/liuhuo/photo.gd"
## 摊前固定站位，关闭 HUD。不跳动画时间，按 60 Hz 拍正面与斜前方。
const BEATS:=[
	[.57,1.13,1.83,2.18,2.49,2.89,3.41],
	[.52,1.94,3.12],
	[1.26,1.96,2.82],
	[.82,2.03,2.79],
	[.51,.72,.87,1.09,1.57,2.46,3.03],
	[.4,.67,.85,1.08,1.37,1.53,2.71],
	[.42,1.98,2.76],
	[1.62,2.11,2.71],
	[.43,1.69,1.825,2.32]]
func check_it(ok:bool,reason:String) -> bool:
	if not ok:
		push_error(reason);fails+=1
	return ok

func record(s:String) -> void:
	var img:=root.get_texture().get_image()
	if img.save_jpg(work.path_join(s+".jpg"),.912)!=OK:fails+=1

func run() -> void:
	var opts=OS.get_cmdline_user_args()
	work=ProjectSettings.globalize_path("res://../验收/").path_join("手艺" if opts.is_empty() else opts[0].get_file())
	DirAccess.make_dir_recursive_absolute(work)
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	g=load("res://voyage/harbor.tscn").instantiate()
	g.automated=true
	g.save_path="user://journey_test_hands_%s.cfg"%OS.get_process_id()
	root.add_child(g)
	var f=g.market
	await process_frame
	g.chart.hide()
	g.nightbook.hide()
	g.nightbook.set_process(false)
	g.host_met=1
	f.apply_record()
	var total:=0
	for i in [0,4,5,1,2,3,6,7,8]:
		if opts.has("--three") and i not in [0,4,5]:continue
		for side in (2 if i in [0,4,5] else 1):
			var base:Vector3=f.actor_pos(i)
			var m:=Basis(Vector3.UP,f.AZ[i])
			var from:Vector3=f.service(i)
			var aim:=base+m*Vector3(.004,1.102,.422)
			if side==1:
				from=base+m*Vector3(1.238 if i!=5 else -1.235,0,2.118)
			await look(from,aim,1,0)
			g.eye.fov=29. if side==0 else 26.5
			for k in 10:await RenderingServer.frame_post_draw
			var st=f.stoves[i]
			f.act(i,"cook")
			var anim:AnimationPlayer=f.people[i].anim
			var times:Array=BEATS[i];var idx:=0
			var held:=Vector3.INF;var max_delta:=0.
			var afloat_count:=0;var last_frame:=false
			var shortest:=INF;var lowest:=INF;var highest:=-INF
			var max_x:=-INF;var min_x:=INF;var settle:=0
			var is_hand:bool=i in [0,4,5]
			for tick in 247:
				await RenderingServer.frame_post_draw
				var t:float=anim.current_animation_position
				if t>.22 and t<3.95 and tick<238:
					if i==4:
						if not held.is_finite():held=st.palm
						max_delta=maxf(max_delta,held.distance_to(st.palm))
					if i in [0,4,5]:
						if st.prop.visible and not last_frame:afloat_count+=1
						last_frame=st.prop.visible
						var at:Vector3=st.pinch if i==0 else st.palm if i==4 else st.ladle
						min_x=minf(min_x,at.x);max_x=maxf(max_x,at.x)
						lowest=minf(lowest,at.y);highest=maxf(highest,at.y)
						if i==5 and t>.53 and t<.945:shortest=minf(shortest,st.palm.distance_to(st.ladle))
						if i==5 and st.prop.visible and absf(t-1.1)<.064 and st.prop.position.distance_to(st.ladle)<.008:settle+=1
				if idx<times.size() and t>=times[idx]:
					record("%d-%d-%02d"%[i,side,idx]);total+=1
					if side==0 and i in [0,4,5]:print("HAND ",i," t=",snappedf(t,.01)," tip=",st.pinch if i==0 else st.launch if i==4 else st.ladle," food=",st.prop.position if st.prop.visible else Vector3.ZERO)
					idx+=1
			print("SKILL ",i," view=",side," cues=",st.cues," frames=",idx)
			if is_hand:print("TRAJECTORY ",i," x=",Vector2(min_x,max_x)," y=",Vector2(lowest,highest)," support_drift=",max_delta," arcs=",afloat_count," nearest=",shortest if i==5 else 0.," on_spoon=",settle)
			check_it(idx==times.size() and anim.current_animation=="cook" and st.on_stage,"四秒后继续演示")
			if i==0:check_it(afloat_count==1 and (max_x-min_x)>.24 and highest-lowest>.23 and lowest>.936,"米线从原碗提起，跨碗再落下")
			if i==4:check_it(max_delta<.006 and afloat_count==3 and st.cues==3,"托面稳定，三片分别有回声")
			if i==5:check_it(shortest<.154 and settle>1 and afloat_count==2 and st.cues==2,"鱼丸两次入勺")
			if i in [2,7,8]:check_it(st.cues==1,"木模或锅巴的一声")
			f.act(i,"idle")
			await RenderingServer.frame_post_draw
			check_it(not st.on_stage and (not st.prop or not st.prop.visible) and (not st.sound or not st.sound.playing),"还原待机")
			g.eye.fov=69.
	g.queue_free()
	await process_frame
	await process_frame
	print("KITCHEN VIEWS ","PASS" if fails==0 else "FAIL"," frames=",total," errors=",fails)
	quit(0 if fails==0 else 1)
