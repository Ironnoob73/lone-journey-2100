@tool
class_name MultiBlock
extends StaticBody3D

## Rewrite by Deepseek V4.1 flash 1214
## 多格矩形体：碰撞盒 + 自动生成的倒角矩形网格体。
##
## 每个面在虚拟平面上都是 size 大小的矩形，按 1 米见方切成小块（tile）。
## 倒角由边缘的弯折映射生成：平面部分的虚拟范围是 [-(半边-bevel_distance), 半边-bevel_distance]，
## 剩余边缘按圆弧折到棱和角上（每条棱由相邻两个面区域各占一半、在 45° 处相接，
## 每个角由相邻三个面的区域各占一份）。因此每个小块连同紧邻它的倒角是一块连续曲面，
## 共用同一材质与连续 UV：靠倒角的小块，平面部分只使用原始 0..1 UV 中剩余的那段区间，
## 被倒角切掉的边缘 UV 区间正好铺在倒角上。
## 全部顶点按位置焊接后统一按面积加权累加法线（平滑着色），最后按材质拆分 surface。
##
## 小块材质用 set_tile_material(face, Vector2i(i, j), material) 单独设定；
## 没有设定（或设为 null）的小块及其倒角部分统一使用默认材质 material。
## i、j 的方向以及 UV 约定见 Face 与 FACE_AXES。

## 六个面。每个面的小块索引 [i, j] 范围是 [0, 边长)：
##   ±X 面：i 沿 +Z，j 沿 +Y
##   ±Y 面：i 沿 +X，j 沿 +Z
##   ±Z 面：i 沿 +X，j 沿 +Y
## 每个小块在虚拟平面内占据 1×1，UV 在块内为 0..1：u 沿 i 轴、v 沿 j 轴，
## 已按从面外侧观看正立的方向翻转。贴图靠边的部分会跟着材质一起延伸到倒角上。
enum Face {
	POS_X = 0,
	NEG_X = 1,
	POS_Y = 2,
	NEG_Y = 3,
	POS_Z = 4,
	NEG_Z = 5,
}

const FACE_COUNT: int = 6

## 每个面的 [法线轴, 小块 i 的轴, 小块 j 的轴]。
const FACE_AXES: Array[Vector3i] = [
	Vector3i(0, 2, 1),  # +X
	Vector3i(0, 2, 1),  # -X
	Vector3i(1, 0, 2),  # +Y
	Vector3i(1, 0, 2),  # -Y
	Vector3i(2, 0, 1),  # +Z
	Vector3i(2, 0, 1),  # -Z
]
## 每个面的法线方向（+1 / -1）。
const FACE_SIGNS: Array[float] = [1.0, -1.0, 1.0, -1.0, 1.0, -1.0]
## 每个面 UV 是否翻转：(x = 翻转 u, y = 翻转 v)，使贴图从面外侧看是正立的。
const FACE_UV_FLIP: Array[Vector2] = [
	Vector2(1, 1), Vector2(0, 1), Vector2(0, 0), Vector2(0, 1), Vector2(0, 1), Vector2(1, 1),
]

## 小于该距离（米）的倒角会被当作 0（直角），避免生成肉眼不可见又容易退化的微小面。
const _MIN_BEVEL_DISTANCE: float = 0.0001
## 小于该长度（米）的退化线段/平面会被跳过（远小于顶点焊接精度）。
const _LENGTH_EPSILON: float = 0.000000001

@export var size: Vector3i = Vector3i(1, 1, 1):
	set(value):
		size = value
		set_size(value)

## 倒角距离（米）：面平面相对原矩形表面向内缩进的宽度，也是圆角半径。
## 实际使用的值会被限制在最短边的一半以内。
@export_range(0.0, 0.5, 0.001, "or_greater", "suffix:m") var bevel_distance: float = 0.05:
	set(value):
		bevel_distance = maxf(value, 0.0)
		refresh()

## 倒角细分程度：每个面的倒角区域沿圆弧方向的细分段数。
## 一条棱由相邻两面各 bevel_steps 段拼成，越大棱和角越接近圆弧。
@export_range(1, 16, 1) var bevel_steps: int = 2:
	set(value):
		bevel_steps = clampi(value, 1, 16)
		refresh()

## 默认材质：没有单独设置材质的小块（以及它们的倒角部分）都使用它。
## 为空时回退到 Godot 的默认网格材质。
@export var material: Material:
	set(value):
		material = value
		refresh()

## 每个小块的材质覆盖。键为 Vector3i(face, i, j)（可用 tile_key() 生成），值为 Material。
## 未出现在字典里（或值为 null）的小块使用默认材质 material，
## 该材质同时延伸到这块小块周围的倒角区域。
## 推荐用 set_tile_material() 修改；直接编辑字典内容后需要调用 refresh() 才会重新生成网格。
@export var tile_materials: Dictionary = {}:
	set(value):
		tile_materials = value if value != null else {}
		refresh()

@export_tool_button("Refresh") var refresh_button: Callable = refresh


var collision: CollisionShape3D
var mesh_instance: MeshInstance3D


func _ready() -> void:
	refresh()
	set_collision_layer_value(Layer3DName.Name.BUILDING, true)
	set_collision_layer_value(Layer3DName.Name.EDITOR_MULTI_BLOCK, true)


func refresh() -> void:
	set_size(size)


## 生成小块材质字典使用的键：Vector3i(face, tile.x, tile.y)。
static func tile_key(face: int, tile: Vector2i) -> Vector3i:
	return Vector3i(face, tile.x, tile.y)


## 某个面的小块网格尺寸：x 为 i 方向块数，y 为 j 方向块数。
func get_tile_grid_size(face: int) -> Vector2i:
	if face < 0 or face >= FACE_COUNT:
		return Vector2i.ZERO
	var axes: Vector3i = FACE_AXES[face]
	return Vector2i(maxi(size[axes.y], 1), maxi(size[axes.z], 1))


func is_valid_tile(face: int, tile: Vector2i) -> bool:
	if face < 0 or face >= FACE_COUNT:
		return false
	var grid := get_tile_grid_size(face)
	return tile.x >= 0 and tile.y >= 0 and tile.x < grid.x and tile.y < grid.y


## 取得某个小块单独设置的覆盖材质；没有设置时返回 null（实际渲染使用默认材质 material）。
func get_tile_material(face: int, tile: Vector2i) -> Material:
	return tile_materials.get(tile_key(face, tile), null) as Material


## 单独设置某个小块的材质；material 传 null 表示清除覆盖、恢复默认材质 material。
## 该材质同时应用于这个小块周围与它相邻的那部分倒角。
func set_tile_material(face: int, tile: Vector2i, material: Material) -> void:
	if not is_valid_tile(face, tile):
		push_warning("MultiBlock: 无效的小块 %s（面 %d），已忽略。" % [tile, face])
		return
	var key := tile_key(face, tile)
	if material == null:
		if not tile_materials.has(key):
			return
		tile_materials.erase(key)
	else:
		if tile_materials.get(key) == material:
			return
		tile_materials[key] = material
	refresh()


## 清除所有小块的单独材质设置，全部恢复使用默认材质 material。
func clear_tile_materials() -> void:
	if tile_materials.is_empty():
		return
	tile_materials = {}


## 面的朝外法线（局部坐标）。
static func face_normal(face: int) -> Vector3:
	match face:
		Face.POS_X:
			return Vector3(1, 0, 0)
		Face.NEG_X:
			return Vector3(-1, 0, 0)
		Face.POS_Y:
			return Vector3(0, 1, 0)
		Face.NEG_Y:
			return Vector3(0, -1, 0)
		Face.POS_Z:
			return Vector3(0, 0, 1)
		Face.NEG_Z:
			return Vector3(0, 0, -1)
	return Vector3.ZERO


## 由（局部坐标下的）法线取得最接近的面索引；法线为零时返回 -1。
## 倒角处的法线是斜的，按最大分量归到相邻的某个面。
static func face_from_normal(normal: Vector3) -> int:
	if normal.length_squared() <= 0.000000000001:
		return -1
	var best_face := -1
	var best_value := -INF
	for face in range(FACE_COUNT):
		var value := normal.dot(face_normal(face))
		if value > best_value:
			best_value = value
			best_face = face
	return best_face


## 方块的外半尺寸（未考虑倒角）。
func get_half_size() -> Vector3:
	var dims := Vector3(float(maxi(size.x, 1)), float(maxi(size.y, 1)), float(maxi(size.z, 1)))
	return dims * 0.5


## 各轴平面部分相对中心的半宽（外半尺寸减去实际生效的倒角距离）。
func get_inner_size() -> Vector3:
	var half := get_half_size()
	var bevel := clampf(bevel_distance, 0.0, minf(half.x, minf(half.y, half.z)))
	if bevel <= _MIN_BEVEL_DISTANCE:
		bevel = 0.0
	return Vector3(maxf(half.x - bevel, 0.0), maxf(half.y - bevel, 0.0), maxf(half.z - bevel, 0.0))


## 局部坐标下的点（通常是射线命中点或光标位置）落在某个面的哪个小块上。
## 先按该面的法线轴与 i、j 轴约定计算，再把结果限制在有效范围内。
func tile_from_local_position(face: int, local_position: Vector3) -> Vector2i:
	if face < 0 or face >= FACE_COUNT:
		return Vector2i.ZERO
	var axes: Vector3i = FACE_AXES[face]
	var grid := get_tile_grid_size(face)
	var half_i := float(grid.x) * 0.5
	var half_j := float(grid.y) * 0.5
	var tile_i := clampi(floori(local_position[axes.y] + half_i), 0, grid.x - 1)
	var tile_j := clampi(floori(local_position[axes.z] + half_j), 0, grid.y - 1)
	return Vector2i(tile_i, tile_j)


## 某个小块在面平面上的中心点（局部坐标）。平面相对外表面向内缩进倒角距离。
func tile_face_center_local(face: int, tile: Vector2i) -> Vector3:
	if face < 0 or face >= FACE_COUNT:
		return Vector3.ZERO
	var axes: Vector3i = FACE_AXES[face]
	var half := get_half_size()
	var inner := get_inner_size()
	var point := Vector3.ZERO
	point[axes.x] = FACE_SIGNS[face] * inner[axes.x]
	point[axes.y] = -half[axes.y] + float(tile.x) + 0.5
	point[axes.z] = -half[axes.z] + float(tile.y) + 0.5
	return point


## 找到一个局部点最靠近的面以及对应的预览信息：
## face（面索引）、tile（该面上的小块）、distance（到面的距离）、
## nearest_point（面上离该点最近的点）、center（该小块的表面中心）。
func nearest_face_to_local_point(local_point: Vector3) -> Dictionary:
	var half := get_half_size()
	var best_face := 0
	var best_distance := INF
	var best_point := Vector3.ZERO
	for face in range(FACE_COUNT):
		var axes: Vector3i = FACE_AXES[face]
		var point := local_point
		point[axes.x] = FACE_SIGNS[face] * half[axes.x]
		point[axes.y] = clampf(local_point[axes.y], -half[axes.y], half[axes.y])
		point[axes.z] = clampf(local_point[axes.z], -half[axes.z], half[axes.z])
		var distance := point.distance_to(local_point)
		if distance < best_distance:
			best_distance = distance
			best_face = face
			best_point = point
	var tile := tile_from_local_position(best_face, local_point)
	return {
		"face": best_face,
		"tile": tile,
		"distance": best_distance,
		"nearest_point": best_point,
		"center": tile_face_center_local(best_face, tile),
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

	if not is_instance_valid(mesh_instance) or mesh_instance.get_parent() != collision:
		mesh_instance = null
		for child in collision.get_children():
			if child is MeshInstance3D:
				mesh_instance = child
				break
	if mesh_instance == null:
		mesh_instance = MeshInstance3D.new()
		mesh_instance.name = "MeshInstance3D"
		collision.add_child(mesh_instance)
	mesh_instance.set_layer_mask_value(Layer3DName.Name.BUILDING, true)
	mesh_instance.set_layer_mask_value(Layer3DName.Name.EDITOR_MULTI_BLOCK, true)


func set_size(value: Vector3i) -> void:
	add_shape()
	var col_shape: BoxShape3D
	if collision.shape is BoxShape3D:
		col_shape = collision.shape
	else:
		col_shape = BoxShape3D.new()
		collision.shape = col_shape
	col_shape.size = value
	collision.position = Vector3(
			0.0 if value.x % 2 != 0 else 0.5,
			0.0 if value.y % 2 != 0 else 0.5,
			0.0 if value.z % 2 != 0 else 0.5
		)

	_rebuild_mesh()


func _rebuild_mesh() -> void:
	if not is_instance_valid(mesh_instance):
		return
	mesh_instance.mesh = _generate_mesh()


## 生成带倒角的矩形网格体（局部坐标，中心在原点）。
func _generate_mesh() -> ArrayMesh:
	var builder := MeshBuilder.new()
	var dims := Vector3(float(maxi(size.x, 1)), float(maxi(size.y, 1)), float(maxi(size.z, 1)))
	var half := dims * 0.5
	var bevel := clampf(bevel_distance, 0.0, minf(half.x, minf(half.y, half.z)))
	if bevel <= _MIN_BEVEL_DISTANCE:
		bevel = 0.0
	# inner 用 64 位浮点保存：面与面交界处的坐标要按位一致，才能可靠地焊接成同一顶点。
	var inner := PackedFloat64Array([
			maxf(half.x - bevel, 0.0),
			maxf(half.y - bevel, 0.0),
			maxf(half.z - bevel, 0.0),
	])
	var steps := clampi(bevel_steps, 1, 16)

	_build_face_tiles(builder, half, inner, bevel, steps)
	return builder.build_mesh()


## 六个面：每个小块在虚拟平面中仍是原始的 1 米方块（UV 覆盖 0..1），
## 映射到三维时，超出 inner 的边缘按圆弧折到倒角上（见 _surface_point）。
## 小块和它折出来的倒角共用同一材质，因此材质会自然延伸进倒角区域。
func _build_face_tiles(builder: MeshBuilder, half: Vector3, inner: PackedFloat64Array, bevel: float, steps: int) -> void:
	for face in range(FACE_COUNT):
		var face_axes: Vector3i = FACE_AXES[face]
		var axis_normal := face_axes.x
		var axis_i := face_axes.y
		var axis_j := face_axes.z
		var half_i := half[axis_i]
		var half_j := half[axis_j]
		var inner_i := inner[axis_i]
		var inner_j := inner[axis_j]
		var normal_sign := FACE_SIGNS[face]
		var flip: Vector2 = FACE_UV_FLIP[face]
		var count_i := int(round(half_i * 2.0))
		var count_j := int(round(half_j * 2.0))
		for tile_i in range(count_i):
			var tile_i_origin := -half_i + float(tile_i)
			var samples_i := _tile_axis_samples(tile_i_origin, tile_i_origin + 1.0, inner_i, bevel, steps)
			for tile_j in range(count_j):
				var tile_j_origin := -half_j + float(tile_j)
				var samples_j := _tile_axis_samples(tile_j_origin, tile_j_origin + 1.0, inner_j, bevel, steps)
				var tile_material := _effective_material(face, tile_i, tile_j)
				for sample_i in range(samples_i.size() - 1):
					var a0 := samples_i[sample_i]
					var a1 := samples_i[sample_i + 1]
					var fraction_i0 := clampf(a0 - tile_i_origin, 0.0, 1.0)
					var fraction_i1 := clampf(a1 - tile_i_origin, 0.0, 1.0)
					for sample_j in range(samples_j.size() - 1):
						var b0 := samples_j[sample_j]
						var b1 := samples_j[sample_j + 1]
						var fraction_j0 := clampf(b0 - tile_j_origin, 0.0, 1.0)
						var fraction_j1 := clampf(b1 - tile_j_origin, 0.0, 1.0)
						var p00 := _surface_point(axis_normal, axis_i, axis_j, normal_sign, a0, b0, inner, bevel)
						var p10 := _surface_point(axis_normal, axis_i, axis_j, normal_sign, a1, b0, inner, bevel)
						var p11 := _surface_point(axis_normal, axis_i, axis_j, normal_sign, a1, b1, inner, bevel)
						var p01 := _surface_point(axis_normal, axis_i, axis_j, normal_sign, a0, b1, inner, bevel)
						builder.add_quad(
								p00, p10, p11, p01, tile_material,
								_tile_uv(flip, fraction_i0, fraction_j0),
								_tile_uv(flip, fraction_i1, fraction_j0),
								_tile_uv(flip, fraction_i1, fraction_j1),
								_tile_uv(flip, fraction_i0, fraction_j1)
						)


## 小块的实际材质：优先用 tile_materials 里的覆盖，否则用默认材质 material。
func _effective_material(face: int, tile_i: int, tile_j: int) -> Material:
	var override := tile_materials.get(Vector3i(face, tile_i, tile_j), null) as Material
	if override != null:
		return override
	return material


## 小块内 [0,1] 的局部坐标 -> UV；flip 控制该面的 u/v 翻转。
func _tile_uv(flip: Vector2, fraction_i: float, fraction_j: float) -> Vector2:
	var u := fraction_i
	var v := fraction_j
	if flip.x > 0.5:
		u = 1.0 - u
	if flip.y > 0.5:
		v = 1.0 - v
	return Vector2(u, v)


## 某一虚拟轴上、单个小块区间 [lo, hi] 的采样坐标（升序、去重）。
## 平面区间只取端点与分界 inner；倒角区间按角度等分为 steps 段：
## excess = tan(theta)，theta 从 0 到 45°，对应虚拟坐标 ±(inner + bevel * excess)。
func _tile_axis_samples(lo: float, hi: float, inner_axis: float, bevel: float, steps: int) -> PackedFloat64Array:
	var samples := PackedFloat64Array([lo, hi])
	if bevel > 0.0:
		for kink in [-inner_axis, inner_axis]:
			if kink > lo + _LENGTH_EPSILON and kink < hi - _LENGTH_EPSILON:
				samples.push_back(kink)
		for k in range(1, steps):
			var theta := PI * 0.25 * float(k) / float(steps)
			var offset := inner_axis + bevel * tan(theta)
			if offset > lo + _LENGTH_EPSILON and offset < hi - _LENGTH_EPSILON:
				samples.push_back(offset)
			if -offset > lo + _LENGTH_EPSILON and -offset < hi - _LENGTH_EPSILON:
				samples.push_back(-offset)
	samples.sort()
	var unique := PackedFloat64Array()
	for value in samples:
		if unique.is_empty() or value - unique[unique.size() - 1] > _LENGTH_EPSILON:
			unique.push_back(value)
	return unique


## 把面上的虚拟平面点 (a, b) 映射到倒角后的三维表面。
## a、b 超出 inner 的部分按圆弧折弯：超出量 [0, bevel] 对应 0°..45°；
## 两个方向同时超出时映射到角上的球面补片（由本面占据的那三分之一）。
## 每个面只负责法线方向为“主导轴”的那部分圆角表面，六个面合起来正好覆盖整个倒角体。
func _surface_point(axis_normal: int, axis_i: int, axis_j: int, normal_sign: float, a: float, b: float, inner: PackedFloat64Array, bevel: float) -> Vector3:
	if bevel <= 0.0:
		var flat := Vector3.ZERO
		flat[axis_normal] = normal_sign * inner[axis_normal]
		flat[axis_i] = a
		flat[axis_j] = b
		return flat

	# 全部在 64 位浮点下计算，最后才转成 Vector3（32 位）；相邻面区域对同一点的
	# 计算结果按位一致，才能焊接成共享顶点、得到连续平滑的法线。
	var inner_i: float = inner[axis_i]
	var inner_j: float = inner[axis_j]
	var excess_i := (absf(a) - inner_i) / bevel
	if excess_i <= 0.000000001:
		excess_i = 0.0
	elif excess_i >= 0.999999999:
		excess_i = 1.0
	excess_i = clampf(excess_i, 0.0, 1.0)
	var excess_j := (absf(b) - inner_j) / bevel
	if excess_j <= 0.000000001:
		excess_j = 0.0
	elif excess_j >= 0.999999999:
		excess_j = 1.0
	excess_j = clampf(excess_j, 0.0, 1.0)
	var length := sqrt(1.0 + excess_i * excess_i + excess_j * excess_j)
	var normal_offset: float = normal_sign * (inner[axis_normal] + bevel / length)
	var point_i: float = clampf(a, -inner_i, inner_i) + signf(a) * bevel * excess_i / length
	var point_j: float = clampf(b, -inner_j, inner_j) + signf(b) * bevel * excess_j / length
	var point := Vector3.ZERO
	point[axis_normal] = normal_offset
	point[axis_i] = point_i
	point[axis_j] = point_j
	return point

## @Author: LD_Anvil
## 启用或禁用选择轮廓
func set_outline(b: bool = true) -> void:
	if b:
		mesh_instance.material_overlay = ShaderGetter.get_outline_3d()
	else:
		mesh_instance.material_overlay = null


## 收集平滑网格的顶点与三角形，最后按材质分组生成 ArrayMesh。
class MeshBuilder:
	const WELD_SCALE := 1000000.0
	const AREA_EPSILON := 0.000000000000000000000001

	var _positions := PackedVector3Array()
	var _lookup: Dictionary = {}
	var _tri_a := PackedInt32Array()
	var _tri_b := PackedInt32Array()
	var _tri_c := PackedInt32Array()
	var _tri_materials: Array[Material] = []
	var _tri_uvs := PackedVector2Array()

	func _weld(point: Vector3) -> int:
		var key := Vector3i(
				roundi(point.x * WELD_SCALE),
				roundi(point.y * WELD_SCALE),
				roundi(point.z * WELD_SCALE)
		)
		if _lookup.has(key):
			return int(_lookup[key])
		var index := _positions.size()
		_positions.push_back(point)
		_lookup[key] = index
		return index

	## 三角形按“位置向量方向”统一成朝外的顺序；退化三角形直接丢弃。
	func add_triangle(a: Vector3, b: Vector3, c: Vector3, material: Material, uv_a: Vector2, uv_b: Vector2, uv_c: Vector2) -> void:
		var normal := (b - a).cross(c - a)
		if normal.length_squared() <= AREA_EPSILON:
			return
		if normal.dot(a + b + c) < 0.0:
			var swap_point := b
			b = c
			c = swap_point
			var swap_uv := uv_b
			uv_b = uv_c
			uv_c = swap_uv
		_tri_a.push_back(_weld(a))
		_tri_b.push_back(_weld(b))
		_tri_c.push_back(_weld(c))
		_tri_materials.push_back(material)
		_tri_uvs.push_back(uv_a)
		_tri_uvs.push_back(uv_b)
		_tri_uvs.push_back(uv_c)

	func add_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, material: Material, uv_a: Vector2, uv_b: Vector2, uv_c: Vector2, uv_d: Vector2) -> void:
		add_triangle(a, b, c, material, uv_a, uv_b, uv_c)
		add_triangle(a, c, d, material, uv_a, uv_c, uv_d)

	func build_mesh() -> ArrayMesh:
		var mesh := ArrayMesh.new()
		mesh.resource_name = "MultiBlockBevelMesh"
		var triangle_count := _tri_a.size()
		if triangle_count == 0:
			return mesh

		# 平滑着色：同一位置的顶点共享法线，取相邻三角形面积加权后的平均。
		var vertex_count := _positions.size()
		var accumulated := PackedVector3Array()
		accumulated.resize(vertex_count)
		for t in range(triangle_count):
			var ia := _tri_a[t]
			var ib := _tri_b[t]
			var ic := _tri_c[t]
			var face_normal := (_positions[ib] - _positions[ia]).cross(_positions[ic] - _positions[ia])
			accumulated[ia] += face_normal
			accumulated[ib] += face_normal
			accumulated[ic] += face_normal
		var normals := PackedVector3Array()
		normals.resize(vertex_count)
		for index in range(vertex_count):
			var normal := accumulated[index]
			if normal.length_squared() > 0.0:
				normals[index] = normal.normalized()
			else:
				normals[index] = _positions[index].normalized()

		# 同一种材质的所有小块（含其倒角）共用一个 surface；
		# 默认材质也会作为一个普通 surface 材质写入。
		var materials: Array[Material] = []
		var buckets: Array[PackedInt32Array] = []
		for t in range(triangle_count):
			var material: Material = _tri_materials[t]
			var material_index := -1
			for index in range(materials.size()):
				if materials[index] == material:
					material_index = index
					break
			if material_index == -1:
				materials.append(material)
				buckets.append(PackedInt32Array())
				material_index = materials.size() - 1
			buckets[material_index].push_back(t)

		for material_index in range(materials.size()):
			var tri_ids: PackedInt32Array = buckets[material_index]
			if tri_ids.is_empty():
				continue
			var verts := PackedVector3Array()
			var v_normals := PackedVector3Array()
			var v_uvs := PackedVector2Array()
			var indices := PackedInt32Array()
			var vertex_total := tri_ids.size() * 3
			verts.resize(vertex_total)
			v_normals.resize(vertex_total)
			v_uvs.resize(vertex_total)
			indices.resize(vertex_total)
			var out := 0
			for t in tri_ids:
				var ia := _tri_a[t]
				var ib := _tri_b[t]
				var ic := _tri_c[t]
				# Godot 的正面是顺时针：按 a、c、b 输出，法线保持朝外。
				verts[out] = _positions[ia]
				v_normals[out] = normals[ia]
				v_uvs[out] = _tri_uvs[t * 3]
				indices[out] = out
				out += 1
				verts[out] = _positions[ic]
				v_normals[out] = normals[ic]
				v_uvs[out] = _tri_uvs[t * 3 + 2]
				indices[out] = out
				out += 1
				verts[out] = _positions[ib]
				v_normals[out] = normals[ib]
				v_uvs[out] = _tri_uvs[t * 3 + 1]
				indices[out] = out
				out += 1

			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_NORMAL] = v_normals
			arrays[Mesh.ARRAY_TEX_UV] = v_uvs
			arrays[Mesh.ARRAY_INDEX] = indices
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var surface := mesh.get_surface_count() - 1
			if materials[material_index] != null:
				mesh.surface_set_material(surface, materials[material_index])
		return mesh
