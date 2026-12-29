# 34 组 · 入口阶段素材核对

本轮仅使用本组已有的米制工艺母件、路网、生成脚本和专用材质。独立运行使用宿主系统可用的中文字体回退，未复制字体文件、引擎程序、商业角色、现成演员、音轨或他组资源进入 `project/`。

本轮新增外部原件的查用、取得、实例化、正式游戏接入均为 0。既有资料链接及其用途见 `sources/research/34_methods.md`，资料页不计入原件。`sources/masters/34_枣灯工坊.blend` 为已有组内可编辑母件，制作过程与部件定义在 `sources/art/`，已有网格清点见 `proof/34_masters.json`。仅记录项目归属和来源，不另行授予公开再分发许可。

本批检查得到 29 份 `.res` 网格和 29 个不同的 SHA-256。用可见场景节点实际引用的 `resource_path` 排重，入口测试覆盖 22 份。进一步把高低档、同源改色和同一器物的拆件合为一类，共有 17 类原件，独立演示挂载其中 16 类。这里的可见性取自场景树，尚未做 GPU 可见像素和正式游戏验收。

|原件类别|已有文件名，均带 `34_` 前缀及 `.res` 后缀|独立演示挂载|
|---|---|---|
|陶灶竹甑|steamer|1|
|枣脯案|preserves|1|
|供饭桌与添碗|meal、bowl|1，仅 meal|
|矮凳|bench|1|
|纱灯|lantern、lantern_far|2|
|回灯柱|wick|1|
|双轮食车|cart、wheel|2|
|保温食箱|chest|1|
|修轴架|repair|1|
|绢图案|ledger|1|
|晾枣架|laundry|1|
|驿馆与挑檐|hall、roof、roof_wind、roof_earth、eaves_far|4，未挂 eaves_far|
|门帘|valance、valance_teal|2|
|集摊|stall|1|
|运输牲畜|herd、brow、fore、hind、shank|0|
|石蕨|fern|1|
|萤伞|sprig|1|

复核时查 `proof/raw/34_entry_test.log` 的演示网格列表。一次装配的大量道路、崖面、灯绳网格和重复节点不增加原件计数。
