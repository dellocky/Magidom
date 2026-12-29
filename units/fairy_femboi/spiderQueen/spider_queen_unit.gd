extends "res://scripts/rts/combat_unit.gd"

const Grove = preload("res://scripts/rts/grove.gd")
const Silk = preload("res://units/fairy_femboi/spiderQueen/silk_field.gd")

var poisoned := {}


func _hit(target: Node3D) -> float:
	var dealt := super._hit(target)
	if dealt > 0 and target.is_alive():
		poisoned[target] = bolt.duration
	return dealt


func advance_simulation(delta: float) -> void:
	super.advance_simulation(delta)
	for victim in poisoned.keys():
		if not is_instance_valid(victim) or not victim.is_alive():
			poisoned.erase(victim)
			continue
		victim.receive_damage(self, bolt.damage_per_second * minf(delta, poisoned[victim]), &"poison")
		poisoned[victim] -= delta
		if poisoned[victim] <= 0:
			poisoned.erase(victim)


func _perform_spell(index: int, point: Vector3, _target: Node3D, direction: Vector3) -> bool:
	var skill := spells[index]
	var end := Vector3.INF
	if index == 1:
		var first := Grove.closest(get_tree(), point, 4.0)
		var second := Grove.closest(get_tree(), point + direction, 4.0)
		if first == null or second == null or first == second:
			return false
		point = first.global_position
		end = second.global_position
		if point.distance_to(end) > Units.to_metres(skill.length_units):
			return false
	var silk := Silk.new()
	get_parent().add_child(silk)
	silk.weave(team, point, skill, end)
	return true
