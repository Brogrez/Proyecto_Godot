extends CharacterBody3D

enum State { IDLE, CHASE, WINDUP, SWIPE, RECOVER, STAGGER, RETURN, DEFEATED }

const AGGRO_RANGE := 4.2
const LEASH_RANGE := 6.0
const ATTACK_RANGE := 1.19
const STRIKE_RANGE := 1.35
const WINDUP_TIME := 0.52
const SWIPE_TIME := 0.22
const DAMAGE := 22
const EYES_IDLE := Color(.80, .40, .16)
const EYES_READY := Color(1.0, .65, .21)
const EYES_HIT := Color(1.0, .88, .61)

@export var ren_path: NodePath
@export_range(1, 999) var vida_maxima := 52

@onready var _ren: Node3D = get_node_or_null(ren_path)
@onready var _rig: Node3D = $Visual/RaiceroVisual
@onready var _body: Node3D = $Visual/RaiceroVisual/Cuerpo
@onready var _head: Node3D = $Visual/RaiceroVisual/Cuerpo/Cabeza
@onready var _arm_l: Node3D = $Visual/RaiceroVisual/Cuerpo/BrazoIzq
@onready var _arm_r: Node3D = $Visual/RaiceroVisual/Cuerpo/BrazoDer
@onready var _leg_l: Node3D = $Visual/RaiceroVisual/PiernaIzq
@onready var _leg_r: Node3D = $Visual/RaiceroVisual/PiernaDer
@onready var _eyes: MeshInstance3D = $Visual/RaiceroVisual/Cuerpo/Cabeza/Ojos
@onready var _health: Node3D = $Indicador
@onready var _fill: MeshInstance3D = $Indicador/Vida

var _home: Transform3D
var _state := State.IDLE
var _time := 0.0
var _stride := 0.0
var _vida: int
var _strike_sent := false
var _eye_material: StandardMaterial3D


func _ready() -> void:
	_home = global_transform
	_vida = vida_maxima
	_eye_material = _eyes.get_active_material(0).duplicate() as StandardMaterial3D
	_eyes.material_override = _eye_material
	if _ren != null:
		_ren.connect(&"recorrido_reiniciado", reiniciar)


func recibir_golpe(dano: int, _impacto: Vector3) -> void:
	if _state == State.DEFEATED or dano <= 0:
		return
	_vida = maxi(0, _vida - dano)
	if _vida == 0:
		_enter(State.DEFEATED)
		$Capsula.set_deferred("disabled", true)
	else:
		_enter(State.STAGGER, .15)


func reiniciar() -> void:
	global_transform = _home
	reset_physics_interpolation()
	velocity = Vector3.ZERO
	_vida = vida_maxima
	_stride = 0.0
	_strike_sent = false
	_enter(State.IDLE)
	$Capsula.set_deferred("disabled", false)
	_rig.rotation = Vector3.ZERO
	_rig.position = Vector3.ZERO
	_body.rotation = Vector3.ZERO
	_body.position.y = .84
	_head.rotation = Vector3.ZERO
	_arm_l.rotation = Vector3.ZERO
	_arm_r.rotation = Vector3.ZERO
	_leg_l.rotation = Vector3.ZERO
	_leg_r.rotation = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if global_position.y < -4.0:
		reiniciar()
		return
	var desired := Vector3.ZERO
	if is_instance_valid(_ren) and _state != State.DEFEATED:
		_time = maxf(_time - delta, 0.0)
		desired = _choose_motion(delta)
	_slew_velocity(desired, delta)
	if _state != State.DEFEATED:
		move_and_slide()
	_animate(delta)
	if _health.visible:
		var camera := get_viewport().get_camera_3d()
		if camera != null and _health.global_position.distance_squared_to(camera.global_position) > .001:
			_health.look_at(camera.global_position, Vector3.UP, true)


func _choose_motion(delta: float) -> Vector3:
	var offset := _ren.global_position - global_position
	var planar := Vector3(offset.x, 0, offset.z)
	var target_distance := planar.length()
	var from_home := _home.origin.distance_to(global_position)
	match _state:
		State.IDLE:
			if target_distance < AGGRO_RANGE and absf(offset.y) < 1.6 and _clear_view():
				_enter(State.CHASE)
		State.CHASE:
			if from_home > LEASH_RANGE or target_distance > LEASH_RANGE + .5 or absf(offset.y) > 1.8:
				_enter(State.RETURN)
			elif target_distance <= ATTACK_RANGE and absf(offset.y) < .55 and _clear_view():
				_face(planar, 1.0)
				_enter(State.WINDUP, WINDUP_TIME)
			else:
				_face(planar, delta * 10.0)
				return planar.normalized() * 2.55
		State.WINDUP:
			if _time <= 0.0:
				_strike_sent = false
				_enter(State.SWIPE, SWIPE_TIME)
		State.SWIPE:
			if not _strike_sent and _time < .14:
				_strike_sent = true
				if target_distance <= STRIKE_RANGE and absf(offset.y) < .62 and global_basis.z.dot(planar.normalized()) > .58 and _clear_view():
					_ren.call(&"recibir_dano", DAMAGE)
			if _time <= 0.0:
				_enter(State.RECOVER, .67)
		State.RECOVER, State.STAGGER:
			if _time <= 0.0:
				_enter(State.CHASE)
		State.RETURN:
			var way_home := _home.origin - global_position
			way_home.y = 0
			if way_home.length_squared() < .13:
				_enter(State.IDLE)
			else:
				_face(way_home, delta * 9.0)
				return way_home.normalized() * 1.90
	return Vector3.ZERO


func _face(direction: Vector3, weight: float) -> void:
	if direction.length_squared() > .001:
		rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), minf(weight, 1.0))


func _clear_view() -> bool:
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * .93,
		_ren.global_position + Vector3.UP * .93, 3)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _slew_velocity(desired: Vector3, delta: float) -> void:
	velocity.x = move_toward(velocity.x, desired.x, 17.0 * delta)
	velocity.z = move_toward(velocity.z, desired.z, 17.0 * delta)
	velocity.y = -0.25 if is_on_floor() else velocity.y - 18.0 * delta


func _enter(next: State, duration := 0.0) -> void:
	_state = next
	_time = duration
	_update_health()


func _update_health() -> void:
	var ratio := float(_vida) / float(vida_maxima)
	_fill.scale.x = ratio
	_fill.position.x = (ratio - 1.0) * .31
	_health.visible = _state != State.DEFEATED and _state != State.IDLE and _state != State.RETURN


func _animate(delta: float) -> void:
	var travel := Vector2(velocity.x, velocity.z).length() if _state != State.DEFEATED else 0.0
	_stride += delta * (travel * 6.2 + .8)
	var step := sin(_stride) * minf(travel / 2.3, 1.0)
	var pitch := .08 + travel * .085
	var height := .84 + absf(step) * .023
	var arm_r := Vector3(step * .24, .03, .02)
	var arm_l := Vector3(-step * .22, -.03, -.06)
	var head_tilt := -.08
	var eyes_color := EYES_IDLE
	var glow := .48
	match _state:
		State.WINDUP:
			pitch = -.16
			height = .78
			arm_r = Vector3(.94, -.34, .30)
			arm_l = Vector3(-.38, .10, -.19)
			head_tilt = .30
			eyes_color = EYES_READY
			glow = 1.8
		State.SWIPE:
			pitch = .40
			height = .81
			arm_r = Vector3(-1.45, .35, -.08)
			arm_l = Vector3(.35, .10, -.08)
			head_tilt = -.27
			eyes_color = EYES_READY
			glow = 1.25
		State.RECOVER:
			pitch = .21
			height = .81
			arm_r.x = -.35
		State.STAGGER:
			pitch = -.29
			height = .78
			arm_r.z = .42
			arm_l.z = -.39
			eyes_color = EYES_HIT
			glow = 1.45
		State.DEFEATED:
			_rig.rotation.z = lerpf(_rig.rotation.z, 1.39, 1.0 - exp(-delta * 7.0))
			_rig.position.y = lerpf(_rig.position.y, .34, 1.0 - exp(-delta * 7.0))
			glow = 0.0
	var follow := 1.0 - exp(-delta * (29.0 if _state == State.SWIPE else 16.0))
	_body.position.y = lerpf(_body.position.y, height, follow)
	_body.rotation = _body.rotation.lerp(Vector3(pitch, step * .10, step * .05), follow)
	_arm_r.rotation = _arm_r.rotation.lerp(arm_r, follow)
	_arm_l.rotation = _arm_l.rotation.lerp(arm_l, follow)
	_leg_r.rotation.x = lerpf(_leg_r.rotation.x, step * .47, follow)
	_leg_l.rotation.x = lerpf(_leg_l.rotation.x, -step * .47, follow)
	_head.rotation.x = lerpf(_head.rotation.x, head_tilt, follow)
	_eye_material.albedo_color = Color(.12, .07, .035) if _state == State.DEFEATED else eyes_color
	_eye_material.emission = eyes_color
	_eye_material.emission_energy_multiplier = glow
