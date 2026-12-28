extends SceneTree

## 在一个演示实例中连续走过三环、十二门、共灶、长席与接引台。
## 只给 walk 喂位移。测试不直接给账本赋值，读档用演示自己的两册轮写。
const Visit = preload("res://demo/23_visit.tscn")
const Walk = preload("res://districts/glass_deep/23_hearth/23_walk.gd")
const Workshop = preload("res://districts/glass_deep/23_hearth/23_workshop.gd")
const SPAWN := Vector3(-32, -228, 116)
const CROSS := Vector3(-32, -228, 107)
const RETURN := Vector3(-32, -228, 124)
const DISHES := ["金汤藕盏","雪米灯团","山菌茶釜","炭香红栗","椒油双脆","碧芽笋汤","蜜酿栗饭","春笋烩菌"]
var visit
var region
var gallery
var phase := "载入"
var camera: int
var steps := 0
var meters := 0.0
var loops := 0
var rooms := 0
var meals := 0
var seats := {}
var tools := {}
var offers := 0
var signatures := {}
var stocks := {}
var sound := {}
var roof_checks := 0
var signal_count := 0
var end_count := 0
var worst_step := 0.0

func _initialize() -> void:
	if DisplayServer.get_name() != "headless" or "--test-isolation" not in OS.get_cmdline_user_args():
		print("23 未运行，必须使用无窗口隔离模式")
		quit(2)
		return
	call_deferred("_run")

func _fail(reason: String) -> bool:
	print("23 失败　", phase, "　脚点 ", visit.p, "　", reason)
	return false

func _run() -> void:
	create_timer(90.0, true, false, true).timeout.connect(func():
		print("23 运行中断　", phase, "　此后未测")
		quit(3))
	visit = Visit.instantiate()
	visit.get_node("H23_Wanzao").low = true
	root.add_child(visit)
	visit.set_physics_process(false)
	region = visit.region
	gallery = region.gallery
	camera = visit.cam.get_instance_id()
	region.revised.connect(func(): signal_count += 1)
	region.journey_end.connect(func(): end_count += 1)
	region.event.connect(func(_line, key):
		if key != "":
			sound[key] = sound.get(key, 0) + 1)
	await physics_frame
	await physics_frame
	var success := _city()
	print("23 城内结果　双向闭环 %d/3　工作台 %d/12　馈赠 %d/8　开宴 %d/8　席位 %d/32　结束 %d　%s" % [
		loops, rooms, offers, meals, seats.size(), end_count, "本脚本通过" if success else "遇错中止，后续未跑"])
	print("23 连续步 %d　累计 %.3f 米（含重走，不计入外路）　实测最大步长 %.4f 米　屋顶射线 %d　静态内存峰值 %.1f MiB" % [
		steps, meters, worst_step, roof_checks, OS.get_static_memory_peak_usage() / 1048576.0])
	print("23 交互声音事件 ", sound, "　修订 ", signal_count, "　未作设备听测")
	visit.queue_free()
	await process_frame
	quit(0 if success else 1)

func _city() -> bool:
	if not visit.test_mode or not region.initialized or not gallery.bad_groups.is_empty() or visit.p != SPAWN:
		return _fail("隔离演示未就绪 " + str(gallery.bad_groups))
	if visit.slot.folder != "res://.h23_test" or not visit.slot.read(region).is_empty() or not visit.slot.diagnostics.is_empty():
		return _fail("不是独立新档")
	if not _loops():
		return false
	phase = "无材料先到灶台"
	if not _to("23_hearth_cook"):
		return false
	var initial: Dictionary = region.snapshot()
	visit.command("act")
	if initial != region.snapshot() or not visit.toast.contains("还缺"):
		return _fail("缺料仍开灶或无缺料提示")
	for house in region.atlas.buildings:
		if house.inside and not _room(house):
			return false
	if rooms != 12 or offers != 8 or region.snapshot().stories != 4095 or region.snapshot().pantry != 255:
		return _fail("旧事或公厨收据不完整")
	if not _revisit():
		return false
	for i in range(8):
		if not _feast(i):
			return false
	if seats.size() != 32 or signatures.size() != 8 or stocks.size() != 8 or region.table.packed() != 255 or not region.snapshot().shared == 0:
		return _fail("宴席凭据或八道实体菜未齐")
	print("23 火候　八份独立汤色、配方用料、沸圈和重入姿态相符　换到 32 席均有托碟")
	if not _home():
		return false
	if not gallery.bad_groups.is_empty() or visit.cam.get_instance_id() != camera or end_count != 1:
		return _fail("资源、单相机或结束信号异常 " + str(gallery.bad_groups))
	return true

func _go(target: Vector3) -> bool:
	var start: Vector3 = visit.p
	if start.distance_to(target) < .0005:
		return true
	if visit.seat != -1:
		return _fail("入席后尚未离座")
	var n := ceili(start.distance_to(target) / .145)
	var dir := target - start
	var angle := atan2(-dir.x, -dir.z)
	visit.reading = -1
	for k in range(1, n + 1):
		var q := start.lerp(target, float(k) / n) if k != n else target
		var old: Vector3 = visit.p
		var p: Vector3 = region.walk(old, q - old)
		var stride := old.distance_to(p)
		if not p.is_finite() or p.distance_to(q) > .018 or stride > .16 or stride == 0 or region.blocked(p) or absf(region.floor_height(p)-p.y) > .002:
			return _fail("走向 %s 中断　目标 %s 实到 %s 障碍 %s" % [target, q, p, region.walker.obstruction(q)])
		visit.p = p
		visit.socket.position = p
		visit.yaw = lerp_angle(visit.yaw, angle, .19)
		meters += stride
		steps += 1
		worst_step = maxf(worst_step, stride)
		if steps % 4 == 0 or k == n:
			region.set_focus(p)
			visit._camera(.033)
			if not gallery.bad_groups.is_empty() or not visit.cam.position.is_finite():
				return _fail("分块或相机异常 " + str(gallery.bad_groups))
	return true

func _to(id: String) -> bool:
	var path: PackedVector3Array = visit.paths.route(visit.p, id, region.walker)
	if path.is_empty():
		return _fail("找不到接回路线 " + id)
	for point in path:
		if not _go(point):
			return false
	visit._update_hint()
	if region.closest(visit.p).get("id") != id:
		return _fail("指引结束没有命中目标 %s，最近为 %s" % [id, region.closest(visit.p).get("id")])
	return true

func _loops() -> bool:
	var expected := ["西环·过火", "东环·问茶", "水市底环"]
	for link in region.atlas.links:
		if link[1] != "loop":
			continue
		phase = link[0]
		if not phase in expected:
			return _fail("路线重复或未登记")
		expected.erase(phase)
		var points: Array = link[2]
		var first := Walk.vec(points[0])
		if first != Walk.vec(points[-1]) or not _go(CROSS) or not _go(first):
			return _fail("未能从共用水市路口接上")
		var distances := []
		for reverse in [false, true]:
			var start := meters
			for i in range(1, points.size()):
				var p := Walk.vec(points[-i-1] if reverse else points[i])
				if not _go(p):
					return false
			if visit.p.distance_to(first) > .002 or meters - start < 400:
				return _fail("回路没有完整闭合")
			distances.append(meters - start)
		if absf(distances[0] - distances[1]) > .03 or not _go(CROSS):
			return _fail("正反行程不符或未接回")
		loops += 1
		print("23 回接　%s　正向 %.3f 米　反向 %.3f 米　回到 %s" % [phase, distances[0], distances[1], visit.p])
	if not expected.is_empty() or loops != 3:
		return _fail("缺回路 " + str(expected))
	return true

func _room(house: Dictionary) -> bool:
	phase = house.name
	var id: String = house.inside_anchor
	var site: Dictionary = region.by_id[id]
	var number := int(site.story)
	var street := Walk.vec(house.street)
	var approach := Walk.vec(house.approach)
	var desk := Walk.vec(house.desk)
	visit.command("stories")
	visit.command("tale_" + str(number))
	visit.command("follow")
	if visit.route_to != id or not visit.overlay.is_empty() or visit.tracking != number:
		return _fail("旅图寻访未登记")
	var path: PackedVector3Array = visit.paths.route(visit.p, id, region.walker)
	if path.find(street) < 0 or path.find(approach) <= path.find(street) or path[-1] != desk:
		return _fail("导航未通过本店门口")
	if not _to(id):
		return false
	if region.blocked(approach) or not gallery.workshop.active.has(number):
		return _fail("门口或活动器具不可用")
	for where in [desk, Walk.vec(house.position)]:
		var hit := _ray(where + Vector3.UP * 1.8, where + Vector3.UP * 9)
		if hit.is_empty() or hit.normal.y > -.95:
			return _fail("上方缺实顶 %s" % where)
		roof_checks += 1
	var bench := _ray(desk + Vector3.UP * .53, desk + Vector3.UP * .53 + Vector3.FORWARD * 1.4)
	if bench.is_empty():
		return _fail("案前无实体工作面")
	var item: MeshInstance3D = gallery.workshop.active[number]
	var action: Transform3D = item.transform
	if item.mesh.get_surface_count() != 1 or item.mesh.surface_get_material(0) != gallery.porcelain or item.mesh.surface_get_array_index_len(0) < 12:
		return _fail("动作器具缺网格或材质")
	var before: Dictionary = region.snapshot()
	visit.command("act")
	if visit.reading != number or visit.tracking >= 0 or visit.toast != site.line or region.snapshot().stories != (before.stories | (1 << number)):
		return _fail("案前操作未触发对应旧事")
	var length: float = Workshop.DURATION[number]
	region.advance(length * .37)
	if item.transform.is_equal_approx(action) or not gallery.keepsakes[number].visible:
		return _fail("器具无动作或没有回访灯")
	region.advance(length * .72)
	if item.transform.is_equal_approx(action) or gallery.workshop.running.has(number):
		return _fail("工具没有完成动作")
	var finish: Transform3D = item.transform
	tools[number] = finish
	var done: Dictionary = region.snapshot()
	visit.command("act")
	if region.snapshot() != done or item.transform != finish:
		return _fail("重复阅读写入账本或重复结算")
	var offer: Dictionary = region.offered_at(site)
	var gift := "无馈赠"
	if Workshop.GIFTS[number] >= 0:
		if offer.is_empty() or not gallery.offers[number].visible or int(offer.item) != Workshop.GIFTS[number]:
			return _fail("应有的案上食材缺失")
		var index := int(offer.item)
		gift = offer.title
		visit.command("gift")
		var receipt: Dictionary = region.snapshot()
		visit.command("gift")
		if region.snapshot() != receipt or receipt.pantry != (done.pantry | (1 << index)) or gallery.offers[number].visible or gallery.samples[index].visible:
			return _fail("馈赠防重或摊位联动失败")
		offers += 1
	if not _go(approach) or not _go(street):
		return false
	rooms += 1
	print("23 进出　%s　%s　%s　活动网格 %d 三角面　%s　出门 %s" % [
		house.name, site.title, site.verb, gallery.workshop.counts[number], gift, visit.p])
	return true

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return region.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))

func _revisit() -> bool:
	phase = "回访与分块重载"
	var receipt: Dictionary = region.snapshot()
	if not visit.save_visit(false):
		return _fail(visit.slot.error)
	region.new_visit()
	if region.snapshot().stories != 0 or region.snapshot().pantry != 0:
		return _fail("重置后残留旧事")
	visit._load()
	if region.snapshot() != receipt:
		return _fail("重读丢失公厨或点灯状态")
	for i in range(12):
		if not _to("23_hearth_story_%02d" % i):
			return false
		var item: MeshInstance3D = gallery.workshop.active[i]
		if not item.transform.is_equal_approx(tools[i]) or not gallery.keepsakes[i].visible or (gallery.offers.has(i) and gallery.offers[i].visible):
			return _fail("回访工具、灯或馈赠状态丢失 " + str(i))
		visit.command("act")
		if region.snapshot() != receipt:
			return _fail("重新进屋后旧事重复发放")
	for i in range(8):
		if not _to("23_hearth_crop_" + str(i)):
			return false
		visit.command("act")
		if region.snapshot() != receipt:
			return _fail("摊位与案上馈赠存在双领")
	print("23 回访　十二间旧事、灯、器具和八摊收据重载一致　摊位与馈赠无双领")
	return true

func _feast(i: int) -> bool:
	phase = DISHES[i]
	if not _to("23_hearth_cook"):
		return false
	visit.pick(i)
	visit.command("act")
	var fire: Dictionary = region.snapshot()
	if fire.dish != i or fire.phase != "simmer" or region.atlas.recipes[i].name != phase or gallery.serving.visible:
		return _fail("未按选择开锅")
	visit.command("act")
	if region.snapshot() != fire:
		return _fail("重复开锅")
	region.advance(1.25)
	var pan = gallery.cookware
	if not pan.broth.visible or pan.tray.visible or pan.coaster.visible or pan.last_dish != i or not is_equal_approx(pan.elapsed,1.25):
		return _fail("汤色、热盘或计时不符")
	if pan.broth.mesh != pan.bowls[i] or pan.broth.mesh.surface_get_material(0) != gallery.porcelain:
		return _fail("配方汤面材质不符")
	var paints: PackedVector2Array = pan.broth.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var first := paints[0]
	var tone := (int(first.x)<<8) | (int(first.y)&255)
	if tone != int(region.atlas.recipes[i].tone):
		return _fail("汤色不匹配配方")
	stocks[tone] = true
	var raw: Array = region.atlas.recipes[i].ingredients
	var before := []
	for j in range(pan.ingredients.size()):
		var item: MeshInstance3D = pan.ingredients[j]
		if not item.visible or item.mesh != gallery.objects["obj_sample_" + str(int(raw[j%raw.size()]))]:
			return _fail("锅中用料不对")
		before.append(item.transform)
	var froth: Transform3D = pan.bubbles[0].transform
	if not visit.save_visit(false):
		return _fail(visit.slot.error)
	region.advance(.43)
	if pan.ingredients[0].transform == before[0] or pan.bubbles[0].transform == froth:
		return _fail("火中食材或沸圈不动")
	visit._load()
	if region.snapshot().phase != "simmer" or absf(region.snapshot().heat - 1.25) > .001 or pan.bubbles[0].transform != froth:
		return _fail("重载未恢复原火候")
	for j in range(before.size()):
		if pan.ingredients[j].transform != before[j]:
			return _fail("恢复后锅内食材跳动")
	region.advance(1.57)
	if pan.broth.visible or not pan.tray.visible or pan.coaster.visible or pan.ingredients[0].visible or pan.bubbles[0].visible:
		return _fail("出锅后未切换实体热盘")
	var plate: MeshInstance3D = gallery.serving
	var model: ArrayMesh = gallery.objects["obj_dish_" + str(i)]
	if region.snapshot().phase != "ready" or not plate.visible or plate.mesh != model or plate.position.distance_to(gallery.cauldron) > .005:
		return _fail("出锅模型或灶台挂点错误")
	if model.get_surface_count() != 1 or model.surface_get_material(0) != gallery.porcelain or model.surface_get_array_index_len(0) < 3000:
		return _fail("菜品网格或专用材质不完整")
	signatures[model.get_instance_id()] = true
	for j in range(4):
		var seat := i * 4 + j
		if not _seat(seat, i, model):
			return false
		if j < 3:
			visit.command("rise")
			if visit.seat != -1 or not plate.visible or region.snapshot().phase != "ready":
				return _fail("换座丢菜")
	if not visit.save_visit(false):
		return _fail(visit.slot.error)
	var serving: Dictionary = region.snapshot()
	var last_socket: Transform3D = visit.socket.transform
	visit.command("rise")
	visit._load()
	if region.snapshot() != serving or visit.socket.transform != last_socket or plate.mesh != model or not plate.visible or gallery.rise != 0:
		return _fail("开宴中重进丢失原席、原菜或挂点")
	var count := signal_count
	visit.command("pack")
	var receipt: Dictionary = region.snapshot()
	for repeat in range(7):
		visit.command("pack")
	if region.snapshot() != receipt or receipt.made != (1 << (i+1)) - 1 or receipt.shared != 0 or plate.visible \
			or visit.seat != -1 or signal_count != count + 1:
		return _fail("重复打包、更换挂点或收据错误")
	if not _to("23_hearth_cook"):
		return false
	visit.command("act")
	if region.snapshot() != receipt:
		return _fail("同道菜重开宴产生第二份")
	meals += 1
	print("23 八珍　%s　出锅 %d 三角面　席 %02d 至 %02d　火中与席中重进　连按八次只装一份　累计收据 %d" % [
		phase, model.surface_get_array_index_len(0) / 3, i*4, i*4+3, receipt.made])
	return true

func _seat(index: int, i: int, model: ArrayMesh) -> bool:
	if not _to("23_hearth_seat_%02d" % index):
		return false
	var chair: Dictionary = region.atlas.seats[index]
	var at := Walk.vec(chair.position)
	var dish := Walk.vec(chair.serving)
	var under := _ray(at + Vector3.UP*.46, at + Vector3.DOWN*.19)
	var table := _ray(dish + Vector3.UP*.4, dish + Vector3.DOWN*.19)
	if under.is_empty() or table.is_empty() or absf(under.position.y - at.y) > .006 or absf(table.position.y - dish.y) > .031:
		return _fail("座或菜下方无对应支撑 %d" % index)
	visit.command("act")
	var state: Dictionary = region.snapshot()
	var look := Vector3(dish.x-at.x, 0, dish.z-at.z).normalized()
	if visit.seat != index or state.seat != index or state.phase != "feast" or state.dish != i \
			or visit.socket.position != at or (-visit.socket.basis.z).dot(look) < .999 \
			or not gallery.serving.visible or gallery.serving.mesh != model:
		return _fail("入席位置、朝向或菜品错误 %d" % index)
	region.advance(.18)
	if gallery.serving.position.y <= dish.y + .1:
		return _fail("菜品没有上桌动作")
	region.advance(.36)
	if gallery.serving.position.distance_to(dish) > .001:
		return _fail("上菜挂点错位")
	var base: MeshInstance3D = gallery.cookware.coaster
	if not base.visible or gallery.cookware.tray.visible or base.global_position.distance_to(dish) > .0001 \
			or absf((base.global_position.y + base.mesh.get_aabb().position.y) - (table.position.y + .018)) > .001:
		return _fail("托碟、桌布与桌面未贴合")
	visit.command("act")
	if region.snapshot() != state:
		return _fail("重复入席改变账本")
	seats[index] = true
	return true

func _home() -> bool:
	phase = "接引台供菜留灯"
	if not _to("23_hearth_share"):
		return false
	for i in range(8):
		if gallery.returns[i].visible:
			return _fail("尚未留菜已点灯")
		visit.command("act")
		var s: Dictionary = region.snapshot()
		if s.last != i or s.shared != (1 << (i+1)) - 1 or not gallery.returns[i].visible \
				or not gallery.gift.visible or gallery.gift.mesh != gallery.objects["obj_dish_" + str(i)]:
			return _fail("留菜次序、回灯或实物不符 " + str(i))
	var paid: Dictionary = region.snapshot()
	for j in range(8):
		visit.command("act")
	if region.table.packed() != 0 or region.snapshot() != paid or paid.shared != 255:
		return _fail("留菜重复结算")
	if not _to("23_hearth_return") or visit.p.distance_to(RETURN) > .001:
		return _fail("没有到达返回点")
	visit.command("act")
	if visit.overlay != "finished" or visit.slot.active.is_empty() or end_count != 1:
		return _fail("结束未保存")
	visit.command("accept")
	region.new_visit()
	visit._load()
	if region.snapshot() != paid or visit.p.distance_to(RETURN) > .001 or not gallery.gift.visible:
		return _fail("重进后留菜或返回位置不符")
	for light in gallery.returns:
		if not light.visible:
			return _fail("回灯重进丢失")
	if not _to("23_hearth_share"):
		return false
	visit.command("act")
	if region.snapshot() != paid or not _go(RETURN):
		return _fail("存退重进后重复留菜")
	print("23 接引台　八菜留灯、重复结算、存退重进、二次留菜防重　回到 ", visit.p)
	return true
