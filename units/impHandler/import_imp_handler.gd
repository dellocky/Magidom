@tool
extends EditorScenePostImport
## Shared by imp.glb and impHandler.glb.
##
## Only the locomotion clips loop. Attack clips (the imp's two claw slashes,
## "claw", "empower", ...) stay one-shot. A model without an "idle" clip — the
## imp's current glb carries attacks only — simply gets no autoplay.


func _post_import(scene: Node) -> Object:
	var player := scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player:
		for clip in player.get_animation_list():
			var animation := player.get_animation(clip)
			animation.loop_mode = Animation.LOOP_LINEAR if clip in ["idle", "move"] else Animation.LOOP_NONE
		player.autoplay = "idle" if player.has_animation("idle") else ""
	return scene
