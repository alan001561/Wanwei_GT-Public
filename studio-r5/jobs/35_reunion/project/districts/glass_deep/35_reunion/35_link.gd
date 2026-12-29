extends Node

## 挂在演示层独立的网络子树内。不得替换宿主默认 MultiplayerAPI。
const Feast=preload("35_banquet.gd")
const DEFAULT_PORT=35335
signal changed
signal feedback(action: String, receipt: Dictionary)
signal notice(message: String)
signal joined(who: String)
signal departed(who: String)
signal pose_changed(who: String, feet: Vector3, yaw: float)
signal offline
signal recovered(outcome: Dictionary)
var ledger
var api: SceneMultiplayer
var wire: ENetMultiplayerPeer
var hosting:=false
var identity: String=""
var resume_key: String=""
var pending: int=0
var roster: Dictionary={}
var keys: Dictionary={}
var released: Dictionary={}
var poses: Dictionary={}
var allowed: Callable
var ground: Callable
var seen_at: Dictionary={}
var registered:=false
var last_issue: String=""
var origin:=Vector3(8192,-228,8192)
var timer_by_peer: Dictionary={}
var journal: Dictionary={}
var recovery: Dictionary={}
var last_identity: String=""
var previous_ticket: String=""
var endpoint: String=""
var generation:=0
var departing:=false
var connect_started:=0
var pose_to_send: Array=[]
var last_answer: Dictionary={}

static func private_ip(ip: String) -> bool:
	if not ip.is_valid_ip_address() or ip.contains(":"):return false
	var s=ip.split(".")
	if s.size()!=4:return false
	for label in s:
		if str(label.to_int())!=label:return false
	if ip=="127.0.0.1":return true
	if s[3]=="255" or s[3]=="0":return false
	return s[0]=="10" or (s[0]=="192" and s[1]=="168") or (s[0]=="172" and int(s[1])>=16 and int(s[1])<=31)

func _open(bank) -> void:
	generation+=1
	connect_started=Time.get_ticks_msec()
	departing=false
	ledger=bank
	api=SceneMultiplayer.new()
	api.allow_object_decoding=false
	api.server_relay=false
	get_tree().set_multiplayer(api,get_parent().get_path())
	registered=true
	api.peer_connected.connect(_on_entry)
	api.peer_disconnected.connect(_on_exit)
	api.connected_to_server.connect(_client_ready)
	api.server_disconnected.connect(_lost)
	api.connection_failed.connect(_failed)
	api.multiplayer_peer=wire
	pending=0
	set_process(true)

func host(bank,bind_address: String="127.0.0.1",port: int=DEFAULT_PORT) -> Error:
	if not private_ip(bind_address) or port<=1023 or port>65535:return ERR_INVALID_PARAMETER
	if registered:return ERR_ALREADY_IN_USE
	wire=ENetMultiplayerPeer.new()
	wire.set_bind_ip(bind_address)
	var err:=wire.create_server(port,3,3)
	if err!=OK:
		wire=null
		return err
	hosting=true
	identity=Feast.HOST
	last_issue=""
	roster[1]=identity
	poses[identity]=[origin,0.0]
	_open(bank)
	notice.emit("席间已开　"+bind_address+"　"+str(port))
	return OK

func enter(bank,address: String="127.0.0.1",port: int=DEFAULT_PORT,key: String="") -> Error:
	if not private_ip(address) or port<=1023 or port>65535:return ERR_INVALID_PARAMETER
	if registered:return ERR_ALREADY_IN_USE
	var target:=address+":"+str(port)
	if resume_key!="" and endpoint!="" and target!=endpoint:return ERR_INVALID_PARAMETER
	wire=ENetMultiplayerPeer.new()
	var err:=wire.create_client(address,port,3)
	if err!=OK:
		wire=null
		return err
	if key!="":resume_key=key
	endpoint=target
	hosting=false
	identity=""
	_open(bank)
	return OK

func _client_ready() -> void:
	_arrive.rpc_id(1,resume_key)

func _on_entry(id: int) -> void:
	if not hosting:return
	var enet:=wire.get_peer(id)
	if enet==null or not private_ip(enet.get_remote_address()):
		wire.disconnect_peer(id)
		return
	timer_by_peer[id]=Time.get_ticks_msec()

func _process(_delta: float) -> void:
	if registered and not hosting and identity=="" and Time.get_ticks_msec()-connect_started>10000:
		_failed()
		return
	if hosting and registered and wire!=null:
		for id in timer_by_peer.keys():
			if Time.get_ticks_msec()-int(timer_by_peer[id])>8000:
				timer_by_peer.erase(id)
				wire.disconnect_peer(id)

func _on_exit(id: int) -> void:
	if not hosting:return
	timer_by_peer.erase(id)
	if not roster.has(id):return
	var who: String=roster[id]
	roster.erase(id)
	ledger.leave(who)
	seen_at.erase(who)
	departed.emit(who)
	_push()

func _failed() -> void:
	if not registered:return
	last_issue="尚未连到东家，可重试或独行"
	notice.emit(last_issue)
	_finish_closed.call_deferred(generation)

func _lost() -> void:
	if not registered:return
	last_issue="已离席，座位已释放" if departing else "灯信中断，保留席签，可重连"
	if identity=="" and resume_key!="":last_issue="席签尚未获准回席，请确认原连接已断开"
	notice.emit(last_issue)
	_finish_closed.call_deferred(generation)

func _finish_closed(round_id: int) -> void:
	if generation==round_id:_halt()

func forget_room() -> void:
	if registered:return
	resume_key=""
	endpoint=""
	last_identity=""
	previous_ticket=""
	journal.clear()
	recovery.clear()
	last_answer.clear()

func _halt() -> void:
	if not registered:return
	set_process(false)
	registered=false
	if hosting:
		for who in roster.values():
			if who!=Feast.HOST:ledger.leave(who)
	elif identity!="":
		last_identity=identity
		previous_ticket=ledger.ticket_for(identity)
	if wire:wire.close()
	if api:api.multiplayer_peer=null
	if is_inside_tree():get_tree().set_multiplayer(null,get_parent().get_path())
	api=null
	wire=null
	hosting=false
	identity=""
	pending=0
	roster.clear()
	timer_by_peer.clear()
	seen_at.clear()
	poses.clear()
	pose_to_send.clear()
	keys.clear()
	released.clear()
	offline.emit()

func stop() -> void:
	_halt()

func _exit_tree() -> void:
	_halt()

@rpc("any_peer","call_remote","reliable",0)
func _arrive(key: String) -> void:
	if not hosting or not registered:return
	var peer:=multiplayer.get_remote_sender_id()
	if peer<=1 or roster.has(peer) or not timer_by_peer.has(peer):return
	var who: String=""
	var fresh:=key==""
	if key!="" and key.length()==48:
		who=keys.get(key,"")
		if who in roster.values():who=""
	elif key=="":
		for k in range(1,4):
			var name_id: String=Feast.GUESTS[k]
			if name_id not in roster.values() and name_id not in keys.values():
				who=name_id
				break
		# 三个席签均发出后，只有明确离席者可以让出昵称。临时掉线始终保留。
		if who=="" and not released.is_empty():who=released.keys()[0]
	if who=="":
		wire.disconnect_peer(peer)
		return
	if fresh:
		if not ledger.join_new(who):
			wire.disconnect_peer(peer)
			return
		var former: Variant=keys.find_key(who)
		if former!=null:keys.erase(former)
		poses.erase(who)
		key=Crypto.new().generate_random_bytes(24).hex_encode()
		keys[key]=who
	else:ledger.join(who)
	released.erase(who)
	timer_by_peer.erase(peer)
	roster[peer]=who
	if not poses.has(who):poses[who]=[origin,0.0]
	seen_at[who]=Time.get_ticks_msec()
	_admitted.rpc_id(peer,who,key,ledger.snapshot(),poses)
	joined.emit(who)
	_push()

@rpc("authority","call_remote","reliable",0)
func _admitted(who: String,key: String,room: Dictionary,positions: Dictionary) -> void:
	if hosting or not registered or identity!="" or not room.get("players",{}).has(who):return
	if (resume_key!="" and (key!=resume_key or (last_identity!="" and last_identity!=who))) or not positions.has(who):
		_failed()
		return
	if ledger.restore(room,false)!="":
		_failed()
		return
	var returning:=last_identity!="" and who==last_identity
	identity=who
	resume_key=key
	poses=positions
	pose_to_send=poses[who].duplicate()
	last_issue=""
	recovery.clear()
	if returning:_reconcile()
	joined.emit(who)
	changed.emit()
	if returning:
		recovered.emit(recovery.duplicate(true))
		notice.emit(recovery.text)
	else:notice.emit(Feast.display(who)+"到了，四季皆可入席")

## 重连只读房主最新回执，不自动重发不确定的交易。
func _reconcile() -> void:
	var last: Dictionary=ledger.data.requests[identity]
	var seat: int=ledger.data.chairs.find(identity)
	var text: String=Feast.display(identity)+"回来了　"+("仍是第 "+str(seat+1)+" 席" if seat>=0 else "尚未留座")
	var status: String="synced"
	var action: String=""
	var seq:=0
	if not journal.is_empty():
		seq=journal.sequence
		action=journal.action
		if last.sequence<seq:
			status="uncommitted"
			text+="\n东家未收这笔，请核对食盒后再动手"
		elif last.sequence==seq and Feast.same_request(last,action,journal.choice):
			var outcome: Dictionary=last.response
			status="committed" if outcome.ok else "refused"
			if outcome.ok and action in ["offer","confirm"]:
				var ticket: String=outcome.get("ticket",journal.choice)
				var arrived: String=ledger.delivery_text(identity,ticket)
				if arrived!="":text+="\n"+arrived
				else:
					status="cancelled"
					text+="\n赠笺已撤回，菜仍在原食盒"
			else:text+="\n"+outcome.text
		else:
			status="superseded"
			text+="\n宴簿已更新，请以桌面和食盒为准"
	elif previous_ticket!="" and ledger.ticket_for(identity)=="":
		var arrived: String=ledger.delivery_text(identity,previous_ticket)
		status="committed" if arrived!="" else "cancelled"
		text+="\n"+(arrived if arrived!="" else "赠笺已撤回，菜仍在原食盒")
	recovery={"status":status,"text":text,"action":action,"sequence":seq,"seat":seat}
	journal.clear()
	last_answer.clear()
	previous_ticket=""

func _push() -> void:
	if not hosting:return
	var state: Dictionary=ledger.snapshot()
	for peer in roster:
		if peer!=1:_receive.rpc_id(peer,state)
	changed.emit()

@rpc("authority","call_remote","reliable",0)
func _receive(room: Dictionary) -> void:
	if hosting or identity=="":return
	if room.get("revision",-1)<ledger.data.revision:return
	var before: Dictionary=ledger.data.players
	if ledger.restore(room,false)!="":return
	for who in ledger.data.players:
		if before.has(who) and before[who].online and not ledger.data.players[who].online:
			departed.emit(who)
		if who!=identity and ledger.data.players[who].online and (not before.has(who) or not before[who].online):
			joined.emit(who)
	changed.emit()

func request(cmd: String,args: Dictionary={},sequence: int=-1) -> bool:
	if not registered or identity=="" or departing or cmd.length()>32 or args.size()>5:return false
	var value:=Feast.choice(cmd,args)
	if pending!=0 and (sequence!=pending or journal.get("action")!=cmd or journal.get("choice")!=value):return false
	if sequence<0:sequence=ledger.next(identity)
	if hosting:
		_authorize(1,cmd,args,sequence)
	else:
		if sequence<=0:return false
		pending=sequence
		journal={"sequence":sequence,"action":cmd,"choice":value}
		if rpc_id(1,"_submit",cmd,args,sequence,pose_to_send)!=OK:
			journal.clear()
			pending=0
			return false
	return true

@rpc("any_peer","call_remote","reliable",0)
func _submit(cmd: String,args: Dictionary,sequence: int,feet: Array) -> void:
	if not hosting:return
	var peer:=multiplayer.get_remote_sender_id()
	if not roster.has(peer) or cmd.length()>32 or args.size()>5:return
	if feet.size()==2 and typeof(feet[0])==TYPE_VECTOR3 and typeof(feet[1])==TYPE_FLOAT:
		_accept_walk(peer,feet[0],feet[1])
	_authorize(peer,cmd,args,sequence)

func _authorize(peer: int,cmd: String,args: Dictionary,sequence: int) -> void:
	var who: String=roster[peer]
	var reach:=true
	if allowed.is_valid():reach=allowed.call(who,cmd,poses[who][0])
	var res: Dictionary=ledger.apply(who,sequence,cmd,args,reach)
	if not res.has("replay") and not res.has("conflict"):_push()
	if peer==1:feedback.emit(cmd,res)
	elif registered and roster.has(peer):_answer.rpc_id(peer,cmd,res)

@rpc("authority","call_remote","reliable",0)
func _answer(cmd: String,res: Dictionary) -> void:
	if hosting or not registered or identity=="" or res.get("action")!=cmd:return
	if pending==0:
		if res.get("replay",false) and res.get("sequence",0)==last_answer.get("sequence",-1) and last_answer.get("action")==cmd:
			feedback.emit(cmd,res)
		return
	if res.get("sequence",-1)!=pending or journal.get("action")!=cmd:return
	pending=0
	last_answer=journal.duplicate()
	journal.clear()
	feedback.emit(cmd,res)

func publish_pose(p: Vector3,yaw: float) -> void:
	if not registered or identity=="" or not p.is_finite() or not is_finite(yaw):return
	if hosting:
		poses[identity]=[p,yaw]
		_broadcast_pose(identity,p,yaw)
	else:
		pose_to_send=[p,yaw]
		_walk.rpc_id(1,p,yaw)

@rpc("any_peer","call_remote","unreliable_ordered",1)
func _walk(p: Vector3,yaw: float) -> void:
	if not hosting or not p.is_finite() or not is_finite(yaw):return
	var id:=multiplayer.get_remote_sender_id()
	_accept_walk(id,p,yaw)

func _accept_walk(id: int,p: Vector3,yaw: float) -> void:
	if not p.is_finite() or not is_finite(yaw):return
	if not roster.has(id):return
	var who: String=roster[id]
	var dt:=minf(3.0,(Time.get_ticks_msec()-int(seen_at[who]))*.001)
	if p.distance_to(poses[who][0])>maxf(1.65,dt*13.0+.55):return
	if ground.is_valid() and not ground.call(p):return
	seen_at[who]=Time.get_ticks_msec()
	poses[who]=[p,wrapf(yaw,-PI,PI)]
	pose_changed.emit(who,p,yaw)
	_broadcast_pose(who,p,yaw)

func _broadcast_pose(who: String,p: Vector3,yaw: float) -> void:
	for peer in roster:
		if peer!=1 and roster[peer]!=who:
			_presence.rpc_id(peer,who,p,yaw)

@rpc("authority","call_remote","unreliable_ordered",1)
func _presence(who: String,p: Vector3,yaw: float) -> void:
	if identity=="" or who==identity:return
	poses[who]=[p,yaw]
	pose_changed.emit(who,p,yaw)

func depart() -> void:
	if not registered or departing:return
	if not hosting and identity!="":
		departing=true
		_farewell.rpc_id(1)
	else:stop()

@rpc("any_peer","call_remote","reliable",0)
func _farewell() -> void:
	if not hosting:return
	var id:=multiplayer.get_remote_sender_id()
	if not roster.has(id):return
	var who: String=roster[id]
	ledger.leave(who,true)
	released[who]=true
	roster.erase(id)
	seen_at.erase(who)
	departed.emit(who)
	_push()
	wire.disconnect_peer(id)
