extends Node3D

const Units = preload("res://scripts/rts/game_units.gd")
const FX = preload("res://effects/combat_fx.gd")

var caster: Node3D
var ability: Resource
var remaining := 0.0
var pulse := 0.0
var elapsed := 0.0
var radius := 0.0
var following := false
var pursuing := false
var caught: Dictionary = {}
var confinement_left := 0.0
var ring: MeshInstance3D
var birds: Array[Node3D] = []


static func bird() -> MeshInstance3D:
	var shape := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("251436")
	shape.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for side in [-1, 1]:
		for vertex in [Vector3(0, 0, -0.47), Vector3(side * 0.19, 0, 0.25), Vector3(0, 0, 0.42),
			Vector3(0, 0, -0.22), Vector3(side * 0.43, 0.22, -0.11), Vector3(0, 0, 0.21),
			Vector3(side * 0.43, 0.22, -0.11), Vector3(side * 0.83, 0.14, 0.31), Vector3(0, 0, 0.21)]:
			shape.surface_add_vertex(vertex)
	shape.surface_end()
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape
	return mesh


func setup(owner_unit: Node3D, spell: Resource, point: Vector3) -> void:
	caster = owner_unit
	ability = spell
	remaining = spell.duration
	global_position = point
	add_to_group("sight_fields")
	add_to_group("movement_fields")
	add_to_group("death_observers")
	ring = FX.ring(self, Color(0.72, 0.42, 1.0), 1)
	ring.position.y = 0.09
	for index in 24:
		var raven := bird()
		add_child(raven)
		birds.append(raven)
	advance(0.0)


func advance(delta: float) -> void:
	elapsed += delta
	remaining -= delta
	if remaining <= 0.0:
		finish()
		return
	radius = Units.to_metres(ability.radius_units + ability.per_stack * caster.total_feeding())
	ring.scale = Vector3.ONE * radius
	if pursuing:
		caster.global_position = caster.global_position.move_toward(global_position, Units.to_metres(ability.travel_speed) * delta)
		if caster.global_position.is_equal_approx(global_position):
			pursuing = false
			following = true
			confinement_left = ability.confinement
			for victim in caster.nearby(global_position, Units.to_units(radius)):
				caught[victim] = true
	if following:
		global_position = caster.global_position
		if confinement_left > 0.0:
			for victim in caught.keys():
				if is_instance_valid(victim) and victim.is_alive():
					victim.apply_forced_movement(caster, limit_motion(victim, victim.global_position, victim.global_position))
			confinement_left -= delta
	pulse -= delta
	var enemies: Array = caster.nearby(global_position, Units.to_units(radius))
	for unit in enemies:
		unit.apply_status(&"miss", 0.12, ability.miss_fraction)
	while pulse <= 0.0:
		pulse += maxf(0.05, ability.interval)
		for unit in enemies:
			caster.mark(unit, ability.feeding)
	for index in birds.size():
		var angle := index * 2.4 + elapsed * (1.3 + 0.16 * (index % 4))
		var distance := radius * (0.36 + 0.6 * ((index % 7) / 6.0))
		birds[index].position = Vector3(cos(angle) * distance, 2.2 + sin(angle * 3.0) + index % 3, sin(angle) * distance)
		birds[index].rotation = Vector3(0, PI - angle, sin(elapsed * 9 + index) * 0.52)


func blocks_sight(team: int, origin: Vector2, point: Vector2) -> bool:
	if team == caster.team:
		return false
	var center := Vector2(global_position.x, global_position.z)
	if origin.distance_to(center) <= radius:
		return point.distance_to(center) > radius or origin.distance_to(point) > Units.to_metres(ability.inner_sight)
	return Geometry2D.get_closest_point_to_segment(center, origin, point).distance_to(center) <= radius


func limit_motion(unit: Node3D, _start: Vector3, finish_point: Vector3) -> Vector3:
	if confinement_left <= 0.0 or not caught.has(unit):
		return finish_point
	return global_position + (finish_point - global_position).limit_length(radius)


func unit_died(unit: Node3D) -> void:
	if unit.global_position.distance_to(global_position) <= radius and caster.is_alive():
		remaining += ability.extension
		caster.banked += ability.feeding
		caster.bank_left = ability.bank_duration


func finish() -> void:
	for group in get_groups():
		remove_from_group(group)
	caster.flock = null
	queue_free()
