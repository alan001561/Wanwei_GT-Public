# 万味山海 · 琉璃潮洲｜开发交接

仓库 [alan001561/Wanwei_GT-Public](https://github.com/alan001561/Wanwei_GT-Public)。本分支是开发快照，不是已整合的新版本。需要游玩时优先下载较小的 `main` 分支。两者的 `play` 都是 2.2.0 桌面版。

## 在新目录接手

```sh
git -c core.autocrlf=false -c core.longpaths=true clone --branch handoff/r5-20261228 --single-branch https://github.com/alan001561/Wanwei_GT-Public.git Wanwei-R5
cd Wanwei-R5
git rev-parse HEAD
git status --porcelain
git fsck --full
```

核对交接方提供的提交号，确认没有改动。先读根目录 `README.md`、`THIRD_PARTY.md`、各组许可和所需脚本，再选择操作。以下命令从仓库根目录运行，需要 Python 3.11 以上。请先校验再导入，避免编辑器缓存干扰核对。

```sh
python -I -B studio-r5/verify_studio.py
```

`STUDIO PASS` 表示 `studio-r5` 文件与清单一致，不代表所有区块已经可以独立游玩。不要把整仓库作为一个 Godot 工程导入。

## 按目标选入口

- **正式版**：用 Godot 4.8 导入 `play/project.godot` 并按 F5。主场景是灯穗港。用独立测试档检查栈桥 E 接任务、F 登船、F6 存档、F9 读档。不要覆盖玩家数据。
- **写实候选**：保留原版。运行下方命令，在仓库外生成独立副本，导入新目录中的 `project.godot`。重点对照木石材质、灯火、植被、海面与远景，使用同一机位、时刻和天气。

```sh
python -I -B studio-r5/candidates/realism/restore.py ../Wanwei-Realism-New
```

- **区域制作**：`studio-r5/jobs/01_*` 至 `45_*` 是分组工程和工具；15 组是验收工具。不要在唯一工作副本上运行打包、冻结、导出或重建工具。第 38 组模型与随附贴图必须保留相对位置。打开模型时禁用脚本自动执行。
- **返程候选**：第 29 组原件缺访客脚本，改用 `studio-r5/candidates/29_silkstream/project`。从独立副本验证 `res://tests/verify.gd`，目标为 101 条断言、0 失败。
- **制作与历史**：根目录 `jobs`、`tools` 为较早的制作资料，编号与 `studio-r5/jobs` 不一一对应。`studio-r5/overlays` 是历史差异，`revisions` 是单组修订，不可整目录覆盖。部分打包工具依赖未随库提供的历史输入。

继续开发时从已核对的提交另建分支，交回改动范围、提交号、复现步骤、对比结果和待核项。`ci/wanwei-r5-20261227` 是正式版测试参考，不是开发入口。

本次不提供私人记录、存档、密钥、历史压缩包和本机环境。原组说明记录制作当时的范围；公开交接不代表对原创代码、美术、音乐或世界设定另行授予开源、转售或再许可权。原作者及第三方资源声明以随附说明为准。
