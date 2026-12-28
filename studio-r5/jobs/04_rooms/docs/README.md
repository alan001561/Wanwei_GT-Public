# 04_rooms｜二十处室内与无缝出入

本交付是《万味山海》琉璃潮洲灯穗港的独立室内叠加层，覆盖 H01–H20。模块根节点位于岛内原点，所有房间门槛、挂点和碰撞查询使用岛内坐标；总接入时再由主机统一加上 `Vector3(28672,-0.15,8192)`。

## 运行

从 `Wanwei_GT/jobs/04_rooms/project/` 执行：

```powershell
& ..\..\..\..\..\..\开放世界网站\.tools\godot-4.8\Godot_v4.8-stable_win64_console.exe --headless --editor --quit
& ..\..\..\..\..\..\开放世界网站\.tools\godot-4.8\Godot_v4.8-stable_win64_console.exe --headless --quit-after 3
```

交互演示场景：

```powershell
& ..\..\..\..\..\..\开放世界网站\.tools\godot-4.8\Godot_v4.8-stable_win64.exe --path . demo/demo.tscn
```

演示场景中使用方向键移动调试相机，PageUp/PageDown 切换 H01–H20，Enter 开关当前门，N 开启夜间灯火，D/L 切换低配装饰层。

## 模块接口

- `set_focus(p: Vector3)`
- `set_night(amount: float)`
- `set_low_detail(enabled: bool)`
- `floor_height(p: Vector3) -> float`
- `blocked(p: Vector3) -> bool`
- `anchors() -> Array`
- `set_door_open(door_id, open, duration)`
- `serialize_state()` / `restore_state(state)`
- `interior_manifest()`

门的碰撞体挂在 `AnimatableBody3D` 铰链节点下，开合动画和碰撞使用同一节点；门背安全点、外侧安全点、相机限制和设施挂点都以 `04_rooms/` 开头。

## 接入边界

03 组的 `shells.json` 在本机没有交付，因此本版不读取、不伪造外部壳体，也不铺重叠地板。每间房只生成室内地面、墙段、窗洞、门扇、生活设施和功能挂点；外部地表、海床、交易、背包、存档由主机接入。

## 资产与许可

本版全部为可编辑的 Godot 程序化几何和运行时材质，没有下载、登录、付费或商业游戏专有素材；因此不产生额外外部资产许可依赖。
