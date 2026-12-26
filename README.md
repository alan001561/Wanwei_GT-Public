# 万味山海 · 琉璃潮洲

**归灯宴 · Godot 4.8 可玩预览**

清晨到灯穗港接过渔获，循着灯笼穿过街巷，给潮汤客栈送去晚宴的食材。入夜回到渡口，为最后一艘归船点灯。也可以登船出海，或从舆图飞往另外八处风景。

![灯穗港的栈桥](preview/harbor.png)

## 开始游戏

下载整个仓库并解压。用 Godot 4.8 项目管理器导入 [play/project.godot](play/project.godot)，等首次导入完成后按 F5。主场景为 [harbor.tscn](play/voyage/harbor.tscn)。无需联网、Blender 或其他插件。

从出生点沿栈桥直走约 28 米，靠近菱形标记按 E。完成送餐后再回到栈桥点灯。每一步都会自动保存。误入海面或迷路时按 R 回港。

| 操作 | 按键 |
| --- | --- |
| 行走、加速、转向 | WASD、Shift、方向键或左键锁定鼠标，Esc 释放 |
| 接取、送餐、点灯、开关门 | E |
| 栈桥登船、近港系船 | F。W/S 进退，A/D 掌舵，Shift 满帆 |
| 舆图、观景、升降 | Tab、1–9、空格/Ctrl。在可走地面上方按 E 落地 |
| 天气、画质、隐藏界面 | N、L、H |
| 回港、存档、读档 | R、F6、F9 |

![客栈夜市](preview/feast.png)

## 本版范围

三维主工程接入 13 个模块。灯穗港有完整的归灯宴任务，其他区域提供自由观景与局部探索。九区共 96 个有地表或海床采样的地块，其余 16,288 个地址只表示海域，没有逐米水深数据。不能据此推断全域均可登陆或航行。当前为桌面键鼠预览，未做手机实机或完整开放世界验收。

![薄暮归航](preview/sailing.png)

另附一款独立俯视角游戏《荒潮禁区》。单独导入 [第二个工程](jobs/16_rift_salvager/project/project.godot)，按 F5。WASD 移动，鼠标瞄准，左键开火，空格冲刺，三波后在撤离区按 E，结算按 R 重开。

## 本地回归

以下命令在仓库根目录运行，`godot` 指向 Godot 4.8 控制台程序。

```sh
godot --headless --path play --editor --quit
godot --headless --path play --fixed-fps 60 --script res://voyage/check.gd
godot --headless --path jobs/16_rift_salvager/project --editor --quit
godot --headless --path jobs/16_rift_salvager/project --fixed-fps 60 --script res://tools/smoke_test.gd
```

成功标志为 `VOYAGE PASS failures=0` 和 `RIFT PASS`。三维测试使用独立临时存档。资源署名、改动情况和各自的许可见 [第三方资源说明](THIRD_PARTY.md)。
