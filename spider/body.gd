extends Node3D
## Builds body, legs and hairs and poses them by the joint points from gait.gd.
##
## Every part exists three times: cuticle, hairs and a copy that only draws the shadow.

const Gait := preload("res://spider/gait.gd")
const LAYER_BODY := 1
const LAYER_SHADOW := 2
## No part is on this layer. A camera with it sees the backlight of the screen, see backlight.gdshaderinc.
const LAYER_BACKLIGHT := 4
## Only the lamp is on this layer. A camera without it saves the light and its shadow map.
const LAYER_LAMP := 8
const SIDES := 16

## Radius of each leg segment at its start, middle and end.
const LEG_RADII: Array[Vector3] = [
	Vector3(0.70, 0.78, 0.66), Vector3(0.62, 0.64, 0.58), Vector3(0.56, 0.70, 0.52),
	Vector3(0.52, 0.58, 0.48), Vector3(0.44, 0.48, 0.38), Vector3(0.35, 0.32, 0.26),
	Vector3(0.25, 0.23, 0.13)]
const LEG_HAIRS: Array[int] = [30, 24, 420, 130, 480, 420, 300]
const PALP_PARTS: Array[float] = [1.7, 0.8, 1.1, 1.7]
const PALP_RADII: Array[Vector3] = [
	Vector3(0.34, 0.40, 0.34), Vector3(0.34, 0.37, 0.33), Vector3(0.32, 0.35, 0.33),
	Vector3(0.34, 0.42, 0.16)]
const PALP_HAIRS: Array[int] = [50, 35, 80, 190]

var _legs: Array[Node3D] = []
var _palps: Array[Node3D] = []
var _torso := Node3D.new()
var _abdomen := Node3D.new()
var _abdomen_yaw := 0.0
var _clock := 0.0
var _hair := _material("res://spider/hair.gdshader")
var _shadow := _material("res://spider/shadow_caster.gdshader")


func _ready() -> void:
	_build_torso()
	var meshes: Array = []
	for kind in 4:
		var start := 0.0
		for k in Gait.PARTS.size():
			var share: float = Gait.PARTS[k]
			var length: float = share * Gait.LEG_LENGTH[kind]
			meshes.append(_limb(length, LEG_RADII[k], start, start + share, LEG_HAIRS[k], 1.0))
			start += share
	var skin := _chitin(0)
	for i in Gait.LEG_COUNT:
		for k in Gait.PARTS.size():
			_legs.append(_add_part(self, meshes[(i % 4) * Gait.PARTS.size() + k], skin))
	for side in 2:
		var start := 0.2
		for k in PALP_PARTS.size():
			var limb := _limb(PALP_PARTS[k], PALP_RADII[k], start, start + 0.2, PALP_HAIRS[k], 0.6)
			_palps.append(_add_part(self, limb, skin))
			start += 0.2


func set_light(offset: Vector2) -> void:
	_shadow.set_shader_parameter("offset_per_height", offset)


func update_pose(gait: Gait, omega: float, delta: float) -> void:
	_clock += delta
	_torso.transform = gait.body
	# The abdomen lags slightly in turns.
	_abdomen_yaw = lerpf(_abdomen_yaw, clampf(-omega * 0.03, -0.2, 0.2), 1.0 - exp(-delta * 12.0))
	_abdomen.rotation = Vector3(0.0, 0.05, _abdomen_yaw)
	for i in Gait.LEG_COUNT:
		var points := gait.legs[i].points
		for k in Gait.PARTS.size():
			_place(_legs[i * Gait.PARTS.size() + k], points[k], points[k + 1])
	for side in 2:
		_pose_palp(side, gait)


func _pose_palp(side: int, gait: Gait) -> void:
	var mirror := 1.0 if side == 0 else -1.0
	var activity := maxf(gait.probe_amount, 0.12)
	var beat := sin(_clock * 7.0 + side * 2.4) * activity
	var angles: Array[float] = [0.75, 0.42, 0.12, -0.18]
	var pitch: Array[float] = [0.30, 0.05, -0.30, -0.45]
	var point := Vector3(3.0, 1.05 * mirror, -0.3)
	for k in PALP_PARTS.size():
		var yaw := (angles[k] + 0.08 * beat) * mirror
		var lift := pitch[k] + 0.22 * beat
		var next := point + Vector3(cos(yaw) * cos(lift), sin(yaw) * cos(lift), sin(lift)) * PALP_PARTS[k]
		_place(_palps[side * PALP_PARTS.size() + k], gait.body * point, gait.body * next)
		point = next


func _place(part: Node3D, from: Vector3, to: Vector3) -> void:
	var x := (to - from).normalized()
	var y := Vector3.BACK.cross(x).normalized()
	part.transform = Transform3D(Basis(x, y, x.cross(y)), from)


func _build_torso() -> void:
	add_child(_torso)
	_torso.add_child(_abdomen)
	_abdomen.position = Vector3(-3.0, 0.0, 0.2)
	# Rings: x, half width, half height, centre in z.
	var carapace: Array[Vector4] = [
		Vector4(-3.5, 0.05, 0.05, 0.0), Vector4(-3.3, 0.95, 0.55, 0.0), Vector4(-2.4, 2.05, 1.0, 0.1),
		Vector4(-0.8, 2.6, 1.25, 0.2), Vector4(0.7, 2.35, 1.25, 0.25), Vector4(1.8, 1.72, 1.2, 0.3),
		Vector4(2.8, 1.5, 1.2, 0.3), Vector4(3.6, 1.25, 1.0, 0.2), Vector4(3.95, 0.7, 0.6, 0.1), Vector4(4.0, 0.05, 0.05, 0.1)]
	_add_part(_torso, _loft(carapace, 0.0, 1.0, 1100, 0.6, 28), _chitin(1))
	var abdomen: Array[Vector4] = [
		Vector4(0.3, 0.05, 0.05, 0.0), Vector4(0.0, 0.8, 0.8, 0.1), Vector4(-1.2, 2.05, 1.8, 0.5),
		Vector4(-3.0, 2.8, 2.4, 0.7), Vector4(-4.8, 3.0, 2.5, 0.7), Vector4(-6.6, 2.55, 2.1, 0.5),
		Vector4(-8.0, 1.6, 1.4, 0.2), Vector4(-8.8, 0.75, 0.7, 0.0), Vector4(-9.1, 0.05, 0.05, 0.0)]
	_add_part(_abdomen, _loft(abdomen, 0.0, 1.0, 4200, 0.75, 36), _chitin(2))
	for mirror: float in [-1.0, 1.0]:
		var spinneret := _add_part(_abdomen, _limb(1.5, Vector3(0.24, 0.2, 0.1), 0.0, 0.1, 25, 0.4), _chitin(0))
		_place(spinneret, Vector3(-8.5, 0.3 * mirror, 0.0), Vector3(-10.0, 0.65 * mirror, 0.05))
		var jaw := _add_part(_torso, _limb(1.7, Vector3(0.62, 0.68, 0.36), 0.0, 0.1, 45, 0.5), _chitin(0))
		_place(jaw, Vector3(3.3, 0.62 * mirror, -0.1), Vector3(4.7, 0.55 * mirror, -0.95))
		for eye: Vector4 in [Vector4(3.62, 0.22, 0.95, 0.17), Vector4(3.5, 0.68, 0.88, 0.17),
				Vector4(3.88, 0.2, 0.55, 0.15), Vector4(3.72, 0.66, 0.62, 0.18)]:
			var sphere := SphereMesh.new()
			sphere.radius = eye.w
			sphere.height = eye.w * 2.0
			sphere.radial_segments = 12
			sphere.rings = 6
			var node := MeshInstance3D.new()
			node.mesh = sphere
			node.material_override = _chitin(3)
			node.position = Vector3(eye.x, eye.y * mirror, eye.z)
			_torso.add_child(node)


func _material(path: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(path)
	return material


func _chitin(part: int) -> ShaderMaterial:
	var material := _material("res://spider/chitin.gdshader")
	material.set_shader_parameter("part", part)
	return material


func _add_part(parent: Node3D, meshes: Array, skin: Material) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	var materials: Array[Material] = [skin, _hair, _shadow]
	var sources: Array = [meshes[0], meshes[1], meshes[0]]
	for i in 3:
		var node := MeshInstance3D.new()
		node.mesh = sources[i]
		node.material_override = materials[i]
		node.layers = LAYER_SHADOW if i == 2 else LAYER_BODY
		if i > 0:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i == 2:
			node.extra_cull_margin = 30.0
		root.add_child(node)
	return root


func _limb(length: float, radii: Vector3, uv_from: float, uv_to: float, hairs: int, hair_length: float) -> Array:
	var a := radii.x
	var b := radii.z
	var rings: Array[Vector4] = [
		Vector4(-a * 0.7, 0.02, 0.02, 0.0), Vector4(-a * 0.45, a * 0.7, a * 0.7, 0.0), Vector4(0.0, a, a, 0.0),
		Vector4(length * 0.35, radii.y, radii.y, 0.0), Vector4(length * 0.75, lerpf(radii.y, b, 0.6), lerpf(radii.y, b, 0.6), 0.0),
		Vector4(length, b, b, 0.0), Vector4(length + b * 0.45, b * 0.7, b * 0.7, 0.0), Vector4(length + b * 0.7, 0.02, 0.02, 0.0)]
	return _loft(rings, uv_from, uv_to, hairs, hair_length, 14)


## Lofts a skin over elliptical rings. Returns cuticle and hairs as two meshes.
func _loft(rings: Array[Vector4], uv_from: float, uv_to: float, hairs: int, hair_length: float, steps: int) -> Array:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in steps + 1:
		for j in SIDES + 1:
			var t := float(i) / steps
			var angle := TAU * j / SIDES
			points.append(_surface(rings, t, angle))
			normals.append(_normal(rings, t, angle))
			uvs.append(Vector2(lerpf(uv_from, uv_to, t), t))
	for i in steps:
		for j in SIDES:
			var p := i * (SIDES + 1) + j
			indices.append_array([p, p + 1, p + SIDES + 1, p + 1, p + SIDES + 2, p + SIDES + 1])
	var skin := _mesh(points, normals, uvs, indices)

	points = PackedVector3Array()
	normals = PackedVector3Array()
	uvs = PackedVector2Array()
	indices = PackedInt32Array()
	var backwards := signf(rings[-1].x - rings[0].x) * Vector3.RIGHT
	if rings.size() == 10:
		backwards = Vector3.RIGHT * 0.6
	for n in hairs:
		var t := randf_range(0.06, 0.96)
		var angle := randf() * TAU
		var root := _surface(rings, t, angle)
		var normal := _normal(rings, t, angle)
		var jitter := Vector3(randfn(0, 0.2), randfn(0, 0.2), randfn(0, 0.2))
		var direction := (normal * randf_range(0.5, 1.0) + backwards * randf_range(0.5, 1.0) + jitter).normalized()
		var tip := root + direction * hair_length * (0.35 + 0.95 * pow(randf(), 2.0))
		var width := randf_range(0.009, 0.018)
		# Two crossed triangles make the hair visible from every direction.
		var across := direction.cross(normal).normalized() * width
		for offset: Vector3 in [across, across.cross(direction)]:
			var first := points.size()
			points.append_array([root - offset, root + offset, tip])
			normals.append_array([normal, normal, normal])
			var shade := randf()
			uvs.append_array([Vector2(shade, 0), Vector2(shade, 0), Vector2(shade, 1)])
			indices.append_array([first, first + 1, first + 2])
	return [skin, _mesh(points, normals, uvs, indices)]


func _mesh(points: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _surface(rings: Array[Vector4], t: float, angle: float) -> Vector3:
	var place := clampf(t, 0.0, 1.0) * (rings.size() - 1)
	var i := mini(int(place), rings.size() - 2)
	var ring := rings[i].cubic_interpolate(rings[i + 1], rings[maxi(i - 1, 0)], rings[mini(i + 2, rings.size() - 1)], place - i)
	return Vector3(ring.x, cos(angle) * maxf(ring.y, 0.01), ring.w + sin(angle) * maxf(ring.z, 0.01))


func _normal(rings: Array[Vector4], t: float, angle: float) -> Vector3:
	var along := _surface(rings, t + 0.01, angle) - _surface(rings, t - 0.01, angle)
	var around := _surface(rings, t, angle + 0.02) - _surface(rings, t, angle - 0.02)
	var normal := around.cross(along).normalized()
	var outwards := Vector3(0.0, cos(angle), sin(angle))
	return normal if normal.dot(outwards) >= 0.0 else -normal
