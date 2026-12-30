from prepare import ROOT,PLAY,STREET,CHANGED,check,digest,guard,M
from pathlib import Path
import difflib

guard(4*M)
ref=ROOT/'source'
output=ROOT/'edited'
for p in CHANGED:
    (output/p).parent.mkdir(parents=True,exist_ok=True)
    (output/p).write_bytes((ref/p).read_bytes())

def put(rel,text):
    (output/rel).write_text(text,encoding='utf-8',newline='\n')

config=(ref/'project.godot').read_text('utf-8').replace('写实候选','灯穗港 · 潮木石岸').replace('Wanwei_GT_R5_Realism','Wanwei_Dengsui_7e4766e9')
put('project.godot',config)

join=STREET+'joinery.gd'
s=(ref/join).read_text('utf-8')
s=s.replace('vec2 p = k == 7 ? plan : UV;', '''vec2 p = k == 7 ? plan : UV;
	// 岛内米制坐标贯通平甲板和坡道，不随相机、原点重定位或网格拆分漂移。
	bool pier = k == 8 && plan.x > -96.01 && plan.x < -71.99 && abs(plan.y-64.) < 8.01;
	if (pier) { p = vec2(plan.x+96.,72.-plan.y); }''')
begin=s.index('\t\tvec2 st = p*vec2(.33,.55);')
end=s.index('\t\tif (k == 8) {',begin)
base=s[begin:end]
s=s[:begin]+'''\t\tif (k == 0) {
'''+''.join('\t'+z for z in base.splitlines(keepends=True))+'''\t\t} else {
'''+s[end+len('\t\tif (k == 8) {\n'):]
s=s.replace('\t\t\t// 长板顺坡。行与行错开半板，龙骨上落双排暗铜钉。','''\t\t\t// 桥头按半榀错缝，三组板长打散原先每两行重复的钉阵。其余桥面仍按原尺寸。
			vec3 wood;''')
s=s.replace('vec2 joint = vec2(p.x+mod(row,2.)*span*.5,p.y);','''float shift = mod(row,2.) * span * .5;
			float lot = hash21(vec2(row,57.));
			if (pier) {
				span = 1.5 * (2.+floor(lot*2.65));
				shift = 1.5 * floor(hash21(vec2(row,28.))*round(span/1.5)) - .5;
			}
			vec2 joint = vec2(p.x+shift,p.y);''')
s=s.replace('vec2 end = .5*repeat_m-inset;', '''vec2 end = .5*repeat_m-inset;
			if (pier) {
				// 码头尽端、坡脚和坡顶都留真实端缝，水边首板完整收口。
				end.x = min(end.x, min(min(p.x,abs(p.x-13.)),24.-p.x));
			}''')
s=s.replace('float seam = mix(.34,1.,fill.x*fill.y);','''float seam = mix(.34,1.,fill.x*fill.y);
			if (pier) {
				// 保持约 8 mm 的物理缝宽。远处只按一个像素内的覆盖率扣除亮度。
				vec2 cover = (1.-smoothstep(vec2(.0015),.009+.54*fw,end))*min(vec2(1.),.011/fw);
				seam = 1.-.69*max(cover.x,cover.y);
			}''')
s=s.replace('vec2 grain_uv = p*vec2(.267,.36)+vec2(board,.07*row);','''vec2 grain_uv = p*vec2(.267,.36)+vec2(board,.07*row);
			if (pier) {
				grain_uv += vec2(.31*lot,.59*board);
			}''')
s=s.replace('\t\t\tshade = .88+.08*bend+.08*wash+.05*lines;', '''\t\t\tshade = .88+.08*bend+.08*wash+.05*lines;
			if (pier) {
				float abeam = abs(plan.y-64.);
				float rail = p.x > 13. ? 4. : 8.;
				float shore = min(p.x,rail-abeam);
				float scuff = 1.-smoothstep(.52,2.85,abeam+.42*(wash-.5));
				float wet_edge = 1.-smoothstep(.06,1.44,shore + .54*(stain-.5) + .22*(wash-.5));
				float capillary = 1.-smoothstep(.01,.17+.11*bend,end.x);
				float soaked = clamp(wet_edge*(.69+.31*wash)+capillary*(.17+.26*salt),0.,1.);
				float scour = scuff*(.32+.52*bend+.16*wash)*(1.-soaked);
				col *= mix(vec3(1.),vec3(.59,.67,.71),soaked);
				col *= mix(vec3(.96,.95,.94),vec3(1.31,1.22,1.09),scour);
				rough -= .18*soaked+.13*scour;
				detail.rg = .5+(detail.rg-.5)*(1.-.31*scour);
				// 石灯座、系船柱与绳盘只在甲板局部形成贴地暗部，不叠加透明面。
				float lamp = length(vec2(plan.x+94.,abeam-4.3));
				float post_x = min(abs(plan.x+95.2),min(abs(plan.x+90.6),abs(plan.x+85.5)));
				float posts = length(vec2(post_x,abeam-6.15));
				float foot = min(lamp-.44,posts-.39);
				float contact = 1.-smoothstep(-.025,.285,foot);
				float spread = 1.-smoothstep(.01,.68,foot);
				float coil = length((plan-vec2(-94.96,67.69))*vec2(.93,1.15));
				float rope = smoothstep(.06,.19,coil)*(1.-smoothstep(.38,.54,coil));
				shade *= 1.-.39*contact-.14*spread-.23*rope;
				// 暗铜钉上的暖色反光与木端光泽分开。
				col = mix(col,vec3(.19,.126,.074),t*.74);
				rough = mix(rough,.32,t);
			}''')
s=s.replace('detail.rg = .5+(detail.rg-.5)*1.42;', '''detail.rg = .5+(detail.rg-.5)*1.42;
			if (p.x >= -72.01 && p.x < -64. && abs(p.y-64.) < 8.01) {
				// 潮气从坡口和两侧石缘内渗；石材暗部先吸水，棱角和常走的位置偏干。
				float abeam = abs(p.y-64.);
				float sea = min(p.x+72.,8.-abeam);
				float d = length(vec2(p.x+71.5,abeam-4.3))-.445;
				float toe = 1.-smoothstep(-.035,.23,d);
				float halo = 1.-smoothstep(.0,.85,d);
				float rim = (1.-smoothstep(.17,2.60,sea+1.31*(wash-.5)+.35*(fleck-.5)))*(1.-smoothstep(-68.,-64.,p.x));
				float pores = 1.-smoothstep(.20,.58,dot(stone,vec3(.27,.62,.11)));
				float path = (1.-smoothstep(.54,2.75,abeam+.43*(wash-.5)))*(1.-smoothstep(2.4,6.0,p.x+72.));
				float damp = clamp((rim+.38*halo)*(.39+.61*pores)*(1.-.37*path),0.,1.);
				col *= mix(vec3(1.),vec3(.48,.61,.67),damp);
				shade *= (1.-.42*toe-.17*halo)*(1.+.085*path);
				rough -= .19*damp+.07*path;
			}''')
# Soft amber reflected from the four actual paper lanterns. Distance is evaluated on the deck only.
s=s.replace('if ((k == 7 || k == 11) && night > .001) {','''if (night > .001 && (k == 7 || pier) && plan.x < -66. && plan.x > -96.1 && abs(plan.y-64.)<8.1) {
		vec2 delta = vec2(plan.x+(pier ? 94. : 71.5),abs(plan.y-64.)-3.47);
		float pool = max(0.,1.-dot(delta,delta)*.066);
		EMISSION = vec3(1.,.54,.20)*night*pool*pool*(.024+.135*col)*shade;
	}
	if ((k == 7 || k == 11) && night > .001) {''')
s=s.replace('EMISSION = vec3(1.,.62,.31)*night*pool*pool*(.028+.128*col);','EMISSION += vec3(1.,.62,.31)*night*pool*pool*(.028+.128*col);')
put(join,s)

dock=STREET+'dockyard.gd'
s=(ref/dock).read_text('utf-8')
s=s.replace('\t_gallery(host,network)','''\t# 余缆盘在南侧系船柱内缘，整盘留在六米登船净宽之外。
	_spare_warp(Vector3(-94.96,1.25,67.69))
	_gallery(host,network)''')
s+='''

# 四圈扁椭圆盘绳，最后顺着木铺面接回系船柱。截面的最低点与甲板相切。
func _spare_warp(center:Vector3) -> void:
	const STEPS:=112
	const SIDES:=6
	const R:=.030
	var line:=PackedVector3Array()
	for i in STEPS+1:
		var t:=float(i)/STEPS
		var a:=TAU*4.*t
		var r:=.152+.282*t
		line.append(center+Vector3(1.10*r*cos(a),R,.895*r*sin(a)))
	var start:=line[STEPS]
	var last:=Vector3(-94.89,1.25+R,69.83)
	for i in range(1,14):
		var t:=i/13.
		line.append(start.lerp(last,t)+Vector3(-.035*sin(PI*t),0.,0.))
	var base:=points.size()
	var along:=0.
	for i in line.size():
		var dir:Vector3=(line[mini(i+1,line.size()-1)]-line[maxi(i-1,0)]).normalized()
		var cross_axis:=dir.cross(Vector3.UP).normalized()
		if i>0: along+=line[i-1].distance_to(line[i])
		for j in SIDES:
			var a:=TAU*j/SIDES
			var radial:=Vector3.UP*cos(a)+cross_axis*sin(a)
			points.append(line[i]+radial*R)
			normals.append(radial)
			colors.append(CORD.lerp(INK,.18+.095*sin(along*57.+a*2.)))
			uv.append(Vector2(along,R*a))
			craft.append(Vector2(LINEN,0))
			if i>0:
				var prev:=base+(i-1)*SIDES
				var left:=prev+j
				var right:=prev+(j+1)%SIDES
				indices.append_array([left,right,left+SIDES,right,right+SIDES,left+SIDES])
'''
put(dock,s)

patch=''
for p in sorted(CHANGED):
    a=(ref/p).read_text('utf-8').splitlines(keepends=True)
    b=(output/p).read_text('utf-8').splitlines(keepends=True)
    patch+=''.join(difflib.unified_diff(a,b,fromfile='a/'+p,tofile='b/'+p,n=4))
(ROOT/'harbor.patch').write_text(patch,'utf-8',newline='\n')
print('Source set and patch ready',len(patch),'characters')