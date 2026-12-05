extends Node

signal pilar_sellado(pilar: StringName)

const PILAR_ESPINAS := &"espinas"

var _pilares_sellados: Array[StringName] = []


func esta_sellado(pilar: StringName) -> bool:
	return pilar in _pilares_sellados


func sellar_pilar(pilar: StringName) -> void:
	if esta_sellado(pilar):
		return
	_pilares_sellados.append(pilar)
	pilar_sellado.emit(pilar)
