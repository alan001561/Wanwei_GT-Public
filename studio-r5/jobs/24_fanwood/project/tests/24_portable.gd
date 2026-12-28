extends RefCounted
## 仅处理本组已知母件的文件选择器目录。解码后除该字段外的每个字节必须相同。
const ORIGINAL:="d6be5325a1b33932fb42a2b304416ed005aa4828894ac52dcc0a53e47fd024e6"
const VERSION:="1.0.0"
const MAX_BYTES:=24*1024*1024
const DIR_BYTES:=1090

static func _strings(raw:PackedByteArray,at:int) -> Dictionary:
	var names:=PackedStringArray()
	var n:=raw.decode_u32(at+4)
	var pos:=at+8
	for i in n:
		var end:=raw.find(0,pos)
		if end<0: return {}
		names.append(raw.slice(pos,end).get_string_from_ascii())
		pos=end+1
	return {"names":names,"next":at+((pos-at+3)/4)*4}

static func _dna(buf:PackedByteArray,at:int,sdna:int) -> bool:
	if buf.slice(at,at+8).get_string_from_ascii()!="SDNANAME": return false
	var names:=_strings(buf,at+4)
	if names.is_empty(): return false
	var types:=_strings(buf,names.next)
	if types.is_empty(): return false
	var pos:int=types.next+4+((types.names.size()+1)/2)*4
	if buf.slice(pos,pos+4).get_string_from_ascii()!="STRC" or buf.decode_u32(pos+4)<=sdna: return false
	pos+=8
	for i in sdna:
		pos+=4+4*buf.decode_u16(pos+2)
	var name:String=types.names[buf.decode_u16(pos)]
	var fields:=PackedStringArray()
	for i in 2:
		var offset:=pos+4+i*4
		fields.append(str(names.names[buf.decode_u16(offset+2)]))
	print("母件字典  ",name,"  前两字段 ",fields)
	return name=="FileSelectParams" and fields[0]=="title[96]" and fields[1]=="dir[%d]"%DIR_BYTES

static func _sanitize(buf:PackedByteArray) -> int:
	if buf.slice(0,12).get_string_from_ascii()!="BLENDER-v405": return -1
	var cursor:=12
	var dna:=-1
	var positions:=PackedInt32Array()
	var sdna:=-1
	while cursor+24<=buf.size():
		var tag:=buf.slice(cursor,cursor+4).get_string_from_ascii()
		var n:=buf.decode_u32(cursor+4)
		if tag=="DNA1": dna=cursor+24
		if tag=="DATA" and n==2088:
			var location:=cursor+24+96
			if buf[location+1]==58 and buf[location+2] in [47,92]:
				positions.append(location)
				sdna=buf.decode_u32(cursor+16)
		cursor+=24+n
		if tag=="ENDB": break
	if dna<0 or positions.size()!=1 or sdna<0 or not _dna(buf,dna,sdna): return -1
	var directory:=positions[0]
	for i in DIR_BYTES: buf[directory+i]=0
	return directory

static func _rewrite(encoded:PackedByteArray,raw:PackedByteArray,offset:int) -> PackedByteArray:
	var size:=encoded.size()
	if encoded.decode_u32(size-4)!=0x8f92eab1 or encoded[size-5]!=0: return PackedByteArray()
	var blocks:=encoded.decode_u32(size-9)
	var index:=size-9-blocks*8-8
	if encoded.decode_u32(index)!=0x184d2a5e: return PackedByteArray()
	var table:=encoded.slice(index)
	var out:=PackedByteArray()
	var src:=0
	var dest:=0
	var changed:=0
	for i in blocks:
		var location:=8+i*8
		var cbytes:=table.decode_u32(location)
		var rbytes:=table.decode_u32(location+4)
		var frame:=encoded.slice(src,src+cbytes)
		if dest+rbytes>offset and dest<offset+DIR_BYTES:
			frame=raw.slice(dest,dest+rbytes).compress(FileAccess.COMPRESSION_ZSTD)
			table.encode_u32(location,frame.size())
			changed+=1
		if frame.decompress(rbytes,FileAccess.COMPRESSION_ZSTD)!=raw.slice(dest,dest+rbytes): return PackedByteArray()
		out.append_array(frame)
		src+=cbytes
		dest+=rbytes
	if src!=index or dest!=raw.size(): return PackedByteArray()
	out.append_array(table)
	if out.decompress(MAX_BYTES,FileAccess.COMPRESSION_ZSTD)!=raw: return PackedByteArray()
	print("分帧回读  ",blocks," 帧  含目录的重编码帧 ",changed,"  其余帧保持原字节  解码量 ",raw.size())
	return out

static func prepare(base:String,commit:bool) -> PackedByteArray:
	var path:=base.path_join("sources/24_workshop.blend")
	var data:=FileAccess.get_file_as_bytes(path)
	if data.size()<1024: return PackedByteArray()
	if FileAccess.get_sha256(path)!=ORIGINAL:
		# 版本内只查现有母件，不向子目录再交件。
		print("当前母件  ",FileAccess.get_sha256(path))
		return data
	var original:=data.decompress(MAX_BYTES,FileAccess.COMPRESSION_ZSTD)
	var portable:=original.duplicate()
	var pos:=_sanitize(portable)
	if pos<0 or portable==original: return PackedByteArray()
	if original.slice(0,pos)!=portable.slice(0,pos) or original.slice(pos+DIR_BYTES)!=portable.slice(pos+DIR_BYTES): return PackedByteArray()
	var out:=_rewrite(data,portable,pos)
	if out.is_empty(): return PackedByteArray()
	var target:=base.path_join("handoff/"+VERSION+"/sources/24_workshop.blend")
	if not FileAccess.file_exists(target) and commit:
		if FileAccess.file_exists(base.path_join("handoff/"+VERSION+"/ready.json")): return PackedByteArray()
		if DirAccess.make_dir_recursive_absolute(target.get_base_dir())!=OK: return PackedByteArray()
		var file:=FileAccess.open(target,FileAccess.WRITE)
		if file==null: return PackedByteArray()
		file.store_buffer(out)
		file.flush()
		file.close()
	if FileAccess.file_exists(target):
		if FileAccess.get_file_as_bytes(target)!=out: return PackedByteArray()
		print("交付母件回读  ",FileAccess.get_sha256(target),"  源件原摘要保持 ",FileAccess.get_sha256(path)==ORIGINAL)
	else: print("仅内存验证，未写入母件。")
	return out
