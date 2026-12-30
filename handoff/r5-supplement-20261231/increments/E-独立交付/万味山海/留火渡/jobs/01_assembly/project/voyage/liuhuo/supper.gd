extends RefCounted
## 用实时场景拍两种收尾。只移动这一小段里的演员和道具，玩家、真船与航印始终保留。
var game
var pier
var setpiece:Node3D
var boat:Node3D
var host:Node3D
var flood:OmniLight3D
var chapter:=0
var ending:=0
var elapsed:=0.
var was_weather:=0
var was_camera:Transform3D
var tapper:AudioStreamPlayer
var home:Vector3
var bench:Vector3
var afloat:Vector3
var passenger:Node3D

func start(scene,choice:int) -> void:
	game=scene
	pier=scene.market
	ending=choice
	was_weather=game.weather
	was_camera=game.eye.global_transform
	if game.weather_tween:game.weather_tween.kill()
	game.chart.mist=0.
	home=pier.CENTER
	bench=home+pier.TABLE
	setpiece=Node3D.new()
	setpiece.name="SupperFilm"
	game.add_child(setpiece)
	boat=pier.make_ferry(setpiece,choice==0)
	if choice==1:
		pier._piece("Banquet",Vector3(0,0,.66),0.,boat)
		for i in 9:
			var spot:Vector3=pier.dishes[i].position-pier.TABLE+Vector3(0,0,.66)
			pier._piece("Food%d"%i,spot,pier.dishes[i].rotation.y,boat)
		var lamp:=OmniLight3D.new()
		lamp.position=Vector3(0,2.25,.98)
		lamp.omni_range=5.44
		lamp.light_color=Color("ffbe77")
		lamp.light_energy=3.11
		boat.add_child(lamp)
		passenger=actor(0)
		passenger.reparent(boat,false)
		passenger.position=Vector3(-.64,0,-2.69)
		passenger.rotation.y=.15
	host=actor(8)
	flood=OmniLight3D.new()
	flood.light_color=Color("ffe4b7")
	flood.light_energy=.89
	flood.omni_range=4.47
	flood.light_specular=.23
	setpiece.add_child(flood)
	tapper=AudioStreamPlayer.new()
	tapper.bus=&"SFX"
	tapper.stream=preload("res://voyage/liuhuo/answer.wav")
	tapper.volume_db=-4.3
	setpiece.add_child(tapper)
	change(0)

func actor(i:int) -> Node3D:
	var pack:PackedScene=load(pier.model_path(i))
	var npc:=pack.instantiate() as Node3D
	setpiece.add_child(npc)
	var player:=npc.get_node("AnimationPlayer") as AnimationPlayer
	player.get_animation("idle").loop_mode=Animation.LOOP_LINEAR
	player.play("idle")
	player.seek(.73,true)
	return npc

func pose(npc:Node3D,action:String) -> void:
	var player:=npc.get_node("AnimationPlayer") as AnimationPlayer
	player.clear_queue()
	player.play(action,.15)
	if action!="idle":player.queue("idle")

func change(page:int) -> void:
	chapter=page
	elapsed=0.
	var dawn:=ending==0 and chapter==2
	var sail:=dawn or (ending==1 and chapter<3)
	var supper:=ending==0 and chapter==1
	var day:=3 if dawn else 2
	if game.weather!=day:game._apply_sky(day)
	# 余晚的渡口本体与近景分开，镜头回渡口时仍由原载入器接管。
	if pier.people.has(8):pier.people[8].node.hide()
	pier.shuttle.visible=not sail
	boat.visible=sail
	host.visible=chapter<3
	if sail:
		if host.get_parent()!=boat:host.reparent(boat,false)
		host.position=Vector3(1.178,0,-3.771) if dawn else Vector3(.713,0,-2.96)
		host.rotation.y=PI/2 if dawn else .23
		pose(host,"greet" if dawn or page==1 else "idle")
		if passenger:pose(passenger,"greet" if page==0 else "idle")
		afloat=home+pier.BERTH
		if page==2 and not dawn:afloat+=Vector3(12.8,0,4.77)
		if page==1:afloat+=Vector3(5.03,0,3.93)
	elif supper:
		host.position=bench+Vector3(-1.018,0,-.04)
		host.rotation.y=PI/2
		pose(host,"cook")
	elif page==0:
		host.position=pier.actor_pos(8)
		host.rotation.y=0.
		pose(host,"greet")
		tapper.play()
	if dawn:tapper.play()
	if chapter>=3:
		host.hide()
		flood.hide()
	else:flood.show()
	update(0.)
	pier.set_focus(game.eye.global_position)

func frame(p:Vector3,aim:Vector3,lens:float) -> void:
	game.eye.global_position=p
	game.eye.look_at(aim,Vector3.UP)
	game.eye.fov=lens

func update(dt:float) -> void:
	elapsed+=dt
	var t:=elapsed
	var k:=1.-exp(-.237*t)
	var sway:=sin(t*.522)*.025
	if pier.people.has(8):pier.people[8].node.hide()
	if boat.visible:
		var heading:float=[.21,1.09,1.72][chapter] if ending==1 else .25
		boat.position=afloat+Vector3(5.43*sin(heading+.263)*k,.047*sin(t*1.17),5.43*cos(heading+.263)*k)
		boat.rotation=Vector3(.008*cos(t*.99),heading-.206+.43*k,.029*sin(t*1.24))
	var look:=host.global_position
	flood.global_position=look+Vector3(.41,2.19,1.14)
	if chapter==3:
		frame(bench+Vector3(4.61-k*.79,2.54,.76-1.51*k),bench+Vector3(-1.12,.75,.07),56.)
	elif ending==0:
		match chapter:
			0:
				frame(look+Vector3(-.71+.35*k,1.55+sway,2.61-k*.415),look+Vector3(.11,1.062,0),43.)
			1:
				flood.position=look+Vector3(1.66,2.31,.77)
				frame(bench+Vector3(2.17-k*.22,1.66+sway,1.04-.632*k),bench+Vector3(-.41,.94,0),44.)
			2:
				flood.light_energy=.14
				flood.position=boat.to_global(Vector3(2.51,1.97,-3.66))
				frame(boat.to_global(Vector3(4.44+k*.86,1.74+sway,-3.471-k*.34)),boat.to_global(Vector3(1.41,.957,-3.73)),36.)
	else:
		match chapter:
			0:frame(boat.to_global(Vector3(6.792+k*1.81,2.64+sway,9.023)),boat.to_global(Vector3(0,-.49,.439)),43.)
			1:frame(boat.to_global(Vector3(.103,1.612+sway,1.674-k*.57)),boat.to_global(Vector3(.02,.598,-2.82)),38.)
			2:frame(boat.global_position+Vector3(12.42+k*2.73,3.05+sway,11.67-k*1.1),boat.global_position+Vector3(-1.66,-.77,0),36.)

func finish() -> void:
	if not is_instance_valid(setpiece):return
	tapper.stop()
	setpiece.hide()
	setpiece.queue_free()
	pier.shuttle.show()
	if pier.people.has(8):pier.people[8].node.show()
	game.eye.global_transform=was_camera
	game.eye.fov=69.
	if game.weather!=was_weather:game._apply_sky(was_weather)
	pier.set_focus(game.pos)
	game._update_camera(1.)
