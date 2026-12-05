extends Node

signal estado_cambiado(corrompido: bool)

const DEAD_SOIL := preload("res://materiales/suelo_corrompido.tres")
const DEAD_SKY := preload("res://materiales/cielo_corrompido.tres")
const DEAD_MESHES := {
	"arbol_alto": preload("res://modelos/corrupcion/arbol_alto.res"),
	"arbol_joven": preload("res://modelos/corrupcion/arbol_joven.res"),
	"arbol_ahorquillado": preload("res://modelos/corrupcion/arbol_ahorquillado.res"),
	"arbusto_bajo": preload("res://modelos/corrupcion/arbusto_bajo.res"),
	"arbusto_bayas": preload("res://modelos/corrupcion/arbusto_bayas.res"),
	"arbusto_flores": preload("res://modelos/corrupcion/arbusto_flores.res"),
	"helecho": preload("res://modelos/corrupcion/helecho.res"),
	"matojo": preload("res://modelos/corrupcion/matojo.res"),
}

@onready var _trees: Node3D = $"../VegetacionBosque/Arboles"
@onready var _shrubs: Node3D = $"../VegetacionBosque/Arbustos"
@onready var _undergrowth: Node3D = $"../VegetacionBosque/VegetacionBaja"
@onready var _backdrop: Node3D = $"../AmbientacionBosque/BosqueDeFondo"
@onready var _terrain: MeshInstance3D = $"../Suelo/Superficie"
@onready var _scenery: MeshInstance3D = $"../AmbientacionBosque/BosqueDeFondo/TerrenoDeFondo"
@onready var _sky: WorldEnvironment = $"../AmbientacionBosque/CieloYNiebla"
@onready var _sun: DirectionalLight3D = $"../AmbientacionBosque/SolDelBosque"
@onready var _scars: Node3D = $"../RaicesCorrompidas"

var corrompido := false
var _branches: Dictionary[MeshInstance3D, Array] = {}
var _ground_cover: Dictionary[MultiMeshInstance3D, Array] = {}
var _healthy_sky: Environment
var _healthy_soil: Material
var _healthy_backdrop: Material
var _sun_transform: Transform3D
var _sun_color: Color
var _sun_energy: float


func _ready() -> void:
	_healthy_sky = _sky.environment
	_healthy_soil = _terrain.material_override
	_healthy_backdrop = _scenery.material_override
	_sun_transform = _sun.transform
	_sun_color = _sun.light_color
	_sun_energy = _sun.light_energy
	for group in [_trees, _shrubs, _backdrop]:
		for plant in group.get_children():
			var species: String = plant.scene_file_path.get_file().get_basename()
			if not DEAD_MESHES.has(species):
				continue
			for child in plant.find_children("*", "MeshInstance3D", true, false):
				var part := child as MeshInstance3D
				_branches[part] = [part.mesh, DEAD_MESHES[species]]
	for child in _undergrowth.get_children():
		var batch := child as MultiMeshInstance3D
		var species := String(batch.name).to_lower()
		var dried := batch.multimesh.duplicate() as MultiMesh
		dried.mesh = DEAD_MESHES[species]
		_ground_cover[batch] = [batch.multimesh, dried]


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"alternar_bosque"):
		set_corrompido(not corrompido)
		get_viewport().set_input_as_handled()


func set_corrompido(value: bool) -> void:
	if corrompido == value:
		return
	corrompido = value
	var variant := 1 if value else 0
	for part in _branches:
		part.mesh = _branches[part][variant]
	for batch in _ground_cover:
		batch.multimesh = _ground_cover[batch][variant]
	_terrain.material_override = DEAD_SOIL if value else _healthy_soil
	_scenery.material_override = DEAD_SOIL if value else _healthy_backdrop
	_sky.environment = DEAD_SKY if value else _healthy_sky
	_scars.visible = value
	if value:
		_sun.rotation_degrees = Vector3(-24.0, -43.0, 0.0)
	else:
		_sun.transform = _sun_transform
	_sun.light_color = Color(0.83, 0.86, 1.0) if value else _sun_color
	_sun.light_energy = 0.77 if value else _sun_energy
	estado_cambiado.emit(corrompido)
