# 镜花食府 · 从石埠出门

GT-D1.1-N · `44_mirrorcourt` · 44.1.0

清早在荷池等人。沿水找莲房，靠近后按 E。跟着弯桥往北，先在窗外按 Q 看一眼，收起借景后推开花窗。进藕香穿堂，绕到屏后再往外看。到糕模旁按 E 调莲心糕，带回石埠摆席。席灯亮起以后，原路往南到归程钟存退。携糕途中也能离开，重进后按 F9 续游。

想把人等齐，再进其余七厅。每做一种，前一碟会收入食笼。看清桌边提示再落碟。席位紧时按 F 预排，按 Q 转花印，按 E 才落定。取消后旧席不动。碰到终点的绳幡，按 E 回望归路，原地转向后自行走回。没有章节门槛或邻区前置任务。

## 找到八味

下表是门前相对出生点的平面坐标，单位米，向右为东，向下为南。沿路认花窗、屏风、风铎和门额。进入每厅都可读食笺、调糕、摆席或取回。

| 所在 | 门前 X、Z | 入席的口味 | 第一对构图 |
|---|---:|---|---|
| 藕香穿堂 | 0，−51.5 | 莲心 | 借景、框景 |
| 听雨别业 | 53，−23.1 | 桂露 | 漏景、障景 |
| 落英小筑 | 69，28 | 梅酿 | 借景、框景 |
| 篁风书屋 | 30，61 | 竹青 | 漏景、障景 |
| 水云茶寮 | −29，57 | 茶末 | 借景、框景 |
| 晚照琴台 | −66，28 | 红豆 | 漏景、障景 |
| 照月轩 | −53，−23.1 | 白杏 | 借景、框景 |
| 栖霞小院 | −49，−67 | 橘蜜 | 漏景、障景 |

每扇窗两侧均有机位。八庭原十六点之外，对侧窗另有十六点。桥下收桨架要从东西两侧下到水边。桥上下的归路长度不同。北边悬轮的局部位置为 `(19,44.23,-108)`，可在连廊和入园回程留意它与檐口的关系。近景旧物还包括湖石里的莲衣、空茶盏、归程钟、桥下的桨和屏内的梅枝。

## 操作

| 用途 | 键鼠 | 手柄 |
|---|---|---|
| 行走、加速、看向 | WASD、Shift、右键拖动或方向键，滚轮调跟随距离 | 左摇杆、右肩、右摇杆 |
| 动手、确认、返回 | E、回车或左键，Esc 返回 | A、B |
| 借景、阅读、捧回或换碟 | Q、F、C | X、Y、左肩 |
| 端详手中糕点 | V 打开。拖右键或方向键转看，Q 远近，V、E 或 Esc 收起 | 按右摇杆，双摇杆转看，X 远近，B 收起 |
| 摆席 | 方向键或 WASD 移碟，Q 转 45°，F 给建议位置，E 落定，Esc 撤销 | 左摇杆或十字键、X、Y、A、B |
| 园图 | Tab 进出，左键拖动或方向键平移。滚轮或 Q、E 缩放，F 换去处，C 回到自己，R 总览 | 视图键、左摇杆、X、A、Y、左肩、B |
| 操作页 | H，方向键选项，E 确认 | 菜单键、十字键、A |
| 环境与辅助 | T 早暮夜，R 雨，L 低档，M 静音。1、2、3 调环境、动作、音乐，4 单声道 | 操作页逐项选择 |
| 存读及结束 | F5 保存、F9 读档。归程钟前 E，第二项保存并结束，第三项留下 | 操作页存读。钟前 A，上下选项后 A |

触摸时左侧拖动走路，右侧拖动看向。上方打开园图或操作页，下方按题签动手。靠近故事时阅读优先，离开后可看糕。摆席时左侧拖动调整位置。手机窗口、触屏与手柄事件为模拟验证，真机命中范围与听感待验。

## 宿主接入

独立工程为 `project/project.godot`，入口 `res://demo/44_guest.tscn`。移植只取 `project/districts/glass_deep/44_mirrorcourt/` 整个目录，实例化 `res://districts/glass_deep/44_mirrorcourt/module.tscn`。主相机、输入、操作页、隔离档与环境均在演示层。未写入共享配置。没有运行时外部项目依赖。

导出时保留 `library/` 全部原字节。四个 JSON 是 `44_plan`、`44_catalog`、`44_tide`、`44_inlay`。五个 `.m44` 是 `44_fields`、`44_forms`、`44_ground`、`44_tide`、`44_inlay`。运行时读取原文件。JSON 或 `.m44` 若被导出设置排除即会缺件。`44_library.gd` 先核对底本编号与原位置，应用 `change`，逆序撤下 `retire` 与 `retireBoxes`，再合入增补陈设、碰撞、故事、配方和补台。请整套更新。

使用岛内米。+X 东、+Y 上、−Z 北。根在岛内原点，内部地景父节点置于出生点，模型和地形测绘以该点为局部原点。公开位置均为岛内坐标。仅宿主在总装时施加一次世界平移 `(28672,-0.15,8192)`。本区未施加。地址计算对 X 和 Z 分别取 `floor((v+16384)/256)`。索引首尾为 `[72,24,87,39]`，256 个加载地址。范围 X `[2048,6144)`，Y `[-680,-96)`，Z `[-10240,-6144)`，边口端面落在冻结边界。寻址范围不计入实做面积。

| 根节点方法 | 约定 |
|---|---|
| `set_focus(p:Vector3)` | 每次以角色岛内脚点推进陈设和地景装卸。测试换焦点不计行走 |
| `set_night(amount:float)` | 0 至 1 控制本区灯色、金线和墙面月斑。宿主负责主光 |
| `set_low_detail(enabled:bool)` | 切换视距、模型、材质和天气细节，保持行走面与业务状态 |
| `floor_height(p:Vector3) -> float` | 传入当前脚点的 Y 分层选面，返回岛内高度。不可达为 `-INF` |
| `blocked(p:Vector3) -> bool` | 测当前站位的支承、固定物、活动扇和封口 |
| `anchors() -> Array` | 返回含 `id`、`position`、`kind` 的独立副本，含出生、返回、三口和八厅 |
| `set_gate_open(id:String, enabled:bool)` | 仅接受冻结编号，缺省全关。接邻就绪后由宿主显式开启，关闭复原终点。不会装载邻区 |
| `snapshot() -> Dictionary` | 区内 v2 状态。含采莲、手中糕、食笼、已读、席面、扇、夜色和雨。宿主权限与画质偏好独立 |
| `restore(state:Dictionary)` | 挂树后调用。先校验再替换，失败见 `last_error`。兼容 v1。席位毫米归一，恢复时清理短时动作与预览 |

`Spawn` 是 `(4096,-228,-8192)`，`Return` 是 `(4096,-228,-8184)`。西 `D43_44` 为 `(2048,-288,-8800)`，东 `D44_45` 为 `(6144,-312,-7712)`，北 `D39_44` 为 `(4320,-300,-10240)`。净高 7 米，宽 12 米，向内 16 米平接，10 米处为可解除的终点。东西沿 +Z，北沿 +X，地坪等分点为 −6、−3、0、3、6 米，法线朝上，标识 `deep_slate_01`。拱高依次为 0、7、9、10、9、7、0 米。

额外能力包括 `set_rain(amount)`、`nearby(p)`、`interact(p)`、`read_story(p)`、`place_plate(p,table,pos,steps)`。这些供本地示范与宿主交互适配参考。演示以高 1.68 米、半径 0.299 米的物理胶囊和肩后镜头通行。`44_guest.gd` 的 `attach_actor(actor,grip)` 接受一份无父节点的已授权实例及其子树中的手骨挂点。接入前糕碟收入食笼，单独看糕只实例化糕碟与花印。没有内置演员，没有镜像演员。外部手脸、步态和握持需实机复验。

隔离档为 `user://44_mirrorcourt_local_0.json` 和 `user://44_mirrorcourt_local_1.json`。启动落在出生点，按 F9 读最近可用记录。校验失败回退到另一槽，双槽均坏时保留当前旅程。回归以专有前缀隔离测试，不分发用户档和测试档。

## 复跑与保全

本版以 Godot `4.8.stable.official.6b1d9928d` 的 Compatibility、Node.js `v24.22.3` 和 PowerShell 7.6.9 复核。Node 使用内置模块，含 Zstandard 解压功能。无在线安装步骤。工作母件生成时实录 Blender `4.5.16 LTS`。本轮未运行 4.7.2、Blender 后台重开或真实图形驱动。

在固定版本根先只读校验，再做串行轻测。工具路径可在当前进程用 `MC44_GODOT`、`MC44_BLENDER` 指定。运行本组 `44_env.ps1` 会在当前进程将临时和用户目录隔离至工作根 `_local/`。从固定版运行 `44_verify.ps1` 时，新记录写入工作根 `_local/复跑/`。`All` 复测全部，`Smoke` 只测母件、资产、入口、库与标准验证。已有同名前缀会自动避让。

```powershell
node .\sources\tools\44_volumes.mjs
node .\sources\tools\44_accept.mjs
& .\sources\tools\44_boot_check.ps1 -FaultCheckOnly
& .\sources\tools\44_verify.ps1 -Label 44_revisit -Part All
```

任务书要求的三条 Godot 命令如下。**只在总控批准的独立工作副本内分时运行导入和图形命令**，保留固定版只读。不要把导入生成的 `.godot` 放回交件。当前仅第二条在本组跑过，另外有无窗口入口启动。

```powershell
. .\sources\tools\44_env.ps1
& $Godot44 --headless --path project --import
& $Godot44 --headless --path project --script res://tests/verify.gd
& $Godot44 --path project --rendering-driver opengl3 -- --guest
```

总控图形时段可复拍 93 个机位。输出到隔离 `user://44_frames_…/`。每个机位写 PNG，`44_frames.jsonl` 逐帧组记录机位、摘要、帧时间中位数、95 分位、最长帧、绘制调用与显存读数。显存返回零时按无读数处理。另在同一工作副本用 Blender 后台只读重开，预期标记为 `44_BLENDER_READ_PASS`。本轮没有生成截图和帧率结论。

```powershell
& $Godot44 --path project --rendering-driver opengl3 --script res://tests/44_sampling.gd -- --capture --frames=45
& $Blender44 --background --factory-startup --disable-autoexec --python-exit-code 1 --python .\sources\workshop\bench44.py -- --check-only
```

`proof/44_volumes.json` 中每卷由一组互不重复的原文件构成，单卷最多 8 MiB。按卷内原路径保留文件和三份控制文件。收到全部后，默认命令在内存回组全部卷并逐件对照 `ready.json`。`--restore` 可在本组固定目录内将全件还原至 `_local/44_restore_…`，先核验后写入新目录，最后再比清单。`--work-copy` 仅还原工程、源件和许可至 `_local/44_edit_…` 供授权改版。两项会增加磁盘占用，本轮未创建这种全量副本。保留固定版和原底本。恢复前先核对交件外的清单摘要，有损坏则按卷内文件名找回对应原件。

## 可编辑源件

`sources/masters/` 三份母件含近、中、远档与分件、挂点、嵌入图。Godot 的 `(X,Y,Z)` 对应 Blender 的 `(X,−Z,Y)`。逐件参数、材质场、原点和尺寸见 `licenses/44_assets.json`。运行模型由参数源生成，直接编辑 `.blend` 不会自动回写运行库。

改版应在独立工作副本进行。基础生成依次为 Python 的 `field44.py`、`garden44.py`、`way44.py`，需要可用的 NumPy。`garden44.py` 引入 `table44.py`、`house44.py`、`hero44.py` 和 `form44.py`。`bench44.py` 在 Blender 后台不带 `--check-only` 时由同一套参数再建母件。底本地形修整依次核对 `44_seal.mjs` 和 `44_floor.mjs`，只在旧底本需要修整时使用 `--write`。补台与陈设按 `44_tide.mjs --write`、`44_inlay.mjs --write` 生成，后者调用 `44_carve.mjs`。逐款目录用 `44_audit.mjs --inventory` 更新。生成后先做源件回读，再走完整回归。固定包及已与固定包共用大文件的底本有覆盖保护。
