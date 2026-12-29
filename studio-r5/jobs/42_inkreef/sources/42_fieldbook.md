# 墨潮珊庭 · 北庭行旅手册

**GT-D1.1-N-42-r5.1**　只含 `42_inkreef`。独立工程入口为 `project/project.godot`，可移植模块为 `res://districts/glass_deep/42_inkreef/module.tscn`。宿主缺席时从南券口直接行走。真实设备、外部角色与正式集成待验，详见 `ready.json`。

## 一碗粥的路

出发时沿脚下嵌贝纹走过第一道拱，靠近左侧湿岸的绯纹栉扇。再沿干脊向北，在右侧裙叶汀取一把鲜藻。两件食材会自己开口。采走后原地留碎壳和短叶。想先探路，就沿石脊下卧月窗，穿到北岸，从织蓝窗返回。转入东侧回潮粥铺熬一锅粥，回南券口后方，靠近双箍案上桌。两只青釉碗、热气和桌灯会一直留下。可在此存退，无需离开本区。

|按键|手柄|用途|
|---|---|---|
|WASD、Shift|左杆、左肩|行走、疾行|
|按住右键拖动、滚轮、方向键|右杆|转向，滚轮调镜距|
|E、空格或左键|A|取用、敲铃、观察、上桌|
|F5、F9|X、Y|本地保存、读最近一次合法存档|
|共食案旁回车|开始键|存档成功才结束|
|Tab|右肩|打开或收起潮图|
|H、Esc、F|返回键、按下右杆|操作提示、收起、放大字|
|L、N、R、M|十字左、下、上、右|低档、暮光、细雨、静音|

触屏左侧滑行、右侧拖动看向或轻触取用。轻点左上区名开图，右下角有存读按钮，案旁多出存退。潮图用拖动、双指、滚轮或方向键移图和缩放。图内 Q / E 或十字左右换点，十字上下缩放，回车或 A 标记，Home 或 Y 看全庭，X 回自己身边，B 或 Esc 收起。普通标记显示直距，遇关点亮的归庭指引则沿实际路段计算。图上北向固定，箭头表示当前相机朝向。

## 不必按主线走

|去处|可操作的东西|同处的旧物|
|---|---|---|
|回潮粥铺|备齐食材后使用双耳釜|错写的盐量|
|拣贝所|把公用贝片嵌入灯缘|半枚灯芯、腕绳的结|
|晾藻房|挂上一束新藻|最矮的一层|
|听汐亭|敲响报汐铃，听潮向|沉铃的倒影|
|候潮所|往公篓添米|空着的提篮|
|补瓷间|锁合铜扣并添一只对碗|补缝的金线|

其余五处叙事分别在西岸风孔、旧渡口、东岸盐痕和两处沉窗。各条手艺使用现场材料，不扣主菜。六池以同一条 178 秒潮钟起落，水线各有高低。危险深处不允许迈入，干路一直开放。

西边砚脊与西井、东边引风坞与螺湾，以及北边沉珠北埠与照雪行廊都可从南券口往返。扇盐古渡把西岔接到北埠，墨泉埂把北埠接回东岔。三座汇水厅的吊灯和地纹分别为五、九、七瓣。近处可任选双廊和两岸外汀，悬珠脊桥横跨沉窗，回望可见衔珠大拱。独立演示在各关边内 10 米设可交互界索。按 E 或 A 点亮归庭线。没有传送和跨工程跳转。

## 本区接入

- 本组根在岛内原点。米制，+Y 上，+X 东，−Z 北。地址为向下取整的 `((x+16384)/256, (z+16384)/256)`，索引含首尾 `[40,24,55,39]`。X、Z、Y 的半开范围依次为 `[-6144,-2048)`、`[-10240,-6144)`、`[-680,-96)`。256 个寻址单元仅表示权属范围。未走到的岩体不计行走面积。
- 唯一的世界平移由宿主执行。`set_focus`、`floor_height`、`blocked` 和 `interact` 使用岛内坐标。`floor_height` 按输入高度选同 XZ 的可达层，无面返回负无穷。碰撞层位 1 为地坪、2 为器物和边墙、4 为可解除界索、8 为廊顶。演示行旅在 16，脚底半径 0.335 米、身高 1.76 米。角度均用弧度。
- 其余标准接口为 `set_night`、`set_low_detail`、`anchors`、`set_gate_open`、`snapshot`、`restore`。输入与相机、天气环境和音频播放器只在 `demo`。运行模块额外提供 `nearest`、`interact`、`set_rain` 与 `feedback`、`changed` 信号。仅宿主显式调用 `set_gate_open` 时解除对应界索。存档不会赋予开口权。西 `D41_42`、东 `D42_43`、北 `D37_42` 的标记留在实际边线上。
- 无角色资源时挂点留空。演示层可由获准宿主在 `_ready` 后调用 `attach_external_actor(未挂接的角色根, 角色下的拿取节点)`。脚底为原点，朝 −Z，粥碗按母件 `pickup` 对齐。没有提供人物、动作或调试替身，也没有实测人体接触。
- 试玩档只在可写源码工程的 `res://.42_guest/`。两代轮换，坏代不能覆盖好代。测试写 `res://.42_check/` 并使用独立数字后缀。两目录均不在交件。正式接入由宿主接收状态字典，勿把演示存储层当成正式存档后端。

## 原件、回退与复核

从 `sources/atelier/42_editable.blend` 选择 `42_` 开头的集合，单件原点重合，按需显示。后缀 H / L 为近景和简化档。贴图在同目录 `42_maps`，务必一起保留。`42_catalog.json` 记录实尺、三角形、槽位与挂点。`42_build.py` 仅供获准的离线重制，输出到本组新临时目录。`42_check.py` 用于 Blender 重新打开后的校验。旧嵌图版留在作者工作区，未把它的本机路径带到交件。无窗口 Godot 原件测试直接解码本组 `42_atelier.reef` 的网格、贴图与目录，不执行归档内容。

后续若总控导出打包工程，请将 `art/42_atelier.reef` 明确列入非资源文件过滤规则并复测。只从源码目录启动不需要配置导出器。外链工作室的 Blender 复测在本组独立接收副本内用 `blender --background --factory-startup --disable-autoexec sources/atelier/42_editable.blend --python sources/atelier/42_check.py`，只运行本组自行编写的校验脚本。

本版只依赖本区工程。需要回退时卸下本模块，解除演示输入与音频节点，保留两个试玩档，按 `ready.json` 的相对路径和摘要复原固定版。交件内二进制源件可与本组工作源共享同卷文件数据，请在独立编辑副本中修改，勿原位覆盖固定版。重制脚本不覆盖封版文件。恢复时需保留 `project`、`sources`、`proof`、`licenses`、`ready.json` 的相对层级。

## 无窗口命令

用本机 Godot 4.8 Compatibility 控制台程序替换下列 `godot`。4.7.2 未实测。运行位置为本组根或已还原的版本根。PowerShell 工具先点入 `sources/tools/42_env.ps1`，会将本进程临时目录定向组内 `.local`。工具定位可用当前进程的 `INK42_GODOT` 等变量提供。普通重跑不覆盖证据。

```powershell
& .\sources\tools\42_verify_load.ps1
& .\sources\tools\42_suite.ps1
node .\sources\tools\42_freeze.cjs
node .\sources\tools\42_distance.cjs
node .\sources\tools\42_catalogue.cjs
node .\sources\tools\42_portable.cjs
node .\sources\tools\42_volumes.cjs
```

首项跑启动短测，第二项串行完成两个入口、资产、地面、穿面、声音、输入、机位、存退双进程和带坐标长程。后五项为固定版只读核验，使用支持原生 Zstandard 的 Node。分卷索引 `proof/42_volumes/42_index.json` 的单卷上限为 2 MiB，各卷描述按 `path` 和 `offset` 读取已有数据，逐段重组所有有效负载。索引自身由 `ready.json` 校验，无自引用。本机只做内存回读。需要另存实体卷时，由接收方在有足够空间且已授权的独立接收副本中使用 `42_volumes.cjs` 的 `--materialize42`。生成的 `.local/42_transfer/` 自带清单、恢复脚本和分卷索引。接收端在整套卷所在目录使用 `node sources/tools/42_volumes.cjs --receive42`，在新的 `.local/42_recovered/` 回读并复原清单。两种写盘方式均拒绝覆盖已有目录。本组本轮不物化整套副本。

```text
godot --headless --path project --script res://tests/verify.gd
godot --headless --path project --fixed-fps 60 --script res://tests/verify.gd -- --normal-clock42 --trace42
godot --headless --path project --fixed-fps 60 --script res://tests/42_controls.gd
godot --headless --path project --fixed-fps 60 --script res://tests/42_frames.gd
```

首条在自动测试进程中同步加快物理时钟与模拟时间，仍按每步 1/60 秒运动。第二条固定帧步长，无实时等待，另输出 20 米级轨迹和逐边投影。正常试玩不改变引擎时钟。两套实走只计一次。第四条只核取景点，绝不在无窗口模式出图。

## 仅供总控排期

在独立接收副本中错峰执行重导、实际试玩与真绘。勿在封版原目录中烘焙、导入或留存大图。以下三项本轮均未执行。

```text
godot --headless --path project --import
godot --path project --rendering-driver opengl3 -- --guest
godot --path project --rendering-driver opengl3 --script res://tests/42_frames.gd -- --capture42
```

真绘脚本要求真实图形驱动，输出到运行副本的 `res://.42_capture/` 新目录。入口五张固定相机共用潮时、注视点和 1.5 米视高。另测同位潮差、远中近、关口、双沉窗和转角。每机位预热后记录 45 帧的墙钟间隔及引擎上报值，只作为该机位诊断。人物、HUD 实屏、真机听感、低端手机和长时性能仍须总控另行走查。
