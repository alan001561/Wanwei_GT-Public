extends RefCounted
## 航记 3：校验后原子换代。只从受限字段读取旧 v2 文本，绝不反序列化对象。
const LIMITS := {"mode":3,"site":9,"phase":4,"weather":5,"meals":1000000,"seen":512,
	"logbook":1024,"gate_marks":8192,"course_id":10,"course_index":256}
const ANGLES := ["target_pitch","target_yaw"]
const FLAGS := ["inbound","harbor_departure","guided"]

static func legacy(text: String) -> Dictionary:
	var values := {}
	var header := false
	for row in text.split("\n",false):
		var line := row.strip_edges()
		if line=="[run]" and not header:
			header=true
			continue
		if line.is_empty() or line.begins_with(";"):
			continue
		var pair := line.split("=",true,1)
		if not header or pair.size()!=2:
			return {}
		var key := pair[0].strip_edges()
		var s := pair[1].strip_edges()
		if values.has(key):
			return {}
		if key=="pos" and s.begins_with("Vector3(") and s.ends_with(")"):
			var coords := s.substr(8,s.length()-9).split(",")
			if coords.size()!=3:
				return {}
			var pos := []
			for component in coords:
				if not component.strip_edges().is_valid_float():
					return {}
				pos.append(component.to_float())
			values.pos=pos
		elif key in ANGLES and s.is_valid_float():
			values[key]=s.to_float()
		elif key in ["mode","site","phase","weather","meals","seen","version"] and s.is_valid_int():
			values[key]=s.to_int()
		else:
			return {}
	if values.get("version")!=2:
		return {}
	values.merge({"logbook":0,"gate_marks":0,"course_id":0,"course_index":0,
		"inbound":false,"harbor_departure":false,"guided":false})
	return values

static func numeric(n: Variant) -> bool:
	return (n is int or n is float) and is_finite(float(n))

static func validated(d: Dictionary) -> Dictionary:
	for key in LIMITS:
		var n: Variant=d.get(key)
		if not numeric(n) or n<0 or n>=LIMITS[key] or floorf(n)!=n:
			return {}
		d[key]=int(n)
	for key in FLAGS:
		if not d.get(key) is bool:
			return {}
	for key in ANGLES:
		if not numeric(d.get(key)):
			return {}
	if absf(d.target_pitch)>1.39 or absf(d.target_yaw)>1e7:
		return {}
	if not d.get("pos") is Array or d.pos.size()!=3:
		return {}
	for n in d.pos:
		if not numeric(n):
			return {}
	var p := Vector3(d.pos[0],d.pos[1],d.pos[2])
	if not p.is_finite() or absf(p.x)>=16384 or absf(p.z)>=16384 or p.y<0 or p.y>1000:
		return {}
	if d.mode!=1 and (d.course_index>0 or d.inbound or d.guided or d.harbor_departure):
		return {}
	if d.mode==1 and p.y!=0.0:
		return {}
	d.pos=p
	return d

static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()>16384 or f.get_length()<6:
		return {}
	var raw := f.get_buffer(f.get_length())
	f.close()
	# All supported encodings use only printable ASCII, tabs and newlines.
	for ch in raw:
		if ch>126 or (ch<32 and ch not in [9,10,13]):
			return {}
	var text := raw.get_string_from_ascii().replace("\r\n","\n").strip_edges()
	if text.begins_with("[run]"):
		return validated(legacy(text))
	var lines := text.split("\n")
	if lines.size()!=2 or lines[0]!="GT3 "+lines[1].sha256_text():
		return {}
	var json := JSON.new()
	if json.parse(lines[1])!=OK or not json.data is Dictionary or json.data.get("version")!=3:
		return {}
	return validated(json.data)

static func encode(game: Node) -> String:
	var d := {"version":3,"pos":[game.pos.x,game.pos.y,game.pos.z]}
	for key in LIMITS.keys()+FLAGS+ANGLES:
		d[key]=game.get(key)
	if game.mode==game.SAIL:
		d.target_yaw=game.yaw
	else:
		d.course_index=0
		d.inbound=false
		d.guided=false
		d.harbor_departure=false
	var payload := JSON.stringify(d,"",true,true)
	return "GT3 "+payload.sha256_text()+"\n"+payload+"\n"

static func write(game: Node) -> bool:
	var path: String = game.save_path
	if not path.begins_with("user://") or ".." in path or not path.ends_with(".cfg"):
		return false
	var tmp := path+".new"
	var backup := path+".bak"
	var f := FileAccess.open(tmp,FileAccess.WRITE)
	if not f:
		return false
	var text := encode(game)
	f.store_string(text)
	f.flush()
	var ok := f.get_error()==OK and f.get_length()==text.length()
	f.close()
	if not ok or read(tmp).is_empty():
		DirAccess.remove_absolute(tmp)
		return false
	# Never let a damaged primary overwrite a valid fallback.
	if not read(path).is_empty():
		if DirAccess.copy_absolute(path,backup+".new")!=OK or read(backup+".new").is_empty():
			DirAccess.remove_absolute(tmp)
			return false
		if DirAccess.rename_absolute(backup+".new",backup)!=OK:
			DirAccess.remove_absolute(tmp)
			return false
	if DirAccess.rename_absolute(tmp,path)!=OK:
		DirAccess.remove_absolute(tmp)
		return false
	return not read(path).is_empty()
