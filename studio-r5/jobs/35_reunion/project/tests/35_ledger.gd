extends SceneTree

const Feast=preload("res://districts/glass_deep/35_reunion/35_banquet.gd")
var table=Feast.new()
var errors=[]
var total:=0

func test(b: bool,desc: String) -> void:
	total+=1
	if not b:
		errors.append(desc)
		printerr("错　",desc)

func move_as(id: int,cmd: String,args: Dictionary={},expected:=true) -> Dictionary:
	var who=Feast.GUESTS[id]
	var seq=table.next(who)
	var r=table.apply(who,seq,cmd,args)
	test(r.ok==expected,str(id)+" "+cmd+" "+r.text)
	test(Feast.validate(table.data)=="","账本 "+cmd+" "+Feast.validate(table.data))
	var ref=table.snapshot()
	var second=table.apply(who,seq,cmd,args)
	test(second.has("replay") and second.ok==r.ok and table.data==ref,"重放 "+cmd)
	return r

func _initialize() -> void:
	for m in 3:
		for cmd in ["pick","rice","spring","malt"]:move_as(0,cmd)
		move_as(0,"lay",{"index":m})
		move_as(0,"seat",{"index":0})
		move_as(0,"letter",{},false)
		for j in 3:
			var d={"index":m*3+j}
			move_as(0,"cook",d)
			move_as(0,"serve",d)
			move_as(0,"serve",d,false)
		move_as(0,"letter")
		move_as(0,"ring")
		var copy=Feast.new()
		test(copy.restore(JSON.parse_string(JSON.stringify(table.snapshot())))=="","整席存取")
		test(copy.data==table.data,"回读保持")
		move_as(0,"clear")
	test(table.data.completed==[1,1,1] and table.data.ending,"三席尾声")
	for i in range(1,4):table.join(Feast.GUESTS[i])
	test(not table.join("invalid"),"拒绝第五人")
	move_as(0,"lay",{"index":0})
	move_as(1,"seat",{"index":2})
	move_as(2,"seat",{"index":2},false)
	move_as(0,"cook",{"index":0})
	var gift=move_as(0,"offer",{"index":0,"to":Feast.GUESTS[1]})
	move_as(0,"serve",{"index":0},false)
	move_as(2,"confirm",gift,false)
	move_as(1,"confirm",gift)
	move_as(1,"confirm",gift,false)
	move_as(0,"confirm",gift)
	move_as(0,"confirm",gift,false)
	move_as(1,"serve",{"index":0})
	move_as(0,"cook",{"index":1})
	gift=move_as(0,"offer",{"index":1,"to":Feast.GUESTS[1]})
	move_as(0,"confirm",gift)
	table.leave(Feast.GUESTS[1])
	test(table.data.deals.is_empty() and table.available(Feast.HOST,1)==1,"断线退还预留")
	table.join(Feast.GUESTS[1])
	test(table.data.chairs[2]==Feast.GUESTS[1],"保留原座")
	move_as(1,"confirm",gift,false)
	gift=move_as(0,"offer",{"index":1,"to":Feast.GUESTS[1]})
	move_as(1,"cancel",gift)
	move_as(0,"serve",{"index":1})
	for key in Feast.KEYS:
		var tmp=table.snapshot()
		tmp.erase(key)
		test(table.restore(tmp)==key,"字段定位 "+key)
	var before=table.snapshot()
	var fake=table.snapshot()
	fake.players[Feast.HOST].dishes[4]=58
	test(table.restore(fake)=="made[4]" and table.data==before,"篡改餐盒回退")
	print("35 宴簿　断言 ",total,"　错误 ",errors.size(),"　完席 ",table.data.completed,"　累计制作 ",table.data.made,"　累计落席 ",table.data.served)
	quit(0 if errors.is_empty() else 1)
