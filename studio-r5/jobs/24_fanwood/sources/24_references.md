# 青扇风林 1.0.0 制作资料与取舍

本地核对日为 2026 年 12 月 27 日。本单沿用本组工房、原路网与独立入口。以下资料仅用来核对技术实现，不是打包原件、依赖或授权来源。按题名列出原文入口。联网不需要任何项目文件，离线运行不请求网址。

## 关卡尺度、体验与美术

```text
The Level Design Book · Metrics
https://book.leveldesignbook.com/process/blockout/metrics
The Level Design Book · Environment Art
https://book.leveldesignbook.com/process/env-art
```

把相机、身位、门柱、近身可触距离和折返点作同一组尺度核验。身位高 1.78 米，半径 0.32 米。屋内按实物位置接近，进屋向上确认屋檐，离屋后再查同一屋檐已经离开。入口用白穗、旗尾、叶尖、粉斗和灶烟引路，暖光留给成品与归程。九骨悬泉、风桥、轮坊依次承担远、中、近的辨向作用。没有按地址格重复建房，也没有拿柱或石头遮住路面缺口。灯、瓮、旧绳、封筐、竹箫都有发生在现场的缘由，留席只摆一只饼。

## 树冠、风场与镜头

```text
Godot Engine · Visibility ranges (HLOD)
https://docs.godotengine.org/en/stable/tutorials/3d/visibility_ranges.html
Godot Engine · Third Person Shooter Demo
https://github.com/godotengine/tps-demo
https://raw.githubusercontent.com/godotengine/tps-demo/master/player/player.gd
Godot Engine · Input examples
https://docs.godotengine.org/en/stable/tutorials/inputs/input_examples.html
```

可见距离围绕实例包围盒中心判断。按林地分批后，近树通过 `visibility_parent` 指向对应远树，远树高档范围 94 至 408 米，低档 63 至 237 米。保留切换边距，直接按可见范围切换。叶片靠近镜头视线时另用局部点阵剔除，减少整片透明排序和大面积遮面。树干碰撞不跟随装饰卸载。`24_sight.gd` 在实际 4.8 引擎核对父级、两次切档、穿叶三角形及镜头扫线。点阵噪点、叶幕透视和切换跳变仍待图形验收。

阅读示例 `player.gd` 的输入朝向、运动插值和起落声音分离方式。本区按水平镜头方向走动，收镜使用靶点与近裁剪四角射线，抬升以风道积分并保留原层退路。按物理动作边沿触发脚步、借风和落地。示例中的武器、重生高度、网络、人物、骨骼、代码及音频均未移入。触点按编号持有，失焦、设备断开与存退清理输入。演示工程拥有输入，模块独立接受宿主焦点。

## 音频、运行与原件核验

```text
Godot Engine · AudioStreamWAV
https://docs.godotengine.org/en/stable/classes/class_audiostreamwav.html
Godot Engine · Command line tutorial
https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html
Godot Engine · rendering_server.cpp · 4.8-stable
https://raw.githubusercontent.com/godotengine/godot/4.8-stable/servers/rendering/rendering_server.cpp
Blender · DNA_space_types.h · blender-v4.5-release
https://raw.githubusercontent.com/blender/blender/blender-v4.5-release/source/blender/makesdna/DNA_space_types.h
```

循环端点按样本帧设置，短音收尾，循环用 190 毫秒连接相邻周期。对每个流计帧数、峰值、均方根、接点差并复查动作触发。只操作本区的声音节点。无窗口引擎只验证逻辑、物理和 Dummy 播放，固定物理步与图形帧时分报。图形脚本单独用 `--check-only` 检查。

接缝分别比对几何面法线和网格编码后的法线，避免把八面体量化误差当成毫米级地坪缝。对 Blender 本组源件逐块读出内嵌 DNA，将 `FileSelectParams` 的前两个字段与 4.5 分支的声明对照。只清空确知的目录字段，未替换几何、依赖或文件名。未把二进制回读当作原生编辑器重开。

本次实际运行版本、证据和未验项以 `proof/` 与 `ready.json` 为准。网页的稳定分支随时间更新，不能代替本机复验。版权与唯一件数另见 `licenses/24_rights.md`。
