from stage import *
import struct,statistics,datetime
from PIL import Image
A=WORK/'motion';F=WORK/'fits';O=ROOT/'对照图';G=WORK/'remade';proof=ROOT/'重制/成品/proof'
def read(p):return json.loads(p.read_text('utf-8-sig'))
ver=sha(WORK/'overlay.json');manifest=sha(PLAY/'ready.json')
NAMES='粽叶粽 桂花糕 糖葫芦·冬 糖葫芦·春 油条 烤红薯 锅盔烧饼 绿豆糕 桃花酥 红糖糍粑 芝麻汤圆 红枣核桃 冰糖雪梨 抹茶团子 桂花糖藕'.split()
poses='front side back look greet night clay checker wire'.split()
def safe_space(mb=330):
 ensure_root(480*1024**2);t,_,f=shutil.disk_usage(ROOT);check(t==379547807744 and f>max(.15*t,50*GB)+mb*1024**2,'E 盘空间保护线');print('E margin GiB',round((f-.15*t)/GB,2));assert O.resolve()==O

def chunk(n,b):return n+struct.pack('<I',len(b))+b+b'\0'*(len(b)%2)
def u24(x):return int(x).to_bytes(3,'little')
def animation(n):
 # Assemble the 136 existing engine frames in a WebP container without modifying or re-encoding them.
 path=O/'motion'/(n+'.webp');path.parent.mkdir(exist_ok=True,parents=True);assert path.resolve()==path
 stream=[b'WEBP',chunk(b'VP8X',b'\x02\0\0\0'+u24(639)*2),chunk(b'ANIM',b'\0'*6)]
 for k in range(136):
  raw=(A/f'{n}-{k:03}.webp').read_bytes();assert raw[8:16]==b'WEBPVP8 ' and raw[26:30]==b'\x80\x02\x80\x02'
  stream.append(chunk(b'ANMF',bytes(6)+u24(639)*2+u24(40)+b'\x02'+raw[12:]))
 new=chunk(b'RIFF',b''.join(stream))
 if not path.exists() or sha(path)!=hashlib.sha256(new).hexdigest():path.write_bytes(new)
 with Image.open(path) as im:
  assert im.n_frames==136 and im.size==(640,640)
  for j in [0,43,135]:
   im.seek(j);im.load();assert im.info['duration']==40
   with Image.open(A/f'{n}-{j:03}.webp') as frame:assert frame.convert('RGB').tobytes()==im.convert('RGB').tobytes()

def glb(p):
 with p.open('rb') as fp:
  head=fp.read(20);assert head[:4]==b'glTF';d=json.loads(fp.read(int.from_bytes(head[12:16],'little')))
 return sum(d['accessors'][q['indices']]['count']//3 for mesh in d['meshes'] for q in mesh['primitives']),sum(d['bufferViews'][i['bufferView']]['byteLength'] for i in d.get('images',[]))
def verify_info():
 for p in [A/'version.json',G/'version.json',F/'proof-id.json',F/'lids-id.json']:
  meta=read(p);assert meta.get('source',meta.get('stage'))==ver and meta['manifest']==manifest,p
 for test in ['check','neighbor_test','journey']:assert read(WORK/'logs'/(test+'.json'))['stage']==ver
 assert 'VIEWER PASS styles=15 errors=0' in (WORK/'logs/viewer_test.log').read_text('utf-8')
 for f,h in read(WORK/'overlay.json')['files'].items():assert sha(PATCH/f)==h['new']==sha(PLAY/f)
 assert len(read(PLAY/'ready.json')['files'])==1239
 proofdata=read(F/'measures-proof.json');lids=read(F/'closure.json');act=read(A/'acting.json')
 assert not (proofdata['errors'] or lids['errors'] or act['errors']) and len(proofdata['turns'])==len(lids['results'])==len(act['results'])==15
 print('VERIFIED',ver[:12],manifest[:12]);return proofdata,lids,act

def run_make():
 safe_space();report,lids,act=verify_info();rows=[];stats=[];out=[]
 cameras={folder:{r['image']:r for r in read(WORK/folder/'frames-all.json')} for folder in ['baseline','candidate','remade']}
 for folder,shots in cameras.items():
  assert len(shots)==69
  for shot,r in shots.items():
   assert all(r[k]==cameras['baseline'][shot][k] for k in ['camera','fov','size','pose','time','weather'])
   copy_exact(WORK/folder/shot,O/folder/shot)
 for i,entry in enumerate(act['results']):
  name=NAMES[i];n=entry['id']; prop=read(proof/(n+'.json'));current=PATCH/'voyage/characters'/(n+'.glb');assert prop['result']==sha(current)
  q=prop['proportion'];meas=q['measurements'];ratio=lambda key:100*(1.-meas[key][1]/meas[key][0]);w=ratio('waist');cheek=ratio('cheek')
  base,b_bytes=glb(SOURCE/'play/voyage/characters'/(n+'.glb'));now,n_bytes=glb(current);assert now==prop['triangles_after'];assert b_bytes==n_bytes
  old=cameras['baseline'][n+'-street.jpg'];new=cameras['remade'][n+'-street.jpg'];stats.append([w,cheek,q['hip_lift_mm'],base,now,b_bytes]);
  rows.append(f"| {name} | {w:.1f}% | {cheek:.1f}% | {q['hip_lift_mm']:.1f} | {base:,} → {now:,} | {old['draws']} → {new['draws']} | {old['primitives']:,} → {new['primitives']:,} |")
  out.append(dict(id=n,name=name,phrase=entry['text'],waist=round(w,1),cheek=round(cheek,1),rise=round(q['hip_lift_mm']/10,1),views=[r['view'] for r in cameras['remade'].values() if r['id']==n]))
  for key in poses:copy_exact(F/f'{n}-{key}.jpg',O/'fits'/f'{n}-{key}.jpg')
  animation(n)
  print(name,w,cheek,base,now,flush=True)
 store(O/'实拍索引.json',out)
 turns=report['turns'];vs=lambda key:[s[key] for s in turns];r=lambda x:f'{min(x):.1f}–{max(x):.1f}';st=list(zip(*stats));diffs=[s for case in report['routes'].values() for s in case.get('pixels',[])];assert len(diffs)==8 and not any(any(d['different_pixels_and_max_channel']) for d in diffs)
 md=f'''# 万味山海 · 灯穗港来客

先打开 [01 近看人物](<01 近看人物.lnk>)，人物载入后会主动问候一次。按 **F** 看脸，拖动到侧面观察回望，按 **Q** 或空格再听一段文字问候。**T** 切换跟随镜头与固定朝向。每位角色都有两句原作台词，嘴型按汉字和标点控制，没有配音。

| 入口 | 用法 |
|---|---|
| [01 近看人物](<01 近看人物.lnk>) | 左右键换人，拖动环视，滚轮远近，F 在近景和全身间切换。G 切换素景和港口，N 切灯光或天气。H 隐藏界面，R 复位，Esc 退出。 |
| [02 进入游戏](<02 进入游戏.lnk>) | 走近灯穗港来客，面向人物按 Q 问候。认识糖葫芦后按 V 换装。预览中的主动招手不会写入游戏相识记录。 |
| [03 人物对照](<03 人物对照.html>) | 本机浏览器离线查看 15 套问候、全身三视图、实景对比和制作细节。图像依赖同目录的“对照图”。 |

## 本机运行条件

独立试玩基于 2.2.0。快捷方式依赖本机 Python、同目录 `launch.py`、`验收工具/stage.py`、`验收工具/viewer.gd` 和 D 盘的独立试玩目录。若系统不直接打开快捷方式，双击 [人物近看.cmd](人物近看.cmd) 或 [进入游戏.cmd](进入游戏.cmd)。切勿单独清理这些运行依赖。

- [独立试玩目录](<D:/AI项目工作区/万味山海-人物精修-试玩>) 内 `engine` 含本次使用的 Godot 4.8，`play` 含场景和对应导入资源，`player` 用于独立设置与存档，`qa` 用于验收，`temp` 和 `logs` 供本地运行。
- 本次创作源件见 [成品](重制/成品) 内 `overlay/voyage` 与 `source`。头部源件保留在 [重制/头部](重制/头部)。原工程、原 2.2.0 和原存档未改，未上传、未发布。
- 试玩清单 `{manifest[:12]}`，改动清单 `{ver[:12]}`。核验 1,239 个文件和 15 份导入资源。覆盖件 23 个文件，含 15 个 GLB、两份着色器和六份脚本。正式工程没有切换到这个入口。

## 可以直接观察的变化

- 收身按肩、腰、裤腿、衣袖、脸颊独立处理。以本次重做衣装之后、调整比例之前的同一批顶点为参照，腰部衣装采样宽度减少 **{r(st[0])}%**，脸颊采样宽度减少 **{r(st[1])}%**，骨盆提高 **{r(st[2])} 毫米**。这些数值描述模型局部宽度，并非体重、腰围或整张图的外接宽度。保留锅盔烧饼的肩饰、冬装毛边和裙摆层次。
- 每套模型增加上唇、下唇两个控制关节。嘴角、内唇和牙齿分配不同跟随权重，保留原来的微笑和眨眼。角色先用眼神回应，再转头、侧倾或点头，手上有物的一侧沿用原握持。遇到逗号有停顿。糖葫芦两套共用表演节奏。素景加了根据双脚落点定位的柔和接触阴影，另修正粽叶粽领内一处露肤。
- 每套 136 帧，共 2,040 帧，每秒 25 帧。片段由本机引擎在素景中按固定时间逐帧采样，0.8 秒后开始问候，动作切换时直接采样对应片段。实际游戏还会混合待机与问候。动图仅演示首句，第二句验证了节奏控制与回正。没有真人录音或音素级同步。

## 实测记录

- [动作读数](<D:/AI项目工作区/万味山海-人物精修-试玩/motion/acting.json>) 15 套均测到唇部开合、眉毛、微笑、点头和完整眨眼，末帧新增唇部开合量绝对值最多 {max(x['reset_mm'] for x in act['results']):.6f} 毫米。读数由两个新关节的分离量乘嘴唇中线权重得到，不能当作整张嘴的实际开口。
- [转向与远近](<D:/AI项目工作区/万味山海-人物精修-试玩/fits/measures-proof.json>) 固定待机 0.37 秒，在左右转向和回正采样下，脚部骨骼各三个参考点最大差 {max(vs('foot_delta_mm')):.5f} 毫米，存在道具骨骼时双手相对道具原点的变化最大 {max(vs('hand_prop_delta_mm')):.6f} 毫米。头部方向改变约 {max(vs('head_deg')):.2f}°，胸部约 {max(vs('chest_deg')):.2f}°，回正误差最多 {max(vs('return_error_deg')):.4f}°。仅考查附加转向，没有测量所有动作里每个手指的接触。
- [眼球遮挡](<D:/AI项目工作区/万味山海-人物精修-试玩/fits/closure.json>) 15 套在 768 × 640 诊断画面中，闭眼正面、45°、近侧面指定时刻按实际虹膜遮罩测得的亮点均为 0。仅适用于所测角度、时刻和遮罩。
- 已采纳 **WW参考-62a80922-01** 给出的远近复现。首次加载显式写入细节等级，后续只在进出 8.5 米时切换，保留眼睑同步。15 套双实例和两个接近顺序通过。粽叶粽、桂花糕及糖葫芦两套在 9、12 米各锁定机位与姿势，960 × 960 画面中 180 × 140 的头部区域共 8 对，远处首次加载与靠近再退出均 0 像素差。作为对照，强制沿用旧参数 1，冬装在 9 米和 12 米分别变化 1,636 和 721 像素，单通道最大差 13 和 10。粽叶粽在 12 米无差异，不能推断所有情况都肉眼明显。
- 实景 69 组核对相机、视场角、尺寸、动作名、动作时间、天气。素景 135 张含正侧背、暖光近景、问候、夜色、白模、衣料线框及局部编号棋盘。后两项仅显示所选材质面，未对全身每一处 UV 做自动拉伸判定。
- [验收日志](<D:/AI项目工作区/万味山海-人物精修-试玩/logs>) 中 viewer_test 覆盖 15 套，neighbor_test 覆盖 14 人、15 套及 179 项，check 涵盖场景锚点和航行，journey 303 项涵盖九处登岸与保存恢复。另用独立游戏入口启动 90 帧。未穷尽极端视角、帧间穿插和所有硬件表现。

## 模型与场景开销

模型三角形合计 {sum(st[3]):,} → {sum(st[4]):,}，按 15 套源文件累加，含互斥的两套造型。模型内嵌图像合计 {sum(st[5]):,} 字节，前后相同。后两列为本机 1280 × 720 街景全画面的引擎计数，受场景与可见物影响。采集有限帧，不能拿来宣称帧率提升。

| 人物 | 腰部收窄 | 脸颊收窄 | 提髋 mm | 模型三角形 原版 → 本次 | 街景绘制调用 原版 → 本次 | 街景图元 原版 → 本次 |
|---|---:|---:|---:|---:|---:|---:|
'''+ '\n'.join(rows)+'''

## 制作与复核

在本机打开即可体验，无需重新制作。只读核对可以在 `验收工具` 下执行 `python -B -X utf8 stage.py verify`，启动检查可执行 `python -B -X utf8 ../launch.py check`。

工作源位于 `重制/成品/source`。`tailor.py` 与 `jewellery.py` 管理服装和立体纹饰，`contact.py` 用 32 条短射线为各点估计邻近遮蔽。`refit.py` 读取 D 盘 `drape` 中有校验码的制衣中间件，重建骨架、逆绑定和位移曲线，再调用 `speech.py` 更新嘴唇权重。`assemble.py` 只用于早期转换，已限制为保留现存手调文件。当前运行件以 `overlay/voyage` 里的模型和脚本为准。制作工具还依赖本机 NumPy、Open3D 等库。

复验会写入专项验收区。修改模型源件后才需要 `cycle.py sync` 在独立试玩同步并核验。`atelier.py viewer proof lids` 检查预览和眼睑，`performance.py` 从引擎采集动作，`cycle.py neighbor_test check frames=remade,all journey` 检查实景与游戏。避免以新图替换旧版对照来源。

## 参考与采用范围

- [Animation Mentor 的视线与眨眼示范](https://www.animationmentor.com/blog/tutorial-animate-blinks-eye-movement/) 和 [面部动画讲解](https://www.animationmentor.com/blog/facial-animation-101/) 用于安排眼神先行、眉眼与点头错开，嘴角和上下唇独立控制。
- [Godot 骨骼修改器](https://docs.godotengine.org/en/stable/classes/class_skeletonmodifier3d.html) 用于原动画之后的身体和面部附加动作。[Godot 空间着色器](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html) 用于核对受光累计和光源参数。
- [Khronos 蒙皮说明](https://github.khronos.org/glTF-Tutorials/gltfTutorial/gltfTutorial_020_Skins.html) 用于核对逆绑定矩阵。[MToon](https://vrm.dev/en/univrm/shaders/shader_mtoon/) 用于参考分层明暗处理，游戏采用自有着色器。[Open3D 射线接口](https://www.open3d.org/docs/latest/python_api/open3d.t.geometry.RaycastingScene.html) 用于局部接触遮蔽。
'''
 (ROOT/'使用说明.md').write_text(md,'utf-8');print(md[md.index('## 可以'):md.index('## 制作')][:1700]);print('range',r(st[0]),r(st[1]),r(st[2]))
if __name__=='__main__':run_make()
