extends Area3D

signal golpe_recibido(dano: int)

const BURLAP := Color(.47, .316, .207)
const FLASH := Color(.96, .66, .27)

@onready var _target: Node3D = $Poste/Blanco
@onready var _pad: MeshInstance3D = $Poste/Blanco/Almohadilla
@onready var _chips: GPUParticles3D = $Astillas
@onready var _surface: StandardMaterial3D = _pad.material_override as StandardMaterial3D

var _reaction: Tween


func recibir_golpe(dano: int, impacto: Vector3) -> void:
	golpe_recibido.emit(dano)
	if _reaction != null:
		_reaction.kill()
	_surface.albedo_color = FLASH
	_target.rotation.x = deg_to_rad(-10.0 if dano >= 20 else -6.0)
	var local := to_local(impacto)
	_chips.position = Vector3(clampf(local.x, -.18, .18), clampf(local.y, .94, 1.32), .29)
	_chips.restart()
	_chips.emitting = true
	_reaction = create_tween().set_parallel()
	_reaction.tween_property(_surface, "albedo_color", BURLAP, .18)
	_reaction.tween_property(_target, "rotation:x", 0.0, .24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
