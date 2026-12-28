// 可编辑母件库。面以外法线输入，写入 Godot 的顺时针索引。
import {add,sub,scale,mix,dist,cross,dot,unit,norm,up,side,mid,rounded,sampler} from './16_plan.mjs'
import {mkdirSync,writeFileSync} from 'node:fs'
export const tau = Math.PI*2, sin=Math.sin, cos=Math.cos, pi=Math.PI
export const at=(a,x=0,y=0,z=0)=>[a[0]+x,a[1]+y,a[2]+z]
export const rise=(p,h)=>at(p,0,h)
export const xAxis=[1,0,0], zAxis=[0,0,1]
export const rotY=(a,rad)=>[a[0]*cos(rad)+a[2]*sin(rad),a[1],a[2]*cos(rad)-a[0]*sin(rad)]
export const polar=(angle,r=1)=>[r*cos(angle),0,r*sin(angle)]
export const tint=(v=1,a=1)=>Array.isArray(v)?v:[Math.min(1,v),Math.min(1,v),Math.min(1,v),a]
export const batches=[], blocks=[], plants=[], details=[], gateProfiles={}
export const obstacles=(p,halfX,halfZ,height,angle=0,label='')=>blocks.push([rounded(p),halfX,halfZ,height,angle,label])
export const random=sampler(163005)
export const group=(name,kind='static',position=[0,0,0],far=0,options={})=>new Batch(name,kind,position,far,options)
export class Batch {
  constructor(name,kind,position,far,options) {
    if (batches.some(m=>m.name===name)) throw new Error(`重名母件 ${name}`)
    this.name=name
    this.meta={name,kind,position:rounded(position),far,...options}
    this.s=new Map()
    this.box=[[Infinity,Infinity,Infinity],[-Infinity,-Infinity,-Infinity]]
    this.faces=0
    batches.push(this)
  }
  layer(mat) {
    if (!this.s.has(mat)) this.s.set(mat,{v:[],f:[]})
    return this.s.get(mat)
  }
  vertex(s,p,n,uv,c) {
    for(let j=0;j<3;j++){
      if(p[j]<this.box[0][j])this.box[0][j]=p[j]
      if(p[j]>this.box[1][j])this.box[1][j]=p[j]
    }
    const col=tint(c)
    const vs=[...p,...n,...uv,col[0],col[1],col[2],col[3]??1]
    if(vs.length!==12 || !vs.every(Number.isFinite)) throw new Error(`非有限顶点 ${this.name} ${vs}`)
    s.v.push(...vs)
    return s.v.length/12-1
  }
  // 曲面可以传逐顶点法线与色调，平面自动生成米制纹理坐标。
  face(mat,ps,hint=null,c=1,uv=null,ns=null,cs=null) {
    const layer=this.layer(mat)
    const ab=sub(ps[1],ps[0]),ac=sub(ps[2],ps[0])
    const raw=cross(ab,ac)
    if (norm(raw)<.000000005) return
    const flip=hint && dot(raw,hint)<0
    const n=unit(scale(raw,flip?-1:1)),u=unit(ab),v=unit(cross(n,u))
    const base=layer.v.length/12
    ps.forEach((p,i)=>{
      const d=sub(p,ps[0])
      this.vertex(layer,p,ns?.[i]??n,uv?.[i]??[dot(d,u),dot(d,v)],cs?.[i]??c)
    })
    for(let i=2;i<ps.length;i++){
      if(i>2 && norm(cross(sub(ps[i-1],ps[0]),sub(ps[i],ps[0])))<.000000005) continue
      if(flip)layer.f.push(base,base+i-1,base+i)
      else layer.f.push(base,base+i,base+i-1)
      this.faces++
    }
  }
  // 连续独立曲线截面。多环之间不重复接缝顶点，纹理在最后一个角闭合。
  tube(mat,a,b,ra,rb=ra,n=9,c=1,cap=true,start=0,sweep=tau) {
    const axis=unit(sub(b,a))
    if(norm(axis)<.9)return
    const t=Math.abs(axis[1])<.92?unit(cross(axis,up)):unit(cross(axis,zAxis))
    const q=unit(cross(axis,t)), L=dist(a,b), slope=(ra-rb)/L
    const s=this.layer(mat),ringA=[],ringB=[]
    let prev
    for(let i=0;i<=n;i++){
      const ang=start+sweep*i/n,d=add(scale(t,cos(ang)),scale(q,sin(ang)))
      const normal=unit(add(d,scale(axis,slope)))
      const v0=add(a,scale(d,ra)),v1=add(b,scale(d,rb))
      const u=i/n*sweep*(ra+rb)*.5
      const ai=this.vertex(s,v0,normal,[0,u],c),bi=this.vertex(s,v1,normal,[L,u],c)
      if(i){
        s.f.push(prev,bi,ai,prev,prev+1,bi)
        this.faces+=2
      }
      prev=ai
      if(i<n){ringA.push(v0);ringB.push(v1)}
    }
    if(cap && sweep===tau) {
      this.face(mat,ringA,scale(axis,-1),c)
      this.face(mat,ringB,axis,c)
    }
  }
  // 沿着木料切八角倒棱，不用引擎原始体。长轴默认为顺木纹。
  beam(mat,a,b,w,h=w,c=1,orientation=up,bevel=.105) {
    const axis=unit(sub(b,a))
    if(norm(axis)<.9)return
    const u=unit(cross(axis,Math.abs(dot(axis,orientation))>.985?zAxis:orientation))
    const v=unit(cross(u,axis)), L=dist(a,b)
    const x=w*.5,y=h*.5,k=Math.min(w,h)*bevel
    const ring=(bevel===0?[[-x,y],[x,y],[x,-y],[-x,-y]]:
        [[-x+k,y],[x-k,y],[x,y-k],[x,-y+k],[x-k,-y],[-x+k,-y],[-x,-y+k],[-x,y-k]])
        .map(([m,n])=>add(scale(u,m),scale(v,n)))
    const endA=ring.map(p=>add(a,p)),endB=ring.map(p=>add(b,p))
    ring.forEach((p,i)=>{
      const j=(i+1)%ring.length,r=dist(ring[i],ring[j])
      this.face(mat,[endA[i],endB[i],endB[j],endA[j]],mid(p,ring[j]),c,[[0,0],[L,0],[L,r],[0,r]])
    })
    this.face(mat,endA,scale(axis,-1),c)
    this.face(mat,endB,axis,c)
  }
  // 米制转坯，profile 为 [半径, 高度]。负向轮廓用于碗、坛的内壁。
  lathe(mat,p,profile,n=18,c=1,squash=1) {
    const s=this.layer(mat)
    const rows=profile.map(([r,h],j)=>{
      const l=profile[Math.max(0,j-1)],m=profile[Math.min(profile.length-1,j+1)]
      return Array.from({length:n+1},(_,i)=>{
        const a=tau*i/n
        const normal=unit([cos(a)*(m[1]-l[1]),l[0]-m[0],sin(a)*(m[1]-l[1])/squash])
        return this.vertex(s,at(p,cos(a)*r,h,sin(a)*r*squash),normal,[a*r,h],c)
      })
    })
    for(let j=1;j<rows.length;j++) for(let i=0;i<n;i++){
      const a=rows[j-1][i],b=rows[j-1][i+1],c1=rows[j][i+1],d=rows[j][i]
      if(profile[j-1][0]>.000001){s.f.push(a,b,c1);this.faces++}
      if(profile[j][0]>.000001){s.f.push(a,c1,d);this.faces++}
    }
  }
  boulder(mat,base,w,h,d,c=.92,n=7,skew=0) {
    const cols=Array.from({length:n},(_,i)=>i*tau/n+random(-.15,.15))
    const rr=cols.map(()=>random(.83,1.12))
    const rings=[[-.16,.91],[.35,1],[.83,.78],[1,.51]].map(([height,k],j)=>cols.map((a,i)=>
        at(base,w*(cos(a)*rr[i]*k+skew*height),h*(height+random(-.065,.065)*(j===3?.5:1)),d*(sin(a)*rr[i]*k+.08*height))))
    for(let j=1;j<rings.length;j++)for(let i=0;i<n;i++){
      const l=(i+1)%n,a=rings[j-1],b=rings[j]
      this.face(mat,[a[i],a[l],b[l],b[i]],polar(cols[i]),c*random(.84,1))
    }
    this.face(mat,rings.at(-1),up,c)
    this.face(mat,rings[0],scale(up,-1),c*.65)
  }
  // 曲线上的竹篾、藤条及水迹。
  rope(mat,points,r,n=6,c=1) {
    for(let i=1;i<points.length;i++)this.tube(mat,points[i-1],points[i],r,r,n,c,false)
  }
  pack() {
    if(!this.faces)throw Error('空母件 '+this.name)
    const parts=[], surfaces=[]
    for(const [mat,s] of this.s) {
      const count=s.v.length/12
      if(!s.f.length || s.f.some(i=>i>=count))throw Error('无效面 '+this.name+'/'+mat)
      const buf=new Float32Array(count*12)
      for(let j=0;j<count;j++){
        const from=j*12
        for(let k=0;k<3;k++)buf[j*3+k]=s.v[from+k]
        for(let k=0;k<3;k++)buf[count*3+j*3+k]=s.v[from+3+k]
        for(let k=0;k<2;k++)buf[count*6+j*2+k]=s.v[from+6+k]
        for(let k=0;k<4;k++)buf[count*8+j*4+k]=s.v[from+8+k]
      }
      surfaces.push([mat,count,s.f.length])
      parts.push(Buffer.from(buf.buffer),Buffer.from(new Uint32Array(s.f).buffer))
    }
    const description={...this.meta,surfaces,box:this.box.map(rounded),faces:this.faces}
    return [description,Buffer.concat(parts)]
  }
}
export function outputMeshes(root) {
  mkdirSync(root,{recursive:true})
  const all=batches.map(m=>m.pack())
  const index=all.map(m=>m[0])
  const metadata=Buffer.from(JSON.stringify(index),'utf8')
  const size=Buffer.alloc(4)
  size.writeUInt32LE(metadata.length)
  const cache=Buffer.concat([size,metadata,...all.map(m=>m[1])])
  writeFileSync(root+'/16_work.bin',cache)
  console.log('原件网格',index.length,'三角面',index.reduce((s,m)=>s+m.faces,0),'工作缓存字节',cache.byteLength)
  return index
}
