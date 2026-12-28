import {add,scale,mix,side,unit,cross,sub,up,sampler} from './16_plan.mjs'
import {group,at,rise,polar,pi,sin,cos,tau} from './16_mesh.mjs'

// 两条叶脉之间压出中折，顶端向外披垂。顶点 alpha 只表示风的权重。
export function blade(m,p,angle,H,R,w,steps,c=1,mat='leaf') {
  const f=polar(angle),u=side(f)
  let prev
  for(let j=0;j<=steps;j++){
    const t=j/steps
    const h=H*t*(1.49-.67*t)+.075*H*sin(t*pi)
    const pivot=add(rise(p,h),scale(f,R*(.18*t+.82*t*t)))
    const W=w*(.22+.96*sin(t*pi*.84))*(1-.96*t*t*t)
    const row=[add(pivot,scale(u,-W)),rise(pivot,W*.37),add(pivot,scale(u,W))]
    const col=[c*(.37+.62*t),c*(.55+.44*t),c*(.48+.39*t),Math.pow(t,1.4)]
    if(prev){
      for(let k=0;k<2;k++){
        const uv=[[.5*k,(j-1)/steps],[.5*k,t],[.5*(k+1),t],[.5*(k+1),(j-1)/steps]]
        m.face(mat,[prev.row[k],row[k],row[k+1],prev.row[k+1]],up,1,uv,null,[prev.col,col,col,prev.col])
      }
    }
    prev={row,col}
  }
}

export function cropModels() {
  for (const low of [false,true]){
    const ran=sampler(76891),m=group(low?'sheaf_far':'sheaf','crop')
    for(let i=0;i<(low?4:8);i++){
      const a=tau*i/(low?4:8)+ran(-.16,.16),base=polar(a,ran(.02,.075))
      blade(m,base,a,ran(.63,1.06),ran(.24,.42),low?.049:.033,low?2:4,ran(.78,1))
    }
    const base=[0,0,0],top=[.05,.85,.02]
    m.tube('stem',base,top,.011,.008,4,[.87,.97,.74,.15],false)
    // 穗轴受谷粒重量弯曲，近看可分别看到两侧的小穗和芒。
    let a=top
    for(let i=0;i<(low?3:7);i++){
      const t=(i+1)/(low?3:7),b=at(top,.225*t,.435*t-.438*t*t,.055*t)
      const shade=[1,.91+.08*sin(t*3),.76+.16*t,.8]
      if(!low){
        m.tube('stem',a,b,.006,.005,3,shade,false)
        for(const sign of [-1,1]){
          const q=at(b,.016,-.051+.017*cos(t*5),sign*(.03-.014*t))
          m.tube('kernel',b,mix(b,q,.44),.003,.015,4,shade,false)
          m.tube('kernel',mix(b,q,.44),q,.015,.002,4,shade,false)
        }
      } else m.tube('kernel',a,b,.037-.012*t,.023-.014*t,4,shade,false)
      a=b
    }
    if(low)continue
    const st=group('stubble','crop')
    for(let i=0;i<7;i++){
      const a=polar(i*2.39,ran(.025,.084)),b=rise(scale(a,1.8),ran(.112,.198))
      st.tube('straw',a,b,.015,.010,4,[.9,.78,.58,0],false)
    }
    const herb=group('iris','plant')
    for(let i=0;i<9;i++)blade(herb,[0,0,0],2.399*i,ran(.35,.82),ran(.18,.46),.067,4,ran(.8,1),'reed')
    const bloom=group('bloom','plant')
    for(let i=0;i<4;i++){
      const a=i*2.4,root=polar(a,.045),head=add(polar(a,.16),[0,ran(.28,.47),0])
      bloom.tube('stem',root,head,.008,.005,4,[.5,.86,.51,.25],false)
      for(let j=0;j<5;j++){
        const t=tau*j/5
        bloom.face('flower',[head,add(rise(head,.032),polar(t-.51,.052)),add(rise(head,.02),polar(t,.086)),add(rise(head,.032),polar(t+.51,.052))],up,[.95,.91,1,.77])
      }
    }
  }
}

export function bowl(m,p,full=false,S=1) {
  const profile=[[.001,0],[.066,0],[.069,.018],[.112,.042],[.155,.1],[.161,.148],[.154,.153],[.145,.144],[.137,.103],[.098,.058],[.065,.042],[.001,.04]]
  m.lathe('china',p,profile.map(v=>scale(v,S)),24)
  m.lathe('indigo',p,[[.155,.125],[.163,.132],[.162,.14]].map(v=>scale(v,S)),24)
  m.lathe('indigo',p,[[.068,.003],[.07,.014]].map(v=>scale(v,S)),18)
  for(let i=0;i<9;i++){
    const a=tau*i/9
    const pts=[[-.11,.096,.153],[0,.074,.137],[.11,.096,.153],[0,.115,.158]].map(([d,y,r])=>add(rise(p,y*S),polar(a+d,r*S)))
    m.face('indigo',pts,polar(a),.92)
  }
  if(!full)return
  m.lathe('rice',p,[[0,.125],[.145,.128],[.139,.16],[.106,.179],[.04,.187],[0,.187]].map(v=>scale(v,S)),18)
  for(let i=0;i<54;i++){
    const r=.129*Math.sqrt(i/54),a=2.399*i
    const k=add(rise(p,(.183-1.64*r*r+.0017*cos(i*2))*S),polar(a,r*S))
    m.lathe('rice',k,[[.001,0],[.011*S,.005*S],[.009*S,.011*S],[0,.014*S]],5,.89+.1*sin(i),.61)
  }
}
export function chopsticks(m,p,angle=0,S=1) {
  for(const sign of [-1,1]){
    const a=add(p,polar(angle+pi/2,sign*.013*S)),b=add(a,polar(angle+sign*.028,.36*S))
    m.tube('lacquer',a,b,.006*S,.012*S,7)
    m.tube('brass',mix(a,b,.88),mix(a,b,.934),.012*S,.012*S,7)
  }
}
