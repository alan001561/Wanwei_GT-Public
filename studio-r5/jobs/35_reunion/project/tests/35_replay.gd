extends SceneTree

## 最小复现。旧版用序号直接返回上次成功回执，动作或菜号改变也会误报。
const Feast=preload("res://districts/glass_deep/35_reunion/35_banquet.gd")
const Link=preload("res://districts/glass_deep/35_reunion/35_link.gd")
var errors:=0
var checks:=0

func check(condition: bool,detail: String) -> void:
	checks+=1
	if condition:return
	errors+=1
	printerr("未满足　",detail)

func _initialize() -> void:
	var path: String=ProjectSettings.get_setting("application/run/main_scene")
	check(FileAccess.file_exists(path),"项目指定的主场景存在")
	var ledger=Feast.new()
	var user:=Feast.HOST
	ledger.apply(user,1,"pick")
	ledger.apply(user,2,"rice")
	var normal=ledger.apply(user,3,"cook",{"index":0})
	var old=ledger.snapshot()
	var dup=ledger.apply(user,3,"cook",{"index":0})
	var shifted=ledger.apply(user,3,"serve",{"index":0})
	var other=ledger.apply(user,3,"cook",{"index":1})
	print("序号 3　制糕 ",normal.ok,"　原请求重试 ",dup.ok,"　改为上菜 ",shifted.ok,"　改为制羹 ",other.ok)
	check(normal.ok and dup.ok and dup.get("replay",false),"同一请求只结算一次")
	check(not shifted.ok,"同序号改动作必须拒绝")
	check(not other.ok,"同序号改菜号必须拒绝")
	check(ledger.data==old and Feast.audit(ledger.data)=="","重复与冲突不改变账面")
	var second=Feast.new()
	check(second.restore(JSON.parse_string(JSON.stringify(old)))=="","宴簿回读")
	check(not second.apply(user,3,"cook",{"index":2}).ok,"读档后同序号改菜仍被拒绝")
	var link=Link.new()
	link.pending=5
	link._answer("cook",normal)
	print("迟到的第 3 号回执之后，等待中的请求为 ",link.pending)
	check(link.pending==5,"过时回执不能解锁新操作")
	link.free()
	print("35 重放边界　断言 ",checks,"　错误 ",errors)
	quit(0 if errors==0 else 1)
