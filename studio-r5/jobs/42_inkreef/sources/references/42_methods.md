# 42 组查阅与取舍

阅读日期按本机上海时区为 2026-12-27。仅取公开技术原理。下列网页、第三方脚本和角色均不随包分发。

|工作|实际阅读的页面|应用范围和取舍|
|---|---|---|
|关卡尺度|[The Level Design Book · Metrics](https://book.leveldesignbook.com/process/blockout/metrics)|先校人物净空和双向回转，所有功能点位于能转身的干路侧。区域边界遵照任务书，未套用射击游戏尺寸。|
|环境叙事|[Environment art](https://book.leveldesignbook.com/process/env-art)|用失物、生活痕迹与前中远景区分作坊。扇与暖灯负责引路，拒绝用几何灰模交接。|
|地面运动|[Using CharacterBody2D/3D](https://docs.godotengine.org/en/stable/tutorials/physics/using_character_body_2d.html) 及 [CharacterBody3D](https://docs.godotengine.org/en/stable/classes/class_characterbody3d.html)|照要求先核 2D 文档，转用三维向上轴、斜面贴附和物理帧内的 move_and_slide，速度使用米每秒。|
|开源实作|[Godot Demo Projects / 3D Platformer player.gd](https://raw.githubusercontent.com/godotengine/godot-demo-projects/master/3d/platformer/player/player.gd) 和 [TPS player.gd](https://raw.githubusercontent.com/godotengine/tps-demo/master/player/player.gd)|查看投影后的摄像机基向量、手柄死区、运动朝向和插值。保留可中断行走，舍去射击、翻滚、自动跳跃、工程依赖与角色。|
|操作反馈|[Godot GUI / Accessibility project.godot](https://raw.githubusercontent.com/godotengine/godot-demo-projects/master/gui/accessibility/project.godot) 与 [Accessibility GD 入口](https://github.com/godotengine/godot-demo-projects/tree/master/gui/accessibility)|借鉴场景控件、焦点和可调文字。只在演示层响应原始输入，无共享按键表。|
|可读性|[XAG 102 · Contrast](https://learn.microsoft.com/en-us/xbox/accessibility/xbox-accessibility-guidelines/102) 与 [PlayStation · The Last of Us Part I accessibility](https://blog.playstation.com/2022/08/26/the-last-of-us-part-i-full-list-of-accessibility-features/)|常规提示以 4.5 比 1 为下限，阅读层收拢至边角，支持放大及可见焦点。只学层级，不使用页面图像、商标与人物。|
|水体|[Standard material 3D · Transparency](https://docs.godotengine.org/en/stable/tutorials/3d/standard_material_3d.html) 与 [Spatial shaders](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html)|水面按单层网格处理，避免玻璃和水面两层透明队列。低配去掉细碎反射，岸线、扇动、焦散共享同一潮相。|
|近远组织|[Visibility ranges](https://docs.godotengine.org/en/stable/tutorials/3d/visibility_ranges.html) 与 [Occlusion culling](https://docs.godotengine.org/en/stable/tutorials/3d/occlusion_culling.html)|近处组合网格与远处大体量分离。动态近景按片装卸，无需依赖外部烘焙。|
|雕件与声音|[Blender Mesh](https://docs.blender.org/api/current/bpy.types.Mesh.html) 及 [AudioStreamWAV](https://docs.godotengine.org/en/stable/classes/class_audiostreamwav.html)|以米为单位按面角布 UV，分槽生成母件与低档网格。用自作 PCM 一次性提示与独立循环。|
|隔离人体候选|[KayKit Character Pack Adventurers 1.0](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0) 和 [作者许可页](https://kaylousberg.com/faq)|公开许可说明与角色包可查。本机未取得可校验源件，未引入、未实例化，不把参考页当素材授权凭据。|

只读核查项目公共 assets 和原件台账后，能辨明的是工业设备、森林底噪及发光图，均与礁庭不合。未读取其他分区的运行资源。手头无本作获准角色和匹配的海蚀石件，以原创曲面、釉纹和声音为源。没有调用 Astra、Forma、外部安装脚本或索取账号。

## 本次续作的复核范围

上表是本组前序保留的查阅记录。续作时公开网页接口未返回可供再次全文核对的正文，未追加外部采集或外部授权主张。实际可复查的依据为本机 4.8 控制台对输入、坡面、相机、音频和交付工程的运行记录，以及 4.5.16 原件内的文件结构、网格与材质目录。外链工作室仅按本组既有文件的结构表回读和处理，不用于其他工程。此次无法直接启动 Blender，独立接收方仍需打开外链工作室复核。
