// 在运行库的同一个米制坐标系内复算几何，避免只用 JSON 内的包围估计触地。
import {readFileSync} from 'node:fs'
import {strict as check} from 'node:assert'
import {inflateSync} from 'node:zlib'
import {place,sub,yaw} from '../workshop/44_carve.mjs'

const dir=new URL('../../project/districts/glass_deep/44_mirrorcourt/library/',import.meta.url)
export const load=name=>readFileSync(new URL('44_'+name,dir))
export const read=name=>JSON.parse(load(name+'.json'))
export function stage() {
  const catalog=read('catalog'), land=read('plan'), inlay=read('inlay'), tide=read('tide')
  for(const {i,m,was,set} of inlay.change){
    const row=land.props[i]
    check.equal(row.m,m)
    check.deepEqual(row.p,was)
    Object.assign(row,set)
  }
  for(const [group,retired,added] of [['props',inlay.retire,inlay.add],['boxes',inlay.retireBoxes,inlay.boxes]]) {
    const before=land[group].length
    land[group]=land[group].filter((r,i)=>!retired.includes(i)).concat(added)
    check.equal(land[group].length,before-retired.length+added.length)
  }
  for(const key in inlay.catalog)check.ok(!catalog[key])
  Object.assign(catalog,inlay.catalog)
  land.chunks.push(...tide.chunks)
  land.stories=inlay.stories
  land.craft=inlay.craft
  const refs=land.props.filter(r=>r.id)
  const marks=Object.fromEntries(refs.map(r=>[r.id,r]))
  check.equal(Object.keys(marks).length,refs.length,'重复挂点')
  return {catalog,land,marks,tide,inlay}
}
export function blob(name) {
  const bytes=load(name+'.m44')
  const magic=['ground','tide'].includes(name)?'M44T':(name==='fields'?'M44F':'M44G')
  check.equal(bytes.toString('ascii',0,4),magic)
  return bytes
}
export function decode(data,record) {
  const {offset,compressed,vertices:n,bytes,triangles}=record
  check.equal(48*n+12*triangles,bytes)
  const raw=inflateSync(data.subarray(offset,offset+compressed))
  check.equal(raw.byteLength,bytes)
  const numbers=new Float32Array(raw.buffer,raw.byteOffset,12*n)
  const indices=new Uint32Array(raw.buffer,raw.byteOffset+48*n,3*triangles)
  return {count:n,indices,xyz:numbers.subarray(0,n*3),normal:numbers.subarray(n*3,n*6),uv:numbers.subarray(n*6,n*8),color:numbers.subarray(n*8)}
}
export function collision(data,[offset,total,size]) {
  const b=inflateSync(data.subarray(offset,offset+size))
  check.equal(b.byteLength,total)
  check.equal(total%36,0)
  return new Float32Array(b.buffer,b.byteOffset,total/4)
}
export function transform(r,[x,y,z]) {
  const angle=r.pitch||0, c=Math.cos(angle), s=Math.sin(angle)
  x*=r.s[0];y*=r.s[1];z*=r.s[2]
  const t=r.tilt||0,v=y*Math.cos(t)-z*Math.sin(t),w=y*Math.sin(t)+z*Math.cos(t)
  return place(r.p,[x*c-v*s,x*s+v*c,w],r.a)
}
export function inverse(r,p) {
  const [x,y,z]=yaw(sub(p,r.p),-r.a),a=r.pitch||0,c=Math.cos(a),s=Math.sin(a)
  const t=r.tilt||0,v=y*c-x*s
  return [(x*c+y*s)/r.s[0],(v*Math.cos(t)+z*Math.sin(t))/r.s[1],(z*Math.cos(t)-v*Math.sin(t))/r.s[2]]
}
// 在 XZ 投影的真实三角形上做重心插值。竖直面不作为落脚面。
export function level(x,z,a,b,c) {
  const ax=a[0],az=a[2],bx=b[0]-ax,bz=b[2]-az,cx=c[0]-ax,cz=c[2]-az
  const det=bx*cz-bz*cx
  if(Math.abs(det)<1e-11)return NaN
  const u=((x-ax)*cz-(z-az)*cx)/det,v=(bx*(z-az)-bz*(x-ax))/det
  if(u<-.000004 || v<-.000004 || u+v>1.000004)return NaN
  return a[1]+u*(b[1]-a[1])+v*(c[1]-a[1])
}
export function grid() {
  const cells=new Map(),span=12
  const bin=x=>Math.floor(x/span)
  const key=(ix,iz)=>ix*1000+iz
  function put(a,b,c,id) {
    if(Math.abs((b[0]-a[0])*(c[2]-a[2])-(b[2]-a[2])*(c[0]-a[0]))<1e-10)return
    const item=[a,b,c,id]
    const lo=axis=>bin(Math.min(a[axis],b[axis],c[axis])-.0001)
    const hi=axis=>bin(Math.max(a[axis],b[axis],c[axis])+.0001)
    for(let i=lo(0);i<=hi(0);i++)for(let j=lo(2);j<=hi(2);j++){
      const k=key(i,j)
      if(!cells.has(k))cells.set(k,[])
      cells.get(k).push(item)
    }
  }
  function hits(p) {
    const [x,,z]=p,result=[]
    for(const [a,b,c,id] of cells.get(key(bin(x),bin(z)))||[]) {
      const y=level(x,z,a,b,c)
      if(Number.isFinite(y))result.push({y,gap:p[1]-y,id})
    }
    return result.sort((a,b)=>Math.abs(a.gap)-Math.abs(b.gap))
  }
  function floor(faces,id) {
    for(let i=0;i<faces.length;i+=9)put(faces.slice(i,i+3),faces.slice(i+3,i+6),faces.slice(i+6,i+9),id)
  }
  function addMesh({xyz,indices},id) {
    const points=Array.from({length:xyz.length/3},(_,i)=>[xyz[i*3],xyz[i*3+1],xyz[i*3+2]])
    for(let k=0;k<indices.length;k+=3)put(points[indices[k]],points[indices[k+1]],points[indices[k+2]],id)
  }
  return {hits,put,floor,addMesh}
}
