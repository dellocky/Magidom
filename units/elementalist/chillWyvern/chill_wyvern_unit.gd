extends "res://scripts/rts/combat_unit.gd"

const Revelation = preload("res://scripts/rts/revelation.gd")
const Cocoon = preload("res://units/elementalist/chillWyvern/frost_cocoon.gd")

var exposed := false


func spell_active(index: int) -> bool:
	return index == 0 and stats.airborne


func get_effective_move_speed() -> float:
	var speed := super.get_effective_move_speed()
	if stats.airborne and has_upgrade(&"whiteout"):
		speed *= 1.0 + spells[0].move_speed_bonus_fraction
	return speed


func _sync_cloak() -> void:
	var hidden := stats.airborne and not exposed and has_upgrade(&"whiteout")
	if hidden == status_time.has(&"invisible"):
		return
	if hidden:
		apply_status(&"invisible", INF)
	else:
		clear_status(&"invisible")
	for part in $Visual.find_children("*", "MeshInstance3D", true, false):
		part.transparency = 0.52 if hidden else 0.0


func _perform_spell(index: int, point: Vector3, target: Node3D, _direction: Vector3) -> bool:
	var skill := spells[index]
	match index:
		0:
			if not stats.airborne and mana <= 0:
				return false
			stats.airborne = not stats.airborne
			exposed = false
			_sync_cloak()
		1:
			var scan := Revelation.new()
			get_parent().add_child(scan)
			scan.reveal(team, point, skill.radius_units, skill.duration)
		2:
			if target.status_time.has(&"encased"):
				return false
			Cocoon.new().encase(target, skill)
	return true


func _hit(target: Node3D) -> float:
	if stats.airborne:
		exposed = true
		_sync_cloak()
	var attack: Resource = bolt
	var amount: float = attack.air_damage if target.stats.airborne else attack.damage
	if not target.stats.airborne and target.stats.light:
		amount += attack.light_bonus
	var dealt: float = target.receive_damage(self, amount, attack.damage_type, {"attack": true, "ranged": true})
	if dealt > 0 and not target.stats.airborne:
		target.apply_status(&"slow", attack.duration, attack.slow_fraction)
	if effects_enabled and fx_point_visible(target.global_position):
		var frost := energy_strand(get_parent(), Color(0.57, 0.94, 1.0), 0.17)
		var source: Vector3 = $Energy.muzzle.global_position if $Energy.muzzle else global_position + Vector3.UP
		stretch(frost, source, target.global_position + Vector3.UP)
		var flash := frost.create_tween()
		flash.tween_property(frost, "transparency", 1.0, 0.22)
		flash.tween_callback(frost.queue_free)
	return dealt


func advance_simulation(delta: float) -> void:
	if stats.airborne and is_alive():
		var flight: Resource = spells[0]
		mana = maxf(mana - flight.mana_per_second * delta, 0.0)
		stats.airborne = mana > 0
		_sync_cloak()
	$Visual.position.y = move_toward($Visual.position.y, 1.65 if stats.airborne else 0.0, delta * 4.0)
	$PickBody.position.y = $Visual.position.y
	super.advance_simulation(delta)
