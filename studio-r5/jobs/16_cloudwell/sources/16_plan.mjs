// 岛内位置减去出生点，单位为米。只在模块根下的视图节点上加回一次。
export const origin = [-8192, -228, -4096]
export const gates = {
  D16_17: [[2048, -36, -544], [1, 0, 0]],
  D16_21: [[672, -48, 2048], [0, 0, 1]]
}
export const arch = [[-6,0],[-6,7],[-4,9],[0,10],[4,9],[6,7],[6,0]]
export const add = (a,b) => a.map((v,i) => v+b[i])
export const sub = (a,b) => a.map((v,i) => v-b[i])
export const scale = (a,t) => a.map(x => x*t)
export const mix = (a,b,t) => add(scale(a,1-t),scale(b,t))
export const norm = a => Math.hypot(...a)
export const unit = a => scale(a,1/(norm(a) || 1))
export const cross = (a,b) => [a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]
export const dot = (a,b) => a.reduce((s,x,i) => s+x*b[i],0)
export const dist = (a,b) => norm(sub(a,b))
export const up = [0,1,0]
export const side = a => unit(cross(up,a))
export const rounded = p => p.map(x => +x.toFixed(4))
export const length = a => a.slice(1).reduce((s,p,i) => s+dist(a[i],p),0)
export const mid = (a,b) => mix(a,b,.5)
export const vec = a => 'Vector3('+a.map(x => +x.toFixed(5)).join(', ')+')'
export function sampler(seed) {
  return (lo=0, hi=1) => {
    seed = (Math.imul(seed,1664525)+1013904223)>>>0
    return lo+(hi-lo)*seed/4294967296
  }
}
// 一条控制线只在拐弯处增加密度，冻结接应段另建固定截面。
function curve(p, step=12) {
  const a=[]
  for (let i=1;i<p.length;i++) {
    const u=p[i-2]??p[i-1], v=p[i-1], w=p[i], x=p[i+1]??w
    const n=Math.max(1,Math.ceil(dist(v,w)/step))
    for (let j=0;j<n;j++) {
      const t=j/n,t2=t*t,t3=t2*t
      a.push(rounded(v.map((y,k)=>.5*(2*y+(-u[k]+w[k])*t+
        (2*u[k]-5*y+4*w[k]-x[k])*t2+(-u[k]+3*y-3*w[k]+x[k])*t3))))
    }
  }
  return a.concat([p.at(-1)])
}
const eastKeys=[
  [41,-11,-59],[74,-11.2,-59],[156,-15,-104],[210,-19,-202],[309,-25,-261],
  [414,-26,-245],[535,-24,-184],[657,-28,-189],[806,-32,-274],[870,-32,-378],
  [958,-36,-423],[1089,-37,-401],[1216,-40,-434],[1298,-43,-530],[1442,-47,-573],
  [1540,-47,-540],[1640,-42,-469],[1727,-40,-477],[1873,-36,-552],[1940,-36,-558],
  [1994,-36,-544],[2032,-36,-544]]
const southKeys=[
  [0,0,0],[0,0,20],[36,-1,99],[123,-7,187],[139,-12,305],[97,-18,440],[94,-24,536],
  [162,-23,663],[271,-24,727],[389,-29,761],[455,-29,853],[463,-32,972],[413,-35,1088],
  [424,-34,1194],[506,-36,1312],[623,-39,1384],[700,-42,1483],[702,-47,1571],
  [633,-51,1726],[623,-50,1822],[659,-48,1921],[672,-48,1985],[672,-48,2032]]
const crossKeys=[
  eastKeys[10],[956,-36,-370],[1034,-40,-282],[1079,-44,-146],[1041,-48,-22],
  [929,-56,87],[820,-55,129],[728,-53,229],[680,-49,361],[684,-44,484],[750,-40,633],
  [764,-36,732],[703,-31,815],[584,-29,857],southKeys[10]]
const east=curve(eastKeys), south=curve(southKeys), cut=curve(crossKeys)
for (const p of east) if(p[0]>=1994) p[2]=-544
for (const p of south) {
  if(p[2]>=1985){p[0]=672;p[1]=-48}
  if(p[2]<=20) p[0]=p[1]=0
}
export const stairs = [-2,-5,-8,-11].map((h,i)=>[0,h,-20-13*i])
const main=[[0,0,0],[0,0,-12],...stairs.flatMap(([x,y,z])=>[[x,y,z+3],[x,y,z],[x,y,z-3]]),[0,-11,-67]]
const dry=main.slice(1).map(([_,h,z])=>[41,h,z])
const west=[[-25,0,-9],[-25,0,-30],[-25,0,-47],[-25,0,-70],[-16,-1.5,-83],
  [0,-4.3,-86],[19,-7.5,-83],[36,-10,-76],[41,-11,-68],[41,-11,-59]]
const ford=[[0,-11,-67],[-15,-11,-67],[-23,-10,-59],[-25,-9,-47],[-35,-8,-39],
  [-46,-6.4,-31],[-46,-4,-19],[-39,-1.6,-10],[-32,0,-9],[-25,0,-9]]
const top=[[-25,0,-9],[-12,0,-9],[0,0,-9],[18,0,-9],[41,0,-9],[41,0,-12]]
const rows=stairs.map(([x,y,z])=>[[-11.8,y,z],[0,y,z],[8,y,z],[20,y,z],[32,y,z],[41,y,z],...(z===-33?[[52.5,y,z]]:[])])
export const roads={east,south,cut,main,dry,west,ford,top,...Object.fromEntries(rows.map((p,i)=>['p'+i,p]))}
export const places=[[-7.8,0,-9],[-7.8,-2,-20],[-7.8,-5,-33],[-7.8,-8,-46],[-7.8,-11,-59],[48,-5,-33]]
export const stories=[
  ['接回断槽',[1.24,0,-11],'两道旧榫正对着水声。把半片竹瓦扣进麻绳。'],
  ['挑水人的歇肩席',places[0],'席上两只缺釉碗，一只沾着新落的谷壳。'],
  ['验水尺',places[1],'尺痕只黑到第三格。水满一格，下一道闸才听见。'],
  ['轮灌坊',places[2],'轮叶换过两次，老轴上还箍着去年的藤。'],
  ['晾穗棚',places[3],'晒架下压着一把留给来年发芽的青穗。'],
  ['蒸第一笼饭',places[4],'甑缝透亮，锅里还温着半瓢水。'],
  ['留种楼',places[5],'两种竹筒，一种收细谷，一种等来年开春。'],
  ['背水人的绳结',[-22,0,-9],'沿绳摸到第七个结，就该换肩了。'],
  ['望井桥',[-25,0,-47],'挑担的从上面走，赤脚的从下面走。'],
  ['洗脚滩',[-25,-9,-47],'一对捣衣杵搁在岸边，水线以下的石头被磨圆了。'],
  ['回水瓮',[0,-11,-66],'余水收在瓮里，旱天也能续上第一甑。'],
  ['晒鱼笠',[41,-8,-46],'笠边缝着一圈鱼线，雨大了拿它挡在谷筐上。'],
  ['分粮牌',[41,-11,-59],'东去看石花，回头循暖灯找粥。']
]
export const fields=stairs.flatMap(([_,h,z],r)=>[0,1,2].map(c=>({
  id:3*r+c,level:r,center:[8.5+c*12,h,z-6.1],interaction:[8.5+c*12,h,z-1.35],
  lag:556+c*534+r*40,fill:3500+r*210+c*110
})))
export const period = 6250
export const gds = obj => Array.isArray(obj) ?
  (obj.length===3 && obj.every(Number.isFinite) ? vec(obj) :
    '['+obj.map(gds).join(', ')+']') :
  obj && typeof obj==='object' ? '{'+Object.entries(obj).map(([k,v])=>JSON.stringify(k)+': '+gds(v)).join(', ')+'}' :
  JSON.stringify(obj)
export function planText() {
  return `# 编辑 sources/16_plan.mjs 后重建本文件。
extends RefCounted

const SPAWN := Vector3(-8192, -228, -4096)
const BACK := Vector3(0, 0, 7)
const GATES := ${gds(gates)}
const ARCH := ${gds(arch)}
const PLACES := ${gds(places)}
const PERIOD := ${period}
const STORIES := [
	${stories.map(gds).join(',\n\t')}
]
const FIELDS := [
	${fields.map(gds).join(',\n\t')}
]
const ROADS := {
${Object.entries(roads).map(([k,a])=>'\t"'+k+'": [\n\t\t'+a.map(vec).join(',\n\t\t')+'\n\t]').join(',\n')}
}

static func inside(p: Vector3) -> bool:
	return p.x >= -10240.0 and p.x < -6144.0 and p.z >= -6144.0 and p.z < -2048.0 and p.y >= -680.0 and p.y < -96.0

static func cell(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x + 16384.0) / 256.0), floori((p.z + 16384.0) / 256.0))
`
}
