extends StaticBody3D

enum State { WAITING, AIMING, STRIKING, RECOVERING, DEFEATED }

const Forest := preload("res://scripts/bosque_corrompido.gd")
const Player := preload("res://scripts/ren_jugable.gd")
const Thorns := preload("res://scripts/espinas_de_ataque.gd")
const ENGAGE_RANGE := 3.9
const LEASH_RANGE := 6.2
const FAN_ANGLE := .70
const STRIKE_TIME := .34

@export var ren_path: NodePath
@export var bosque_path: NodePath
@export var vida_maxima := 120

@onready var _ren: Player = get_node(ren_path)
@onready var _forest: Forest = get_node(bosque_path)
@onready var _visual: Node3D = $Visual
@onready var _thorns: Thorns = $Espinas
@onready var _light: OmniLight3D = $Luz
@onready var _hud: Control = $Interfaz/Encuentro
@onready var _health: ProgressBar = $Interfaz/Encuentro/Barra
@onready var _name: Label = $Interfaz/Encuentro/Nombre
@onready var _status: Label = $Interfaz/Encuentro/Estado

var _state := State.WAITING
var _active := false
var _life: int
var _time := 0.0
var _cast_time := 1.0
var _clock := 0.0
var _hit_time := 0.0
var _fan := false
var _cast_damage := 0


func _ready() -> void:
	_life = vida_maxima
	_health.max_value = vida_maxima
	if ProgresoPartida.esta_sellado(ProgresoPartida.PILAR_ESPINAS):
		_life = 0
		_state = State.DEFEATED
		_visual.hide()
		_light.hide()
	_health.value = _life
	_forest.estado_cambiado.connect(_set_corrupted)
	_ren.recorrido_reiniciado.connect(_reset_attempt)
	_set_corrupted(_forest.corrompido)


func recibir_golpe(dano: int, _impacto: Vector3) -> void:
	if not _active or _state == State.DEFEATED or dano <= 0:
		return
	_hit_time = .16
	_life = maxi(0, _life - dano)
	if _life == 0:
		_enter(State.DEFEATED, 1.20)
		set_deferred("collision_layer", 0)
		ProgresoPartida.sellar_pilar(ProgresoPartida.PILAR_ESPINAS)
	else:
		_update_hud()


func _physics_process(delta: float) -> void:
	_clock += delta
	_time = maxf(_time - delta, 0.0)
	_hit_time = maxf(_hit_time - delta, 0.0)
	var offset := _ren.global_position - global_position
	var flat := Vector2(offset.x, offset.z)
	if _state != State.DEFEATED and flat.length_squared() > LEASH_RANGE * LEASH_RANGE:
		if _state != State.WAITING:
			_enter(State.WAITING)
		_animate(delta)
		return
	match _state:
		State.WAITING:
			if flat.length_squared() < ENGAGE_RANGE * ENGAGE_RANGE and absf(offset.y) < 2.0:
				_enter(State.RECOVERING, .68)
		State.RECOVERING:
			if flat.length_squared() > .01:
				rotation.y = lerp_angle(rotation.y, atan2(flat.x, flat.y), minf(delta * 7.0, 1.0))
			if _time <= 0.0:
				_aim(flat)
		State.AIMING:
			_thorns.cargar(1.0 - _time / _cast_time)
			if _time <= 0.0:
				_strike()
		State.STRIKING:
			_thorns.expandir(1.0 - _time / STRIKE_TIME)
			if _time <= 0.0:
				_enter(State.RECOVERING, .95 if _second_phase() else 1.23)
	_animate(delta)


func _aim(offset: Vector2) -> void:
	var enraged := _second_phase()
	_fan = not _fan and offset.length_squared() <= 3.25 * 3.25
	if offset.length_squared() > .01:
		rotation.y = atan2(offset.x, offset.y)
	var origin := global_position if _fan else _ren.global_position
	var radius := 3.25 if _fan else (1.54 if enraged else 1.28)
	_cast_time = (.64 if _fan else .84) if enraged else (.86 if _fan else 1.10)
	_cast_damage = 24 if _fan else 28
	_thorns.advertir(origin, rotation.y, _fan, radius, FAN_ANGLE)
	_enter(State.AIMING, _cast_time)


func _strike() -> void:
	_enter(State.STRIKING, STRIKE_TIME)
	_thorns.estallar()
	if _thorns.alcanza(_ren.global_position):
		_ren.recibir_dano(_cast_damage)


func _second_phase() -> bool:
	return _life * 2 <= vida_maxima


func _enter(state: State, duration := 0.0) -> void:
	_state = state
	_time = duration
	if state != State.AIMING and state != State.STRIKING:
		_thorns.hide()
	_update_hud()


func _set_corrupted(value: bool) -> void:
	_active = value
	visible = value
	set_physics_process(value)
	set_deferred("collision_layer", 8 if _active and _state != State.DEFEATED else 0)
	if _state == State.DEFEATED:
		_update_hud()
	else:
		_enter(State.WAITING)


func _reset_attempt() -> void:
	if _state == State.DEFEATED:
		_update_hud()
		return
	_life = vida_maxima
	_fan = false
	_hit_time = 0.0
	_enter(State.WAITING)


func _update_hud() -> void:
	_hud.visible = _active and _state != State.WAITING
	_health.visible = _state != State.DEFEATED
	_health.value = _life
	_name.text = "Pilar de espinas sellado" if _state == State.DEFEATED else "Bruja de Espinas"
	_status.visible = _state != State.DEFEATED and _second_phase()


func _animate(delta: float) -> void:
	var height := .044 + sin(_clock * 2.25) * .034
	var pitch := sin(_clock * 1.7) * .023
	var roll := sin(_clock * 1.3) * .018
	var glow := .45
	match _state:
		State.AIMING:
			var load := 1.0 - _time / _cast_time
			height += .14 * load
			pitch = -.075 - .065 * load
			glow = lerpf(.9, 2.05, load)
		State.STRIKING:
			pitch = .19
			glow = 2.3
		State.DEFEATED:
			var fallen := 1.0 - _time / 1.20
			height = -2.8 * fallen * fallen
			roll = -.31 * fallen
			glow = .45 * (1 - fallen)
			if _time == 0.0:
				_visual.hide()
				_light.hide()
	if _hit_time > 0.0 and _state != State.DEFEATED:
		roll += sin(_hit_time * 18.0) * .062
		glow += _hit_time * 4.0
	var follow := 1.0 - exp(-delta * 16.0)
	_visual.position.y = lerpf(_visual.position.y, height, follow)
	_visual.rotation = _visual.rotation.lerp(Vector3(pitch, 0, roll), follow)
	_light.light_energy = lerpf(_light.light_energy, glow, follow)
