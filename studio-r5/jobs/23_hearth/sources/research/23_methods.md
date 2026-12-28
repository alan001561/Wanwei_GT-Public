# 廿三组制作核对记录

2026 年 12 月 27 日。以下是实际查阅的公开方法和原文链接。开源工程只读实现，没有下载、执行或转存工程。查阅过程没有提交本地文件或坐标。在线 stable 文档用来核对方法，实际可用性以本机 `4.8.stable.official.6b1d9928d` 执行结果为准。没有把在线分支当成本机版本。

## 城市与观感

- [The Level Design Book · Metrics](https://book.leveldesignbook.com/process/blockout/metrics) 的镜头高度和视野一节把尺度感与速度、机位联系起来。演示保持 64° 视场角，走路以足底上方 1.62 米为焦点，入席改用凳面上方 1.02 米。转身限制角速度。快跑时保留同一视角，不通过突变视野夸大速度。用首菜固定步长路线复查镜位跳变。
- [The Level Design Book · Environment Art](https://book.leveldesignbook.com/process/env-art) 的地标段落分析了大型地标如何与游戏动线并存。保留一座主铜灶和日环，在人手可及的高度另设操作台。三处汽柱与日环作为进城参照。七条视线曾被水市牌楼遮住，改挂牌楼和门柱后用真实三角面复核。没有采用案例项目的造型或资源。
- [Godot TPS Demo · player.gd](https://raw.githubusercontent.com/godotengine/tps-demo/master/player/player.gd) 在移动时从摄影机基向量取水平朝向，也将动作状态与位移分开。演示按水平角解释双摇杆和键盘，外部访客只收姿态通知。保留非战斗自由行走与回头路线，舍去该示例的人物、网络和战斗逻辑。

## 遮挡、可达与着色

- [Godot · Occlusion culling](https://docs.godotengine.org/en/stable/tutorials/3d/occlusion_culling.html) 说明遮挡查询会占用 CPU，整个包围盒被挡住时才可剔除。以墙、门楣、顶板等固定结构内缩成 185 个静态遮挡体，避开活动案具、门闩、蒸汽。视距之外卸下装饰。低高档在同一地点分别记录，不能从分块数量推断帧率。
- [Godot Demo Projects · Occlusion Culling and Mesh LOD](https://github.com/godotengine/godot-demo-projects/tree/master/3d/occlusion_culling_mesh_lod) 的项目说明列出剔除与层次的切换方式。[示例脚本 node_3d.gd](https://raw.githubusercontent.com/godotengine/godot-demo-projects/master/3d/occlusion_culling_mesh_lod/node_3d.gd) 中 `_process` 取帧、图元及绘制调用统计，`_input` 分别改视口遮挡、模型层次和可见组。这里把相同机位的明暗与画质固定，单独切换根视口遮挡并记录原始帧间隔、调用数及图元数。示例的模型、房间布局与性能结论均不移用。独立演示用 Compatibility，实际剔除收益归总控对照。
- [Godot · TriangleMesh](https://docs.godotengine.org/en/stable/classes/class_trianglemesh.html) 提供不通过物理服务器的有限线段求交。先球扫结构再测镜头附近可见网格，查询树按需建立，离开近景释放。建立查询树有开销，须在实机留意首次转角。无窗口测试独立重建查询复核遮挡，不能证明像素或动态着色后的遮挡。
- [Godot · ArrayMesh](https://docs.godotengine.org/en/stable/classes/class_arraymesh.html) 的三角正面绕序用于全部 244 组的逐面检查。弯折叶片沿等高横线剖分，保持原顶点、色码和面数。工作台按真实枢轴拆动件，汤面、托碟沿旋坯轮廓生成。UV 以米计，UV2 储存材质与 sRGB 色码，水面、木纹、陶釉与湿石分开着色。
- [Godot · AStar3D](https://docs.godotengine.org/en/stable/classes/class_astar3d.html) 可在三维点和显式边上求路径。街面、桥洞与四口连线按高度分层，接入前检查真实直走。出现断路不把最近点当作抵达。里程由 `verify.gd` 独立步进核算，导航节点不参与认领覆盖。

## 操作、声音与来源

- [Godot · Using InputEvent](https://docs.godotengine.org/en/stable/tutorials/inputs/inputevent.html) 解释输入进入视口与界面的顺序。只有演示接收全局按键。手记、旅图收页时清理按键和触点，动作需核对打开的页面。回归直接向视口投递事件，同时核对画布实际点击区域。
- [Godot · AudioStreamWAV](https://docs.godotengine.org/en/stable/classes/class_audiostreamwav.html) 区分字节数组和按采样计算的循环端点。本区载入单声道十六位音频，循环终点取解码后字节数的一半。三条声部只影响本区播放器。短音头尾、循环边界与多次结算联动均有检查，外放仍待听测。
- [Poly Haven · Asset License](https://polyhaven.com/license) 区分素材许可和站内预览、文字等内容。没有选取任何单件。既有米制母件能直接拆分活动工具并与桌案尺寸吻合，重新引入写实表面会增加贴图、风格调整与转存成本。保留本组原件、程序着色和原创合成音，无新增外部素材或署名依赖。

本组没有调用图像生成、外部角色或渲染服务。工作底稿是 `sources/art` 的参数化米制母件和运行时可编辑剖面，不宣称本轮启动过 Blender、执行过母件重编或取得过其他制作套件的测试结果。
