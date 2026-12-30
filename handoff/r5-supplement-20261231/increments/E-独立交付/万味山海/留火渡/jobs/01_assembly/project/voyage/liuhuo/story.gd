extends "res://voyage/liuhuo/ink.gd"
## 归灯宴续篇。键盘与指针共用操作；只在交谈、做菜和翻簿时暂停行走。
const Kitchen=preload("res://voyage/liuhuo/workshop.gd")
const TABS:=["渡上八灶","街坊换班","八方来信","归灯夜话"]
const ORDER:=[8,0,1,2,3,4,5,6,7]
const HEAD:=["碗的船票","反着的字","等第三声","桌子的四条腿","明早靠窗的座"]
const SCENES:=[
	"小渡为一只蓝沿碗跑了十三个来回。你给归船掌灯，余晚给你送汤，两个人总在彼此去找对方的路上。",
	"一份专为缺席者留出的吃食，有时会化成人。老掌柜留给徒弟的那碗鱼汤，曾坐在窗沿上说，淡了。现在她叫余晚。",
	"隔着鲸鸣石门，先敲两下，再等回声散尽。直到有人回第三下，守灯人才能放心把这一班交出去。",
	"何照月说，桌子既然有四条腿，哪儿还有人没吃饭，就把它抬到哪儿。你也可以给灯下的一班留足一刻钟，等人落座。",
	"你在靠窗的座位上看见了一包枣夹核桃。余晚说，明天那张船票是你的。至于谁来守灯，抬头看看灯柱上的手印吧。"]
enum {FREE,BOOK,SPEAK,WORK,CHOICE,CINEMA}
var game
var stage
var cooks:Array
var locals:Array
var mode:=FREE
var kit:=Kitchen.new()
var tab:=0
var selected:=0
var origins:=false
var target:=-1
var talking:=-1
var from_town:=false
var title:=""
var face:=""
var flavour:=""
var lines:Array=[]
var page:=0
var next:=""
var next_label:=""
var choice:=0
var old_mouse:=Input.MOUSE_MODE_VISIBLE
var lost_save:=false
var work_yaw:=0.
var hand_model
var tray:Node3D

var zooming:=false
var hand_hint:=""
var cursor_prompt:=0.
var cutscene
var blip:=0.
var watching:=false
var watch_clock:=0.
var prev_lens:=69.
var prev_view:Transform3D
var work_center:=Vector2(913,346)

func bind(host) -> void:
	game=host
	stage=game.market
	cooks=game.tales.cooks
	locals=game.tales.locals
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reset_guide()

func count(mask:int) -> int:
	var n:=0
	while mask>0:
		n+=mask&1
		mask=mask>>1
	return n

func reading() -> bool:
	return mode!=FREE

func reset_guide() -> void:
	lost_save=false
	target=suggest()
	game.chart.tracked=-1

func suggest() -> int:
	if not game.host_met:return 8
	for i in 8:
		if not (game.firelights&(1<<i)):return i
	return 8

func objective() -> String:
	if not game.host_met:return "先去找潮汤姑娘余晚"
	if game.firelights!=255:return "向八位掌灶人学一招"
	if game.meals==0:return "回港开一席归灯宴，再找余晚"
	if not game.last_table:return "回到余晚身边，定下今晚的席"
	if game.signatures!=16383:return "回港听街坊的换班故事"
	if game.seatings!=3:return "重访余晚，听另一夜的结局"
	return "灯下有人接手了，坐坐再走"

func in_port() -> bool:
	return game.mode==game.WALK and game.site==0 and not game.festival and not game.shore_party

func enter(kind:int) -> void:
	if mode==FREE:
		old_mouse=Input.mouse_mode
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		game.chart.hidden_hud=false
		if game.mode==game.WALK:game.speed=Vector3.ZERO
		game.neighbors.talking=-1
	mode=kind
	hit_zones.clear()
	cursor_prompt=.28
	game.score.cue()
	queue_redraw()

func close() -> void:
	if mode==FREE:return
	if cutscene:
		cutscene.finish()
		cutscene=null
	if mode==WORK:game.target_yaw=work_yaw
	end_hands()
	mode=FREE
	talking=-1
	from_town=false
	zooming=false
	lines=[]
	hit_zones.clear()
	Input.mouse_mode=old_mouse
	game.score.cue()
	queue_redraw()

func persist(label:String) -> void:
	lost_save=not game.save_game()
	if lost_save:
		game.chart.flash("未写入航记 · 关闭笺页后按 F6 重试")
	elif not label.is_empty():game.chart.flash(label,true)

func show_lines(person:String,dish:String,chapter:String,pages:Array,after:String,button:String,actor:=-1,town:=false) -> void:
	face=person
	flavour=dish
	title=chapter
	lines=pages
	page=0
	next=after
	next_label=button
	talking=actor
	from_town=town
	zooming=actor>=0
	if actor>=0:
		var where:Vector3=game.neighbors.feet[actor] if town else stage.actor_pos(actor)
		var v:Vector3=where-game.pos
		game.target_yaw=atan2(-v.x,-v.z)
		game.target_pitch=atan2(v.y-.36,maxf(1.5,Vector2(v.x,v.z).length()))
	enter(SPEAK)

func ferry_intro() -> void:
	if not in_port() or stage.in_market():return
	var morning:bool=game.meals==0
	var pages := ["蓝沿碗里夹着一张催缴单。一趟两文，十三个来回，共五十二文。你捏着它站了半天。自己明明一步都没上过船。",
		"“你瞧，碗底下还有字呢！”小照拿糖串照亮碗底。汤钱已付。船钱记我账上。谁写的字？小渡就在岸边等着。"]
	if morning:pages.append("可以先去半月湾拜访八口灶。等栈桥接鱼、客栈送汤、回港点灯都办妥，再请余晚开席。")
	show_lines("唐小照","糖葫芦","留火渡  ·  碗的船票",pages,"ferry","搭小渡")

func take_ferry() -> void:
	if not in_port():
		game.chart.flash("在灯穗港步行时可搭小渡")
		return
	var back:bool=stage.in_market()
	close()
	game._travel(_ferry_cross.bind(back))

func _ferry_cross(back:bool) -> void:
	game.site=0
	if back:
		game._place(game.DOCK,game.WALK,-PI/2,-.078)
		persist("小渡靠岸 · 灯穗港")
	else:
		var d:Vector3=stage.actor_pos(8)-stage.LANDING
		var foot:Vector3=game.safe_walk(stage.LANDING)
		if not foot.is_finite():
			game.chart.flash("渡口被挡住了，仍在原地")
			return
		game._place(foot,game.WALK,atan2(-d.x,-d.z),-.11)
		if game.weather==0 and not game.host_met:
			if game.weather_tween:game.weather_tween.kill()
			game.chart.mist=0.
			game._apply_sky(1)
		game.chart.tracked=-1
		if target<0:target=suggest()
		persist("半月湾 · 留火渡")

func visit_local(i:int) -> void:
	if i<0 or game.neighbors.current!=i or not game.neighbors.live.has(i) or game.neighbors.changing:return
	if not (game.met & (1<<i)):
		game.neighbors.greet()
		if not (game.met & (1<<i)):
			game.chart.flash("等街坊转过身来再按 X")
			return
	else:
		game.neighbors.greet()
	var nick:Dictionary=locals[i]
	if game.signatures & (1<<i):
		var after:String=nick.again
		if i==13:after=("冬天糖壳最脆。" if game.winter else "换上红裙，我跟山楂一样红了。")+after
		show_lines(nick.who,nick.food,nick.title,[after],"repeat","再做一回",i,true)
		return
	show_lines(nick.who,nick.food,nick.title,[nick.line,nick.reply],"work","跟着做一份",i,true)

func visit_cook(i:int) -> void:
	if i<0 or not stage.in_market():return
	if not stage.people.has(i):
		game.chart.flash("掌灶人正在来前堂，稍候再按 X")
		return
	var c:Dictionary=cooks[i]
	stage.act(i,"greet")
	if i==8:
		if not game.host_met:
			show_lines(c.who,c.food,c.title,[c.line,"老掌柜曾给徒弟留了一口鱼汤。等他回头，窗沿上坐着一个嫌汤淡的小姑娘。就是我。现在轮到我替人留饭了。",c.ask],"hello","接过铜勺",8)
		elif game.firelights!=255:
			var n:=suggest()
			show_lines(c.who,c.food,"端碗的人",["还有 %d 口灶等你。%s那盏灯还青着。问问%s，怎么让收工最晚的那班人也能吃上热饭？"%[8-count(game.firelights),cooks[n].sign,cooks[n].who]],"guide","循灯过去",8)
		elif game.meals==0:
			show_lines(c.who,c.food,"等港灯亮",["汤有了，桌也有了。你那一班还没交出去呢。先回栈桥，接鱼送到客栈，再回来点亮归灯。等你。"],"home","回栈桥",8)
		else:
			var intro:Array=[]
			if game.last_table>0:intro.append("上回咱们选了%s。再听听另一夜？旧事照样留在笺上。"%("交班坐席" if game.last_table==1 else "抬桌走席"))
			else:
				intro.append("八盏灯都亮了。大家替别人想了那么多法子。我就想知道，你自己的那碗，最想吃什么？")
				intro.append("你本来想说随便。想了想，还是小声说，锅底那圈脆饭，要浸一点鱼汤，能铲出弯弯的月亮。")
				intro.append("“有。”余晚把勺柄交到你手里。“我呢，我想要鱼尾巴。两面焦，搁一撮葱。今夜咱们怎么吃？”")
			if game.signatures==16383:intro.append("纸背被小照的手印黏开了。底下是你的旧字，给余晚留头班船靠窗的座。那张票，你们终于都记起来了。")
			if not game.last_table:
				show_lines(c.who,c.food,"这一顿，算我的",intro,"work","跟余晚铲锅巴",8)
			else:show_lines(c.who,c.food,"这一顿，算我的",intro,"decide","定下开席的法子",8)
	elif not game.host_met:
		target=8
		show_lines(c.who,c.food,"蓝沿碗的主人",["是来找碗的？问问东头手持铜勺的余晚吧。她请我们把灶船拢在这儿，已经有好些天了。"],"close","去找余晚",i)
	elif game.firelights&(1<<i):
		var pages:Array=[c.again]
		if game.logbook&(1<<(i+1)):pages.append(c.sender+"捎来一封信。"+c.letter)
		show_lines(c.who,c.food,c.title,pages,"repeat","再做一回",i)
	else:
		show_lines(c.who,c.food,c.title,[c.line,c.ask],"work","搭把手",i)

func visit_table() -> void:
	var txt:="八口灶的饭，每做好一份，就端一份到窗边来。八份凑齐，去和余晚商量怎样开席。"
	if game.seatings and not game.signatures:txt="碗垫上的水印还没干。一边是月牙锅巴的碎屑，另一边躺着一小截葱。"
	if game.seatings and game.signatures:txt="这张桌子烙着 %d 道手印。每一个，都替别人接下过一刻钟的差事。"%count(game.signatures)
	if game.signatures==16383 and game.seatings:txt="一双筷子轻轻点在蓝沿碗上，十四盏小灯齐齐亮着。明早靠窗的位置，轮到你了。"
	var pages:=[txt]
	if game.seatings and (game.logbook & 510)==510:
		pages.append_array(game.tales.reply)
	show_lines("掌灯人","蓝沿碗","第九封回信" if pages.size()>1 else "席边的旧木凳",pages,"reply" if pages.size()>1 else "close","收好回信" if pages.size()>1 else "再坐一会儿")

func advance() -> void:
	if mode!=SPEAK:return
	if page+1<lines.size():
		page+=1
		game.score.cue()
		cursor_prompt=.16
		return
	match next:
		"ferry","home":take_ferry()
		"sign":
			var gift:String=locals[talking].gift
			close()
			game.chart.flash("接班有信 · %s   %d/14"%[gift,count(game.signatures)],true)
		"hello":
			game.host_met=1
			stage.apply_record(8)
			target=suggest()
			close()
			# 她指向街西的成排灶船，镜头跟着转向第一口灶。
			var v:Vector3=stage.actor_pos(target)-game.pos
			game.target_yaw=atan2(-v.x,-v.z)
			game.target_pitch=-.077
			persist("先去看看 · "+str(cooks[target].food))
		"guide":
			target=suggest()
			close()
		"work","repeat":
			begin_hands()
		"decide":
			choice=1 if game.last_table==1 else 0
			enter(CHOICE)
		"finish":
			close()
			target=suggest()
			game.chart.flash("八灶齐了 · 回去找余晚" if game.firelights==255 else "新添一席 · %d / 8"%count(game.firelights),true)
		_:close()

func begin_hands() -> void:
	var place:Vector3
	if from_town:
		kit.begin(locals[talking])
		place=game.neighbors.feet[talking]
		if game.neighbors.live.has(talking):
			var actor=game.neighbors.live[talking]
			var player:AnimationPlayer=actor.anim
			player.clear_queue()
			player.play("idle",.167)
			var sk:Skeleton3D=actor.node.find_child("*Skeleton*",true,false) as Skeleton3D
			if not sk:
				var children:Array=actor.node.find_children("*","Skeleton3D",true,false)
				if not children.is_empty():sk=children[0]
			if sk:
				hand_model=sk.get_node_or_null("KitchenHands")
				if not hand_model:
					hand_model=preload("res://voyage/liuhuo/hands.gd").new()
					hand_model.bind(sk,talking,kit.kind)
				else:hand_model.start()
		var toward:Vector3=(game.pos-place)*Vector3(1,0,1)
		if stage.rack.has("Tray"):
			tray=Node3D.new()
			game.add_child(tray)
			tray.global_position=place+toward.normalized()*clampf(toward.length()*.36,.42,.85)
			tray.rotation.y=atan2(toward.x,toward.z)
			stage._piece("Tray",Vector3.ZERO,0.,tray)
			stage._piece("Taste%d"%talking,Vector3(0,.89,0),0.,tray)
	else:
		kit.begin(cooks[talking])
		place=stage.actor_pos(talking)
		stage.act(talking,"cook")
	work_yaw=game.target_yaw
	var d:float=game.pos.distance_to(place)
	game.target_yaw=work_yaw-atan2(.86,maxf(1.12,d))
	game.target_pitch=atan2(place.y-game.pos.y-.654,maxf(1.22,d))
	enter(WORK)

func end_hands() -> void:
	if watching:end_demo()
	if talking>=0 and not from_town and stage.people.has(talking):stage.act(talking,"idle")
	if is_instance_valid(hand_model):hand_model.enabled=false
	hand_model=null
	if is_instance_valid(tray):
		tray.hide()
		tray.queue_free()
	tray=null

# 近看四秒。时间和输入都不交给小游戏。街坊保留所在街道的朝向，船灶固定半侧面。
func start_demo() -> void:
	if watching or mode!=WORK:return
	if from_town:
		if not is_instance_valid(hand_model):return
		hand_model.start()
	else:
		if not stage.people.has(talking):return
		var player:AnimationPlayer=stage.people[talking].anim
		var station=stage.stoves[talking]
		station.reset()
		player.play("cook",0.)
		player.seek(0.,true)
		station.begin(stage.people[talking].node)
	watching=true
	prev_lens=game.eye.fov
	prev_view=game.eye.global_transform
	watch_clock=0.
	hit_zones.clear()
	point_demo()
	queue_redraw()

func point_demo() -> void:
	var at:Vector3
	var focus:Vector3
	var k:=sin(PI*clampf(watch_clock/4.,0.,1.))
	if from_town:
		var person:Vector3=game.neighbors.feet[talking]
		var towards:Vector3=(game.pos-person)*Vector3(1,0,1)
		var look:=towards.normalized()
		var dist:=clampf(towards.length(),1.6,2.81)
		at=person+look*dist+Vector3.UP*1.665
		focus=person+Vector3.UP*1.216+look*.213
		game.eye.fov=rad_to_deg(2*atan((.852-.049*k)/(dist-.24)))
	else:
		var basis:=Basis(Vector3.UP,stage.AZ[talking])
		var origin:Vector3=stage.actor_pos(talking)
		var x:float=[.554,.396,-.301,-.393,.944,-.971,.331,-.382,.413][talking]
		var lift:float=[1.18,1.167,1.227,1.196,1.229,1.17,1.18,1.13,1.159][talking]
		at=origin+basis*Vector3(x*(.91+.09*k),1.72+.058*k,2.45-.1*k)
		focus=origin+basis*Vector3(.008,lift+.014-.015*k,.422)
		game.eye.fov=38.1-1.64*k
	game.eye.global_position=at
	game.eye.look_at(focus,Vector3.UP)

func end_demo() -> void:
	if not watching:return
	watching=false
	game.eye.fov=prev_lens
	game.eye.global_transform=prev_view
	cursor_prompt=0.
	queue_redraw()

func verify_step() -> void:
	var i:=talking
	var n:=kit.step
	if not kit.confirm():
		game.score.cue(kit.step>n)
		if kit.step>n and not from_town:stage.act(i,"cook")
		return
	if from_town:
		var row:Dictionary=locals[i]
		var seen:bool=bool(game.signatures&(1<<i))
		game.signatures|=1<<i
		stage.apply_record()
		show_lines(row.who,row.food,row.gift,[row.win],"sign","手印已收好" if not seen else "把点心收好",i,true)
		if not seen:persist("")
		return
	if i==8:
		var late:Dictionary=cooks[8]
		stage.act(8,"cook")
		show_lines(late.who,late.food,late.gift,[late.done],"decide","定下开席的法子",8)
		return
	var known:=bool(game.firelights&(1<<i))
	game.firelights|=1<<i
	var c:Dictionary=cooks[i]
	stage.apply_record(i)
	stage.act(i,"cook")
	if not known:persist("")
	target=suggest()
	var pages:Array=[c.win]
	if (game.firelights==255) and not known:
		pages.append("长桌上多了第八道菜。"+("这会儿，该回栈桥开归灯宴。点好归灯，再把余晚请到桌边。" if game.meals==0 else "归灯也亮了。该回到余晚身边，挑一种开席的办法。"))
	show_lines(c.who,c.food,c.gift,pages,"finish","把菜端上桌" if not known else "收好这份心意",i)

func choose() -> void:
	end_hands()
	game.last_table=choice+1
	game.seatings|=1<<choice
	stage.apply_record(8)
	persist("")
	zooming=false
	var seq:Array
	if choice==0:
		seq=["你拿筷子在蓝沿碗上敲了两下。等浪头过去，岸上的游双举起备用灯，清清楚楚地回了最后一声。",
			"余晚接过鱼尾，你把勺沿立起来，一转手腕。咔的一声，一弯脆月亮掉进碗里。你们终于坐到了同一条板凳上。",
			"第二天，开往鲸鸣石门的头班船靠上栈桥。靠窗坐着余晚。她说，明天那张船票是你的。"]
	else:
		seq=["今夜风太大，第三下谁都没听清。蒙小桥重新穿上靴子，抬起桌角。林伯的小渡终于载着满桌的热饭离了岸。",
			"“这位客人，劳驾抬脚。”你往后一让，凳子抵住腿弯。低头时，自己已经端起一只热腾腾的蓝沿碗。",
			"港里的航图添了一条短短的航线。起笔在锅沿，收笔在一条板凳上。哪儿有人还没吃，桌子就抬到哪儿去。"]
	if game.signatures==16383:seq.append("十四个手印在灯柱上排到你的肩头。最末那枚还黏着一片粽叶。有人在纸角悄悄补上你的名字。")
	lines=seq
	page=0
	face="余晚" if choice==0 else "掌灯人"
	flavour="归灯宴 · 夜话"
	title="一刻换班" if choice==0 else "把桌子抬上船"
	next_label="回到留火渡"
	cutscene=preload("res://voyage/liuhuo/supper.gd").new()
	cutscene.start(game,choice)
	enter(CINEMA)

func movie_next() -> void:
	if page+1<lines.size():
		page+=1
		cutscene.change(page)
		game.score.cue()
	else:
		close()
		game.chart.flash("归灯夜话 · 已收录 %d / 2"%count(game.seatings),true)

func tab_len() -> int:
	return [9,14,8,5][tab]

func unfold(which:=-1) -> void:
	origins=false
	blip=0.
	if which<0:
		tab=1 if in_port() and not stage.in_market() and game.neighbors.current>=0 else 0
		if game.mode==game.SAIL or (game.site>0 and game.mode in [game.WALK,game.VIEW]):tab=2
	else:tab=posmod(which,4)
	match tab:
		0:selected=ORDER.find(target if target>=0 else suggest())
		1:selected=maxi(0,game.neighbors.current if game.neighbors.current>=0 else game.chart.tracked)
		2:selected=clampi((game.site if game.mode!=game.SAIL and game.site>0 else game.course_id)-1,0,7)
		_:selected=0
	zooming=false
	enter(BOOK)

func pick_leaf() -> void:
	if tab==0:
		var i:int=ORDER[selected]
		if not in_port():
			book_note("先回灯穗港。行船和观景中仍可查阅手艺。")
			return
		target=i if game.host_met or i==8 else 8
		if not stage.in_market():
			if not game.host_met:ferry_intro()
			else:take_ferry()
		else:
			close()
			var d:Vector3=stage.actor_pos(target)-game.pos
			game.target_yaw=atan2(-d.x,-d.z)
			game.chart.flash("寻访 · "+str(cooks[target].who))
	elif tab==1:
		if not in_port():
			book_note("回到灯穗港，再循街寻找这位街坊。")
			return
		var home:bool=stage.in_market()
		game.chart.tracked=selected
		close()
		if home:take_ferry()
		else:game.chart.flash("寻访 · "+str(locals[selected].who))
	elif tab==2:
		if game.mode==game.SAIL and not game.guided and game.pos.distance_to(game.MOORING)<34.:
			close()
			game.select_trip(selected+1)
		elif in_port():
			game.select_trip(selected+1)
			close()
			if stage.in_market():take_ferry()
			else:game.chart.flash("栈桥按 F 登船 · T 前往"+str(cooks[selected].port))
		else:book_note("抵达灯穗港泊位后再择线，途中不改舵。")
	else:
		if selected in [2,3] and (game.seatings & (1<<(selected-2))) and stage.in_market() and stage.who_near()==8:
			choice=selected-2
			choose()
		else:close()

func book_note(s:String) -> void:
	hand_hint=s
	blip=2.4

func change_row(step:int) -> void:
	selected=posmod(selected+step,tab_len())
	blip=0.
	game.score.cue()

func flip_story() -> void:
	if mode==BOOK and tab in [0,1,2]:
		origins=not origins
		blip=0.
		game.score.cue()

func route_hot(cmd:String,n:int) -> void:
	match cmd:
		"back":close()
		"next":
			if mode==CINEMA:movie_next()
			else:advance()
		"tab":unfold(n)
		"origin":flip_story()
		"select":
			if selected==n:pick_leaf()
			else:
				selected=n
				blip=0.
				game.score.cue()
		"book":pick_leaf()
		"ferry":board_from_book()
		"left":kit.move(-1,0)
		"right":kit.move(1,0)
		"serve":verify_step()
		"watch":start_demo()
		"choice":
			choice=n
			choose()

func board_from_book() -> void:
	if not game.host_met and not stage.in_market():ferry_intro()
	else:take_ferry()

func pointer(e:InputEventMouseButton) -> void:
	if e.button_index==MOUSE_BUTTON_RIGHT:
		close()
		return
	if e.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
		var d:=1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
		if mode==BOOK:change_row(d)
		if mode==WORK:kit.move(d,0)
		return
	if e.button_index!=MOUSE_BUTTON_LEFT:return
	var p:Vector2=(e.position-offset)/zoom
	for spot in hit_zones:
		if spot.rect.has_point(p):
			route_hot(spot.cmd,spot.n)
			return
	if mode==WORK and kit.pointer(p-work_center):verify_step()
	elif mode==SPEAK:advance()
	elif mode==CINEMA:movie_next()

func interact() -> void:
	if stage.in_market():
		var npc:int=stage.who_near()
		var dessert:int=stage.dessert_near()
		if npc>=0:visit_cook(npc)
		elif dessert>=0:
			unfold(1)
			selected=dessert
		elif game.pos.distance_to(stage.CENTER+stage.TABLE)<4.75:visit_table()
		else:unfold(0)
	elif in_port():
		if game.neighbors.current>=0:visit_local(game.neighbors.current)
		elif game.host_met:take_ferry()
		else:ferry_intro()
	else:unfold(2)

func handle(e:InputEvent) -> bool:
	if watching:
		if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:end_demo()
		elif e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_H,KEY_ESCAPE,KEY_SPACE,KEY_X,KEY_E,KEY_ENTER]:end_demo()
		return true
	if reading():
		if e is InputEventMouseMotion:mouse_pt=(e.position-offset)/zoom
		elif e is InputEventMouseButton:
			if e.pressed:pointer(e)
			return true
	if not (e is InputEventKey and e.pressed and not e.echo):return reading()
	var k:int=e.keycode
	var ok:bool=k in [KEY_E,KEY_X,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]
	if mode==FREE:
		if k==KEY_M:
			unfold()
			return true
		if k==KEY_X or (stage.in_market() and k in [KEY_E,KEY_Q]):
			interact()
			return true
		if k==KEY_F and stage.in_market():
			take_ferry()
			return true
		return false
	if k==KEY_ESCAPE or (k==KEY_M and mode==BOOK):
		close()
		return true
	if mode==SPEAK:
		if ok or k==KEY_RIGHT:advance()
		elif k==KEY_LEFT:page=maxi(0,page-1)
	elif mode==BOOK:
		if k in [KEY_LEFT,KEY_A]:unfold(posmod(tab-1,4))
		elif k in [KEY_RIGHT,KEY_D,KEY_TAB]:unfold(tab+1)
		elif k in [KEY_UP,KEY_W]:change_row(-1)
		elif k in [KEY_DOWN,KEY_S]:change_row(1)
		elif k==KEY_C:flip_story()
		elif k==KEY_F and in_port():board_from_book()
		elif ok:pick_leaf()
	elif mode==WORK:
		if k==KEY_H:start_demo()
		elif k in [KEY_LEFT,KEY_A]:kit.move(-1,0)
		elif k in [KEY_RIGHT,KEY_D]:kit.move(1,0)
		elif k in [KEY_UP,KEY_W]:kit.move(0,-1)
		elif k in [KEY_DOWN,KEY_S]:kit.move(0,1)
		elif ok:verify_step()
	elif mode==CHOICE:
		if k in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D,KEY_UP,KEY_DOWN]:choice=1-choice
		elif ok:choose()
	elif mode==CINEMA:
		if ok or k==KEY_RIGHT:movie_next()
	return true

func _process(dt:float) -> void:
	if not game:return
	clock+=dt
	blip=maxf(0.,blip-dt)
	cursor_prompt=maxf(0.,cursor_prompt-dt)
	if watching:
		watch_clock+=dt
		if watch_clock>=4.05:end_demo()
		else:point_demo()
		return
	if mode==WORK:kit.tick(dt)
	if mode==CINEMA and cutscene:
		cutscene.update(dt)
	else:
		var lens:=69.
		if zooming and mode in [SPEAK,WORK,CHOICE]:
			var vp:Vector3=game.neighbors.feet[talking] if from_town else stage.actor_pos(talking)
			lens=clampf(rad_to_deg(2.*atan((1.16 if mode==WORK else 1.03)/maxf(1.,game.pos.distance_to(vp)))),35.,73.)
		game.eye.fov=lerpf(game.eye.fov,lens,1.-exp(-dt*9.))
	queue_redraw()

func _draw() -> void:
	if not game:return
	hit_zones.clear()
	if watching or game.traveling or game.chart.veil>0.01 or game.chart.help:return
	if mode==FREE and game.chart.hidden_hud:return
	if mode==BOOK:dim(.65)
	elif mode==CHOICE:dim(.54)
	elif mode==WORK:dim(.095)
	frame()
	match mode:
		FREE:
			if stage.in_market():draw_pier()
			elif in_port():draw_port()
		BOOK:draw_book()
		SPEAK,CINEMA:draw_speech()
		WORK:draw_work()
		CHOICE:draw_fork()
	if lost_save:draw_alert("这页还没存好。收起笺页后，按 F6 再试。")
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)

func draw_alert(msg:String) -> void:
	box(Rect2(361,25,558,40),Color("672b24f0"),GOLD,1.,6)
	center(Vector2(640,51),msg,17,IVORY)

func draw_port() -> void:
	var q:=Vector2(35,116)
	var i:int=game.neighbors.current
	var msg:="X  搭小渡   ·   M  寻味笺" if game.host_met else "X  查收一张船票   ·   M  寻味笺"
	if i>=0:msg="X  听%s的故事   ·   M  寻味笺"%locals[i].who
	elif game.firelights==255 and game.meals>0 and not game.seatings:msg="X  赴留火渡开席   ·   M  寻味笺"
	var w:=body.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+50.
	box(Rect2(q,Vector2(w,37)),Color("0b2830dd"),Color("bdac7369"),1.,4)
	lamp(q+Vector2(18,18),5.8,game.host_met>0)
	write_at(q+Vector2(35,24),msg,16,GOLD)
	if game.signatures>0 and i>=0:
		write_at(q+Vector2(6,61),"换班手印    %d / 14"%count(game.signatures),15,TEA,false,true)

func draw_pier() -> void:
	var who:int=stage.who_near()
	var at_table:bool=game.pos.distance_to(stage.CENTER+stage.TABLE)<4.75
	var dessert:int=stage.dessert_near()
	box(Rect2(32,27,335,122),Color("07212ad9"),Color("ccad744b"),1.,8)
	draw_line(Vector2(46,45),Vector2(46,130),GOLD,2.,true)
	write_at(Vector2(62,69),"留火渡",37,IVORY,true)
	write_at(Vector2(202,65),"八灶  %d / 8"%count(game.firelights),17,GOLD)
	write_at(Vector2(63,98),objective(),17,TEA)
	for j in 8:lamp(Vector2(70+25*j,120),6.,bool(game.firelights&(1<<j)))
	end_text(Vector2(348,131),game.SKY_CN[game.weather],15,FADE)
	if target>=0 and target!=who and not at_table:
		var d:Vector3=stage.actor_pos(target)-game.pos
		var nav:=Vector2(d.x,d.z).rotated(game.yaw).normalized()
		var ctr:=Vector2(1206,76)
		draw_circle(ctr,34,Color("11282dec"),true,-1,true)
		draw_arc(ctr,30,0,TAU,60,HAIRLINE,1.4,true)
		draw_colored_polygon(PackedVector2Array([ctr-nav.rotated(.61)*18,ctr+nav*20,ctr-nav.rotated(-.61)*18,ctr-nav*7]),TEA)
		var prompt:="%s  %d 米"%[cooks[target].who,roundi(d.length())]
		box(Rect2(1043,115,200,35),Color("0d2631de"))
		center(Vector2(1143,139),prompt,17,IVORY)
		var p:Vector3=stage.actor_pos(target)+Vector3.UP*2.05
		if not game.eye.is_position_behind(p):
			var pin:Vector2=(game.eye.unproject_position(p)-offset)/zoom
			if pin.x>50 and pin.x<1220 and pin.y>162 and pin.y<560:
				pin+=Vector2(0,-12.+sin(clock*2.6)*4.)
				diamond(pin,12.,INK);wire(pin,10.,GOLD,1.6);diamond(pin,4.,GOLD)
	if who>=0 or at_table or dessert>=0:
		var name_text:="看看席边的旧木凳" if who<0 else "%s  ·  %s"%[cooks[who].who,cooks[who].food]
		if who<0 and at_table and game.seatings and (game.logbook & 510)==510:name_text="碗票下的第九封回信"
		if dessert>=0 and who<0:name_text="街坊食案 · "+str(locals[dessert].who)+"的"+str(locals[dessert].food)
		var prompt:="X    "+name_text
		var width:=body.get_string_size(prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+88
		box(Rect2(640-width*.5,575,width,53),Color("0b242de8"),Color("e9cb8bc1"),1.,7)
		center(Vector2(640,609),prompt,21,GOLD)
	else:
		center(Vector2(640,626),"走近摊前，面向掌灶人按 X",18,IVORY,false,true)
	box(Rect2(32,650,1216,45),Color("06202ad9"))
	write_at(Vector2(54,679),"WASD 行走    左键转头    X 交谈    M 寻味笺    Tab 舆图    N 天气    F 回栈桥",17,IVORY)
	end_text(Vector2(1227,679),"F6 保存    F9 读档",16,TEA)
	if game.chart.pulse>.01 and not game.chart.toast.is_empty():
		center(Vector2(640,119),game.chart.toast,30,Color(GOLD,minf(1.,game.chart.pulse)),true,true)

# 同一张旧票，翻面看见两个人点的菜。页面也能用左方向键回翻。
func draw_reply() -> void:
	var paper:=Color("f5e3bd")
	var ink:=Color("534232")
	var tea:=Color("965626")
	var seal:=Color("ab3e2e")
	var rect:=Rect2(445,161,390,230)
	box(Rect2(451,169,390,230),Color("071b2375"),Color.TRANSPARENT,0.,3)
	box(rect,paper,Color("c9a265"),2.,3)
	box(rect.grow(-10.),Color.TRANSPARENT,Color("b17a4e"),1.,2)
	for j in 3:
		draw_line(Vector2(474,212+64*j),Vector2(806,212+64*j),Color("c5a87a7e"),1.,true)
	if page==1:
		center(Vector2(640,200),"灯穗港小渡     ·     碗票",18,ink)
		center(Vector2(640,254),"十三个来回　五十二文",27,ink,true)
		center(Vector2(640,309),"现付十二文　余款抵一班渡",19,ink)
		center(Vector2(635,366),"掌灯人　余晚",20,ink,true)
		box(Rect2(762,310,56,58),paper,seal,2.,2)
		center(Vector2(790,335),"船钱",21,seal,true)
		center(Vector2(790,358),"两清",21,seal,true)
	elif page==2:
		center(Vector2(640,203),"海图上撕下来的那一角",17,ink)
		center(Vector2(640,300),"先 吃",76,tea,true)
		center(Vector2(641,367),"掌灯人　留",20,ink,true)
	else:
		center(Vector2(640,200),"给你",25,ink,true)
		center(Vector2(640,254),"等你回来，咱们一起吃。",27,ink,true)
		center(Vector2(640,307),"想吃什么，劳驾写在下头。",19,ink)
		if page==3:
			draw_dashed_line(Vector2(572,362),Vector2(703,362),tea,1.6,5.,true,true)
		else:
			var moon:=Vector2(610,341)
			draw_arc(moon,25,.15,PI-.15,32,tea,3.6,true)
			draw_arc(moon+Vector2(0,-15),31,.65,PI-.65,32,tea,2.8,true)
			var tail:=PackedVector2Array([Vector2(646,342),Vector2(660,349),Vector2(684,335),Vector2(677,351),Vector2(685,367),Vector2(660,356),Vector2(645,362)])
			draw_polyline(tail,tea,3.2,true)
			for j in 3:draw_line(Vector2(661,352),Vector2(675,345+6*j),tea,1.4,true)

func draw_speech() -> void:
	if mode==SPEAK and next=="reply" and page>0:draw_reply()
	var rise:=14.*(cursor_prompt/.28)**2
	var o:=Vector2(145,470+rise)
	folio(Rect2(o,Vector2(990,216)),false)
	draw_line(o+Vector2(34,14),o+Vector2(34,57),GOLD,2.1,true)
	write_at(o+Vector2(52,50),face,32,GOLD,true)
	var name_width:=FONT.get_string_size(face,HORIZONTAL_ALIGNMENT_LEFT,-1,32).x
	write_at(o+Vector2(75+name_width,47),flavour,18,TEA)
	end_text(o+Vector2(948,49),title,19,IVORY)
	draw_line(o+Vector2(37,69),o+Vector2(951,69),HAIRLINE,1.,true)
	prose(o+Vector2(47,101),str(lines[page]),891,22,27,IVORY,3)
	for j in lines.size():
		var at:=o+Vector2(50+18*j,185)
		if j==page:diamond(at,5.,GOLD)
		else:wire(at,4.5,TEA)
	var label:="下一句" if page<lines.size()-1 else next_label
	if mode==SPEAK and next=="reply" and page<4:label=["翻开旧碗票","拆信","翻到背面","蘸茶回信"][page]
	if page==lines.size()-1 and next=="repeat" and mode==SPEAK:
		pill(Rect2(o+Vector2(474,165),Vector2(195,38)),"收好这句话","back")
	else:
		write_at(o+Vector2(152,191),"Esc  收起"+ ("     ←  回看" if page>0 and mode==SPEAK else ""),15,FADE)
	pill(Rect2(o+Vector2(693,165),Vector2(258,38)),"E    "+label,"next",-1,true)
	if mode==CINEMA:
		box(Rect2(50,30,322 if choice==1 else 217,98),Color("062531cf"),Color("edc5948c"),1.,7)
		write_at(Vector2(69,75),title,38,GOLD,true,true)
		write_at(Vector2(70,106),"归灯宴  ·  第%s夜"%("一" if choice==0 else "二"),18,IVORY,false,true)

func draw_work() -> void:
	var c:Dictionary=kit.rec
	var rect:=Rect2(673,59,491,602)
	folio(rect)
	write_at(Vector2(711,116),c.food,32,GOLD,true)
	end_text(Vector2(1129,113),game.neighbors.PLACES[talking] if from_town else c.home,16,TEA)
	write_at(Vector2(711,157),c.task,21,IVORY)
	prose(Vector2(711,188),c.hint,411,16,23,FADE,2)
	kit.draw(self,work_center)
	if kit.blink>0: center(Vector2(918,480),kit.hint,16,Color("ffa977"))
	else:center(Vector2(918,480),kit.control_text(),17,TEA)
	pill(Rect2(719,502,78,44),"←","left")
	pill(Rect2(810,502,204,44),"E   "+kit.verb(),"serve",-1,true)
	pill(Rect2(1027,502,78,44),"→","right")
	draw_line(Vector2(711,564),Vector2(1122,564),HAIRLINE,1.,true)
	prose(Vector2(711,591),c.craft,411,16,22,FADE,3)
	box(Rect2(39,621,593,71),Color("09242cee"),Color("82b9a978"),1.,7)
	write_at(Vector2(59,665),"跟%s学手艺"%c.who,22,GOLD,true)
	end_text(Vector2(341,663),"第 %d 步 / 共 %d 步"%[kit.step+1,c.answer.size()],16,IVORY)
	pill(Rect2(361,635,118,43),"H  看手艺","watch")
	pill(Rect2(492,635,122,43),"Esc  离开","back")

func draw_fork() -> void:
	folio(Rect2(109,155,1062,425))
	center(Vector2(640,229),"等最后一个人坐下",44,GOLD,true)
	center(Vector2(640,268),"八口灶已齐。今夜，掌灯人和掌灶人怎样一起吃饭？",19,IVORY)
	for j in 2:
		var at:=Vector2(166+487*j,306)
		var rect:=Rect2(at,Vector2(461,178))
		var hover:=hot(rect,"choice",j)
		box(rect,Color("205154") if j==choice or hover else Color("14343c"),GOLD if j==choice else HAIRLINE,2. if j==choice else 1.,6)
		lamp(at+Vector2(39,43),12.,j==choice)
		write_at(at+Vector2(68,54),["等第三声","把桌子抬上船"][j],30,IVORY,true)
		if game.seatings&(1<<j):end_text(at+Vector2(430,53),"已听过",15,TEA)
		prose(at+Vector2(31,101),["请游双替你守一刻钟。等岸上有人回了那一声，再和余晚分一碗热饭。","沿水路给还守在灯下的人送饭，带上整张桌子。先去栈桥，再到补帆铺。 "][j],390,18,27,IVORY,3)
	center(Vector2(640,534),"← → 选择     E 确认     Esc 稍后再定     两段夜话都可重访",17,TEA)

func mark_text(idx:int) -> String:
	match tab:
		0:
			var c:Dictionary=cooks[ORDER[idx]]
			return "%s   ·   %s"%[c.who,c.food]
		1:return "%s   ·   %s"%[locals[idx].who,locals[idx].food]
		2:return "%s   ·   %s"%[cooks[idx].port,game.trips[idx+1].stamp]
		_:return HEAD[idx]

func marked(idx:int) -> bool:
	match tab:
		0:return bool(game.host_met) if idx==0 else bool(game.firelights&(1<<(idx-1)))
		1:return bool(game.signatures&(1<<idx))
		2:return bool(game.logbook&(1<<(idx+1)))
		_:return [game.host_met>0,game.firelights!=0,bool(game.seatings&1),bool(game.seatings&2),bool(game.seatings and game.signatures==16383)][idx]

func draw_book() -> void:
	folio(Rect2(73,37,1134,647))
	write_at(Vector2(121,106),"留火渡",42,GOLD,true)
	write_at(Vector2(269,102),"寻味笺",22,TEA,true)
	for k in 4:
		var pos:=Vector2(428+k*167,74)
		var on:=hot(Rect2(pos-Vector2(5,7),Vector2(155,50)),"tab",k)
		center(pos+Vector2(72,26),TABS[k],20,GOLD if tab==k or on else FADE)
		if k==tab:
			draw_line(pos+Vector2(17,41),pos+Vector2(127,41),GOLD,2.,true)
			diamond(pos+Vector2(72,41),4,GOLD)
	pill(Rect2(1118,73,51,37),"×","back")
	draw_line(Vector2(110,134),Vector2(1169,134),HAIRLINE,1.,true)
	var row:=30. if tab==1 else 45.
	for j in tab_len():
		var y:=156.+j*row
		var rect:=Rect2(117,y,349,row-2)
		var active:=hot(rect,"select",j)
		if j==selected or active:
			box(rect,Color("1e5253") if j==selected else Color("183e43"),Color.TRANSPARENT,0.,3)
			draw_line(Vector2(117,y),Vector2(117,y+row-2),GOLD if j==selected else TEA,2.1,true)
		var v:=Vector2(139,y+row*.5-1)
		if marked(j):diamond(v,5.,GOLD)
		else:wire(v,5.,TEA)
		write_at(v+Vector2(18,6),mark_text(j),17,GOLD if selected==j else IVORY)
		if tab==0 and j>0 and game.logbook&(1<<j):end_text(v+Vector2(301,6),"信",16,TEA,true)
	draw_line(Vector2(493,158),Vector2(493,566),HAIRLINE,1.,true)
	var record:Dictionary
	var caption:String
	var where:String
	var quote:String
	var explanation:String
	var button:="E  寻访"
	var part:String
	match tab:
		0:
			record=cooks[ORDER[selected]]
			caption=record.food
			where=record.home
			part=record.who+"   ·   "+record.title
			quote=record.win if marked(selected) else record.line
			explanation=record.craft
			if stage.in_market():button="E  指向"+str(record.who) if game.host_met else "E  先去找余晚"
			else:button="E  搭小渡赴约"
		1:
			record=locals[selected]
			caption=record.food
			where=game.neighbors.PLACES[selected]
			part=record.who+"   ·   "+record.title
			quote=record.reply if marked(selected) else record.line
			explanation=record.craft if marked(selected) else "在灯穗港找到这位街坊，面对面按 X 听故事，跟着做一份"+str(record.food)+"，收下换班手印。"
			button="E  回港寻访" if stage.in_market() else "E  寻访"+str(record.who)
		2:
			record=cooks[selected]
			caption=record.port
			where=game.trips[selected+1].stamp
			part=record.sender if marked(selected) else record.who+"   ·   "+record.food
			quote=record.letter if marked(selected) else "这封家书还在海上。真正驾船到达%s，在终点按 E 拓下航印，才能拆封。"%record.port
			explanation="栈桥按 F 登船，G 择线，T 领航，K 调航时。见信鲤后等船停稳，按 E 拓印。八信齐、开过席，去长桌读第九封。"
			button="E  选定这条航线"
		_:
			caption=HEAD[selected]
			where="归灯宴  ·  第 %d 席"%maxi(1,game.meals)
			part=["红纸船票","余晚的来历","一刻换班","把桌子抬上船","十四个手印"][selected]
			quote=SCENES[selected] if marked(selected) or selected==0 else ["","与余晚见面后，试着点亮第一口灶。","做齐八道菜，点亮归灯，回余晚身边选择等第三声。","做齐八道菜，点亮归灯，回余晚身边选择把桌子抬上船。","收好十四个换班手印，再跟余晚共吃一顿。 "][selected]
			explanation="先按 X 接船票，见余晚。到两排摊前学八道手艺。回港照旧接鱼、送汤、点灯。跟余晚决定谁来接班，回访可以改选另一夜。"
			button="E  回到渡口" if stage.in_market() else "E  收起笺页"
			if selected in [2,3] and marked(selected) and stage.in_market() and stage.who_near()==8:button="E  再听这一夜"
	if tab==2:
		pill(Rect2(910,232,232,39),"C  回到家书" if origins else "C  故乡的风物","origin")
		if origins:
			caption=record.topic
			where=record.home
			part=record.who+"   ·   "+record.food
			quote=record.field
			explanation=record.clue
	if tab in [0,1]:
		pill(Rect2(910,232,232,39),"C  再听眼前的事" if origins else "C  初来人间那一天","origin")
		if origins:
			part=record.who+"   ·   初来人间那一天"
			quote=record.origin
	write_at(Vector2(535,218),caption,38,GOLD,true)
	end_text(Vector2(1142,214),where,17,FADE)
	write_at(Vector2(536,262),part,19,TEA)
	rolling_wave(532,284,603,HAIRLINE)
	prose(Vector2(536,328),quote,595,21,30,IVORY,4)
	var label:String="手艺小记" if tab==0 else ["","街坊手艺","随船路线","这一夜怎么走"][tab]
	if tab==2 and origins:label="回渡口再找找"
	write_at(Vector2(536,452),label,20,TEA,true)
	prose(Vector2(537,483),explanation,584,17,26,FADE,4)
	if blip>0:
		box(Rect2(520,520,627,49),Color("62402b"))
		center(Vector2(833,551),hand_hint,17,IVORY)
	draw_line(Vector2(111,590),Vector2(1167,590),HAIRLINE,1.,true)
	write_at(Vector2(119,619),"八灶  %d/8     手印  %d/14     家书  %d/8     夜话  %d/2"%[count(game.firelights),count(game.signatures),count((game.logbook>>1)&255),count(game.seatings)],17,GOLD)
	write_at(Vector2(119,649),"← → 换页     ↑ ↓ 翻阅     M / Esc 收起",16,FADE)
	if in_port():pill(Rect2(688,608,205,45),"F  回到栈桥" if stage.in_market() else "F  搭小渡","ferry")
	pill(Rect2(911,608,244,45),button,"book",-1,true)
