extends Node3D

const GROUND_LAYER := 1
const GRID := 16
const SPIKE_COUNT := 11
const WARNING_SHADER := preload("res://materiales/aviso_espinas.gdshader")

@onready var _warning: MeshInstance3D = $Aviso
@onready var _brambles: Node3D = $Zarzas

var _material := ShaderMaterial.new()
var _spikes: Array[MeshInstance3D] = []
var _fan := false
var _radius := 1.0
var _half_angle := .70


func _ready() -> void:
	_material.shader = WARNING_SHADER
	_warning.material_override = _material

	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(.21, .10, .15)
	bark.roughness = .96
	bark.emission_enabled = true
	bark.emission = Color(.38, .15, .20)
	bark.emission_energy_multiplier = .45
	var thorn := CylinderMesh.new()
	thorn.material = bark
	thorn.top_radius = .004
	thorn.bottom_radius = .11
	thorn.height = 1.0
	thorn.radial_segments = 5
	thorn.rings = 0
	for index in SPIKE_COUNT:
		var spike := MeshInstance3D.new()
		spike.mesh = thorn
		_brambles.add_child(spike)
		_spikes.append(spike)


func advertir(origin: Vector3, heading: float, fan: bool, radius: float, half_angle: float) -> void:
	global_transform = Transform3D(Basis(Vector3.UP, heading), origin)
	global_position.y += _on_ground(Vector3.ZERO).y - .032
	_fan = fan
	_radius = radius
	_half_angle = half_angle
	_warning.mesh = _ground_mesh()
	_material.set_shader_parameter(&"abanico", fan)
	_material.set_shader_parameter(&"semiangulo", half_angle)
	_material.set_shader_parameter(&"impacto", false)
	cargar(0.0)
	_brambles.hide()
	show()


func cargar(progress: float) -> void:
	_material.set_shader_parameter(&"carga", clampf(progress, 0.0, 1.0))


func estallar() -> void:
	_material.set_shader_parameter(&"impacto", true)
	for index in _spikes.size():
		var fraction := float(index) / float(_spikes.size() - 1)
		var angle := lerpf(-_half_angle * .85, _half_angle * .85, fraction) if _fan else fraction * TAU * .91
		var distance := _radius * (.54 + .34 * fmod(index * .618, 1.0))
		var radial := Vector3(sin(angle), 0, cos(angle))
		var spike := _spikes[index]
		spike.rotation = Vector3(-radial.z * .32, 0.0, radial.x * .32)
		spike.position = _on_ground(radial * distance)
		spike.position.y += .28 + .07 * (index % 3)
	_brambles.scale.y = .05
	_brambles.show()


func expandir(progress: float) -> void:
	_brambles.scale.y = lerpf(.05, 1.0, ease(clampf(progress * 2.8, 0.0, 1.0), .40))


func alcanza(foot: Vector3) -> bool:
	var local := to_local(foot)
	var distance_squared := Vector2(local.x, local.z).length_squared()
	if distance_squared > _radius * _radius:
		return false
	if _fan and absf(atan2(local.x, local.z)) > _half_angle:
		return false
	var floor_point := _on_ground(Vector3(local.x, 0.0, local.z))
	return absf(local.y - floor_point.y) < .56


func _ground_mesh() -> ArrayMesh:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var stride := GRID + 1
	for row in stride:
		for column in stride:
			var uv := Vector2(column, row) / float(GRID)
			var flat := (uv * 2.0 - Vector2.ONE) * _radius
			points.append(_on_ground(Vector3(flat.x, 0.0, flat.y)))
			uvs.append(uv)
			if row < GRID and column < GRID:
				var start := row * stride + column
				indices.append_array([start, start + 1, start + stride, start + 1, start + stride + 1, start + stride])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _on_ground(point: Vector3) -> Vector3:
	var world := to_global(point)
	var ray := PhysicsRayQueryParameters3D.create(world + Vector3.UP * 2.4, world + Vector3.DOWN * 2.5, GROUND_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		var floor_point: Vector3 = hit.position
		point.y = floor_point.y - global_position.y + .032
	return point
