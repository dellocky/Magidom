extends Node3D

const Units = preload("res://scripts/rts/game_units.gd")
const RADIUS := 1.6


static func closest(tree: SceneTree, point: Vector3, limit: float) -> Node3D:
	var found: Node3D
	for grove in tree.get_nodes_in_group("groves"):
		var distance := point.distance_to(grove.global_position)
		if distance <= limit:
			found = grove
			limit = distance
	return found


func _ready() -> void:
	add_to_group("groves")
	add_to_group("movement_fields")
	_branch(Vector3(0, 1.65, 0), 0.64, 0.34, 3.3, Color("754536"))
	for index in 5:
		var angle := index * TAU / 5.0
		var offset := Vector3(cos(angle), 0, sin(angle))
		_branch(offset * 0.6 + Vector3.UP * 0.46, 0.45, 0.12, 0.92, Color("885636"))
		_branch(offset + Vector3.UP * (3.15 + index * 0.16), 1.4, 0.15, 2.1, Color("286255").lightened(index * 0.04))
	_branch(Vector3(0, 4.6, 0), 1.7, 0.08, 2.8, Color("659556"))


func _branch(offset: Vector3, base: float, tip: float, height: float, color: Color) -> void:
	var branch := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = tip
	mesh.bottom_radius = base
	mesh.height = height
	mesh.radial_segments = 7
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	branch.mesh = mesh
	branch.position = offset
	add_child(branch)


func limit_motion(unit: Node3D, start: Vector3, finish: Vector3) -> Vector3:
	if unit.stats.airborne or start.distance_to(global_position) < RADIUS:
		return finish
	var nearest := Geometry3D.get_closest_point_to_segment(global_position, start, finish)
	if nearest.distance_to(global_position) >= RADIUS:
		return finish
	for web in get_tree().get_nodes_in_group("webs"):
		if web.team == unit.team and web.global_position.distance_to(nearest) <= web.radius:
			return finish
	var direction := start.direction_to(finish)
	var along := (global_position - start).dot(direction)
	var perpendicular := start + direction * along - global_position
	var entry := along - sqrt(maxf(0, RADIUS * RADIUS - perpendicular.length_squared()))
	var edge := start + direction * maxf(0, entry - 0.001)
	var normal := global_position.direction_to(edge)
	var tangent := direction.slide(normal)
	if tangent.length_squared() < 0.01:
		tangent = normal.cross(Vector3.UP)
	return edge + tangent.normalized() * minf(0.4, edge.distance_to(finish))
