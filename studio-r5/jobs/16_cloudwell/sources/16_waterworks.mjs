import {fields,stairs,add,sub,scale,mix,unit,up,side,dist,mid,rounded,sampler,cross} from './16_plan.mjs'
import {group,at,rise,polar,cos,sin,pi,tau,plants,obstacles,details} from './16_mesh.mjs'
const rand=sampler(164104)

// 田埂随等高线弯曲，微小收腰避免四角规则。土、根、水和挡墙共用参数面。
export function pad(f,u,v) {
  const ph=f.id*1.714
  const x=10.74*(u-.5)*(1-.13*(2*v-1)**4)+.29*sin(pi*v+ph)+.30*(v-.5)*cos(ph)
  const z=(.21+.15*v)*sin(u*4.1+ph)+.13*sin(2*u+ph+.77*v)-.25*v*cos(ph)
  return at(f.center,x,-.137,3.22-6.41*v+z)
}
export function paddy() {
  const wall=group('burnt_banks'),moss=group('intake_moss','detail',[0,0,0],85)
  for(const f of fields){
    const bed=group(`plot_${f.id}`,'soil',[0,0,0],0,{id:f.id})
    const ph=f.id*.847
    const rows=Array.from({length:6},(_,j)=>Array.from({length:11},(_,k)=>pad(f,k/10,j/5)))
    for(let j=0;j<5;j++)for(let k=0;k<10;k++){
      const a=rows[j],b=rows[j+1],pts=[a[k],a[k+1],b[k+1],b[k]]
      const uv=[[k/10,j/5],[(k+1)/10,j/5],[(k+1)/10,(j+1)/5],[k/10,(j+1)/5]]
      bed.face('mud',pts,up,rand(.79,.98),uv)
      bed.face('flood',pts.map(p=>rise(p,.083)),up,1,uv)
    }
    const ring=[...rows[0],...rows.slice(1,5).map(a=>a.at(-1)),...rows.at(-1).slice().reverse(),...rows.slice(1,5).map(a=>a[0]).reverse()]
    const outer=ring.map((p,i)=>{
      const dir=side(sub(ring[(i+1)%ring.length],ring[(i+ring.length-1)%ring.length]))
      return add(rise(p,.223+.019*sin(i*3+ph)),scale(dir,-.198))
    })
    const foot=outer.map((p,i)=>add(rise(p,-3.55),scale(unit(sub(p,f.center)),.18+.12*sin(i*1.5))))
    for(let k=0;k<ring.length;k++){
      const next=(k+1)%ring.length,a=ring[k],b=ring[next],A=outer[k],B=outer[next]
      const hint=sub(mid(A,B),f.center)
      wall.face('bund',[a,b,B,A],up,rand(.79,.99))
      wall.face('bank@solid',[A,B,foot[next],foot[k]],hint,rand(.85,1))
      if(k>=14&&k<25){
        const p=rise(mid(A,B),-.24)
        wall.boulder('bank',p,dist(A,B)*.55,.27,.218,rand(.81,1),6)
      }
      if(k<10 || k>=25){
        // 只有面向配水槽的西面和南唇附生青苔。
        for(let j=0;j<3;j++){
          const p=mix(A,B,rand(.03,.97))
          const dir=unit(hint)
          const q=add(rise(p,-.045),scale(dir,.035))
          if(rand()>.19)moss.boulder('moss',q,rand(.08,.27),rand(.045,.082),rand(.095,.188),rand(.6,1),5)
          if(rand()>.46)moss.rope('moss',[q,add(rise(q,-.12),scale(dir,.064)),add(rise(q,rand(-.47,-.22)),scale(dir,.069))],rand(.012,.041),4)
        }
      }
    }
    const tufts=[]
    for(let j=0;j<9;j++)for(let k=0;k<15;k++){
      const u=(k+.52+rand(-.21,.21))/15,v=(j+.51+rand(-.12,.12))/9
      const p=pad(f,u,v)
      const s=rand(.78,1.27)*(.94+.09*cos(u*8+ph+v*2))
      tufts.push([rounded(p),+rand(-pi,pi).toFixed(3),+s.toFixed(3)])
    }
    plants.push({name:'sheaf',id:f.id,center:f.center,tufts})
  }
}

// 半竹开槽的内皮与外皮、切口环、节箍均有厚度。
export function trough(m,a,b,r,segments=10,bind=true) {
  const d=side(sub(b,a)),ax=unit(sub(b,a)),Y=unit(cross(ax,d))
  const pos=(p,i,R)=>add(p,add(scale(d,-cos(i*pi/segments)*R),scale(Y,-sin(i*pi/segments)*R)))
  const L=dist(a,b),R=r+.037
  for(let i=0;i<segments;i++){
    const v=r*i*pi/segments,w=r*(i+1)*pi/segments
    const uv=[[0,v],[L,v],[L,w],[0,w]]
    m.face('sapwood',[pos(a,i,r),pos(b,i,r),pos(b,i+1,r),pos(a,i+1,r)],Y,.93,uv)
    m.face('bamboo',[pos(a,i,R),pos(b,i,R),pos(b,i+1,R),pos(a,i+1,R)],scale(Y,-1),1,uv)
    for(const p of [a,b])m.face('cut',[pos(p,i,r),pos(p,i,R),pos(p,i+1,R),pos(p,i+1,r)],scale(ax,p===a?-1:1))
  }
  for(const i of [0,segments])m.face('cut',[pos(a,i,r),pos(b,i,r),pos(b,i,R),pos(a,i,R)],Y)
  if(bind){
    const N=Math.max(1,Math.floor(L/1.74))
    for(let j=0;j<N;j++){
      const center=mix(a,b,(j+.31)/N)
      for(let k=0;k<segments;k++)m.face('binding',[pos(center,k,R+.016),pos(add(center,scale(ax,.061)),k,R+.016),
        pos(add(center,scale(ax,.061)),k+1,R+.016),pos(center,k+1,R+.016)],scale(Y,-1))
    }
  }
}
function stream(m,a,b,r,start=0,end=1,mat='running'){
  const d=side(sub(b,a))
  const p=(c,w)=>add(rise(c,-.046),scale(d,r*w))
  for(let i=0;i<4;i++){
    const l=i*.46-.92,h=l+.46
    const uv=[[start,i/4],[start,(i+1)/4],[end,(i+1)/4],[end,i/4]]
    m.face(mat,[p(a,l),p(a,h),p(b,h),p(b,l)],up,1,uv)
  }
}
function footing(m,p,y,r) {
  for(const d of [-1,1]){
    const foot=[p[0]+r*d,y,p[2]]
    m.tube('bamboo@solid',rise(foot,-.042),[foot[0],p[1]+.12,p[2]],.057,.049,9)
    if(p[1]-y>.39)obstacles(foot,.06,.06,p[1]-y+.12,0,'槽架')
  }
  const a=at(p,-r-.12,-r-.052),b=at(p,r+.12,-r-.052)
  m.beam('wood',a,b,.104,.10)
  for(const sign of [-1,1])for(let i=0;i<4;i++){
    const s=at(p,sign*r,-r+i*.024)
    m.tube('rope',rise(s,-.012),rise(s,.012),.069,.071,9)
  }
}
export function waterworks() {
  const m=group('bamboo_waterway')
  const part=group('mended','repair')
  const initial=group('supply')
  const from=[2.27,1.24,-7.19], lip=[2.27,.976,-10.36],socket=[2.27,.87,-11.57]
  trough(m,from,lip,.193,14)
  stream(initial,from,lip,.185,0,1,'water')
  trough(part,lip,socket,.198,14)
  for(const p of [from,rise(lip,-.025),socket])footing(m,p,0,.241)
  // 缺口下接的石钵，接通后滴水停止，石钵仍有湿痕。
  const catchment=[2.29,0,-10.71]
  m.lathe('riverbed',catchment,[[.19,0],[.31,.07],[.35,.215],[.29,.25],[.22,.13],[.01,.074]],13,.93,.82)
  m.lathe('water',catchment,[[0,.16],[.24,.16]],13,1,.82)
  obstacles(catchment,.34,.28,.23,0,'接水钵')
  const leak=group('leak','leak',[0,0,0],34)
  for(let j=0;j<4;j++){
    const p=at(lip,.024*sin(j),-.24-.119*j,-.055*j)
    leak.lathe('drop',p,[[.002,-.049],[.024,-.015],[.016,.018],[.002,.076]],7)
  }
  for(let d of [-1,1]){
    const A=at(lip,.23*d,-.009,.045),B=at(socket,.23*d,-.018,-.035)
    part.rope('rope',[A,at(mid(A,B),.04*d,-.072),B],.018,7)
    for(let i=0;i<3;i++){
      const tab=at(A,d*.012,0,-.031*i)
      part.tube('brass',tab,rise(tab,.082),.018,.015,7)
    }
  }
  let last=socket
  for(const [r,p] of stairs.entries()) {
    const row=group('fall_'+r,'cascade',[0,0,0],0,{id:r})
    const h=p[1],z=p[2],pool=[2.27,h+.143,z+2.38],stop=[2.27,h+.105,z-2.30]
    const head=r===0?socket:[2.27,h+3.075,z+9.94]
    if(r===0)stream(row,lip,socket,.175,0,.14)
    else {
      trough(m,last,head,.145,8,false)
      stream(row,last,head,.138,0,.14)
    }
    trough(m,head,pool,.149,10)
    stream(row,head,pool,.142,.14,.76)
    trough(m,pool,stop,.14,9)
    stream(row,pool,stop,.133,.76,1)
    for(let t of [.23,.72]){
      const p0=mix(head,pool,t)
      const baseH=r===0?Math.max(-2,-(Math.abs(p0[2])-12)*.4):h+3-3*(Math.abs(p0[2])-Math.abs(head[2]))/7
      if(p0[1]-baseH>.32)footing(m,p0,baseH,.202)
    }
    const branch=group('spill_'+r,'spill',[0,0,0],0,{id:r})
    const a=at(stop,.12,.043),b=at(stop,36.11,-.024)
    for(let k=0;k<6;k++){
      const u=k/6,v=(k+1)/6
      trough(m,mix(a,b,u),mix(a,b,v),.114,7)
      stream(branch,mix(a,b,u),mix(a,b,v),.103,u,v)
    }
    for(let k=0;k<3;k++){
      const i=r*3+k, spout=group('inlet_'+i,'inlet',[0,0,0],0,{id:i})
      const p1=[fields[i].center[0],h+.132,z-2.39],q=at(p1,0,-.089,-1.21)
      trough(m,p1,q,.085,7,false)
      stream(spout,p1,q,.081)
      const dropEnd=at(q,0,-.159,-.18)
      stream(spout,q,dropEnd,.072)
    }
    last=stop
  }
}
