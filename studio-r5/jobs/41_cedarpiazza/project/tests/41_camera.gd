extends RefCounted
const Sight = preload("41_sightlines.gd")
const CASES = [
	["出生点",0,0],["桂柱",1.29,-6.46],["麦摊",-1.38,-13],
	["磨坊门",5.416,-38.21],["石磨",4,-42],["穹顶门",-26.44,-62.631],
	["炉口",-25,-70],["侧门",-56.5,-44.75],["长台",-103,-43.76],
	["北桥",-38,-338,-1],["北桥下",-38,-338,-31],
	["东桥",346,45,-1.5],["东桥下",346,45,-33],
	["北绳",480,-2038,-60],["东绳",2038,736,-72],
	["北崖",-115,-526,-10],["折柱",1.3,-6.6],["剧场转角",-84,-43.89]
]
var sight:=Sight.new()
var counts:=[]

func survey(game, low: bool) -> void:
	# 以下单独定位仅用于镜头工况，既不改变交互状态也不记为里程。
	var p=game.pawn
	var area=game.city
	var before: float=p.step_total
	var before_count:=sight.samples
	var before_tight:=sight.tightened
	var before_fails:=sight.issues.size()
	area.set_low_detail(low)
	for row in CASES:
		var local:=Vector3(row[1],row[3] if row.size()>3 else 0,row[2])
		p.position=area.ORIGIN+local
		area.set_focus(p.position)
		if area.blocked(p.position):
			sight.issues.append("机位落脚不合法 "+row[0])
			continue
		sight.survey(game,("低档" if low else "近景")+"·"+row[0],true)
	if p.step_total!=before:sight.issues.append("机位样本混入行走里程")
	var total:=sight.samples-before_count
	if total!=CASES.size()*96:sight.issues.append("未覆盖全部机位与角度")
	counts.append(total)
	print("机位  ", "低档" if low else "近景","  场所 ",CASES.size(),"  姿态 ",total,"  收臂 ",sight.tightened-before_tight,"  异常 ",sight.issues.size()-before_fails)
	sight.tables.clear()
