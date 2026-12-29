extends Resource
class_name RavenCallerVoices
## Drag audio files into the activity arrays. Empty pools are silent.
## Each Raven Caller keeps his own playback history outside this shared resource.

@export_group("Arrival")
@export var spawn: Array[AudioStream] = []

@export_group("Orders", "")
## Uses the command chance saved in Options.
@export var move: Array[AudioStream] = []
## Attack and attack-move orders share this pool and the command chance.
@export var attack: Array[AudioStream] = []

@export_group("Abilities")
## Farmer's Reap
@export var reap: Array[AudioStream] = []
## Feast of the Murder
@export var feast: Array[AudioStream] = []
## Carrion's Pursuit, when the swarm is first summoned.
@export var swarm: Array[AudioStream] = []
## Optional spoken line for Flock's Flight, separate from the global caw.
@export var flight: Array[AudioStream] = []
## Raven's Call, when switched on.
@export var call_start: Array[AudioStream] = []

@export_group("Global sound")
## Heard by both teams when Flock's Flight begins.
@export var caw: AudioStream


func choose(activity: StringName, previous: AudioStream, rng: RandomNumberGenerator) -> AudioStream:
	var pool: Variant = get(activity)
	if not pool is Array:
		return null
	var choices: Array[AudioStream] = []
	for clip: AudioStream in pool:
		if clip != null and clip != previous:
			choices.append(clip)
	if choices.is_empty():
		# A single assigned line can play again. Ignore unfilled Inspector slots.
		return previous if pool.has(previous) else null
	return choices[rng.randi_range(0, choices.size() - 1)]
