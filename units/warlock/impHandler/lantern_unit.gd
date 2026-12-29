extends "res://scripts/rts/rts_unit.gd"

var remaining := 0.0


func _ready() -> void:
	stats = stats.duplicate() as Stats
	health = stats.max_health
	add_to_group("rts_units")
	add_to_group("uncontrollable")
	add_to_group("lanterns")
	FX.ring(self, Color("eebb68"), 1.0).position.y = 0.05


func launch(hand: Vector3, skill: Resource) -> void:
	remaining = skill.duration
	apply_status(&"invulnerable", skill.buff_duration)
	set_vision_range(skill.radius_units)
	$Visual.global_position = hand
	var toss := create_tween()
	toss.tween_property($Visual, "position", $Visual.position * 0.5 + Vector3.UP * 5, 0.22)
	toss.tween_property($Visual, "position", Vector3.UP * 3.8, 0.22)


func accepts_orders() -> bool:
	return false


func apply_forced_movement(_source: Node3D, _point: Vector3) -> bool:
	return false


func _set_state(next: State) -> void:
	state = next


func advance_simulation(delta: float) -> void:
	if is_alive():
		_tick_effects(delta)
		remaining -= delta
		$Visual.rotation.y += delta
		$PickBody.position = $Visual.position
		if remaining <= 0:
			_drain_health(health)
