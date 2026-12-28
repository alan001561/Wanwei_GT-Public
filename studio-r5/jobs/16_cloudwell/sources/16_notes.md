# 16 组 · 试玩复测说明

## 从哪儿开始

本组根下 `project/project.godot` 默认打开 `res://demo/16_guest.tscn`。主镜头、太阳、手记、输入、局部存档与镜头避让都在演示层。独立区块入口为 `res://districts/glass_deep/16_cloudwell/module.tscn`。区块不要求任何其他游戏目录。第三人称以肩点跟随，未接外部角色时没有人物模型。

WASD 或方向键行走，Shift 快行，鼠标转镜，滚轮缩放，E 或左键动手，C 朝向下一段路，Tab 路图，R 开关返程引导。Esc 手记，F5 落笔，F9 续读，L 轻装，N 昼夜，M 静音，H 隐藏手记。触屏左侧拖动行走，右侧转镜，右下动手，左上路图，右上手记。手柄左、右摇杆行走与转镜，右肩快行，A 动手，X 对准，Y 路图，Start 手记，方向键上存下读。

循竹槽到断口，接水后等头田成熟。收一束云谷，沿主埂下行至井底的甑旁，添谷后等 4.2 秒，再取饭。回歇肩席送出，循路标到出生点南侧 7 米的返回席，保存成功才出现结束页。E 可重新出发，F9 可继续刚才的卷。可以不接水，直接走旱埂、西脊、桥下浅滩或长路。

## 原有依据与本次复核边界

本次只用已授权的本组工程、原始任务书和本机运行结果。下表保留任务书所列资料入口及其对应的可核查实现。先前外部页面的完整阅读笔记未保留下来，本次未联网补查。表内链接不作为已逐页核读、源码移植或素材授权的证明。

| 资料线索 | 在本工程里的判断与复核 |
|---|---|
| [Godot 的遮挡剔除](https://docs.godotengine.org/en/stable/tutorials/3d/occlusion_culling.html) 与 [可见范围](https://docs.godotengine.org/en/stable/tutorials/3d/visibility_ranges.html) | `16_land.gd` 仅在实岩内布置遮挡体，井口、桥洞和水面保持开放。长路按焦点挂接，稻穗在远处切换档位。无窗口可核节点进出，剔除收益须由真绘复测。 |
| [Godot 第三人称示例工程](https://github.com/godotengine/tps-demo) | 保留独立肩点与弹簧臂。没有移植人物和战斗输入。镜头单独读取实际竹槽与补片的三角面以避让，测试分别查靠近竹槽、井底抬头、灶角急转。 |
| [关卡尺度](https://book.leveldesignbook.com/process/blockout/metrics) 与 [环境叙事](https://book.leveldesignbook.com/process/env-art) | 以米制步面和原始层高做输入复测。水位、割茬和多出的餐具承担进度提示。桥上与桥下返程依赖三维路点，避免只按平面距离判路。 |

## 复验与资料隔离

在本组可写工作根，或由 `16_delivery.ps1 -Mode Readback` 创建的独立回读目录中运行。保留固定版本目录原样。PowerShell 包装器只对子进程指定本组临时目录、日志目录和应用数据目录，所有自动用例均无窗口。若自动找不到 Godot，传入本机已批准的控制台可执行文件作为 `-Godot` 参数。

```powershell
$ErrorActionPreference = 'Stop'
foreach ($s in @('guest','live','route','fresh','resume','reopen','recovery','input','map','walk','distance','camera','views','verify','water','audio','probe','geometry','module')) {
    & '.\sources\16_headless.ps1' -Task $s
}
node sources/16_inventory.mjs --check
```

`fresh`、`resume`、`reopen` 须依次运行，分别启动独立 Godot 进程。`live` 用引擎自动帧。`route`、`walk` 和 `distance` 用固定步长调用同一演示的帧逻辑，向视口投递输入。计时不能代替真机帧时间。`recovery` 只破坏自己新建的试验卷。`map` 检查逻辑坐标。`camera` 检验物理射线、可见竹槽三角面和取景方向。`views` 只写 `proof/structure/16_views.json` 的机位参数和状态，真绘数始终为 0。`*_before.txt` 是保留的改前失败记录。

访客卷仅供本地试玩，在独立可写工程的 `project/.cloudwell16/guest/` 中交替写入。测试使用平级的 `test*` 子目录。交付排除整个 `.cloudwell16`、`.local16` 和 `.godot`。不连接网络、主机存档或同洲工程。只读导出包下 `res://` 不可直接写档，发行存储应由宿主接入 `snapshot` 与 `restore`，本组未代改存储位置。

## 母件与错峰命令

现有 `.res` 可直接用。要复建几何和声音，先在本组隔离回读目录运行 `node sources/16_build.mjs`，再运行 `& '.\sources\16_headless.ps1' -Task pack`。这会重建本副本的 `16_plan.gd`、`16_catalog.gd`、模型、音源和结构记录，复测日常逻辑不需要重建。

任务书的三条标准命令如下。重导入和图形试玩留给总控错峰。只有中间一条以包装器的 `verify` 实际复测。无窗口 `guest` 只验加载与就绪。

```text
godot --headless --path project --import
godot --headless --path project --script res://tests/verify.gd
godot --path project --rendering-driver opengl3 -- --guest
```

真绘复跑入口是 `res://tests/16_views_test.gd`。仅供总控在已排期、独立存储且不向用户显示窗口的图形环境使用。以 Compatibility 和 OpenGL 3 启动 `--script res://tests/16_views_test.gd -- --master-capture`，不要加 `--fixed-fps`。脚本拒绝用无窗口空驱动出图。图形分支按同一路线留 22 帧及原始摘要、灶角 30 帧预热后的 240 帧间隔，写入复验副本中新建的 `proof/render/16_*/`。图形分支尚未执行。人物接触须宿主提供获准角色后另验，不能用空插口的机位代替。
