import {roads,add,sub,scale,mix,mid,dist,up,unit,sampler,rounded,stairs} from './16_plan.mjs'
import {group,at,rise,polar,pi,cos,sin,tau,plants,details} from './16_mesh.mjs'

const ran=sampler(16096)
function ceilingSpur(m,p,h,r,mat='canopy') {
  const n=7+Math.floor(ran(0,3)), skew=polar(ran(0,tau),ran(.03,.25)*r)
  const edge=Array.from({length:n},(_,j)=>polar(tau*j/n+ran(-.143,.14),r*ran(.83,1.11)))
  let prev=[]
  for(const [t,s] of [[-.11,1.19],[.24,.72],[.43,.50],[.74,.31],[1,.033]]){
    const ctr=add(rise(p,-h*t),scale(skew,t))
    const ring=edge.map(q=>add(ctr,scale(q,s*ran(.85,1.16))))
    if(prev.length)for(let i=0;i<n;i++){
      const j=(i+1)%n
      m.face(mat,[prev[i],prev[j],ring[j],ring[i]],edge[i],ran(.69,1))
    }
    prev=ring
  }
  m.face('spar',prev,[0,-1,0],.69)
}

function shaft(m,center,top,bottom,rt,rb,offset,index) {
  const n=32,ring=(h,r,j,k)=>add(rise(center,h),add(polar(j*tau/n,r),scale(offset,k)))
  for(let j=0;j<n;j++){
    const a=ring(top,rt,j,0),b=ring(top,rt,j+1,0),c=ring(bottom,rb,j+1,1),d=ring(bottom,rb,j,1)
    m.face(index?'light_fine':'light',[a,b,c,d],polar(tau*j/n),1,
      [[j/n,1],[(j+1)/n,1],[(j+1)/n,0],[j/n,0]])
  }
}

export function well() {
  const m=group('cloudwell'),center=[10,0,-41],count=53
  const rings=[],rim=[]
  const shape=[
    [-31,1.15],[-14,1.03],[-3,.995],[14,1.02],[26,.926],[31,.867],[39,.945],
    [51,.85],[63,.76],[70,.71],[75,.738],[84,.591],[92,.49],[101,.387],[113,.283],[123,.232],[129,.224]]
  for (const [j,[height,r]] of shape.entries()){
    const pts=[]
    for(let k=0;k<count;k++){
      const a=k*tau/count,h=height+ran(-1.35,1.35)+.54*sin(a*7+j)
      const f=r*(.985+.038*cos(5*a+j*.081)+.053*sin(3*a+.63)+ran(-.039,.047))
      pts.push(at(center,93*f*cos(a)+.052*h,h,86*f*sin(a)-.02*h))
    }
    if(rings.length) {
      const prev=rings.at(-1)
      for(let k=0;k<count;k++){
        const n=(k+1)%count,p=mid(pts[k],pts[n])
        // 开口对准东侧石花路和南侧回水路，保留洞口上方的厚岩桥。
        const east=p[0]>56&&p[2]<-32&&p[2]>-114
        const south=p[2]>21&&p[0]>-23&&p[0]<49
        if((east||south)&&j<=3)continue
        const mat=j>=11?'canopy':j===5||j===9?'schist':'stratum'
        m.face(mat,[prev[k],prev[n],pts[n],pts[k]],sub(center,p),ran(.75,.99))
        if(j===7||j===12)rim.push(pts[k])
      }
    }
    rings.push(pts)
  }
  m.face('skycap',rings.at(-1),[0,-1,0],1)
  for(const p of rim){
    if(ran()<.71){
      const h=p[1]<61?ran(9,28):ran(13,39)
      ceilingSpur(m,p,h,ran(1.8,5))
      if(ran()>.41)ceilingSpur(m,at(p,2.3,-.7,1),h*.47,1.1)
    }
  }
  const opening=group('sun')
  shaft(opening,[16,0,-42],127,-19,18.7,25,[-6,0,3],0)
  const shafts=group('sun_ribs','detail',[0,0,0],174)
  for(let i=0;i<5;i++){
    const anchor=add([16,0,-42],polar(1.234*i,ran(7,14)))
    shaft(shafts,anchor,125,ran(-18,-6),ran(.62,2.4),ran(1.6,3.2),[-6,0,3],1)
  }
  // 远景下有水底与岩床。留出天井高差，桥下的水道不会被平面高度图封住。
  const lake=group('sump')
  const bed=rings[0].map(([x,,z])=>[x,-20.4,z])
  for(let k=0;k<count;k++){
    const p=bed[k],q=bed[(k+1)%count]
    lake.face('deepwater',[rise(center,-20.4),p,q],up)
    lake.face('riverbed',[rise(center,-25.5),rise(p,-6),rise(q,-6)],up)
    const a=k*tau/count
    if((sin(a)>.72&&cos(a)>-.33)||(cos(a)>.54&&sin(a)<.16))continue
    const foot=add(rise(center,-22),polar(a,ran(64,78)))
    m.boulder('stratum',foot,ran(7,14),ran(19,41),ran(7,15),ran(.61,.98),8,.228)
  }
  // 岩隙门，从小净空进入天井。光源在门后高处，入口可见近渠。
  const throat=group('entrance')
  for(let i=0;i<6;i++){
    const z=11.64-i*2.82
    for(const d of [-1,1]){
      const p=[ran(8.63,9.38)*d,-3,z]
      throat.boulder('schist@solid',p,ran(2.02,2.83),ran(10,14),3.6,.91,8,-d*.23)
      throat.boulder('stratum@solid',[7.42*d,5.7,z],3.63,5.55,4.8,.9,7,-d*.55)
    }
    throat.boulder('canopy@solid',[.12,7.75,z],9.52,6.55,4.7,.94,9)
    if(i%2===0)ceilingSpur(throat,[2.88*sin(i+.3),8.66,z],2.11,1.71,'stratum')
  }
  const roots=group('terrace_roots')
  for(const [i,p] of stairs.entries()){
    const top=p[1]-.55,z=p[2]
    const line=Array.from({length:11},(_,k)=>-12.2+k*5.64+ran(-.402,.43))
    const F=(x,t,h=0)=>[x,top+h,z+3.73-13.11*t]
    for(let k=1;k<line.length;k++){
      const a=line[k-1],b=line[k]
      roots.face('earth',[F(a,0),F(b,0),F(b,1),F(a,1)],up,ran(.62,.93))
      roots.face('stratum',[F(a,1),F(b,1),F(b,1,-22),F(a,1,-22)],[0,0,-1],ran(.62,.92))
      if(i===3)roots.boulder('stratum',[(a+b)/2,-22,z-8.35],3.62,ran(9,10),2.15,ran(.58,.91),7)
    }
    for(const d of [-1,1]){
      const x=d<0?line[0]:line.at(-1)
      roots.face('stratum',[F(x,0),F(x,1),F(x,1,-22),F(x,0,-22)],[d,0,0])
      for(let j=0;j<3;j++){
        if(i===1&&d===1)continue
        roots.boulder('schist',[x,-22,z+1-j*4.35],ran(1.7,3.2),top+ran(19,21.25),3.02,ran(.68,1),7,d*.25)
      }
    }
  }
  const groups={iris:[],bloom:[]}
  for(let i=0;i<4;i++){
    const p=stairs[i]
    for(let j=0;j<9;j++){
      const k=at(p,ran(1.31,1.71),0,ran(.65,2.64))
      groups.iris.push([rounded(k),ran(-pi,pi),ran(.42,.76)])
      if(j%2===0)groups.bloom.push([rounded(k),ran(-pi,pi),ran(.7,1.2)])
    }
    for(let j=0;j<17;j++){
      const x=ran(3.5,37.55),k=at(p,x,0,ran(-2.62,-2.39))
      groups.iris.push([rounded(k),ran(-pi,pi),ran(.28,.47)])
    }
  }
  for(let j=1;j<roads.ford.length;j++){
    const a=roads.ford[j-1],b=roads.ford[j],r=unit([b[2]-a[2],0,a[0]-b[0]])
    for(let k=0;k<27;k++){
      const p=add(mix(a,b,ran(.02,.98)),scale(r,(k%2?-1:1)*ran(2.4,3.12)))
      groups.iris.push([rounded(p),ran(-pi,pi),ran(.68,1.36)])
      if(k%5===1)groups.bloom.push([rounded(p),ran(-pi,pi),ran(.72,1.25)])
    }
  }
  for(const [name,tufts] of Object.entries(groups))plants.push({name,id:-1,center,tufts})
}
