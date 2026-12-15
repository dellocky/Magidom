extends "res://scripts/rts/rts_unit.gd"


func _ready() -> void:
	super._ready()
	var session := get_node_or_null("/root/GameState")
	if session != null:
		session.upgrade_changed.connect(_on_upgrade_changed)
	_on_upgrade_changed(team, bolt.required_upgrade, has_upgrade(bolt.required_upgrade))


func _on_upgrade_changed(side: int, upgrade: StringName, enabled: bool) -> void:
	if side != team or upgrade != bolt.required_upgrade or not is_alive():
		return
	stats.attack_damage = bolt.damage if enabled else 0.0
	if not enabled and state in [State.CHASING, State.BOLT]:
		attack_target = null
		_resume_after_combat()


func can_cast_bolt() -> bool:
	return has_upgrade(bolt.required_upgrade) and super.can_cast_bolt()


func _nearest_enemy_in_aggro() -> Node3D:
	return super._nearest_enemy_in_aggro() if has_upgrade(bolt.required_upgrade) else null
