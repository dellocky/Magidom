extends Node
## Lights and emitters are children of the animated visual. They inherit fog
## visibility, transforms and lifetime without steering gameplay or animation.

const BEAM = preload("res://effects/shaders/energy_beam.gdshader")
const FOCUS = preload("res://effects/shaders/energy_focus.gdshader")
const SURFACE = preload("res://effects/shaders/energy_surface.gdshader")

enum Band { ICE, FLAME, ARCANE }
enum Style { ARC, SEAL, POLLEN, EMBERS, WISP }

@export var profile: StringName
@export var tint: Color
@onready var unit: Node3D = get_parent()
@onready var visual: Node3D = unit.get_node("Visual")

var _materials: Array[ShaderMaterial] = []
var _power := 0.0
var _flash := 0.0
var _trail: GPUParticles3D
var _skeleton: Skeleton3D
var _phase: float
var muzzle: Node3D


func _ready() -> void:
	# StaffTip and animation state are initialized by the unit's _ready.
	unit.ready.connect(_install, CONNECT_ONE_SHOT)


func _install() -> void:
	if not unit.effects_enabled:
		set_process(false)
		return
	_phase = fmod(float(unit.get_instance_id()), 41.0)
	var rigs := visual.find_children("*", "Skeleton3D", true, false)
	if not rigs.is_empty():
		_skeleton = rigs[0]
	unit.bolt_released.connect(_pulse)
	unit.spell_cast.connect(_pulse)
	match profile:
		&"lancer":
			_lance()
		&"phalanx":
			_spear()
		&"shield_bearer":
			var seal := _socket("L_Hand", Vector3(-0.86, 1.74, -0.74), 1.3, Style.SEAL)
			seal.basis = _rest("L_Hand").basis.inverse() * Basis(Vector3.UP, 0.66).scaled(seal.scale)
			seal.material_override.set_shader_parameter("flush", true)
			_socket("R_Hand", Vector3(1.52, 1.94, -1.1), 1.03, Style.EMBERS)
		&"hawk_rider":
			var crown := visual.get_node_or_null("StormCrown") as MeshInstance3D
			if crown:
				_surface(crown, 0, true)
			_focus(unit.staff_tip, Vector3.ZERO, 0.94, Style.ARC)
		&"chill_wyvern":
			_inlay(Band.ICE)
			muzzle = _socket("Skull", Vector3(-0.04, 1.32, -3.58), 1.36, Style.ARC)
		&"fire_bomber":
			_inlay(Band.FLAME)
			for side in [-1, 1]:
				_socket("Pinion%d" % side, Vector3(side * 2.87, 4.86, -2.08), 1.87, Style.EMBERS)
			_socket("Tip", Vector3(0, 0.46, 2.0), 1.95, Style.EMBERS)
		&"dagger_dancer":
			_edge("R_Hand", Vector3(1.23, 1.86, 0.09), Vector3(1.89, 2.61, 0.04))
			_edge("L_Hand", Vector3(-1.21, 1.94, -0.22), Vector3(-1.74, 2.73, -0.39))
		&"tranqulist":
			_socket("L_Hand", Vector3(-0.98, 3.12, -0.07), 1.88, Style.POLLEN)
		&"watcher":
			_inlay(Band.FLAME)
			muzzle = _socket("Eye", Vector3(0, 3.0, -0.81), 1.4, Style.WISP)
		&"succubus":
			for hand in ["L_Hand", "R_Hand"]:
				_socket(hand, _rest(hand).origin + Vector3.DOWN * 0.12, 1.03, Style.WISP)
		&"abyssal_colossus":
			apply_chassis(visual)
			_socket("Spine01", Vector3(0, 2.63, -0.61), 1.04, Style.WISP)
			_socket("L_Hand", _rest("L_Hand").origin + Vector3(0, -0.1, -0.17), 1.12, Style.WISP)
		&"imp_handler", &"imp":
			for hand in ["mixamorig_LeftHand", "mixamorig_RightHand"]:
				_socket(hand, _rest(hand).origin, 0.39, Style.EMBERS)
		&"lantern":
			_inlay(Band.FLAME)
			_focus(visual, Vector3.ZERO, 2.5, Style.EMBERS)
		&"raven_caller":
			var scythe := visual.find_child("Scythe", true, false) as MeshInstance3D
			_surface(scythe, 3)
			_surface(scythe, 6)
			_focus(scythe, Vector3(0, 0.61, 0), 0.37, Style.WISP)


func apply_chassis(model: Node3D) -> void:
	# The Tribute Gate displays the model before the unit enters the tree.
	var plating := _material(preload("res://units/warlock/abyssalColossus/void_chassis.gdshader"))
	for part in ["Costume", "RightArm", "LeftArm"]:
		model.find_child(part, true, false).material_override = plating


func _rest(bone: String) -> Transform3D:
	return _skeleton.get_bone_global_rest(_skeleton.find_bone(bone))


func _attach(bone: String) -> BoneAttachment3D:
	var socket := BoneAttachment3D.new()
	socket.name = bone + "Emitter"
	_skeleton.add_child(socket)
	socket.bone_name = bone
	return socket


# Positions are authored in the mesh's bind pose, including rotated skeletons.
func _socket(bone: String, point: Vector3, size: float, style: Style) -> MeshInstance3D:
	return _focus(_attach(bone), _rest(bone).affine_inverse() * point, size, style)


func _material(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("phase", _phase + _materials.size() * 0.79)
	_materials.append(mat)
	return mat


func _inlay(band: Band) -> void:
	var mesh := visual.find_child("Lantern" if profile == &"lantern" else "Costume", true, false) as MeshInstance3D
	var base := mesh.get_active_material(0) as StandardMaterial3D
	if not base or not base.albedo_texture:
		return
	var mat := _material(preload("res://effects/shaders/energy_inlay.gdshader"))
	mat.set_shader_parameter("paint", base.albedo_texture)
	mat.set_shader_parameter("band", band)
	mesh.material_overlay = mat


func _surface(mesh: MeshInstance3D, index: int, radial := false) -> void:
	var mat := _material(SURFACE)
	mat.set_shader_parameter("radial", radial)
	mesh.set_surface_override_material(index, mat)
	if mesh.mesh.get_surface_count() == 1:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _focus(parent: Node3D, point: Vector3, size: float, style: Style) -> MeshInstance3D:
	var glow := MeshInstance3D.new()
	glow.name = "Radiance"
	glow.mesh = QuadMesh.new()
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position = point
	glow.scale = Vector3.ONE * size
	glow.extra_cull_margin = 0.7
	var mat := _material(FOCUS)
	mat.set_shader_parameter("style", style)
	glow.material_override = mat
	parent.add_child(glow)
	return glow


static func beam_mesh(width: float, span: float) -> MeshInstance3D:
	var beam := MeshInstance3D.new()
	beam.name = "EnergyBeam"
	var quad := QuadMesh.new()
	quad.size = Vector2(span, width)
	beam.mesh = quad
	beam.custom_aabb = AABB(Vector3(-width, -width, -span) * 0.5, Vector3(width, width, span))
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return beam


func _beam(parent: Node3D, start: Vector3, end: Vector3, width: float, tapered := true) -> void:
	var beam := beam_mesh(width, start.distance_to(end))
	beam.position = (start + end) * 0.5
	beam.basis = Basis.looking_at(end - start)
	var mat := _material(BEAM)
	mat.set_shader_parameter("tapered", tapered)
	beam.material_override = mat
	parent.add_child(beam)


func _edge(bone: String, start: Vector3, end: Vector3) -> void:
	var parent := _attach(bone)
	var local := _rest(bone).affine_inverse()
	_beam(parent, local * start, local * end, 0.63)
	_focus(parent, local * end, 0.72, Style.ARC)


func _grip(mesh: MeshInstance3D, socket: float) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://effects/shaders/energy_grip.gdshader")
	mat.set_shader_parameter("socket", socket)
	mesh.set_surface_override_material(0, mat)


func _lance() -> void:
	var grip := visual.find_child("Grip", true, false) as Node3D
	# Keep the gilded emitter and guard. Replace the opaque crystal and core.
	grip.get_node("Dawn").hide()
	grip.get_node("Core").hide()
	grip.get_node("Arc").hide()
	_grip(grip.get_node("Haft"), 0.84)
	_beam(grip, Vector3.FORWARD * 0.78, Vector3.FORWARD * 2.67, 0.95, false)
	_surface(grip.get_node("Halo"), 0)
	_beam(grip, Vector3.FORWARD * 2.58, Vector3.FORWARD * 3.95, 1.85)
	_focus(grip, Vector3.FORWARD * 2.81, 1.8, Style.SEAL)
	_focus(grip, Vector3.FORWARD * 0.51, 1.28, Style.ARC)
	_trail = GPUParticles3D.new()
	_trail.name = "IonWake"
	_trail.position = Vector3.FORWARD * 3.5
	_trail.emitting = false
	_trail.local_coords = false
	_trail.amount = 34
	_trail.lifetime = 0.26
	_trail.visibility_aabb = AABB(Vector3.ONE * -5.0, Vector3.ONE * 10.0)
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var motion := ParticleProcessMaterial.new()
	motion.gravity = Vector3.ZERO
	motion.spread = 180.0
	motion.initial_velocity_min = 0.4
	motion.initial_velocity_max = 1.8
	var fade := GradientTexture1D.new()
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color.WHITE, Color.TRANSPARENT])
	motion.color_ramp = fade
	_trail.process_material = motion
	var spark := QuadMesh.new()
	spark.size = Vector2(0.048, 0.048)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = tint * 2.0
	spark.material = mat
	_trail.draw_pass_1 = spark
	grip.add_child(_trail)


func _spear() -> void:
	var spear := visual.find_child("Spear", true, false) as MeshInstance3D
	# Preserve the mesh bounds used to aim the thrust and scale its reach.
	var hidden := StandardMaterial3D.new()
	hidden.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hidden.albedo_color = Color.TRANSPARENT
	spear.set_surface_override_material(2, hidden)
	_grip(spear, 0.51)
	_surface(spear, 1)
	_beam(spear, Vector3.FORWARD * 3.57, Vector3.FORWARD * 4.65, 1.52)
	_beam(spear, Vector3.FORWARD * 0.35, Vector3.FORWARD * 3.66, 0.81, false)
	_focus(spear, Vector3.FORWARD * 3.72, 1.24, Style.SEAL)


func impact(point: Vector3) -> void:
	if not unit.effects_enabled or not unit.fx_point_visible(point):
		return
	_flash = 1.0
	var burst := beam_flash(tint)
	unit.add_child(burst)
	burst.top_level = true
	burst.global_position = point
	var tween := burst.create_tween().set_parallel()
	tween.tween_property(burst, "scale", Vector3.ONE * 3.2, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(burst.material_override, "shader_parameter/gain", 0.0, 0.24)
	tween.chain().tween_callback(burst.queue_free)


static func beam_flash(color: Color) -> MeshInstance3D:
	var burst := MeshInstance3D.new()
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	burst.mesh = QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = FOCUS
	mat.set_shader_parameter("tint", color)
	mat.set_shader_parameter("style", Style.SEAL)
	mat.set_shader_parameter("gain", 1.8)
	burst.material_override = mat
	return burst


func _pulse() -> void:
	_flash = 1.0


func _process(delta: float) -> void:
	if not unit.is_visible_in_tree():
		if _trail:
			_trail.emitting = false
		return
	var active: bool = unit.spell_active(0) or unit.state in [unit.State.BOLT, unit.State.CHANNEL]
	if profile == &"raven_caller":
		active = active or unit.stats.airborne
	elif profile == &"imp_handler":
		active = active or unit.overseeing
	if _trail:
		_trail.emitting = unit.charging
	_flash = maxf(0.0, _flash - delta * 3.5)
	var target := maxf(_flash, 0.78 if active else 0.0)
	var next := move_toward(_power, target, delta * 6.0)
	if next != _power:
		_power = next
		for mat in _materials:
			mat.set_shader_parameter("power", _power)

