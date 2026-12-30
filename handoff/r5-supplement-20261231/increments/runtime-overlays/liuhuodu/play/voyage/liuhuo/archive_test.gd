extends "res://voyage/journey.gd"
## 使用父脚本创建的唯一隔离航记。旧字段、逻辑冲突、原子回退和手动重存。
const Archive=preload("res://voyage/logbook.gd")
const NEW_FIELDS:=["host_met","signatures","firelights","seatings","last_table"]

func install_record(values:Dictionary) -> bool:
	var f:=FileAccess.open(save_path,FileAccess.WRITE)
	if not expect(f!=null,"本次测试档可写"):return false
	var text:=JSON.stringify(values,"",true,true)
	f.store_string("GT3 "+text.sha256_text()+"\n"+text+"\n")
	f.close()
	return true

func flags() -> Array:
	return [game.host_met,game.signatures,game.firelights,game.seatings,game.last_table,game.logbook,game.meals,game.met]

func exercise() -> void:
	stage="隔离"
	if not expect(save_path.begins_with("user://journey_test_") and game.save_path==save_path and not FileAccess.file_exists(save_path),"不得触碰玩家档"):return
	var blank:Dictionary=JSON.parse_string(Archive.encode(game).split("\n")[1])
	var old:=blank.duplicate(true)
	for key in NEW_FIELDS:old.erase(key)
	old.merge({"logbook":10,"meals":7,"met":260,"phase":3},true)
	if not install_record(old):return
	stage="旧版 v3"
	if not await travel(KEY_F9):return
	if not expect(flags()==[0,0,0,0,0,10,7,260] and game.phase==3 and game.nightbook.target==8,"旧进度保留，渡口五栏初值为零"):return
	print("ARCHIVE LEGACY v3 ",flags())
	stage="字段关联"
	var complete:=old.duplicate(true)
	complete.merge({"firelights":255,"signatures":16383,"host_met":1,"seatings":3,"last_table":2,"logbook":510,"met":16383},true)
	var cases:=[{"firelights":256},{"host_met":0},{"host_met":2},{"signatures":-1},{"met":16382},{"last_table":0},{"last_table":3},{"last_table":1,"seatings":2},{"seatings":0},{"seatings":4},{"firelights":127},{"meals":0},{"signatures":0.25},{"seatings":false},{"host_met":"1"}]
	var before:=flags()
	for row in cases:
		var broken:=complete.duplicate(true)
		broken.merge(row,true)
		if not install_record(broken):return
		if not expect(Archive.read(save_path).is_empty() and not game.restore() and flags()==before,"拒绝相互矛盾的档，不能部分写入 "+str(row)):return
	print("ARCHIVE REJECT ",cases.size()," unchanged=",flags()==before)
	stage="两次开席，八信，十四手印"
	var f=game.market
	var at:Vector3=f.service(8)
	complete.pos=[at.x,at.y,at.z]
	if not install_record(complete):return
	if not await travel(KEY_F9):return
	await frames(6)
	if not expect(flags()==[1,16383,255,3,2,510,7,16383] and f.in_market() and game.pos.distance_to(at)<.1,"回渡口完整还原"):return
	var lights:=0
	for star in f.stars:
		if star.visible:lights+=1
	if not expect(lights==8,"八盏邮灯亮起"):return
	stage="损坏后回退"
	game.last_table=1
	await tap(KEY_F6)
	if not expect(Archive.read(save_path).get("last_table")==1 and Archive.read(save_path+".bak").get("last_table")==2,"保留上次有效航记"):return
	var backup:=FileAccess.get_sha256(save_path+".bak")
	var torn:=FileAccess.open(save_path,FileAccess.WRITE)
	if not expect(torn!=null,"可截断隔离副本"):return
	torn.store_string("GT3 incomplete\n{}\n")
	torn.close()
	if not await travel(KEY_F9):return
	if not expect(flags()==[1,16383,255,3,2,510,7,16383] and "备份" in game.chart.toast and f.in_market(),"损坏时读入有效备份并提醒"):return
	await tap(KEY_F6)
	if not expect(Archive.read(save_path).get("last_table")==2 and backup==FileAccess.get_sha256(save_path+".bak"),"重存不能用坏档覆盖备份"):return
	print("ARCHIVE FALLBACK last=",game.last_table," lights=",lights," pos=",game.pos)
	stage="保存失败提示和 F6 恢复"
	var live:=FileAccess.get_sha256(save_path)
	game.save_path=save_path+".invalid"
	game.last_table=1
	game.nightbook.persist("未写入时不应显示成功")
	game.save_path=save_path
	if not expect(game.nightbook.lost_save and "F6" in game.chart.toast and FileAccess.get_sha256(save_path)==live and not FileAccess.file_exists(save_path+".invalid"),"拒写提示不误报成功"):return
	await tap(KEY_F6)
	if not expect(not game.nightbook.lost_save and Archive.read(save_path).get("last_table")==1 and not FileAccess.file_exists(save_path+".new") and not FileAccess.file_exists(save_path+".bak.new"),"F6 补存并撤销提示"):return
	print("LIUHUO ARCHIVE PASS legacy=1 invalid=",cases.size()," fallback=1 retry=1 lights=",lights)
