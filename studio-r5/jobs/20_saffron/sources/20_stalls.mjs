// 手工行当。桌架、容器、食材和变化组均以其落脚点为原点。
import {readFileSync} from 'node:fs';
import {M,PI,TAU,cos,sin,abs,hypot,random,around,lift,add,mul,mix,at,group,detail,feature,
 tone,tri,quad,box,turned,ring,beam,cable,rope,sag,planeDrape,rect,volume,city,tr} from './20_form.mjs';
const masters=JSON.parse(readFileSync(new URL('./mothers/20_botany.json',import.meta.url),'utf8'));
export function original(name,p,s=1,angle=0){
 const data=masters[name];
 at(p,angle,()=>{const points=data.v.map(v=>mul(v,s));for(const [a,b,c,key] of data.f)tri(points[a],points[b],points[c],M[key])});
}
export function lamp(p,s=.9,high=false){
 if(high){original('lantern',p,s);return}
 const profile=[[0,0,M.iron],[.12,0,M.copper],[.135,.05,M.gold],[.11,.08,M.flame],[.17,.22,M.flame],
  [.13,.35,M.brass],[.18,.38,M.jade],[.08,.46,M.brass],[.025,.51,M.iron],[.016,.6],[0,.6]];
 turned(p,profile.map(([r,h,m])=>[r*s,h*s,m]),M.gold,8);
}
export function plate(p,r=.31,m=M.bone,content=null,n=14){
 let a=(content?M.gold:m);
 turned(p,[[0,0],[.36*r,0],[.4*r,.095*r],[.8*r,.22*r],[r,.5*r,a],[.97*r,.57*r,m],[.91*r,.56*r],
 [.64*r,.26*r],[.27*r,.18*r],[0,.18*r]],m,n);
 if(content)turned(p,[[.85*r,r*.44],[.54*r,r*.6],[.14*r,r*.75],[0,r*.74]],content,n);
}
export function jar(p,r=.32,h=.68,m=M.jade,food=null,n=12,hard=false){
 const f=[[0,0],[.62,0],[.65,.07,M.brass],[.72,.09],[.97,.32],[1,.51,M.bone],[.995,.56,m],
 [.89,.69],[.66,.8],[.64,.9,M.brass],[.7,.94],[.68,1],[.57,1,M.indigo],[.54,.74],[0,.72]];
 turned(p,f.map(([x,y,k])=>[r*x,h*y,k]),m,n,hard?'hard':'');
 if(food)turned(p,[[r*.56,h*.96],[r*.31,h*1.045],[0,h*1.11]],food,n);
}
export function sprig(p,a,h,m=M.leaf,w=.12){
 const pt=(u,s)=>around(around(p,h*(.2*u+.53*u*u),a,h*(1.6*u-.83*u*u)-.04*abs(s)*sin(PI*u)),s*w*sin(PI*u),a+PI/2);
 for(let j=0;j<3;j++)for(let s=-1;s<=0;s++)
 quad(pt(j/3,s),pt(j/3,s+1),pt((j+1)/3,s+1),pt((j+1)/3,s),s?m:tone(m,.82));
}
export function potLeaves(p,s=.7,c=M.clay){
 jar(p,.38*s,.65*s,c,null,10,true);
 detail(1,()=>{for(let j=0;j<11;j++)sprig(lift(p,.51*s),j*2.4,s*random(.48,1.22),[M.root,M.leaf,M.fern][j%3],s*.122)});
}
export function tassel(p,len=.5,m=M.wine){
 beam(p,lift(p,-len*.32),.016,M.brass,5);
 turned(lift(p,-len),[[.068,.025,m],[.032,len*.46,M.gold],[.052,len*.54,M.brass],[.03,len*.68],[0,len*.7]],m,7);
}
export function clothLine(a,b,depth,count,theme=0){
 rope(a,b,depth,.021,M.reed,12);
 for(let j=0;j<count;j++){
  let l=(j+.12)/count,r=(j+.86)/count,h=.46+.34*sin(.87*j)**2;
  let p=sag(a,b,depth,l),q=sag(a,b,depth,r);
  let c=[M.saffron,M.silk,M.scarf,M.ribbon][(j+theme)%4];
  if((j+theme)%3===0){
   tri(p,q,add(mix(p,q,.5),[.06,-h,.08]),c,'',[0,0,1]);
  }else{
   let d=add(p,[.06,-h,.08]),e=add(q,[.06,-h,.08]);
   quad(p,q,e,d,c,'',[0,0,.88,.88]);
   quad(lift(d,.07),lift(e,.07),e,d,M.ribbon,'',[.84,.84,.88,.88]);
  }
 }
}
export function bench(p,w=2.4,d=.98,h=.9,cloth=M.wine){
 at(p,0,()=>{
  for(let s of [-1,1]){
   for(let k of [-1,1])box([s*(w*.5-.14),(h-.1)/2,k*(d*.5-.13)],[.13,h-.1,.13],M.wood,'hard');
   box([s*(w*.5-.14),h*.27,0],[.115,.13,d-.12],M.cedar);
   box([0,h-.19,s*(d*.5-.12)],[w-.16,.19,.11],M.wood);
  }
  box([0,h-.066,0],[w,.132,d],M.cedar,'hard');
  if(cloth){
   const x=w*.32,z=d/2+.014;
   rect(-x,x,h+.005,-z,z,cloth,'');
   quad([-x,h,z],[x,h,z],[x,h-.35,z+.012],[-x,h-.35,z+.012],cloth);
   box([0,h-.287,z+.016],[x*2,.032,.012],M.gold);
   for(let i=-3;i<=3;i++){
    let t=i*x/3.7;
    tri([t-.057,h-.35,z+.012],[t+.057,h-.35,z+.012],[t,h-.43,z+.04],M.cream);
   }
  }
 });
}
export function stallCover(p,w=4.4,d=2.5,m=M.sun){
 at(p,0,()=>{
  for(let s of [-1,1]){
   for(let k of [-1,1]){
    let h=k>0?2.72:3.46;
    let u=[s*w/2,0,k*d/2];
    turned(u,[[.13,0],[.13,.22,M.brass],[.09,.3],[.078,h+.12,M.brass],[.115,h+.16],[0,h+.22]],M.wood,8,'hard');
   }
   beam([s*w/2,3.46,-d/2],[s*w/2,2.72,d/2],.072,M.wood,7);
   beam([-w/2,s>0?2.72:3.46,s*d/2],[w/2,s>0?2.72:3.46,s*d/2],.07,M.wood,7);
  }
  for(let i=0;i<7;i++){
   const l=-w/2+i*w/7,r=l+w/7,c=i%3===1?M.cream:m;
   const A=[l,3.47,-d*.51],B=[r,3.47,-d*.51],C=[r,2.635,d*.64],D=[l,2.635,d*.64];
   planeDrape(A,B,C,D,c,.108,3,0);
   for(let k=0;k<4;k++){
    let a=k/4,b=(k+1)/4;
    let f=t=>lift(mix(D,C,t),-.16-.16*sin(PI*t));
    quad(mix(D,C,a),mix(D,C,b),f(b),f(a),c);
    quad(f(a),f(b),lift(f(b),-.035),lift(f(a),-.035),M.gold);
   }
  }
  for(let s of [-1,1]){
   const a=[s*(w/2-.34),2.7,d/2];
   beam(a,lift(a,-.21),.014,M.iron,5);
   lamp(lift(a,-.63),.7);
  }
 });
}
function flowerBed(){
 bench([0,0,0],2.84,1.4,.66,M.turquoise);
 box([0,.74,0],[2.64,.14,1.22],M.wood);
 for(let k of [-1,1]){
  box([0,.821,k*.613],[2.71,.19,.067],M.cedar);
  box([k*1.31,.82,0],[.065,.19,1.23],M.cedar);
  box([0,.855,k*.65],[2.72,.03,.022],M.brass);
 }
 rect(-1.28,1.28,.815,-.57,.57,M.cool,'');
 detail(1,()=>{
  for(let i=0;i<33;i++){
   const x=(i%11-5)*.233,z=(Math.floor(i/11)-1)*.335,p=[x,.815,z];
   for(let j=0;j<4;j++)sprig(p,j*2.4+i*.5,random(.22,.46),[M.root,M.fern,M.leaf][(i+j)%3],.038);
  }
 });
 group('bloom',1,'bloom',()=>{
  for(let i=0;i<17;i++){
   let p=[(i%6-2.5)*.414+random(-.046,.046),.815,(Math.floor(i/6)-1)*.32];
   original('crocus',p,random(1.04,1.64),i*.721);
  }
 });
 group('cut',1,'cut',()=>{
  for(let i=0;i<4;i++)original('crocus',[i*.62-1,.815,-.32],.92,i*1.25);
  plate([.65,.835,.21],.235,M.bone,M.red);
 });
 feature('harvest','harvest','采一握红蕊',[0,1.26,0],[0,0,1.65],'趁花口刚开，取三枝朱丝。余下的留给明晨。');
}
function dryer(index){
 for(let s of [-1,1]){
  for(let k of [-1,1]){
   let p=[1.56*s,0,.57*k];
   turned(p,[[.112,0],[.112,.16,M.gold],[.075,.22],[.073,2.25,M.copper],[.089,2.31],[0,2.38]],M.wood,7,'hard');
  }
  beam([s*1.56,.26,-.57],[s*1.56,1.89,.57],.046,M.cedar,5);
  beam([-1.56,2.19,s*.57],[1.56,2.19,s*.57],.072,M.cedar,7);
 }
 for(let i=0;i<3;i++){
  const h=.54+.5*i;
  box([0,h,0],[3.16,.08,1.18],M.reed,'hard');
  for(let s of [-1,1])box([0,h+.058,.585*s],[3.25,.129,.06],M.wood);
  detail(2,()=>{
   for(let j=0;j<18;j++)box([(j-8.5)*.164,h+.043,0],[.029,.012,1.1],M.cedar);
   for(let j=-3;j<=3;j++)box([0,h+.047,j*.138],[3.01,.018,.018],M.cream);
  });
 }
 clothLine([-1.56,2.21,.62],[1.56,2.21,.62],.065,6,index);
 group(`dry_${index}`,1,`dry_${index}`,()=>{
  for(let i=0;i<3;i++)for(let j=0;j<6;j++){
   let p=[(j-2.5)*.485,.59+.5*i,0];
   plate(p,.218,M.reed,i===2?M.red:M.spice,10);
   for(let k=0;k<5;k++)beam(around(p,.1,k*1.256,.102),around(p,.185,k*1.256,.174),.009,M.stigma,4);
  }
 });
 // 干透后翻出编织的金边收筛签。收货和空筛均不显示。
 group(`ready_${index}`,1,`ready_${index}`,()=>{
  beam([1.38,2.188,.599],[1.38,1.958,.738],.017,M.wood);
  beam([1.38,1.813,.706],[1.38,1.813,.758],.193,M.brass,12);
  beam([1.38,1.813,.758],[1.38,1.813,.765],.149,M.teal,12);
  for(let i=0;i<6;i++){
   const p=(a,r)=>[1.38+r*cos(a),1.813+r*sin(a),.768];
   tri(p(i*PI/3-.45,.066),p(i*PI/3+.45,.066),p(i*PI/3,.141),M.light);
  }
  tassel([1.38,1.637,.736],.298,M.sun);
 });
 feature(`dry_${index}`,'dry',['檐下风匣','迎风长筛','花廊双簟','炭火暖箅'][index],[0,1.55,.32],[0,0,1.65],
  ['一阵穿堂风，吹去今晨的露。','塔眼引来的风最干，记得取回这盘。','墙边晒得慢，香却留得久。','染坊隔壁的余温正好收干花蕊。'][index],{rack:index});
}
function mill(){
 bench([0,0,0],2.44,1.43,.77,M.plum);
 let p=[0,.775,0];
 turned(p,[[.12,0],[.55,0],[.61,.1],[.58,.23,M.brass],[.6,.265,M.dark],[.57,.31],[.26,.31],[.26,.28],[0,.28]],M.road,18);
 turned(lift(p,.32),[[0,0],[.49,0],[.493,.06,M.slate],[.49,.2,M.pale],[.445,.25],[.19,.25,M.iron],[.13,.14],[0,.14]],M.road,18);
 beam([.35,1.35,0],[.35,1.67,0],.044,M.cedar,9);
 beam([.35,1.64,0],[.81,1.64,.11],.05,M.wood,8);
 plate([-.87,.78,.25],.234,M.bone,M.spice);
 jar([.88,.78,-.24],.203,.47,M.teal);
 feature('mill','mill','石臼研香',[0,1.43,.27],[0,0,1.6],'左手拢香，右手慢碾。三转就够，别磨去花气。');
}
function recipe(){
 bench([0,0,0],3.12,1.42,.915,M.turquoise);
 for(let j=0;j<3;j++){
  let m=[M.red,M.seed,M.tea][j],x=(j-1)*.934;
  jar([x,.923,-.185],.314,.55,[M.clay,M.bone,M.jade][j],m);
  plate([x,.925,.365],.219,M.bone,m);
  beam([x+ .08,1.03,.37],[x+.314,1.113,.56],.016,M.brass);
 }
 feature('blend','blend','配三味香囊',[0,1.53,.05],[0,0,1.66],'金蕊为心，青橘皮提亮，焙茴籽托底。三味各留一分。');
}
function dining(){
 stallCover([0,0,-.45],5.38,3.15,M.wine);
 bench([0,0,0],3.8,1.45,.91,M.sun);
 const p=[-.82,.919,-.055];
 turned(p,[[.19,0],[.34,0],[.457,.23,M.copper],[.485,.29,M.iron],[.453,.326],[.422,.3],[.38,.16],[0,.14]],M.indigo,18);
 turned(p,[[.413,.265],[.25,.27],[0,.27]],M.spice,18);
 for(let j=0;j<9;j++)turned(around(p,.265*j/9,j*2.4,.267),[[.038,0],[.047,.019],[0,.042]],[M.cream,M.tea,M.seed][j%3],6);
 for(let s of [-1,1])beam(add(p,[s*.42,.234,0]),add(p,[s*.65,.33,0]),.043,M.wood,6);
 jar([1.25,.917,-.32],.218,.47,M.jade);
 plate([.478,.918,.251],.312,M.teal);
 for(let x of [.928,1])beam([x,.948,.55],[x+.047,.948,.054],.012,M.wood,5);
 for(let x of [-1.32,1.32])bench([x,0,-1.53],1.05,.63,.5,null);
 group('feast',1,'served',()=>{
  plate([.478,.982,.251],.227,M.bone,M.seed);
  plate([-.21,.92,-.32],.235,M.teal,M.spice);
  original('lantern',[1.55,.919,.27],.89);
  clothLine([-2.69,3.42,-2.025],[2.69,3.42,-2.025],.31,10,3);
 });
 group('garland',1,'perfect',()=>{
  for(let i=0;i<7;i++){
   let p=sag([-2.67,2.71,1.12],[2.67,2.71,1.12],.16,(i+.5)/7);
   lamp(lift(p,-.32),.53);tassel(lift(p,-.32),.28,M.turquoise);
  }
 });
 feature('taste','taste','金汤共桌',[0,1.31,.26],[0,0,1.67],'锅边留着一只空碗。放一包香，听听同桌的客人怎么说。');
}
function counter(){
 stallCover([0,0,-.39],4.6,2.77,M.turquoise);
 bench([0,0,0],3.35,1.21,.84,M.wine);
 for(let s of [-1,1]){
  jar([s*1.8,0,.26],.365,.64,M.jade,null,12,true);
  lamp([s*1.8,.64,.26],.67);
 }
 for(let k=0;k<3;k++)group(`sale_${k}`,1,`sale_${k}`,()=>{
  for(let j=-2;j<=2;j++){
   let x=j*.571;
   if(k===0)jar([x,.849,0],.247,.59-abs(j)*.073,M.teal,M.seed);
   if(k===1)plate([x,.849,.12],.268,M.bone,M.spice);
   if(k===2){
    turned([x,.849,0],[[0,0],[.18,0],[.215,.215],[.085,.37,M.gold],[.084,.405,M.sun],[.135,.48],[0,.448]],M.turquoise,9);
    tassel([x,.849+.401,.11],.23,M.wine);
   }
  }
 });
 feature('trade','trade','三日换铺',[0,1.36,.19],[0,0,1.66],'先看价，合意再换。收走香包后才换下一批货。');
}
export function market(){
 group('first',0,'',()=>{
  at([-3.14,0,-7.55],.085,flowerBed);
  at([-10.68,0,-10.91],-.14,()=>dryer(0));
  at([-9.65,0,-18.47],.03,mill);
  at([-3.1,0,-18.74],.018,recipe);
  at([4.86,0,-14.28],.21,dining);
  at([10.68,0,-7.85],.42,counter);
  at([2.72,0,7.6],PI/2,()=>{
   turned([0,0,0],[[.47,0],[.45,.22],[.355,.32,M.teal],[.27,1.33,M.copper],[.48,1.43],[.48,1.49],[0,1.49]],M.stone,12,'hard');
   original('lantern',[0,1.49,0],1.46);
  });
  for(let j=0;j<3;j++){
   let x=[-15.6,14.6,22.7][j];
   const z=[-4.8,-17.42,-5][j];
   potLeaves([x,0,z],1.17);
   jar([x+.86,0,z+.22],.412,.76,M.teal,M.seed,13,true);
   jar([x+.45,0,z+.79],.28,.51,M.bone,M.spice,10,true);
  }
  for(let x of [-18.5,18.5]){
   for(let z of [-2.5,-19]){
    turned([x,0,z],[[.41,0],[.41,.36,M.brass],[.24,.5],[.18,6.3,M.brass],[.22,6.5],[0,6.77]],M.wood,9,'hard');
    beam([x-.86,5.76,z],[x+.86,5.76,z],.092,M.wood);
    for(let s of [-1,1])lamp([x+.74*s,5.1,z],1.1);
   }
   clothLine([x,6.22,-2.5],[x,6.22,-19],1.14,19,x<0?1:3);
  }
  for(let s of [-1,1]){
   let x=18.5*s;
   planeDrape([x,6.22,-2.5],[x,6.22,-19],[s*7.3,5.46,-18],[s*9.2,5.94,-3.32],s===1?M.sun:M.turquoise,.79,13,.72);
   for(let z of [-2.5,-19])rope([x,6.22,z],[0,9.42,-47],1.33,.058,M.reed,18);
   rope([s*7.3,5.46,-18],[0,9.42,-47],.45,.031,M.reed);
   rope([s*9.2,5.94,-3.32],[0,9.42,-47],.55,.031,M.reed);
  }
  for(let x of [-2.28,2.28]){
   box([x,.009,-10.46],[.061,.013,11.42],M.brass);
   for(let i=0;i<8;i++){
    let z=-5.21-1.43*i;
    quad([x,.016,z-.19],[x-.104,.016,z],[x,.016,z+.19],[x+.104,.016,z],M.jade);
   }
  }
  for(let side of [-1,1])detail(1,()=>{
   let p=[side*5.73,0,-4.16];
   turned(p,[[.31,0],[.32,.139,M.jade],[.205,.23],[.149,.97,M.brass],[.27,1.04],[.27,1.1],[0,1.1]],M.stone,10,'hard');
   original('lantern',lift(p,1.1),1.19);
  });
 });
 group('high_dry',0,'',()=>{
  at([-15.32,9,-28.49],.06,()=>dryer(1));
  at([15.32,9,-28.49],-.06,()=>dryer(2));
 });
 group('low_dry',0,'',()=>at([-10.68,-10,-10.91],-.14,()=>dryer(3)));
}
