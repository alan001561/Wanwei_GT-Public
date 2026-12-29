extends RefCounted

static func timing(samples:Array) -> Dictionary:
	if samples.is_empty():return {}
	var sorted:=samples.duplicate()
	sorted.sort()
	var n:=sorted.size()
	var out:={"count":n,"mean_ms":float(sorted.reduce(func(a,b):return a+b,0))/(1000.*n)}
	for q in [50,95,99,100]:
		out["p%d_ms"%q]=sorted[clampi(ceili(n*q*.01)-1,0,n-1)]*.001
	return out

static func memory() -> Dictionary:
	return {"static_bytes":OS.get_static_memory_usage(),"peak_bytes":OS.get_static_memory_peak_usage(),
		"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),"objects":Performance.get_monitor(Performance.OBJECT_COUNT),
		"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)}
