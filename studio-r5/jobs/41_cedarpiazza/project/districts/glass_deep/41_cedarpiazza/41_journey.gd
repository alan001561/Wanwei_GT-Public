# 仅处理本区用餐状态。所有动作由现场距离校验，读档先完整核验后一次提交。
extends RefCounted
const Quarters=preload("41_quarters.gd")
const OWNER := "41_cedarpiazza"
const DURATION := 4.0
const STEPS := ["buy","mill","oven","oven","side","table","return",""]
const TASKS := ["在桂柱后向麦粉摊买一袋粉","循水轮声，进磨坊推磨","到环光厨房，把面坯送入窑中","等饼边泛金，再亲手出炉","捧着香饼穿过剧场东侧门","沿舞台南沿，给观景长台添一席","带一枚暖饼回到入口的歇脚处","席已备好，城里仍可自由走动"]
const WORK := ["付一枚麦钱","推磨筛粉","送面坯入窑","用木铲取饼","摇响开席钟","摆好桂子香饼","留下归客的暖饼",""]
const GOT := ["","麦钱落盘，拿到了粗磨麦粉。","水轮应声转动，细粉已装好。","面坯进了窑，等它鼓起来。","出炉了！桂子饼眯着眼，暖乎乎的。","侧门钟响，长台上还留着你的空位。","五枚香饼围成一桌。还剩一枚，一起带回去。","一人一饼，归客也有份。歇脚处的灯会一直亮着。"]
const ITEMS := ["麦钱 × 3","粗麦粉 × 1","细麦粉 × 1","窑中一炉","桂子饼 × 6","桂子饼 × 6","归客饼 × 1","已添席"]
var step := 0
var remaining := 0.0
var seen: Array[String] = []
var visited: Array[String] = []
var issue := ""
var last_event := ""
var rooms:={}
var plan: Dictionary

func begin(city: Dictionary) -> void:
	plan=city
	rooms.clear()
	for room in city.blocks:
		if room.indoors:rooms[Quarters.BY_ROOM[room.use]]=room

func available(id: String, point: Vector3) -> bool:
	if not plan.sites.has(id) or not point.is_finite():return false
	var data: Dictionary=plan.sites[id]
	if absf(data.p[1]-point.y)>2.57 or Vector2(data.p[0]-point.x,data.p[2]-point.z).length()>data.range:return false
	return not rooms.has(id) or Quarters.protected_space(rooms[id],point)

func target() -> String: return STEPS[step]
func task() -> String: return TASKS[step]
func bag() -> String: return ITEMS[step]

func tick(seconds: float) -> bool:
	if step!=3 or remaining<=0.0 or not is_finite(seconds) or seconds<=0: return false
	remaining=maxf(0,remaining-seconds)
	return remaining<=0.0

func interaction(id: String, point: Vector3, opened: Dictionary) -> String:
	last_event=""
	if not available(id,point):return ""
	var data: Dictionary=plan.sites[id]
	if data.kind=="gate":
		if opened.get(id,false):return "通路已由同行的旅队接应。"
		if not id in visited:visited.append(id)
		last_event="back"
		return data.label.split(" · ")[0]+"到了。面向来路，沿铜带往回走。"
	if data.kind=="story":
		if id in seen:
			last_event="recall"
			return data.text
		seen.append(id)
		last_event="story"
		return Quarters.VISITS[id][2]
	if id==target():
		if step==3 and remaining>0.0:return "窑中还有热气，约 %d 秒后出炉。"%ceili(remaining)
		step+=1
		remaining=DURATION if step==3 else 0.0
		last_event="step"
		return GOT[step]
	if id=="return":
		last_event="rest"
		return "可以在这里存下旅程，或继续在城中走走。"
	return "这一步已经做过了。" if id in STEPS.slice(0,step) else task()

func snapshot() -> Dictionary:
	return {"owner":OWNER,"format":1,"step":step,"seconds_left":remaining,"coins":3 if step==0 else 2,"meal":ITEMS[step],"set_table":step>=6,"returned":step>=7,"notes":seen.duplicate(),"visited":visited.duplicate()}

func validate(state: Dictionary) -> String:
	for k in ["owner","format","step","seconds_left","coins","meal","set_table","returned","notes","visited"]:
		if not state.has(k):return "缺少字段 "+k
	if typeof(state.owner)!=TYPE_STRING or state.owner!=OWNER:return "错误归属 owner"
	if typeof(state.format) not in [TYPE_FLOAT,TYPE_INT] or state.format!=1:return "版本错误 format"
	if typeof(state.step) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(state.step)) or state.step<0 or state.step>7 or float(int(state.step))!=float(state.step):return "越界或类型错误 step"
	var n:=int(state.step)
	if typeof(state.seconds_left) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(state.seconds_left)) or state.seconds_left<0 or state.seconds_left>DURATION or (n!=3 and state.seconds_left!=0):return "烘烤时间错误 seconds_left"
	if typeof(state.coins) not in [TYPE_FLOAT,TYPE_INT] or state.coins!=(3 if n==0 else 2):return "麦钱账不平 coins"
	if typeof(state.meal)!=TYPE_STRING or state.meal!=ITEMS[n]:return "物品不一致 meal"
	if typeof(state.set_table)!=TYPE_BOOL or state.set_table!=(n>=6):return "席位不一致 set_table"
	if typeof(state.returned)!=TYPE_BOOL or state.returned!=(n>=7):return "回程不一致 returned"
	for k in ["notes","visited"]:
		if typeof(state[k])!=TYPE_ARRAY:return "类型错误 "+k
		var source: Dictionary=plan.notes if k=="notes" else plan.gates
		var keys:={}
		for id in state[k]:
			if typeof(id)!=TYPE_STRING or not source.has(id) or keys.has(id):return "无效或重复 "+k
			keys[id]=true
	return ""

func restore(state: Dictionary) -> bool:
	issue=validate(state)
	if issue!="":return false
	step=int(state.step)
	remaining=float(state.seconds_left)
	seen.assign(state.notes)
	visited.assign(state.visited)
	last_event=""
	return true
