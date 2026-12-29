extends "res://scripts/rts/combat_unit.gd"

const Barrier = preload("res://units/spiritualist/shieldBearer/sacred_barrier.gd")


func _perform_spell(index: int, point: Vector3, _target: Node3D, direction: Vector3) -> bool:
	var field := Barrier.new()
	get_parent().add_child(field)
	field.place(self, spells[index], point, direction, index == 1)
	return true
