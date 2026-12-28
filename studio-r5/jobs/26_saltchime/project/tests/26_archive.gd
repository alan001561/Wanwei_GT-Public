extends RefCounted
## 仅用 .salt26_tests 内的独占双槽。验证同一 XZ 的桥上桥下、字典深拷贝和异物档。
const Diary=preload("res://demo/26_diary.gd")
const Salt=preload("res://districts/glass_deep/26_saltchime/26_salt.gd")
var errors:=[]
var checked:=0

func check(ok: bool,note: String) -> void:
	checked+=1
	if not ok:
		errors.append(note)
		printerr("档案失败 · ",note)

func overwrite(path: String,content: String) -> void:
	if not path.begins_with("res://.salt26_tests/26_file_"):
		check(false,"故障写入路径错误")
		return
	var f:=FileAccess.open(path,FileAccess.WRITE)
	f.store_string(content)
	f.close()

func run(region: Node3D) -> Array:
	var key:="26_file_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec())
	var book:=Diary.new(key)
	var original: Dictionary=region.snapshot()
	var night: float=region.night
	var up: Vector3=region.HOME+Vector3(0.,1.18,-112.)
	var down:=up
	up.y=region.floor_height(up)
	down.y=region.floor_height(up-Vector3.UP*13.)
	check(up.y-down.y>12.,"分层初始")
	check(book.inspect(region).is_empty() and book.faults.is_empty(),"缺档路径")
	region.set_night(.294)
	check(book.write(region,up,.68),"桥上存")
	region.set_night(.87)
	check(book.write(region,down,-.33),"桥下存")
	var state:=book.resume_from_disk(region)
	check(not state.is_empty() and state.feet==down and is_equal_approx(state.yaw,-.33) and region.night==.87,"同 XZ 桥下读")
	var path:=book._path(2)
	var packet:=FileAccess.get_file_as_string(path)
	var backup:=FileAccess.get_sha256(book._path(1))
	for sample in ["","[","{\"data\":\"\",\"sha256\":\"坏摘要\"}","x".repeat(131073)]:
		overwrite(path,sample)
		var old:=book.resume_from_disk(region)
		check(not old.is_empty() and old.feet==up and book.generation==1,"损坏槽回退桥上")
		check(not book.faults.is_empty() and FileAccess.get_sha256(book._path(1))==backup,"恢复未修改完好槽")
		check(region.snapshot()==original and is_equal_approx(region.night,.294),"恢复桥上昼夜")
	overwrite(path,packet)
	check(book.resume_from_disk(region).feet==down,"复原桥下")
	var digest:=FileAccess.get_sha256(path)
	for p in [Vector3.INF,up+Vector3.UP,region.HOME+Vector3(2000,0,0)]:
		check(not book.write(region,p,.1),"越界位置应拒绝")
		check(FileAccess.get_sha256(path)==digest and FileAccess.get_sha256(book._path(1))==backup,"失败存档不动两槽")
	var bad: Array=[["owner",44],["schema",0],["draws",.12],["pail",Salt.END],["pan",44],["fruit",[-1,0]],
		["salt",[1,2,3]],["ponds",[]],["raw",3],["roast",1],["seen",4096],["built","是"]]
	for change in bad:
		var edit: Dictionary=region.snapshot()
		edit[change[0]]=change[1]
		region.restore(edit)
		check(not region.restore_fault.is_empty() and region.snapshot()==original,"拒绝异物 "+change[0])
	var independent: Dictionary=region.snapshot()
	independent.ponds[0].cut=true
	independent.food[0]+=1
	check(region.snapshot()==original,"快照不共享池表和成品")
	overwrite(path,"null")
	overwrite(book._path(1),"[]")
	check(book.resume_from_disk(region).is_empty() and book.faults.size()==2 and region.snapshot()==original,"两槽损坏时不污染内存")
	region.restore(original)
	region.set_night(night)
	print("双槽与跨层 · ",checked," 项断言 · 读取桥上 ",up.y," m 和桥下 ",down.y," m · 失败 ",errors.size())
	return errors
