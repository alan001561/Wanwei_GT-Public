extends SceneTree

var game
var folder:String
var count:=0

func _initialize() -> void:
	run.call_deferred()

func shot(label:String,frames:=7) -> void:
	game._update_camera(1)
	game.chart.toast=""
	for tick in frames:
		await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if not image or image.save_png(folder.path_join(label+".png"))!=OK:
		push_error("无法保存 "+label)
		quit(1)
		return
	count+=1

func run() -> void:
	folder=OS.get_cmdline_user_args()[0]
	game=load("res://voyage/harbor.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	game._place(game.SPAWN,game.WALK,-1.20,-.08)
	await shot("port",16)
	game.chart.help=true
	for level in 5:
		if level>0:
			game.chart.zoom_map(1)
		await shot("chart%d"%level,16)
		var atlas=game.chart.atlas
		if atlas.level!=level or not atlas.primed or not atlas.waiting.is_empty() or atlas.sunken or (level>=2 and not atlas.chart_texture):
			push_error("舆图级别或测深数据未就绪 "+str(level))
			quit(1)
			return
	game.chart.help=false
	for i in 5:
		game._apply_sky([2,0,1,3,0][i])
		game.fair_view(i)
		await shot("vista%d"%i)
		game.fair_walk(i,false)
		await shot("entry%d"%i)
		if i==0:
			game.chart.help=true
			await shot("market-plan")
			game.chart.help=false
	if count==17:
		print("REVIEW PASS captures=",count)
	quit(0 if count==17 else 1)
