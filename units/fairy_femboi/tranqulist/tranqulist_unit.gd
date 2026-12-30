extends "res://scripts/rts/combat_unit.gd"

var bloom: MeshInstance3D
var bloom_left := 0.0


func _perform_spell(index: int, point: Vector3, target: Node3D, _direction: Vector3) -> bool:
	var skill := spells[index]
	if index == 0:
		bloom = FX.ring(self, Color("89ffbf"), Units.to_metres(skill.radius_units))
		bloom.top_level = true
		bloom.global_position = point + Vector3.UP * 0.08
		bloom_left = skill.release_time
	else:
		target.apply_status(&"sleep", skill.duration)
		var dart := energy_strand(self, Color("c799ff"), 0.09)
		stretch(dart, global_position + Vector3.UP * 1.8, target.global_position + Vector3.UP * 1.2)
		var flash := dart.create_tween()
		flash.tween_interval(0.14)
		flash.tween_callback(dart.queue_free)
	return true


func advance_simulation(delta: float) -> void:
	super.advance_simulation(delta)
	if bloom_left <= 0.0 or not is_alive():
		return
	bloom_left -= delta
	if bloom_left <= 0.0:
		for unit in nearby(bloom.global_position, spells[0].radius_units, false):
			if team == unit.team:
				unit.heal(spells[0].healing)
		var blossom := bloom.create_tween()
		blossom.tween_property(bloom, "position:y", bloom.position.y + 2.5, 0.35)
		blossom.tween_callback(bloom.queue_free)
