extends RefCounted

## 古栈两侧的水沟、肩缝和岩相。先取每条路的真实横截面，再沿洞壁生长。
const L=preload("42_layout.gd")
const Ground=preload("42_ground.gd")
const Palette=preload("42_palette.gd")
const Stream=preload("42_stream.gd")
const Sheet=preload("42_mesh.gd")
const UP:=Vector3.UP
const VEINS:=["cc9760","b38262","9dd2c6","f1b791","7cbfce","afd9ec","dbca8c","479497"]
var stone:=Sheet.new()
var shoulder:=Sheet.new()
var pearl:=Sheet.new()
var culvert:=Sheet.new()
var brass:=Sheet.new()
var glow:=Sheet.new()
var art:Palette
var site:Ground
var deco:Stream
var stations:Dictionary={}
var pages:=0

func _init(root:Node3D,near:Node3D,g:Ground,materials:Palette,props:Stream) -> void:
	art=materials
	site=g
	deco=props
	stone.unit=2.7
	culvert.unit=2.11
	for r in site.data.roads:
		if r.kind=="cavern": _track(r)
	for key in site.forks: _crossing(key)
	pages+=stone.pages(root,"洞侧沉积",art.mat("rock"),false)
	pages+=shoulder.pages(near,"栈缘碎板",art.mat("slate"),false)
	pages+=pearl.pages(root,"岩层珠光",art.mat("nacre"),false)
	pages+=culvert.pages(root,"活水渠",art.channel(),false)
	pages+=brass.pages(near,"旧引水铜箍",art.mat("brass"),false)
	pages+=glow.pages(root,"路口垂灯",art.mat("paper"),false)

func _track(r:Dictionary) -> void:
	var pts:PackedVector3Array=r.pts
	var shade:=Color(VEINS[r.num])
	var last:=-100.
	var index:=0
	var run:=0.
	for i in range(1,pts.size()):
		var a:=pts[i-1]
		var b:=pts[i]
		var e:Vector3=r.tangents[i-1].cross(UP)
		var f:Vector3=r.tangents[i].cross(UP)
		var da:float=r.arc[i-1]
		var db:float=r.arc[i]
		if da<31. or db>r.length-32.: continue
		for side:int in [-1,1]:
			var outer_a:=a+e*float(r.width[i-1])*side
			var outer_b:=b+f*float(r.width[i])*side
			var width_a:=.67+.176*sin(da*.238+side)+.11*cos(da*.331)
			var width_b:=.67+.176*sin(db*.238+side)+.11*cos(db*.331)
			var p:=outer_a-e*side*.201+UP*.014
			var q:=outer_b-f*side*.201+UP*.014
			var j:=p-e*side*width_a
			var k:=q-f*side*width_b
			var tint:=shade.lerp(Color(.91,.93,.81),.63+.216*cos(da*.98))
			shoulder.quad(p,q,k,j,tint,UP)
			if i%4!=0:
				shoulder.quad(j,k,k-f*side*.082,j-e*side*.061,Color(.39,.52,.56),UP)
			# 一侧开沟，一侧顺着出露层理留水渍和冲刷痕。
			var u:=outer_a-UP*.84
			var v:=outer_b-UP*.84
			var x:=u+e*side*(1.96+.41*sin(da*.164))
			var y:=v+f*side*(1.96+.41*sin(db*.164))
			if side==(1 if r.num in [1,2,4,6] else -1):
				culvert.quad(u,v,y,x,shade,UP)
				stone.quad(x,y,y-UP*1.37,x-UP*1.37,shade*.66,-e*side)
			else:
				stone.quad(u,v,y+UP*.29,x+UP*.29,shade*.53,UP)
				stone.quad(x+UP*.29,y+UP*.29,y-UP*1.56,x-UP*1.56,shade*.62,e*side)
		run+=db-da
		if db-last<53.+sin(index*2.14+r.num)*18. or db<53. or db>r.length-46.: continue
		last=db
		var side:=1 if cos(index*2.4+r.num)>.0 else -1
		var ring:=site._section(r,b,f,i,r.to in L.KEYS,pts[-1])
		var lo:=ring[8 if side>0 else 2]
		var hi:=ring[7 if side>0 else 3]
		var under:=ring[6 if side>0 else 4]
		var along:Vector3=r.tangents[i]
		var normal:Vector3=-f*side
		var foot:=lo+normal*.84-UP*.36
		var size:=.73+.41*(1.+cos(index*2.17))
		match r.num:
			0,1: _copper(foot,hi,along,normal,size,shade,index)
			2,3: _conch(foot,hi,along,normal,size,shade,index)
			4,5: _tears(under,hi,along,normal,size,shade,index)
			6,7: _hanging(foot,hi,along,normal,size,shade,index,r.num)
		index+=1
	stations[r.id]={"formations":index,"channel_m":snappedf(run,.01)}

func _copper(a:Vector3,top:Vector3,v:Vector3,n:Vector3,s:float,tint:Color,i:int) -> void:
	# 西井的断层向岩心逆倾，铜脉保持同一走向，断口错层。
	for j in 6:
		var t:=j/6.
		var p:=a.lerp(top,t*.91)
		var wing:=v*(2.8+s*1.93+.43*sin(i+j))
		var lip:=n*(.31+s*.78+.317*cos(j))+v*(.77*t)
		var dip:=UP*(.27+.55*t)
		var l:=p+lip-wing-dip
		var r:=p+lip+wing+dip
		var t2:=tint.lerp(Color(.65,.71,.77),.094*j)
		stone.quad(l,r,r+UP*.83-n*.31,l+UP*.62-n*.27,t2,n)
		stone.quad(l,r,r-n*3.-UP*.36,l-n*3.-UP*.34,t2*.69,-UP)
		stone.quad(l+UP*.62-n*.27,r+UP*.83-n*.31,r-n*2.+UP*.99,l-n*2.+UP*.88,t2*.83,UP)
		if j%2==0: brass.beam(l+n*.018,r+n*.021,.073,.051,tint,5)

func _conch(a:Vector3,top:Vector3,v:Vector3,n:Vector3,s:float,tint:Color,i:int) -> void:
	# 东侧回水冲出旋纹。以厚背骨连到洞壁，不放平面贴片。
	var root:=a.lerp(top,.48)-n*.43
	stone.beam(a-UP*1.2,root+UP*s,2.13*s,1.38*s,tint,8)
	var prev:=root
	for j in range(1,31):
		var t:=j/30.
		var theta:=t*TAU*1.64+i*.59
		var r:=s*(.34+2.26*t*t)
		var edge:=root+(v*cos(theta)+UP*sin(theta))*r+n*(s*1.07-.241*cos(2.*theta))
		pearl.beam(prev,edge,(.11+.332*t)*s,(.124+.332*t)*s,tint,5)
		if j%5==0:
			stone.beam(edge,edge-n*2.7,.285*s,.68*s,tint*.86,5)
		prev=edge

func _tears(a:Vector3,b:Vector3,v:Vector3,n:Vector3,s:float,tint:Color,i:int) -> void:
	# 北廊溶蚀垂帘。根部吃进穹顶，末端在步行带以外收尖。
	for j in 7:
		var t:=j/7.
		var root:=a.lerp(b,t*.74)+UP*.57+v*(j-3)*.91
		var point:=root-UP*(2.97+1.38*cos(j*2.14+i)+s*1.61)+v*(.219*sin(i+j))
		var ridge:=root.lerp(point,.72)+n*.314
		stone.beam(root,ridge,.86*s,.271*s,tint,7)
		pearl.beam(ridge,point,.271*s,.035,tint,6)
		if j in [1,4]: glow.beam(point,point-UP*.248,.085,.022,tint,6)

func _hanging(a:Vector3,top:Vector3,v:Vector3,n:Vector3,s:float,tint:Color,i:int,kind:int) -> void:
	for j in 4:
		var p:=a.lerp(top,.134*j)+v*((j-1.5)*1.46)+n*.72
		var up:=UP*(.38+s*.73)
		stone.beam(p-UP*1.76,p+up,1.94,.97,tint,7)
		if kind==6:
			for h in 4:
				var origin:=p+up*(h*.25)
				pearl.beam(origin,origin+UP*.14,1.31-h*.085,1.27-h*.083,tint,9)
		else:
			deco.drop("fan"+str((i+j*3)%8),p+up-UP*.128,atan2(n.x,n.z),s*1.34)

func _crossing(key:String) -> void:
	var c:Vector3=site.data.junctions[key]
	var mark:=Color("eba460") if key=="w_hub" else (Color("97e2c6") if key=="e_hub" else Color("8ecfea"))
	var count:=5 if key=="w_hub" else (7 if key=="e_hub" else 9)
	var apex:=c+UP*(27.31 if key=="n_hub" else 22.64)
	for j in count:
		var u:=TAU*j/count
		var v:=TAU*(j+1)/count
		var edge:=c+Vector3(cos(u),0,sin(u))*3.72+UP*8.38
		var next:=c+Vector3(cos(v),0,sin(v))*3.72+UP*8.38
		brass.beam(apex,edge,.073,.041,mark)
		stone.beam(edge,next,.34,.34,mark)
		var end:=edge-UP*(1.45+.52*cos(j*2.43))
		pearl.beam(edge,end,.48,.13,mark,9)
		glow.beam(end,end-UP*.44,.148,.061,mark,7)
		# 将吊灯的瓣数落到相应台心，抬头或低头均能辨出哪座分岔。
		var axis:=Vector3(cos(u),0,sin(u))
		var a:=c+UP*.024+axis*.84
		var b:=c+UP*.024+axis*3.74
		var q:=a.lerp(b,.31)
		var side:=axis.cross(UP)*.515
		pearl.quad(a,q+side,b,q-side,mark,UP)
		brass.beam(a,b,.031,.014,mark)
