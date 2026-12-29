extends "res://scripts/rts/combat_unit.gd"

var imbued := false


func _ready() -> void:
	super._ready()
	$Visual.position.y = 1.25
	$PickBody.position.y = 1.25


func spell_active(index: int) -> bool:
	return index == 0 and imbued


func _perform_spell(_index: int, _point: Vector3, _target: Node3D, _direction: Vector3) -> bool:
	imbued = not imbued
	return true


func _hit(target: Node3D) -> float:
	var attack: Resource = bolt
	var skill: Resource = spells[0]
	var empowered: bool = imbued and mana >= skill.mana_per_attack
	if empowered:
		mana -= skill.mana_per_attack
	var flags := {"attack": true, "ranged": true}
	var damage: float = attack.damage if target.stats.airborne else attack.ground_damage
	var point := target.global_position
	var dealt: float = target.receive_damage(self, damage, bolt.damage_type, flags)
	if dealt <= 0:
		return dealt
	var radius: float = skill.upgraded_radius_units if has_upgrade(&"firestorm") else skill.radius_units
	if empowered and target.stats.airborne:
		for foe in nearby(point, radius):
			if foe.stats.airborne:
				foe.receive_damage(self, skill.damage, skill.damage_type, {"projectile": true})
	if effects_enabled and fx_point_visible(point):
		var flare := FX.ring(get_parent(), Color(1, 0.38, 0.055), 1.0)
		flare.global_position = point + Vector3.UP * (2.3 if target.stats.airborne else 0.4)
		var spread := Units.to_metres(radius) if empowered and target.stats.airborne else 1.3
		var burst := flare.create_tween()
		burst.tween_property(flare, "scale", Vector3.ONE * spread, 0.2)
		burst.tween_callback(flare.queue_free)
	return dealt
