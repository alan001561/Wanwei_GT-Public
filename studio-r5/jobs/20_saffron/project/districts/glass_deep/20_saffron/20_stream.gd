extends RefCounted
## 物理分卷只按偏移读取。引擎不写缓存、不创建合并文件，跨卷的几何组及音轨原样拼回。
const BASE := "res://districts/glass_deep/20_saffron/"
const SPAN := 1048576
var files: Array[FileAccess] = []
var length := 0
var error := ""

func _fail(reason: String) -> bool:
	error = "20_saffron "+reason
	files.clear()
	length = 0
	return false

func open(kind: String) -> bool:
	files.clear()
	length = 0
	error = ""
	if kind not in ["mesh","sound"]:
		return _fail("未登记的卷组")
	var stem := "20_saffron_"+kind
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(BASE+stem+"_volumes.json"))
	if not manifest is Dictionary or not manifest.has_all(["stream","span","bytes","sha256","parts"]) or manifest.stream!=stem or manifest.span!=SPAN or not manifest.parts is Array:
		return _fail(stem+" 缺卷表或格式不符")
	if manifest.parts.is_empty() or manifest.parts.size()>64:
		return _fail(stem+" 卷数异常")
	var whole := HashingContext.new()
	whole.start(HashingContext.HASH_SHA256)
	for i in manifest.parts.size():
		var record: Variant = manifest.parts[i]
		var name := stem+("" if i==0 else "_%02d" % (i+1))+".bin"
		if not record is Dictionary or not record.has_all(["path","bytes","offset","sha256"]) or record.path!=name or record.offset!=i*SPAN:
			return _fail(name+" 卷内偏移不符")
		var f := FileAccess.open(BASE+name,FileAccess.READ)
		if f==null or f.get_length()!=record.bytes or f.get_length()!=mini(SPAN,int(manifest.bytes)-i*SPAN):
			return _fail(name+" 缺件或字节数不符")
		var data := f.get_buffer(f.get_length())
		var piece := HashingContext.new()
		piece.start(HashingContext.HASH_SHA256)
		piece.update(data)
		if piece.finish().hex_encode()!=record.sha256:
			return _fail(name+" 摘要不符")
		whole.update(data)
		length += data.size()
		files.append(f)
	if length!=manifest.bytes or whole.finish().hex_encode()!=manifest.sha256:
		return _fail(stem+" 重组校验不符")
	return true

func bytes(offset: int,count: int) -> PackedByteArray:
	var block := PackedByteArray()
	if offset<0 or count<0 or offset+count>length:
		error = "20_saffron 分卷读取越界"
		return block
	while count>0:
		var f := files[floori(offset/float(SPAN))]
		var pos := offset%SPAN
		var n := mini(SPAN-pos,count)
		f.seek(pos)
		block.append_array(f.get_buffer(n))
		offset += n
		count -= n
	return block
