// 24 户按水、风和市集分业。门洞中线是通行和镜头回归的共同基准。
import {M,PI,TAU,cos,sin,abs,hypot,random,around,lift,add,mul,mix,at,group,detail,feature,
 tone,tri,quad,box,turned,ring,beam,cable,rope,sag,planeDrape,rect,volume,city,tr} from './20_form.mjs';
import {lamp,plate,jar,potLeaves,bench,clothLine,tassel,sprig,original} from './20_stalls.mjs';
import {actions,changedDisplay} from './20_workshops.mjs';

const doors=[
 ['折光锡铺','磨亮的锡片偏向东廊，把正午最后一点日光送给裁花的邻居。','镜碟'],
 ['木杵坊','两只短木杵握痕不同。师父走远了，徒弟仍按从前的节拍落杵。','木槌'],
 ['青皮房','削下的青橘皮翻着白面晾，不叫烈日夺走皮里的油。','果皮'],
 ['织香社','偌大一卷朱线单缺一截。那是今早替迷路的小客人补上的鞋带。','布卷'],
 ['吹盏窑','窑边试色的碗口叠了三遍釉，最浅一抹是昨夜的月亮。','釉杯'],
 ['慢焙间','开裂的茴籽压在细盐下，等火塘里最后一星红退去再装罐。','香罐'],
 ['远足食肆','给晚归人留的汤碗底部刻着两道帆。第三道等下一趟商旅回来。','碗叠'],
 ['山信局','封绳上缀的铃大小不同。路远的那一封，也带着更响的一声。','封卷'],
 ['藏泉瓮','旧水线比新水线高一指。没入水里的那一节陶纹还泛着青。','水瓮'],
 ['石青染坊','染工每天从缸里捞出一条素布对光。今天的青已有深潭的颜色。','染缸'],
 ['紫草滤坊','第一道滤渣不丢，留给隔壁织补社给旧围裙添边。','染缸'],
 ['叠褶局','布褶间藏一根干花。解开整卷，才闻得到上一季的春天。','布卷'],
 ['拾火小灶','没有火时，碗口朝下。只要炭床一热，锅边的人就能添一双筷子。','碗叠'],
 ['引水铜行','试漏的铜盏浮着一粒种子。它挪半寸，铜匠便知道哪里还要补。','镜碟'],
 ['旧鞋铺','一只靴子里装满晒干的青皮，等明天穿它的人走上雨后的盐坡。','鞋楦'],
 ['借灯屋','每一盏都少收一晚灯油。赶路人带来的故事，抵得上那一晚。','风灯'],
 ['松针茶寮','茶汤倒尽后，最后一针仍立在碗底，像在给来客指风的方向。','茶盘'],
 ['初霜药架','小叶长在滴水的檐下。新枝缠住药匙，谁也舍不得将它摘下。','药草'],
 ['六扣铃坊','编绳只穿五枚铃，第六个绳圈等客人把自己的铃系上。','风灯'],
 ['歇脚驿','茶座有一端比另一端磨得浅，常客说那是给背篓留的位置。','茶盘'],
 ['花粉账房','账页边沿按着三枚黄指印。卖花人交完货，先去喝了一碗汤。','封卷'],
 ['缝囊铺','每只布囊都收双线，好叫翻过长岭的香还留在家乡的褶里。','布卷'],
 ['烫金坊','刚敲出的锡箔映着风塔，转一下手腕，整座城便落进盘中。','镜碟'],
 ['归灯馔馆','最后一席总摆着两只碗。门拴藏起来了，何时回来都赶得上饭。','碗叠']
];
const weaves=[M.turquoise,M.wine,M.sun,M.plum,M.cream,M.turquoise,M.sun,M.wine];
const glaze=[M.jade,M.clay,M.bone,M.teal,M.indigo];
const earth=[M.stone,M.rouge,M.plaster,M.pale,M.stone];
export function arch(z,r,h,band,d,stone,mode='hard',n=12){
 const q=(a,w,k)=>[cos(a)*w,h+sin(a)*w,z+k*d*.5];
 for(let j=0;j<n;j++){
  let a=PI*j/n,b=PI*(j+1)/n;
  let c=tone(stone,j%2?.96:1.03),R=r+band;
  for(let k of [-1,1])quad(q(a,r,k),q(a,R,k),q(b,R,k),q(b,r,k),c,mode);
  quad(q(a,r,-1),q(b,r,-1),q(b,r,1),q(a,r,1),tone(c,.85),mode);
  quad(q(a,R,-1),q(a,R,1),q(b,R,1),q(b,R,-1),c,mode);
 }
}
function screen(p,w,h,seed){
 const [x,y,z]=p;
 box(p,[w,h,.095],M.indigo);
 box([x,y,z+.057],[w-.16,h-.14,.033],seed%3===1?M.teal:M.window);
 for(let s of [-1,1]){
  box([x+s*w*.48,y,z+.113],[.115,h+.17,.138],M.black);
  box([x,y+s*h*.48,z+.125],[w+.24,.129,.167],M.wood);
 }
 for(let i=-1;i<=1;i++)box([x+w*.224*i,y,z+.111],[.055,h,.056],M.black);
 for(let s of [-1,1]){
  box([x,y+s*h*.23,z+.119],[w,.043,.073],M.black);
  for(let k of [-1,1])beam([x,y+s*.4*h,z+.141],[x+k*.43*w,y,z+.141],.038,M.wood,4);
 }
 box([x,y-h/2-.108,z+.17],[w+.47,.207,.46],M.cedar);
}
function display(type,id,c){
 bench([0,0,-1.55],3.85,1.23,.86,c);
 const p=[0,.868,-1.55];
 for(let t=-1;t<=1;t++){
  const a=add(p,[t*1.17,0,0]),g=glaze[(id+(t+1)*2)%5],s=1-.09*abs(t);
  const existing=()=>{switch(type){
   case '镜碟':
    plate(a,.446,M.copper);
    beam(add(a,[0,.61,0]),add(a,[0,.66,-.052]),.406,M.brass,16);
    beam(add(a,[0,.61,.008]),add(a,[0,.625,-.008]),.331,M.gold,16);
    break;
   case '木槌': case '鞋楦':
    beam(add(a,[-.34,.086,-.036]),add(a,[.391,.086,.104]),.083,M.cedar,8);
    beam(add(a,[.233,.127,-.12]),add(a,[.233,.127,.303]),.147,type==='木槌'?M.wood:M.clay,9);
    break;
   case '果皮':
    plate(a,.46,g,M.tea);
    for(let i=0;i<5;i++)turned(around(a,.239,i*1.257,.24),[[0,0],[.103,.05],[.117,.147],[0,.218]],M.seed,7);
    break;
   case '布卷':case '封卷':
    for(let j=0;j<3;j++){
     let u=add(a,[0,.106+(j===2?.19:0),j===2?0:(j-.5)*.26]);
     beam(add(u,[-.4,0,0]),add(u,[.4,0,0]),.112,type==='布卷'?weaves[(id+j)%8]:M.cream,9);
     for(let b of [-.183,.183])beam(add(u,[b-.015,0,0]),add(u,[b+.015,0,0]),.119,M.copper,9);
    }
    break;
   case '碗叠': case '釉杯':
    for(let i=0;i<(type==='碗叠'?3:1);i++)plate(lift(a,i*.156),.42*s,g);
    if(type==='釉杯')jar(lift(a,.082),.179,.277,M.bone);
    break;
   case '水瓮':case '染缸':
    jar(a,.46,.71,g,id===10?M.dye:M.pool);
    beam(lift(a,.425),add(a,[.313,1.35,-.212]),.031,M.cedar,6);
    break;
   case '风灯':
    lamp(a,1.29);
    for(let j=0;j<2;j++)tassel([a[0]+j*.29-.14,2.22,-1.92],.56,c);
    break;
   case '茶盘':
    plate(a,.43,g);
    jar(lift(a,.084),.209,.346,M.bone,M.tea);
    break;
   case '药草':
    jar(a,.308,.467,M.clay);
    for(let j=0;j<6;j++)sprig(lift(a,.39),j*1.047,.62,M.fern);
    break;
   default:jar(a,.401,s*.76,g,[M.tea,M.red,M.seed][t+1]);
  }};
  if(t===0){
   group(`work_${id}`,1,`before_${id}`,existing);
   group(`work_${id}`,1,`visit_${id}`,()=>changedDisplay(id,a));
  }else existing();
 }
 if(type==='染缸'||type==='布卷'){
  for(let s of [-1,1]){
   beam([s*2.89,0,-2.68],[s*2.89,3.58,-2.68],.085,M.wood);
   jar([s*2.92,0,-.783],.565,1.03,M.teal,id===10?M.dye:M.pool,13,true);
  }
  beam([-3.25,3.31,-2.68],[3.25,3.31,-2.68],.069,M.cedar);
  for(let j=0;j<4;j++){
   let x=-2.76+j*1.43;
   planeDrape([x,3.355,-2.68],[x+1.29,3.355,-2.68],[x+1.29,1.32,-2.29],[x,1.32,-2.29],[M.scarf,M.ribbon,M.silk,M.saffron][j],.154,6,.45);
  }
 }
}
function house(i,p,angle,h){
 const [name,text,item]=doors[i],stone=earth[(i*3)%5],cloth=weaves[i%8];
 const mid=i<8,low=i>=8&&i<16;
 const w=4.56+(i%4)*.105,d=4.45,front=d;
 group(`row_${Math.floor(i/4)}`,0,'',()=>at(p,angle,()=>{
  city.houses.push({id:`20_saffron_house_${i}`,name,trade:item,center:tr([0,0,0]),door:tr([0,0,d]),outer:tr([0,0,d+2.65]),
   left:tr([-1.53,0,d]),right:tr([1.53,0,d]),height:h,level:mid?'廊市':low?'暗街':'坡市'});
  // 3.06 米净宽，拱脚 2.64 米。后墙与地面保持可见接缝。
  box([0,h/2,-d+.22],[w*2,h,.44],stone,'hard');
  for(let s of [-1,1]){
   box([s*(w-.205),h/2,0],[.41,h,d*2],tone(stone,.94),'hard');
   box([s*(1.53+w)*.5,h/2,d-.204],[w-1.53,h,.408],stone,'hard');
   box([s*1.64,1.32,d+.025],[.227,2.64,.564],M.pale,'hard');
   box([s*1.667,2.581,d+.044],[.379,.22,.645],M.brass);
   box([s*(w-.23),h/2,d+.015],[.49,h,.48],M.rouge,'hard');
   box([s*(w-.23),.335,d+.015],[.67,.67,.67],M.road,'hard');
   box([s*(1.53+w)*.5,.313,d+.061],[w-1.54,.625,.15],M.stone);
  }
  arch(d-.04,1.53,2.64,.24,.56,M.pale);
  for(let j=0;j<12;j++){
   const a=j/12*PI,b=(j+1)/12*PI;
   for(let z of [d-.406,d]){
    const f=t=>[cos(t)*1.53,2.64+sin(t)*1.53,z];
    quad(f(a),f(b),[cos(b)*1.53,4.34,z],[cos(a)*1.53,4.34,z],stone,'hard');
   }
  }
  box([0,(4.34+h)*.5,d-.203],[3.062,h-4.34,.41],stone,'hard');
  box([0,4.78,d+.012],[w*2+.38,.32,.66],M.wood,'hard');
  box([0,4.92,d+.163],[w*2+.58,.092,.724],M.cedar);
  box([0,4.942,0],[2*w-.69,.34,2*d-.72],M.wood,'hard');
  box([0,h-.19,0],[w*2+.045,.38,d*2+.14],M.rouge,'hard');
  if(!(mid||low)){
   box([0,h+.041,0],[w*2+.39,.157,d*2+.277],M.road,'hard');
   for(let x of [-w+.28,w-.28])box([x,h+.428,0],[.345,.694,d*2+.36],M.rouge);
   box([0,h+.402,d-.03],[w*2,.574,.343],stone);
   for(let j=-3;j<=3;j++)box([j*1.275,h+.803,d-.03],[.622,.375,.375],stone);
   if(i%2===0){
    const s=1.87+i%3*.256;
    turned([.6,h+.119,-.14],[[s,0],[s,.51,M.teal],[s*.99,.665,M.jade],[s*.91,1.33],[s*.64,2.043],[.447,2.448,M.gold],[.229,2.642],[0,3.16]],M.jade,16,'lens');
   }else for(let x of [-2.2,.19,2.18])jar([x,h+.12,.4],.675,1.364,M.clay);
  }
  box([0,5.153,d+.352],[4.375,.652,.25],M.black);
  for(let s of [-1,1])box([0,5.153+s*.266,d+.491],[4.312,.042,.03],M.brass);
  // 入口留空，内侧陈设有独立碰撞和可调查落脚点。
  const [action,after,service='',use='重温旧事']=actions[i];
  feature(`story_${i}`,'story',name,[0,1.45,-1.15],[0,0,.19],text,{shop:i,sign:tr([0,5.156,front+.51]),face:angle,
   level:mid?'廊市':low?'暗街':'坡市',action,after,service,use});
  detail(1,()=>{
   for(let s of [-1,1]){
    screen([s*3.05,2.32,d+.027],1.58,1.734,i);
    screen([s*2.4,6.523,d+.04],2.27,1.65,i+1);
    box([s*1.416,1.227,d-.448],[.125,2.45,1.33],M.wood);
    for(let y of [.29,1.32,2.19])box([s*1.41,y,d-.448],[.156,.081,1.33],M.brass);
    beam([s*2.22,4.398,d+.07],[s*2.22,4.398,d+.932],.067,M.black,6);
    beam([s*2.22,4.41,d+.885],[s*2.22,3.928,d+.885],.017,M.brass,4);
    lamp([s*2.22,3.368,d+.885],.93);
    if((i+(s>0?0:1))%3===0)tassel([s*2.22,3.371,d+.885],.442,cloth);
   }
   box([0,7.73,d+.11],[2*w+.277,.128,.582],M.wood);
   for(let j=-3;j<=3;j++)box([j*1.292,7.51,d+.223],[.151,.48,.447],M.cedar);
   for(let s of [-1,1]){
    box([s*3.594,1.12,-1.27],[.565,2.242,.218],M.wood);
    for(let h0 of [.46,1.17,1.864])box([s*3.59,h0,-1.27],[.785,.096,2.26],M.cedar);
    for(let j=0;j<3;j++)jar([s*3.59,1.218,-1.929+.63*j],.21,.366,glaze[(i+j)%5]);
   }
   rect(-1.52,1.52,.012,-.749,3.12,cloth,'');
   for(let s of [-1,1])rect(1.38*s-.026,1.38*s+.026,.017,-.741,3.103,M.cream,'');
   for(let j=0;j<4;j++){
    let z=-.312+j*.918;
    quad([0,.018,z-.36],[-.57,.018,z],[0,.018,z+.36],[.57,.018,z],M.cream);
    quad([0,.02,z-.22],[-.32,.02,z],[0,.02,z+.22],[.32,.02,z],cloth);
   }
   display(item,i,cloth);
   beam([0,4.783,-1.33],[0,3.66,-1.33],.021,M.iron,5);
   lamp([0,2.88,-1.33],1.3);
  });
  if(i%3===0){
   potLeaves([w-1.096,0,d+.811],.92,M.jade);
   jar([-w+1.049,0,d+.709],.413,.866,M.clay,null,10,true);
  }
 }));
}
export function houses(){
 for(let i=0;i<8;i++){
  house(i,[(i-3.5)*11,0,-31],0,8.45);
  house(8+i,[(i-3.5)*11,-10,-31],0,8.86);
  house(16+i,[i<4?-35.46:35.46,0,-12+(i%4)*11.61],i<4?-PI/2:PI/2,8.74+[.33,3.9,1.17,5.6,4.6,2.01,.76,3.3][i]);
 }
}
