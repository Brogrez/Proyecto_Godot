extends Area3D

@export var ren_path: NodePath
@export var destino: PackedScene

@onready var _ren: CharacterBody3D = get_node(ren_path)
@onready var _marca: MeshInstance3D = $Marca
@onready var _luz: OmniLight3D = $Luz
@onready var _fundido: ColorRect = $Transicion/Fundido

var _viajando := false


func _ready() -> void:
	body_entered.connect(_entrar)
	ProgresoPartida.pilar_sellado.connect(_al_sellar_pilar)
	if ProgresoPartida.esta_sellado(ProgresoPartida.PILAR_ESPINAS):
		_abrir.call_deferred()


func _al_sellar_pilar(pilar: StringName) -> void:
	if pilar == ProgresoPartida.PILAR_ESPINAS:
		_abrir.call_deferred()


func _abrir() -> void:
	var suelo := PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP, global_position + Vector3.DOWN * 2.0, 1)
	var contacto := get_world_3d().direct_space_state.intersect_ray(suelo)
	if not contacto.is_empty():
		var altura: Vector3 = contacto.position
		var normal: Vector3 = contacto.normal
		global_position.y = altura.y
		_marca.basis = Basis(Quaternion(Vector3.UP, normal))
	show()
	var material := _marca.material_override as ShaderMaterial
	var apertura := create_tween().set_parallel(true)
	apertura.tween_property(material, "shader_parameter/apertura", 1.0, .68)
	apertura.tween_property(_luz, "light_energy", 1.45, .68)
	await apertura.finished
	set_deferred("monitoring", true)


func _entrar(body: Node3D) -> void:
	if body != _ren or _viajando:
		return
	_viajando = true
	_ren.set_physics_process(false)
	_ren.set_process_unhandled_input(false)
	_fundido.show()
	var transicion := create_tween()
	transicion.tween_property(_fundido, "color:a", 1.0, .46)
	await transicion.finished
	var error := get_tree().change_scene_to_packed(destino)
	if error != OK:
		push_error("El portal no pudo abrir el desierto: %s" % error_string(error))
		_fundido.color.a = 0.0
		_fundido.hide()
		_ren.set_physics_process(true)
		_ren.set_process_unhandled_input(true)
		_viajando = false
