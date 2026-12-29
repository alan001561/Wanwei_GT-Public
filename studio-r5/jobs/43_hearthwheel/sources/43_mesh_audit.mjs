// 逐件流式读本组双档二进制。齿面直接取分件索引范围内的真实顶点，不用理论圆代替齿形。
import fs from 'node:fs'
import {fileURLToPath} from 'node:url'
import {strict as assert} from 'node:assert'
const art=fileURLToPath(new URL('../project/districts/glass_deep/43_hearthwheel/art43/',import.meta.url))
const index=JSON.parse(fs.readFileSync(art+'43_models.json','utf8'))
const file=fs.openSync(art+'43_models.bin','r')
const {abs,cos,sin,PI,max,min,hypot,atan2}=Math, tau=PI*2
const profiles={}, groups={}, radialBounds={}, counts={H:0,L:0}
let cursor=0,vertices=0,objects=0,hooks=0,checks=0,largestNormalError=0,smallestArea=Infinity
function check(ok,desc){checks++;assert.ok(ok,desc)}
for(const [key,m] of Object.entries(index.models)){
  objects++
  groups[m.group]=(groups[m.group]||0)+1
  hooks+=m.hooks.length
  for(const hook of m.hooks){
    check(hook.p.every(Number.isFinite)&&abs(hypot(...hook.axis)-1)<1e-5,`${key} 挂点 ${hook.name}`)
  }
  for(const lod of ['H','L']){
    const row=m[lod], n=row.n*40+row.t*12
    const bytes=Buffer.alloc(n)
    check(fs.readSync(file,bytes,0,n,row.offset)===n,key+' 长度')
    check(cursor===row.offset,key+' 网格字节范围不连续')
    cursor+=n
    counts[lod]+=row.t
    vertices+=row.n
    const ar=new Float32Array(bytes.buffer,bytes.byteOffset,row.n*10)
    const ids=new Uint32Array(bytes.buffer,bytes.byteOffset+row.n*40,row.t*3)
    const bounds=[[Infinity,Infinity,Infinity],[-Infinity,-Infinity,-Infinity]]
    let valid=true,radial=0,area=Infinity
    for(let j=0;j<row.n;j++){
      let k=j*10
      for(let i=0;i<10;i++)valid&&=Number.isFinite(ar[k+i])
      for(let i=0;i<3;i++){
        bounds[0][i]=min(bounds[0][i],ar[k+i])
        bounds[1][i]=max(bounds[1][i],ar[k+i])
      }
      radial=max(radial,hypot(ar[k],ar[k+1]))
      largestNormalError=max(largestNormalError,abs(hypot(ar[k+3],ar[k+4],ar[k+5])-1))
      valid&&=m.mats.includes(ar[k+8])&&ar[k+8]>=0&&ar[k+8]<16
    }
    for(let j=0;j<ids.length;j+=3){
      const i=10*ids[j],b=10*ids[j+1],c=10*ids[j+2]
      valid&&=max(i,b,c)<ar.length
      const x=ar[b]-ar[i],y=ar[b+1]-ar[i+1],z=ar[b+2]-ar[i+2]
      const u=ar[c]-ar[i],v=ar[c+1]-ar[i+1],w=ar[c+2]-ar[i+2]
      area=min(area,hypot(y*w-z*v,z*u-x*w,x*v-y*u)*.5)
    }
    check(valid,key+' '+lod+' 索引、材质或非有限数')
    check(area>1e-12,key+' '+lod+' 退化面 '+area)
    smallestArea=min(smallestArea,area)
    for(let k=0;k<3;k++)check(abs(bounds[0][k]-row.min[k])<.000002&&abs(bounds[1][k]-row.max[k])<.000002,key+' '+lod+' 包围')
    check(m.L.t<=m.H.t,key+' 减面')
    radialBounds[key+lod]=radial
    if(!m.teeth)continue
    const profile=[]
    const threshold=m.radius-1.25*m.module-.0045
    for(let j=3*row.parts[1][0];j<3*row.parts[2][0];j++){
      const k=10*ids[j], x=ar[k],y=ar[k+1],r=hypot(x,y)
      if(r<threshold||abs(atan2(y,x))>=PI/m.teeth||ar[k+2]<0)continue
      if(!profile.some(([u,v])=>abs(x-u)+abs(y-v)<.0000001))profile.push([x,y])
    }
    profile.sort(([x,y],[u,v])=>y*v<0?y-v:Math.sign(y)*(hypot(u,v)-hypot(x,y)))
    check(profile.length>=4&&profile.length%2===0,key+' 齿面轮廓 '+profile.length)
    profiles[m.teeth+lod]={poly:profile,teeth:m.teeth,r:m.radius,root:m.radius-1.25*m.module+.003}
  }
}
check(cursor===fs.fstatSync(file).size,'有未寻址字节')
fs.closeSync(file)
check(largestNormalError<.00001,'法线未归一化')
check(objects===69&&groups['传动']>=30&&hooks===110,'型号或挂点数量')
console.log('43 原件回读',objects,groups,'挂点',hooks,'顶点',vertices,'面',counts,'字节',cursor)
console.log('43 法线最大误差',largestNormalError.toExponential(3),'最小面面积',smallestArea.toExponential(3),'平方米')
function teeth(profile,a,x){
  const list=[]
  for(let i=-3;i<=3;i++){
    let yaw=a+tau*i/profile.teeth
    list.push(profile.poly.map(([u,v])=>[x+u*cos(yaw)-v*sin(yaw),u*sin(yaw)+v*cos(yaw)]))
  }
  return list
}
function turn(p,a,b){return (p[0]-a[0])*(b[1]-a[1])-(p[1]-a[1])*(b[0]-a[0])}
function distSq(p,a,b){
  const x=b[0]-a[0],y=b[1]-a[1]
  const t=max(0,min(1,((p[0]-a[0])*x+(p[1]-a[1])*y)/(x*x+y*y)))
  return (a[0]+x*t-p[0])**2+(a[1]+y*t-p[1])**2
}
function sweep(n,m,lod){
  const u=profiles[n+lod],v=profiles[m+lod],d=u.r+v.r
  let smallest=Infinity,largest=0,crosses=0,root=Infinity
  for(let k=0;k<=720;k++){
    const angle=tau*k/(n*720)
    const one=teeth(u,angle,0), two=teeth(v,PI+PI/m-angle*n/m,d)
    let gap=Infinity
    for(const a of one){
      for(const [x,y] of a)root=min(root,hypot(x-d,y)-v.root)
      for(const b of two){
        if(abs(a[0][1]-b[0][1])>.63)continue
        for(let i=0;i<a.length;i++){
          const aa=a[i],ab=a[(i+1)%a.length]
          for(let j=0;j<b.length;j++){
            const ba=b[j],bb=b[(j+1)%b.length]
            if(turn(aa,ba,bb)*turn(ab,ba,bb)<0&&turn(ba,aa,ab)*turn(bb,aa,ab)<0)crosses++
            gap=min(gap,distSq(aa,ba,bb),distSq(ba,aa,ab))
          }
        }
      }
    }
    for(const b of two)for(const [x,y] of b)root=min(root,hypot(x,y)-u.root)
    smallest=min(smallest,Math.sqrt(gap))
    largest=max(largest,Math.sqrt(gap))
  }
  const mm=x=>(x*1000).toFixed(4)
  console.log(`43 齿面 ${n}/${m} ${lod} 节距圆心距 ${d.toFixed(3)} 米 721 相位 前缘点 ${u.poly.length}/${v.poly.length} 齿距内最近间隙 ${mm(smallest)} 至 ${mm(largest)} 毫米 齿顶至轮辋最小 ${mm(root)} 毫米 相交 ${crosses}`)
  check(crosses===0&&smallest>0&&root>0&&largest<.02,'齿面干涉或失啮')
}
for(const level of ['H','L']){
  sweep(36,24,level)
  sweep(30,20,level)
  console.log('43 全转半径',level,...['paddle','crown','gear36','gear24','gear30','gear20'].map(id=>`${id} ${radialBounds['43_'+id+level].toFixed(5)}`))
}
console.log('43 网格完成  断言',checks,'  失败 0')
