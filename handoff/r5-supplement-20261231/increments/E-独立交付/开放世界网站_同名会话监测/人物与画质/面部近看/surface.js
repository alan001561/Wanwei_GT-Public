'use strict';
(()=>{
const $=id=>document.getElementById(id), canvas=$('view'), status=$('status');
const vert=`#version 300 es
precision highp float;
layout(location=0) in vec3 pos;
layout(location=1) in vec3 nrm;
layout(location=2) in vec3 tint;
layout(location=3) in vec4 lids;
layout(location=4) in vec4 eyes;
layout(location=5) in float surface;
uniform vec3 move[8],pivot;
uniform vec2 rot,scale;
out vec3 normal,albedo,point;
out float matid,pupil;
vec3 rotateY(vec3 p){return vec3(p.x*rot.x-p.z*rot.y,p.y,p.x*rot.y+p.z*rot.x);}
void main(){
 vec3 p=pos+move[0]*lids.x+move[1]*lids.y+move[2]*lids.z+move[3]*lids.w+move[4]*eyes.x+move[5]*eyes.y+move[6]*eyes.z+move[7]*eyes.w;
 point=rotateY(p-pivot);normal=rotateY(nrm);matid=surface;albedo=tint;pupil=eyes.x+eyes.y;
 gl_Position=vec4(point.xy*scale,-point.z/490.,1.);
}`;
const frag=`#version 300 es
precision highp float;
in vec3 normal,albedo,point;
in float matid,pupil;
uniform int look;
uniform bool edges;
uniform vec2 material[12];
out vec4 color;
vec3 encode(vec3 v){return mix(12.92*v,1.055*pow(max(v,vec3(0.)),vec3(1./2.4))-.055,step(vec3(.0031308),v));}
void main(){
 if(edges){color=vec4(.04,.126,.155,.64);return;}
 vec3 N=normalize(normal);if(N.z<0.)N=-N;
 vec3 base=albedo;int id=int(matid+.5);float metallic=material[id].x;float roughness=material[id].y;
 if(look==1||look==2){base=look==1?vec3(.57,.535,.475):vec3(.46,.60,.61);metallic=0.;roughness=.78;}
 vec3 V=vec3(0.,0.,1.),L=normalize(vec3(-.49,.64,.72)),H=normalize(L+V);
 float sky=clamp(.5+.5*N.y,0.,1.);float diffuse=max(0.,dot(N,L));
 vec3 ambient=mix(vec3(.295,.237,.226),vec3(.49,.595,.675),sky);
 vec3 key=vec3(1.,.933,.87)*diffuse*.81;
 vec3 fill=vec3(.147,.152,.193)*max(0.,dot(N,normalize(vec3(.86,-.21,.69))));
 vec3 light=base*(key+ambient+fill)*(1.-metallic*.42);
 vec3 f0=mix(vec3(.038),base,metallic);
 float spec=pow(max(0.,dot(H,N)),mix(155.,10.,roughness*roughness));
 light+=f0*spec*(1.-roughness)*2.8;
 float rim=pow(1.-max(.0,N.z),3.)*max(0.,dot(N,normalize(vec3(.43,.61,-.37))));
 light+=mix(base,vec3(1.,.843,.668),.51)*rim*.58;
 if(look==3){float l=dot(light,vec3(.2126,.7152,.0722));light=mix(vec3(.053,.081,.109),vec3(.57,.64,.68),min(l,.92));if(pupil>0.0001)light=vec3(1.,.089,.021);}
 color=vec4(encode(clamp(light,vec3(.0),vec3(1.))),1.);
}`;
let gl,pg,loc={},loading=0,mesh=null,model='winter',clip='greet',focus='face',style=0,drag=null,loop=0,start=0,animation=0;
function fail(msg){stop();status.hidden=false;status.textContent=msg;$('play').disabled=true;document.body.dataset.state='error'}
function shader(kind,src){let s=gl.createShader(kind);gl.shaderSource(s,src);gl.compileShader(s);if(!gl.getShaderParameter(s,gl.COMPILE_STATUS))throw new Error(gl.getShaderInfoLog(s));return s}
function initialise(){
 gl=canvas.getContext('webgl2',{alpha:true,premultipliedAlpha:true,depth:true,antialias:true,stencil:false,preserveDrawingBuffer:true,powerPreference:'low-power'});
 if(!gl)throw new Error('当前浏览器未启用 WebGL 2。可以用本机 Edge 打开，或查看下方的引擎对照。');
 pg=gl.createProgram();gl.attachShader(pg,shader(gl.VERTEX_SHADER,vert));gl.attachShader(pg,shader(gl.FRAGMENT_SHADER,frag));gl.linkProgram(pg);
 if(!gl.getProgramParameter(pg,gl.LINK_STATUS))throw new Error(gl.getProgramInfoLog(pg));gl.useProgram(pg);
 for(let k of ['pivot','scale','rot','move[0]','look','edges','material[0]']){loc[k]=gl.getUniformLocation(pg,k);if(loc[k]===null)throw new Error(k)}
 gl.enable(gl.DEPTH_TEST);gl.depthFunc(gl.LEQUAL);gl.clearColor(0,0,0,0);gl.blendFunc(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA);
}
function press(group,v){for(let b of $(group).querySelectorAll('button[data-v]'))b.setAttribute('aria-pressed',String(b.dataset.v==String(v)))}
function bind(group,func){for(let b of $(group).querySelectorAll('button[data-v]'))b.onclick=()=>{stop();func(b.dataset.v);draw()}}
function buffer(target,data){let b=gl.createBuffer();gl.bindBuffer(target,b);gl.bufferData(target,data,gl.STATIC_DRAW);return b}
async function load(key){
 let serial=++loading;status.hidden=false;status.textContent='正在读取本地模型…';document.body.dataset.state='loading';
 let pack=window.CAST['tanghulu_'+key];if(!pack)throw new Error('模型数据缺失，请保留预览目录中的两件本地模型文件。');
 let bytes=Uint8Array.from(atob(pack.binary),c=>c.charCodeAt(0));
 let data=await new Response(new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer();
 if(serial!==loading)return;
 if(data.byteLength!==pack.vertex*72+pack.faces*6)throw new Error('模型长度不符');
 if(window.crypto?.subtle){let hash=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',data)),q=>q.toString(16).padStart(2,'0')).join('');if(hash!==pack.check)throw new Error('模型校验失败')}
 if(serial!==loading)return;
 let faces=new Uint16Array(data,pack.vertex*72),edges=new Uint16Array(faces.length*2);
 for(let i=0;i<faces.length;i+=3){let j=i*2;edges[j]=edges[j+5]=faces[i];edges[j+1]=edges[j+2]=faces[i+1];edges[j+3]=edges[j+4]=faces[i+2]}
 if(mesh){for(let b of [mesh.vbo,mesh.ibo,mesh.wire])gl.deleteBuffer(b);gl.deleteVertexArray(mesh.vao)}
 let vao=gl.createVertexArray();gl.bindVertexArray(vao);let vbo=buffer(gl.ARRAY_BUFFER,new Float32Array(data,0,pack.vertex*18));
 let n=0;[3,3,3,4,4,1].forEach((v,i)=>{gl.enableVertexAttribArray(i);gl.vertexAttribPointer(i,v,gl.FLOAT,false,72,n);n+=v*4});
 let ibo=buffer(gl.ELEMENT_ARRAY_BUFFER,faces),wire=buffer(gl.ELEMENT_ARRAY_BUFFER,edges);
 mesh={pack,vbo,ibo,wire,vao,count:faces.length};gl.uniform2fv(loc['material[0]'],new Float32Array(pack.materials.flatMap(v=>[v.metal,v.rough])));
 model=key;status.hidden=true;$('play').disabled=false;$('source').textContent='当前模型文件摘要前 16 位为 '+pack.glb.slice(0,16)+'。';
 $('foot').textContent=(model=='winter'?'冬装':'双髻红裙')+'　·　局部 '+pack.faces.toLocaleString('zh-CN')+' 个三角面';
 document.body.dataset.state='ready';draw();
}
function smooth(a,b,v){let k=Math.min(1,Math.max(0,(v-a)/(b-a)));return k*k*(3-2*k)}
function draw(){if(!mesh||gl.isContextLost())return;
 let r=canvas.getBoundingClientRect(),ratio=Math.min(2,devicePixelRatio||1,2460/r.width),W=Math.max(2,Math.round(r.width*ratio*.5)*2),H=Math.max(1,Math.round(r.height*ratio));
 if(canvas.width!==W||canvas.height!==H){canvas.width=W;canvas.height=H}
 let n=+$('frame').value,degree=+$('angle').value,theta=degree*Math.PI/180,dx=+$('dx').value,dy=+$('dy').value;
 let curve=mesh.pack.motion.clips[clip],u=new Float32Array(curve.curve[n]),back=Math.max(0,-u[11]),k=1-smooth(18,47,back);
 let sign=dx>=0?1:-1,aim=focus==='face'?[0,35,36,370,308]:focus==='both'?[0,6,90,89,161]:focus==='single'?[sign*41,4,91,47,72]:focus==='iris'?[-sign*40,4,91,53,73]:[sign*53,2,84,17,28];
 let span=Math.max(aim[3],aim[4]*2*H/W),factor=2/span;
 gl.bindVertexArray(mesh.vao);gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT);gl.uniform2f(loc.rot,Math.cos(theta),Math.sin(theta));gl.uniform2f(loc.scale,factor*2*H/W,factor);
 gl.uniform3f(loc.pivot,aim[0],aim[1],aim[2]);gl.uniform1i(loc.look,style);
 for(let side=0;side<2;side++){
  let amount=side?k:1;for(let j of [12,15]){u[j]=dx*amount;u[j+1]=dy*amount;u[j+2]=side?(j===12?1:-1)*.47*u[j]:0}
  gl.uniform3fv(loc['move[0]'],u);gl.viewport(side*W/2,0,W/2,H);gl.uniform1i(loc.edges,0);
  if(style===2){gl.enable(gl.POLYGON_OFFSET_FILL);gl.polygonOffset(1.25,1.5)}
  gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,mesh.ibo);gl.drawElements(gl.TRIANGLES,mesh.count,gl.UNSIGNED_SHORT,0);
  if(style===2){gl.disable(gl.POLYGON_OFFSET_FILL);gl.uniform1i(loc.edges,1);gl.enable(gl.BLEND);gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,mesh.wire);gl.drawElements(gl.LINES,mesh.count*2,gl.UNSIGNED_SHORT,0);gl.disable(gl.BLEND)}
  $('d'+side).textContent='平面 '+(Math.hypot(dx,dy)*amount).toFixed(3)+' mm';
 }
 $('a').textContent=degree+'°';$('time').textContent=((curve.start+n)/120).toFixed(4)+' 秒';$('mask').textContent='遮罩后退 '+back.toFixed(2)+' mm';$('ox').textContent=dx.toFixed(1)+' mm';$('oy').textContent=dy.toFixed(1)+' mm';
 press('outfit',model);press('clip',clip);press('style',style);press('focus',focus);press('poses',n);
 let cut=focus==='detail';if(focus==='iris'&&back<1){$('headline').textContent='虹膜外缘';$('guide').textContent='看原图中眼白切入琥珀色虹膜的位置。右侧保留同样的水平偏移，沿深度补偿 '+Math.abs(.47*dx).toFixed(3)+' 毫米。反向拖动横向滑块会切到另一只眼。';return}$('headline').textContent=cut?'眼线边缘':(back>=47?'闭眼时刻':back>18?'过渡位置':'正常追视');
 $('guide').textContent=cut?'打开“虹膜标记”会用橙红色表示露出的虹膜。切回原色，拖动视角检查眼线旁的细节。':back>=47?'右侧眼位已回中。点“闭眼穿出”放大眼线边缘，或用滑块慢慢睁眼。':back>18?'右侧正在逐渐收回追视。左右眼睑用的是同一帧骨骼位置。':'原追视在一侧虹膜上露出眼白。右侧为虹膜增加深度跟随。点“斜视缺口”放大，或切换到“闭眼穿出”检查闭眼。';
}
function stop(){cancelAnimationFrame(loop);animation=0;$('play').textContent='▷　慢放一次'}
function animate(stamp){if(!animation)return;let n=Math.min(60,Math.floor((stamp-start)*.03));if(+$('frame').value!==n){$('frame').value=n;draw()}if(n===60)stop();else loop=requestAnimationFrame(animate)}
function play(){if(animation){stop();return}animation=1;start=performance.now();$('play').textContent='Ⅱ　暂停';loop=requestAnimationFrame(animate)}
function reset(){stop();focus='face';style=0;clip='greet';$('angle').value=-10;$('frame').value=0;$('dx').value=1.9;$('dy').value=-1.2;draw()}
$('play').onclick=play;$('reset').onclick=reset;
bind('outfit',v=>{if(v!==model||!status.hidden)load(v).catch(e=>fail(e.message))});bind('clip',v=>clip=v);bind('style',v=>style=+v);bind('poses',v=>$('frame').value=v);
bind('focus',v=>{focus=v;if(v==='iris'){style=0;$('frame').value=0;$('angle').value=-10;$('dx').value=1.9;$('dy').value=-1.2}else if(v==='detail'){style=3;$('frame').value=30;$('angle').value=-30;$('dx').value=1.9;$('dy').value=-1.2}else if(style===3)style=0});
for(let k of ['angle','frame','dx','dy'])$(k).oninput=()=>{if(k==='frame')stop();draw()};
canvas.onpointerdown=e=>{canvas.setPointerCapture(e.pointerId);drag=[e.clientX,+$('angle').value];canvas.focus({preventScroll:true})};canvas.onpointermove=e=>{if(drag){$('angle').value=drag[1]-(e.clientX-drag[0])*.26;draw()}};canvas.onpointerup=canvas.onlostpointercapture=canvas.onpointercancel=()=>drag=null;
canvas.onkeydown=e=>{if(e.code==='Space'){e.preventDefault();play()}if(e.key==='ArrowLeft'||e.key==='ArrowRight'){e.preventDefault();stop();$('frame').value=+$('frame').value+(e.key==='ArrowLeft'?-1:1);draw()}};
canvas.addEventListener('webglcontextlost',e=>{e.preventDefault();fail('三维预览暂时中断，请等待本机图形资源恢复。')});canvas.addEventListener('webglcontextrestored',()=>{mesh=null;initialise();load(model).catch(e=>fail(e.message))});
new ResizeObserver(()=>draw()).observe(canvas);document.addEventListener('visibilitychange',()=>{if(document.hidden)stop()});
try{initialise();load(model).catch(e=>fail(e.message))}catch(e){fail(e.message)}
})();
