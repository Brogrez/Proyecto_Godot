extends CharacterBody3D

signal recorrido_reiniciado

enum JumpKind { NONE, GROUND, AIR }

const CombatController := preload("res://scripts/ren_combate.gd")
const JUMP_ANIMATIONS := preload("res://modelos/ren/ren_saltos.res")
const DAGGER_ANIMATIONS := preload("res://modelos/ren/ren_guardia.res")
const WALK_SPEED := 4.4
const RUN_SPEED := 6.6
const GROUND_ACCELERATION := 26.0
const AIR_ACCELERATION := 13.0
const GRAVITY := 18.0
const JUMP_SPEED := 6.0
const AIR_JUMP_SPEED := 5.6
const COYOTE_TIME := 0.10
const JUMP_BUFFER := 0.13
const LOOK_SENSITIVITY := 0.0035
const LOCOMOTION_RESPONSE := 32.0
const LANDING_TIME := 0.19
const LANDING_MIN_SPEED := 1.1
const DRAW_RESPONSE := 12.0
const CARRY_RESPONSE := 9.0
const MAX_HEALTH := 100

@onready var _model: Node3D = $Modelo
@onready var _orbit: Node3D = $Orbita
@onready var _pitch: Node3D = $Orbita/Inclinacion
@onready var _locomotion: AnimationTree = $AnimacionLocomocion
@onready var _animation_player: AnimationPlayer = $Modelo/RenVisual/AnimationPlayer
@onready var _daggers: Node3D = $Dagas
@onready var _combat: CombatController = $Combate
@onready var _health_bar: ProgressBar = $Vida/Barra

var _spawn: Transform3D
var _initial_pitch: float
var _air_jump_available := false
var _coyote_remaining := 0.0
var _buffer_remaining := 0.0
var _locomotion_speed := 0.0
var _animation_phase: StringName
var _landing_remaining := 0.0
var _daggers_drawn := false
var _dagger_weight := 0.0
var _carry_weight := 0.0
var _health := MAX_HEALTH
var _hurt_remaining := 0.0


func _ready() -> void:
	_spawn = global_transform
	_initial_pitch = _pitch.rotation.x
	if not _animation_player.has_animation_library(&"Saltos"):
		_animation_player.add_animation_library(&"Saltos", JUMP_ANIMATIONS)
	if not _animation_player.has_animation_library(&"Dagas"):
		_animation_player.add_animation_library(&"Dagas", DAGGER_ANIMATIONS)
	_locomotion.active = true
	_set_animation_phase(&"Suelo")
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if event.is_action_pressed("atacar"):
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			_combat.request_attack()
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_orbit.rotation.y -= event.relative.x * LOOK_SENSITIVITY
		_pitch.rotation.x = clampf(_pitch.rotation.x - event.relative.y * LOOK_SENSITIVITY, -1.05, 0.32)


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("reiniciar_recorrido") or global_position.y < -6.0:
		_reset()
		return
	_hurt_remaining = maxf(_hurt_remaining - delta, 0.0)
	if _health == 0:
		if _hurt_remaining == 0.0:
			_reset()
		return
	_health_bar.modulate = Color(1.0, .73, .63) if _hurt_remaining > .36 else Color.WHITE
	if Input.is_action_just_pressed("empunar_dagas"):
		_daggers_drawn = not _daggers_drawn

	var grounded := is_on_floor()
	if grounded:
		_coyote_remaining = COYOTE_TIME
		_air_jump_available = true
	else:
		_coyote_remaining = maxf(0.0, _coyote_remaining - delta)
		velocity.y -= GRAVITY * delta

	if Input.is_action_just_pressed("saltar"):
		_buffer_remaining = JUMP_BUFFER
	var jump := JumpKind.NONE
	if _buffer_remaining > 0.0:
		jump = _try_jump()
		_buffer_remaining = maxf(0.0, _buffer_remaining - delta)

	var input := Input.get_vector("mover_izquierda", "mover_derecha", "mover_adelante", "mover_atras")
	var direction := _orbit.basis * Vector3(input.x, 0.0, input.y)
	var speed := RUN_SPEED if Input.is_action_pressed("correr") else WALK_SPEED
	var acceleration := GROUND_ACCELERATION if grounded else AIR_ACCELERATION
	velocity.x = move_toward(velocity.x, direction.x * speed, acceleration * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, acceleration * delta)
	if direction.length_squared() > 0.01:
		var heading := atan2(direction.x, direction.z)
		_model.rotation.y = lerp_angle(_model.rotation.y, heading, minf(delta * 14.0, 1.0))
	var impact_speed := -velocity.y
	move_and_slide()
	_update_animation(delta, grounded, jump, impact_speed)
	_update_daggers(delta)
	_combat.update_attack(delta, _daggers_drawn and is_on_floor() and _hurt_remaining < .4)


func _update_animation(delta: float, was_grounded: bool, jump: JumpKind, impact_speed: float) -> void:
	if is_on_floor():
		var travel := get_real_velocity()
		var speed := minf(Vector2(travel.x, travel.z).length(), RUN_SPEED)
		_locomotion_speed = move_toward(_locomotion_speed, speed, LOCOMOTION_RESPONSE * delta)
		_locomotion.set("parameters/Locomocion/blend_position", _locomotion_speed)
		if not was_grounded and impact_speed >= LANDING_MIN_SPEED:
			_landing_remaining = LANDING_TIME
		else:
			_landing_remaining = maxf(0.0, _landing_remaining - delta)
		_set_animation_phase(&"Aterrizaje" if _landing_remaining > 0.0 else &"Suelo")
		return

	_landing_remaining = 0.0
	match jump:
		JumpKind.GROUND:
			_set_animation_phase(&"Despegue")
		JumpKind.AIR:
			_set_animation_phase(&"SegundoSalto")
		_:
			if velocity.y <= 0.0:
				_set_animation_phase(&"Caida")


func _set_animation_phase(phase: StringName) -> void:
	if phase != _animation_phase:
		_animation_phase = phase
		_locomotion.set("parameters/Fase/transition_request", phase)


func _try_jump() -> JumpKind:
	if _coyote_remaining > 0.0:
		velocity.y = JUMP_SPEED
		_coyote_remaining = 0.0
		_buffer_remaining = 0.0
		return JumpKind.GROUND
	if _air_jump_available:
		velocity.y = AIR_JUMP_SPEED
		_air_jump_available = false
		_buffer_remaining = 0.0
		return JumpKind.AIR
	return JumpKind.NONE


func _update_daggers(delta: float) -> void:
	_dagger_weight = move_toward(_dagger_weight, 1.0 if _daggers_drawn else 0.0, DRAW_RESPONSE * delta)
	var carry := smoothstep(0.25, WALK_SPEED, _locomotion_speed) if is_on_floor() else 1.0
	_carry_weight = move_toward(_carry_weight, carry, CARRY_RESPONSE * delta)
	_locomotion.set("parameters/PosturaDagas/blend_amount", _carry_weight)
	_locomotion.set("parameters/Empunadura/blend_amount", _dagger_weight)
	var stance := _dagger_weight * (1.0 - _carry_weight) if is_on_floor() else 0.0
	_locomotion.set("parameters/ApoyoDagas/blend_amount", stance)
	_daggers.visible = _dagger_weight >= 0.8


func recibir_dano(dano: int) -> void:
	if _hurt_remaining > 0.0 or _health == 0 or dano <= 0:
		return
	_health = maxi(_health - dano, 0)
	_health_bar.value = _health
	_health_bar.modulate = Color(1.0, .73, .63)
	_hurt_remaining = .56
	_combat.reset_attack()


func _reset() -> void:
	global_transform = _spawn
	velocity = Vector3.ZERO
	_buffer_remaining = 0.0
	_air_jump_available = false
	_coyote_remaining = 0.0
	_orbit.rotation.y = 0.0
	_pitch.rotation.x = _initial_pitch
	_model.rotation.y = PI
	_locomotion_speed = 0.0
	_landing_remaining = 0.0
	_health = MAX_HEALTH
	_hurt_remaining = 0.0
	_health_bar.value = _health
	_health_bar.modulate = Color.WHITE
	_daggers_drawn = false
	_dagger_weight = 0.0
	_carry_weight = 0.0
	_daggers.hide()
	_locomotion.set("parameters/Locomocion/blend_position", 0.0)
	_locomotion.set("parameters/PosturaDagas/blend_amount", 0.0)
	_locomotion.set("parameters/Empunadura/blend_amount", 0.0)
	_locomotion.set("parameters/ApoyoDagas/blend_amount", 0.0)
	_set_animation_phase(&"Suelo")
	_combat.reset_attack()
	reset_physics_interpolation()
	recorrido_reiniciado.emit()
