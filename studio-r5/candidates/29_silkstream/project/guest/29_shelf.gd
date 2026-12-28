extends RefCounted
## 演示层写入本独立工程的隐藏目录。每次封一册，前册原样保留。
const GAME_DIR := "res://.29_guest"
const TEST_DIR := "res://.29_tests"
const STAMP := "29_silkstream/folio"
const FILES := ["schema","place","look","heading","tilt","detail","sound","state"]
var folder := GAME_DIR
var issue := ""
var recovered := false
var source := ""
var diagnostic := []

func _init(test_tag: String="") -> void:
	if not test_tag.is_empty():
		folder = TEST_DIR+"/"+test_tag.validate_filename()

func _books() -> PackedStringArray:
	var books := PackedStringArray()
	if not DirAccess.dir_exists_absolute(folder):
		return books
	for f in DirAccess.get_files_at(folder):
		if f.begins_with("29_book_") and f.ends_with(".json"):
			books.append(f)
	books.sort()
	books.reverse()
	return books

func record(district: Node3D,p: Vector3,yaw: float,pitch: float,zoom: float,mix: Array) -> Dictionary:
	return {"schema":STAMP,"place":[p.x,p.y,p.z],"look":zoom,"heading":yaw,"tilt":pitch,
		"detail":district.low,"sound":mix.duplicate(),"state":district.snapshot()}

func validate(x: Dictionary,district: Node3D) -> String:
	for k in FILES:
		if not x.has(k):
			return "folio."+k
	if x.schema!=STAMP:
		return "folio.schema"
	if not x.state is Dictionary:
		return "folio.state"
	var state_error: String = district.validate_snapshot(x.state)
	if not state_error.is_empty():
		return state_error
	for n in ["heading","tilt","look"]:
		if typeof(x[n]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(x[n]):
			return "folio."+n
	if not x.detail is bool:
		return "folio.detail"
	if not x.sound is Array or x.sound.size()!=3:
		return "folio.sound"
	for v in x.sound:
		if v is not bool:
			return "folio.sound"
	if not x.place is Array or x.place.size()!=3:
		return "folio.place"
	for v in x.place:
		if typeof(v) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(v):
			return "folio.place"
	var p := Vector3(x.place[0],x.place[1],x.place[2])
	if district.blocked(p) or absf(district.floor_height(p)-p.y)>0.25:
		return "folio.place.立足"
	return ""

func read_book(book: String,district: Node3D) -> Dictionary:
	var f := FileAccess.open(folder+"/"+book,FileAccess.READ)
	if f==null or f.get_length()>1048576:
		issue="册页大小或读取错误"
		return {}
	var doc: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not doc is Dictionary or not doc.has("body") or not doc.has("sha256") or not doc.body is String:
		issue="册封不完整"
		return {}
	if doc.body.sha256_text()!=doc.sha256:
		issue="册内摘要不符"
		return {}
	var data: Variant = JSON.parse_string(doc.body)
	if not data is Dictionary:
		issue="册内结构"
		return {}
	issue = validate(data,district)
	return data if issue.is_empty() else {}

func latest(district: Node3D) -> Dictionary:
	diagnostic.clear()
	source=""
	recovered=false
	issue=""
	for book in _books():
		var x := read_book(book,district)
		if not x.is_empty():
			source = book
			recovered = not diagnostic.is_empty()
			return x
		diagnostic.append(book+" / "+issue)
	issue = "缺档" if diagnostic.is_empty() else "无完整册页"
	return {}

func save(x: Dictionary,district: Node3D) -> bool:
	issue=validate(x,district)
	if not issue.is_empty():
		return false
	return _seal(x)

func _seal(x: Dictionary) -> bool:
	if not DirAccess.dir_exists_absolute(folder) and DirAccess.make_dir_recursive_absolute(folder)!=OK:
		issue = "不可建立隔离册架"
		return false
	var books := _books()
	var index := 1 if books.is_empty() else int(books[0].get_basename().trim_prefix("29_book_"))+1
	var target := folder+"/29_book_%010d.json"%index
	var partial := target+".part_%d"%Time.get_ticks_usec()
	var contents := JSON.stringify(x,"",true,true)
	var encoded := JSON.stringify({"body":contents,"sha256":contents.sha256_text()})
	var f := FileAccess.open(partial,FileAccess.WRITE)
	if f==null:
		issue = "不可写入册页"
		return false
	f.store_string(encoded)
	f.flush()
	f.close()
	if FileAccess.get_file_as_string(partial)!=encoded:
		issue = "写后回读不符"
		return false
	if FileAccess.file_exists(target) or DirAccess.rename_absolute(partial,target)!=OK:
		issue = "册页封存失败"
		return false
	source = target.get_file()
	return true
