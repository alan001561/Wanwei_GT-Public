extends RefCounted

# 仅独立演示层使用。新代成功写入并回读后才会被枚举，旧代始终保留。
const PREFIX="28_oven_"
const FORMAT=2
const SIZE_LIMIT=524288
var folder:="res://.28_guest"
var diagnostics:Array=[]
var last_name:=""

func _init(test:=false) -> void:
	if test:folder="res://.28_tests/run_%d_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec(),get_instance_id()]

func _names() -> PackedStringArray:
	var names:=PackedStringArray()
	if not DirAccess.dir_exists_absolute(folder):return names
	for name in DirAccess.get_files_at(folder):
		if not name.begins_with(PREFIX) or not name.ends_with(".json"):continue
		var part:=name.trim_prefix(PREFIX).trim_suffix(".json")
		if part.is_valid_int() and part.length()==9:names.append(name)
	names.sort()
	names.reverse()
	return names

func write(district,p:Vector3,yaw:float,pitch:float) -> Dictionary:
	if not p.is_finite() or not is_finite(yaw) or not is_finite(pitch) or district.blocked(p):
		return {"ok":false,"message":"当前落脚点不稳，未写档"}
	if not district.frame.loft_return(p):
		return {"ok":false,"message":"上层退路中断，未改动旧档"}
	var snap:Dictionary=district.snapshot()
	var ok:Dictionary=district.validate_state(snap)
	if not ok.ok:return ok
	var data:={"slot":FORMAT,"feet":[p.x,p.y,p.z],"look":[yaw,pitch],"district":snap}
	return append_generation(data)

func append_generation(data:Dictionary) -> Dictionary:
	var status:=DirAccess.make_dir_recursive_absolute(folder)
	if status!=OK:return {"ok":false,"message":"无法在独立演示目录建档，代码 %d"%status}
	var entries:=_names()
	var gen:=1 if entries.is_empty() else int(entries[0].trim_prefix(PREFIX).trim_suffix(".json"))+1
	while FileAccess.file_exists(folder+"/"+PREFIX+"%09d.part"%gen):gen+=1
	var name:=PREFIX+"%09d"%gen
	var temp:=folder+"/"+name+".part"
	var final:=folder+"/"+name+".json"
	var body:=JSON.stringify(data,"",true,true)
	var wire:=JSON.stringify({"text":body,"sha256":body.sha256_text()})
	var stream:=FileAccess.open(temp,FileAccess.WRITE)
	if not stream:return {"ok":false,"message":"临时档不可写"}
	stream.store_string(wire)
	stream.flush()
	var err:=stream.get_error()
	stream.close()
	if err!=OK or FileAccess.get_file_as_string(temp)!=wire:return {"ok":false,"message":"临时档回读不一致，旧档已保留"}
	if FileAccess.file_exists(final) or DirAccess.rename_absolute(temp,final)!=OK:return {"ok":false,"message":"未切换新档，仍可使用上一代"}
	last_name=name+".json"
	return {"ok":true,"message":"已留档 · 第 %d 记"%gen,"gen":gen,"name":last_name}

func _read_one(name:String,district) -> Dictionary:
	var file:=FileAccess.open(folder+"/"+name,FileAccess.READ)
	if not file or file.get_length()>SIZE_LIMIT:return {"ok":false,"message":"长度异常"}
	var wire:=file.get_as_text()
	file.close()
	var parser:=JSON.new()
	if parser.parse(wire)!=OK:return {"ok":false,"message":"外层 JSON 第 %d 行"%parser.get_error_line()}
	var obj=parser.data
	if not obj is Dictionary or not obj.get("text",null) is String or not obj.get("sha256",null) is String or obj.sha256!=obj.text.sha256_text():
		return {"ok":false,"message":"text/sha256 摘要不一致"}
	if parser.parse(obj.text)!=OK:return {"ok":false,"message":"数据层 JSON"}
	var data=parser.data
	if not data is Dictionary or not (data.get("slot") is int or data.get("slot") is float) or data.slot!=FORMAT:return {"ok":false,"message":"slot 不匹配"}
	for field in ["district","feet","look"]:
		if not data.has(field):return {"ok":false,"message":field+" 缺失"}
	if not data.feet is Array or data.feet.size()!=3 or not data.look is Array or data.look.size()!=2 or not data.district is Dictionary:
		return {"ok":false,"message":"载荷结构错误"}
	for value in data.feet+data.look:
		if not (value is float or value is int) or not is_finite(value) or absf(value)>1000000.:
			return {"ok":false,"message":"feet/look 数值越界"}
	var checked:Dictionary=district.validate_state(data.district)
	if not checked.ok:return checked
	return {"ok":true,"data":data}

func load_best(district) -> Dictionary:
	diagnostics.clear()
	var files:=_names()
	for name in files:
		var ans:=_read_one(name,district)
		if not ans.ok:
			diagnostics.append(name+"　"+ans.message)
			continue
		district.restore(ans.data.district)
		if not district.last_restore_error.is_empty():
			diagnostics.append(name+"　"+district.last_restore_error)
			continue
		last_name=name
		var a:Array=ans.data.feet
		var p:=Vector3(a[0],a[1],a[2])
		var message:="接续窑乡旧记" if diagnostics.is_empty() else "最近一记有损，已回到上一份完整记录"
		var y:float=district.floor_height(p)
		if not is_finite(y) or absf(y-p.y)>.374 or district.blocked(p) or not district.frame.loft_return(Vector3(p.x,y,p.z)):
			p=district.get_node("Spawn").position
			diagnostics.append(name+"　feet 已回安全坪")
			message="脚下已有变化，已带物品回到晒麦坪"
		else:p.y=y
		return {"ok":true,"message":message,"feet":p,"yaw":wrapf(ans.data.look[0],-PI,PI),"pitch":clampf(ans.data.look[1],-.997,.386),"name":name}
	return {"ok":false,"missing":files.is_empty(),"message":"新的一天，从晒麦坪出发" if files.is_empty() else "没有完整记录可读，原记录均已保留"}
