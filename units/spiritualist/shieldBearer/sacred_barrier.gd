extends Node3D

const Units = preload("res://scripts/rts/game_units.gd")
const FX = preload("res://effects/combat_fx.gd")

var remaining := 0.0
var extent: Vector2
var reduction: float


func place(caster: Node3D, skill: Resource, point: Vector3, direction: Vector3, solid: bool) -> void:
	global_position = point
	rotation.y = atan2(-direction.z, direction.x)
	remaining = skill.duration
	reduction = skill.damage_reduction
	extent = Vector2(Units.to_metres(skill.length_units) * 0.5, Units.to_metres(skill.radius_units))
	var surface := MeshInstance3D.new()
	var material := ShaderMaterial.new()
	material.shader = preload("res://effects/shaders/energy_field.gdshader")
	material.set_shader_parameter("tint", Color("ffca51") if solid else Color("59dbff"))
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.material_override = material
	add_child(surface)
	if solid:
		var dome := SphereMesh.new()
		dome.is_hemisphere = true
		dome.radius = 1.0
		dome.height = 1.0
		surface.mesh = dome
		surface.scale = Vector3(extent.x, 1.9, extent.y)
		var rim := FX.ring(self, Color("fff098"), 1.0)
		rim.scale = Vector3(extent.x, 1, extent.y)
		rim.position.y = 0.1
		add_to_group("movement_fields")
		for unit in get_tree().get_nodes_in_group("rts_units"):
			var local := _normalized(unit.global_position)
			if local.length_squared() < 1.0:
				unit.apply_forced_movement(caster, _outside(local))
	else:
		var wall := BoxMesh.new()
		wall.size = Vector3(extent.x * 2, 3.8, 0.13)
		surface.mesh = wall
		surface.position.y = 1.95
		add_to_group("ranged_shields")


func _normalized(point: Vector3) -> Vector2:
	var local := to_local(point)
	return Vector2(local.x, local.z) / extent


func _outside(local: Vector2) -> Vector3:
	var best := Vector3.INF
	var distance := INF
	for index in 48:
		var candidate := Vector2.from_angle(index * TAU / 48) * extent * 1.02
		var world := to_global(Vector3(candidate.x, 0, candidate.y))
		var cost := candidate.distance_squared_to(local * extent)
		if cost < distance and Units.clamp_to_arena(world).is_equal_approx(world):
			distance = cost
			best = world
	return best


func damage_multiplier(start: Vector3, finish: Vector3) -> float:
	var origin := to_local(start)
	var end := to_local(finish)
	if origin.z * end.z > 0.0 or is_equal_approx(origin.z, end.z):
		return 1.0
	var crossing := lerpf(origin.x, end.x, origin.z / (origin.z - end.z))
	return 1.0 - reduction if absf(crossing) <= extent.x else 1.0


func limit_motion(_unit: Node3D, start: Vector3, finish: Vector3) -> Vector3:
	var origin := _normalized(start)
	if origin.length_squared() < 1.0:
		return _outside(origin)
	var travel := _normalized(finish) - origin
	var length_sq := travel.length_squared()
	var projection := origin.dot(travel)
	var discriminant := projection * projection - length_sq * (origin.length_squared() - 1.0)
	if length_sq <= 0.0000001 or discriminant <= 0.0 or projection >= 0.0:
		return finish
	var fraction := (-projection - sqrt(discriminant)) / length_sq
	if fraction > 1.0:
		return finish
	return start.lerp(finish, maxf(0.0, fraction - 0.001))


func _physics_process(delta: float) -> void:
	remaining -= delta
	if remaining <= 0.0:
		for group in ["movement_fields", "ranged_shields"]:
			if is_in_group(group):
				remove_from_group(group)
		queue_free()
