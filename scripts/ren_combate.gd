extends Node3D

const ANIMATIONS := preload("res://modelos/ren/ren_combo.res")
const COMBO := [
	{&"clip": &"CorteIzquierdo", &"hands": 1, &"active": Vector2(.107, .234), &"chain": Vector2(.235, .418), &"damage": 10},
	{&"clip": &"CorteDerecho", &"hands": 2, &"active": Vector2(.104, .225), &"chain": Vector2(.226, .403), &"damage": 10},
	{&"clip": &"CorteBajo", &"hands": 1, &"active": Vector2(.117, .254), &"chain": Vector2(.255, .417), &"damage": 12},
	{&"clip": &"CorteDoble", &"hands": 3, &"active": Vector2(.167, .326), &"chain": Vector2.ZERO, &"damage": 20},
]
const INPUT_BUFFER := 0.20
const MIX_SPEED := 18.0
const TARGET_LAYER := 8
const BLADE_RADIUS := 0.082
const BLADE_START := [Vector3(-.006, 0, -.065), Vector3(-.006, 0, -.059)]
const BLADE_TIP := [Vector3(.154, 0, -.461), Vector3(.120, 0, -.419)]

@onready var _graph: AnimationTree = $"../AnimacionLocomocion"
@onready var _rig: Skeleton3D = $"../Modelo/RenVisual/Esqueleto de Ren/Skeleton3D"
@onready var _blades: Array[Node3D] = [
	$"../Dagas/ManoIzquierda/DagaIzquierda",
	$"../Dagas/ManoDerecha/DagaDerecha",
]

var _clip_lengths: Array[float] = []
var _bone_indices: Array[int] = []
var _step := -1
var _elapsed := 0.0
var _pending := false
var _buffer := 0.0
var _mix := 0.0
var _sample_shape := CapsuleShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()
var _previous: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _sampled := false
var _hit_ids: Dictionary = {}


func _ready() -> void:
	var player := _graph.get_node(_graph.anim_player) as AnimationPlayer
	if not player.has_animation_library(&"Combate"):
		player.add_animation_library(&"Combate", ANIMATIONS)
	var combo := player.get_animation_library(&"Combate")
	for attack in COMBO:
		_clip_lengths.append(combo.get_animation(attack.clip).length)
	_bone_indices.assign([_rig.find_bone(&"hand.L"), _rig.find_bone(&"hand.R")])
	_sample_shape.radius = BLADE_RADIUS
	_query.shape = _sample_shape
	_query.collision_mask = TARGET_LAYER
	_query.collide_with_areas = true
	_query.collide_with_bodies = true
	_graph.mixer_applied.connect(_sample_blades)


func request_attack() -> void:
	_pending = true


func update_attack(delta: float, can_attack: bool) -> void:
	if not can_attack:
		_end_attack()
	elif _step < 0:
		if _pending:
			_begin_attack(0)
	else:
		_elapsed += delta
		_buffer = INPUT_BUFFER if _pending else maxf(0.0, _buffer - delta)
		var chain: Vector2 = COMBO[_step].chain
		if _step < COMBO.size() - 1 and _buffer > 0.0 and _elapsed >= chain.x and _elapsed <= chain.y:
			_begin_attack(_step + 1)
		elif _elapsed >= _clip_lengths[_step]:
			_end_attack()
	_pending = false
	_mix = move_toward(_mix, 1.0 if _step >= 0 else 0.0, MIX_SPEED * delta)
	_graph.set("parameters/Ataque/blend_amount", _mix)


func reset_attack() -> void:
	_end_attack()
	_pending = false
	_mix = 0.0
	_graph.set("parameters/Ataque/blend_amount", 0.0)


func _begin_attack(index: int) -> void:
	_step = index
	_elapsed = 0.0
	_buffer = 0.0
	_hit_ids.clear()
	_sampled = false
	_graph.set("parameters/Combo/transition_request", COMBO[index].clip)


func _end_attack() -> void:
	_step = -1
	_elapsed = 0.0
	_buffer = 0.0
	_hit_ids.clear()
	_sampled = false


func _sample_blades() -> void:
	if _step < 0:
		return
	var window: Vector2 = COMBO[_step].active
	var is_active := _elapsed >= window.x and _elapsed <= window.y
	var hands: int = COMBO[_step].hands
	for side in _blades.size():
		if not (hands & (1 << side)):
			continue
		# Read the applied skeleton pose, then use the same offset as the visible dagger.
		var current := _rig.global_transform * _rig.get_bone_global_pose(_bone_indices[side]) * _blades[side].transform
		if is_active:
			_trace_blade(side, _previous[side] if _sampled else current, current)
		_previous[side] = current
	_sampled = true


func _trace_blade(side: int, previous: Transform3D, current: Transform3D) -> void:
	var start_before: Vector3 = previous * BLADE_START[side]
	var tip_before: Vector3 = previous * BLADE_TIP[side]
	var start_after: Vector3 = current * BLADE_START[side]
	var tip_after: Vector3 = current * BLADE_TIP[side]
	var travel := maxf(start_before.distance_to(start_after), tip_before.distance_to(tip_after))
	var slices := clampi(ceili(travel / BLADE_RADIUS), 1, 6)
	var physics := get_world_3d().direct_space_state
	for slice in range(1, slices + 1):
		var fraction := float(slice) / slices
		var root := start_before.lerp(start_after, fraction)
		var tip := tip_before.lerp(tip_after, fraction)
		var shaft := tip - root
		_sample_shape.height = shaft.length() + 2.0 * BLADE_RADIUS
		_query.transform = Transform3D(Basis(Quaternion(Vector3.UP, shaft.normalized())), root.lerp(tip, .5))
		for hit in physics.intersect_shape(_query):
			var receiver := hit.collider as Node
			if receiver == null:
				continue
			if receiver is Area3D and not receiver.has_method("recibir_golpe"):
				receiver = receiver.get_parent()
			if receiver == null or not receiver.has_method("recibir_golpe"):
				continue
			var id := receiver.get_instance_id()
			if _hit_ids.has(id):
				continue
			_hit_ids[id] = true
			receiver.call(&"recibir_golpe", int(COMBO[_step].damage), tip)
