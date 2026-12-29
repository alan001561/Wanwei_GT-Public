// 手作细件的米制放样工具。与原有 M44G 使用同一顶点通道与材质索引。
import {deflateSync} from 'node:zlib'
import {strict as check} from 'node:assert'
export const tau=Math.PI*2, up=[0,1,0], east=[1,0,0], south=[0,0,1], zero=[0,0,0]
export const add=(a,b)=>a.map((x,i)=>x+b[i])
export const sub=(a,b)=>a.map((x,i)=>x-b[i])
export const mul=(a,s)=>a.map(x=>x*s)
export const dot=(a,b)=>a.reduce((v,x,i)=>v+x*b[i],0)
export const cross=([a,b,c],[x,y,z])=>[b*z-c*y,c*x-a*z,a*y-b*x]
export const len=v=>Math.hypot(...v)
export const unit=v=>mul(v,1/Math.max(len(v),1e-14))
export const mix=(a,b,t)=>add(mul(a,1-t),mul(b,t))
export const yaw=([x,y,z],a)=>[x*Math.cos(a)+z*Math.sin(a),y,z*Math.cos(a)-x*Math.sin(a)]
export const polar=(a,r,y=0)=>[Math.cos(a)*r,y,Math.sin(a)*r]
export const place=(p,v,a)=>add(p,yaw(v,a))
const fields=['slate','wood','wall','tile','brass','silk','celadon','leaf','pastry','basalt','road','moss','earth','shell','shade','bark']
const scale=[[1.4,1.4],[1.8,.68],[2.4,2.4],[.8,.8],[.42,.42],[.5,.69],[.54,.54],[.72,.72],[.22,.22],[5.2,3.2],[2.88,1.72],[.62,.62],[1.25,.84],[.32,.32],[.7,.7],[1.1,1.7]]
export const M={
  gold:'4/d7a257', bronze:'4/966439', verdigris:'4/538575', white:'6/ddd9bc',
  ink:'6/20434a', celadon:'6/94bba4', oak:'1/64382e', teak:'1/9a643e',
  lacquer:'1/b74935', slate:'0/676e69', bone:'0/c8c1a4', dark:'0/3e4a4d',
  moss:'11/5a794e', paper:'5/f1d7a7', thread:'5/963b31', basalt:'9/536363',
  shale:'9/434f54', inlay:'13/ddd9b7', red:'7/e46878', leaf:'7/679651'
}
const basis=v=>{
  const t=unit(v),x=unit(cross(t,Math.abs(t[1])>.93?south:up))
  return [x,t,cross(x,t)]
}
export class Carve {
  constructor(level=0) {
    this.l=level
    this.v=[];this.uv=[];this.color=[];this.n=[];this.faces=[]
    this.surfaces=new Set(); this.pins={}; this.groups=[]
  }
  n3(a,b,c){return [a,b,c][this.l]}
  group(s){this.groups.push(s)}
  pin(id,p,axis=up){this.pins[id]=[p,axis]}
  vert(p,uv,material,shade=1) {
    const [id,hex]=material.split('/'), ix=Number(id)
    this.surfaces.add(`${fields[ix]}/${hex}`)
    this.v.push(p)
    this.n.push([0,0,0])
    this.uv.push(uv.map((a,i)=>a/scale[ix][i]))
    this.color.push([...Buffer.from(hex,'hex')].map(x=>Math.min(1,x*shade/255)).concat(ix/15))
    return this.v.length-1
  }
  tri(a,b,c,flip=false) {
    if(flip) [b,c]=[c,b]
    const n=cross(sub(this.v[b],this.v[a]),sub(this.v[c],this.v[a]))
    if(len(n)<1e-10)return
    for(const k of [a,b,c]) this.n[k]=add(this.n[k],n)
    this.faces.push(a,c,b)
  }
  sheet(rows,mat,span,flip=false,shade=()=>1) {
    const w=rows[0].length-1,h=rows.length-1
    const points=rows.map((r,j)=>r.map((p,i)=>this.vert(p,[span[0]*i/w,span[1]*j/h],mat,shade(i/w,j/h))))
    for(let j=0;j<h;j++)for(let i=0;i<w;i++) {
      const a=points[j][i],b=points[j][i+1],c=points[j+1][i+1],d=points[j+1][i]
      this.tri(a,d,c,flip); this.tri(c,b,a,flip)
    }
  }
  cap(row,normal,mat) {
    const [x,,z]=basis(normal)
    const p=mul(row.reduce(add,zero),1/row.length)
    const indices=row.map(v=>this.vert(v,[dot(v,x),dot(v,z)],mat))
    const center=this.vert(p,[dot(p,x),dot(p,z)],mat)
    const flip=dot(normal,cross(sub(row[0],p),sub(row[1],p)))<0
    for(let j=0;j<row.length;j++)this.tri(center,indices[j],indices[(j+1)%row.length],flip)
  }
  lathe(p,profile,m,n=this.n3(22,12,7),axis=up,ratio=1,flute=()=>1,closed=true) {
    const [x,t,z]=basis(axis)
    let h=0
    const rows=profile.map(([y,r],j)=>{
      if(j>0)h+=Math.hypot(y-profile[j-1][0],r-profile[j-1][1])
      return Array.from({length:n+1},(_,i)=>{
        const a=tau*i/n, v=r*flute(a,j)
        return add(add(p,mul(t,y)),add(mul(x,v*Math.cos(a)),mul(z,v*ratio*Math.sin(a))))
      })
    })
    this.sheet(rows,m,[tau*Math.max(...profile.map(a=>a[1])),h])
    if(closed) {
      this.cap(rows[0].slice(0,-1),mul(t,-1),m)
      this.cap(rows.at(-1).slice(0,-1),t,m)
    }
  }
  bead(p,r,m,a=0,n=this.n3(10,7,5),k=this.n3(6,4,3)) {
    const [rx,ry,rz]=r
    const rows=Array.from({length:k+1},(_,j)=>{
      const v=Math.PI*(j/k-.5)
      return Array.from({length:n+1},(_,i)=>{
        const u=tau*i/n
        return place(p,[rx*Math.cos(v)*Math.cos(u),ry*Math.sin(v),rz*Math.cos(v)*Math.sin(u)],a)
      })
    })
    this.sheet(rows,m,[tau*rx,Math.PI*ry])
  }
  rod(a,b,r,mat,s=r,n=this.n3(9,6,4)) {
    const t=sub(b,a)
    this.lathe(a,[[0,r],[len(t),s]],mat,n,t)
  }
  cord(pts,r,m,n=this.n3(7,5,4)) {
    let v=up, length=0
    const rows=pts.map((p,i)=>{
      const axis=unit(sub(pts[Math.min(i+1,pts.length-1)],pts[Math.max(0,i-1)]))
      if(Math.abs(dot(v,axis))>.94)v=basis(axis)[0]
      const u=unit(cross(axis,v))
      v=cross(u,axis)
      if(i)length+=len(sub(pts[i],pts[i-1]))
      return Array.from({length:n+1},(_,j)=>{
        const a=tau*j/n
        return add(p,add(mul(u,r*Math.cos(a)),mul(v,r*Math.sin(a))))
      })
    })
    this.sheet(rows,m,[tau*r,length])
  }
  ring(p,r,width,m,axis=up,n=this.n3(36,20,11)) {
    const s=this.n3(6,4,3)
    this.lathe(p,Array.from({length:s+1},(_,i)=>[width*Math.sin(tau*i/s),r+width*Math.cos(tau*i/s)]),m,n,axis,1,()=>1,false)
  }
  leaf(o,d,w,lift,mat,twist=0) {
    const across=unit(cross(d,up)), n=this.n3(7,5,3), k=this.n3(4,2,2)
    const rows=Array.from({length:n+1},(_,i)=>{
      const t=i/n, s=Math.pow(Math.max(.002,Math.sin(t*Math.PI)),.72)
      const spine=add(add(o,mul(d,t)),mul(up,s*lift))
      return Array.from({length:k+1},(_,j)=>{
        const v=2*j/k-1
        return add(add(spine,mul(across,w*s*v)),mul(up,w*s*(.31*v*v+twist*v*t)))
      })
    })
    this.sheet(rows,mat,[w*2,len(d)],true,(u,t)=>.77+.21*t+.09*Math.abs(2*u-1))
  }
  cutStone(p,span,bevel,m,angle=0) {
    const [x,h,z]=mul(span,.5)
    const b=Math.min(bevel,x*.45,z*.45,h*.9)
    const shape=(r,y)=>[[-x+b,-z+r],[x-b,-z+r],[x-r,-z+b],[x-r,z-b],[x-b,z-r],[-x+b,z-r],[-x+r,z-b],[-x+r,-z+b]].map(([a,c])=>place(p,[a,y,c],angle))
    const ring=shape(0,-h),upper=shape(0,h-b),top=shape(b*.72,h)
    this.cap(ring,mul(up,-1),m);this.cap(top,up,m)
    for(let i=0;i<8;i++){
      const j=(i+1)%8
      this.sheet([[ring[i],ring[j]],[upper[i],upper[j]],[top[i],top[j]]],m,[len(sub(ring[i],ring[j])),2*h],false,(_,v)=>.7+.3*v)
    }
  }
  pack() {
    const normals=this.n.map(v=>len(v)<1e-13?up:unit(v))
    const floats=new Float32Array([...this.v.flat(),...normals.flat(),...this.uv.flat(),...this.color.flat()])
    check.ok(floats.every(Number.isFinite))
    const bytes=Buffer.concat([Buffer.from(floats.buffer),Buffer.from(new Int32Array(this.faces).buffer)])
    const blob=deflateSync(bytes,{level:6})
    const bound=op=>[0,1,2].map(k=>this.v.reduce((a,v)=>op(v[k],a),this.v[0][k]))
    return {blob,span:{vertices:this.v.length,triangles:this.faces.length/3,bytes:bytes.length,compressed:blob.length,min:bound(Math.min),max:bound(Math.max)}}
  }
}
