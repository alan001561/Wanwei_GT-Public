# 金蕊岩城的取材与做法

本表只记阅读记录和在本区的取舍。未把网页、示例代码、模型或游戏资源拷入工程。外部链接没有运行权限。原委托指定的稳定版文档入口会随网站更新，本组接口以 `4.8.stable.official.6b1d9928d` 解析和实际执行为准。

| 查阅原文 | 用在本区的部分 | 舍弃或需复核的部分 |
| --- | --- | --- |
| [Godot · Visibility ranges (HLOD)](https://docs.godotengine.org/en/stable/tutorials/3d/visibility_ranges.html) | 可见距离按包围盒中心判定。`20_saffron.gd` 用最近盒面决定解包，在渲染截止距离上补半条包围盒对角线，留 5 米迟滞。低配卸下最细装饰，保留手艺和筛签。 | Compatibility 不依赖透明淡化和父子网格交叉渐隐。取景演算能检查档位和组装卸，像素跳变要看真绘。 |
| [Godot 第三人称开源工程 · player/player.gd](https://raw.githubusercontent.com/godotengine/tps-demo/master/player/player.gd) | 实读输入、加速、移动方向、相机方向及俯仰限制。沿用本项目的米制行走体与肩后观察，把屏幕像素增量接到鼠标与触屏旋转。 | 没有引入其动画树、武器、战斗状态、角色和全局输入表。两边的地形取高、动作资源和场景树不相容。 |
| [Godot · Third-person camera with spring arm](https://docs.godotengine.org/en/stable/tutorials/3d/spring_arm.html) | 文档比较了近裁面、球体与单射线。在拱门、转角用球体扫掠，回退后仍检验实体重叠，恢复视距时平滑伸臂。 | 单射线只用于验收视线和隐藏隔墙菱标。开场仰视另调光轴，避免把镜头移到脚下。 |
| [The Level Design Book · Flow](https://book.leveldesignbook.com/process/layout/flow) | 把开口可辨、岔路和环形返回用在三座会口。每站各有一种竖向轮廓，来去两侧写不同路牌。玩家随时可中断回路，改去归灯或自由走访。 | 去掉为竞技对抗布置的制高压制、单向掉落和限时通路。主路与支路共用段仅记一次。 |
| [The Level Design Book · Metrics](https://book.leveldesignbook.com/process/blockout/metrics) | 从本区胶囊、扫掠半径和镜头臂长反推门宽、转弯和台前站位。24 间店逐间倒行转身，实查 1,536 帧位。 | 不套用其他引擎的单位和人物比例。宿主真人物仍需检验头发、衣摆和脚印。 |
| [The Level Design Book · Environment Art](https://book.leveldesignbook.com/process/env-art) | 先用拱廊轮廓、窗格和灯色区分远中景，再把翻皮、挂铃、绕线、封瓮等动作放在案面。做过的事在案上、屋顶与香簿同时留痕。 | 避免用装饰堵门和等距复制地标。盐莲、风管、溢流的变化与所在商道相连。 |
| [Godot · Audio buses](https://docs.godotengine.org/en/stable/tutorials/audio/audio_buses.html) | 结合多声源电平叠加与削波说明，按环境、音乐、动作分路。环境四轨共用一份权重，三路动作与脚步各设限。`20_audit.mjs` 从 PCM 重算单区同相峰值上界。 | 共享工程的音频总线由宿主掌管。未写总线布局，未将峰值估算当作扬声器听感。 |
| [Kenney · Food Kit](https://kenney.nl/assets/food-kit) | 核对作者页和 CC0 标注，作为餐桌原件的候选目录。 | 现有两件母件能一一核对花蕊和灯罩，三味配方、风干盘与染坊工序还需要本区专用状态。此目录没有取件或运行依赖。 |

## 用场景反证

- 试味只决定下一碗的口味，不封路。借用店内工具时复用同一批号、存货和客人次序。重读、取消和重复票不得重复交货。
- 原染泉坡纵向共边压住中线。`proof/20_spring_before.txt` 保留正中漏射线、旁移 2 毫米四向均命中的现场。内段把铺石缝向一侧偏 0.43 米，端口仍收回冻结五点。失败时的相邻射线只供诊断。
- 原生开场的塔冠投影在画面外。`proof/20_tower_before.txt` 记录失败。现在出生坪、远望点和归灯台使用同一套取景逻辑。`20_survey.gd` 检查相机视锥、实际网格三角面、物理射线和四种禁用绘制的视口。真绘脚本与它共用 `20_framing.gd`。
- 生成和复核限本组。先前的两件母件来自本地 Blender，程序化市集沿用本组 Node 源件，运行时加载自制颜料、材质、音频与网格。没有运行外部工程、安装脚本或第三方构建工具。
