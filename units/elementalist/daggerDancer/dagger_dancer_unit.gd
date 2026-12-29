extends "res://scripts/rts/combat_unit.gd"

const Trail = preload("res://units/elementalist/daggerDancer/lightning_trail.gd")

var trail: Trail
var goal: Vector3


func accepts_orders() -> bool:
	return not is_instance_valid(trail) and super.accepts_orders()


func _perform_spell(_index: int, point: Vector3, _target: Node3D, _direction: Vector3) -> bool:
	if status_time.has(&"root") or global_position.distance_to(point) < 0.1:
		return false
	issue_stop()
	goal = point
	_face(goal, 1.0)
	trail = Trail.new()
	get_parent().add_child(trail)
	trail.start(self, spells[0])
	return true


func advance_simulation(delta: float) -> void:
	super.advance_simulation(delta)
	if not is_instance_valid(trail):
		return
	if not is_alive() or incapacitated() or status_time.has(&"root"):
		trail = null
		return
	var skill: Resource = spells[0]
	var proposed := global_position.move_toward(goal, Units.to_metres(skill.travel_speed) * delta)
	global_position = resolve_motion(proposed)
	trail.extend(global_position)
	if global_position.is_equal_approx(goal) or not proposed.is_equal_approx(global_position):
		trail = null
