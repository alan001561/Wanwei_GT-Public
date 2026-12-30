# 清单说明

本目录是 R5 后补交的机器可读清单。基准：公开仓库 `handoff/r5-20261228`，提交 `268bbbfd36e17971c8b28e8292bbb52ca45671c3`；补交分支：`handoff/r5-supplement-20261231`。

## 文件

| 文件 | 内容 |
|---|---|
| `items.csv` | 73 个条目：12 个新增/参考资料条目、META、1 个许可待核条目、30 个 GT22R 缺失条目、30 个 B2 缺失条目 |
| `files.csv` | 本包 3,506 个内容文件的相对路径、字节、SHA-256 和所属条目 |
| `license-pending.csv` | 35 张环境观察外部参考图的路径、字节、SHA-256；未入包 |
| `package.json` | 基线、分支、内容文件数/字节、唯一散列、条目摘要 |
| `SHA256SUMS.txt` | 本交接目录所有文件（除本文件自身）的 SHA-256 列表 |
| `README.md` | 本说明 |

## 列与口径

- `items.csv` 的 `final_bucket` 取值为：`已回读`、`已打包待转`、`未找到`、`许可待核`、`测试未过`。本批没有 `已打包待转` 条目。
- `in_branch=yes` 表示该条目文件已在公开补交分支；`no` 表示未入包或没有可入包文件。`测试未过` 的条目也可以 `in_branch=yes`。
- `file_count`、`bytes`、`unique_hashes`、`unique_bytes`、`item_sha256` 只统计该条目在 **本交接目录内**的内容文件；不含本 README、manifest 文件以及被明确排除的缓存/底座/引擎。
- 条目 SHA-256 算法：把该条目的文件按交接目录相对路径排序，每行写成 `<文件SHA256>  <相对路径>`（两个空格、UTF-8、正斜杠、十六进制小写、末尾 LF），再将全部行按 UTF-8 取 SHA-256。`CHAR-04` 等有重复文件时另给 `unique_hashes` / `unique_bytes`。
- 缺失条目的 `file_count=0`、`bytes=0`、`item_sha256` 为空；GT22R 行另给任务书的 `taskbook_bytes` / `taskbook_sha256`。B2 行没有任务书，未伪造名称、目录或散列。
- `GT22R` 与 `B2` 是两套不同编号；没有把 GT22R-46 的名称、目录或结论套到 B2-046。
- 外部参考图只在 `license-pending.csv` 中出现，未在本包内分发；其许可未核。 
- 内容文件合计 3,506 个、2,059,207,247 字节；其中唯一内容散列数与字节见 `package.json`。
- 原测试记录、依赖、许可和未过项在各条目的 `license`、`dependencies`、`reproducible_test`、`unresolved` 字段及对应交付文档中。本次只做导入/回读核对，没有重跑全部项目验收。
