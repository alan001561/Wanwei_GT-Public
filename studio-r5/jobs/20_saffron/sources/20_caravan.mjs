// 七段岩脉的沿途手艺。所有方向取各段行进切线，台基向下埋入岩层，路心及冻结接应段留空。
import {M,PI,TAU,cos,sin,abs,around,lift,add,mix,mul,at,group,detail,feature,tone,tri,quad,box,turned,beam,cable,rope,sag,planeDrape,city,tr} from './20_form.mjs';
import {lamp,plate,jar,sprig,tassel,clothLine} from './20_stalls.mjs';

// 单独固定各站序号，不随空间分组、采样密度或低配档变化。
const posts=[
 ['west_wind',.49,1,'偏风簧','九支长管都偏向城里。听见最低一声，晾花人就会把筛搬下露台。'],
 ['west_gate',.29,-1,'石秤关','茶钱在左，盐袋在右。杆上多出那道刻痕，是当年免去的一碗路粮。'],
 ['west_gate',.74,1,'旧帆驿','磨薄的船帆改成挡风篷。掌灯人把旧缆绳编成了留宿的结。'],
 ['south_spring',.43,-1,'接露瓮','雨没落到城里，水却从岩缝来。引水人给每只瓮留了一个溢口。'],
 ['south_cut',.53,-1,'紫根帘','染料顺着毛线一点点爬上去。把最深的一缕捎回去，便知道哪缸还缺火候。'],
 ['south_gate',.47,1,'盐馍灶','这里总有一只没撒盐的馍。常走盐坡的人说，路上已经尝够咸了。'],
 ['east_bend',.15,-1,'羽篮','落进篓里的细绒被编成小翅膀，挂在风口给第一次出山的孩子壮胆。'],
 ['east_bend',.39,1,'回声螺','铜匠把数过的回声绕进螺管。离开时，最后一声还跟着脚步走。'],
 ['east_bend',.64,-1,'漏光花龛','窄缝只照到这一小窝花。驿卒每天转动一只花盆，让背光的也开一次。'],
 ['east_bend',.85,1,'过岭听瓮','大瓮装回音，小瓮盛凉茶。敲三下瓮沿，对面过岭的人便知这里有水。'],
 ['salt_cut',.31,-1,'矾花绞架','一只空桶也要慢放。井壁上新结出的矾花，碰散了要等一整个雨季。'],
 ['salt_cut',.72,1,'红驮鞍','鞍下垫的厚布，曾是第一户染工的门帘。破处还留着一朵歪歪的金蕊。']
];
const meetings={
 gale:['风铃洞',['','望风廊  ·  岩城','红矾古道  ·  盐莲台','岩鳞关']],
 whorl:['蜗泉',['染泉坡  ·  岩城','回声天窗  ·  东门','沉水峡  ·  盐莲台','']],
 salt:['盐莲台',['沉水峡  ·  蜗泉','','盐花关','红矾古道  ·  风铃洞']]
};

function knot(p,size=1,mat=M.wine){
 const a=(x,y,z=0)=>add(p,mul([x,y,z],size));
 for(const s of [-1,1]){
  cable([a(0,.12),a(.137*s,0),a(0,-.142),a(-.083*s,-.056,.024),a(0,.072,.019)],.017*size,mat,5);
  tassel(a(.043*s,-.061),.361*size,mat);
 }
}
function saltBloom(p,scale){
 at(p,0,()=>{
  for(let k=0;k<3;k++)for(let i=0;i<9;i++){
   const a=i*TAU/9+k*.31,r=(1.38-.43*k)*scale,h=(.76+.44*k+.243*sin(i*2.9))*scale;
   let start=around([0,0,0],.106*scale,a);
   let tip=around(start,r,a,h);
   let ridge=around(start,r*.58,a,h*.79);
   for(let s of [-1,1]){
    let b=around(start,r*.7,a+.32*s,h*.48),base=around(start,r*.34,a+.354*s,h*.13);
    let ink=k===2?M.light:i%2===0?M.salt:M.bone;
    tri(start,ridge,base,tone(ink,.82));
    tri(base,ridge,b,tone(ink,s>0?.91:1.04));
    tri(b,ridge,tip,ink);
    tri(base,b,tip,tone(ink,.74));
    tri(start,base,tip,tone(ink,.59));
   }
  }
 });
}
function pipes(p,s){
 for(let i=-4;i<=4;i++){
  let h=(1.97-abs(i)*.257+.106*cos(i*4.34))*s;
  at(add(p,[i*.243*s,0,.04*s*cos(i)]),0,()=>{
   const profile=[[.087,0],[.116,.057,M.brass],[.079,.114],[.067,h/s-.23,M.brass],[.079,h/s-.182,M.copper],[.107,h/s-.055,M.gold],[.118,h/s],[.089,h/s],[.065,h/s-.091,M.black],[0,h/s-.113]];
   turned([0,0,0],profile.map(([r,y,c])=>[r*s,y*s,c]),i%2?M.copper:M.teal,9);
   beam([0,h-.302*s,.071*s],[0,h-.302*s,.078*s],.047*s,M.black,7);
  });
 }
 beam(add(p,[-1.15*s,.331*s,.127*s]),add(p,[1.15*s,.331*s,.127*s]),.053*s,M.cedar);
 for(let j of [-3,0,3])knot(add(p,[.243*j*s,.335*s,.137*s]),.77*s);
}
function spill(p,s){
 for(let k=0;k<3;k++){
  const y=k*.563*s,z=-k*.491*s;
  const q=add(p,[0,y,z]);
  turned(q,[[.757*s,-y],[.786*s,.466*s,M.teal],[.817*s,.533*s,M.jade],[.744*s,.593*s],[.711*s,.511*s],[0,.51*s]],M.road,15);
  turned(q,[[.752*s,.55*s],[.63*s,.548*s],[0,.55*s]],M.pool,15);
  if(k>0)for(let j=-3;j<3;j++){
   const f=(i,h,off)=>add(q,[i*.096*s,h*s,off*s]);
   for(let [u,v,w,d] of [[.546,.63,.61,.768],[.61,.768,.529,.891],[.529,.891,-.02,1.059]]){
    quad(f(j,u,v),f(j+1,u,v),f(j+1,w,d),f(j,w,d),j%2===0?M.pool:tone(M.pool,1.26));
   }
  }
 }
 for(let side of [-1,1])for(let i=0;i<7;i++){
  sprig(add(p,[.751*side*s,.08*s,-.139*i*s]),i*2.34,(.79+.21*sin(i*1.71))*s,i%2?M.root:M.fern,.082*s);
 }
}
function winch(scale){
 const s=scale;
 for(let side of [-1,1]){
  beam([.88*s*side,0,0],[.69*s*side,1.56*s,0],.076*s,M.cedar);
  beam([.9*s*side,0,.396*s],[.71*s*side,1.39*s,0],.062*s,M.wood);
 }
 beam([-1.21*s,1.377*s,0],[.98*s,1.377*s,0],.089*s,M.brass,9);
 for(let i=0;i<8;i++)beam([(i-4)*.067*s,1.377*s,0],[(i-3.05)*.067*s,1.377*s,0],.151*s,i%2?M.reed:M.cedar,10);
 beam([-1.11*s,1.38*s,0],[-1.11*s,1.13*s,.348*s],.057*s,M.iron);
 beam([-1.11*s,1.13*s,.348*s],[-1.38*s,1.13*s,.348*s],.059*s,M.wood);
 beam([0,1.388*s,.143*s],[0,.953*s,.143*s],.023*s,M.reed);
 let p=[0,.248*s,.143*s];
 for(let j of [-1,1])beam([0,.953*s,.143*s],[j*.274*s,.686*s,.145*s],.019*s,M.reed);
 turned(p,[[.223*s,0],[.237*s,.091*s,M.iron],[.259*s,.127*s],[.286*s,.398*s,M.iron],[.291*s,.47*s],[.238*s,.472*s],[0,.11*s]],M.wood,12);
 saltBloom(lift(p,.354*s),.234*s);
}
function dishScale(){
 turned([0,0,0],[[.201,0],[.194,.114,M.copper],[.053,.175],[.045,1.33,M.gold],[.113,1.49],[0,1.646]],M.cedar,9);
 beam([-1.116,1.23,0],[1.116,1.519,0],.041,M.cedar,9);
 for(let i=-6;i<=6;i++){
  let x=i*.118;beam([x-.011,1.375+x*.129,0],[x+.011,1.375+x*.129,0],.046,M.gold,9);
 }
 for(let x of [-.821,.821]){
  let p=[x,.446+x*.129,0],q=[x,1.375+x*.129,0];
  for(let j=0;j<3;j++)beam(q,around(p,.306,j*TAU/3,.147),.011,M.brass,5);
  plate(p,.341,M.copper);
  if(x<0)for(let j=0;j<6;j++){
   let a=around(p,.13,j*2.4,.099+j*.009);
   beam(a,lift(a,.023),.091,M.gold,10);
  }else saltBloom(lift(p,.062),.18);
 }
}
function hood(s,c){
 for(let a of [-1,1]){
  let p=[1.11*s*a,0,-.211*s];
  beam(p,lift(p,1.77*s),.061*s,M.cedar);
  knot(lift(p,1.687*s),s,c);
 }
 beam([-1.322*s,1.721*s,-.211*s],[1.322*s,1.721*s,-.211*s],.046*s,M.wood);
 for(let i=-2;i<2;i++){
  let A=[.534*s*i,1.75*s,-.211*s],B=add(A,[.527*s,0,0]);
  let v=[0,-.724*s,.282*s];
  planeDrape(A,B,add(B,v),add(A,v),i%2?c:M.ribbon,.061*s,5,.72);
 }
}
function wing(p,s){
 for(let j=0;j<7;j++)for(let side of [-1,1]){
  const tail=add(p,[side*.039*s,j*.023*s,j*.018*s]);
  const tip=add(tail,[side*(.71+.154*cos(j*.7))*s,(.09+.132*j)*s,-.013*j*s]);
  const ridge=lift(mix(tail,tip,.64),.172*s);
  for(let k of [-1,1]){
   const edge=add(ridge,[-.062*side*s,.063*k*s,.082*k*s]);
   quad(tail,edge,tip,ridge,j%2===1?M.ribbon:k===1?M.saffron:M.bone);
  }
 }
}
function stillLife(i){
 switch(i){
  case 0:pipes([0,0,-.16],1.11);break;
  case 1:dishScale();break;
  case 2:
   hood(1.12,M.silk);
   for(let k=0;k<4;k++)beam([-.71,.126+k*.228,-.15],[.71,.126+k*.228,-.15],.125,k%2?M.saffron:M.cream,9);
   for(let x of [-.58,.57])cable([[x,0,.081],[x,.957,.081],[x,.957,-.29],[x,0,-.29]],.022,M.wood);
   break;
  case 3:
   spill([0,0,.398],.679);
   for(let s of [-1,1])jar([s*.912,0,.013],.29,.813,M.teal,M.pool);
   break;
  case 4:
   hood(1.24,M.scarf);
   for(let j=-2;j<=2;j++){
    let p=[j*.452,0,.133];
    jar(p,.222,.51,M.indigo,M.dye);
    cable([lift(p,.52),[j*.43,1.15,.133],[j*.49,2.16,-.2]],.027,j%2?M.wine:M.plum);
   }
   break;
  case 5:
   turned([0,0,0],[[.575,0],[.618,.136,M.iron],[.531,.21],[.46,.558,M.copper],[.487,.606],[.36,.606],[0,.24]],M.rouge,15);
   plate([0,.589,0],.612,M.iron);
   for(let j=0;j<7;j++){
    const p=around([0,.739,0],j===6?0:.359,TAU*j/6);
    turned(p,[[0,0],[.174,.03],[.181,.088],[.118,.174],[0,.201]],j===6?M.bone:M.seed,9);
    for(let k=0;k<4;k++)beam(around(p,.091,k*2.4,.175),around(p,.13,k*2.4,.16),.014,M.bone,5);
   }
   for(let s of [-1,1])jar([s*.917,0,.11],.228,.522,M.clay,M.red);
   break;
  case 6:
   for(let k=0;k<4;k++)turned([0,.105*k,0],[[0,0],[.32,.049],[.55,.17],[.54,.21],[.416,.184],[0,.061]],k%2?M.cedar:M.reed,14);
   wing([0,.427,0],1.42);
   break;
  case 7: {
   let pts=[];
   for(let k=0;k<64;k++){
    let a=k*PI/14,r=.079+.012*k;
    pts.push([r*cos(a),.796+r*sin(a),.093*cos(a*.5)]);
   }
   for(let k=1;k<pts.length;k++)beam(pts[k-1],pts[k],.031+.00093*k,k%5===0?M.gold:M.copper,8);
   for(let j of [-1,1])beam([j*.333,0,0],[j*.238,.64,0],.056,M.teal,9);
   beam([0,.799,0],[0,.838,.252],.16,M.brass,11,'',.27);
   beam([0,.844,.261],[0,.838,.255],.232,M.iron,11);
  }break;
  case 8:
   for(let j=-2;j<=2;j++){
    let p=[j*.51,0,j%2*.128];
    jar(p,.241,.353,M.jade);
    for(let k=0;k<6;k++)sprig(lift(p,.314),k*1.05,.357,k%2?M.root:M.fern,.042);
    let b=lift(p,.568+.193*cos(j*2.41));
    beam(lift(p,.317),b,.016,M.root);
    for(let k=0;k<5;k++)sprig(b,k*1.257,.297,k%2?M.crocus:M.lilac,.093);
    for(let k=0;k<3;k++)beam(b,around(b,.077,k*2.093,.278),.019,M.stigma,5);
   }
   break;
  case 9:
   for(let j=-1;j<=1;j++){
    const q=[j*.784,0,.114*abs(j)];
    jar(q,.443-.11*abs(j),[1.02,1.672,.581][j+1],[M.indigo,M.teal,M.clay][j+1],j===1?M.tea:null);
   }
   break;
  case 10:winch(.956);break;
  case 11:
   for(let s of [-1,1]){
    turned([s*.638,0,0],[[.363,0],[.414,.12],[.416,.719,M.reed],[.38,.772],[.27,.748],[0,.462]],M.wood,11);
    saltBloom([s*.638,.691,.082],.284);
    beam([s*.664,.514,0],[s*.427,1.622,0],.066,M.cedar);
   }
   beam([-.511,1.59,0],[.511,1.59,0],.073,M.wood);
   planeDrape([-.361,1.658,.027],[.361,1.658,.027],[.373,.481,.363],[-.373,.481,.363],M.silk,.154,8,.56);
   knot([0,1.19,.328],1.12,M.gold);
   break;
 }
}
function overlook(s,yaw,id,theme){
 // 经过会口前后从远处能看见挂幔和上方矿脉。三类洞道有不同的垂向轮廓。
 at(s.p,yaw,()=>{
  const w=s.w,high=Math.min(12.4,s.rise*.42);
  if(theme===0){
   for(let j=-3;j<=3;j++){
    const a=j*.169*w,u=[a,high+1.28*cos(j),-.52];
    const top=add(u,[.147,s.rise-high-.17,.11]);
    beam(top,u,.021,M.iron,5);
    if(id===6||id===8)wing(lift(u,-.563),1.34);
    else{
     lamp(lift(u,-1.02),1.91);
     knot(lift(u,-1.09),2.5,j%2?M.wine:M.turquoise);
    }
   }
   for(let j of [-1,1]){
    let a=[j*.94*w,high,-.31],b=[j*.16*w,high+1.722,-.31];
    beam(a,b,.082,M.wood);
    clothLine(a,b,.34,7,id);
   }
  }else if(theme===1){
   for(let j=-6;j<=6;j++){
    const x=j*w*.139;
    const a=[x,s.rise*.916,-1.27],b=[x+.67*cos(j),high-.59*abs(j),.266*sin(j)];
    cable([a,add(mix(a,b,.52),[.31,-.112,.32]),b],.052,M.root);
    for(let k=1;k<=6;k++)sprig(mix(a,b,k/6),j+k*2.4,.874,k%2?M.fern:M.leaf,.137);
    if(j%3===0)lamp(lift(b,-.77),1.29);
   }
  }else{
   for(let j of [-1,1]){
    let a=[j*.791*w,high,0],b=[j*.852*w,0,0];
    beam(b,a,.356,M.cedar,8);
    beam(lift(a,-3.441),[j*.36*w,high,.156],.215,M.wood);
    saltBloom(lift(b,-.213),1.57);
   }
   beam([-.918*w,high,0],[.918*w,high,0],.318,M.black,8);
   for(let j=-3;j<=3;j++){
    let p=[j*w*.206,high+.156,.044];
    saltBloom(p,.853+.217*cos(j*2));
    knot(lift(p,-.17),2.97,M.wine);
   }
  }
 });
}
export function stops(tag,theme,sections,dist){
 for(let id=0;id<posts.length;id++){
  const [name,ratio,side,title,body]=posts[id];
  if(name!==tag)continue;
  let near=Infinity,where=-1;
  for(let j=4;j<sections.length-4;j++){
   const s=sections[j],gap=abs(dist[j]-ratio*dist.at(-1));
   if(s.w<8.91||s.rise<17.7||s.t<.99||gap>near)continue;
   near=gap;where=j;
  }
  if(where<0)throw Error('没有适合路旁小站的内段 '+name);
  const a=sections[where],angle=Math.atan2(a.axis[2],a.axis[0]);
  const location=a.base(4.09*side);
  group(`post_${id}`,0,'',()=>{
   overlook(a,angle,id,theme);
   at(location,angle+side*PI/2,()=>{
    // 石阶下沿埋入坡面，朝里伸出一条宽 1.3 米的木案。主要进退线和水渠均不占用。
    turned([0,0,-.114],[[1.39,-.28],[1.417,.063,M.rouge],[1.322,.146],[1.286,.514,M.pale],[1.42,.682],[0,.682]],M.road,12,'hard');
    box([0,.737,-.061],[3.073,.111,1.314],M.cedar,'hard');
    box([0,.725,.627],[2.971,.051,.062],M.copper);
    for(let s of [-1,1]){
     const p=[s*1.49,0,-.859];
     turned(p,[[.112,-.232],[.119,.339,M.brass],[.061,.512],[.06,3.724,M.brass],[.112,3.841],[0,4.184]],M.wood,8,'hard');
     beam([s*1.496,3.682,-.846],[s*1.63,3.682,.412],.063,M.wood);
     lamp([s*1.631,3.016,.412],1.12);
    }
    box([0,3.364,-.692],[3.168,.793,.199],M.black);
    for(let k of [-1,1])box([0,3.364+k*.342,-.578],[3.112,.054,.027],M.brass);
    planeDrape([-1.772,3.948,-.98],[1.772,3.948,-.98],[1.773,3.72,.539],[-1.773,3.72,.539],theme===1?M.scarf:theme===2?M.silk:M.saffron,.159,9,.514);
    group(`art_${id}`,1,'',()=>at([0,.793,-.088],0,()=>stillLife(id)));
    group(`stamp_${id}`,1,`stamp_${id}`,()=>{
     beam([1.28,3.158,-.565],[1.28,2.946,-.459],.019,M.brass,6);
     lamp([1.28,2.145,-.457],1.341);
     knot([1.28,2.149,-.457],1.187,M.wine);
     for(let j=-3;j<4;j++)beam([j*.299,.701,.642],[j*.299,.708,.681],.057,M.light,6);
    });
    feature(`post_${id}`,'post',title,[0,1.635,.053],[0,0,2.005],body,{road:tag,step:where,post:id,sign:tr([0,3.35,-.557]),face:angle+side*PI/2});
   });
  });
 }
}

export function meeting(name,j,isOpen){
 const [title,signs]=meetings[name],cloth=name==='gale'?M.wine:name==='whorl'?M.turquoise:M.sun;
 const label=(text,p,yaw,width)=>{
  city.wayfinding.push({id:`20_saffron_sign_${name}_${j}_${city.wayfinding.length}`,title:text,sign:tr(p),face:j*PI/2+yaw,width});
 };
 if(isOpen){
  const h=7.656;
  for(let x of [-3.38,3.38]){
   beam([x,10.962,-11.149],[x,h,-11.149],.043,M.brass);
   knot([x,h-.016,-10.911],1.46,cloth);
  }
  box([0,h,-11.148],[7.163,1.113,.297],M.black);
  for(let s of [-1,1])box([0,h+s*.478,-11.144],[7.311,.083,.353],M.brass);
  label(signs[j],[0,h,-10.986],0,.0094);
  label(title,[0,h,-11.317],PI,.011);
  for(let k=0;k<3;k++){
   let z=-6.12-k*1.416;
   for(let x of [-1,1])quad([0,.018,z-.566],[x*.947,.018,z],[x*.947,.018,z+.187],[0,.018,z-.379],k===1?M.gold:cloth);
  }
  return;
 }
 const p=[0,0,-8.846];
 turned(p,[[3.023,0],[3.017,.407,M.brass],[2.75,.517],[2.742,.773,M.pale],[2.91,.898],[0,.898]],M.rouge,16,'hard');
 if(name==='gale')pipes(lift(p,.898),3.234);
 if(name==='whorl')spill([0,.898,-8.032],2.904);
 if(name==='salt'){
  saltBloom(lift(p,.898),2.36);
  for(let i=0;i<8;i++)saltBloom(around(p,2.43,i*PI/4,.898),.643);
 }
 for(let x of [-4.35,4.35]){
  let q=[x,0,-9.89];
  turned(q,[[.612,0],[.54,.741,M.brass],[.221,.861],[.212,10.481,M.copper],[.438,10.772],[0,11.51]],M.stone,9,'hard');
  planeDrape([x-.718,9.896,-9.573],[x+.718,9.896,-9.573],[x+.518,2.11,-9.043],[x-.518,2.11,-9.043],cloth,.257,8,.71);
 }
 box([0,9.698,-9.84],[8.805,1.574,.47],M.black);
 label(title,[0,9.71,-9.583],0,.017);
 for(let side of [-1,1])beam([-4.561,9.698+.745*side,-9.568],[4.561,9.698+.745*side,-9.568],.087,M.brass,7);
}
