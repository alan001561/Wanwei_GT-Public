// 中盘随到访状态换实物。统一落在案面中心，左右两件旧物留作前后对照。
import {M,PI,TAU,cos,sin,around,lift,add,at,tri,quad,turned,beam,cable,rope,planeDrape,tone} from './20_form.mjs';
import {plate,jar,sprig,tassel,lamp} from './20_stalls.mjs';

// 店号与香簿、存档一一对应。服务沿用本区的库存、配方和客人口味。
export const actions=[
 ['校准锡镜','把窗光送往东廊。'],
 ['架起双杵','木杵坊借你一副旧石臼。','mill','借臼研香'],
 ['翻晒橘皮','浮白的一面朝上，果油还在。'],
 ['绕好朱线','补过鞋的线又能用来缝囊了。','blend','借线缝囊'],
 ['叠上月釉','让三道浅釉在碗口错开。'],
 ['合盖焙茴','把最后一缕火气留在罐中。'],
 ['添上帆碗','第三条小船也靠岸了。','taste','留客试味'],
 ['给山信系铃','铜铃已系上，可以替捎信人认路。','map','摊开行图'],
 ['续满泉瓮','旧水线重新漫上了青纹。'],
 ['挑起青绸','让新染的青绸在塔下见见光。'],
 ['架起滤布','滤出的紫草还够织一条衣边。'],
 ['展开发香褶','从布褶里找到一小束干花。'],
 ['翻碗添筷','小灶给来客多留了一席。','taste','分一碗羹'],
 ['放下试水籽','水籽停在补过的铜沿边。'],
 ['填上青皮','把鞋楦换成给夜路客备的暖靴。'],
 ['续上灯芯','这一晚的油钱，留给下一个赶路人。','night','借灯等天色'],
 ['沏一碗松针','松针在水里慢慢立直。'],
 ['扶好药枝','药匙搁下了，嫩叶还能往上长。'],
 ['扣上第六铃','缺的那一声，今夜也听得见了。'],
 ['靠好背篓','空出来的位子刚好搁一杯茶。'],
 ['盖上花粉印','三枚印子把这一页的账对齐了。','journal','翻开香簿'],
 ['收起双线','茶青与朱红，两道线都打好结了。','blend','借针配香'],
 ['敲出塔纹','锡箔上留下半圈塔冠。','trade','替行商看价'],
 ['摆好双盏','饭还温着，一盏留给晚归的人。','taste','邀客同桌']
];

function disk(p,r,mat,tilt=.19){
 const back=add(p,[0,tilt*.07,-.07]);
 beam(back,p,r,mat,24);
 beam(p,add(p,[0,-tilt*.013,.013]),r*.84,M.bone,24);
 for(const s of [-1,1])beam([s*r*.72,.032,-.11],add(p,[s*r*.61,-r*.65,-.07]),.027,M.brass);
}
function spoon(p,mat){
 plate(p,.112,mat,null,9);
 beam(add(p,[.08,.041,.015]),add(p,[.33,.128,.19]),.017,mat,6,'',.038);
}
function cup(p,mat,food){
 turned(p,[[0,0],[.124,0],[.113,.036],[.19,.106],[.21,.18,M.brass],[.213,.207],[.19,.207],[.18,.162],[0,.162]],mat,14);
 turned(p,[[.185,.178],[.142,.182],[0,.183]],food,14);
}
function braid(p,r,h,mat,spiral=3){
 const line=[];
 for(let j=0;j<=spiral*12;j++)line.push(around(p,r,j*PI/6,h*j/(spiral*12)));
 cable(line,.013,mat,5);
}
function sticks(p){
 for(let s of [-1,1])beam(add(p,[s*.036,.004,.24]),add(p,[s*.055,.055,-.275]),.012,M.wood,6,'',.023);
}
function petals(p,mat,count=5){
 for(let j=0;j<count;j++){
  const a=TAU*j/count;
  let mid=around(p,.125,a,.038);
  let tip=around(p,.21,a,.092);
  for(let s of [-1,1])quad(p,around(mid,.06,a+s*1.57,-.031),tip,mid,s>0?mat:tone(mat,.87));
 }
 turned(p,[[0,.012],[.055,.025],[.048,.075],[0,.096]],M.seed,8);
}
function peel(p,a){
 const side=(t,s)=>around(p,.12+t*.062,t*4.45+a,.021+.13*t+.067*s+.024*cos(t*5));
 for(let j=0;j<12;j++){
  const t=j/12,u=t+1/12;
  quad(side(t,0),side(t,1),side(u,1),side(u,0),M.tea);
  quad(side(t,1),lift(side(t,1),.032),lift(side(u,1),.032),side(u,1),M.bone);
 }
}
function windBell(p,s=1){
 turned(p,[[.022,0],[.05,-.054,M.gold],[.061,-.094],[.063,-.18],[.091,-.231,M.copper],[.095,-.245],[.079,-.243],[.045,-.148]].map(([x,y,m])=>[x*s,y*s,m]),M.brass,10);
 beam(lift(p,-.15*s),lift(p,-.294*s),.016*s,M.iron);
 tassel(lift(p,-.283*s),.172*s,M.wine);
}
function clothBar(color,folds=false){
 for(const s of [-1,1]){
  turned([s*.42,0,-.227],[[0,0],[.079,0],[.063,.07],[.032,.11],[.026,.96],[0,1.02]],M.wood,8);
 }
 beam([-.516,.927,-.227],[.516,.927,-.227],.035,M.brass,8);
 const n=folds?8:3;
 for(let i=0;i<n;i++){
  let a=-.359+i*.718/n,b=a+.718/n;
  const pt=(x,j)=>[x,.183,folds?.03+(j%2)*.09:.117+.124*cos(j*PI/3)];
  planeDrape([a,.959,-.227],[b,.959,-.227],pt(b,i+1),pt(a,i),i===0||i===n-1?M.ribbon:color,.028,3,.21);
 }
}
function pouch(x,mat){
 const p=[x,0,0];
 turned(p,[[0,0],[.151,0],[.211,.089],[.215,.255],[.105,.384,M.cream],[.104,.431],[.165,.52],[0,.477]],mat,11);
 braid(lift(p,.386),.111,.047,M.gold,2);
 tassel(add(p,[.047,.42,.12]),.271,M.wine);
}
export function changedDisplay(id,center){
 at(center,0,()=>{
  const o=[0,0,0];
  switch(id){
   case 0: {
    plate(o,.44,M.teal);
    disk([0,.52,.039],.426,M.copper,.38);
    for(let i=0;i<7;i++){
     const a=i*PI/4;
     const q=(r,a)=>[r*cos(a),.52+r*sin(a),.057-r*.38*sin(a)];
     tri(q(.127,a),q(.27,a+.172),q(.323,a),M.light);
    }
   } break;
   case 1:
    turned(o,[[0,0],[.32,0],[.39,.11],[.41,.286,M.brass],[.437,.316],[.384,.351],[.289,.127],[0,.116]],M.dark,16);
    turned(o,[[.321,.185],[.158,.212],[0,.235]],M.spice,14);
    for(let s of [-1,1]){
     beam([s*.072,.161,0],[s*.309,.62,.062*s],.086,M.cedar,9,'',.048);
     beam([s*.309,.62,.062*s],[s*.41,.829,.093*s],.053,M.wood,9,'',.074);
    }
    break;
   case 2:
    plate(o,.488,M.reed);
    for(let j=0;j<3;j++)peel(around(o,.185,j*TAU/3,.144),j*2.4);
    break;
   case 3:
    for(let i=-1;i<=1;i++){
     let p=[i*.28,0,i===0?.143:-.076],h=.464+i*.087;
     turned(p,[[0,0],[.124,0],[.126,.053],[.086,.072,M.wine],[.09,h],[.136,h+.02],[.128,h+.072],[.037,h+.072],[.037,0]],M.cedar,10);
     braid(lift(p,.083),.096,h-.094,i===0?M.silk:M.ribbon,5);
    }
    rope([-.2,.13,.01],[.28,.31,-.03],.074,.011,M.wine);
    break;
   case 4:
    for(let j=0;j<3;j++)plate([.054*j,.139*j,.031*j],.428-.013*j,[M.indigo,M.jade,M.bone][j]);
    petals([.108,.358,.062],M.lilac);
    break;
   case 5:
    jar(o,.383,.531,M.clay);
    turned(o,[[.269,.53],[.29,.579,M.brass],[.205,.615],[.054,.642],[.039,.725],[0,.749]],M.cedar,14);
    braid([0,.439,0],.254,.075,M.wine,2);
    break;
   case 6:
    plate(o,.455,M.indigo,M.spice);
    for(let j=-1;j<=1;j++){
     let p=[.208*j,.317,.033*j];
     beam(lift(p,-.094),lift(p,.207),.008,M.wood,4);
     tri(p,add(p,[.157,.02,.063]),lift(p,.181),M.cream);
    }
    break;
   case 7:
    beam([-.397,.106,-.02],[.37,.106,-.02],.106,M.cream,12);
    for(let x of [-.22,.24])beam([x,.106,-.02],[x+.036,.106,-.02],.114,M.wine,10);
    for(let n=0;n<2;n++){
     let q=[n*.32-.21,.098+n*.035,.248];
     rope([q[0],.181,.023],q,.044,.014,M.red);
     turned(q,[[0,-q[1]],[.087,-.052],[.103,.018],[.071,.08],[0,.112]],M.gold,10);
    }
    break;
   case 8:
    jar(o,.451,.62,M.jade);
    turned(o,[[.24,.602],[.16,.609],[0,.608]],M.pool,20);
    spoon([-.115,.604,.057],M.copper);
    for(let j=0;j<3;j++)sprig([-.15,.602,0],j*2,.181,M.fern,.061);
    break;
   case 9:
    clothBar(M.scarf);
    plate([.192,0,.156],.227,M.teal,M.tea);
    break;
   case 10:
    jar(o,.369,.428,M.indigo);
    for(let s of [-1,1])beam([s*.339,0,.215],[s*.339,.773,.215],.035,M.cedar,6);
    for(let j=0;j<10;j++){
     let a=TAU*j/10,b=TAU*(j+1)/10;
     quad(around(o,.4,a,.697),around(o,.399,b,.697),around(o,.076,b,.415),around(o,.076,a,.415),j%2?M.plum:M.ribbon);
    }
    turned(o,[[.264,.594],[.151,.621],[0,.602]],M.dye,14);
    break;
   case 11:
    clothBar(M.silk,true);
    for(let i=-1;i<=1;i++){
     let p=[i*.196,.281+.088*cos(i*3),.237];
     beam([-.24,0,.173],p,.013,M.reed);
     petals(p,i===0?M.lilac:M.saffron);
    }
    break;
   case 12:
    plate([-.1,0,0],.344,M.bone,M.spice);
    sticks([.334,.014,.011]);
    spoon([-.222,.249,0],M.copper);
    break;
   case 13:
    cup([-.109,0,0],M.copper,M.pool);
    turned([.014,.182,.034],[[0,0],[.056,.027],[.043,.061],[0,.08]],M.seed,9);
    spoon([.113,0,.081],M.brass);
    for(let i=0;i<2;i++)sprig([.012,.226,.032],1.4+i*3,.119,M.root,.038);
    break;
   case 14:
    for(let s of [-1,1]){
     let p=[s*.217,0,-.122];
     turned(p,[[0,0],[.161,0],[.181,.153],[.135,.39,M.brass],[.159,.477],[.167,.529],[.12,.529],[0,.379]],M.black,11);
     turned(add(p,[0,0,.218]),[[0,0],[.17,0],[.18,.117],[.077,.196],[0,.196]],M.wood,10);
     for(let i=0;i<4;i++)sprig(lift(p,.447),i*1.57,.265,M.tea,.066);
    }
    break;
   case 15:
    plate(o,.425,M.copper);
    lamp(lift(o,.084),1.57);
    for(let i=0;i<6;i++){
     let angle=TAU*i/6;
     cable([around(o,.29,angle,.132),around(o,.301,angle,.381),around(o,.144,angle,.764)],.019,M.brass);
    }
    break;
   case 16:
    plate(o,.394,M.bone);
    cup(lift(o,.076),M.teal,M.tea);
    for(let j=0;j<6;j++)sprig(around(o,.095,j*1.048,.258),j*1.048,j===3?.354:.137,M.root,.013);
    break;
   case 17:
    jar([-.064,0,0],.258,.38,M.teal);
    for(let j=0;j<8;j++)sprig([-.064,.315,0],j*2.4,.398+.145*cos(j),M.leaf,.083);
    cable([[.028,.314,0],[.136,.57,.05],[.24,.803,.11]],.025,M.wood);
    plate([.24,.786,.11],.112,M.brass);
    petals([-.1,.613,.029],M.lilac);
    break;
   case 18:
    for(let s of [-1,1])beam([s*.456,0,-.156],[s*.456,.946,-.156],.033,M.wood);
    rope([-.456,.909,-.156],[.456,.909,-.156],.128,.019,M.wine);
    for(let j=0;j<6;j++){
     const x=(j-2.5)*.149;
     windBell([x,.781+.128*(x/.456)**2,-.156],j===5?1:.756);
    }
    break;
   case 19:
    turned([-.178,0,-.09],[[0,0],[.173,0],[.236,.459],[.243,.486],[.226,.493],[.15,.063],[0,.063]],M.reed,13);
    braid([-.178,.356,-.09],.237,.097,M.cedar,3);
    for(let j=0;j<7;j++)sprig([-.17,.386,-.09],j*2.4,.268,M.fern,.059);
    cup([.245,0,.154],M.jade,M.tea);
    break;
   case 20:
    for(let s of [-1,1]){
     const outside=x=>[.436*s,.067,x];
     quad([0,.027,-.334],outside(-.334),outside(.334),[0,.027,.334],M.cream);
     beam(outside(-.358),outside(.358),.052,M.cedar,10);
     for(let i=0;i<4;i++)beam([s*.091,.041,-.268+i*.084],[s*.328,.065,-.268+i*.084],.006,M.iron,4);
    }
    for(let i=-1;i<=1;i++)turned([i*.19,.036+.016*Math.abs(i),.178],[[.069,0],[.068,.02],[0,.022]],M.seed,9);
    jar([-.285,.062,.019],.078,.163,M.wine,null,8);
    break;
   case 21:
    pouch(-.218,M.turquoise);pouch(.218,M.wine);
    break;
   case 22: {
    turned(o,[[.375,0],[.35,.033],[.316,.119,M.copper],[.338,.21],[0,.212]],M.indigo,14);
    for(let j=0;j<12;j++){
     const a=j*PI/6,b=a+PI/6;
     tri(around(o,.31,a,.212),around(o,.31,b,.212),around(o,.411,(a+b)/2,j%2?.554:.73),j%2?M.gold:M.brass);
    }
    lamp(lift(o,.214),.825);
   } break;
   case 23:
    for(let s of [-1,1]){
     cup([s*.238,0,-.05],s<0?M.teal:M.bone,s<0?M.spice:M.seed);
     at([s*.218,0,.287],PI/2,()=>sticks(o));
    }
    break;
  }
 });
}
