# 镜花食府 · 公开技术与许可核对

2026 年 12 月 27 日。下列页面作方法和许可依据。工程未下载、执行或转录这些项目的程序，未带入页面的图像、字体、音频、角色或商用素材。目录内可用的既有三套母件、模型、材质和测绘数据优先复用。本机没有可直接套用的本组策划、关卡、美术或音频技能包，本轮通过原始资料和实测补齐。

| 已读原件 | 采用与舍弃 |
|---|---|
| [The Level Design Book · Metrics](https://book.leveldesignbook.com/process/blockout/metrics) | 用实际视点、胶囊、台阶及通道通行约束尺度。站立身高 1.68 米、眼高约 1.5 米、主体的 0.299 米胶囊与 0.31 米落脚检查分别约束穿行和边缘。没有把世界面积或纸面导线当成实走。 |
| [The Level Design Book · Environment Art](https://book.leveldesignbook.com/process/env-art) | 保留可玩路线作为检验艺术改动的依据。用分水墩、灯础、旧物和磨损处理交界，按近中远和回望构图复核。没有拿一张远景贴片填满四公里边界。 |
| [Godot · Visibility ranges (HLOD)](https://docs.godotengine.org/en/stable/tutorials/3d/visibility_ranges.html) | 读手工层级、按中心距离剔除与滞回。用三档独立网格、距离带和卸载余量抑制来回跳级。Compatibility 不依赖透明淡变。地形按包围体最近点加载，巨型岩壳单独常驻。 |
| [Godot 官方示例 · 3D Platformer 的 player.gd](https://raw.githubusercontent.com/godotengine/godot-demo-projects/master/3d/platformer/player/player.gd) | 核对镜头基向量、平面化移动、起停和转向插值。实际使用肩后朝向、小步胶囊扫掠和通行层采样，舍弃跳跃、战斗、随包演员和输入映射依赖。 |
| [Godot 官方示例 · Multiple Resolutions 的 main.gd](https://raw.githubusercontent.com/godotengine/godot-demo-projects/master/gui/multiple_resolutions/main.gd) | 对照内容缩放与窗口尺寸的差别。保持演示层 `canvas_items` 布局，自动测试从逻辑点换算回输入窗口像素。没有把测试机窗口尺寸写入全局设置。 |
| [Godot 官方示例 · GUI in 3D](https://raw.githubusercontent.com/godotengine/godot-demo-projects/master/viewport/gui_in_3d/README.md) | 核对以视口展示界面并转发键鼠事件的示例说明。花窗使用真实三维窗孔和两侧相机位置，避免为每扇窗引入子视口、重复角色或贴景。 |
| [Xbox Accessibility Guideline 102 · Contrast](https://learn.microsoft.com/en-us/xbox/accessibility/xbox-accessibility-guidelines/102) | 对照页面中 Forza Horizon 4 地图、Gears Tactics 滑块和 Gears 5 菜单的公开画面说明，提取小字对比、背景变化、轮廓及焦点冗余提示。题签用浅纸深墨或深底米白，园图焦点兼用菱形和反色，动作结果另有正文。色票计算与真实场景像素分开验收。 |
| [Godot · AudioStreamWAV](https://docs.godotengine.org/en/stable/classes/class_audiostreamwav.html) 和 [AudioStreamPlayer3D](https://docs.godotengine.org/en/stable/classes/class_audiostreamplayer3d.html) | 按单声道 16 位有符号 PCM、采样点循环边界、三维衰减和声像组织水流、雨声、钟和脚步。独立播放器分路，未改全局总线。只验数值、无设备混音和启停。 |
| [Godot · AudioServer](https://docs.godotengine.org/en/stable/classes/class_audioserver.html) | 读取当前驱动。无设备快速启动只建声源和波形，专门的音频测试实际推进并停止播放器，避免在混音线程回收前强行结束。 |
| [Godot · RenderingServer](https://docs.godotengine.org/en/stable/classes/class_renderingserver.html) | 对照 `canvas_item_add_polygon` 与 `canvas_item_add_triangle_array`。横屏模拟发现窄岸线平移后重复剖分报错，园图改用原始三角索引合并提交。没有另建全局绘图资源或缓存底图。 |
| [Godot · SubViewportContainer](https://docs.godotengine.org/en/stable/classes/class_subviewportcontainer.html) | 看糕时单独放一托、一碟和本园花印。通过容器尺寸与 `stretch_shrink` 控制低配开销。收起时销毁，主场景与角色不进入这个视口。 |
| [Godot · Spatial shaders](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html) | 根据 `OUTPUT_IS_SRGB` 处理顶点色，纹理区分色场与数据贴图，雨湿改变局部粗糙度，水面不取屏幕颜色。无窗口不能替代 OpenGL 驱动编译及真绘。 |
| [Godot · Running Godot from the command line](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html) | 以 SceneTree 测试入口、固定帧与无窗口模式分开测诊断和标准回归，额外校验输出标记、异常和退出值。官方在线稳定文档可能与本机小版本不同，本次按 4.8 实测结果记录。 |
| [Blender 4.5 分支 · DNA_space_types.h](https://raw.githubusercontent.com/blender/blender/blender-v4.5-release/source/blender/makesdna/DNA_space_types.h) | 对照 `FileSelectParams` 的标题与目录顺序。实际清理还从每份母件的 SDNA 核实字段宽度，逐一回读压缩数据，恢复目录后要求所有其他字节与工作原件一致。没有改动几何、UV 或嵌入纹理。 |
| [Poly Haven · License](https://polyhaven.com/license) | 对照素材本身与站点周边内容的许可范围。本区已有同一套配色、三档模型和接地锚点。没有另引入写实实景扫描、站点缩略图或许可不明的演员。 |

Godot 与 Blender 仅作工具。上面记录的是实际查阅的技术原件，不能据此推断取得了原作者资产或分发授权。本轮没有依靠其他组的脚本、贴图、角色或运行环境。项目没有网络行为。
