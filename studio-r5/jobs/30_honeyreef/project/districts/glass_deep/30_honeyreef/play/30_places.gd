extends RefCounted
## 这里的作者坐标以出生点为基，游戏接口始终传岛内坐标。
const NS := "30_honeyreef/"
const BASE := Vector3(8192,-228,4096)
const RET := Vector3(6.4,0,2)
const GATES := {
	"D29_30":[Vector3(6144,-312,4256),Vector3.LEFT],
	"D25_30":[Vector3(7648,-264,2048),Vector3.FORWARD],
	"D30_35":[Vector3(7648,-276,6144),Vector3.BACK]
}
const ROOMS := [
	["cook","糖花灶房",11.,-21.,0.,0],
	["repair","修箱铺",-14.,-14.,1.5707963,1],
	["nursery","六瓣种房",-22.,-34.,.35,2],
	["bell","候花钟楼",21.,-39.,-.41,3],
	["spring","汲泉榭",31.,7.,-1.5707963,4],
	["store","分糖廊",-19.,15.,2.61,5]
]

static func a_site(d: Dictionary, id: String, kind: String, label: String, x: float, z: float, yaw: float=0., extra: Dictionary={}) -> void:
	var spot:={"kind":kind,"label":label,"p":Vector3(x,0,z),"yaw":yaw}
	spot.merge(extra,true)
	d[NS+id]=spot

static func sites() -> Dictionary:
	var d:={}
	a_site(d,"first","bed","迎风花畦",-2.1,-7.4,.17)
	a_site(d,"arch","box","檐下巢",2.75,-10.5,-.54,{"style":0,"guard":true})
	a_site(d,"marten","guard","护巢小獾",4.73,-13.76,-.72)
	a_site(d,"fire","cook","铜釜糖灶",11.,-21.5)
	a_site(d,"meal","table","共食长案",6.4,3.65,PI)
	a_site(d,"lean","box","修箱台",-9.,-8.8,.84)
	a_site(d,"stone","box","钟下空台",16.3,-10.2,-.61)
	a_site(d,"south","bed","水纹花畦",18.1,5.1,.26,{"seed":1})
	a_site(d,"east","box","泉边巢",27.,5.1,-1.53,{"style":2})
	a_site(d,"bay","box","汲泉台",23.,14.,.73)
	a_site(d,"ember","bed","泉眼红铃",33.,16.,.84,{"seed":2})
	a_site(d,"snow","bed","白瓷畦",-22.9,-22.3,1.1,{"seed":3})
	a_site(d,"moon","bed","下弦畦",-31.,-32.,1.36,{"seed":4})
	a_site(d,"orchid","bed","暖滩畦",-14.9,-38.1,.17,{"seed":5})
	a_site(d,"western","box","花房巢",-18.91,-26.,1.24,{"style":1})
	a_site(d,"shade","box","堆蜡台",-29.,-17.7,.91)
	a_site(d,"seeds","seed","留种陶瓮",-22.,-34.8,.35)
	a_site(d,"seasons","season","候花铜钟",21.,-39.9,-.41)
	for line in [
		["honeycomb","失去一角的蜡样",-15.,-14.,1.57,"修箱人削去蛀坏的一角，剩下的六边蜡格，恰好压在新框上比尺寸。"],
		["braid","没有剪断的藤绳",-13.9,-17.,1.57,"一端系箱耳，一端系腕。搬过湿桥时，手一松，巢箱也不会跌进泉里。"],
		["measures","三只不等大的量斗",-25.1,-34.,.35,"花粉轻，种子重。最小的一只只舀新花粉，上沿留着一道金边。"],
		["lantern","熏黑的引路灯",7.4,-21.6,0.,"旧灯在小灶边烘干。守夜人用蜡封过裂缝，次日仍把它带回西栈。"],
		["ladle","补过柄的长勺",14.4,-22.,0.,"木柄磨得发白，末端多缠了两匝布。有人总要替试糖的孩子先吹一吹。"],
		["ribbon","结着四个节的穗带",23.8,-38.1,-.41,"每过一季，候花人就在旧穗带上打一个结。最靠上的冬结里藏着蔷薇种。"],
		["jars","两个不同的封口",31.7,4.,-1.57,"蜜瓮封蜡，泉瓮覆布。釉面残留的水线，记着今年第一回涨泉。"],
		["wheel","慢了一齿的水轮",32.1,9.5,-1.57,"这一齿曾经断过，木匠把它换成浅色新木，水声每圈短短歇一次。"],
		["sweets","包糖的旧叶",-19.,16.6,2.61,"叶脉在糖底印出一座小海岛。晚到的人还能吃到柔软的那面。"],
		["basket","空了一半的食篮",-22.,14.,2.61,"山道通了以后，邻里轮流送热饭。左格腾着，专等对岸回送的空碗。"],
		["chime","穹下的落蜡铃",-7.35,-57.,.37,"钟楼换过三回铜舌，穹下这串仍是第一炉留下的蜡。水一暖，它就低低作响。"],
		["pages","折在灯台里的花笺",7.43,-65.,-.4,"花笺背面有一行小字。等最后一箱安好家，我就回来吃你留的糖。"]
	]:
		a_site(d,line[0],"story",line[1],line[2],line[3],line[4],{"note":line[5],"art":line[0]})
	return d
