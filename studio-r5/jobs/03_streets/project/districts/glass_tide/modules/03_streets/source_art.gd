extends RefCounted

## 总装、导出包照常使用导入器生成的 LOD / 压缩纹理。
## 独立源件副本常只有 .import 而没有 .godot，不能据 ResourceLoader.exists 判断。
static func _loose(path: String) -> bool:
	if not OS.has_feature("editor") or not FileAccess.file_exists(path):
		return false
	if not FileAccess.file_exists(path+".import"):
		return true
	var settings := ConfigFile.new()
	if settings.load(path+".import") != OK:
		return false
	for prop in settings.get_section_keys("remap"):
		if prop.begins_with("path") and FileAccess.file_exists(settings.get_value("remap",prop)):
			return false
	return true


static func texture(path: String) -> Texture2D:
	if not _loose(path):
		return load(path) as Texture2D
	var image := Image.new()
	if image.load_jpg_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		push_error("无法读取 03 组贴图："+path)
		return null
	image.generate_mipmaps(path.ends_with("/nor_gl.jpg"))
	return ImageTexture.create_from_image(image)


static func model(path: String) -> Node:
	if not _loose(path):
		var scene := load(path) as PackedScene
		return scene.instantiate() if scene else null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	state.handle_binary_image = GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
	var status := doc.append_from_file(path,state)
	if status != OK:
		push_error("无法读取 03 组原件 %s：%s"%[path,error_string(status)])
		return null
	return doc.generate_scene(state)
