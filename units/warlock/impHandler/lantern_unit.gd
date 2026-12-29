extends "res://scripts/rts/rts_unit.gd"

var remaining := 0.0
var _flight_time := 0.0
var _launch_position := Vector3.ZERO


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
	_launch_position = $Visual.position
	_flight_time = 0.0
	$PickBody.position = _launch_position


func _update_flight(delta: float) -> void:
	_flight_time += delta
	var t := minf(_flight_time / 0.44, 1.0)
	var hover := maxf(_flight_time - 0.44, 0.0)
	# Constant lateral speed and a parabolic arc, then a damped rebound.
	var offset := 7.6 * t * (1.0 - t)
	offset += sin(hover * 3.0) * 0.12 - sin(hover * 15.0) * exp(-hover * 6.0) * 0.23
	$Visual.position = _launch_position.lerp(Vector3.UP * 3.8, t) + Vector3.UP * offset
	$Visual.rotation.y += delta
	$Visual.rotation.z = sin(_flight_time * 9.0) * 0.3 * exp(-hover * 5.0)
	$PickBody.position = $Visual.position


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
		_update_flight(delta)
		if remaining <= 0:
			_drain_health(health)
