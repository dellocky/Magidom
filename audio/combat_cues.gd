extends RefCounted

const CLIPS = {
	&"order": preload("res://audio/warlock/order.wav"),
	&"sweep": preload("res://audio/warlock/sweep.wav"),
	&"cleave": preload("res://audio/warlock/cleave.wav"),
	&"crossing": preload("res://audio/warlock/crossing.wav"),
	&"arrival": preload("res://audio/warlock/arrival.wav"),
	&"undertow": preload("res://audio/warlock/undertow.wav"),
	&"pit": preload("res://audio/warlock/pit.wav"),
	&"snare": preload("res://audio/warlock/snare.wav"),
	&"tongue": preload("res://audio/warlock/tongue.wav"),
	&"spread": preload("res://audio/warlock/spread.wav"),
	&"smash": preload("res://audio/warlock/smash.wav"),
}


static func play(host: Node3D, cue: StringName, point: Vector3, volume := -8.0) -> void:
	if DisplayServer.get_name() == "headless" or not host.is_visible_in_tree():
		return
	var sound := AudioStreamPlayer3D.new()
	sound.stream = CLIPS[cue]
	sound.unit_size = 26.0
	sound.max_distance = 150.0
	sound.volume_db = volume
	sound.top_level = true
	host.add_child(sound)
	sound.global_position = point
	sound.finished.connect(sound.queue_free)
	sound.play()
