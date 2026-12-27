extends RefCounted
## 只预备九个固定观景点的显示纹理，不共享或替换领航器的碰撞缓存。
const Chart=preload("res://voyage/soundings.gd")
var _task:=-1
var _images:={}
var _todo:Array[Vector2i]=[]
var _reader:Chart
var _guard:=Mutex.new()
var _cancel:=false

func start(source:Chart,views:Array) -> void:
	stop()
	if not source.active or DisplayServer.get_name()=="headless":
		return
	_cancel=false
	_reader=Chart.new()
	_reader.active=true
	_reader.base=source.base
	_reader.mask=source.mask.duplicate()
	_reader.hashes=source.hashes.duplicate()
	for v:Vector3 in views:
		var c:=Chart.cell(v.x,v.z)
		if not _todo.has(c):
			_todo.append(c)
	_task=WorkerThreadPool.add_task(_prepare,false,"Nine coastal views")

func image(c:Vector2i) -> Image:
	_guard.lock()
	var found:Image=_images.get(c)
	_guard.unlock()
	return found

func stop() -> void:
	if _task>=0:
		_guard.lock()
		_cancel=true
		_guard.unlock()
		WorkerThreadPool.wait_for_task_completion(_task)
		_task=-1
	_images.clear()
	_todo.clear()
	_reader=null

func _prepare() -> void:
	for c in _todo:
		var patch:Image
		var valid:=true
		for k in 9:
			_guard.lock()
			var cancelled:=_cancel
			_guard.unlock()
			if cancelled:
				return
			var xy:=Vector2i(k%3,floori(k/3.))
			var key:=c+xy-Vector2i.ONE
			if _reader.kind_at(key) not in [Chart.SITE,Chart.APRON]:
				continue
			var mm:=_reader._verified(Chart.tile_path(key),257*257)
			if mm.is_empty():
				valid=false
				break
			var depth:=PackedFloat32Array(Array(mm))
			var tile:=Image.create_from_data(257,257,false,Image.FORMAT_RF,depth.to_byte_array())
			if patch==null:
				patch=Image.create_empty(769,769,false,Image.FORMAT_RF)
				patch.fill(Color(1.0e8,0,0))
			patch.blit_rect(tile,Rect2i(0,0,257,257),xy*256)
		if valid and patch:
			_guard.lock()
			_images[c]=patch
			_guard.unlock()
