extends SceneTree
## 仅模拟设备切换和场景销毁。Dummy 驱动不提供听感结论。
const Bus = preload("res://demo/21_audio.gd")
var errors := 0
var streams := []
var paths := {}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for j in range(6):
		var audio=Bus.new()
		root.add_child(audio)
		for s in audio.sounds:
			var stream:AudioStreamWAV=audio.sounds[s]
			if stream.stereo or stream.mix_rate!=24000:errors+=1
			var f:=Bus.ROOT+"21_"+str(s)+".pcm21"
			var hash_val:=FileAccess.get_sha256(f)
			paths[hash_val]=s
			if s in Bus.LOOPS:
				var endpoint:int=stream.data.decode_s16(stream.data.size()-2)-stream.data.decode_s16(0)
				if stream.loop_end*2!=stream.data.size() or abs(endpoint)>3:errors+=1
				if j==0:print("循环 ",s,"  端点样本差 ",endpoint,"  时长 ",stream.get_length())
			streams.append(weakref(stream))
		for key in Bus.FX:audio.cue(key)
		audio.quiet(true)
		for loop in audio.loops.values():
			if not loop.stream_paused: errors+=1
		if j%2:audio.quiet(false)
		audio.mix_at(Vector3.ZERO,.9,[Vector3(0,0,-130)],.26)
		await process_frame
		audio.release_voices()
		audio.queue_free()
		await process_frame
		await process_frame
	await create_timer(.42,true,false,true).timeout
	var alive:=0
	for p in streams:
		if p.get_ref()!=null:alive+=1
	print("音频 | 六次快速进入、播放、静音与退出，唯一波形 ",paths.size(),"，弱引用仍在 ",alive,"，异常 ",errors,"。")
	quit(0 if errors==0 and alive==0 and paths.size()==15 else 1)
