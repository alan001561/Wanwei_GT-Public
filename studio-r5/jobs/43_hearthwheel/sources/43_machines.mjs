import {X,Y,Z,O,add,sub,mul,rot,apply,radial,pi,tau,sin,cos,lerp} from './43_mesh.mjs'
const seq=(n,f)=>Array.from({length:n},(_,i)=>f(i,i*tau/n))
const sides=[-1,1]
const axle=(g,p=O,r=.16,l=.42,axis=Z)=>{
  g.cyl(1,p,r,l,18,axis,.013)
  for(const s of sides){
    let q=add(p,mul(axis,s*l*.44))
    g.ring(3,q,r*.96,r*1.14,l*.09,16,axis)
    g.cyl(4,add(p,mul(axis,s*l*.5)),r*.43,.036,10,axis,.006)
  }
}
const post=(g,p,h,w=.18)=>{
  const q=(x,y,z)=>add(p,[x,y,z])
  g.box(0,q(0,.085,0),[w*1.64,.17,w*1.64],.022)
  g.box(1,q(0,h/2+.07,0),[w,h-.14,w],.016)
  for(let y of [.23,h-.093]){
    g.box(3,q(0,y,0),[w+.022,.072,w+.024],.005)
    g.stud(q(0,y,w*.5+.016))
  }
  g.box(2,q(0,h+.027,0),[w*.54,.06,w*.65],.006)
  g.nick(q(-w*.3,h-.34,w*.5+.001),Y,[-1,0,0],.19)
}
function table(g,h,w,d,top=2){
  for(let s of sides)for(let t of sides)post(g,[s*(w*.5-.15),0,t*(d*.5-.15)],h-.078,.11)
  for(let t of sides)g.box(1,[0,.33,t*(d*.5-.15)],[w-.08,.092,.075])
  g.box(top,[0,h-.055,0],[w,.11,d],.017)
  g.nick([-.38,h+.001,.31],X,[0,0,-1],.3,1)
  g.hit([0,h*.5,0],[w,h,d])
}
function bearing(g,w=.76,h=.52,r=.17) {
  g.box(1,[0,-h*.52,0],[w+.17,.14,.44],.021)
  for(const s of sides){
    g.box(1,[s*(r+.093),0,0],[.18,h,.32],.021)
    g.box(3,[s*(r+.096),0,0],[.051,h+.16,.342],.004)
    g.cyl(4,[s*(r+.096),h*.5+.09,0],.048,.049,6)
    g.stud([s*(r+.096),-.17,.18])
  }
  g.ring(3,O,r*.76,r+.042,.37,24,Z)
  g.ring(4,O,r*.78,r*.965,.405,24,Z)
  g.box(1,[0,h*.5+.037,0],[w,.116,.37],.018)
  g.anchor('轴颈',O,Z);g.anchor('脚榫',[0,-h*.52-.07,0])
}
// 正齿，标准 20° 压力角。齿根到基圆径向引入，渐开线按半径反算展开角。
function gear(g,n,m,w,spokes) {
  const p=n*m/2,b=p*cos(pi/9),root=p-1.25*m,tip=p+m
  const inv=a=>Math.tan(a)-a
  const da=r=>pi/(2*n)+inv(pi/9)-inv(Math.acos(Math.min(1,b/r)))-.0017
  g.part('榆木轮辋')
  g.ring(1,O,root-.115,root+.003,w,n*2,Z,.009)
  g.ring(3,O,root-.139,root-.085,w+.03,n*2,Z)
  g.part('渐开线齿和磨亮的前缘')
  seq(n,(i,a)=>{
    const steps=g.lo?1:4
    let first=Math.max(root,b)
    const flank=Array.from({length:steps+1},(_,k)=>first+(tip-first)*k/steps)
    if(root<first)flank.unshift(root-.004)
    const outline=[...flank.map(r=>radial(r,a-da(r))),...flank.slice().reverse().map(r=>radial(r,a+da(r)))]
    let front=outline.map(v=>add(v,[0,0,w*.47])),back=outline.map(v=>add(v,[0,0,-w*.47]))
    for(let j=0;j<flank.length-1;j++){
      const k=front.length-j-1
      g.f(i%4?2:1,[front[j],front[j+1],front[k-1],front[k]],.94)
      g.f(1,[back[k],back[k-1],back[j+1],back[j]])
    }
    for(let j=0;j<outline.length-1;j++){
      let k=j+1
      g.f(j===flank.length-1?4:2,[back[j],back[k],front[k],front[j]],1.05)
    }
    if(!g.lo&&i%2===0)g.stud(radial(root-.053,a,w*.5),Z,.018,3)
  })
  g.part('楔榫辐与轴销')
  seq(spokes,(_,a)=>{
    let d=radial(1,a)
    g.beam(1,mul(d,.06),mul(d,root-.084),.119,w*.64,.011)
    for(let r of [.235,root-.155])g.stud(radial(r,a,w*.33),Z,.022)
    g.box(2,radial(root-.106,a,w*.49),[.05,.08,.049],.006,rot(a))
  })
  g.ring(4,O,.115,.217,w+.068,24,Z)
  axle(g,O,.128,w+.24)
  g.box(3,[0,.124,w*.5+.068],[.056,.045,.115])
  g.anchor('键槽',O,Z);g.anchor('分度圆',[p,0,0],Z)
}
function wheel(g,r,depth,n,paint) {
  g.part('双侧轮缘')
  for(let s of sides){
    let u=s*depth*.43
    g.ring(1,[0,0,u],r*.805,r*.907,r*.055,n*3,Z,.018)
    g.ring(3,[0,0,u],r*.883,r*.912,r*.061,n*3,Z)
    g.ring(paint,[0,0,u],r*.798,r*.822,r*.063,n*3,Z)
  }
  g.part('斗板与榫楔')
  seq(n,(i,a)=>{
    let A=rot(a+.17),t=radial(.927*r,a)
    g.box(i%5?2:1,t,[r*.22,r*.029,depth],.017,A,.83+(i%5)*.042)
    if(!g.lo)for(let s of sides){
      g.box(1,radial(.871*r,a,s*depth*.38),[.1*r,.049*r,.12],.009,rot(a+.17))
      g.stud(radial(.86*r,a,s*(depth*.43+r*.031)),Z,.012*r)
      g.nick(radial(.92*r,a,s*depth*.5+.001),radial(1,a+.17),radial(1,a+.17+pi/2),.068*r,1)
    }
    if(i%2===0){
      for(let s of sides){
        let p=radial(.097*r,a+.13,s*depth*.21),q=radial(.864*r,a,s*depth*.4)
        g.beam(1,p,q,r*.059,r*.047,.019)
        g.box(paint,radial(.80*r,a,s*depth*.445),[r*.093,r*.061,.128],.01,rot(a))
        if(!g.lo)g.stud(radial(.796*r,a,s*(depth*.445+.065)),Z,.014*r)
      }
      if(!g.lo)g.beam(2,radial(.41*r,a,depth*.32),radial(.801*r,a+tau*2/n,depth*.38),.027*r,.036*r)
    }
  })
  g.part('抱箍轮心')
  axle(g,O,r*.147,depth*1.17)
  g.ring(4,O,r*.139,r*.19,depth*.59,30,Z)
  g.box(3,[0,0,depth*.6],[r*.19,r*.053,.061])
  g.anchor('动力轴',O,Z);g.anchor('进水唇',[-r,0,0],Y)
}
function crate(g,w,d,h){
  for(let i=-2;i<=2;i++)g.box(2,[i*w/5,.047,0],[w/5-.005,.094,d],.004)
  for(let s of sides){
    for(let t of sides)g.box(1,[s*(w*.5-.049),h*.5,t*(d*.5-.053)],[.087,h,.082],.008)
    for(let i=0;i<3;i++){
      g.box(2,[0,.1+(i+.5)*(h-.1)/3,s*(d*.5-.013)],[w,(h-.1)/3-.007,.028],.003)
      g.box(1,[s*(w*.5-.018),.1+(i+.5)*(h-.1)/3,0],[.037,(h-.1)/3-.007,d-.055],.003)
    }
    for(let t of sides)g.stud([s*(w*.5-.053),h-.093,t*d*.5],Z,.017)
  }
  g.anchor('箱底中线',[0,.094,0])
}
function basket(g,r,h,lid=false) {
  const r0=r*.762
  g.cyl(5,[0,.034,0],r0,.068,26,Y,.012)
  g.lathe(5,O,[[r0,.047],[r,h-.022],[r-.028,h],[r-.032,h-.047],[r0-.016,.061]],32,Y,.92,true)
  const n=g.lo?4:11
  for(let i=0;i<n;i++){
    let y=.069+(h-.085)*i/n,rr=r0+(r-r0)*(y-.047)/(h-.069)
    g.ring(i%4===3?9:5,[0,y,0],rr-.009,rr+.009,i%4===3?.022:.014,26,Y,.002,i%2?.84:1.09)
  }
  g.ring(1,[0,h-.015,0],r-.049,r+.024,.047,30,Y)
  if(!g.lo)seq(28,(_,a)=>g.pipe(5,[r0*cos(a),.032,r0*sin(a)],[r*cos(a),h,r*sin(a)],.009,5,1.18))
  if(lid){
    g.cyl(5,[0,h+.012,0],r*.965,.05,24,Y,.014)
    g.cord(9,seq(13,(i)=>[.113*cos(i*pi/12),h+.03+.086*sin(i*pi/12),0]),.018)
  }
  g.anchor('盛放面',[0,.069,0])
}
function cake(g,c,yaw=0){
  g.lathe(11,c,[[.122,0],[.138,.018],[.139,.064],[.132,.083],[.106,.095],[.039,.105]],24,Y,.99)
  for(let i=0;i<6;i++){
    let a=yaw+i*tau/6
    g.cyl(11,add(c,[.109*cos(a),.048,.109*sin(a)]),.038,.082,9,Y,.012,.98)
  }
  g.lathe(8,add(c,[0,.104,0]),[[.024,0],[.024,.008],[.013,.014]],9)
  if(!g.lo)for(let s of sides)g.box(10,add(c,[s*.046,.105,.004]),[.044,.008,.016],.003,rot(-s*.32,Y))
}
function steaming(g,r,h) {
  g.cyl(5,[0,.031,0],r,.061,28)
  g.ring(2,[0,h*.5,0],r-.035,r,h,32,Y,.009)
  for(let t of [.03,h-.029])g.ring(5,[0,t,0],r-.008,r+.012,.026,30)
  for(let i=-4;i<=4;i++)g.box(2,[0,.062,i*r*.19],[1.75*Math.sqrt(r*r-(i*r*.19)**2),.025,.036],.003)
  for(let s of sides)g.box(1,[s*r,h*.67,0],[.067,.057,.173])
  g.anchor('屉底',[0,.075,0]);g.anchor('提耳',[r,h*.67,0],X)
}
export function machines(lib) {
 const mechanical=(id,label,fn,extra={})=>lib.put(id,label,'传动',fn,extra)
 const rope=(id,label,fn,extra={})=>lib.put(id,label,'悬运',fn,extra)
 const cook=(id,label,fn,extra={})=>lib.put(id,label,'食作',fn,extra)
 mechanical('paddle','斜斗水车',g=>wheel(g,2.68,1.09,24,8),{axis:'Z',turn:true})
 mechanical('crown','迎鹭大轮',g=>wheel(g,11.4,3.76,36,4),{axis:'Z',turn:true})
 const gears=[[36,.085,.211,9],[24,.085,.21,6],[30,.072,.188,10],[20,.072,.188,5]]
 for(const [n,m,w,s] of gears)mechanical('gear'+n,n+' 齿榆木销轮',g=>gear(g,n,m,w,s),{teeth:n,module:m,radius:n*m/2,axis:'Z',turn:true})
 mechanical('journal','对开铜衬轴瓦',g=>bearing(g))
 mechanical('axle','穿梁铁箍通轴',g=>{
   axle(g,O,.128,2.48);for(let s of sides)g.box(4,[0,.137,s*.91],[.067,.045,.28],.005)
   g.anchor('前键',[0,0,1.24],Z);g.anchor('后键',[0,0,-1.24],Z)
 })
 mechanical('trestle','架轴斜撑',g=>{
   for(let s of sides){
     post(g,[s*.68,0,0],1.906,.216)
     g.beam(1,[s*.66,.67,0],[s*.097,1.8,0],.14,.16)
     g.beam(1,[s*.68,1.39,.025],[s*.68,.074,.65],.13,.14)
   }
   g.box(2,[0,1.89,0],[1.83,.188,.341],.019)
   g.anchor('瓦座',[0,1.984,0],Z)
   g.hit([0,.95,.25],[1.83,1.91,.99])
 })
 mechanical('cam','三瓣举杵凸轮',g=>{
   g.ring(1,O,.106,.392,.263,24,Z);axle(g,O,.12,.484)
   seq(3,(_,a)=>{
     g.box(1,radial(.426,a),[.422,.214,.214],.032,rot(a-.09))
     g.cyl(4,radial(.615,a),.099,.251,12,Z,.015);g.stud(radial(.616,a,.132))
   })
   g.anchor('扬程端',[.714,0,0],Z);g.anchor('凸轮心',O,Z)
 },{turn:true,axis:'Z'})
 mechanical('sluice','提闸门架',g=>{
   for(let s of sides){
     post(g,[s*1.03,0,0],2.64,.203)
     for(let k of sides)g.box(3,[s*.917,1.11,k*.117],[.087,2.14,.055],.006)
     g.beam(1,[s*1.03,.86,0],[s*1.03,.09,-.65],.108,.11)
   }
   g.box(1,[0,2.56,0],[2.59,.22,.34],.024)
   g.box(0,[0,.11,0],[2.31,.22,.531],.027)
   g.ring(4,[0,2.699,0],.058,.12,.088,15,Y)
   g.anchor('升降槽',[0,.22,0]);g.anchor('闸柄',[.68,1.3,.29],Z)
   g.hit([0,1.33,0],[2.407,2.66,.41])
 })
 mechanical('shutter','百叶挡水板',g=>{
   for(let i=0;i<7;i++)g.box(1,[0,.083+i*.166,0],[1.881,.165,.16],.008)
   for(let s of sides) {
     g.box(3,[s*.593,.581,.091],[.089,1.154,.04],.006)
     for(let i of [0,2,4,6])g.stud([s*.593,.083+i*.166,.119])
   }
   g.cyl(4,[0,1.832,0],.056,1.61,14)
   g.box(8,[0,.555,.094],[.438,.438,.038],.01,rot(pi/4));g.anchor('闭底',O)
 })
 mechanical('ratchet','棘轮闸柄',g=>{
   g.ring(4,O,.377,.439,.084,30,Z)
   seq(6,(_,a)=>g.beam(3,O,radial(.409,a),.051,.055))
   axle(g,O,.085,.391)
   g.cyl(8,[.399,0,.139],.049,.281,13,Z,.013)
   g.anchor('拿取',[.399,0,.256],Z)
 },{turn:true,axis:'Z'})
 mechanical('pestle','铁靴舂米杵',g=>{
   g.lathe(2,[0,0,0],[[.109,0],[.132,.068],[.13,.287],[.072,.356],[.067,1.84],[.079,1.91]],15)
   for(let y of [.087,.262,1.731])g.ring(3,[0,y,0],.051,y>1?.086:.139,.071,15)
   g.box(1,[0,1.49,0],[.523,.123,.139],.014);g.stud([0,1.49,.082])
   g.anchor('杵底',O);g.anchor('抬耳',[-.244,1.49,0])
 })
 mechanical('mortar','凿岩舂臼',g=>{
   g.lathe(0,O,[[.362,0],[.427,.067],[.463,.412],[.419,.534],[.353,.555],[.309,.496],[.225,.161],[.103,.139],[0,.139]],28,Y,.96,false,false)
   g.ring(3,[0,.097,0],.392,.451,.077,22)
   g.anchor('臼心',[0,.14,0]);g.hit([0,.265,0],[.89,.53,.89])
 })
 mechanical('hammer','脚碓横梁',g=>{
   g.box(1,O,[2.401,.17,.186],.016);axle(g,O,.139,.55)
   g.box(2,[-.91,.087,0],[.417,.045,.302],.005)
   for(let x of [-1.067,.773,1.087])g.box(3,[x,0,0],[.069,.193,.216],.009)
   g.stud([1.077,.021,.11]);g.anchor('支点',O,Z);g.anchor('杵榫',[.952,0,0])
 })
 mechanical('handpress','踏碓枢座',g=>{
   for(let s of sides)post(g,[0,0,s*.185],.764,.163)
   g.box(0,[0,.069,0],[.624,.138,.799],.02)
   g.ring(4,[0,.759,0],.094,.152,.504,16,Z)
   g.anchor('支点',[0,.759,0],Z);g.hit([0,.39,0],[.624,.78,.799])
 })
 mechanical('millbase','放射咬花下磨',g=>{
   table(g,.732,1.59,1.59,1)
   g.lathe(0,O,[[.585,.732],[.624,.789],[.624,.968],[.602,.991]],30,Y,1,false,false)
   g.ring(0,[0,.816,0],.61,.716,.102,32)
   g.cyl(4,[0,.996,0],.083,.397,16)
   g.box(2,[0,.814,.822],[.268,.066,.339])
   for(let s of sides)g.box(1,[s*.144,.853,.829],[.038,.101,.391])
   g.anchor('上磨座',[0,.992,0]);g.anchor('落粉口',[0,.812,.972],Z)
 })
 mechanical('millstone','凿纹飞磨',g=>{
   g.lathe(0,O,[[.093,0],[.556,0],[.602,.034],[.604,.242],[.557,.28],[.123,.28],[.093,.224]],36,Y,.92,true,false)
   g.ring(3,[0,.141,0],.598,.618,.059,32)
   for(let i=0;i<(g.lo?8:24);i++){
     let a=tau*i/(g.lo?8:24)
     g.beam(0,[.17*cos(a),.279,.17*sin(a)],[.537*cos(a+.33),.279,.537*sin(a+.33)],.012,.006,0,.58)
   }
   g.cyl(1,[.469,.412,0],.048,.296,12,Y,.009)
   g.ring(4,[.469,.301,0],.04,.071,.041,12)
   g.anchor('磨眼',O);g.anchor('推柄',[.469,.541,0])
 },{turn:true,axis:'Y'})
 mechanical('hopper','收口落谷斗',g=>{
   g.lathe(2,O,[[.128,0],[.128,.154],[.479,.583],[.489,.687],[.453,.687],[.454,.599],[.096,.146],[.096,0]],8,Y,1,true,false)
   for(let [y,r] of [[.091,.143],[.637,.494]])g.ring(3,[0,y,0],r-.023,r,.047,8)
   for(let s of sides)g.box(1,[s*.411,.326,0],[.083,.651,.081],.009)
   g.stud([.411,.512,.046]);g.anchor('斗嘴',O);g.anchor('添谷',[0,.693,0])
 })
 mechanical('trough','榫接溜槽',g=>{
   for(let i=-2;i<=2;i++)g.box(2,[i*.138,.04,0],[.137,.08,2.46],.008)
   for(let s of sides)g.box(1,[s*.336,.152,0],[.066,.311,2.46],.009)
   for(let z of [-.919,0,.919]){
     g.box(3,[0,.018,z],[.769,.039,.093],.006)
     for(let s of sides){g.box(3,[s*.359,.145,z],[.038,.29,.094],.005);g.stud([s*.359,.297,z],Y)}
   }
   g.anchor('槽头',[0,.08,-1.23],Z);g.anchor('槽尾',[0,.08,1.23],Z)
 })
 mechanical('sieve','摇筛弓架',g=>{
   table(g,.75,1.76,1.21)
   for(let s of sides){
     g.box(1,[s*.762,.916,0],[.131,.367,.787])
     g.cyl(4,[s*.768,1.067,0],.081,.243,14,X)
   }
   g.ring(2,[0,1.04,0],.566,.643,.174,28)
   g.cyl(5,[0,.996,0],.588,.034,26)
   if(!g.lo)for(let i=-7;i<=7;i++)g.box(5,[0,1.015,i*.072],[Math.sqrt(.55**2-(i*.072)**2)*2,.005,.009],0,undefined,.57)
   g.anchor('筛心',[0,1.023,0]);g.anchor('偏轴',[.771,1.067,0],X)
 })
 mechanical('auger','螺旋拨料轴',g=>{
   axle(g,O,.057,2.36)
   const n=g.lo?36:104
   for(let i=0;i<n;i++) {
     let p=(j,r,z)=>radial(r,j/n*tau*4.25,-1.03+j/n*2.06+z)
     g.f(4,[p(i,.047,0),p(i,.21,0),p(i+1,.21,0),p(i+1,.047,0)])
     g.f(3,[p(i,.21,0),p(i,.21,.012),p(i+1,.21,.012),p(i+1,.21,0)])
     g.f(1,[p(i,.047,.012),p(i+1,.047,.012),p(i+1,.21,.012),p(i,.21,.012)])
   }
   g.anchor('螺旋端',[0,0,1.18],Z)
 },{turn:true,axis:'Z'})
 mechanical('press','榫锁压糕模',g=>{
   table(g,.68,1.69,.979)
   for(let s of sides){
     g.box(1,[s*.643,1.211,0],[.142,1.066,.175])
     g.stud([s*.643,1.633,.112]);g.box(3,[s*.643,.809,0],[.164,.076,.202])
   }
   g.box(1,[0,1.624,0],[1.636,.19,.19])
   g.box(2,[0,.817,0],[1.049,.2,.682])
   for(let i=-1;i<=1;i++)g.ring(4,[.307*i,.926,0],.108,.14,.06,12)
   g.cyl(3,[0,1.492,0],.05,.732,15)
   g.box(1,[0,1.127,0],[.972,.135,.622])
   g.cyl(2,[0,1.79,0],.045,.942,10,X)
   g.anchor('取模',[0,.969,.221]);g.anchor('扳杆',[.421,1.79,0],X)
 })
 mechanical('valve','分流铜舌',g=>{
   g.lathe(4,O,[[.142,-.55],[.141,.13],[.213,.263],[.205,.472],[.163,.497],[.156,.27],[.105,.158],[.105,-.55]],18,Z,1,true)
   g.ring(3,[0,0,-.477],.133,.228,.061,14,Z)
   g.cyl(3,[0,.182,-.082],.034,.362,10)
   g.box(8,[.117,.329,-.081],[.306,.064,.067])
   g.anchor('入流',[0,0,-.55],Z);g.anchor('出流',[0,0,.49],Z)
 })
 mechanical('windlass','卷闸绞盘',g=>{
   axle(g,O,.176,1.516,X)
   for(let s of sides){
     g.cyl(1,[s*.482,0,0],.347,.099,20,X,.013)
     g.ring(4,[s*.482,0,0],.304,.359,.105,20,X)
   }
   const p=seq(g.lo?36:127,(i,a)=>[-.419+i*(.838/(g.lo?35:126)),.206*cos(11*a),.206*sin(11*a)])
   g.cord(9,p,.036,7);g.anchor('转轴',O,X)
 },{turn:true,axis:'X'})
 mechanical('coupler','错榫联轴器',g=>{
   for(let s of sides){
     g.ring(3,[0,0,s*.117],.128,.269,.135,22,Z)
     g.ring(4,[0,0,s*.179],.127,.184,.064,22,Z)
   }
   seq(8,(i,a)=>{
     g.box(i%2?1:2,radial(.213,a),[.087,.106,.117],.008,rot(a))
     g.cyl(4,radial(.219,a),.023,.404,8,Z)
   })
   g.anchor('对心',O,Z)
 },{turn:true,axis:'Z'})
 mechanical('spindle','下磨拨叉轴',g=>{
   g.box(0,[0,.085,0],[.72,.17,.731],.027)
   g.cyl(3,[0,.581,0],.133,1.028,18,Y,.014)
   g.ring(4,[0,.243,0],.127,.31,.127,20)
   for(let s of sides){
     g.box(1,[s*.277,.981,0],[.519,.154,.166],.011)
     g.box(4,[s*.432,1.083,0],[.138,.211,.089],.01)
     g.stud([s*.432,1.056,.083])
   }
   g.anchor('拨叉',[0,1.188,0]);g.hit([0,.541,0],[.765,1.082,.765])
 })
 mechanical('roller','箍边输送辊',g=>{
   g.cyl(1,O,.147,.758,18,X,.016)
   g.cyl(3,O,.06,1.113,14,X)
   for(let s of sides){
     g.ring(4,[s*.365,0,0],.138,.192,.057,16,X)
     g.box(1,[s*.473,-.086,0],[.106,.421,.252],.009)
     g.cyl(4,[s*.472,0,0],.096,.132,16,X)
   }
   g.anchor('辊芯',O,X);g.anchor('承面',[0,.147,0])
 })
 mechanical('conveyor','链板输谷架',g=>{
   for(let s of sides)for(let t of sides)post(g,[s*.474,0,t*1.171],.87,.141)
   for(let s of sides){
     g.box(1,[s*.474,.792,0],[.169,.146,3.194])
     g.beam(1,[s*.474,.121,-1.171],[s*.474,.716,1.171],.095,.096)
     g.box(3,[s*.473,1.029,0],[.094,.066,3.093],.004)
   }
   for(let i=-5;i<=5;i++){
     g.box(2,[0,1.081,i*.233],[.793,.064,.229],.006)
     if(!g.lo)for(let s of sides)g.stud([s*.327,1.116,i*.233],Y,.017,3)
   }
   for(let s of sides)g.anchor(s===1?'尾辊':'首辊',[0,.963,s*1.427],X)
   g.hit([0,.55,0],[1.116,1.1,3.207])
 })
 mechanical('flume','燕尾渡水槽',g=>{
   for(let j=-2;j<=2;j++)g.box(1,[j*.359,.084,0],[.357,.168,3.4])
   for(let s of sides)g.box(2,[s*.841,.324,0],[.151,.647,3.4])
   for(let t of [-1.281,0,1.281]){
     g.box(1,[0,-.067,t],[2.087,.16,.201],.013)
     for(let s of sides) {
       g.box(3,[s*.933,.249,t],[.06,.789,.103])
       g.box(2,[s*.841,.671,t],[.102,.097,.129])
       g.stud([s*.933,.583,t],Y)
     }
   }
   g.anchor('渡口',[0,.168,-1.7],Z);g.anchor('溢口',[0,.168,1.7],Z)
 })
 mechanical('governor','双锤限速架',g=>{
   g.cyl(1,[0,.66,0],.081,1.32,15,Y,.01)
   for(let y of [.113,.477,1.23])g.ring(4,[0,y,0],.078,.143,.122,16)
   for(let s of sides){
     g.beam(3,[0,1.23,0],[s*.491,.74,0],.056,.054)
     g.beam(3,[0,.477,0],[s*.327,.906,0],.054,.052)
     g.stud([s*.327,.906,.032])
     g.lathe(4,[s*.491,.677,0],[[.067,-.136],[.122,-.093],[.128,.051],[.074,.113]],16)
   }
   g.anchor('回转底',O)
 },{turn:true,axis:'Y'})
 rope('sheave','夹绳双缘轮',g=>{
   g.lathe(4,O,[[.084,-.107],[.329,-.107],[.358,-.081],[.354,-.052],[.271,-.024],[.271,.024],[.354,.052],[.358,.081],[.329,.107],[.084,.107]],26,Z,1,true)
   axle(g,O,.088,.372);seq(6,(_,a)=>g.stud(radial(.207,a,.115),Z,.026,3))
   g.anchor('绳槽',[0,.271,0],Z);g.anchor('轮心',O,Z)
 },{turn:true,axis:'Z'})
 rope('gantry','吊篮挑梁',g=>{
   for(let s of sides){
     post(g,[s*1.16,0,0],4.53,.243)
     g.beam(1,[s*1.16,3.43,0],[s*.331,4.231,0],.173,.172)
     for(let t of sides)g.beam(1,[s*1.16,1.452,0],[s*1.16,.065,t*.884],.143,.143)
     g.hit([s*1.16,2.257,0],[.39,4.514,1.87])
   }
   g.box(1,[0,4.33,0],[3.091,.237,.288],.021)
   for(let s of sides)g.box(3,[s*.198,3.858,0],[.06,.791,.263],.006)
   g.cyl(4,[0,3.68,0],.088,.511,16,X)
   g.anchor('承载轴',[0,3.68,0],X);g.anchor('走索',[0,3.951,0],Z)
 })
 rope('trolley','滑车耳板',g=>{
   for(let s of sides){
     g.box(3,[s*.139,-.101,0],[.042,.446,.616],.008)
     for(let t of sides)g.cyl(4,[0,0,t*.189],.103,.312,14,X,.011)
   }
   g.ring(4,[0,-.339,0],.097,.132,.125,15,X)
   g.anchor('滑面',[0,-.103,0],Z);g.anchor('提吊环',[0,-.412,0],X)
 })
 rope('crate','验空底接料箱',g=>{crate(g,1.17,.873,.631);g.hit([0,.315,0],[1.17,.63,.873])})
 rope('carrier','提绳外送篾篮',g=>{
   basket(g,.516,.54)
   for(let s of sides)for(let t of sides){
     g.cord(9,[[s*.335,.463,t*.335],[s*.334,.584,t*.335],[s*.052,1.016,0]],.022)
     g.stud([s*.33,.437,t*.368],Z,.024)
   }
   g.ring(4,[0,1.077,0],.061,.094,.054,14,X)
   g.anchor('提环',[0,1.149,0],X);g.anchor('拿取',[.505,.477,0],X)
 })
 rope('bollard','系缆蘑菇桩',g=>{
   post(g,O,.849,.209)
   g.cyl(3,[0,.868,0],.196,.119,14,Y,.014)
   for(let i=0;i<4;i++)g.ring(9,[0,.479+i*.051,0],.117,.173,.049,15)
   g.anchor('结扣',[0,.633,.162],Z);g.hit([0,.465,0],[.39,.93,.39])
 })
 rope('brake','落篮闸靴',g=>{
   g.box(0,[0,.091,0],[.922,.182,.617],.02)
   for(let s of sides)post(g,[s*.219,.162,0],.492,.112)
   g.cyl(4,[0,.651,0],.096,.644,14,X)
   g.beam(1,[0,.306,-.31],[0,1.241,.519],.109,.108)
   g.cyl(8,[0,1.241,.519],.053,.461,12,X)
   g.anchor('踏板',[0,.306,-.31],X);g.hit([0,.41,0],[.92,.82,.61])
 })
 cook('kiln','券火蒸灶',g=>{
   g.lathe(14,O,[[.837,0],[.873,.106],[.835,.164],[.809,.802],[.744,.903],[.668,.939]],24,Y,1,false,false)
   for(let i=0;i<5;i++)g.ring(i===4?0:14,[0,.207+.167*i,0],.68,.855-i*.011,.032,24,Y,.004,.79)
   g.cyl(3,[0,.941,0],.649,.083,28,Y,.013)
   g.ring(4,[0,.995,0],.46,.551,.062,29)
   g.box(3,[0,.354,.834],[.646,.391,.081],.024)
   for(let i=-3;i<=3;i++){
     g.box(15,[i*.073,.326,.878],[.034,.246-.007*i*i,.022],.006)
     g.stud([i*.073,.504,.886],Z,.014)
   }
   g.anchor('笼座',[0,1.027,0]);g.anchor('灰膛',[0,.251,.893],Z)
   g.hit([0,.506,0],[1.672,1.012,1.682])
 })
 cook('steamer','交箍蒸笼',g=>steaming(g,.517,.269))
 cook('tray','分糕双层食笼',g=>{
   steaming(g,.459,.173)
   seq(4,(i,a)=>cake(g,[.237*cos(a),.079,.237*sin(a)],a))
   cake(g,[0,.08,0]);g.anchor('提笼',[0,.19,0])
 })
 cook('cake','红梅雪团',g=>{cake(g,O);g.anchor('掌心',O)})
 cook('lid','斜篾笼盖',g=>{
   g.lathe(5,O,[[.512,0],[.529,.047],[.501,.082],[.122,.184],[.062,.188]],26)
   g.cord(1,seq(17,i=>[.119*cos(i*pi/16),.174+.104*sin(i*pi/16),0]),.023)
   g.ring(2,[0,.048,0],.501,.539,.051,26);g.anchor('拿取',[0,.288,0])
 })
 cook('grain','捧谷箩',g=>{
   basket(g,.387,.411)
   g.lathe(11,O,[[.346,.352],[.332,.424],[.228,.487],[.089,.496]],20)
   if(!g.lo)seq(68,(_,a)=>{
     let r=.311*Math.sqrt(g.r()),y=.501-.713*r*r
     g.box(g.r()<.142?5:11,[r*cos(a),y,r*sin(a)],[.029,.012,.014],.004,rot(a*7,Y),g.r()*.19+.823)
   })
   g.anchor('抓米',[0,.5,0]);g.hit([0,.224,0],[.731,.448,.731])
 })
 cook('basket','素篾储筐',g=>{basket(g,.441,.516,true);g.anchor('提手',[0,.632,0])})
 cook('board','制糕案',g=>{table(g,.839,2.302,1.032);g.anchor('案面',[0,.839,0]);g.anchor('取物',[0,.839,.516],Z)})
 cook('jar','青釉养浆瓮',g=>{
   g.lathe(13,O,[[.196,0],[.258,.052],[.324,.276],[.307,.463],[.215,.556],[.208,.621],[.231,.658],[.227,.693],[.172,.693],[.162,.532],[.258,.385],[.231,.104],[0,.081]],23)
   g.ring(9,[0,.592,0],.184,.218,.027,22)
   for(let s of sides)g.ring(13,[s*.235,.526,0],.039,.077,.052,12,Z)
   g.anchor('瓮口',[0,.697,0]);g.hit([0,.337,0],[.622,.674,.622])
 })
 cook('bowl','对席小碗',g=>{
   g.lathe(13,O,[[.074,0],[.081,.031],[.164,.114],[.165,.144],[.149,.144],[.138,.118],[.074,.055],[0,.055]],20)
   g.ring(4,[0,.143,0],.151,.169,.009,20);g.anchor('取碗',[0,.072,0])
 })
 cook('roll','木擀和粉杆',g=>{
   g.cyl(2,[0,.072,0],.072,.537,16,X,.018)
   for(let s of sides){g.cyl(1,[s*.324,.072,0],.039,.172,15,X,.011);g.ring(4,[s*.292,.072,0],.029,.043,.021,12,X)}
   g.anchor('握处',[.338,.072,0],X)
 })
}
