extends RefCounted
## 所有任务状态经这个对象提交，存档只保存已经成立的事实。
const OWNER := "21_mossdelta"
const STEAM_SECONDS := 3.6
const PORTION := 3
const CAPTIONS := ["下笼","辨虾","起笼","卷荷叶","候汽","留饭","灯已点亮"]
const ITEMS := ["空竹篓","笼在水下","青须入笼","碧须河虾 × %d"%PORTION,"荷叶虾 · 蒸制中","荷叶蒸虾 × 1","已共食 · 留灯一盏"]
var stage := 0
var packed := false
var elapsed := 0.0
var revision := 0
var wet := false
var night := 0.0
var notes := []
var visits := []
var last_error := ""

func grant() -> int:
	return 1 if stage>=3 else 0

func item_text() -> String:
	if stage==5 and not packed:return "荷叶蒸虾 · 甑上待取"
	return ITEMS[stage]

func check_action(verb:String) -> Dictionary:
	var changes := false
	var text := ""
	var sound := "click"
	match verb:
		"drop":
			if stage==0:
				stage=1
				changes=true
				text="竹扣沉下去了。往北过沙脊，找伞叶下逆游的青须。"
				sound="drop"
			else: text="这只笼已经下过水了。"
		"watch":
			if stage==1:
				stage=2
				changes=true
				text="「我在叶背等你呢。」青须在回水里打了个圈，回笼边看看。"
				sound="chime"
			elif stage==0: text="青虾绕着叶柄游。南边挑架上有一只竹笼。"
			else: text="银鱼顺流，青虾贴着叶背逆游。"
		"lift":
			if stage==2:
				stage=3
				changes=true
				text="三尾碧须虾，弯着腰打招呼。东北的蒸棚有新荷叶。"
				sound="lift"
			elif stage==1: text="先别起笼。过了北边沙脊，看看回水里的虾须。"
			elif stage==0: text="竹笼还在架上。"
			else: text="竹笼已经沥干，这一笼只收一回。"
		"cook":
			if stage==3:
				stage=4
				changes=true
				text="「给我留一道透气的缝呀。」荷叶一卷，灶火亮了。"
				sound="steam"
			elif stage==4: text="竹甑还在轻轻响。"
			elif stage>=5: text="这一笼已经出锅了。"
			else: text="竹甑里铺着荷叶，等一笼河虾。"
		"take":
			if stage==5 and not packed:
				packed=true
				changes=true
				text="荷叶一拢，蒸虾收进了提篓。过北桥，沿灯火带回渡口。"
				sound="chime"
			else:text="这一份已经取走了。"
		"serve":
			if stage==5 and packed:
				stage=6
				changes=true
				text="一盘虾，两双箸。给晚舟留的灯亮了。"
				sound="meal"
			elif stage==5: text="热菜还在甑上，先回蒸棚把它接下来。"
			elif stage>=6: text="食案上还留着一份，灯也亮着。"
			else: text="这里留了一双空箸。带热腾腾的荷叶蒸虾回来吧。"
		"weave":
			text="将一挑一压翻过来，两头的倒须便朝着笼心。"
			sound="lift"
		"tea":
			text="续了一盏茶。背水的沙脊比两岸更早露出水面。"
			sound="drop"
		"tide":
			wet=not wet
			changes=true
			text="水尺上移三十九厘米，伞叶滩被淹了。" if wet else "退了三十九厘米，砂脊重新露出。"
			sound="drop"
		"oil":
			night=1. if night<.5 else 0.
			changes=true
			text="灯油满了，夜色落在水面。" if night>.5 else "石隙透亮，水色转青。"
			sound="chime"
		"echo":
			text="三叠白水。先是短促的石缝声，再是潭心的低鸣。"
			sound="echo"
		"return":
			text="可在此存档歇脚。再按一次确认结束本地旅程。"
		_:
			return {"changed":false,"ok":false,"text":"这里没有可用的器物。","sound":""}
	if changes: revision+=1
	return {"changed":changes,"ok":true,"text":text,"sound":sound}

func tick(dt:float) -> bool:
	if stage!=4 or dt<=0. or not is_finite(dt): return false
	elapsed=minf(STEAM_SECONDS,elapsed+dt)
	if elapsed<STEAM_SECONDS:return false
	stage=5
	revision+=1
	return true

func dump() -> Dictionary:
	return {"owner":OWNER,"schema":1,"stage":stage,"steam":elapsed,"revision":revision,"packed":packed,
		"wet":wet,"night":night,"notes":notes.duplicate(),"visits":visits.duplicate(),
		"harvests":grant(),"plates":1 if stage==6 else 0}

static func _number(value:Variant) -> bool:
	return (value is int or value is float) and is_finite(value)

static func problem(state:Dictionary) -> String:
	for field in ["owner","schema","stage","steam","revision","packed","wet","night","notes","visits","harvests","plates"]:
		if not state.has(field):return "缺字段 %s"%field
	if not state.owner is String or state.owner!=OWNER:return "归属 owner"
	if not _number(state.schema) or state.schema!=1:return "版本 schema"
	for field in ["stage","revision","harvests","plates"]:
		var val:Variant = state[field]
		if not _number(val) or val<0 or val>100000000 or float(int(val))!=float(val):return "值非法 "+field
	if state.stage>6 or state.revision<state.stage:return "阶段 stage / revision"
	if not state.packed is bool or (state.stage<5 and state.packed) or (state.stage==6 and not state.packed): return "取菜 packed 与阶段不符"
	if state.harvests!=(1 if state.stage>=3 else 0):return "收获 harvests 与阶段不符"
	if state.plates!=(1 if state.stage==6 else 0):return "共食 plates 与阶段不符"
	if not _number(state.steam) or state.steam<0. or state.steam>STEAM_SECONDS:return "蒸时 steam"
	if (state.stage<4 and state.steam!=0) or (state.stage==4 and state.steam>=STEAM_SECONDS) or (state.stage>=5 and absf(state.steam-STEAM_SECONDS)>.000001):return "蒸时 steam 与阶段不符"
	if not _number(state.night) or state.night<0 or state.night>1:return "昼夜 night"
	if not state.wet is bool:return "水位 wet"
	for field in ["visits","notes"]:
		if not state[field] is Array or state[field].size()>12:return "列表 "+field
		var used := {}
		for item in state[field]:
			if not item is String or used.has(item):return "重复或非法 "+field
			if field=="visits" and item not in ["D21_22","D16_21","D21_26"]:return "边口 visits"
			if field=="notes" and item not in ["0","1","2","3","4","5","6","7","8","9","10","11"]:return "手记 notes"
			used[item]=true
	return ""

func read(state:Dictionary) -> bool:
	last_error=problem(state)
	if not last_error.is_empty(): return false
	stage=int(state.stage)
	packed=state.packed
	elapsed=float(state.steam)
	revision=int(state.revision)
	wet=state.wet
	night=float(state.night)
	notes=state.notes.duplicate()
	visits=state.visits.duplicate()
	return true
