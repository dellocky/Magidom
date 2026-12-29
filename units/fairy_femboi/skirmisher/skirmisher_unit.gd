extends "res://scripts/rts/combat_unit.gd"

const Grove = preload("res://scripts/rts/grove.gd")
const Passage = preload("res://units/fairy_femboi/skirmisher/tree_passage.gd")
const Snare = preload("res://units/fairy_femboi/skirmisher/briar_snare.gd")


func get_effective_move_speed() -> float:
	var boost := spells[2].move_speed_bonus_fraction if status_time.has(&"dodge") else 0.0
	return super.get_effective_move_speed() * (1.0 + boost)


func _perform_spell(index: int, point: Vector3, _target: Node3D, _direction: Vector3) -> bool:
	var spell := spells[index]
	match index:
		0:
			var grove := Grove.closest(get_tree(), point, Units.to_metres(spell.radius_units))
			if grove == null:
				return false
			for portal in get_tree().get_nodes_in_group("tree_passages"):
				if portal.team == team and portal.global_position == grove.global_position:
					return false
			var portal := Passage.new()
			get_parent().add_child(portal)
			portal.setup(team, grove)
		1:
			var snare := Snare.new()
			get_parent().add_child(snare)
			snare.place(team, point, spell)
		2:
			apply_status(&"dodge", spell.duration)
	return true
