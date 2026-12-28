import {roads,stairs,places,gates,arch,add,sub,scale,mix,unit,dist,mid,norm,dot,side,up,sampler,rounded} from './16_plan.mjs'
import {group,obstacles,gateProfiles,at,rise,pi,tau,cos,sin,polar} from './16_mesh.mjs'

export function frames(line) {
  return line.map((p,i)=>{
    const a=side(sub(p,line[i-1]??sub(p,sub(line[i+1],p))))
    const b=side(sub(line[i+1]??add(p,sub(p,line[i-1])),p))
    const d=unit(add(a,b))
    return (w=0,h=0)=>add(rise(p,h),scale(d,w/Math.max(.6,dot(d,a))))
  })
}
const uv=p=>[p[0],p[2]]
function pave(m,mat,ps,c=1) {
  m.face(mat+'@walk',ps,up,c,ps.map(uv))
}
function retaining(m,a,b,outer,depth=3.45,mat='earth') {
  const offset=scale(outer,-.18)
  const bottom=scale(outer,.28)
  const a1=add(rise(a,-.21),offset),b1=add(rise(b,-.21),offset)
  const a2=add(rise(a,-depth),bottom),b2=add(rise(b,-depth),bottom)
  m.face('coping@solid',[a,b,b1,a1],outer,.98)
  m.face(mat+'@solid',[a1,b1,b2,a2],outer,.86)
}
export function ground() {
  const ran=sampler(16222)
  const m=group('terrace_beds')
  for(const name of ['main','top','dry','west','ford','p0','p1','p2','p3']){
    const line=roads[name],fr=frames(line)
    const width=(i)=>name==='main'?(i===0?6.18:2.88):
      name==='top'?2.99:name==='west'?2.55:name==='ford'?3.21:name==='dry'?2.86:2.86
    for(let i=1;i<fr.length;i++){
      const a=fr[i-1],b=fr[i],w0=width(i-1),w1=width(i)
      const bridge=name==='west'&&i<=3
      const mat=bridge?'bridgewood':name==='ford'?'riverbed':name==='top'||name==='main'&&i===1?'slate':'bund'
      const dir=side(sub(line[i],line[i-1]))
      if(bridge) {
        const parts=Math.ceil(dist(line[i],line[i-1])/.46)
        for(let k=0;k<parts;k++){
          const p=(w,t)=>mix(a(w),b(w),t/parts)
          pave(m,mat,[p(-w0,k),p(w0,k),p(w1,k+1),p(-w1,k+1)],ran(.69,1))
        }
        m.face('wood@solid',[a(-w0,-.38),a(w0,-.38),b(w1,-.38),b(-w1,-.38)],[0,-1,0])
        for(const d of [-1,1]){
          m.beam('wood@solid',a(d*(w0-.27),-.245),b(d*(w1-.27),-.245),.61,.51)
          m.beam('redwood@solid',a(d*(w0-.13),.915),b(d*(w1-.13),.915),.172,.142)
          m.beam('wood',a(d*(w0-.13),.36),b(d*(w1-.13),.36),.102,.094)
          const segments=Math.ceil(dist(line[i],line[i-1])/3.6)
          for(let k=0;k<segments;k++) {
            const base=mix(a(d*(w0-.13)),b(d*(w1-.13)),k/segments)
            m.beam('wood@solid',rise(base,-.33),rise(base,1.14),.179,.18)
            m.tube('brass',rise(base,1.12),rise(base,1.22),.145,.096,8)
          }
        }
      } else {
        for(const d of [-1,1])pave(m,mat,[a(0),a(d*w0),b(d*w1),b(0)])
        for(const d of [-1,1]) {
          const face=scale(dir,d),A=a(w0*d),B=b(w1*d)
          // 横埂中的房门要留出实际通行体积。
          if (name==='top'&&i===line.length-1)continue
          if (name==='ford') {
            const c1=a(d*(w0+1.8),.44),c2=b(d*(w1+1.8),.38)
            m.face('shingle',[A,B,c2,c1],up)
            retaining(m,c1,c2,face,6.5,'stratum')
          } else retaining(m,A,B,face,name==='west'?17:name==='dry'?5.2:3.45,name==='west'?'stratum':'earth')
        }
      }
    }
  }
  // 从井台看见桥的受力方向，桥脚分立在涉水线的前后。
  for (const z of [-17.5,-29,-38,-56,-66]){
    for(const x of [-26.94,-23.06]){
      const b=[x,-17,z]
      m.tube('masonry@solid',b,[x,-.72,z],.83,.49,9,.94)
      m.lathe('coping@solid',[x,-1.6,z],[[.54,0],[.58,.47],[.77,.73],[.8,.92]],9)
      for(const d of [-1,1]) m.beam('wood@solid',[x,-3.8,z],[x,-.46,z+3.5*d],.4,.5)
    }
    m.beam('wood@solid',[-27.6,-.68,z],[-22.4,-.68,z],.72,.61)
  }
  // 浅滩水膜和砾滩分开，人物落脚取真实卵石床。
  const f=frames(roads.ford),flow=group('ford_sheet')
  for(let i=1;i<7;i++){
    const a=f[i-1],b=f[i],h0=i===1?0:.107,h1=i===6?0:.107
    flow.face('water',[a(-3.14,h0),a(3.14,h0),b(3.14,h1),b(-3.14,h1)],up)
    for(let k=0;k<9;k++){
      const d=k%2?1:-1,t=ran(.09,.91)
      const p=mix(a(2.75*d),b(2.75*d),t)
      m.boulder('shingle@solid',rise(p,-.081),ran(.14,.48),ran(.21,.49),ran(.23,.51),ran(.71,1),6)
    }
  }
  // 六座建筑用同高的干砌石台承重，台宽与门柱、檐口一起验。
  for(const p of places){
    const sq=[[-4.18,-3],[4.18,-3],[4.18,3],[-4.18,3]].map(([x,z])=>at(p,x,0,z))
    pave(m,'slate',sq)
    sq.forEach((a,i)=>retaining(m,a,sq[(i+1)%4],unit(sub(mid(a,sq[(i+1)%4]),p)),4.8,'masonry'))
  }
  for(let r=0;r<4;r++){
    const p=stairs[r]
    for(const d of [-1,1]) {
      for (let i=0;i<6;i++){
        const b=at(p,41+d*2.7,0,-3.1-i)
        if(r<3)m.boulder('earth',rise(b,-i*.42-.35),.37,.5,.58,ran(.64,.94),6)
      }
    }
  }
}

function terminal(id,[c,n]) {
  const m=group('sleeve_'+id),v=id==='D16_17'?[0,0,1]:[1,0,0]
  const pos=(x,h,back)=>add(rise(c,h),add(scale(v,x),scale(n,-back)))
  const floor=[]
  for(const x of [-6,-3,0,3,6])floor.push(pos(x,0,0))
  for(let i=1;i<floor.length;i++){
    const a=floor[i-1],b=floor[i]
    pave(m,'deep_slate_01',[a,b,sub(b,scale(n,16)),sub(a,scale(n,16))])
  }
  const profile=arch.map(([x,h])=>pos(x,h,0))
  for(let i=1;i<profile.length;i++){
    const a=profile[i-1],b=profile[i]
    m.face('deep_slate_01@solid',[a,b,sub(b,scale(n,16)),sub(a,scale(n,16))],sub(rise(c,3.5),mid(a,b)))
  }
  gateProfiles[id]={profile,floor,normal:n}
  // 独立演示的返程竹帘位于界内十米。开口后整件与物理同时撤掉。
  const end=group('screen_'+id,'gate',[0,0,0],0,{id})
  for(let i=1;i<profile.length;i++) {
    const a=arch[i-1],b=arch[i]
    end.face('screen',[pos(0,3.2,10),pos(a[0],a[1],10),pos(b[0],b[1],10)],scale(n,-1))
  }
  end.face('screen',[pos(0,3.2,10),pos(6,0,10),pos(-6,0,10)],scale(n,-1))
  for(const x of [-5.85,-3,0,3,5.85]){
    const h=10-Math.abs(x)*.47
    end.tube('bamboo',pos(x,0,10.12),pos(x,h,10.12),.116,.083,8)
    for(const y of [.49,2.74,5.2])end.tube('rope',pos(x,y,10.12),pos(x,y+.114,10.12),.13,.124,9)
  }
  for(const h of [.62,2.91,5.42])end.beam('redwood',pos(-6,h,10.21),pos(6,h,10.21),.18,.23)
  for(const x of [-1.14,1.14]){
    end.lathe('paper',pos(x,1.21,10.55),[[.12,0],[.23,.1],[.245,.53],[.1,.67]],10)
    end.tube('brass',pos(x,1.8,10.55),pos(x,1.95,10.55),.136,.126,8)
    end.tube('rope',pos(x,1.9,10.55),pos(x,2.98,10.28),.018,.018,4)
  }
  // 交织的双水纹以当地铜钉固定。
  for(const j of [-1,1]) for(let i=0;i<13;i++){
    const p=k=>pos(-.77+k*.114,1.77+.22*sin(k*.63)*j,10.29)
    end.tube('brass',p(i),p(i+1),.034,.034,6)
  }
}

export function longRoads() {
  for(const [id,g] of Object.entries(gates))terminal(id,g)
  const ran=sampler(161684)
  const core=group('stone_routes')
  for(const [r,line] of Object.entries({east:roads.east,south:roads.south,cut:roads.cut})){
    const east=r==='east',cut=r==='cut',south=r==='south',fr=frames(line)
    const station=line.map((p,i)=>{
      const nearGate=!cut&&i>=line.length-2
      const junction=Math.min(dist(p,roads.cut[0]),dist(p,roads.cut.at(-1)))
      const near=dist(p,[5,0,-37])<95
      const open=near || junction<42
      const wave=.5+.36*sin(i*.119+(south?4:0))+.14*cos(i*.039)
      const w=nearGate?6:south&&i<=2?6.18:3.7+.63*sin(i*.227)+(east?1.03:cut?.24:.55)
      const span=nearGate?6:w+3.6+wave*(cut?14:24)
      const ceil=nearGate?10:13+wave*(cut?20:37)+3.6*sin(i*.331)
      const bank=nearGate?6:w+1.8+.114*span
      const q=fr[i], shelf=nearGate?0:1.43*sin(i*.292+4)
      const profile=nearGate ? arch.map(([a,h])=>q(a,h)) : [
        q(-bank,shelf),q(-span*.99,ceil*.34),q(-span*.72,ceil*.82),
        q(sin(i*.225)*span*.22,ceil),q(span*.64,ceil*.85),q(span,ceil*.26),q(bank,-shelf)]
      return {p,w,q,junction,open,nearGate,profile,span,ceil,shelf}
    })
    let wall
    for(let i=1;i<line.length;i++){
      const a=station[i-1],b=station[i]
      const f=a.q,g=b.q
      if((i-1)%12===0) {
        const end=Math.min(line.length-1,i+11)
        wall=group(`strata_${r}_${i}`,'vista',[0,0,0],428,{focus:rounded(mid(a.p,line[end]))})
      }
      const mat=b.nearGate?'deep_slate_01':south&&i<=2?'slate':cut?'redpath':east?'slate':'riverbed'
      for(const d of [-1,1])pave(core,mat,[f(0),f(a.w*d),g(b.w*d),g(0)])
      if(a.open||b.open)continue
      for(let j=1;j<a.profile.length;j++){
        const h=a.profile,k=b.profile
        const hint=sub(rise(mid(a.p,b.p),4),mid(h[j-1],k[j]))
        const mat=j===3||j===4?'canopy':east?'schist':south?'slate':'ore'
        wall.face(mat+'@solid',[h[j-1],h[j],k[j],k[j-1]],hint,ran(.69,1))
      }
      for(const d of [-1,1]){
        const h=d<0?0:6,A=f(a.w*d),B=g(b.w*d)
        if(!a.nearGate||!b.nearGate){
          const strip=[A,B,b.profile[h],a.profile[h]]
          if (b.nearGate) strip.splice(2,1)
          wall.face(south&&d===1?'shingle':'stratum',strip,up,.82)
        }
        if(b.nearGate||i>line.length-5)continue
        if(south && d===1){
          wall.face('water',[rise(A,.018),rise(B,.018),rise(b.profile[h],.12),rise(a.profile[h],.12)],up)
        }
        const boulders=ran()>.44?2:1
        for(let k=0;k<boulders;k++){
          const t=ran(.05,.97),place=mix(A,B,t)
          const p=add(place,scale(side(sub(b.p,a.p)),d*ran(1.4,3.9)))
          const size=ran(1.1,2.9)
          wall.boulder(east?'schist':south?'stratum':'ore',rise(p,-1.38),size,ran(2.1,7.8),size*.78,ran(.65,.99),6,d*.17)
          if(east && (i+k)%7===0){
            const start=rise(p,1)
            for(let n=0;n<4;n++)wall.tube('spar',start,at(start,ran(-1.6,1.6),ran(2.4,5.9),ran(-1.43,1.43)),ran(.15,.53),.028,5,ran(.7,1))
          }
        }
        if((i+(d+1)*3)%13===0){
          const stake=f((a.w-.37)*d)
          wall.tube('wood@solid',stake,rise(stake,2.8),.113,.081,7)
          wall.lathe('paper',rise(stake,2.1),[[.16,0],[.265,.17],[.251,.53],[.14,.68]],7,.9)
          wall.lathe('roof',rise(stake,2.76),[[.41,0],[.14,.26],[.04,.34]],7)
          wall.tube('brass',rise(stake,1.9),rise(stake,2.1),.149,.17,7)
        }
      }
    }
  }
}
