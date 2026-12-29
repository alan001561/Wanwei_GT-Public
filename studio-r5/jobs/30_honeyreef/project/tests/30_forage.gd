extends SceneTree

const Eco=preload("res://districts/glass_deep/30_honeyreef/play/30_colony.gd")
const Sites=preload("res://districts/glass_deep/30_honeyreef/play/30_places.gd")
const P=Sites.NS
var bad:=0

func must(ok: bool, what: String) -> void:
	if not ok:
		bad+=1
		printerr("失败 ",what)

func _initialize() -> void:
	var e:=Eco.new()
	e.setup(Sites.sites())
	var box:=P+"arch"
	print("三群起始库存 ",e.total_honey())
	must(e.act("use",P+"first",1).ok,"种植")
	must(not e.act("use",P+"first",1).ok,"重复不结算")
	e.advance(6.6)
	must(not e.act("use",box).ok,"护巢")
	must(e.act("use",P+"marten").ok,"安抚")
	must(not e.act("use",box).ok and e.resident(box).pending==3,"未封拒收")
	must(e.act("move",box).ok,"搬箱")
	var saved:Dictionary=JSON.parse_string(JSON.stringify(e.snapshot(),"",true,true))
	e.reset()
	must(e.restore(saved),"搬迁重载 "+e.last_error)
	e.advance(120.)
	must(e.in_hand().pending==3 and e.s.colonies.size()==3,"不增蜜")
	must(e.act("use",P+"lean").ok,"放箱")
	e.advance(2.5)
	must(e.act("use",P+"lean").ok and e.s.honey==3,"成熟")
	must(not e.act("use",P+"lean").ok,"连收")
	must(e.act("use",P+"fire").ok and e.act("use",P+"meal").ok,"熬糖带回")
	must(e.s.sweet==1 and e.s.honey==1 and e.s.shared==1,"分食")
	e.advance(22.)
	var balance:=e.total_honey()
	must(e.act("split",P+"lean").ok,"分巢")
	must(e.s.colonies.size()==4 and e.total_honey()==balance,"分巢守恒")
	saved=e.snapshot()
	saved.colonies[1].erase("stock")
	must(not e.restore(saved) and e.last_error.contains("stock"),"缺字段定位")
	print("预期反例 ",e.last_error)
	must(e.restore(e.snapshot()),"拒坏档不污染")
	e.reset()
	for i in 3: e.act("use",P+"seasons")
	e.act("use",P+"first")
	e.advance(100.)
	must(e.resident(box).stock==4,"休花")
	for i in 3: e.act("choose")
	e.act("use",P+"first")
	e.advance(10.)
	must(e.resident(box).stock==7,"补种")
	print("花场短线校验失败数 ",bad)
	quit(1 if bad else 0)
