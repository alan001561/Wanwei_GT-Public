# 制作依据

2026-12-27 上海。仅查公开技术与许可页，没有传工程、拉仓库或执行网页代码。任务文件以 UTF-8 严格读取，SHA-256 `3632D154A247F0B32B04188B29368A7A226D59771680A340608DF9A3AE4A4D23`。以下保留首次制作时的阅读笔记和采用判断。服务恢复后的页面请求未取得可供重核的正文，不据此增加阅读或许可结论。所有链接仅供查阅。

|工种及正文|本区取用与限制|
|---|---|
|关卡 [The Level Design Book · Metrics](https://book.leveldesignbook.com/process/blockout/metrics)|用行走体、伞沿、相机、门洞和停步距离共同定尺度。保留宽通行线，不把举例中的射击距离搬进市场。|
|游戏策划与环境 [Environment Art](https://book.leveldesignbook.com/process/env-art)|先定氛围、可读动作和可见反馈。收起帘才显出物证，路可以一直走。让干湿和成对食器讲回程，不使用案例原画。|
|动作 [Godot TPS Demo，player/player.gd](https://raw.githubusercontent.com/godotengine/tps-demo/master/player/player.gd)|读运动插值、相机水平基和方向插值的实现。独立实现按视角行走，舍弃射击、网络同步、机器人及根运动资产。|
|镜头 [Third-person camera with spring arm](https://docs.godotengine.org/en/stable/tutorials/3d/spring_arm.html)|直挂相机或指定球形扫掠，避免单线贴门裁切。排除行走体自身。|
|材质 [Spatial shaders](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html)|用本地顶点和第二 UV 保持固定边，湿重从边缘增长。分开处理法线、粗糙与自发光，不依赖屏幕空间反射或透明渐变。|
|必读 [Visibility ranges (HLOD)](https://docs.godotengine.org/en/stable/tutorials/3d/visibility_ranges.html)|距离取包围中心，禁用透明过渡，留切换余量。近景骨架、车线、绳结可拆，远处读轮廓。原点偏得很远的合批物件按路段拆开。|
|GUI [Godot GUI 示例](https://github.com/godotengine/godot-demo-projects/tree/master/gui) 与 [accessibility/controls.gd](https://raw.githubusercontent.com/godotengine/godot-demo-projects/master/gui/accessibility/controls.gd)|参照实际的 grab_focus 与状态更新。打开界面默认落到可返回按钮，关图清空残余输入，不把行走焦点留给隐藏控件。|
|实机对比 [Microsoft XAG 102 Contrast](https://learn.microsoft.com/en-us/xbox/accessibility/xbox-accessibility-guidelines/102)|核对 Forza Horizon 4 亮色地图上的标注、The Outer Worlds 透明面板与其可调背景的实例说明。采用亮暗双边、形状加文字、可选实底。只画自有路线与图形。七对固定前景与背景用 sRGB 线性化后复核，复杂背景需总控从真实像素取样。|
|反馈与测试 [Input.parse_input_event](https://docs.godotengine.org/en/stable/classes/class_input.html#class-input-method-parse-input-event)|用引擎投递键盘、手柄、触摸事件，覆盖真实输入处理器。不能把直接调业务方法当成键盘通过。|
|声音 [Audio buses](https://docs.godotengine.org/en/stable/tutorials/audio/audio_buses.html)|动作、雨底、乐音分路，由演示端控制静音，混音保留余量。禁止改宿主全局。|
|许可 [Poly Haven License](https://polyhaven.com/license)|区分资产与网页预览的使用范围。未取得具体资产。|

本地只查公共资产目录和其台账。工业回收台、无人机、森林底噪、发光纹理与地下灯街的轮廓、声场和布纹不匹配。未找到本作已授权人体。外部候选 [KayKit Adventurers](https://kaylousberg.itch.io/kaykit-adventurers) 未取得文件，未核对具体包版本、清单和随包许可，不能据网页线索认定有可用人体。没有使用 Astra、Forma 或第三方插件。

## 小版本核对

公开工程为可变的 master 参考分支，无源件复制或依赖。以本机引擎回读和测试为准。可见性范围在 4.8 挂至实际节点，独立检查近景回切、近远阈间的两次保留、256 米分页和轻量档。无窗口未验证屏幕内的切换观感。

以下在线位置留给后续复核，本次的验证依据是本机接口和实际运行日志。

- [Blender 4.5 Mesh](https://docs.blender.org/api/4.5/bpy.types.Mesh.html) 对应本机 `Mesh.from_pydata`、`validate` 和 `normals_split_custom_set_from_vertices`。已读本机 API 说明并在后台调用，见 `proof/logs/40_mesh_api.log`。每个分件提供面索引和自有法线，两套 UV 分别记录经纬和承雨。从同一套制件源输出运行库和 Blender 工坊。
- [Godot Data paths](https://docs.godotengine.org/en/stable/tutorials/io/data_paths.html) 与 [Performance](https://docs.godotengine.org/en/stable/classes/class_performance.html) 对应隔离测试和采样代码。仅在本组同版引擎副本旁建立便携标志。预备实绘时采帧后间隔、调用数和显存。无窗口只记录脚本耗时与引擎静态内存，读取不到的监控值不得解释为零成本。

没有将 4.7.2 写成测试版本。Godot 4.8 使用 Compatibility 配置并且不依赖透明距离交叠。Blender 4.5.16 LTS 在后台检查形态键、嵌入贴图、法线、单位和变换。测试记录中的 UI 焦点、三路静音和输入都来自 Godot 自身的运行实例。
