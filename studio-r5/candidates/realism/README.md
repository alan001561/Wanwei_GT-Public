# 万味山海 · 写实候选 2.2.0-realism.1

这是对本分支正式版 play 的独立增量，不能直接启动 overlay。仅供试验，未经发布审批。
使用未启动过编辑器的干净工作树，先运行工作室总校验。在仓库根执行：

`python -I -B studio-r5/candidates/realism/restore.py ../Wanwei-Realism-New`

目标必须不存在，且位于仓库外。工具核验正式版基线、候选和 1,226 份内容后再生成副本。
只打开新目录里的 project.godot，使用 Godot 4.8。首次运行需先导入；正式版使用原来的用户目录，
候选版另用 Wanwei_GT_R5_Realism。不要覆盖正式工程、主分支或玩家数据。

相对基线调整木石材质、街景、灯火、反射、植被、曝光与远景采样，并隔离应用名和用户目录。
acceptance.json 记录该快照在 Windows 下的功能与 OpenGL 检查，不代表公开版本或其他显卡表现。
