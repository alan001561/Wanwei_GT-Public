extends RefCounted

static func font(fancy:=false,bold:=false) -> SystemFont:
	var f:=SystemFont.new()
	if fancy:
		f.font_names=PackedStringArray(["STKaiti","KaiTi","Kaiti SC","Noto Serif CJK SC","Songti SC","SimSun","Microsoft YaHei"])
	else:
		f.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","PingFang SC","Noto Sans CJK SC","Source Han Sans CN","WenQuanYi Micro Hei","SimHei"])
	f.font_weight=700 if bold else 500
	f.allow_system_fallback=true
	return f
