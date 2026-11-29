# Ruinfall 地图工程

本目录由 Ruinfall 地图编辑器生成，不使用 Godot 的 PackedScene。

- `project.map.json`：工程元文件（名称、版本、场景与素材入口）。
- `scenes/main.scene.json`：场景文件，包含体素方块层、建筑层、区域层、地面高度与材质。
- `assets/block/blocks.collection.json`：方块素材集合。
- `assets/building/`：每个建筑一个 `.building.json` 文件。
- `assets/area/areas.collection.json`：区域素材集合。
- `resource/material/`：材质定义，引用贴图名称。
- `resource/model/`：模型定义，目前使用立方体占位。
- `resource/texture/`：贴图定义，使用纯色、GradientTexture2D 或 NoiseTexture2D 占位。

工程内所有引用都使用素材名称，不使用纯数字 id。场景中仅保存实例的位置、旋转与素材名。
