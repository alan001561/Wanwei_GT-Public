extends "res://tests/16_route_test.gd"

# 只在进程专用的试验卷上模拟破损，不删除任何卷，也不更改目录权限。
func test() -> void:
	before_visitor=fingerprint()
	await spawn()
	var folder:="res://.cloudwell16/test_recovery/%d_%d/"%[OS.get_process_id(),Time.get_ticks_usec()]
	g.logbook.folder=folder
	tap(KEY_F9)
	check(g.latest_read.contains("未找到") and g.mode=="play","空档仍可出发")
	if not follow("16_cloudwell/story/00"):
		await release_scene()
		quit(1)
		return
	use("join")
	step(495)
	tap(KEY_F5)
	var stored: Dictionary=g.district.snapshot()
	var standing: Vector3=g.pivot.position
	var first: String=g.logbook.filename(1)
	var second: String=g.logbook.filename(2)
	check(g.logbook.records().size()==1 and stored.elapsed_ms==8250 and stored.joined,"落第一卷")
	var digest:=FileAccess.get_sha256(first)
	step(48)
	tap(KEY_F5)
	check(g.logbook.records().size()==2 and FileAccess.get_sha256(first)==digest,"落第二卷留第一卷")
	# 模拟只写完了一小段封套就中断。
	var out:=FileAccess.open(second,FileAccess.WRITE)
	out.store_string("{\"body\":")
	out.close()
	tap(KEY_F9)
	check(g.district.snapshot()==stored and g.pivot.position==standing and g.latest_read.contains("受损"),"半卷回到上一卷")
	print("二级中断回退 · ",g.latest_read," 水时 ",w.elapsed_ms," 毫秒，前卷不变 ",FileAccess.get_sha256(first)==digest)
	step(18)
	tap(KEY_F5)
	check(g.logbook.records().size()==2 and g.logbook.notes.is_empty(),"残卷再次写入")
	# 内容和摘要一致，但一步也站不住的记录不能抢占上卷。
	var envelope: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(second))
	var payload: Dictionary=JSON.parse_string(envelope.body)
	payload.p=[-9000,-228,-4720]
	envelope.body=JSON.stringify(payload)
	envelope.digest=envelope.body.sha256_text()
	out=FileAccess.open(second,FileAccess.WRITE)
	out.store_string(JSON.stringify(envelope))
	out.close()
	tap(KEY_F9)
	check(g.district.snapshot()==stored and g.pivot.position==standing,"坏站位回退")
	check(g.latest_read.contains("受损"),"不可落脚应向旅客说明回退")
	print("无落点回退 · ",g.latest_read,"，位置 ",g.pivot.position)
	tap(KEY_R)
	if not follow("16_cloudwell/return"):
		await release_scene()
		quit(1)
		return
	var before: Dictionary=g.district.snapshot()
	var back: Vector3=g.pivot.position
	# 将新测试卷挂到一个普通文件下。文件系统无法在文件里继续建立目录。
	g.logbook.folder=first+"/"
	tap(KEY_E)
	check(g.mode=="play" and g.pivot.position==back and g.district.snapshot()==before,"写入失败保留进度")
	check(g.hud.words.contains("失败") and g.hud.visible,"不能让成功文案覆盖落笔失败")
	check(g.last_reply.get("ok")==false and g.last_reply.get("event")=="","保存失败不能记为完成")
	check(FileAccess.get_sha256(first)==digest,"受阻后前卷不变")
	print("写入受阻 · ",where()," · ",g.hud.words,"，交互 ",g.last_reply,"，前卷不变 ",FileAccess.get_sha256(first)==digest)
	g.logbook.folder=folder
	use("finish")
	check(g.mode=="end" and g.logbook.records()[0].p==back,"同处重试后结束")
	tap(KEY_F9)
	check(g.mode=="play" and g.district.snapshot()==before and g.pivot.position==back,"重试后还原")
	check(before_visitor==fingerprint(),"访客卷不变")
	print("重试回读 · ",where(),"，水时 ",w.elapsed_ms," 毫秒，检查 ",checks,"，失败 ",errors,"，访客卷不变 ",before_visitor==fingerprint())
	await release_scene()
	quit(1 if errors else 0)
