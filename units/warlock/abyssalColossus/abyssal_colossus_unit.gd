extends "res://scripts/rts/combat_unit.gd"

const Cues = preload("res://audio/combat_cues.gd")
var _struck := {}
var _wake: MeshInstance3D
var _samples: Array[BladePose] = []

class BladePose:
	var time: float
	var base: Vector3
	var tip: Vector3

	func _init(at: float, wrist: Vector3, axis: Vector3) -> void:
		time = at
		base = wrist + axis * 0.15
		tip = wrist + axis * 1.51


@onready var _rig := $Visual.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
@onready var _elbow := _rig.find_bone("R_Forearm")
@onready var _wrist := _rig.find_bone("R_Hand")


func _set_state(next: State) -> void:
	if next == State.BOLT:
		_struck.clear()
	elif is_instance_valid(_wake):
		_wake.queue_free()
		_wake = null
		_samples.clear()
	super._set_state(next)


func _advance_bolt(previous: float) -> void:
	# The animation's release key is the center of the arc. Sweep the entire
	# interval traversed this tick, including frames skipped at low frame rates.
	var start := bolt.release_time - bolt.duration * 0.5
	var finish := start + bolt.duration
	if effects_enabled and cast_elapsed > start - 0.05:
		_trace_blade(finish)
	if previous < start - 0.04 and cast_elapsed >= start - 0.04 and effects_enabled:
		Cues.play(self, &"sweep", global_position)
	if not _released and cast_elapsed >= bolt.release_time:
		_released = true
		release_count += 1
		bolt_released.emit()
	if cast_elapsed < start or previous > finish:
		return
	var half_arc := deg_to_rad(bolt.cone_degrees * 0.5)
	for victim in nearby(global_position, bolt.radius_units):
		if _struck.has(victim) or victim.status_time.has(&"invulnerable"):
			continue
		var offset := to_local(victim.global_position)
		var angle := atan2(offset.x, -offset.z) if offset.length_squared() > 0.0001 else 0.0
		if absf(angle) > half_arc + 0.00001:
			continue
		var contact := bolt.release_time - angle / half_arc * bolt.duration * 0.5
		if contact < previous - 0.00001 or contact > cast_elapsed + 0.00001:
			continue
		var dealt := _hit(victim)
		if _struck.is_empty() and effects_enabled and dealt > 0:
			Cues.play(self, &"cleave", victim.global_position)
		_struck[victim] = true
		if dealt > 0 and effects_enabled:
			$Energy.impact(victim.global_position + Vector3.UP * 1.65)


# Sweep the actual skinned blade between poses, fading the last 100 ms.
func _trace_blade(finish: float) -> void:
	while _samples.size() and _samples[0].time < cast_elapsed - 0.105:
		_samples.pop_front()
	if cast_elapsed <= finish + 0.025:
		var wrist := _rig.get_bone_global_pose(_wrist).origin
		var axis := (wrist - _rig.get_bone_global_pose(_elbow).origin).normalized()
		_samples.append(BladePose.new(cast_elapsed, wrist, axis))
	elif _samples.is_empty() and _wake == null:
		return
	if _wake == null:
		_wake = MeshInstance3D.new()
		_wake.mesh = ImmediateMesh.new()
		_wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_wake.material_override = mat
		_rig.add_child(_wake)
	var ribbon := _wake.mesh as ImmediateMesh
	ribbon.clear_surfaces()
	if _samples.size() < 2:
		return
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for sample in _samples:
		var fade := 1.0 - (cast_elapsed - sample.time) / 0.105
		ribbon.surface_set_color(Color(0.42, 0.03, 0.8, 0.07 * fade))
		ribbon.surface_add_vertex(sample.base)
		ribbon.surface_set_color(Color(0.89, 0.37, 1.0, 0.69 * fade))
		ribbon.surface_add_vertex(sample.tip)
	ribbon.surface_end()


# The skinned tendrils are animated in the movement and spell clips.
func _perform_spell(_index: int, _point: Vector3, _target: Node3D, _direction: Vector3) -> bool:
	var skill := spells[0]
	if effects_enabled:
		Cues.play(self, &"undertow", global_position)
	for victim in nearby(global_position, skill.radius_units):
		victim.receive_damage(self, skill.damage, skill.damage_type)
		victim.apply_status(&"slow", skill.duration, skill.slow_fraction)
	var ripple := FX.ring(get_parent(), Color("c16cff"), Units.to_metres(skill.radius_units))
	ripple.global_position = global_position + Vector3.UP * 0.1
	ripple.scale = Vector3.ONE * 0.1
	var shock := ripple.create_tween()
	shock.tween_property(ripple, "scale", Vector3.ONE, 0.36)
	shock.tween_callback(ripple.queue_free)
	return true
