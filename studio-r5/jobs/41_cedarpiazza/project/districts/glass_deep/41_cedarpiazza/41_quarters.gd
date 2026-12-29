extends RefCounted

# 各家门内的落脚点及动手提示。器物与落脚点分别定位，行走者不用站到桌面上。
const VISITS={
	"trace_seed":["市集石阶","把麦粒拢进浅碟","麦粒沿碟边排成一道弯月，给晨鸟留了一席。","grain",Vector3(-2.52,0,-9.7)],
	"trace_rim":["水渠磨岸","扳开铜嘴冲渠","水从铜嘴落进渠心，露出上一场雨留下的亮线。","pour",Vector3(9.35,0,-31.82)],
	"trace_bath":["青泉浴庐","把贝勺浮上池面","贝勺停在旧水线下，池里还能分出半盏水。","water",Vector3(-46,0,-87.45)],
	"trace_dye":["昼锦染坊","放下试色布","绯红压在靛蓝旁边，从廊下也认得出来。","cloth",Vector3(-72,0,-89.91)],
	"trace_leaf":["小桂晒房","翻开一枝鲜桂","叶背向了风口。等新叶干透，再夹进盐罐。","leaves",Vector3(-99,0,-87.06)],
	"trace_clay":["器匠瓦舍","转正缺釉盏","缺口转向墙里，留给客人的一边是圆的。","pot",Vector3(-47,0,-25.95)],
	"trace_script":["回声抄房","展平最后一行","空着的一行铺到案前，刚好够写下散席的尾声。","paper",Vector3(-75,0,-25.12)],
	"trace_honey":["蜂蜜作坊","提起沥蜜棒","最后一滴蜜落到盏里，盛给守炉的人。","honey",Vector3(-24,0,-26.12)],
	"trace_wheat":["霜麦粮廪","系上第二道结","两道红绳隔出了第一炉的细麦。","knot",Vector3(-25,0,14.26)],
	"trace_cup":["泉边盏馆","用清泉温盏","釉底浸亮了，盏中留着一点温水。","pour",Vector3(-48,0,15.52)],
	"trace_music":["琴弦小院","拨响第七根弦","七声短弦回到水轮的拍子，琴拨留在弦边。","strings",Vector3(-74,0,12.98)],
	"trace_guest":["落日客舍","给水罐扣上陶盖","把盖子扣好，免得灶灰落进给夜客的水。","lid",Vector3(-98,0,13.46)],
	"trace_seat":["半月剧场","展开折扇留座","扇面朝着舞台，这个位置有人惦记着。","fan",Vector3(-65.64,0,-52.91)],
	"trace_pair":["观景长台","斟满归客的两盏","两道泉光映进盏底，长台两边都留了位置。","pair",Vector3(-104.73,0,-44.26)],
	"trace_drift":["北水道","把湿桂搁到渠沿","一枝湿桂横在石沿上，枝尖还指向上游。","leaves",Vector3(-39.1,-1,-316)],
	"trace_cold":["东桥谷底","给凉壶扎一圈麻绳","湿麻绳收住了壶颈。下次路过，早些解开就好。","knot",Vector3(347.24,-32.864,57)]
}
const BY_ROOM={
	"mill":"mill","bath":"trace_bath","dye":"trace_dye","leaf":"trace_leaf","clay":"trace_clay",
	"script":"trace_script","honey":"trace_honey","wheat":"trace_wheat","cup":"trace_cup",
	"music":"trace_music","guest":"trace_guest","oven":"oven"
}
const HORIZON=[[-16,-.2],[-24,-.2],[-25,-.2],[-30,-.2],[-39,-.2],[-47,-.2],[-48,-.2],[-67,-.2],
	[-74,-.2],[-75,-.2],[-89.6,-.2],[-98,-.2]]
const NORTH_ROW=[[-103,-36],[-109.4,-36],[-113.6,-36],[-113.6,-67.85],[-99,-67.85],[-72,-67.85],[-46,-67.85]]
const PASSAGES={
	"trace_seed":[[0,-8]],"trace_rim":[[4,-30],[5.25,-31.59]],
	"trace_seat":[[-68,-44.75],[-68,-48]],"trace_pair":[[-103,-43.768]],
	"trace_drift":[[-38,-1,-316]],"trace_cold":[[346,-32.863636,57]]
}

static func attach(way, city: Dictionary) -> void:
	way._join(NORTH_ROW,"桂叶晾廊")
	for room in city.blocks:
		if not room.indoors or room.use in ["mill","oven"]:continue
		var id: String=BY_ROOM[room.use]
		var line: Array=[[room.pos[0],-67.85 if room.pos[2]<-70 else -.2],room.door,room.inside]
		_add(way,id,line)
	for id in PASSAGES:
		_add(way,id,PASSAGES[id].duplicate())

static func _add(way, id: String, line: Array) -> void:
	var foot: Vector3=VISITS[id][4]
	line.append([foot.x,foot.y,foot.z])
	way._join(line,VISITS[id][0])
	way.stops[id]=way._id(foot)

static func protected_space(room: Dictionary, q: Vector3) -> bool:
	var p:=Vector3(room.pos[0],room.pos[1],room.pos[2])
	var rel: Vector3=(q-p).rotated(Vector3.UP,-float(room.angle))
	return absf(rel.x)<room.dims[0]*.5-.16 and absf(rel.z)<room.dims[2]*.5-.1 and rel.y>=-.16 and rel.y<room.dims[1]
