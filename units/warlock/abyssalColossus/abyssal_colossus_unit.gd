extends "res://scripts/rts/combat_unit.gd"

# The skinned tendrils are animated in the movement and spell clips.
func _perform_spell(_index: int, _point: Vector3, _target: Node3D, _direction: Vector3) -> bool:
	var skill := spells[0]
	for victim in nearby(global_position, skill.radius_units):
		victim.receive_damage(self, skill.damage, skill.damage_type)
		victim.apply_status(&"slow", skill.duration, skill.slow_fraction)
	var ripple := FX.ring(get_parent(), Color("c16cff"), Units.to_metres(skill.radius_units))
	ripple.global_position = global_position + Vector3.UP * 0.1
	ripple.scale = Vector3.ONE * 0.1
	var shock := ripple.create_tween()
	shock.tween_property(ripple, "scale", Vector3.ONE, 0.36)
	shock.tween_callback(ripple.queue_free)
	return true
