# 04_rooms 逐户检查表

检查口径：每户独立数据、独立主题和独立路线；`room_module.gd` 为统一运行时，但不复用同一个房间实例冒充二十户。静态检查已由 `tests/validate_rooms.ps1` 覆盖；Godot 运行冒烟用于确认场景可导入、可实例化。由于当前版本未接入 03 的外壳与真实角色控制器，双人对向通行和跨模块真实水路仍需总工程接入后复测。

| 房间 | 门槛 | 进出安全点 | 路线 | 独有细节 | 静态结构 | 引擎冒烟 |
|---|---:|---|---|---|---|---|
| H01 潮汤客栈 | (-16,40) | safe_enter / safe_exit | 门槛→柜台→汤灶→靠窗座位→后门安全点 | 蒸汽汤锅、潮木桌、观潮席 | PASS | PASS |
| H02 鱼市行栈 | (44,26) | safe_enter / safe_exit | 门槛→鱼台→称重台→冰鳞箱→临窗通道 | 鱼台、铜秤、鳞光水槽 | PASS | PASS |
| H03 糖灯工坊 | (84,6) | safe_enter / safe_exit | 门槛→拌糖桌→烘炉→灯罩架→冷却台 | 烘炉、灯罩、滴糖模具 | PASS | PASS |
| H04 茶楼 | (136,-44) | safe_enter / safe_exit | 门槛→茶台→屏风座→窗廊→安静角 | 茶台、潮纹屏风、悬灯茶席 | PASS | PASS |
| H05 海仓 | (-32,116) | safe_enter / safe_exit | 门槛→货架巷→登记桌→吊索柱→窗洞 | 分层货架、麻绳吊索、潮印木箱 | PASS | PASS |
| H06 观星阁 | (210,-158) | safe_enter / safe_exit | 门槛→星盘→望远镜→窗台→二楼读档点 | 铜星盘、望远镜、潮汐天图 | PASS | PASS |
| H07 贝壳浴房 | (-60,22) | safe_enter / safe_exit | 门槛→换衣席→贝壳池→香草架→排湿口 | 贝壳浴池、排湿窗、香草篮 | PASS | PASS |
| H08 风帆修补铺 | (-88,4) | safe_enter / safe_exit | 门槛→裁布台→缝线架→卷帆架→晾布 | 缝线架、风帆木框、晒布滑轮 | PASS | PASS |
| H09 灯芯医馆 | (-118,-16) | safe_enter / safe_exit | 门槛→问诊台→药草架→卧榻→晾药台 | 灯芯药柜、药包、低矮卧榻 | PASS | PASS |
| H10 潮邮驿站 | (-36,-12) | safe_enter / safe_exit | 门槛→寄存柜→分拣桌→封蜡架→取件位 | 封蜡、包裹柜、分拣绳线 | PASS | PASS |
| H11 月潮书屋 | (12,-20) | safe_enter / safe_exit | 门槛→书架→阅览桌→地图柜→静读席 | 潮纸书架、地图柜、月光阅读席 | PASS | PASS |
| H12 釉火窑坊 | (56,-18) | safe_enter / safe_exit | 门槛→拉坯台→釉料架→窑门→冷却台 | 琉璃小窑、釉料钵、拉坯台 | PASS | PASS |
| H13 海盐厨房 | (92,-24) | safe_enter / safe_exit | 门槛→备菜台→盐罐架→汤灶→排烟口 | 海盐罐、汤灶、贝壳刀架 | PASS | PASS |
| H14 鱼骨乐棚 | (130,-76) | safe_enter / safe_exit | 门槛→小台→乐器架→听潮席→风口 | 鱼骨弦架、潮鼓、演奏台 | PASS | PASS |
| H15 半月票亭 | (172,-88) | safe_enter / safe_exit | 门槛→票台→候船席→潮刻板→望船位 | 潮刻板、候船长凳、铜票匣 | PASS | PASS |
| H16 渔网晒室 | (206,-102) | safe_enter / safe_exit | 门槛→网架→浮标筐→修补台→风干位 | 渔网架、浮标筐、穿堂窗 | PASS | PASS |
| H17 潮汐档案室 | (-130,82) | safe_enter / safe_exit | 门槛→档案架→潮线桌→封存柜→抄录席 | 潮位卷轴、封存柜、贝灰书挡 | PASS | PASS |
| H18 山城香料铺 | (-168,96) | safe_enter / safe_exit | 门槛→香料墙→称量台→小炉→闻潮席 | 山椒罐墙、铜量匙、暖香炉 | PASS | PASS |
| H19 港灯仓房 | (246,-134) | safe_enter / safe_exit | 门槛→灯架→灯芯台→挂灯梁→检灯位 | 潮灯、灯芯台、挂灯梁 | PASS | PASS |
| H20 轻险瞭望屋 | (272,-180) | safe_enter / safe_exit | 门槛→信号灯→望潮桌→避风席→读档点 | 信号灯柱、潮线图、避风席 | PASS | PASS |

## 测试命令

```powershell
Set-Location .\Wanwei_GT\jobs\04_rooms
powershell -ExecutionPolicy Bypass -File .\tests\validate_rooms.ps1
```

## 未通过项 / 待总工程接入

- 03 组 `shells.json` 未在本机交付：当前未读取外部壳体，窗口只保持真实开口。
- 真实主机角色的正进、倒退、关门、转镜、退出、重入与两人对向通行：需要主工程角色控制器和 03 结构接入后复测。
- 二楼读档、夜间卸载恢复、断线恢复：模块已提供确定性安全点和 `serialize_state()` / `restore_state()`，需要主机存档系统做集成测试。
