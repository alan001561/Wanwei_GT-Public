// 分层地景、全区可踩面及实际近档实物的独立接触复核。只读取本组运行数据。
import {strict as check} from 'node:assert'
import {stage,blob,decode,grid,transform,inverse,collision} from './44_geometry.mjs'
import {sub,len} from '../workshop/44_carve.mjs'
const {catalog,land,marks,tide}=stage()
const terrain=blob('ground'),base=blob('forms'),fine=blob('inlay'),edge=blob('tide')
const deck=grid(),ground=grid(),water=grid(),ceiling=grid(),collars=grid()
deck.floor(collision(terrain,land.collision[0]),'可踩')
deck.floor(collision(edge,tide.contact),'补台')
const layers={shell:ceiling,water,collar:collars}
for(const c of land.chunks)(layers[c.kind]??ground).addMesh(decode(c.tide?edge:terrain,c),c.kind)
const cache=new Map()
function model(id) {
  if(!cache.has(id)){
    const r=catalog[id].lod[0],mesh=grid()
    mesh.addMesh(decode(r.inlay?fine:base,r),id)
    cache.set(id,mesh)
  }
  return cache.get(id)
}
const of=m=>land.props.filter(r=>r.m==='44_'+m)
const close=(a,b)=>len(sub(a,b))
const r=x=>+x.toFixed(5)
const failures=[],checks={},peaks={}
function checkOne(name,ok,p,err=0){
  checks[name]=(checks[name]||0)+1
  if(!ok)failures.push([name,p.map(r),r(err)])
  else peaks[name]=Math.max(peaks[name]||0,Math.abs(err))
}
function deckAt(name,p,limit=.002){
  const e=deck.hits(p)[0]?.gap??Infinity
  checkOne(name,Math.abs(e)<limit,p,e)
}
function against(name,p,list,limit=.002) {
  let best=Infinity
  for(const q of list) {
    if(close(p,q.p)>16)continue
    const local=inverse(q,p)
    const got=model(q.m).hits(local)[0]
    if(!got)continue
    const d=Math.abs(got.gap*q.s[1])
    best=Math.min(best,d)
  }
  checkOne(name,best<=limit,p,best)
}
for(const [m,x,z] of [['feast',1.164,.417],['prep',1.012,.36],['bench',.181,.181],['walk',2.07,2.864],['pavilion',3.47,2.91]]) {
  for(const q of of(m))for(const i of [-x,x])for(const j of m==='pavilion'?[-z,0,z]:[-z,z])deckAt('桌、凳、廊和水榭足点',transform(q,[i,0,j]))
}
for(const q of of('hall'))for(const x of [-4.745,-1.85,1.85,4.745])for(const z of [-4,4])deckAt('各厅柱脚',transform(q,[x,0,z]))
for(const q of of('pier')){
  const foot=of('buttress').find(b=>close(transform(b,[0,1,0]),q.p)<.0001)
  checkOne('墩底接驳脚',!!foot,q.p)
  const g=ground.hits(foot.p)[0]
  checkOne('驳脚入岩',g.id==='butte' && g.gap<0,foot.p,g.gap)
  const p=transform(q,[0,4.35,0]),d=deck.hits(p)[0].gap+.373
  checkOne('墩顶入梁',d>=0 && d<.1,p,d)
}
// 压脚沿竖直射线取入土前最先碰到的岸面。下方岩台也可能穿过同一 XZ，不能用离埋脚最近的面代替上层岸面。
function embedded(p,top) {
  const sample=[p[0],top,p[2]]
  const hits=ground.hits(sample)
  const h=hits.find(a=>a.id!=='butte') || hits[0] || collars.hits(sample)[0]
  if(!h || h.y>top+1.95)return Infinity
  return p[1]-h.y
}
for(const q of of('rail'))for(let j=0;j<=12;j++) {
  const p=transform(q,[-1+j/6,0,0])
  const gap=deck.hits(p)[0]?.gap??Infinity
  checkOne('栏脚及坡面',gap<.0001 && gap>-.026,p,gap)
}
for(const q of of('sill'))for(const x of [-1.069,0,1.069])deckAt('滴水石',transform(q,[x,0,0]))
for(const key of ['gong','mill','sign','screen','stop','wall','oar','bowl','plum','willow','stone','shellcoat']) {
  for(const q of of(key))deckAt('钟、牌、湖石及院内实物',q.p,.004)
}
for(const q of of('beacon')) {
  deckAt('灯座中心',q.p,.01)
  if(q.p[1]<-.08) {
    const b=of('skirt').find(b=>close(q.p,b.p)<.00001)
    checkOne('沿坡灯础',!!b,q.p)
    for(let i=0;i<18;i++) {
      const foot=transform(b,[.625*Math.cos(i*Math.PI/9),-.436,.625*Math.sin(i*Math.PI/9)])
      const gap=embedded(foot,b.p[1])
      checkOne('灯础入坡',gap<0,foot,gap)
    }
  }
}
for(const q of of('moon')){
  const support=of('archshoe').find(b=>close(q.p,b.p)<.00001)
  for(const sign of [-1,1])for(const n of [2.204,3.166,4.46]){
    if(!support)deckAt('平月门石脚',transform(q,[sign*n,0,0]))
    else {
      for(const z of [-.4,0,.4]){
        const foot=transform(support,[sign*n,-1.876,z]),gap=embedded(foot,support.p[1])
        checkOne('山墙两翼压脚',gap<=0,foot,gap)
      }
    }
  }
}
for(const q of of('bamboo'))for(let j=0;j<7;j++){
  const tip=transform(q,[.37*Math.cos(2.39996*j),0,.36*Math.sin(2.39996*j)])
  const gap=embedded(tip,tip[1]+.41)
  checkOne('竹竿根部',gap<.001,tip,gap)
}
for(const q of of('shore')){
  const hits=[-.88,-.46,0,.46,.88].map(x=>ground.hits(transform(q,[x,0,0]))[0]?.gap??Infinity)
  checkOne('岸石带中线',Math.max(...hits)<.005,q.p,Math.max(...hits))
}
for(const q of of('crag')) {
  const gap=ground.hits(q.p)[0].gap
  checkOne('叠峰岩根',gap<=0,q.p,gap)
}
for(const q of of('skiff')){
  const p=transform(q,catalog[q.m].sockets['水线'][0]),hit=water.hits(p)[0]
  checkOne('乌篷舫静水线',hit && Math.abs(hit.gap)<.001,p,hit?.gap)
}
for(const s of [-1,1]) {
  const top=transform(marks.crown,[s*15.246,36,0])
  const g=ceiling.hits(top)[0]
  checkOne('悬轮吊杆入顶',g && g.gap>0 && g.gap<3,top,g.gap)
}
for(const q of of('lantern')){
  if(q.id==='home_lamp')against('席灯接梁',q.p,of('pavilion'),.009)
  else if(q.id)checkOne('庭灯接链',of('hook').some(h=>close(h.p,q.p)<.0001),q.p)
  else if(q.p[1]<0){
    const gap=collars.hits(q.p)[0]?.gap??Infinity
    checkOne('接应拱悬灯',Math.abs(gap)<.012,q.p,gap)
  }else against('廊灯接梁',q.p,of('walk'),.012)
}
for(const q of of('windbell')) {
  if(q.id.startsWith('trailbell'))against('沿途风铎',q.p,of('moon'),.023)
  else checkOne('庭铎接链',of('hook').some(h=>close(h.p,q.p)<.0001),q.p)
}
for(const q of of('hook')){
  const tip=transform(q,[0,1,0])
  against('吊链接檐',tip,of('hall').concat(of('roof')),.058)
}
for(const q of of('tray').concat(of('cup'),of('tea'),of('vase'),of('letter'),of('basket'),of('jar'),of('mold'))){
  if(q.p[1]===0){deckAt('落地花瓶与茶器',q.p);continue}
  const surfaces=of('feast').concat(of('prep'),of('tray').filter(x=>x!==q))
  against('案面实物',q.p,surfaces,.0001)
}
// 用三档实际碟缘的最大半径扫过允许的全部席面。只计碟体会触及的高度，茶具与漆盘把手单独计入。
let radius=0
for(const lod of catalog['44_cake'].lod){
  const {xyz}=decode(base,lod)
  for(let j=0;j<xyz.length;j+=3)radius=Math.max(radius,Math.hypot(xyz[j],xyz[j+2]))
}
check.ok(radius<.2055)
let clearance=Infinity
for(const q of of('feast')){
  const home=q.id==='table_home'
  const left=home?-.65:-.417,right=home?.808:.417
  const low=.805,high=low+.19
  for(const v of of('tray').concat(of('tea'),of('cup'),of('letter'),of('vase'))){
    if(close(v.p,q.p)>1.7 || v.p[1]<.8)continue
    const lod=catalog[v.m].lod[0]
    const {xyz}=decode(lod.inlay?fine:base,lod)
    let minX=Infinity,minZ=Infinity,maxX=-Infinity,maxZ=-Infinity
    for(let j=0;j<xyz.length;j+=3){
      const [x,y,z]=inverse(q,transform(v,xyz.subarray(j,j+3)))
      if(y<low-.001 || y>high)continue
      minX=Math.min(x,minX);maxX=Math.max(x,maxX)
      minZ=Math.min(z,minZ);maxZ=Math.max(z,maxZ)
    }
    const gap=Math.max(left-maxX,minX-right,-.351-maxZ,minZ-.351)-radius
    clearance=Math.min(clearance,gap)
    checkOne('碟缘与茶器净距',Number.isFinite(gap) && gap>.005,v.p,gap)
  }
}
console.log('三档最大碟缘半径米',r(radius),'排席最小碟间净距米',r(.424-radius*2),'自由席面至茶器最小净距米',r(clearance))
for(let i=0;i<8;i++){
  const hall=marks['hall_'+i]
  for(const [kind,socket] of [['roof_'+i,'合屋面'],['window_'+i+'_l','窗枢-1'],['window_'+i+'_r','窗枢1']]){
    const p=marks[kind].p,d=close(p,transform(hall,catalog[hall.m].sockets[socket][0]))
    checkOne('窗枢与梁挂点',d<.00001,p,d)
  }
  for(const s of [-1,1]){
    const band=transform(marks['lintel_'+i],[s*1.526,-.424,-.014])
    const rod=transform(marks['drape_'+i],[s*1.526,0,0])
    checkOne('帘筒抱箍',close(band,rod)<.00001,band,close(band,rod))
  }
  for(const [id,support,anchor] of [['taste','mold','压花'],['sample','letter','配料'],['crest','lintel','花印']]){
    const part=marks[id+'_'+i],parent=marks[support+'_'+i],p=transform(parent,catalog[parent.m].sockets[anchor][0])
    const gap=close(p,part.p)
    checkOne('花印挂点',gap<.00001 && part.m==='44_taste_'+i,p,gap)
  }
}
// 正交分离轴测建筑主体及瓦坡平面范围。翘角的鱼尾装饰不作为承重屋身。
const extents={walk:[2.94,3.048],roof:[7.184,5.417],pavilion:[4.66,3.84],wall:[3,.387],moon:[4.818,.669]}
const structures=Object.keys(extents).flatMap(of)
function separation(p,q) {
  const [x,,z]=inverse(p,q.p),[u,v]=extents[p.m.slice(3)],[w,h]=extents[q.m.slice(3)]
  const a=Math.abs(Math.cos(p.a-q.a)),b=Math.abs(Math.sin(p.a-q.a))
  return Math.max((Math.abs(x)-u)*p.s[0]-a*w*q.s[0]-b*h*q.s[2],(Math.abs(z)-v)*p.s[2]-a*h*q.s[2]-b*w*q.s[0])
}
let nearest=Infinity
for(const [i,p] of structures.entries())for(const q of structures.slice(0,i)) {
  if(close(p.p,q.p)>20)continue
  const gap=Math.max(separation(p,q),separation(q,p))
  nearest=Math.min(nearest,gap)
  checkOne('相邻瓦坡投影',gap>=-.00001,p.p,gap)
}
console.log('相邻瓦坡最小净距米',r(nearest))
for(const name of Object.keys(checks))console.log(name,checks[name],'处')
console.log('真实近档三角与地坪，桌凳及柱脚最大偏差米',r(peaks['桌、凳、廊和水榭足点']),'案面支承最大偏差米',r(peaks['案面实物']))
console.log('接触及装配',Object.values(checks).reduce((a,b)=>a+b),'项，失败',failures.length)
for(const [key,rows] of Object.entries(Object.groupBy(failures,e=>e[0]))) {
  console.log('失败类别',key,rows.length,'偏差范围',Math.min(...rows.map(a=>a[2])),Math.max(...rows.map(a=>a[2])))
  for(const row of rows.slice(0,4))console.log('需复查',...row)
}
check.equal(failures.length,0)
console.log('44_CONTACT_PASS')
