extends SceneTree
# 默认只读。仅当源件与封存摘要相符时，可从本组旧件制作相对路径的独立交件。
const ORIGINAL="ee5b71e9f5eec32d74e13d4d011039b06cc3ba25fdbf3507b24143170f6195b7"
const BLEND="sources/masters/41_桂柱白石城.blend"
const TARGET="handoff/R5.41.2/"

func _check_images(raw:PackedByteArray,names:Dictionary,base:String) -> bool:
	# 仅比对封装的原字节。Blender 的 DATA 块末尾允许有对齐填充。
	var hashes:={}
	for name in names:
		var relative:String="sources/surfaces/"+name
		var path:=base.path_join(relative)
		if not FileAccess.file_exists(path):return false
		var digest:=FileAccess.get_sha256(path)
		if digest.length()!=64 or hashes.has(digest):return false
		hashes[digest]=relative
	var cursor:=12
	var count:=0
	var total:=0
	while cursor+24<=raw.size():
		var start:=cursor+24
		var length:=raw.decode_u32(cursor+4)
		if start+length>raw.size():return false
		if length>=32 and raw.slice(start,start+8).hex_encode()=="89504e470d0a1a0a":
			var end:=start+length
			while end>start+length-4 and raw[end-1]==0:end-=1
			if raw.slice(end-8,end).hex_encode()!="49454e44ae426082":return false
			var context:=HashingContext.new()
			if context.start(HashingContext.HASH_SHA256)!=OK:return false
			if context.update(raw.slice(start,end))!=OK:return false
			var hash_value:=context.finish().hex_encode()
			if not hashes.has(hash_value):return false
			hashes.erase(hash_value)
			count+=1
			total+=end-start
		cursor=start+length
	print("内嵌 PNG 与源图逐张摘要一致 ",count,"  图片字节 ",total,"  未对上 ",hashes.size())
	return count==34 and hashes.is_empty() and cursor==raw.size()

func _copy_portable(original:PackedByteArray,raw:PackedByteArray,parts:Array,patches:Array,table:int,output:String) -> bool:
	if patches.size()!=36 or raw.size()!=18984310 or parts.size()!=12 or table!=113:return false
	var cleaned:=raw.duplicate()
	var adjusted:=0
	for edit in patches:
		var offset:int=edit[0]
		var new_text:PackedByteArray=edit[2].to_utf8_buffer()
		if new_text.size()>edit[1]:return false
		for j in edit[1]:
			var value:=int(new_text[j]) if j<new_text.size() else 0
			if raw[offset+j]!=value:adjusted+=1
			cleaned[offset+j]=value
	var seek:=original.slice(original.size()-table)
	if seek.decode_u32(0)!=0x184d2a5e or seek.decode_u32(4)!=table-8 or seek.decode_u32(table-9)!=parts.size() or seek[table-5]!=0 or seek.decode_u32(table-4)!=0x8f92eab1:return false
	var out:=PackedByteArray()
	var diff:=0
	for i in parts.size():
		var row:Array=parts[i]
		if seek.decode_u32(8+8*i)!=row[1]-row[0] or seek.decode_u32(12+8*i)!=row[3]-row[2]:return false
		var content:=cleaned.slice(row[2],row[3])
		var segment:=original.slice(row[0],row[1])
		if content!=raw.slice(row[2],row[3]):
			segment=content.compress(FileAccess.COMPRESSION_ZSTD)
			diff+=1
		if segment.decompress(content.size(),FileAccess.COMPRESSION_ZSTD)!=content:return false
		seek.encode_u32(8+8*i,segment.size())
		out.append_array(segment)
	out.append_array(seek)
	# 从已逐帧回读的内容恢复原路径域，整件必须与原帧串拼接结果逐字节相同。
	for edit in patches:
		for j in edit[1]:cleaned[edit[0]+j]=raw[edit[0]+j]
	if cleaned!=raw:return false
	print("已核对可移植母件  路径字段 ",patches.size(),"  改动字节 ",adjusted,"  重封帧 ",diff,"  非路径差异 0  交件字节 ",out.size())
	if not output.is_empty():
		if FileAccess.file_exists(output):
			if FileAccess.get_file_as_bytes(output)!=out:return false
			print("41_PORTABLE_SAME  已存在交件逐字节相同，未写入")
			return true
		if DirAccess.make_dir_recursive_absolute(output.get_base_dir())!=OK:return false
		var file:=FileAccess.open(output,FileAccess.WRITE)
		if file==null:return false
		file.store_buffer(out)
		file.close()
		if FileAccess.get_file_as_bytes(output)!=out:return false
		print("41_PORTABLE_WRITTEN  ",FileAccess.get_sha256(output))
	return true

func _initialize() -> void:
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	var job:=ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
	var args:=OS.get_cmdline_user_args()
	var export_copy:bool="--prepare41" in args
	var final_copy:bool="--portable41" in args
	var src:=job.path_join((TARGET if final_copy else "")+BLEND)
	if not FileAccess.file_exists(src) or (export_copy and (job.get_file()!="41_cedarpiazza" or final_copy or FileAccess.get_sha256(src)!=ORIGINAL)):
		quit(3)
		return
	var packed:=FileAccess.get_file_as_bytes(src)
	var here:=0
	var frames:=0
	var count:=0
	var links:=0
	var paths:=0
	var unknown:=0
	var kinds:={}
	var pending:=PackedByteArray()
	var skip_table:=0
	var pieces:=[]
	var changes:=[]
	var bitstream:=0
	var image_paths:=0
	var files:={}
	var tail:=PackedByteArray()
	var pattern:=RegEx.new()
	pattern.compile("(?i)([a-z]:[\\\\/][a-z0-9_.-]{2,}|[\\\\/](?:users|home|appdata|tmp)[\\\\/]|file:[/]{3})")
	var embedded:=RegEx.new()
	embedded.compile("//\\.\\./surfaces/41_[A-Za-z_]+[.]png")
	while here+8<=packed.size():
		var start:=here
		var magic:=packed.decode_u32(here)
		if magic>=0x184d2a50 and magic<=0x184d2a5f:
			skip_table+=8+packed.decode_u32(here+4)
			here+=8+packed.decode_u32(here+4)
			continue
		if magic!=0xfd2fb528:break
		here+=4
		var flag:=packed[here]
		here+=1
		var simple:bool=(flag&32)!=0
		if not simple:here+=1
		here+=[0,1,2,4][flag&3]
		var size_field:int=[1 if simple else 0,2,4,8][flag>>6]
		var size:=0
		for i in size_field:size+=packed[here+i]<<(8*i)
		if size_field==2:size+=256
		here+=size_field
		while here+3<=packed.size():
			var head:=int(packed[here])+(int(packed[here+1])<<8)+(int(packed[here+2])<<16)
			here+=3
			here+=1 if (head&6)==2 else (head>>3)
			if head&1:break
		if flag&4:here+=4
		if size<=0 or size>16777216 or here>packed.size():break
		var data:=packed.slice(start,here).decompress(size,FileAccess.COMPRESSION_ZSTD)
		if data.size()!=size:break
		if frames==0 and data.slice(0,12).get_string_from_ascii()!="BLENDER-v405":break
		pieces.append([start,here,count,count+size])
		pending.append_array(data)
		count+=size
		frames+=1
		var combined:=tail+data
		# 保留可打印 ASCII，其余作分隔，防止字符串在第一个 NUL 处截断。
		for k in combined.size():
			if combined[k]<32 or combined[k]>126:combined[k]=32
		var text:=combined.get_string_from_ascii()
		for match_item in pattern.search_all(text):
			if match_item.get_end()<=tail.size():continue
			var at:=count-data.size()+match_item.get_start()-tail.size()
			var last:=at
			while last<pending.size() and pending[last]!=0:last+=1
			var suffix:=pending.slice(maxi(at,last-8),last).get_string_from_ascii()
			var category:="贴图" if suffix.ends_with(".png") else ("工程" if suffix.ends_with(".blend") else "目录或其他")
			var block:=12
			while block+24<pending.size() and block+24+pending.decode_u32(block+4)<=at:block+=24+pending.decode_u32(block+4)
			var struct_id:=pending.decode_u32(block+16)
			var offset:=at-block-24
			var length:=pending.decode_u32(block+4)
			if struct_id==0 and pending.slice(block+24,block+32).hex_encode()=="89504e470d0a1a0a":
				bitstream+=1
				continue
			paths+=1
			if offset==32 and struct_id==240 and length==1056 and category=="贴图":
				var file_name:=pending.slice(at,last).get_string_from_utf8().replace("\\","/").get_file()
				if file_name.begins_with("41_") and FileAccess.file_exists(job.path_join("sources/surfaces/").path_join(file_name)):
					changes.append([at,last-at,"//../surfaces/"+file_name])
					image_paths+=1
			elif (offset==96 and struct_id==822 and length==2088) or (offset==1028 and struct_id==743 and length==6760 and last-at==5):
				changes.append([at,last-at,"//"])
			var key:="%s/%s/长度%d/偏移%d/块长%d/结构%d"%[category,pending.slice(block,block+4).get_string_from_ascii(),last-at,at-block-24,pending.decode_u32(block+4),pending.decode_u32(block+16)]
			kinds[key]=kinds.get(key,0)+1
		for match_item in embedded.search_all(text):
			if match_item.get_end()>tail.size():
				links+=1
				files[match_item.get_string().get_file()]=true
		tail=combined.slice(maxi(0,combined.size()-153))
	if here!=packed.size():unknown=packed.size()-here
	print("帧附录 ",skip_table,"  路径类型 ",kinds)
	var dna:=12
	while dna+24<pending.size() and pending.slice(dna,dna+4).get_string_from_ascii()!="DNA1":dna+=24+pending.decode_u32(dna+4)
	if dna+24<pending.size():
		var sdna:=pending.slice(dna+24,dna+24+pending.decode_u32(dna+4))
		var cursor:=8
		var types:=[]
		for s in 2:
			var amount:=sdna.decode_u32(cursor)
			print("数据名表 ",sdna.slice(cursor-4,cursor).get_string_from_ascii()," ",amount," 偏移 ",cursor)
			if amount>50000 or amount<1:
				quit(3)
				return
			cursor+=4
			for k in amount:
				var end:=cursor
				while end<sdna.size() and sdna[end]!=0:end+=1
				if end>=sdna.size():
					quit(3)
					return
				if s==1:types.append(sdna.slice(cursor,end).get_string_from_ascii())
				cursor=end+1
			cursor=((cursor+3)&~3)+4
		cursor=(((cursor+types.size()*2)+3)&~3)+4
		var total:=sdna.decode_u32(cursor)
		if total>20000 or total<1:
			quit(3)
			return
		cursor+=4
		for k in total:
			var idx:=sdna.decode_u16(cursor)
			for entry in kinds:
				if entry.ends_with("/结构%d"%k):
					print("区块结构 ",k," ",types[idx])
					break
			cursor+=4+sdna.decode_u16(cursor+2)*4
	print("41 母件帧 ",frames,"  压缩字节 ",packed.size(),"  解码字节 ",count,"  已读至 ",here,"  待识别字节 ",unknown,"  相对图源 ",links,"  去重 ",files.size(),"  疑似本机路径 ",paths,"  PNG 数据排除 ",bitstream)
	if unknown==0 and frames==12 and files.size()==34 and paths==36 and image_paths==34 and FileAccess.get_sha256(src)==ORIGINAL:
		var output:=job.path_join(TARGET+BLEND) if export_copy else ""
		if _copy_portable(packed,pending,pieces,changes,skip_table,output):
			print("41_PORTABLE_OK  原件不变，已逐帧核对")
			quit(0)
			return
	if unknown==0 and frames==12 and files.size()==34 and links==68 and paths==0 and count==18984310 and _check_images(pending,files,job):
		print("41_BLEND_PATHS_OK  母件帧路径扫描完成。未调用渲染器。")
		quit(0)
	else:quit(1)
