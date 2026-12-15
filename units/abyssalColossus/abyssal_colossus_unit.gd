extends "res://scripts/rts/combat_unit.gd"

@onready var tendrils := $Visual.find_children("*Tendril*", "Node3D", true, false)
var elapsed := 0.0


func advance_simulation(delta: float) -> void:
	super.advance_simulation(delta)
	elapsed += delta
	for index in tendrils.size():
		var sweep := 1.4 if spell_animation > 0 else 0.34
		tendrils[index].rotation.x = sin(elapsed * 3.5 + index) * sweep
		tendrils[index].rotation.y = cos(elapsed * 2.5 + index) * sweep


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
