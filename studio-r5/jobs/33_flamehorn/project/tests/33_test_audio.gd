extends SceneTree
const Mixer:=preload("res://districts/glass_deep/33_flamehorn/33_mixer.gd")
func _initialize():call_deferred("check")
func check():
	var m:=Mixer.new();root.add_child(m)
	print("33_AUDIO_BUS ",AudioServer.bus_count," / ",AudioServer.get_bus_name(0))
	for key in m.CHANNELS:print(key," ",AudioServer.get_bus_index(key))
	for key in m.clips:m.sound(key)
	print("33_AUDIO_CLIPS ",m.clips.size()," / ",m.totals.size())
	m.set_silent(true);var num:=m.serial;m.sound("pet");m.suspended(true)
	var ok:=m.serial==num and m.clips.size()==39 and AudioServer.bus_count==4
	m.free()
	for i in 12:await process_frame
	quit(0 if ok else 1)

