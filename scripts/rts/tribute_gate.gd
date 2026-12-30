extends Node3D

const Units = preload("res://scripts/rts/game_units.gd")
const GateShader = preload("res://effects/shaders/gate_shadows.gdshader")
const Cues = preload("res://audio/combat_cues.gd")

var team: int
var skill: Resource
var vision: Node
var counter := Label3D.new()
var tribute := 0
var remaining := 0.0
var opened := false
var complete := false
## A true value means the unit reached the mouth and waited for its escorts.
var volunteers: Dictionary = {}
var mouth: MeshInstance3D
var preview: Node3D
var player: AnimationPlayer
var arms: Array[Node3D] = []
var _projection: ShaderMaterial


func setup(side: int, spell: Resource, sight: Node) -> void:
	team = side
	skill = spell
	vision = sight
	add_to_group("tribute_gates")
	add_to_group("death_observers")
	add_to_group("displacement_observers")
	var diameter := 2.0 * Units.to_metres(skill.aoe_radius_units)
	var shadow := _surface(Vector2.ONE * diameter, false)
	shadow.rotation.x = -PI * 0.5
	shadow.position.y = 0.07
	mouth = _surface(Vector2(2.0 * Units.to_metres(skill.mouth_radius_units), 10), true)
	mouth.position.y = 4.6
	add_child(counter)
	counter.position.y = 10.6
	counter.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	counter.no_depth_test = true
	counter.font_size = 48
	counter.pixel_size = 0.038
	counter.modulate = Color("f6d9ff")
	_refresh()


func _surface(size: Vector2, vertical: bool) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = size
	mesh.mesh = plane
	var material := ShaderMaterial.new()
	material.shader = GateShader
	material.set_shader_parameter("portal", vertical)
	mesh.material_override = material
	add_child(mesh)
	return mesh


func hit_test(camera: Camera3D, screen: Vector2, ground: Vector3) -> bool:
	if ground.distance_to(global_position) <= Units.to_metres(skill.mouth_radius_units):
		return true
	var origin := camera.project_ray_origin(screen)
	var ray := camera.project_ray_normal(screen)
	var hit: Variant = Plane(Vector3.BACK, global_position.z).intersects_ray(origin, ray)
	if hit == null:
		return false
	var local := mouth.to_local(hit)
	return (Vector2(local.x, local.y) * 2.0 / mouth.mesh.size).length() <= 1.0


func offer(unit: Node3D) -> bool:
	if complete or unit.team != team or not unit.issue_move(global_position):
		return false
	volunteers[unit] = false
	for escort in unit.tribute_escorts():
		escort.issue_move(global_position)
	return true


func _waiting_for_escorts(unit: Node3D) -> bool:
	# A handler's death despawns his imps. Let the explicitly offered ones
	# cross first, regardless of selection order or their distance behind him.
	for escort in unit.tribute_escorts():
		if volunteers.has(escort):
			return true
	return false


func _physics_process(delta: float) -> void:
	if complete:
		return
	if opened:
		remaining -= delta
		_refresh()
	for unit in volunteers.keys():
		if complete:
			break
		if not is_instance_valid(unit) or unit.is_queued_for_deletion() or not unit.is_alive():
			volunteers.erase(unit)
		elif unit.state not in [unit.State.MOVING, unit.State.IDLE] or not unit.destination.is_equal_approx(global_position):
			volunteers.erase(unit)
		elif unit.global_position.distance_to(global_position) <= Units.to_metres(skill.mouth_radius_units):
			if _waiting_for_escorts(unit):
				volunteers[unit] = true
				continue
			volunteers.erase(unit)
			unit._drain_health(unit.health)
			_credit(unit)
		elif volunteers[unit] and unit.state == unit.State.IDLE:
			# Leash drag can carry a waiting handler past the mouth.
			unit.issue_move(global_position)
		elif unit.state != unit.State.MOVING:
			volunteers.erase(unit)


func unit_displaced(unit: Node3D, start: Vector3, finish: Vector3) -> void:
	if complete or unit.team == team or not unit.is_alive():
		return
	var contact := Geometry3D.get_closest_point_to_segment(global_position, start, finish)
	if contact.distance_to(global_position) <= Units.to_metres(skill.mouth_radius_units):
		unit.global_position = contact
		unit._drain_health(unit.health)


func unit_died(unit: Node3D) -> void:
	if not complete and unit.team != team and unit.global_position.distance_to(global_position) <= Units.to_metres(skill.aoe_radius_units):
		_credit(unit)


func _credit(unit: Node3D) -> void:
	var amount: int = skill.hero_value if unit.stats.hero else 1
	if not opened:
		var needed: int = skill.tribute_required - tribute
		tribute += mini(needed, amount)
		amount = maxi(0, amount - needed)
		if tribute == skill.tribute_required:
			_begin_crossing()
	remaining -= amount * skill.seconds_per_tribute
	_refresh()


func _begin_crossing() -> void:
	opened = true
	remaining = skill.duration
	var template: Node3D = skill.summon.instantiate()
	preview = template.get_node("Visual")
	template.get_node("Energy").apply_chassis(preview)
	template.remove_child(preview)
	template.free()
	add_child(preview)
	preview.rotation.y = PI
	_projection = preview.find_child("Costume", true, false).material_override
	_projection.set_shader_parameter("crossing", true)
	_projection.set_shader_parameter("portal_z", global_position.z)
	_projection.set_shader_parameter("aperture_center", mouth.global_position)
	Cues.play(self, &"crossing", global_position)
	player = preview.find_child("AnimationPlayer", true, false)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.play("emerge")
	counter.position.y = 12.4
	for side in ["RightArm", "LeftArm"]:
		var arm: MeshInstance3D = preview.find_child(side, true, false)
		var hand := MeshInstance3D.new()
		hand.mesh = arm.mesh
		hand.material_override = arm.material_override.duplicate()
		hand.material_override.set_shader_parameter("gate_reach", true)
		hand.scale = preview.scale
		add_child(hand)
		arms.append(hand)


func _refresh() -> void:
	if not opened:
		counter.text = "%d/%d" % [tribute, skill.tribute_required]
		return
	if remaining <= 0.0001:
		_summon()
		return
	counter.text = "%.1f s" % remaining
	var progress: float = 1.0 - remaining / skill.duration
	mouth.scale.x = 1.0 + 1.65 * smoothstep(0.1, 0.78, progress)
	var reach := smoothstep(0.0, 0.15, progress)
	for index in arms.size():
		var side := -1 if index == 0 else 1
		var hand := arms[index]
		var grip := Vector3(side * mouth.scale.x * 2.0 * reach, 4.5, lerpf(-3.0, 1.1, reach))
		# Pull the projected arms through the opening before revealing the rig.
		grip = grip.lerp(Vector3(side * 1.25, 4.8, -2.4), smoothstep(0.81, 0.89, progress))
		hand.rotation = Vector3(0.68, PI, -side * (0.42 + progress * 0.44))
		# The new arm mesh uses the Colossus bind pose. Anchor its fist
		# at the gate edge while the shoulder remains behind the portal.
		hand.position = grip - hand.basis * Vector3(-side * 1.22, 1.25, -0.26)
		hand.visible = progress < 0.89
	preview.visible = progress >= 0.76
	# Widen the clipping ellipse as the shoulders cross. Sword tips must
	# never appear disconnected outside the mouth during the approach.
	var aperture: Vector2 = mouth.mesh.size * Vector2(mouth.scale.x, 1.0) * 0.5
	_projection.set_shader_parameter("aperture", aperture * (1.0 + smoothstep(0.94, 1.0, progress)))
	var step := clampf((progress - 0.72) / 0.28, 0.0, 1.0)
	preview.position.z = lerpf(-7.0, 3.0, step * step)
	player.seek(lerpf(0.46, 1.0, step) * player.current_animation_length, true)


func _summon() -> void:
	complete = true
	hide()
	Cues.play(get_parent(), &"arrival", global_position)
	var mech: Node3D = skill.summon.instantiate()
	mech.team = team
	mech.vision_system = vision
	mech.rotation.y = PI
	mech.position = Units.clamp_to_arena(global_position + Vector3.BACK * 3.0)
	get_parent().add_child(mech)
	vision.register_unit(mech)
	for group in ["tribute_gates", "death_observers", "displacement_observers"]:
		remove_from_group(group)
	queue_free()
