extends Node3D

const FX = preload("res://effects/combat_fx.gd")
const Units = preload("res://scripts/rts/game_units.gd")

var skill: Resource
var team: int
var remaining: float
var victim: Node3D


func place(side: int, point: Vector3, spell: Resource) -> void:
	team = side
	global_position = point
	skill = spell
	remaining = skill.duration
	add_to_group("briar_snares")
	FX.ring(self, Color("f0b23b"), Units.to_metres(skill.radius_units)).position.y = 0.12


func _physics_process(delta: float) -> void:
	if visible:
		for unit in get_tree().get_nodes_in_group("rts_units"):
			if team == unit.team or unit.stats.airborne or unit.status_time.has(&"invulnerable"):
				continue
			if unit.global_position.distance_to(global_position) <= Units.to_metres(skill.radius_units):
				victim = unit
				victim.apply_status(&"root", skill.release_time)
				victim.apply_status(&"revealed", skill.buff_duration)
				remaining = skill.buff_duration
				visible = false
				break
	else:
		if not is_instance_valid(victim) or not victim.is_alive():
			queue_free()
			return
		victim.receive_damage(self, skill.damage * minf(remaining, delta), skill.damage_type)
	remaining -= delta
	if remaining <= 0:
		queue_free()
