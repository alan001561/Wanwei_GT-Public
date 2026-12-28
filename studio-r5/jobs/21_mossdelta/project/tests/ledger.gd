extends SceneTree
## 只破坏本次创建的测试档。此处检验读写器，路线由 verify、game 和 relay 走实景验证。
const Files=preload("res://demo/21_files.gd")
const Trip=preload("res://districts/glass_deep/21_mossdelta/21_catch.gd")
const Land=preload("res://districts/glass_deep/21_mossdelta/21_land.gd")
var book=Files.new()
var errors:=0
var checks:=0
var faulty:=0

func expect(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		print("失败 | ",label)

func inject(slot:int,text:String) -> void:
	if book.mode!="test" or not book.folder.begins_with(Files.TESTS+"ledger_"):
		errors+=1
		return
	var f:=FileAccess.open(book.path(slot),FileAccess.WRITE)
	if f==null:
		errors+=1
		return
	f.store_string(text)
	f.close()

func expect_backup(text:String,label:String) -> void:
	inject(0,text)
	var got:Dictionary=book.read_saved()
	expect(not got.is_empty() and book.generation==1 and got.state.stage==0 and not book.last_error.is_empty(),label+" 未回退")
	if faulty<4 or label=="缺 harvests":print("注错 | ",label," → ",book.last_error)
	faulty+=1

func _initialize() -> void:
	book.testing("ledger_%d_%d"%[int(Time.get_unix_time_from_system()),Time.get_ticks_usec()])
	if book.mode!="test" or not book.folder.begins_with(Files.TESTS+"ledger_") or DirAccess.dir_exists_absolute(book.folder):
		quit(2)
		return
	var current=Trip.new()
	expect(book.read_saved().is_empty() and book.last_error=="没有本地旅程","空档识别")
	expect(book.write_save(current.dump(),Land.O,0.,.19),"初代写入")
	var first:=FileAccess.get_file_as_string(book.path(1))
	current.check_action("drop")
	expect(book.write_save(current.dump(),Land.O,-2.,.29),"第二代写入")
	var candidate:Dictionary=book.read_saved()
	expect(candidate.number==2 and candidate.state.stage==1,"最新代应优先")
	for name in ["format","mode","seal","number","pitch","yaw","feet","state"]:
		var wrong:=candidate.duplicate(true)
		wrong[name]=[1,2,3,4]
		expect_backup(JSON.stringify(wrong),"类型 "+name)
	for key in candidate.state:
		var wrong:=candidate.duplicate(true)
		wrong.state.erase(key)
		expect_backup(JSON.stringify(wrong),"缺 "+key)
		expect(book.last_error.contains(key),"没有定位具体缺项 "+key)
	for kv in [["steam",.11],["stage",1.5],["plates",1],["harvests",1],["packed",true],["wet","1"],["night",2],["notes",["0","0"]],["visits",["D00_00"]]]:
		var wrong:=candidate.duplicate(true)
		wrong.state[kv[0]]=kv[1]
		expect_backup(JSON.stringify(wrong),"不一致 "+kv[0])
	var wrong:=candidate.duplicate(true)
	wrong.feet=[-6144.,-228.,0.]
	expect_backup(JSON.stringify(wrong),"半开上界")
	wrong=candidate.duplicate(true)
	wrong.pitch=.2
	expect_backup(JSON.stringify(wrong),"更改镜头未刷新摘要")
	expect(book.last_error.contains("校验"),"摘要没有生效")
	expect_backup("{\"state\":","写入中断")
	expect_backup("x".repeat(65537),"超长档")
	expect(FileAccess.get_file_as_string(book.path(1))==first,"备用代被损坏")
	expect(book.write_save(current.dump(),Land.O,.33,.12) and book.generation==2,"从上一代重建")
	expect(book.read_saved().state.stage==1 and book.last_error.is_empty(),"重建后回读")
	var second:=FileAccess.get_file_as_string(book.path(0))
	inject(1,second)
	inject(0,first)
	expect(book.read_saved().number==2 and book.last_read==book.path(1),"按代次识别文件名互换")
	expect(book.write_save(current.dump(),Land.O,.1,.13) and book.generation==3,"互换后续存")
	expect(FileAccess.get_file_as_string(book.path(1))==second and book.last_read==book.path(0),"误覆盖上次有效档")
	inject(1,"断在旧档")
	inject(0,"断在新档")
	expect(book.read_saved().is_empty() and book.history.size()==2,"双损坏应停下")
	expect(not book.write_save(current.dump(),Land.O,0.,0.),"双损坏时禁止重写")
	expect(FileAccess.get_file_as_string(book.path(1))=="断在旧档" and FileAccess.get_file_as_string(book.path(0))=="断在新档","损坏档案没有原样保留")
	print("独立档 | 异常输入 ",faulty," 组，双代都受损时 ",book.last_error," 断言 ",checks,"，失败 ",errors)
	print("21_LEDGER_OK" if errors==0 else "21_LEDGER_FAILED")
	quit(0 if errors==0 else 1)
