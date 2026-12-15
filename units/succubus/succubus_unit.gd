extends "res://scripts/rts/combat_unit.gd"


func _perform_spell(_index: int, _point: Vector3, target: Node3D, _direction: Vector3) -> bool:
	var spell := spells[0]
	var drained: float = target.receive_damage(self, spell.damage, spell.damage_type, {"ranged": true})
	heal(drained)
	if effects_enabled:
		var heart := FX.ring(get_parent(), Color("ff3977"), 0.65)
		heart.global_position = target.global_position + Vector3.UP * 1.5
		var siphon := heart.create_tween()
		siphon.tween_property(heart, "global_position", global_position + Vector3.UP * 1.9, 0.35)
		siphon.tween_callback(heart.queue_free)
	return true
