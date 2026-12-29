// 千轮灶栈的米制制坯工具。右手系，面法线按逆时针保存，送 Godot 时翻索引。
import fs from 'node:fs'
import path from 'node:path'
import {fileURLToPath} from 'node:url'
export const root=path.dirname(path.dirname(fileURLToPath(import.meta.url)))
export const proj=path.join(root,'project/districts/glass_deep/43_hearthwheel')
export const data=path.join(proj,'art43')
// 固定交件中的大文件与本组制坯目录共用同卷数据。禁止原地截断，重制时须保全旧编号。
export function writableMaster(...names) {
  if(path.basename(path.dirname(root))==='handoff')throw Error('固定版源件只读，请在独立工作版重制')
  fs.mkdirSync(data,{recursive:true})
  for(const name of names){
    const file=path.join(data,name)
    if(path.basename(name)!==name)throw Error('仅能写入本组 art43')
    if(fs.existsSync(file)){
      const stat=fs.lstatSync(file)
      if(!stat.isFile()||stat.nlink>1)throw Error('已封存的 '+name+' 不允许覆盖。请在独立工作版本重制。')
    }
  }
}
export const tau=Math.PI*2,pi=Math.PI, sin=Math.sin,cos=Math.cos
export const add=(a,b)=>a.map((x,i)=>x+b[i]), sub=(a,b)=>a.map((x,i)=>x-b[i]),mul=(a,s)=>a.map(x=>x*s)
export const dot=(a,b)=>a.reduce((s,x,i)=>s+x*b[i],0)
export const cross=([a,b,c],[x,y,z])=>[b*z-c*y,c*x-a*z,a*y-b*x]
export const norm=v=>mul(v,1/(Math.hypot(...v)||1))
export const lerp=(a,b,t)=>add(a,mul(sub(b,a),t))
export const X=[1,0,0],Y=[0,1,0],Z=[0,0,1],O=[0,0,0]
export const spin=(v,a,axis=Z)=>add(add(mul(v,cos(a)),mul(cross(axis,v),sin(a))),mul(axis,dot(v,axis)*(1-cos(a))))
export const rot=(a,axis=Z)=>[spin(X,a,axis),spin(Y,a,axis),spin(Z,a,axis)]
export const apply=(m,p)=>add(mul(m[0],p[0]),add(mul(m[1],p[1]),mul(m[2],p[2])))
export const basis=(n)=>{let z=norm(n),x=norm(cross(Math.abs(z[1])>.96?Z:Y,z));return [x,cross(z,x),z]}
export const radial=(r,a,z=0)=>[r*cos(a),r*sin(a),z]
export const rng=seed=>()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296}
export const mats=['沉青条岩','烟熏榆木','桐木新切','发蓝锻铁','熟铜','编篾','青黛瓦','稻壳灰泥','朱漆','苎麻绳','苔叶','雪米','岩带青苔','窑绿釉','烟火砖','灯纸']
const pitch=[1.55,1.45,1.14,.54,.43,.32,.73,1.35,1.12,.19,.65,.31,2.7,.51,.7,.36]
const corners=(o,a,b,c,d)=>[a,b,c,d].map(p=>add(o,p))
export class Mesh {
  constructor(lo=false,seed=43841) {
    this.lo=lo; this.v=[]; this.i=[]; this.r=rng(seed); this.hooks=[]; this.hulls=[]
    this.mn=[Infinity,Infinity,Infinity];this.mx=mul(this.mn,-1)
    this.parts=[];this.ids=new Set()
  }
  anchor(name,p,axis=Y) {this.hooks.push({name,p,axis})}
  hit(center,size,yaw=0) {this.hulls.push({center,size,yaw})}
  part(name) { this.parts.push([this.i.length/3,name]) }
  f(m,p,shade=1,uv=null,ns=null) {
    const e=sub(p[1],p[0]),v=cross(e,sub(p[2],p[0]))
    if(Math.hypot(...v)<1e-9)return
    let n=norm(v),t=norm(e),b=cross(n,t),idx=this.v.length/10
    const k=1/pitch[m]
    this.ids.add(m)
    for(let j=0;j<p.length;j++){
      const s=p[j]
      for(let a=0;a<3;a++){this.mn[a]=Math.min(s[a],this.mn[a]);this.mx[a]=Math.max(s[a],this.mx[a])}
      this.v.push(...s,...(ns?ns[j]:n),...(uv?uv[j]:[dot(s,t)*k,dot(s,b)*k]),m,Array.isArray(shade)?shade[j]:shade)
    }
    for(let j=1;j<p.length-1;j++) this.i.push(idx,idx+j,idx+j+1)
  }
  // 带削边的八角榫木。三轴可旋，传入局部正交基。
  box(m,c,d,r=.012,frame=[X,Y,Z],tone=1) {
    const [a,b,h]=d.map(x=>x*.5)
    if(Math.min(a,b,h)<=0)throw Error('无厚度 '+d)
    r=this.lo?0:Math.min(a*.4,b*.4,h*.4,r)
    const w=p=>add(c,apply(frame,p))
    let ring=(z,t)=> (r?[[a-t,-b+r],[a-t,b-r],[a-r,b-t],[-a+r,b-t],[-a+t,b-r],[-a+t,-b+r],[-a+r,-b+t],[a-r,-b+t]]:[[a,-b],[a,b],[-a,b],[-a,-b]]).map(([x,y])=>w([x,y,z]))
    let rings=r?[ring(-h,r*.63),ring(-h+r,0),ring(h-r,0),ring(h,r*.63)]:[ring(-h,0),ring(h,0)]
    for(let k=0;k<rings.length-1;k++){
      const one=rings[k],two=rings[k+1]
      for(let i=0;i<one.length;i++){
        let j=(i+1)%one.length
        this.f(m,[one[i],one[j],two[j],two[i]],tone*((r&&(k!==1||i%2))?1.11:1))
      }
    }
    this.f(m,rings[0].slice().reverse(),tone*.93); this.f(m,rings.at(-1),tone)
  }
  beam(m,start,end,w,h=w,edge=.01,shade=1) {
    const v=sub(end,start)
    this.box(m,mul(add(start,end),.5),[w,h,Math.hypot(...v)],edge,basis(v),shade)
  }
  // 绕局部 Z 旋成的断面。剖分从负端外缘向正端推进。
  lathe(m,c,profile,n=18,axis=Y,shade=1,closed=false,smooth=true) {
    n=this.lo?Math.max(6,Math.ceil(n*.5)):n
    const [u,v,k]=basis(axis)
    const a=Array.from({length:n},(_,i)=>add(mul(u,cos(i*tau/n)),mul(v,sin(i*tau/n))))
    const rings=profile.map(([r,z])=>a.map(x=>add(c,add(mul(x,r),mul(k,z)))))
    const count=closed?profile.length:profile.length-1
    for(let j=0;j<count;j++){
      let q=(j+1)%profile.length
      const [dr,dz]=sub(profile[q],profile[j])
      if(Math.abs(dr)+Math.abs(dz)<1e-8)continue
      let normal=a.map(x=>norm(add(mul(x,dz),mul(k,-dr))))
      for(let i=0;i<n;i++){
        let l=(i+1)%n
        let s=shade*(smooth?1:(.94+.12*this.r()))
        let points=[rings[j][i],rings[j][l],rings[q][l],rings[q][i]]
        const til=tau*Math.max(...profile.map(p=>p[0]))/pitch[m], w=profile[j][1]/pitch[m],h=profile[q][1]/pitch[m]
        const uv=Math.abs(dz)<.0001?null:[[i*til/n,w],[(i+1)*til/n,w],[(i+1)*til/n,h],[i*til/n,h]]
        const ns=smooth?[normal[i],normal[l],normal[l],normal[i]]:null
        if(profile[j][0]===0)this.f(m,[points[0],points[2],points[3]],s,null,ns?[ns[0],ns[2],ns[3]]:null)
        else if(profile[q][0]===0)this.f(m,points.slice(0,3),s,null,ns?ns.slice(0,3):null)
        else this.f(m,points,s,uv,ns)
      }
    }
    if(!closed) {
      if(profile[0][0]>0)this.f(m,rings[0].slice().reverse(),shade*.92)
      if(profile.at(-1)[0]>0)this.f(m,rings.at(-1),shade)
    }
  }
  cyl(m,c,r,h,n=16,axis=Y,bevel=0,shade=1) {
    const b=this.lo?0:Math.min(r*.4,h*.35,bevel)
    this.lathe(m,c,b?[[r-b,-h/2],[r,-h/2+b],[r,h/2-b],[r-b,h/2]]:[[r,-h/2],[r,h/2]],n,axis,shade)
  }
  pipe(m,a,b,r,n=10,shade=1) {
    this.cyl(m,lerp(a,b,.5),r,Math.hypot(...sub(b,a)),n,norm(sub(b,a)),0,shade)
  }
  ring(m,c,ri,ro,h,n=20,axis=Y,b=.008,shade=1) {
    b=this.lo?0:Math.min(b,h*.26,(ro-ri)*.32)
    let p=[[ri,-h/2],[ro-b,-h/2],[ro,-h/2+b],[ro,h/2-b],[ro-b,h/2],[ri,h/2]]
    if(!b)p=[[ri,-h/2],[ro,-h/2],[ro,h/2],[ri,h/2]]
    this.lathe(m,c,p,n,axis,shade,true)
  }
  stud(c,axis=Z,r=.024,m=4) {
    this.cyl(m,c,r,r*1.1,8,axis,.005)
  }
  cord(m,pts,r,n=6,shade=1) {
    const sides=this.lo?4:n
    let rings=[],tn=[],x
    for(let i=0;i<pts.length;i++){
      let z=norm(sub(pts[Math.min(i+1,pts.length-1)],pts[Math.max(0,i-1)]))
      x=i===0?basis(z)[0]:norm(sub(x,mul(z,dot(z,x))))
      let y=cross(z,x)
      const ns=Array.from({length:sides},(_,j)=>add(mul(x,cos(j*tau/sides)),mul(y,sin(j*tau/sides))))
      tn.push(ns);rings.push(ns.map(t=>add(pts[i],mul(t,r))))
    }
    for(let i=1;i<pts.length;i++)for(let j=0;j<sides;j++){
      let q=(j+1)%sides
      this.f(m,[rings[i-1][j],rings[i-1][q],rings[i][q],rings[i][j]],shade,null,[tn[i-1][j],tn[i-1][q],tn[i][q],tn[i][j]])
    }
  }
  // 磨去漆层的位置跟随受力面，窄而有尖尾。
  nick(p,along,across,size=.11,m=2) {
    if(this.lo)return
    const a=mul(along,size),b=mul(across,size*.063)
    this.f(m,[p,add(add(p,mul(a,.34)),mul(b,-1)),add(p,a),add(add(p,mul(a,.24)),b)],.92)
  }
}
export class Library {
  constructor() {this.idx={};this.chunks=[];this.cursor=0}
  put(name,title,group,build,extra={}) {
    name='43_'+name
    if(this.idx[name])throw Error(name)
    const row={title,group,...extra}
    for(const lod of ['H','L']) {
      const g=new Mesh(lod==='L',name.split('').reduce((s,x)=>s*31+x.charCodeAt(0),473)>>>0)
      build(g)
      if(!g.v.length||!g.v.every(Number.isFinite)||g.i.length%3)throw Error('错误的网格 '+name)
      const vb=Buffer.from(new Float32Array(g.v).buffer),ib=Buffer.from(new Uint32Array(g.i).buffer)
      row[lod]={offset:this.cursor,n:g.v.length/10,t:g.i.length/3,min:g.mn,max:g.mx,parts:g.parts}
      if(lod==='H'){row.hooks=g.hooks;row.hulls=g.hulls;row.mats=[...g.ids].sort((a,b)=>a-b)}
      this.cursor+=vb.length+ib.length
      this.chunks.push(vb,ib)
    }
    this.idx[name]=row
  }
  save() {
    const info={schema:'43_mill_1',units:'m',materials:mats,models:this.idx}
    writableMaster('43_models.bin','43_models.json')
    fs.writeFileSync(path.join(data,'43_models.bin'),Buffer.concat(this.chunks))
    fs.writeFileSync(path.join(data,'43_models.json'),JSON.stringify(info,(k,x)=>typeof x==='number'?+x.toFixed(7):x))
    console.log('母件数',Object.keys(this.idx).length,'网格字节',this.cursor,'高低档三角面',...['H','L'].map(l=>Object.values(this.idx).reduce((s,x)=>s+x[l].t,0)))
  }
}
