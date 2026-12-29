// 八园食笺、糕印、岸石、桥下与屋身的第二道细作。可从两份原始测绘目录独立重做。
import {readFileSync} from 'node:fs'
import {store} from './44_freeze.mjs'
import {blob,read,decode,grid,transform} from '../tools/44_geometry.mjs'
import {strict as check} from 'node:assert'
import {Carve,M,up,east,south,zero,add,sub,mul,dot,len,unit,mix,yaw,place,polar,tau} from './44_carve.mjs'

const out=new URL('../../project/districts/glass_deep/44_mirrorcourt/library/',import.meta.url)
const plan=JSON.parse(readFileSync(new URL('44_plan.json',out)))
const catalog=JSON.parse(readFileSync(new URL('44_catalog.json',out)))
const soil=grid()
for(const [group,chunks] of [['ground',plan.chunks],['tide',read('tide').chunks]]) {
  const terrain=blob(group)
  for(const c of chunks)if(!['shell','water'].includes(c.kind))soil.addMesh(decode(terrain,c),c.kind)
}
const arch=grid()
arch.addMesh(decode(blob('forms'),catalog['44_moon'].lod[0]),'石券')
const details={catalog:{},change:[],add:[],boxes:[],stories:[],craft:[],retire:[],retireBoxes:[]}
const blobs=[Buffer.from('M44G')]
let offset=4
function model(code,name,use,make) {
  check.ok(!details.catalog[code] && !catalog[code] && code.startsWith('44_'))
  const entry={name,use,lod:[],boxes:[]}
  details.catalog[code]=entry
  for(let k=0;k<3;k++) {
    const tool=new Carve(k)
    make(tool,k)
    if(!k)Object.assign(entry,{sockets:tool.pins,materials:[...tool.surfaces].sort(),groups:[...new Set(tool.groups)]})
    const {blob,span}=tool.pack()
    check.ok(span.triangles>0 && (k===0 || span.triangles<entry.lod[k-1].triangles),code+' 简化层无效')
    entry.lod.push({...span,offset,inlay:true})
    blobs.push(blob)
    offset+=blob.length
  }
  console.log(code.padEnd(18),name,entry.lod.map(a=>a.triangles).join('/'))
}
const row=id=>plan.props.find(r=>r.id===id)
function put(m,p,a=0,scale=1,id='',extras={}) {
  check.ok(catalog[m] || details.catalog[m],m)
  const prop={m,p,a,s:Array.isArray(scale)?scale:[scale,scale,scale],...extras}
  if(id)prop.id=id
  details.add.push(prop)
  return prop
}
function change(r,params) {
  const ix=plan.props.indexOf(r)
  check.ok(ix>=0)
  details.change.push({i:ix,m:r.m,was:r.p,set:params})
}
function hulls(m,p,a,s) {
  const scale=Array.isArray(s)?s:[s,s,s]
  return catalog[m].boxes.map(([v,d,angle])=>[
    place(p,v.map((n,i)=>n*scale[i]),a),d.map((n,i)=>n*scale[i]),a+angle,m])
}
// 移除重叠建筑时连同整套原碰撞一起撤下。按型号、原尺寸、角度和米制坐标反查，不靠数组序号猜测。
function retire(r) {
  const i=plan.props.indexOf(r)
  check.ok(i>=0 && !details.retire.includes(i))
  details.retire.push(i)
  if(r.m==='44_lantern')return
  for(const [v,d,angle,m] of hulls(r.m,r.p,r.a,r.s)){
    const match=plan.boxes.findIndex(([p,size,a,code])=>m===code && len(sub(p,v))<.00003 && len(sub(size,d))<.00003 && Math.abs(angle-a)<.00003)
    check.ok(match>=0 && !details.retireBoxes.includes(match),'旧碰撞不能唯一定位 '+m+' '+v)
    details.retireBoxes.push(match)
  }
}
function real(m,p,a=0,s=1,extra={}){
  put(m,p,a,s,'',extra)
  details.boxes.push(...hulls(m,p,a,s))
}
function near(m,p) {
  const choices=plan.props.filter(o=>o.m===m).sort((a,b)=>len(sub(a.p,p))-len(sub(b.p,p)))
  check.ok(choices.length && len(sub(choices[0].p,p))<.5,m+' '+p)
  return choices[0]
}
const colors=['7/a5b969','8/f6ae36','7/f46e85','7/579650','7/337357','8/8e3542','8/ffddaa','8/f08227']
const ornaments=['莲子破心','桂花含露','雪梅渍蜜','三叶竹青','卷尖茶芽','双荚红豆','白杏分月','橘皮回纹']
const craft=[
  ['剥去青衣，留半点莲心','莲心说「怕苦的那位，还认得我吗？」'],
  ['把桂花筛进檐下的清露','桂露说「我替茶娘存了一场细雨。」'],
  ['抿去盐霜，点入新梅酿','梅酿说「最后一瓣，留给还没回来的春天。」'],
  ['沿竹叶脉压一道青纹','竹青说「笺上写着，别等凉了才吃。」'],
  ['碾茶入米，抖去粗梗','茶末说「他们爱喝的浓淡，我都记得。」'],
  ['借木槌的三拍收豆沙','红豆说「远近都能听见这声开席。」'],
  ['剖开杏仁，朝两面排月','白杏说「上头一瓣，水里一瓣。」'],
  ['卷起橘皮，淋上北来的蜜','橘蜜说「走再远，也有人给我留一双筷子。」']
]
details.craft=craft
function stamp(t,i) {
  const mat=colors[i], n=t.n3(14,9,6)
  t.group(ornaments[i]); t.pin('米糕花印基面',zero)
  const seed=(p,s,c=mat,a=0)=>t.bead(p,s,c,a,n,t.n3(7,5,3))
  if(i===0) {
    for(let j=0;j<3;j++) {
      const a=j*tau/3+.4
      seed(polar(a,.026,.012),[.025,.014,.014],mat,-a)
      if(t.l<2)seed(polar(a,.029,.023),[.012,.005,.004],'7/677f3e',-a)
    }
    if(!t.l)for(let j=0;j<3;j++)t.leaf(polar(j*tau/3,.016,.005),polar(j*tau/3,.054,.008),.018,.012,'7/cdd689',.35)
  }
  if(i===1 || i===2) {
    const blossoms=i===1?t.n3(5,3,3):1
    for(let j=0;j<blossoms;j++){
      const at=blossoms===1?[0,.015,0]:polar(tau*j/blossoms,.038,.009)
      const count=i===1?4:5,r=i===1?.014:.033
      for(let b=0;b<count;b++){
        const a=tau*b/count+j*.6
        t.leaf(at,polar(a,1.84*r,r*.39),r*.71,r*.3,mat,.46)
        if(!t.l)t.cord([at,add(at,polar(a,r*.56,r*.47)),add(at,polar(a,r,r*.5))],.0013,'8/ffd59d',4)
      }
      seed(add(at,[0,.003,0]),[r*.39,r*.27,r*.39],'8/efb72e')
    }
  }
  if(i===3 || i===4) {
    const a=i===3?.045:1.81
    const start=polar(a+Math.PI,.049,.003)
    for(let j=-1;j<=1;j++) {
      const d=polar(a+j*(i===3?.665:.39),i===3?.12:.107,.008+j*.005)
      t.leaf(start,d,i===3?.015:.022,i===3?.012:.025,mat,i===3?-.41:1.05)
      if(t.l<2)t.cord([start,add(mix(start,add(start,d),.52),[0,i===3?.012:.025,0]),add(start,d)],.0016,'7/d3cf72',5)
    }
  }
  if(i===5||i===6){
    for(const s of [-1,1]){
      const p=[s*.029,.015,s*.014]
      if(i===5){
        seed(p,[.032,.016,.02],mat,s*.75)
        if(t.l<2)seed(add(p,[0,.014,0]),[.014,.003,.004],'8/e5b089',s*.75)
      }else{
        t.leaf([p[0],.004,p[2]-.063],[s*.009,.004,.113],.027,.021,mat,.26)
        if(t.l<2) for(let j=-1;j<=1;j++)t.cord([[p[0],.007,p[2]-.054],[p[0]+j*.015,.026,p[2]-.014],[p[0]+s*.009,.011,p[2]+.042]],.0013,'8/eaaa6e',4)
      }
    }
  }
  if(i===7){
    const points=Array.from({length:t.n3(41,23,13)},(_,j)=>j/(t.n3(41,23,13)-1))
    t.cord(points.map(t=>polar(t*12,.015+.055*t,.013+.006*Math.sin(9*t))),.009,mat)
    if(t.l<2)t.cord(points.map(t=>polar(t*12,.015+.055*t,.02+.006*Math.sin(9*t))),.003,'8/ffcf7b')
    t.leaf([-.018,.012,0],[-.051,.021,.038],.018,.017,M.leaf,.64)
  }
  // 各味底面归零。薄瓣的蒂端与瓷盏、糕模、糕体用同一接触基准。
  const low=Math.min(...t.v.map(q=>q[1]))
  t.v=t.v.map(q=>[q[0],q[1]-low,q[2]])
}
for(let i=0;i<8;i++){
  model('44_taste_'+i,ornaments[i],'手捧糕点、席面和食笺共用的立体点心饰件',t=>stamp(t,i))
}
model('44_letter','卷边食笺与青瓷小样','园席旁可读的旧笺，承托各园实物配料',t=>{
  t.group('翘纸与蜡封')
  const rows=[]
  for(let j=0;j<=t.n3(7,4,2);j++){
    const v=j/t.n3(7,4,2)
    rows.push(Array.from({length:t.n3(19,11,7)},(_,i)=>{
      const u=i/(t.n3(19,11,7)-1)
      return [(u-.5)*.333,.001+.018*Math.pow(Math.abs(2*u-1),7)+.003*Math.sin((u+v)*8)**2,(v-.5)*.22]
    }))
  }
  t.sheet(rows,M.paper,[.333,.22])
  for(const s of [-1,1]){
    t.rod([s*.161,.018,-.115],[s*.161,.018,.115],.009,M.teak)
    if(!t.l)for(const z of [-.111,.106])t.rod([s*.161,.018,z],[s*.161,.018,z+.008],.011,M.bronze)
  }
  t.group('掌中莲盏')
  t.lathe([.042,.002,0],[[0,.058],[.006,.061],[.017,.084],[.027,.092],[.029,.086],[.011,.068],[.011,.006]],M.celadon,t.n3(33,20,10),up,1,a=>1+.036*Math.cos(a*8))
  if(t.l<2){
    t.ring([.042,.03,0],.089,.0013,M.gold)
    for(let i=0;i<3;i++){
      const x=-.125+i*.024
      for(let j=0;j<4;j++){
        const z=-.085+j*.031
        t.rod([x,.007,z],[x,.007,z+.012+.004*((j+2*i)%3)],.002,M.ink,.0013,4)
      }
    }
    t.lathe([-.108,.006,.075],[[0,.018],[.003,.019]],M.lacquer,9)
  }
  t.pin('配料',[.042,.013,0]); t.pin('笺底',zero)
})
model('44_oar','桥下收桨架','桥下桨架、榫销和系船绳，留给晚归的采莲人',t=>{
  for(const x of [-.76,.67]){
    t.group('木架桨叉')
    t.lathe([x,0,0],[[0,.109],[.044,.11],[.08,.068],[.463,.052],[.473,.059]],M.oak)
    t.rod([x,.363,-.01],[x,.569,-.119],.04,M.teak)
    t.rod([x,.363,-.01],[x,.569,.119],.04,M.teak)
    if(!t.l)t.ring([x,.109,0],.066,.011,M.bronze)
  }
  t.group('桨叶与压绳')
  t.rod([-1.26,.522,0],[.857,.522,0],.034,M.teak,.042)
  t.lathe([.621,.522,0],[[0,.048],[.24,.106],[.751,.14],[.865,.114],[.914,.036]],M.teak,t.n3(24,14,8),east,.24)
  if(t.l<2){
    t.rod([-1.291,.522,-.103],[-1.291,.522,.103],.027,M.oak)
    t.cord([[.58,.534,0],[.95,.549,0],[1.411,.553,0]],.013,M.oak)
    t.cord([[-.731,.521,.04],[-.613,.4,.12],[-.557,.014,.03],[-.382,.009,.02]],.013,M.paper)
    for(let i=0;i<t.n3(7,4,2);i++)t.ring([-.292+i*.025,.016,0],.139-i*.012,.009,M.paper)
    for(let j=0;j<5;j++)t.ring([-.813+j*.023,.522,0],.038,.008,M.thread,east)
  }
  t.pin('系船',[-.762,.515,0]);t.pin('足',zero)
})
model('44_shellcoat','风吹莲衣','石孔下留下的半片莲房，薄壁和籽孔可从侧面观看',t=>{
  t.group('干莲壳')
  const n=t.n3(19,12,7)
  const rows=[[.016,.049],[.083,.118],[.102,.145],[.116,.141],[.094,.127],[.034,.054]].map(([h,r])=>Array.from({length:n+1},(_,i)=>{
    const a=(i/n-.5)*3.79
    return polar(a,r*(1+.061*Math.sin(9*a)),h+.01*Math.cos(7*a))
  }))
  t.sheet(rows,'7/9a743e',[.526,.235])
  for(let j=0;j<t.n3(6,4,2);j++)t.ring(polar(-1.56+j*3/t.n3(6,4,2),.098,.082),.018,.004,'7/c29653')
  t.cord([[.047,.058,0],[.01,.011,0],[-.146,.011,.036]],.011,'7/736134')
  t.pin('壳脚',zero)
})
model('44_sill','滴水石与铜莲钱','雨脚石由深浅两列收边，留半个铜花心指向入园方向',t=>{
  t.group('错缝滴水石')
  for(let i=0;i<4;i++) for(let j=0;j<2;j++){
    const x=(i-1.5)*.71
    t.cutStone([x,.007,j*.211-.105],[.705,.014,.205],.005,(i+j)%2?M.slate:M.dark)
  }
  t.group('螺钿莲纹')
  t.ring([0,.015,0],.166,.005,M.bronze)
  for(let i=0;i<t.n3(8,8,4);i++){
    const a=tau*i/t.n3(8,8,4)
    t.leaf(polar(a,.021,.016),polar(a,.116),.027,.003,i%2?M.inlay:M.gold)
  }
  if(t.l<2)for(let j of [-1,1])t.rod([j*.245,.014,0],[j*1.365,.014,0],.004,M.verdigris)
  t.pin('石底',zero)
})
model('44_buttress','分水墩驳脚','从水底岩台承接桥墩，台阶尺度随水深变化',t=>{
  t.group('叠砌石趾')
  const n=t.n3(14,10,8)
  t.lathe(zero,[[0,2.274],[.19,2.223],[.2,2.118],[.88,1.996],[.937,2.024],[1,1.926]],M.slate,n,up,.55,a=>1+.023*Math.cos(7*a))
  for(let i=1;i<t.n3(6,4,2);i++){
    const y=i/t.n3(6,4,2),r=2.214-.149*y
    t.lathe([0,y,0],[[0,r],[.033,r+.006]],i%2?M.dark:M.moss,n,up,.54,undefined,false)
  }
  t.pin('落岩',zero);t.pin('墩底',up)
})
model('44_skirt','路灯石座','路肩上沉入坡面的略收分灯础',t=>{
  t.group('抹角压脚')
  t.lathe(zero,[[-.436,.625],[-.135,.57],[-.079,.587],[-.024,.574],[.003,.536]],M.slate,t.n3(18,12,6))
  if(t.l<2)t.ring([0,-.055,0],.571,.014,M.dark)
  t.pin('灯座',zero)
})
model('44_archshoe','月洞门侧基','两侧灰墙下方的外挑压脚和沉入山石的柱础',t=>{
  t.group('石基与过水槽')
  for(const s of [-1,1]){
    const x=s*3.166
    t.cutStone([x,-.94,0],[2.99,1.872,1.093],.08,M.shale)
    t.cutStone([x,-.173,0],[2.996,.354,1.186],.032,M.slate)
    if(t.l<2){
      for(const z of [-.55,.55])t.rod([s*1.76,-.063,z],[s*4.613,-.063,z],.049,M.bone)
      for(let i=0;i<t.n3(5,2,0);i++)t.cutStone([s*(1.925+i*.609),-.331,.59],[.448,.106,.117],.014,M.dark)
    }
  }
  t.pin('墙底',zero)
})
model('44_hook','悬灯短链','灯罩与檐梁间的吊链，按挂点间距调整',t=>{
  t.group('铜叶环扣')
  t.rod(zero,up,.008,M.bronze,.012)
  for(let k=0;k<t.n3(7,4,2);k++)t.ring([0,(k+.5)/t.n3(7,4,2),0],.027,.005,M.gold,k%2?east:south)
  t.pin('灯钩',zero);t.pin('落梁',up)
})
model('44_lintel','榫扣八味门额','八园门额与承帘抱箍，正中嵌本园点心的立体花印',t=>{
  t.group('卷云横枋')
  t.cutStone([0,0,-.058],[2.628,.424,.133],.035,M.oak)
  for(const side of [-1,1]){
    t.rod([-.998,side*.183,.011],[.998,side*.183,.011],.013,M.bronze)
    for(const x of [.683,.953,1.214]){
      const v=x*side
      t.bead([v,0,.012],[.044,.045,.017],M.gold,0,t.n3(10,7,4),t.n3(6,4,3))
      if(t.l<2)t.ring([v,0,.011],.068,.008,M.bronze,south)
    }
    if(!t.l)for(const d of [-1,1]){
      const thread=Array.from({length:18},(_,j)=>{
        const x=j/17
        return [side*(.383+x*.888),d*(.106+.033*Math.sin(x*tau*2)),.017]
      })
      t.cord(thread,.008,M.verdigris)
    }
    t.group('承帘抱箍')
    const x=side*1.526
    t.rod([x,-.286,-.157],[x,-.286,-.014],.031,M.bronze)
    t.rod([x,-.286,-.014],[x,-.423,-.014],.018,M.bronze)
    t.ring([x,-.424,-.014],.042,.012,M.gold,east)
  }
  t.group('菱花食印')
  t.lathe([0,0,-.057],[[0,.324],[.083,.342],[.103,.309],[.113,.286]],M.lacquer,t.n3(48,24,16),south,1,a=>1+.036*Math.cos(8*a))
  t.ring([0,0,.055],.275,.011,M.gold,south)
  t.lathe([0,0,.052],[[0,.258],[.008,.251]],M.ink,t.n3(36,20,10),south)
  t.pin('合梁',[0,0,-.124],[0,0,-1])
  t.pin('花印',[0,0,.059],south)
})
model('44_cattail','荷埠双生灯草','路缘低草、小卵石与苔，随近景档拆卸',t=>{
  t.group('潮线细砾')
  for(let j=0;j<t.n3(11,6,3);j++){
    const r=.045+.047*(1+Math.sin(17*j))
    const x=.53*Math.cos(j*2.4),z=.154*Math.sin(j*1.8)
    t.bead([x,0,z],[r,.48*r,.72*r],j%3?M.slate:M.moss,j*1.11,t.n3(7,6,4),t.n3(4,3,3))
  }
  t.group('灯心草')
  for(let i=0;i<t.n3(27,14,6);i++){
    const base=[.46*Math.sin(i*4.95),-.016,.132*Math.cos(11*i)]
    const a=2.4*i
    t.leaf(base,polar(a,.121+.045*Math.cos(8*i),.142+.097*Math.sin(6*i)),.012,.041,i%5?M.leaf:'7/a9ac58',.75)
    if(i%7===0 && t.l<2){
      const end=add(base,polar(a,.066,.32+.053*Math.sin(i)))
      t.rod(base,end,.004,'7/476933',.003)
      t.bead(end,[.014,.051,.014],'7/885339')
    }
  }
  t.pin('土根',zero)
})

// 归席案面净区 x [-0.65, 0.81]，四列两行糕碟外缘与两侧茶具相离。
const table=row('table_home')
change(near('44_tray',[7.049,.805,4.358]),{p:add(table.p,[-1.082,.805,0])})
change(near('44_tea',[7.043,.825,4.254]),{p:add(table.p,[-1.082,.82502,.003]),a:Math.PI*.5})
for(const s of [-1,1])change(near('44_cup',[9.07,.805,4.354+s*.296]),{p:add(table.p,[1.15,.805,s*.271])})
put('44_oar',[8.327,-2.4,-24.593],0,1,'story_oar')
details.boxes.push([[8.455,-2.086,-24.593],[2.836,.641,.278],0,'44_oar'])
put('44_shellcoat',[-5.917,0,-3.173],-.486,1,'story_coat')
put('44_sill',[0,0,-4.746],0,1.064,'pier_coin')
put('44_sill',[0,0,-42.374],Math.PI,1,'north_coin')
// 悬链要实际穿入起伏的顶壳。保留原吊杆与玉轮的相对尺寸。
change(row('crown'),{p:[19,44.23,-108]})
for(let i=0;i<8;i++){
  const court=plan.courts[i]
  const at=p=>place(court.p,p,court.yaw)
  const meal=row('table_'+i)
  // 漆盘的长把手顺桌宽摆放，盘沿避开可挪碟的整片范围，瓶足落在盘面正中。
  const tray=near('44_tray',at([-8.877,.805,-.027]))
  const bouquet=near('44_vase',at([-8.944,.827,.022]))
  change(tray,{p:place(meal.p,[-1.007,.805,0],meal.a),a:meal.a+Math.PI*.5})
  change(bouquet,{p:place(meal.p,[-1.007,.827,0],meal.a)})
  put('44_lintel',at([0,3.19,4.211]),court.yaw,1,'lintel_'+i,{col:i})
  put('44_taste_'+i,at([0,3.19,4.270]),court.yaw,2.84,'crest_'+i,{tilt:Math.PI*.5})
  const note=place(meal.p,[.944,.805,.302],meal.a)
  put('44_letter',note,meal.a,1,'letter_'+i)
  put('44_taste_'+i,place(note,[.042,.013,0],meal.a),meal.a,.78,'sample_'+i)
  change(near('44_basket',at([4.039,.891,-1.712])),{id:'basket_'+i})
  // 入室与转身均能读到桌沿的食笺。保留各园的盏、壶、梅瓶和真实底座。
  put('44_sill',at([0,0,4.784]),court.yaw,.948,'sill_'+i)
  put('44_sill',at([0,0,-4.765]),court.yaw+Math.PI,.898,'rear_'+i)
  put('44_hook',row('bell_'+i).p,court.yaw,[1,.307,1])
  for(const side of ['l','r']){
    const r=row('lamp_'+i+'_'+side)
    put('44_hook',r.p,r.a,[1,.349,1])
  }
  // 左手窗内的梅枝可能扫入开启扇，移到屏风侧边。
  const vase=near('44_vase',at([-4.85,0,2.297]))
  change(vase,{p:at([-5.37,0,-.72]),id:'bough_'+i})
  details.boxes.push([at([-5.37,.394,-.72]),[.465,.788,.465],court.yaw,'44_vase'])
  const kitchen=row('prep_'+i)
  put('44_taste_'+i,place(kitchen.p,[-.111,.959,.039],kitchen.a),kitchen.a,.85,'taste_'+i)
  for(const x of [-5.482,5.491])for(const z of [4.564,-4.492]){
    put('44_cattail',at([x,0,z]),court.yaw+.18*Math.sin(x+z+i),.798+.057*(i%3),'',{extra:true})
  }
}
// 与原有计数一一对应。叙事名称由题签显示，正文随读档保留阅读进度。
details.stories=plan.stories.map(a=>a.slice())
details.stories[3][0]=[8.327,-1.751,-24.51]
details.stories[4][0]=[0,1,-45.5]
for(let i=0;i<8;i++){
  const m=row('table_'+i)
  details.stories[5+i][0]=place(m.p,[.944,1.027,.33],m.a)
}
for(const r of plan.props){
  if(r.m==='44_rail' && r.p[1]>0) {
    // 折桥坡面由两块不共面三角拼接。将整段栏脚与原碰撞一起嵌入压边石 8 毫米。
    const offset=[0,-.008,0]
    const hull=plan.boxes.findIndex(([p,,a,m])=>m===r.m && len(sub(add(r.p,[0,.454,0]),p))<.00001 && Math.abs(a-r.a)<.00001)
    check.ok(hull>=0 && !details.retireBoxes.includes(hull))
    details.retireBoxes.push(hull)
    const [p,d,a,m]=plan.boxes[hull]
    details.boxes.push([add(p,offset),d,a,m])
    change(r,{p:add(r.p,offset)})
  }
  if(r.m==='44_bamboo' && r.extra) {
    const roots=Array.from({length:7},(_,j)=>transform(r,[.37*Math.cos(2.39996*j),0,.36*Math.sin(2.39996*j)]))
    const next=Math.min(...roots.map(p=>soil.hits(p)[0].y))-.028
    if(next<r.p[1])change(r,{p:[r.p[0],next,r.p[2]]})
  }
  if(r.m==='44_shore'){
    if(r.p[0]===-6 && r.p[2]===-4.91)change(r,{p:[-6,0,-4.422],a:3.101})
    if(r.p[1]<-.01){
      const side=x=>soil.hits(transform(r,[x,0,0]))[0].y
      const pitch=Math.atan2(side(.88)-side(-.88),1.76*r.s[0])
      const dy=Math.min(...[-.88,-.46,0,.46,.88].map(x=>side(x)-x*r.s[0]*Math.sin(pitch)))-.037
      check.ok(Math.abs(pitch)<.35 && Math.abs(dy-r.p[1])<.7)
      change(r,{p:[r.p[0],dy,r.p[2]],pitch})
    }
  }
  if(r.m==='44_crag'){
    const foot=soil.hits(r.p)[0]
    if(foot.gap>.05)change(r,{p:[r.p[0],foot.y-1.17,r.p[2]]})
  }
  if(r.m==='44_pier'){
    const h=r.p[1]+5.258
    put('44_buttress',[r.p[0],-5.258,r.p[2]],r.a,[1,h,1])
  }
  if(r.m==='44_beacon' && r.p[1]<-.08)put('44_skirt',r.p,r.a)
  if(r.m==='44_moon' && r.p[2]===-75.25)put('44_archshoe',r.p,r.a,[1,2.84,1])
  if(r.m==='44_moon' && r.p[1]<-.01){
    put('44_archshoe',r.p,r.a,r.s)
    const bell=near('44_windbell',add(r.p,[1.63,3.454,.048]))
    const under=arch.hits([1.72/r.s[0],3.082,.036])[0].y
    change(bell,{p:place(r.p,[1.72,under*r.s[1]+.021,.036*r.s[2]],r.a),a:r.a,id:'trailbell_'+plan.props.indexOf(r)})
  }
  if(r.m==='44_walk'){
    const side=yaw([-1.93,0,0],r.a)
    const lamp=near('44_lantern',add(r.p,add(side,[0,3.288,0])))
    const pier=r.p[2]>26 && r.p[2]<41 && Math.abs(r.p[0])<3.5
    const corner=[[50.833333,3.166667],[-12.25,55.5],[-52.5,44],[-26.5,-62.5],[-24.25,-.5],[23.25,2],[35.25,-3.25],[77.5,-20.55]]
      .some(([x,z])=>Math.hypot(r.p[0]-x,r.p[2]-z)<.001)
    if(pier || corner){
      retire(r);retire(lamp)
      if(corner){
        // 急弯留出透景空档。榻和石灯置于路肩，中心仍能并行。
        real('44_bench',place(r.p,[-2.027,0,.653],r.a),r.a,1.03)
        real('44_beacon',place(r.p,[-2.316,0,-.648],r.a),r.a,.792,{light:true})
        put('44_cattail',place(r.p,[2.909,0,.485],r.a),r.a-Math.PI/2,1.083,'',{extra:true})
      }
    }else {
      // 两处异向交角让出整套檐口、柱身和凭栏，碰撞同尺度重建。
      if((r.p[0]===-52.833333 && r.p[2]===2.166667) || (r.p[0]===-37 && r.p[2]===-8.5)){
        retire(r)
        real(r.m,r.p,r.a,[1,1,r.s[2]-.102])
      }
      change(lamp,{p:place(r.p,[2.046,3.264,0],r.a)})
    }
  }
}
for(const gate of Object.values(plan.gates))for(const sign of [-1,1]){
  const v=add(add(gate.center,mul(gate.out,-22)),mul(gate.axis,sign*3.688))
  change(near('44_lantern',add(v,[0,9.064,0])),{p:add(v,[0,9.083,0])})
}
// 两处山墙月门改接在后院穿堂的延长线上，门心与原门槛连通。
for(const [i,x,z] of [[2,77.025,20.82],[5,-72.621,33.72]]){
  const old=near('44_moon',[x,0,z])
  const c=plan.courts[i]
  retire(old)
  real('44_moon',place(c.p,[0,0,-10.87],c.yaw),c.yaw)
}
for(const [x,z,a] of [[-9.2,-5.12,.03],[7.672,-5.11,-.02],[10.64,-5.126,.13],[-5.104,5.28,.31],[-5.957,-5.057,.43],[-9.041,4.182,.71],[11.098,8.294,.46],[-2.653,9.499,.88],[2.914,9.588,.16],[4.735,-42.11,.24],[-6.525,-42.283,.34]]){
  put('44_cattail',[x,0,z],a,1,'',{extra:true})
}
// 动态的庭灯只在持有该园糕点或已经入席时显现，随档从口味恢复。
for(let i=0;i<8;i++){
  const c=plan.courts[i]
  const p=place(c.p,[0,3.583,-3.549],c.yaw)
  put('44_hook',p,c.yaw,[1,.201,1])
  put('44_lantern',p,c.yaw,.681,'souvenir_'+i,{light:true,col:i})
}
const digits=(_,n)=>typeof n==='number'?Math.round(n*1e6)/1e6:n
const atlas=Buffer.concat(blobs)
const json=JSON.stringify(details,digits)
if(process.argv.includes('--write')){
  store([[new URL('44_inlay.m44',out),atlas],[new URL('44_inlay.json',out),json]])
}else{
  check.ok(readFileSync(new URL('44_inlay.m44',out)).equals(atlas))
  check.equal(readFileSync(new URL('44_inlay.json',out),'utf8'),json)
}
console.log('新增目录项',Object.keys(details.catalog).length,'附加陈设',details.add.length,'安置修订',details.change.length,'移除旧重叠整件',details.retire.length,'同步撤下碰撞',details.retireBoxes.length,'数据字节',atlas.length)
console.log(process.argv.includes('--write')?'44_INLAY_WRITTEN':'44_INLAY_PASS')
