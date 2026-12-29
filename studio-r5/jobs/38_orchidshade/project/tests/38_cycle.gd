extends SceneTree

## 三次单独启动。允许调整采收顺序，第三次重开检查成品、留客碟与返回点。
const Main=preload("res://demo/38_guest.tscn")
const Walk=preload("38_walk.gd")
const H=preload("res://districts/glass_deep/38_orchidshade/38_harvest.gd")
var guest
var nav
var z
var failures:=[]
var batch:=""
var part:=""

func _initialize():
	call_deferred("_go")

func _check(ok:bool,name:String):
	if not ok:failures.append(name)
	print("通过  " if ok else "失败  ",name)

func _press(key:String):
	var current:String=guest.hand.get("id","")
	_check(current==H.NS+key,"窗口交互 "+current+" /预期 "+key)
	nav.tap(KEY_E)
	nav.wait(.25)

func _go():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--cycle="):batch=arg.get_slice("=",1)
		if arg.begins_with("--part="):part=arg.get_slice("=",1)
	if not batch.is_valid_int() or len(batch)>20 or part not in ["1","2","3"]:
		printerr("需给定隔离测试批号 --cycle=数字 以及 --part=1、2 或 3。")
		quit(2)
		return
	guest=Main.instantiate()
	guest.test_mode=true
	root.add_child(guest)
	z=guest.zone
	guest.saved.directory="res://.38_isolated/cycles/"+batch+"/"
	nav=Walk.new(guest,root)
	await physics_frame
	print("进程轮次 ",part,"　独立批号 ",batch,"　启动工序 ",z.snapshot().phase)
	if part=="1":
		_check(guest.saved.read(z).is_empty(),"新进程无本批果笺")
		nav.leg("高枝优先",[Vector3(-3.9,0,-4.2),Vector3(-6,0,-8.9),Vector3(-6,2.55,-16.49)])
		_press("pear")
		nav.leg("由架返桃枝",[Vector3(-6,0,-8.77),Vector3(-4,0,-5.51),Vector3(1.48,0,-5.72),Vector3(1.57,0,-6.94)])
		_press("peach")
		nav.leg("入铺洗选",[Vector3(1.83,0,-10.51),Vector3(2.52,0,-11.57)])
		_press("wash")
		nav.tap(KEY_F5)
		_check(z.snapshot().picked==[H.HIGH,H.LOW] and guest.saved.read(z).state.phase==2,"先梨后桃，洗选后留档")
	elif part=="2":
		nav.tap(KEY_F9)
		_check(z.snapshot().phase==2 and z.gallery.changes.wet_p.visible and z.gallery.changes.wet_y.visible,"新进程恢复两个洗净实物")
		_check(not z.gallery.changes.pear.visible and not z.gallery.changes.peach.visible,"采摘枝没有重复挂果")
		nav.leg("青砧",[Vector3(5,0,-11.57)])
		_press("cut")
		nav.leg("双屉",[Vector3(7.48,0,-11.57)])
		_press("sun")
		nav.wait(5.)
		_press("sun")
		nav.leg("返回入口",[Vector3(6.74,0,-6.62),Vector3(4.8,0,-3.38),Vector3.ZERO,Vector3(0,0,7)])
		_press("return")
		nav.tap(KEY_ENTER)
		_check(guest.exit_requested and guest.saved.read(z).state.pouch==1,"结束旅程留一包蜜脯")
	else:
		nav.tap(KEY_F9)
		_check(z.snapshot().phase==5 and z.snapshot().pouch==1 and z.gallery.changes.shared.visible,"重启后成品和留客碟仍在")
		_check((guest.foot-z.get_node("Return").position).length()<.14,"重启后返回点一致")
		nav.leg("复核晒屉",[Vector3.ZERO,Vector3(4.8,0,-3.38),Vector3(6.74,0,-6.62),Vector3(7.48,0,-11.57)])
		_press("sun")
		_check(z.snapshot().pouch==1 and not z.gallery.changes.tray_l.visible,"再次按晒屉无重复收益")
	_check(nav.fail.is_empty(),"实走 %.2f 米 %s"%[nav.distance,nav.fail])
	print("本进程批次判定失败 ",failures.size())
	guest.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)
