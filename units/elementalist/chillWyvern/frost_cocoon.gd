extends MeshInstance3D

var remaining := 0.0
var healing_per_second := 0.0


func encase(target: Node3D, skill: Resource) -> void:
	target.add_child(self)
	remaining = skill.duration
	healing_per_second = skill.healing / remaining
	target.apply_status(&"encased", remaining)
	var crystal := SphereMesh.new()
	crystal.radial_segments = 8
	crystal.rings = 4
	crystal.radius = 1.8
	crystal.height = 4.8
	var ice := ShaderMaterial.new()
	ice.shader = preload("res://effects/shaders/energy_field.gdshader")
	ice.set_shader_parameter("crystal", true)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crystal.material = ice
	mesh = crystal
	position.y = 1.5 + target.get_node("Visual").position.y


func _physics_process(delta: float) -> void:
	get_parent().heal(healing_per_second * minf(delta, remaining))
	remaining -= delta
	if remaining <= 0:
		queue_free()
