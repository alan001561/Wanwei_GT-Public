# 万味山海 · 琉璃潮洲

**归灯宴与九区远航 · 2.2.0 · Godot 4.8 桌面可玩预览**

你是灯穗港的掌灯人。到渡口接过渔获，循灯穿过街巷，把晚宴食材送到潮汤客栈。入夜回到渡口，为最后一艘归船点灯。也可以去街角认一认来客，或驾船出港，带着航印和沿途见闻回来。

![灯穗港的栈桥](preview/harbor.png)

## 开始游戏

下载整个仓库并解压。用 Godot 4.8 项目管理器导入 [play/project.godot](play/project.godot)，等首次导入完成后按 F5。主场景为 [harbor.tscn](play/voyage/harbor.tscn)。无需联网、Blender 或其他插件。

从出生点朝栈桥直走约 28 米，靠近菱形标记按 E。完成送餐后再回到栈桥点灯。可以随时按 F6 保存航记，确认画面提示写入成功再退出。迷路时按 R 回港。

第一次出海：在栈桥按 F 登船，港内用 G 选线，T 开始领航。抵达后按 E 拓下航印。有渡口的目的地可按 F 接驳上岸，循灯走到地标留印，再回渡口按 F 回到原船。按 T 返航，回到港内按 F 下船。观景和实航分开计数，直接飞往目的地不会赋予航印。

| 操作 | 按键 |
| --- | --- |
| 行走、加速、转向 | WASD、Shift、方向键或左键锁定鼠标，Esc 释放 |
| 接取、送餐、点灯、开关门 | E |
| 栈桥登船、近港系船 | F。W/S 进退，A/D 掌舵，Shift 满帆 |
| 选线、领航或接回船舵、切换领航速度 | G / Shift+G、T、K（×1、×6、×24） |
| 舆图、缩放、九区观景、升降 | Tab、滚轮或 +/−、1–9、空格/Ctrl。可走地面上方按 E 落地 |
| 五景巡游 | J / Shift+J 选择，E 沿步道游览、留印 |
| 来客簿、寻访 | 步行时 B 打开，方向键选择，E 追踪，Tab 看地图 |
| 问候、换装 | 走近并面对来客按 Q，在糖葫芦身边按 V 切换春冬装 |
| 天气、画质、隐藏界面 | N、L、H |
| 回港、重载海图、存档、读档 | R、F5、F6、F9 |

![客栈夜市](preview/feast.png)

## 在灯穗港停一晚

沿街找到绿帘下的三碗潮汤，再走到客栈门前。靠近门扇按 E，推门后等门扇让出通道，里面有窗下双席和茶案。按 N 循环切换晴昼、薄暮、夜航、晨雾与阵雨。

![潮汤客栈的窗下双席](preview/inn.png)

按 B 打开来客簿，用方向键选人、E 开始追踪。沿地图标记走近，面向对方按 Q 问候。来客与航印各自记录，问候不消耗宴席进度。

![灯穗港的来客](preview/guest.png)

## 本版范围

主工程包含 13 个模块、归灯宴、十条往返航线、13 个通水口、四处接驳、五条节庆步道、20 处可进出房屋和 14 位来客。航记支持旧版进度与备用档恢复。航线实测使用船体碰撞和实际水深查询，不能据此推断全域都可泊船或登陆。

16,384 个寻址格中，359 格有逐米数据：96 格源场景实采、132 格岸坡过渡、89 格西线和 42 格口门。余下 16,025 格为按海图规则通行的开放海域，不是逐米实测海床。本版未包含独立制作中的地下和北庭区域，也未做手机真机或手机外放验收。

![薄暮归航](preview/sailing.png)

另附独立俯视角游戏《荒潮禁区》。单独导入 [第二个工程](jobs/16_rift_salvager/project/project.godot)，按 F5。WASD 移动，鼠标瞄准，左键开火，空格冲刺。收集核心和维修件，打完三波后进入撤离区再按 E，结算按 R 重开。F1、F2、F3 分别调节环境、音乐和动作音量。

![荒潮禁区第三波实机画面](preview/rift.png)

## 本地回归

以下命令在仓库根目录运行，`godot` 指向 Godot 4.8 控制台程序。

```sh
godot --headless --path play --import
godot --headless --path play --fixed-fps 60 --script res://voyage/check.gd
godot --headless --path play --fixed-fps 60 --script res://voyage/journey.gd
godot --headless --path play --fixed-fps 60 --script res://voyage/sea_trial.gd
godot --headless --path jobs/16_rift_salvager/project --import
godot --headless --path jobs/16_rift_salvager/project --fixed-fps 60 --script res://tools/smoke_test.gd
godot --headless --path jobs/16_rift_salvager/project --fixed-fps 60 --script res://tools/input_test.gd
```

成功标志依次为 `VOYAGE PASS failures=0`、`JOURNEY PASS failures=0`、`SEA TRIAL PASS`、`RIFT PASS`、`RIFT INPUT PASS failures=0`。还要确认进程正常退出、没有资源缺失或脚本报错。固定步进只验证玩法，不能用来报告显卡性能。资源署名与许可见 [第三方资源说明](THIRD_PARTY.md)。
