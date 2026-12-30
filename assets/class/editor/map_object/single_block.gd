@tool
class_name SingleBlock
extends StaticBody3D

## 独立方块：占据一个 1×1×1 米的格子，位置为格子中心。
## 碰撞由 StaticBody3D + CollisionShape3D 提供，外观由子节点 MeshInstance3D 的网格体提供。
## 每个面可以单独设定材质：set_face_material(face, material)；
## 传入 null 表示该面不使用任何材质（回退到 Godot 默认 3D 材质）。
## 相邻独立方块之间接触的面会被剔除：由 World 计算 hidden_faces 位掩码后调用 set_hidden_faces()。
##
## 面的顺序与 MultiBlock.Face 保持一致，便于笔刷等工具共用同一套面索引。

## 六个面。每个面的索引与 MultiBlock.Face 相同。
enum Face {
	POS_X = 0,
	NEG_X = 1,
	POS_Y = 2,
	NEG_Y = 3,
	POS_Z = 4,
	NEG_Z = 5,
}

const FACE_COUNT: int = 6

## 每个面的 [法线轴, 小块 i 的轴, 小块 j 的轴]，与 MultiBlock.FACE_AXES 相同。
const FACE_AXES: Array[Vector3i] = [
	Vector3i(0, 2, 1),  # +X
	Vector3i(0, 2, 1),  # -X
	Vector3i(1, 0, 2),  # +Y
	Vector3i(1, 0, 2),  # -Y
	Vector3i(2, 0, 1),  # +Z
	Vector3i(2, 0, 1),  # -Z
]
## 每个面的 UV 是否翻转：(x = 翻转 u, y = 翻转 v)，与 MultiBlock.FACE_UV_FLIP 相同。
const FACE_UV_FLIP: Array[Vector2] = [
	Vector2(1, 1), Vector2(0, 1), Vector2(0, 0), Vector2(0, 1), Vector2(0, 1), Vector2(1, 1),
]
## 每个面的朝外法线（局部坐标）。
const FACE_NORMALS: Array[Vector3] = [
	Vector3(1, 0, 0), Vector3(-1, 0, 0),
	Vector3(0, 1, 0), Vector3(0, -1, 0),
	Vector3(0, 0, 1), Vector3(0, 0, -1),
]

## 每个面单独设定的材质：键为面索引（Face），值为 Material。
## 没有出现在字典里的面使用 Godot 默认 3D 材质。推荐用 set_face_material() 修改；
## 直接编辑字典内容后需要调用 refresh_mesh() 才会重新生成网格。
@export var face_materials: Dictionary = {}:
	set(value):
		face_materials = value if value != null else {}
		refresh_mesh()

## 被相邻独立方块遮挡（剔除）的面的位掩码：第 face 位为 1 表示该面不生成。
@export var hidden_faces: int = 0:
	set(value):
		var masked := value & ((1 << FACE_COUNT) - 1)
		if hidden_faces == masked:
			return
		hidden_faces = masked
		refresh_mesh()

@export_tool_button("Refresh") var refresh_button: Callable = refresh_mesh

var collision: CollisionShape3D
var mesh_instance: MeshInstance3D


func _ready() -> void:
	add_shape()
	refresh_mesh()
	set_collision_layer_value(Layer3DName.Name.BUILDING, true)
	set_collision_layer_value(Layer3DName.Name.EDITOR_SINGLE_BLOCK, true)


## 面的朝外法线（局部坐标）。
static func face_normal(face: int) -> Vector3:
	if face < 0 or face >= FACE_COUNT:
		return Vector3.ZERO
	return FACE_NORMALS[face]


## 由（局部坐标下的）法线取得最接近的面索引；法线为零时返回 -1。
static func face_from_normal(normal: Vector3) -> int:
	if normal.length_squared() <= 0.000000000001:
		return -1
	var best_face := 0
	var best_value := -INF
	for face in range(FACE_COUNT):
		var value := normal.dot(FACE_NORMALS[face])
		if value > best_value:
			best_value = value
			best_face = face
	return best_face


## 取得某个面单独设定的材质；没有设定时返回 null（实际渲染使用 Godot 默认材质）。
func get_face_material(face: int) -> Material:
	if face < 0 or face >= FACE_COUNT:
		return null
	return face_materials.get(face, null) as Material


## 单独设置某个面的材质；material 传 null 表示该面不使用材质、恢复 Godot 默认材质。
func set_face_material(face: int, material: Material) -> void:
	if face < 0 or face >= FACE_COUNT:
		push_warning("SingleBlock: 无效的面 %d，已忽略。" % face)
		return
	if material == null:
		if not face_materials.has(face):
			return
		face_materials.erase(face)
	else:
		if face_materials.get(face) == material:
			return
		face_materials[face] = material
	refresh_mesh()


## 为全部六个面设置同一个材质；material 传 null 表示清除全部面的材质。
func set_all_face_materials(material: Material) -> void:
	if material == null:
		clear_face_materials()
		return
	var next_materials: Dictionary = {}
	for face in range(FACE_COUNT):
		next_materials[face] = material
	if next_materials == face_materials:
		return
	face_materials = next_materials


## 清除全部面的材质，全部恢复 Godot 默认材质。
func clear_face_materials() -> void:
	if face_materials.is_empty():
		return
	face_materials = {}


## 设置被相邻独立方块遮挡的面的位掩码（第 face 位为 1 表示剔除该面）。
func set_hidden_faces(mask: int) -> void:
	hidden_faces = mask


func is_face_hidden(face: int) -> bool:
	if face < 0 or face >= FACE_COUNT:
		return false
	return (hidden_faces & (1 << face)) != 0


## 取得局部点最靠近的面以及相关的预览信息：
## face（面索引）、tile（恒为 0）、distance（到该面的距离）、
## nearest_point（该面上离局部点最近的点）、center（该面的中心）。
func nearest_face_to_local_point(local_point: Vector3) -> Dictionary:
	var best_face := 0
	var best_coordinate := -INF
	for face in range(FACE_COUNT):
		var coordinate := local_point.dot(FACE_NORMALS[face])
		if coordinate > best_coordinate:
			best_coordinate = coordinate
			best_face = face
	var axis := best_face >> 1
	var normal: Vector3 = FACE_NORMALS[best_face]
	var nearest := local_point
	nearest[axis] = normal[axis] * 0.5
	for other in range(3):
		if other != axis:
			nearest[other] = clampf(local_point[other], -0.5, 0.5)
	return {
		"face": best_face,
		"tile": Vector2i.ZERO,
		"distance": nearest.distance_to(local_point),
		"nearest_point": nearest,
		"center": normal * 0.5,
	}


func add_shape() -> void:
	if not is_instance_valid(collision) or collision.get_parent() != self:
		collision = null
		for child in get_children():
			if child is CollisionShape3D:
				collision = child
				break
	if collision == null:
		collision = CollisionShape3D.new()
		collision.name = "CollisionShape3D"
		add_child(collision)
	var box: BoxShape3D
	if collision.shape is BoxShape3D:
		box = collision.shape
	else:
		box = BoxShape3D.new()
		collision.shape = box
	box.size = Vector3.ONE
	collision.position = Vector3.ZERO

	if not is_instance_valid(mesh_instance) or mesh_instance.get_parent() != self:
		mesh_instance = null
		for child in get_children():
			if child is MeshInstance3D:
				mesh_instance = child
				break
	if mesh_instance == null:
		mesh_instance = MeshInstance3D.new()
		mesh_instance.name = "MeshInstance3D"
		add_child(mesh_instance)
	mesh_instance.set_layer_mask_value(Layer3DName.Name.BUILDING, true)
	mesh_instance.set_layer_mask_value(Layer3DName.Name.EDITOR_SINGLE_BLOCK, true)


## 重新生成网格体：只生成没有被相邻独立方块遮挡的面，每个面一个 surface。
func refresh_mesh() -> void:
	add_shape()
	mesh_instance.mesh = _generate_mesh()


func _generate_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.resource_name = "SingleBlockMesh"
	for face in range(FACE_COUNT):
		if is_face_hidden(face):
			continue
		var axes: Vector3i = FACE_AXES[face]
		var axis_normal := axes.x
		var axis_i := axes.y
		var axis_j := axes.z
		var normal: Vector3 = FACE_NORMALS[face]
		var flip: Vector2 = FACE_UV_FLIP[face]

		# 四个角：a 沿 i 轴、b 沿 j 轴，范围 [-0.5, 0.5]。
		var corner_ab := [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]
		var points: Array[Vector3] = []
		var corner_uvs: Array[Vector2] = []
		for ab: Vector2 in corner_ab:
			var point := Vector3.ZERO
			point[axis_normal] = normal[axis_normal] * 0.5
			point[axis_i] = ab.x
			point[axis_j] = ab.y
			points.append(point)
			var u := ab.x + 0.5
			var v := ab.y + 0.5
			if flip.x > 0.5:
				u = 1.0 - u
			if flip.y > 0.5:
				v = 1.0 - v
			corner_uvs.append(Vector2(u, v))

		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var uvs := PackedVector2Array()
		var indices := PackedInt32Array()
		_append_triangle(verts, normals, uvs, indices,
				points[0], points[1], points[2],
				corner_uvs[0], corner_uvs[1], corner_uvs[2], normal)
		_append_triangle(verts, normals, uvs, indices,
				points[0], points[2], points[3],
				corner_uvs[0], corner_uvs[2], corner_uvs[3], normal)
		if verts.is_empty():
			continue

		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var surface := mesh.get_surface_count() - 1
		var face_material := get_face_material(face)
		if face_material != null:
			mesh.surface_set_material(surface, face_material)
	return mesh


## 添加一个三角形，统一成 Godot 的顺时针正面朝向，并写入顶点、法线、UV、索引。
func _append_triangle(
		verts: PackedVector3Array, normals: PackedVector3Array,
		uvs: PackedVector2Array, indices: PackedInt32Array,
		a: Vector3, b: Vector3, c: Vector3,
		uv_a: Vector2, uv_b: Vector2, uv_c: Vector2,
		normal: Vector3
) -> void:
	var geometric := (b - a).cross(c - a)
	if geometric.length_squared() <= 0.000000000001:
		return
	if geometric.dot(normal) > 0.0:
		# 从面外侧看为逆时针，而 Godot 的正面是顺时针：交换后两个顶点。
		var swap_point := b
		b = c
		c = swap_point
		var swap_uv := uv_b
		uv_b = uv_c
		uv_c = swap_uv
	var base := verts.size()
	verts.push_back(a)
	verts.push_back(b)
	verts.push_back(c)
	normals.push_back(normal)
	normals.push_back(normal)
	normals.push_back(normal)
	uvs.push_back(uv_a)
	uvs.push_back(uv_b)
	uvs.push_back(uv_c)
	indices.push_back(base)
	indices.push_back(base + 1)
	indices.push_back(base + 2)


## 启用或禁用选择轮廓（与 MultiBlock 相同的轮廓效果）。
func set_outline(b: bool = true) -> void:
	add_shape()
	if b:
		mesh_instance.material_overlay = ShaderGetter.get_outline_3d()
	else:
		mesh_instance.material_overlay = null
