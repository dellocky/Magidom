extends Node3D

const FX = preload("res://effects/combat_fx.gd")

var team: int
var travelers := {}


func setup(side: int, tree: Node3D) -> void:
	team = side
	global_position = tree.global_position
	add_to_group("tree_passages")
	FX.ring(self, Color("64ffdd"), 3.0).position.y = 0.11
	var arch := FX.ring(self, Color("99ffee"), 1.6)
	arch.position = Vector3(0, 1.6, 1.05)
	arch.rotation.x = PI / 2.0


func travel(unit: Node3D) -> bool:
	if unit.team != team or not unit.stats.infantry or unit.stats.airborne:
		return false
	var best := INF
	var entrance: Node3D
	for gate in get_tree().get_nodes_in_group("tree_passages"):
		if gate == self or gate.team != team:
			continue
		var distance := unit.global_position.distance_to(gate.global_position)
		if distance < best:
			best = distance
			entrance = gate
	if entrance == null or not unit.issue_move(entrance.global_position):
		return false
	for gate in get_tree().get_nodes_in_group("tree_passages"):
		gate.travelers.erase(unit)
	travelers[unit] = entrance
	return true


func _physics_process(_delta: float) -> void:
	for unit in travelers.keys():
		var entrance: Node3D = travelers[unit]
		if not is_instance_valid(unit) or not is_instance_valid(entrance) or not unit.is_alive() or unit.state != unit.State.MOVING or unit.destination != entrance.global_position:
			travelers.erase(unit)
		elif unit.global_position.distance_to(entrance.global_position) <= 3.0 and not unit.incapacitated() and not unit.status_time.has(&"root"):
			unit.global_position = global_position + Vector3.BACK * 2.3
			unit.issue_stop()
			travelers.erase(unit)
