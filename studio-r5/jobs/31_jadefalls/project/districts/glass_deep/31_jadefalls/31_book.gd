extends RefCounted
## 业务账本只记已经完成的操作。动作中存档回到起始安全点，外口状态永远由宿主裁决。

const OWNER := "31_jadefalls"
const REV := 1
const MASKS := {"ropes":7,"rests":255,"stories":4095,"rooms":63}
const FLAGS := ["water","basket_low","curd","served"]
var values: Dictionary = {}
var diagnostics: Array[String] = []

func _init() -> void:
	values=fresh()

func fresh() -> Dictionary:
	return {"owner":OWNER,"schema":REV,"ropes":0,"rests":0,"stories":0,"rooms":0,
			"water":false,"basket_low":false,"curd":false,"served":false,"camp":-1}

func snapshot() -> Dictionary:
	return values.duplicate(true)

func restore(data: Dictionary) -> void:
	diagnostics.clear()
	values=fresh()
	if data.is_empty():
		diagnostics.append("缺档，使用全新桥头状态")
		return
	if data.get("owner","")!=OWNER or data.get("schema",0)!=REV:
		diagnostics.append("owner 或 schema 不匹配，本区拒收")
		return
	for k in values:
		if k=="owner" or k=="schema":
			continue
		if not data.has(k):
			diagnostics.append("缺字段 "+str(k)+"，已补缺省值")
			continue
		if FLAGS.has(k):
			if typeof(data[k])==TYPE_BOOL:
				values[k]=data[k]
			else:
				diagnostics.append("布尔字段异常 "+str(k))
		elif (typeof(data[k])==TYPE_INT or typeof(data[k])==TYPE_FLOAT) and is_finite(data[k]) and data[k]==floor(data[k]):
			var n := int(data[k])
			if (k=="camp" and n>=-1 and n<8) or (MASKS.has(k) and n>=0 and n<=MASKS[k]):
				values[k]=n
			else:
				diagnostics.append("数值越界 "+str(k))
		else:
			diagnostics.append("整数异常 "+str(k))
	if values.served and not values.curd:
		values.curd=true
		diagnostics.append("依据合席记录补回 curd")
	if values.camp>=0 and not marked("rests",values.camp):
		values.camp=-1
		diagnostics.append("camp 无对应歇脚记录，返回桥头")

func marked(group: String, index: int) -> bool:
	return (int(values[group]) & (1<<index))!=0

func mark(group: String, index: int) -> bool:
	if not MASKS.has(group) or index<0 or index>11 or ((1<<index)&int(MASKS[group]))==0:
		return false
	var first := not marked(group,index)
	values[group]=int(values[group])|(1<<index)
	return first

func count(group: String) -> int:
	var tally:=0
	for i in 12:
		tally+=int(marked(group,i))
	return tally

func inventory() -> Dictionary:
	return {"31_jadefalls/清泉":int(values.water and not values.curd),
			"31_jadefalls/豆花":int(values.curd)*(2-int(values.served)),
			"31_jadefalls/留碗":int(values.served)}
