"""Merge the imp's old baked idle/move actions back into the new imp.glb.

Run: blender --background --factory-startup --python merge_imp_anims.py
Writes units/warlock/impHandler/imp.glb with four clips:
  idle, move, and the two claw attack clips already in the new glb.
"""
import os
import bpy

SRC = os.path.abspath("units/impHandler")
NEW_GLB = os.path.join(SRC, "imp.glb")
BLEND = os.path.join(SRC, "source", "imp_rig.blend")
OUT = NEW_GLB

bpy.ops.wm.read_factory_settings(use_empty=True)
# Old actions were authored at 30 fps; import the new glb at the same rate so
# both share one frame rate and keep their real durations.
bpy.context.scene.render.fps = 30
bpy.context.scene.render.fps_base = 1.0

bpy.ops.import_scene.gltf(filepath=NEW_GLB)
arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
imported = [a for a in bpy.data.actions if a.users >= 0]
attack_actions = list(bpy.data.actions)
print("ATTACK ACTIONS", [(a.name, tuple(a.frame_range)) for a in attack_actions])
assert len(attack_actions) == 2, "expected the two claw actions"

with bpy.data.libraries.load(BLEND) as (src, dst):
    dst.actions = ["Imp_idle", "Imp_move"]
idle, move = dst.actions
idle.name = "idle"
move.name = "move"
idle.use_fake_user = True
move.use_fake_user = True

ad = arm.animation_data or arm.animation_data_create()
ad.action = None
for track in list(ad.nla_tracks):
    ad.nla_tracks.remove(track)

clips = [(idle, "idle"), (move, "move"), (attack_actions[0], attack_actions[0].name),
         (attack_actions[1], attack_actions[1].name)]
for action, clip_name in clips:
    track = ad.nla_tracks.new()
    track.name = clip_name
    start = int(action.frame_range[0])
    strip = track.strips.new(clip_name, start, action)
    strip.name = clip_name
    print("TRACK", clip_name, "frames", action.frame_range)

for o in bpy.context.scene.objects:
    o.select_set(False)
for o in bpy.data.objects:
    o.select_set(True)

bpy.ops.export_scene.gltf(
    filepath=OUT,
    export_format='GLB',
    export_animations=True,
    export_animation_mode='NLA_TRACKS',
    export_force_sampling=True,
    export_frame_step=1,
    export_apply=False,
    export_yup=True,
)
print("EXPORTED", OUT, os.path.getsize(OUT))
