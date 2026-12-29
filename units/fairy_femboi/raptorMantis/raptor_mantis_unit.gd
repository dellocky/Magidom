extends "res://scripts/rts/combat_unit.gd"


func _perform_spell(_index: int, point: Vector3, target: Node3D, _direction: Vector3) -> bool:
	if status_time.has(&"root"):
		return false
	var landing := point.move_toward(global_position, 1.25)
	if not resolve_motion(landing).is_equal_approx(landing):
		return false
	_face(point, 1.0)
	var start := global_position
	global_position = landing
	$Visual.global_position = start
	var arc := create_tween()
	arc.tween_property($Visual, "position", $Visual.position * 0.5 + Vector3.UP * 1.35, 0.14)
	arc.tween_property($Visual, "position", Vector3.ZERO, 0.14)
	target.receive_damage(self, spells[0].damage, spells[0].damage_type)
	issue_attack(target)
	return true
