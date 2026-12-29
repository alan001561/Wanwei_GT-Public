# 枣灯驿道 · 查重与取舍

任务书 UTF-8，6386 个 UTF-16 代码单元。SHA-256 为 `b27eb459533b1dfac5b2bb2ce75b0f161ead57364c7fdcc1b3efb02527ace6c8`。只读检查开工目录、本编号旧目录和项目公共素材目录。未发现本区可接续的旧稿。公共目录的工业中继台、无人机、辉光图及林间声场都不契合地下石驿。没有可确认授权的现成人体和骨骼。保留人物接入，独立版跟随真实货车，不制作代用演员。

当前工具目录无游戏策划、关卡、美术、操作、Godot、Blender、Forma、Astra 专用技能和编辑器连接器。以下为实际打开的资料和本区采用方式。只吸收方法，未复制代码、角色或美术。

|工种与原页|采用与舍弃|
|---|---|
|游戏策划 [Preproduction](https://book.leveldesignbook.com/process/preproduction)|把“给热饭穿棉袄”落实成可选箱量、补热与围桌回忆，开局先做短程往返。不把所有自由探索塞进强制教程。预制作子页 `level-design-document` 未取到正文，不作为依据。|
|尺度 [Metrics](https://book.leveldesignbook.com/process/blockout/metrics) 和 [Environment Art](https://book.leveldesignbook.com/process/env-art)|先约束道路并行宽度、第三人称视线和门净空，取物案留在可近看的一侧。普通灶具与铜轮提供大小参照，远处拱灯负责辨路。放弃按寻址格平均排街。|
|专读 [Introduction to 3D navigation](https://docs.godotengine.org/en/stable/tutorials/navigation/navigation_introduction_3d.html)、[Using NavigationAgents](https://docs.godotengine.org/en/stable/tutorials/navigation/navigation_using_navigationagents.html) 与 [Using NavigationPaths](https://docs.godotengine.org/en/stable/tutorials/navigation/navigation_using_navigationpaths.html)|地表可达、路径和局部避让分开。普通二维避让难以表达桥上下层的实际约束。固定车辙先取三维分段弧长，再限车道、车距和追赶速度，未烘焙覆盖整区的导航网格。|
|开源工程 [Godot 官方 TPS 玩家脚本](https://raw.githubusercontent.com/godotengine/tps-demo/master/player/player.gd) 与 [第三人称相机](https://docs.godotengine.org/en/stable/tutorials/3d/spring_arm.html)|实际阅读输入向量、转向插值、相机相对方向、手柄死区和暂停部分。镜头用形状探测避免墙内穿插，输入留在独立演示。射击、角色动画和全局动作表不引入。|
|美术案例 [How stunning visual effects bring Ghost of Tsushima to life](https://blog.playstation.com/2021/01/12/how-stunning-visual-effects-bring-ghost-of-tsushima-to-life/)|只借环境运动引导视线的思路。食案蒸汽、灯穗、散落枣花随局部气流，避免全屏干扰。没有取用原作资产。|
|操作反馈 [Tween](https://docs.godotengine.org/en/stable/classes/class_tween.html) 与 [Input](https://docs.godotengine.org/en/stable/classes/class_input.html)|确认回弹和短时散花，游戏时钟继续。失焦、切图后取消持续操作。|
|建模 本地 Blender 4.5.16 的 `Mesh.from_pydata`、`mesh.validate`、`mesh.uv_layers.new`、`corner_normals` 内置文档|可编辑环线、逐角 UV、法线和米制原点保留在母件。`docs.blender.org/api/current/bpy.types.Mesh.html` 连接未成功，实际以后台自省和本机试作为据。|
|Godot [ArrayMesh](https://docs.godotengine.org/en/stable/tutorials/3d/procedural_geometry/arraymesh.html) 与 [Visibility ranges](https://docs.godotengine.org/en/stable/tutorials/3d/visibility_ranges.html)|按顶点属性分布料、釉瓦、矿层、食物和铜，注意 Godot 正面绕向。远景保轮廓、近景增工艺，不让每个枣粒常驻每个地址。|
|音频 [Audio buses](https://docs.godotengine.org/en/stable/tutorials/audio/audio_buses.html) 与 [AudioStreamWAV](https://docs.godotengine.org/en/stable/classes/class_audiostreamwav.html)|三路独立电平、循环与动作短音分开。离散声部自制，无外取曲目。|
|可复验 [Command line tutorial](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html)|隔离编辑器和用户目录，用独立 SceneTree 执行测试。无窗口结果与真实 GPU 结果分开记。|
|原件候选 [Ultimate Animated Animal Pack](https://quaternius.com/packs/ultimateanimatedanimals.html) 与 [Poly Haven License](https://polyhaven.com/license)|内容许可与站点本身分开。环境禁止直接取外部文件，未下载模型、材质或字体。只使用项目内原创环境器物、生态与声音。|

网页稳定版标签随站点变化。执行依据为本机 `4.8.stable.official.6b1d9928d` 和 `Blender 4.5.16 LTS 3f6797307da5`。版本号均由程序自报。
