# 从炊烟埠出发

本区是《万味山海》千灶地海的独立地下场景。入口是 `project/project.godot` 的 `res://demo/24_walk.tscn`。可拆走的模块为 `res://districts/glass_deep/24_fanwood/module.tscn`。两者均从冷启动建景，无需相邻工程、联网、登录或先完成其他章节。

## 试玩一次

1. 新旅程面北。循白幡前行约 9 米，向右看岩坎上的白穗，按 E 收两把。留在原处再按不会多给。随时可回身去入口南面双灯之间存退。
2. 经收露坪、叠风崖上抬叶台。看旗尾和扬起的白絮，顺风按住空格，松开落下。也可全程走路。风桥上往西能见泉轮，桥下从落穗滩绕落羽岬同样可进坊。
3. 泉轮坊内靠近磨斗按 E，扣一把穗。看粉丘随磨盘升高。累计实际转满两圈得一碗粉，门梁报信。转去南侧竹汽灶按 E，揭笼前等 3.8 秒，出一对扇耳饼。
4. 经过晒谷脊回到炊烟埠，走到出生点西边的长桌，按 E 留一只饼。凳上的叶封换成了热食，桌边会亮灯。怀里仍有一只。双灯之间按 E 存退，成功后按回车继续或 Esc 退出。重新启动可核对炉火、留席、行囊和路上留下的东西。

### 让同一条路有不同走法

| 路线 | 依次经过的地标，均从炊烟埠出发并接回 |
| --- | --- |
| 留席 | 收露坪、叠风崖、抬叶台、落羽岬、泉轮坊、竹汽灶、晒谷脊 |
| 溪谷 | 晒谷脊、听水窝、桥下落穗滩、落羽岬、泉轮坊、竹汽灶、晒谷脊 |
| 北林 | 收露坪、叠风崖、抬叶台、落羽岬、泉轮坊、蜂蜡铺、凤尾盘、雪穗堰、落穗滩、听水窝、晒谷脊 |
| 南林 | 收露坪、叠风崖、叶背驿、九弯瀑、流萤盆、旧绳滩 |

西行沿蜂蜡铺、鸣砂槽、舂米窟往石瓢隘。东行经九弯瀑、青笛井往青笛隘。北行从雪穗堰经辫根谷、咸雾间往霜弦隘。南行从旧绳滩经燕回峡、蘑菇渡往落潮隘。各口本侧 10 米设界帘，碰到索柱会提前停住。按 E 回望，循岔口指引折返。通口的开闭只归宿主管理。

### 操作

| 设备 | 动作 |
| --- | --- |
| 键鼠 | WASD 行走，Shift 快跑，右键拖动或方向键转镜头，滚轮调距离，空格借风，E 互动。G 依次切换送穗、回家、北林、南林和收签。F5 中途记下最近稳妥的落脚处。N 切明暗，L 改画质，M 静音，H 收起键位。 |
| 手柄 | 左右杆分别移动、观察。左肩快跑，右肩借风。A 互动，X 路签，Y 手存，B 取消持有的操作，存退后 A 或开始键继续。 |
| 触屏 | 左侧拖动，右侧空处转镜头。按屏上按钮快跑、借风、交互或换签。手指可分开抬起。存退后触碰继续。 |

可见试玩只在可写副本的 `project/.24_isolated/guest/` 交替保存两页。F5 不保存空中身位，已投的穗与炉时保留。缺页开新旅程，坏页回退到最近可验页。无窗口验证只用新建的 `.scratch/slots/verify24_*` 或无槽模式。正式存档由宿主接管。不要将试玩档、验证槽、编辑器缓存或个人路径随工程传递。

## 模块边界

`glass_deep` 的岛内坐标以米计，+Y 上、+X 东、−Z 北。yaw、pitch 和转子积分为弧度，屋架摆角从度转换。X 为 `[2048,6144)`，Y 为 `[-680,-96)`，Z 为 `[-2048,2048)`。投影范围 16.777216 平方公里，仅代表归属。256 米寻址按 `floor((x+16384)/256)` 及对应 z 计算，索引 `[72,56,87,71]`。根为单位变换。只有宿主可施加一次 `Vector3(28672,-0.15,8192)`。`Spawn` 为 `(4096,-228,0)`，`Return` 为 `(4096,-228,8)`。

| 接口 | 契约 |
| --- | --- |
| `set_focus(p)`、`set_night(amount)`、`set_low_detail(enabled)` | 岛内焦点、0 至 1 明暗、近景减量。可用 `attach_actor(existing)` 观察宿主已有身位，不取得角色所有权。 |
| `floor_height(p)`、`blocked(p)` | 从脚下层选面。缺面返回负无穷且受阻。使用实际脚部 Y，避免跨层吸附。 |
| `anchors()`、`set_gate_open(id, enabled)` | 返回 53 项位置和种类。四个 D 编号例外，其余业务标识以 `24_fanwood/` 开头。缺省关闭。宿主确认相连后显式开启，无邻区加载代码。 |
| `snapshot()`、`restore(state)` | 模块只交还本区字典，由宿主保管，原位恢复工序和安全点。出错见 `last_report`。 |

模块不含主相机、全局输入、世界环境和角色。演示使用原有无网格身位胶囊。外部演员的外形、骨骼、动画、持物和接触由总装统一验收。区内物理层 1 为落脚面、2 为实物与岩拱、4 为界帘。区内音量组 `environment`、`action`、`music` 只调自身节点，未写全局总线。

## 独立复验

先在固定版根用 PowerShell 7 只读复算。`24_volumes.json` 的四卷依次对应项目、源件、许可、证据。各卷按索引相对路径顺序逐件读取，按 `offset`、`bytes` 切回原件。回读日志与索引本身由 `ready.json` 单列校验，不产生循环摘要。四个目录即为分卷，无须解压。缺卷、错位或摘要不符时停止合入，从同一固定版本补回原件，不与其他版本混用。

```powershell
& ./sources/24_verify_delivery.ps1 -SelfTest
& ./sources/24_route_audit.ps1 -SelfTest
```

后续命令仅在获准的可写验收副本运行。按相对路径保留四个目录，固定版根的 `ready.json` 留在原处。用同一版本的本地隔离引擎替换 `godot`。项目采用 Godot 4.8 Compatibility、Jolt、60 Hz。未在 4.7.2 回测。第二行可独立无窗口执行。首行重导入、第三行可见试玩只交总控排期。

```powershell
godot --headless --path project --import
godot --headless --path project --script res://tests/verify.gd
godot --path project --rendering-driver opengl3 -- --guest
```

在本组制作根，已有的便携引擎位于 `.scratch/engine/`。外部复跑时给 `-Godot` 指定已有的同版本 `Godot_v4.8-stable_win64_console.exe`，同目录须有配套引擎和便携标志 `_sc_`。工具本身不随交件。以下为串行专项。可用 `-Stage All` 顺序执行，不重复短线。去掉 `-Record` 不刷新证据。`CaptureParse` 只检查脚本。`Supper` 只走留席环。

```powershell
& ./sources/24_check.ps1 -Stage Smoke
& ./sources/24_check.ps1 -Stage Entry
& ./sources/24_check.ps1 -Stage Supper
& ./sources/24_check.ps1 -Stage All
```

| 选择项 | 验证范围 |
| --- | --- |
| `Geometry`、`Surface`、`Seams` | 只测曲线、网格、实际碰撞、九接口、半开区间、五地坪七轮廓、止步与开启。北口的 1 毫米错缝只注入可见顶点读数副本。 |
| `Walk` | 从默认场景向视口送键鼠，连续往返四口，逐步查脚下层、碰撞与实际位移。每条无向路的每个折线小段按半米完整格去重。静态采样、无效步、未跨完端点、余数和其他回路均不并入。 |
| `Loops` | 从新槽逐步走四环、七段余路，进屋出屋、触发手迹、完成制饼留席。只在存退后销毁重载。 |
| `Drafts`、`Save` | 各风口独立工况，分层和空中重进、磨蒸中断、页损坏、缺字段与行囊守恒。指定起点的工况不计路程。 |
| `Inputs`、`Sound` | 视口输入模拟，失焦及设备切换。音源样本、循环与事件由 Dummy 驱动验证。未测真机触摸和实际外放。 |
| `Sight`、`Clearance`、`Art`、`Sources` | 机位与视线、树冠遮挡候选、近远实例、岩面净空、交互方位、原件回读。耗时统计仅覆盖所列 CPU 代码。 |

原生无窗口路测可直接使用下列命令。现场复跑的输出若需离线核算，使用 `24_route_audit.ps1 -Text` 传入完整实走标准输出和真实退出行。直接使用 `-SelfTest` 默认复算随版日志。

```powershell
godot --headless --path project --fixed-fps 12 --script res://tests/24_walk.gd -- --24-gentle
godot --headless --path project --fixed-fps 12 --script res://tests/24_loops.gd -- --24-gentle
godot --headless --path project --script res://tests/24_sound_test.gd -- --24-audio-probe
```

### 总控排期后的画面与原件检查

```powershell
godot --path project --rendering-driver opengl3 --script res://tests/24_capture.gd -- --24-master-capture
```

上述脚本在图形验收副本运行，拒绝无窗口和固定版根。按入口、九骨、风磨、白穗、桥上逆光、桥下回望、树冠、磨坊转角、接粉、开笼、归席、流萤十二机位，逐个比对日夜和高低四种条件。脚本使用可重复工序布场，所设足点不计入实走。结果仅写验收副本 `.scratch/frames/`，每个机位预热 12 帧，采样 24 帧，加 `--24-long` 为 360 帧。CSV 含 PNG 摘要与显示帧间隔中位数和 P95，包含显示同步。另查长时 GPU 负荷、显存、真实人物眼神、肤色、持物、脚下接触、遮脸与手机画面。无角色时这些项目保持待验。

编辑使用 `sources/24_workshop.blend`。工房的局部 `(x,y,z)` 转 Blender 为 `(x,-z,y)`，米制、Z 向上。`24_pigment` 为 sRGB 输入的点颜色，`24_texture` 为纹理坐标，`24_kind_wind` 为材质族和风权重。程序重建只在空白工房副本中操作。先执行 `python -B sources/24_forms.py` 生成 `.scratch/24_parts.bin`，再执行 `godot --headless --path project --script res://tests/24_pack.gd` 重新装库。需重建 Blender 母件时用 `blender --background --factory-startup --python sources/24_forms.py -- --24-blend`，会改写副本内同名文件。不得在固定版或有人工改动的原件上执行。重建后复核本机目录隐私和原生重开情况。

回退时先停止验收副本，保留已有隔离页与源件。只在新副本按同一固定版清单恢复，先验摘要再启动。宿主可移除本区节点和自己创建的挂接，不涉及迁移、地表或原存档。旧阶段局部反向补丁只适用于当时的脚本摘要，不能回套本版。
