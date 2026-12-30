extends Node3D

const CombatUnit = preload("res://scripts/rts/combat_unit.gd")
const Units = preload("res://scripts/rts/game_units.gd")

var caster: Node3D
var skill: Resource
var finish: Vector3
var remaining: float
var strands: Array[MeshInstance3D] = []


func start(unit: Node3D, spell: Resource) -> void:
	caster = unit
	skill = spell
	global_position = unit.global_position
	finish = global_position
	remaining = skill.duration
	for index in 10:
		strands.append(CombatUnit.energy_strand(self, Color(0.36, 0.81, 1.0), 0.15))
	extend(finish)


func extend(point: Vector3) -> void:
	finish = point
	var last := global_position + Vector3.UP * 0.12
	var side := (finish - global_position).normalized().cross(Vector3.UP)
	for index in strands.size():
		var next := global_position.lerp(finish, (index + 1.0) / strands.size()) + Vector3.UP * 0.12
		if index < strands.size() - 1:
			next += side * (0.34 if index % 2 else -0.34)
		CombatUnit.stretch(strands[index], last, next)
		last = next


func _physics_process(delta: float) -> void:
	if not is_instance_valid(caster):
		queue_free()
		return
	for unit in get_tree().get_nodes_in_group("rts_units"):
		if not caster.is_opponent(unit) or unit.status_time.has(&"trail_hit"):
			continue
		var nearest := Geometry3D.get_closest_point_to_segment(unit.global_position, global_position, finish)
		if nearest.distance_to(unit.global_position) <= Units.to_metres(skill.radius_units):
			unit.receive_damage(caster, skill.damage, skill.damage_type)
			# One damage clock per victim, shared by all overlapping trails.
			unit.apply_status(&"trail_hit", skill.interval)
	remaining -= delta
	if remaining <= 0:
		queue_free()
