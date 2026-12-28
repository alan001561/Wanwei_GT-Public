import {M,PI,TAU,cos,sin,abs,hypot,random,around,lift,add,mul,mix,at,group,detail,feature,
 tone,tri,quad,box,turned,ring,beam,cable,rope,sag,planeDrape,rect,volume,city,tr,sub,norm,cross,Y} from './20_form.mjs';
import {lamp,plate,jar,potLeaves,bench,clothLine,tassel,sprig,original,market} from './20_stalls.mjs';
import {houses,arch} from './20_houses.mjs';

function platform(x,X,y,z,Z,m=M.road,t=.626){
 rect(x,X,y,z,Z,m);
 rect(x,X,y-t,z,Z,M.cool,'hard');
 for(let [u,v,w,k] of [[x,z,X,z],[X,z,X,Z],[X,Z,x,Z],[x,Z,x,z]])
 quad([u,y,v],[w,y,k],[w,y-t,k],[u,y-t,v],M.rouge,'hard');
}
export function parapet(a,b,h=1.07,m=M.cedar,spacing=3.8){
 let d=sub(b,a),dist=hypot(...d);
 const right=mul(norm(cross(d,Y)),.114);
 if(dist<.1)return;
 const n=Math.max(1,Math.round(dist/spacing));
 for(let j=0;j<=n;j++){
  const p=mix(a,b,j/n);
  turned(p,[[.142,0],[.142,.197,M.brass],[.095,.248],[.085,h+.06,M.brass],[.127,h+.096],[0,h+.23]],M.wood,6);
 }
 beam(lift(a,h),lift(b,h),.078,m,7);
 beam(lift(a,h*.51),lift(b,h*.51),.046,m,5);
 for(let s of [-1,1]){
  const l=add(a,mul(right,s)),r=add(b,mul(right,s));
  quad(l,r,lift(r,h+.07),lift(l,h+.07),null,'hard');
 }
 // 栏杆的矩形足迹只包住截面。沿坡挡边使用多段足迹，避免挡到桥下。
 for(let j=0;j<n;j++){
  let p=mix(a,b,(j+.5)/n);
  volume(lift(p,h/2),[hypot(d[0],d[2])/n,h+abs(d[1])/n+.13,.24],'rect',Math.atan2(d[2],d[0]));
 }
}
function incline(x,w,ya,za,yb,zb){
 let n=Math.ceil(hypot(za-zb,ya-yb)/5);
 const p=(t,s,h=0)=>[x+w*s/2,ya+(yb-ya)*t+h,za+(zb-za)*t];
 for(let j=0;j<n;j++){
  let a=j/n,b=(j+1)/n;
  quad(p(a,-1),p(b,-1),p(b,1),p(a,1),M.road,'floor');
  quad(p(a,-1,-.494),p(b,-1,-.494),p(b,1,-.494),p(a,1,-.494),M.cool,'hard');
  for(let s of [-1,1]){
   quad(p(a,s),p(b,s),p(b,s,-.494),p(a,s,-.494),M.stone,'hard');
   quad(p(a,s*.81,.009),p(b,s*.81,.009),p(b,s*.913,.009),p(a,s*.913,.009),M.blue);
  }
  for(let k=0;k<5;k++){
   let t=(j+k/5)/n;
   quad(p(t,-.816,.008),p(t+.008,-.816,.008),p(t+.008,.816,.008),p(t,.816,.008),M.pale);
  }
 }
 for(let s of [-1,1])parapet(p(0,s*.97),p(1,s*.97));
}
function podium(){
 group('bedrock',0,'',()=>{
  platform(-55,55,0,-61,36);
  platform(-55,55,-10,-56,68,M.dark,.87);
  platform(-51,51,9,-36,-22,M.road,.55);
  for(let s of [-1,1])at([0,0,0],s>0?0:PI,()=>{
   // 仅使用独立局部坐标，不旋转平面坐标轴。
   const z=(a,b)=>s>0?[a,b]:[-b,-a];
   platform(55,78,0,...z(-50,-40));
   platform(68,78,0,...z(-40,-38));
   platform(55,68,-10,...z(10,36),M.dark);
   platform(55,57,-10,...z(-40,10),M.dark);
   platform(65,68,-10,...z(-40,10),M.dark);
   platform(55,68,-10,...z(-56,-40),M.dark);
  });
  for(let s of [-1,1]){
   // 门口的 12 米接应边与城内天桥相连。低处的两条长坡绕开挑台正面。
   platform(...(s>0?[55,57]:[-57,-55]),0,-40,-38);
   incline(48*s,6,0,23,9,-22);
   incline(61*s,8,0,-40,-10,10);
   parapet([s*55,0,-61],[s*55,0,-50]);
   parapet([s*55,0,-38],[s*55,0,36]);
   parapet([s*55,0,-50],[s*77.86,0,-50]);
   parapet([s*68,0,-38],[s*77.86,0,-38]);
   parapet([s*51,9,-36],[s*51,9,-22]);
   parapet([s*45,9,-22],[s*.2,9,-22]);
   parapet([s*55,-10,36],[s*55,-10,68]);
   parapet([s*55,-10,68],[s*6.16,-10,68]);
   parapet([s*68,-10,-56],[s*68,-10,36]);
   parapet([s*55,-10,36],[s*68,-10,36]);
   for(let z of [-37.5,-28.2,-18.9,-9.6,-.3,9,18.3,27.6]){
    let x=52.5*s;
    box([x,-5.3,z],[1.01,9.39,1.11],M.rouge,'hard');
    box([x,-.994,z],[1.43,.75,1.5],M.pale,'hard');
   }
   for(let x of [30,43]){
    for(let z of [-12,-.5,11,22.5]){
     turned([x*s,-10,z],[[.94,0],[.94,.61,M.stone],[.71,.87],[.594,8.31,M.rouge],[.95,8.76],[1.05,9.374]],M.road,8,'hard');
    }
   }
  }
  parapet([-55,0,-61],[55,0,-61]);
  parapet([-68,-10,-56],[68,-10,-56]);
  parapet([-51,9,-36],[51,9,-36]);
  parapet([-55,0,36],[-24.1,0,36]);
  parapet([-15.9,0,36],[55,0,36]);
  incline(-20,8,0,36,-10,64);
  // 风塔前的两列连拱，上层通廊能从柱间完整看见下层锅火。
  for(let floor of [0,-10]){
   for(let i=0;i<=8;i++){
    const x=(i-4)*11;
    turned([x,floor,-23.08],[[.78,0],[.78,.397,M.rouge],[.63,.628,M.brass],[.554,.78,M.stone],[.489,3.12,M.pale],[.718,3.299],[.74,3.521],[.58,3.618],[.58,8.448]],M.stone,8,'hard');
    if(i<8){
     at([x+5.5,floor,-23.08],0,()=>{
      arch(0,4.827,3.267,.36,.914,floor===0?M.pale:M.rouge,'hard',18);
      for(let s of [-1,1]){
       for(let j=0;j<10;j++){
        let a=j/10*PI/2,b=(j+1)/10*PI/2;
        let pt=t=>[s*5.143*cos(t),3.267+5.143*sin(t),.37];
        quad(pt(a),pt(b),[pt(b)[0],8.448,.37],[pt(a)[0],8.448,.37],M.rouge);
       }
      }
      beam([0,8.13,0],[0,6.97,0],.031,M.iron);
      lamp([0,6.25,0],1.2);
     });
    }
   }
  }
  // 下层饮水渠与架空通道。蓝釉嵌条标记朝南的走向。
  for(let s of [-1,1]){
   let x=s*18.26;
   for(let [a,b] of [[-18,-7],[-4,11],[14,24],[27,33]]){
    box([x,-9.796,(a+b)/2],[1.83,.408,b-a],M.slate,'hard');
    for(let k of [-1,1])box([x+.859*k,-9.55,(a+b)/2],[.149,.226,b-a],M.blue,'hard');
    rect(x-.794,x+.794,-9.533,a,b,M.pool,'');
    for(let j=0;j<3;j++)sprig([x+random(-.51,.51),-9.53,a+.57+j*1.1],j*2.39,.357,M.fern,.06);
   }
   for(let z of [-17.7,-7.6,10.37,23.5,32.48]){
    turned([x,-9.534,z],[[.226,0],[.221,.286],[.143,.44],[.173,.64],[0,.64]],M.clay,8);
    lamp([x,-8.894,z],1.18);
   }
  }
  for(let i=0;i<8;i++)for(let s of [-1,1]){
   let x=s*3.4,z=10+i*7.63;
   quad([x,-9.989,z-.54],[x-.3,-9.989,z],[x,-9.989,z+.54],[x+.3,-9.989,z],M.blue);
  }
 });
}
function tower(){
 group('wind_crown',0,'',()=>at([0,0,-47.71],0,()=>{
  turned([0,0,0],[[6.23,0],[6.22,.613,M.pale],[5.48,1.04],[5.22,8.91,M.copper],[5.68,9.13,M.brass],[5.72,9.58,M.teal],[5.057,9.84],[4.563,19.274,M.pale],[5.47,19.56,M.rouge],[5.61,20.64],[0,20.64]],M.stone,12,'hard',PI/12);
  turned([0,20.54,0],[[5.94,0],[5.39,.927,M.stone],[4.79,1.12],[4.31,10.95,M.brass],[5.31,11.38,M.teal],[5.27,12.435,M.jade],[4.583,12.91],[4.11,14.87,M.gold],[2.19,17.21],[.884,17.62],[.401,18.43],[0,20.7]],M.teal,12,'lens',PI/12);
  for(let i=0;i<12;i++){
   let a=i*PI/6;
   at([0,0,0],a,()=>{
    box([0,15.007,4.702],[1.731,6.38,.135],M.indigo);
    for(let k=0;k<7;k++)box([0,12.41+k*.885,4.87],[1.76,.166,.44],M.cedar);
    box([0,26.7,4.478],[1.64,8.42,.17],M.indigo);
    box([0,26.63,4.602],[.835,7.61,.13],M.window);
    for(let s of [-1,1]){
     box([s*1.062,26.69,4.64],[.388,9.58,.69],M.pale);
     box([s*.967,15.15,4.856],[.256,6.714,.368],M.rouge);
    }
    for(let j=0;j<6;j++)box([0,23.58+j*1.256,4.704],[1.835,.128,.255],M.brass);
    const tip=i%2?38.123:42.46;
    const pt=(t,s)=>[s*.5*(2.9+1.94*sin(t*PI))*(1-t**3),31.6+t*(tip-31.6),5.72+sin(t*PI/2)*4.54+t*.95-.74*abs(s)*sin(t*PI)];
    for(let j=0;j<7;j++)for(let k=-2;k<2;k++){
     let t=j/7,u=(j+1)/7,q=k/2,b=(k+1)/2;
     quad(pt(t,q),pt(t,b),pt(u,b),pt(u,q),k===-2||k===1?M.brass:i%2?M.jade:M.gold);
    }
    beam([0,31.64,5.74],pt(1,0),.109,M.copper,6,'',.255);
    tassel(pt(1,0),i%2?2.38:3.73,M.wine);
    if(i%2===0){
     let a=[0,21.37,5.34],b=[0,11.39,6.476];
     planeDrape(add(a,[-.738,0,0]),add(a,[.738,0,0]),add(b,[.71,0,0]),add(b,[-.71,0,0]),i%4?M.silk:M.saffron,.34,8,1);
    }
   });
  }
  // 导风铃盘。独立枢轴以供模块做不依赖物理的慢转。
  group('dial',0,'turn',()=>{
   for(let i=0;i<12;i++){
    const a=TAU*i/12;
    const f=(u,y)=>around([0,42.07,0],.44+3.39*u,a+.34*u,y);
    quad(f(0,-.35),f(.84,-1.13),f(1,.76),f(.12,.36),i%2?M.gold:M.teal);
    beam(f(0,0),f(1,.76),.06,M.brass);
   }
   turned([0,40.37,0],[[.19,0],[.16,1.22],[.62,1.87],[.33,2.2],[0,3.8]],M.gold,12);
  });
  city.landmarks.push({id:'20_saffron_wind_tower',name:'拈花风塔',position:tr([0,43.6,0])});
 }));
}
function roof(){
 group('roof',0,'',()=>{
  for(let z of [-34.564,-23.192]){
   for(let i=0;i<8;i++){
    let x=(i-3.5)*11;
    for(let s of [-1,1]){
     turned([x+s*4.61,9,z],[[.264,0],[.264,.412,M.brass],[.131,.563],[.118,3.642,M.brass],[.162,3.831],[0,4.14]],M.cedar,8,'hard');
    }
   if((i===3||i===4)&&z>-24){
    const a=[x-4.61,12.607,z],b=[x+4.61,12.607,z];
    group('rinse',1,'bleached',()=>clothLine(a,b,.512,10,i%3));
    group('dye',1,'indigo',()=>{
     rope(a,b,.512,.021,M.reed,12);
     for(let n=0;n<6;n++){
      let p=sag(a,b,.512,(n+.082)/6),q=sag(a,b,.512,(n+.918)/6);
      let u=add(p,[0,-1.18,.265]),v=add(q,[0,-1.18,.265]);
      planeDrape(p,q,v,u,n%2?M.scarf:M.turquoise,.076,6,.83);
      quad(u,v,lift(v,-.086),lift(u,-.086),M.ribbon,'',[.83,.83,.92,.92]);
     }
    });
   }else clothLine([x-4.61,12.607,z],[x+4.61,12.607,z],.512,10,i%3);
   }
  }
  for(let i=0;i<8;i++){
   if(i===3||i===4)continue;
   const x=(i-3.5)*11;
   for(let s of [-1,1])rope([x+s*4.61,12.672,-34.564],[x+s*4.61,12.672,-23.192],.51,.036,M.wood);
   for(let j=0;j<4;j++){
    let a=x-4.61+j*2.305,b=a+2.294;
    planeDrape([a,12.691,-34.564],[b,12.691,-34.564],[b,12.65,-23.192],[a,12.65,-23.192],j===0||j===3?M.cream:i%2?M.sun:M.turquoise,.846,5,.38);
   }
   if(i!==2&&i!==5){
    for(let j=-1;j<=1;j++){
     let p=[x+j*2.63,9,-32.404];
     bench(p,2.246,1.168,.75,j===0?M.wine:null);
     for(let k of [-.61,0,.61])plate(add(p,[k,.757,0]),.297,M.reed,[M.red,M.seed,M.spice][j+1]);
    }
   }
  }
 });
 group('dye_walk',0,'',()=>{
  for(let x of [-22,22]){
   for(let z of [-1,14,27]){
    bench([x,-10,z],3.24,1.281,.72,M.plum);
    for(let i=-1;i<=1;i++)jar([x+i*.873,-9.274,z],.394,.894,M.teal,x>0?M.dye:M.pool,11);
    for(let s of [-1,1]){
     let xx=x+1.92*s;
     beam([xx,-10,z-.64],[xx,-5.22,z-.64],.097,M.wood,7,'hard');
     lamp([xx,-5.22,z-.64],1.08);
    }
    beam([x-2,-5.46,z-.64],[x+2,-5.46,z-.64],.087,M.cedar);
    for(let j=0;j<3;j++){
     let u=x-1.684+j*1.157;
     planeDrape([u,-5.411,z-.65],[u+1,-5.411,z-.65],[u+1,-8.184,z-.296],[u,-8.184,z-.296],[M.silk,M.scarf,M.ribbon][j],.109,6,.52);
    }
   }
  }
 });
}
export function makeCity(){podium();tower();houses();roof();market()}
