# Ruinfall 3D 体素地图编辑器

本目录是地图编辑器的全部代码与场景。编辑器**只负责编辑与工程/存档读写**，不包含玩家角色、破坏/建造操作等实际游玩体验。

> 目录名按需求写作 `assets/map_editior`（不是 `editor`）。

## 运行

在 Godot 中单独运行：

`res://assets/map_editior/map_editor.tscn`

或在命令行：

```bash
godot --path . res://assets/map_editior/map_editor.tscn
```

项目本身启用了无边框窗口；编辑器场景在启动时会重新打开窗口边框、关闭透明窗口并设置为可调整大小的窗口。主游戏场景不会被修改。

首次启动会尝试加载示例工程 `res://map_projects/demo_city`。点击顶部“新建”可得到 16×16×16 的空白工程。

## 功能概览

- 1 米网格、三维体素场景，默认场景尺寸 16×16×16（可调 1–128）。
- 三个独立内容层：
  - **方块层**：每格最多一个方块，可绘制/擦除/吸取。
  - **建筑层**：建筑可跨多个网格，允许重叠；重叠格显示红色提示框，提示框可关闭且永远不会写入工程。
  - **区域层**：实例化真正的 `Area3D`（带 BoxShape），为未来触发器/区域逻辑预留。
- 可选平滑高度场地面：
  - 灰度图导入/导出；
  - 每格独立材质；
  - 抬高、降低、平滑、材质笔刷；
  - 工程中保存浮点高度数据而不是灰度图片。
- 素材系统：
  - 方块保存为一个集合；每个建筑保存为独立文件；
  - 材质、模型、贴图是独立资源，通过名称被方块/建筑引用；
  - 方块可选模型（当前提供整块、半砖、柱子、宽体等立方体占位模型）；
  - 贴图使用纯色 / `GradientTexture2D` / `NoiseTexture2D` 参数占位。
- 工程可保存为**文件夹**或**单个 ZIP**，也可从任意指定路径读取。
- 方块按 8³ 分块、MultiMesh 合批；远离摄像机的块会释放渲染节点，靠近时重建。
- 独立的游戏存档系统：保存/读取运行时方块的剩余血量、建筑剩余血量、地面修改，与工程文件完全分离。
- 可调用 `assets/map_generator/demo` 的城市生成器，把生成的二维城市转换成编辑器场景（建筑素材、区域、地面材质）。
- 撤销/重做（场景编辑，最多 32 步）。
- 工程内所有素材引用都使用**名称**，不使用纯数字 id。

## 操作

| 操作 | 说明 |
| --- | --- |
| 右键拖动 | 旋转视角 |
| 中键拖动 | 平移视角 |
| 滚轮 | 缩放 |
| W / A / S / D | 水平移动焦点（Shift 加速） |
| F | 聚焦场景中心 |
| 左键 | 当前工具操作 |
| ↑ / ↓ 或 PgUp / PgDn | 改变方块层当前 Y |
| R | 旋转建筑预览，或旋转选中的建筑 |
| G | 切换地面编辑 |
| Delete | 删除选中的建筑/区域 |
| Ctrl+Z / Ctrl+Y | 撤销 / 重做 |
| Ctrl+S / Ctrl+Shift+S | 保存 / 另存为文件夹 |
| Ctrl+O / Ctrl+N | 打开工程文件夹 / 新建 |

左侧素材库按分类双击可编辑素材。右侧检查器包含当前层、工具、场景尺寸、地面、显示开关、选中对象和性能信息。

## 工程目录结构

未压缩工程示例（`map_projects/demo_city`）：

```text
demo_city/
  project.map.json                         工程元文件
  README.md
  scenes/
	main.scene.json                        场景（方块/建筑/区域/地面）
  assets/
	block/
	  blocks.collection.json               方块集合
	building/
	  house_small.building.json            每个建筑一个文件
	  gen_res_2x3x2.building.json
	  ...
	area/
	  areas.collection.json                区域集合
  resource/
	material/
	  mat_grass.material.json              独立材质
	model/
	  cube_full.model.json                 独立模型（立方体占位）
	texture/
	  tex_grass_noise.texture.json         独立贴图参数
```

`project.map.json` 记录格式版本、工程名、场景入口和各类素材目录；它**不是** Godot 工程文件，也不引用 `PackedScene`。

### 场景格式要点

`scenes/main.scene.json` 是普通 JSON，主要结构：

```json
{
  "format": "ruinfall.scene",
  "version": 1,
  "size": { "x": 24, "y": 16, "z": 32 },
  "ground": {
	"enabled": true,
	"width": 24,
	"depth": 32,
	"heights": [[0.0, 0.0, "..."], "..."],
	"materials": [["mat_grass", "mat_asphalt", "..."], "..."]
  },
  "layers": {
	"blocks": {
	  "cells": [
		{ "p": [1, 0, 1], "block": "stone" }
	  ]
	},
	"buildings": {
	  "objects": [
		{ "asset": "house_small", "pos": [4, 0, 4], "rotation": 0, "uid": 7 }
	  ]
	},
	"areas": {
	  "objects": [
		{ "asset": "area_residential", "pos": [0, 0, 0], "size": [12, 4, 12], "rotation": 0, "uid": 8 }
	  ]
	}
  }
}
```

- 空格子不写入文件；方块层只记录实际存在的方块。
- 方块/建筑/区域实例引用素材名称；`uid` 只是实例标识，不是素材 id。
- 方块可选 `health` 覆盖基础血量；游戏内存档另有完整剩余血量。
- 地面的浮点高度场精度高于灰度图，并保存每格材质。
- 重叠提示框、选中框、网格预览完全属于编辑器视图，不会出现在上述 JSON 中。

材质/模型/贴图文件都是独立 JSON，例如：

```json
{
  "format": "ruinfall.material",
  "version": 1,
  "material": {
	"name": "mat_grass",
	"albedo": "#ffffff",
	"roughness": 0.98,
	"metallic": 0.0,
	"texture": "tex_grass_noise"
  }
}
```

## 游戏存档（与工程分离）

相关代码：

- `core/map_runtime.gd`：运行时场景构建、方块/建筑破坏与建造 API、剩余血量、地面修改。
- `core/game_save.gd`：`.sav.json` 存档读写。

存档格式为 `ruinfall.game_save`，保存：

- 当前所有方块及其剩余血量；
- 当前所有建筑及其剩余血量、位置、旋转、素材名；
- 区域实例；
- 地面完整高度与材质；
- 工程名、场景尺寸、保存时间。

读取存档需要先加载对应地图工程以解析素材。编辑器右侧“保存运行时快照/读取快照”可以验证这套系统：读取只应用到临时运行时，不会修改当前工程。

使用示例：

```gdscript
const MapProject = preload("res://assets/map_editior/core/map_project.gd")
const MapRuntime = preload("res://assets/map_editior/core/map_runtime.gd")

var project = MapProject.load_from("res://map_projects/demo_city")["project"]
var runtime := MapRuntime.new()
add_child(runtime)
runtime.load_project(project)

runtime.damage_block(Vector3i(2, 0, 2), 20)
runtime.place_block(Vector3i(3, 0, 3), "stone")
runtime.damage_building(uid, 50)
runtime.set_ground_height(4, 4, 1.5)
runtime.save_game("user://player_save.sav.json")

# 恢复时先 load_project，再 load_game。
```

## 地图生成器

生成器仍在 `assets/map_generator/demo`。修改内容：

- `city_map.gd` 新增 `to_editor_data()`：输出 tile/zones/materials/buildings/labels 等纯数据，不依赖 Node2D 绘制。
- `demo_tile_generator.gd` 新增静态 `generate_editor_data(width, height, seed)`，供编辑器无节点调用。

编辑器顶部的“生成城市”会把生成结果导入当前工程，自动创建匹配尺寸的建筑素材、区域实例和地面材质；生成后用 Ctrl+Z 可以撤回场景（生成时新增的建筑素材会保留，可手动删除）。

## 动态剔除与卸载

- `core/block_chunk_renderer.gd` 将方块按 8×8×8 分块：
  - 每个块内按“模型 + 材质”合并为 MultiMesh；
  - 仅构建摄像机视锥内且距离范围内的块；
  - 超过渲染距离 + 卸载余量后释放节点；靠近时从场景数据重建；
  - 空块记录在 `_known_empty`，避免反复扫描。
- 建筑按距离/视锥切换可见性；建筑数量通常远小于方块，节点保留。
- 地面是单块平滑网格（128×128 只有 32768 个三角形），未再分块。
- 右侧“渲染距离”滑杆可调整；性能栏实时显示载入块、实例数、建筑/区域和地面三角形数。

## 代码结构

```text
map_editior/
  map_editor.tscn / map_editor.gd      入口、3D 交互、窗口边框、撤销/重做
  core/
	scene_data.gd                      场景数据模型与地面高度场
	map_project.gd                     工程模型、默认素材、序列化
	project_io.gd                      文件夹/ZIP 读写
	asset_factory.gd                   材质/贴图/立方体模型资源构建
	block_chunk_renderer.gd            体素分块渲染与动态卸载
	building_renderer.gd               建筑渲染、重叠提示、选中框
	area_renderer.gd                   Area3D 区域渲染与拾取
	ground_renderer.gd                 平滑地面网格、碰撞与材质
	map_runtime.gd                     运行时构建、破坏/建造 API、血量
	game_save.gd                       独立游戏存档格式
  editor/
	editor_ui.gd                       全部 UI
	editor_camera.gd                   轨道摄像机
	asset_editor_dialog.gd             通用素材编辑窗
	city_importer.gd                   生成器 -> 编辑器场景
```

## 当前边界与后续扩展

- 模型统一使用立方体占位；`model` 文件中的 `source` 字段已预留，可扩展为外部 `.glb/.obj` 路径。
- 贴图使用参数化占位，不保存 PNG；将来可把二进制贴图加入 `ProjectIO` 的文件映射。
- 区域层目前只创建带 BoxShape 的 `Area3D` 和元数据，具体用途留待玩法层定义。
- 游戏内实际破坏/建造的输入与表现不在本编辑器范围内；`map_runtime.gd` 已提供数据与存档接口。
