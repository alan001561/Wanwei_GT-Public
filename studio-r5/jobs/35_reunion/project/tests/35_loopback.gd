extends SceneTree

const Feast=preload("res://districts/glass_deep/35_reunion/35_banquet.gd")
const Link=preload("res://districts/glass_deep/35_reunion/35_link.gd")
var peers: Array=[]
var banks: Array=[]
var reports: Array=[[],[],[],[]]
var errors: Array=[]
var tests:=0
var port:=0
var failed:=false

func _initialize() -> void:
	run.call_deferred()

func check(expr: bool,note: String) -> void:
	tests+=1
	if not expr:
		errors.append(note)
		printerr("四端失败　",note)

func record(cmd: String,res: Dictionary,i: int) -> void:
	reports[i].append([cmd,res])

func wait_until(cond: Callable,label: String,timeout:=4000) -> bool:
	var start:=Time.get_ticks_msec()
	while not cond.call() and Time.get_ticks_msec()-start<timeout:
		await process_frame
	var ok: bool=cond.call()
	check(ok,label)
	if not ok:failed=true
	return ok

func finish() -> void:
	for index in [3,2,1,0]:
		peers[index].stop()
		peers[index].get_parent().queue_free()
	await process_frame
	var packets:=0
	for r in reports:packets+=r.size()
	print("35 ENet 回环　断言 ",tests,"　错误 ",errors.size(),"　四端收到回执 ",packets,"　守恒 ",Feast.audit(banks[0].data)=="")
	quit(0 if errors.is_empty() else 1)

func converge() -> bool:
	for bank in banks:
		if bank.data!=banks[0].data:return false
	return true

func act(i: int,cmd: String,payload: Dictionary={},expected:=true) -> Dictionary:
	if failed:return {}
	var want: int=reports[i].size()+1
	check(peers[i].request(cmd,payload),"可发送 "+cmd)
	if not await wait_until(func():return reports[i].size()>=want,"收回执 "+cmd):return {}
	var receipt: Dictionary=reports[i][-1][1]
	check(receipt.ok==expected,"回执不符 "+cmd+" "+receipt.text)
	check(Feast.validate(banks[0].data)=="","账本 "+cmd)
	return receipt

func run() -> void:
	print("35 仅回环，四个独立 SceneMultiplayer、四份宴簿、四个 ENetMultiplayerPeer")
	for i in 4:
		var container:=Node.new()
		container.name="Room"+str(i)
		root.add_child(container)
		var link=Link.new()
		link.name="35_Link"
		container.add_child(link)
		link.feedback.connect(record.bind(i))
		peers.append(link)
		banks.append(Feast.new())
	check(not Link.private_ip("0.0.0.0") and not Link.private_ip("8.8.8.8") and not Link.private_ip("host.invalid"),"拒绝公网与通配")
	for p in range(36535,36545):
		if peers[0].host(banks[0],"127.0.0.1",p)==OK:
			port=p
			break
	check(port>0,"绑定回环")
	if port==0:
		await finish()
		return
	for i in range(1,4):
		check(peers[i].enter(banks[i],"127.0.0.1",port)==OK,"创建端 "+str(i))
		if not await wait_until(func():return peers[i].identity!="","入房 "+str(i)):
			print("入房状态 ",peers[i].last_issue,"　房主 ",peers[0].roster.size())
			await finish()
			return
	await wait_until(converge,"初次四端收敛")
	print("四人入席　在线 ",peers[0].roster.size(),"　传输 UDP　端口 ",port)
	await act(0,"lay",{"index":0})
	var a: int=reports[1].size()
	var b: int=reports[2].size()
	peers[1].request("seat",{"index":1})
	peers[2].request("seat",{"index":1})
	if not await wait_until(func():return reports[1].size()>a and reports[2].size()>b,"同帧抢座"):
		await finish()
		return
	var first: bool=reports[1][-1][1].ok
	check(first!=reports[2][-1][1].ok,"抢座恰好一人成功")
	var winner:=1 if first else 2
	var other:=3-winner
	await act(other,"seat",{"index":2})
	await act(3,"seat",{"index":3})
	await act(0,"seat",{"index":0})
	check(not banks[0].data.chairs.has(""),"四席无重")
	print("同帧抢座　胜者 ",Feast.display(peers[winner].identity),"　席签 ",banks[0].data.chairs)
	await act(1,"pick")
	await act(1,"rice")
	a=reports[1].size()
	var sq: int=banks[1].next(peers[1].identity)
	peers[1].request("cook",{"index":0},sq)
	peers[1].request("cook",{"index":0},sq)
	if not await wait_until(func():return reports[1].size()==a+2,"两次回执"):
		await finish()
		return
	check(banks[0].data.made[0]==1 and reports[1][-1][1].get("replay",false),"重复制作一次生效")
	var offer: Dictionary=await act(1,"offer",{"index":0,"to":peers[2].identity})
	var reply: Dictionary={"ticket":offer.get("ticket","")}
	await act(3,"confirm",reply,false)
	await act(1,"confirm",reply)
	await act(1,"serve",{"index":0},false)
	check(banks[0].available(peers[2].identity,0)==0,"只签一方不转移")
	await act(2,"confirm",reply)
	await act(2,"confirm",reply,false)
	await act(2,"serve",{"index":0})
	await act(3,"pick")
	await act(3,"rice")
	await act(3,"cook",{"index":1})
	await act(3,"serve",{"index":1})
	await act(winner,"pick")
	await act(winner,"rice")
	await act(winner,"cook",{"index":2})
	offer=await act(winner,"offer",{"index":2,"to":peers[3].identity})
	reply={"ticket":offer.get("ticket","")}
	await act(3,"confirm",reply)
	print("重复请求与互赠　制作 ",banks[0].data.made,"　落席 ",banks[0].data.served,"　待赠 ",banks[0].data.deals.size())
	var old_id: String=peers[winner].identity
	var old_peer: int=peers[winner].wire.get_unique_id()
	peers[winner].stop()
	if not await wait_until(func():return not banks[0].data.players[old_id].online,"临时断开",6500):
		await finish()
		return
	check(banks[0].data.chairs[1]==old_id and banks[0].data.deals.is_empty() and banks[0].available(old_id,2)==1,"断线留座撤赠")
	await act(other,"seat",{"index":1},false)
	check(peers[winner].enter(banks[winner],"127.0.0.1",port)==OK,"重连端")
	if not await wait_until(func():return peers[winner].identity==old_id,"重连持原签"):
		await finish()
		return
	check(peers[winner].wire.get_unique_id()!=old_peer,"重连换临时网络号")
	await act(winner,"confirm",reply,false)
	await act(winner,"serve",{"index":2})
	await act(0,"letter")
	await act(0,"ring")
	var who: String=peers[3].identity
	peers[3].depart()
	if not await wait_until(func():return not banks[0].data.players[who].online and not peers[3].registered,"主动离开"):
		await finish()
		return
	check(who not in banks[0].data.chairs,"离开主动放席")
	check(peers[3].enter(banks[3],"127.0.0.1",port)==OK,"再次来访")
	if not await wait_until(func():return peers[3].identity==who,"原人再入"):
		await finish()
		return
	await act(3,"seat",{"index":3})
	await wait_until(converge,"终局四端收敛")
	check(banks[0].data.ending and banks[0].data.completed==[1,0,0],"合办终章")
	var target:=Vector3(8192.5,-228,8192)
	peers[3].publish_pose(target,.32)
	await wait_until(func():return peers[2].poses.has(who) and peers[2].poses[who][0]==target,"位姿转发")
	peers[0].allowed=func(_id,_cmd,feet):return feet.distance_to(Vector3(8130,-228,8120))<2.5
	await act(3,"pick",{},false)
	await wait_until(converge,"越距拒绝同步")
	print("留座重连、放席再入、协作上菜与尾声　完席 ",banks[0].data.completed,"　四端一致 ",converge())
	await finish()
