extends SceneTree

const Chart := preload("res://voyage/soundings.gd")
const BASE := "res://survey/"
var checks := 0
var failures := 0

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures<15:
			print("FAIL ",message)

# 在试验副本中将真实海图索引投影成只含测深依赖的测试清单，绝非出货 ready。
func _make_manifest() -> Array[Vector2i]:
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BASE+"tiles_index.json"))
	var counts := {}
	var cells: Array[Vector2i] = []
	var files := []
	var mask := ""
	for row in index.tiles:
		counts[row.source]=counts.get(row.source,0)+1
		var kind := Chart.TYPES.find(row.source)
		expect(kind>=0,"海图类型")
		mask += Chart.MASK[kind]
		if kind!=Chart.OPEN:
			var cell := Vector2i(row.ix,row.iz)
			cells.append(cell)
			var rel := Chart.tile_path(cell)
			expect(FileAccess.get_sha256(BASE+rel)==row.height_sha256,"高度原件摘要 "+rel)
			files.append({"path":rel,"sha256":row.height_sha256})
	for rel in ["tiles_index.json","sea_lattice.i32"]:
		var f := FileAccess.open(BASE+rel,FileAccess.READ)
		files.append({"path":rel,"sha256":FileAccess.get_sha256(BASE+rel),"bytes":f.get_length()})
		f.close()
	var out := FileAccess.open(BASE+"ready.json",FileAccess.WRITE)
	out.store_string(JSON.stringify({"test_only":true,"hydrography":mask,"files":files}))
	out.close()
	print("地址归属 ",counts)
	expect(counts=={"site":96,"apron":132,"channel":89,"gate":42,"open":16025},"地表海图分区计数")
	return cells

func _initialize() -> void:
	if not FileAccess.file_exists("res://.isolated_r5") or FileAccess.file_exists(BASE+"ready.json"):
		quit(2)
		return
	var chart := Chart.new()
	var cells := _make_manifest()
	print("海图试验 原件数=",cells.size()," 仅限试验清单")
	expect(cells.size()==359 and chart.load_chart(BASE),"读取359个非外海地址")
	if not chart.active:
		quit(2)
		return
	var peak := 0
	var samples := {}
	for c in cells:
		var p := Vector2(c*256-Vector2i(16384,16384))+Vector2(131.25,64.5)
		var y := chart.bed(p.x,p.y)
		var reads := chart.reads
		expect(is_finite(y) and chart.bed(p.x,p.y)==y and chart.reads==reads,"命中不重复读")
		samples[c]=y
		peak=maxi(peak,chart.cache.size())
	cells.reverse()
	for c in cells:
		var p := Vector2(c*256-Vector2i(16384,16384))+Vector2(131.25,64.5)
		expect(chart.bed(p.x,p.y)==samples[c],"倒走重入原高度")
		peak=maxi(peak,chart.cache.size())
	expect(peak<=9,"缓存上限")
	print("正反读块=",chart.reads," 峰值=",peak," 泊位=",chart.bed(-120,64))
	var depth := chart.bed(-7000,-7000)
	expect(is_finite(depth) and depth<=-12,"合法外海")
	expect(is_nan(chart.bed(16384,0)) and is_nan(chart.bed(-16384.1,0)),"半开域")
	expect(not chart.load_chart("res://not_present/"),"拒绝缺失清单")
	print("失败重载 残留格点=",chart.grid.size()," 地址=",chart.mask.size()," 缓存=",chart.cache.size())
	expect(chart.grid.is_empty() and chart.mask.is_empty() and chart.cache.is_empty(),"失败回卸旧图")
	# 上版空 grid 直索引会触发引擎错误；没有旧图时仅在候选上验证新守卫。
	if not chart.grid.is_empty() or OS.get_cmdline_user_args()[1]=="candidate":
		expect(is_nan(chart.offshore(-7000,-7000)),"关闭后无旧海床直读")
	expect(is_nan(chart.bed(-120,64)) and not chart.active,"错误不伪造水深")
	expect(chart.load_chart(BASE) and chart.bed(-7000,-7000)==depth,"恢复外海")
	expect(chart.bed(-120,64)<-4 and chart.failures.is_empty(),"修复重载")
	var text:=FileAccess.get_file_as_string(BASE+"ready.json")
	var altered: Dictionary=JSON.parse_string(text)
	var addresses: String=altered.hydrography
	altered.hydrography=addresses.left(-1)+"?"
	_manifest(JSON.stringify(altered))
	expect(not chart.load_chart(BASE),"最后一个地址损坏")
	print("末地址拒收 残留格点=",chart.grid.size()," 地址=",chart.mask.size()," 摘要=",chart.hashes.size())
	expect(chart.grid.is_empty() and chart.mask.is_empty() and chart.hashes.is_empty(),"清理半成品索引")
	_manifest(text)
	expect(chart.load_chart(BASE) and chart.bed(-7000,-7000)==depth,"末地址修复重试")
	if OS.get_cmdline_user_args()[1]=="candidate":
		for outside in [Vector2(16384,0),Vector2(0,-16385),Vector2.INF]:
			expect(is_nan(chart.offshore(outside.x,outside.y)),"外海越界不得串行到邻块")
	print("R5_END chart checks=",checks," failures=",failures)
	quit(int(failures>0 and OS.get_cmdline_user_args()[1]!="baseline"))

func _manifest(text: String) -> void:
	var f := FileAccess.open(BASE+"ready.json",FileAccess.WRITE)
	f.store_string(text)
	f.close()
