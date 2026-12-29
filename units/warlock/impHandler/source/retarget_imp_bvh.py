"""Retarget units/warlock/impHandler/impMove.bvh onto the imp Mixamo rig.

Run with Blender (the model's own GLB and the BVH are imported fresh):

    blender --background --factory-startup --python retarget_imp_bvh.py -- [--out out.glb] [--preview-only]

Produces baked, in-place clips named ``idle`` and ``move`` on the existing
imp armature and exports the merged model GLB (mesh + skin + clips).
Source stays under source/ (`.gdignore`) so Godot never imports it.

Same pipeline as retarget_imp_handler_bvh.py; only the files and clip prefix
differ, so both units stay interchangeable.
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

FPS = 30
PREFIX = 'mixamorig:'
UNIT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE_DIR = os.path.dirname(os.path.abspath(__file__))
MODEL_GLB = os.path.join(UNIT_DIR, 'imp.glb')
ORIGINAL_GLB = os.path.join(SOURCE_DIR, 'imp_original.glb')
BVH_FILE = os.path.join(SOURCE_DIR, 'impMove.bvh')
BLEND_OUT = os.path.join(SOURCE_DIR, 'imp_rig.blend')
ACTION_PREFIX = 'Imp_'

# The clip is a captured walk on a curving path. One gait cycle is roughly
# 45-55 frames; search a slightly wider window for the cleanest seam.
LOOP_MIN, LOOP_MAX = 36, 110
IDLE_FRAMES = 60          # 2 s breathing loop
PREVIEW_FRAMES = 8

SIDES = ('Left', 'Right')
FINGERS = ('Thumb', 'Index', 'Middle', 'Ring', 'Pinky')

MAP = {
    'Hips': PREFIX + 'Hips',
    'Spine1': PREFIX + 'Spine',
    'Spine2': PREFIX + 'Spine1',
    'Chest': PREFIX + 'Spine2',
    'Neck1': PREFIX + 'Neck',
    'Head': PREFIX + 'Head',
}
for side in SIDES:
    MAP.update({
        side + 'Shoulder': PREFIX + side + 'Shoulder',
        side + 'Arm': PREFIX + side + 'Arm',
        side + 'ForeArm': PREFIX + side + 'ForeArm',
        side + 'Hand': PREFIX + side + 'Hand',
        side + 'Leg': PREFIX + side + 'UpLeg',
        side + 'Shin': PREFIX + side + 'Leg',
        side + 'Foot': PREFIX + side + 'Foot',
        side + 'ToeBase': PREFIX + side + 'ToeBase',
    })
    for finger in FINGERS:
        for i in (1, 2, 3, 4):
            src = '%sHand%s%d' % (side, finger, i)
            if src in ('LeftHandThumb4', 'RightHandThumb4'):
                continue  # BVH thumb has three joints plus an end joint
            MAP[src] = PREFIX + src


def cli():
    args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    out = None
    preview_only = False
    i = 0
    while i < len(args):
        if args[i] == '--out' and i + 1 < len(args):
            out = args[i + 1]
            i += 2
        elif args[i] == '--preview-only':
            preview_only = True
            i += 1
        else:
            i += 1
    return out or MODEL_GLB, preview_only


def update():
    bpy.context.view_layer.update()


def import_model():
    for obj in list(bpy.context.scene.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.ops.import_scene.gltf(filepath=ORIGINAL_GLB)


def import_bvh():
    props = bpy.ops.import_anim.bvh.get_rna_type().properties
    kw = {p.identifier for p in props}
    args = {'filepath': BVH_FILE}
    if 'global_scale' in kw:
        args['global_scale'] = 0.01      # BVH offsets are centimetres
    if 'axis_forward' in kw:
        args['axis_forward'] = '-Z'
    if 'axis_up' in kw:
        args['axis_up'] = 'Y'
    bpy.ops.import_anim.bvh(**args)


def find_rigs():
    rigs = [o for o in bpy.context.scene.objects if o.type == 'ARMATURE']
    target = next(o for o in rigs if PREFIX + 'Hips' in o.pose.bones)
    source = next(o for o in rigs if 'Hips' in o.pose.bones and o is not target)
    return target, source


def hierarchy_order(arm):
    order = []

    def walk(bone):
        order.append(bone)
        for child in bone.children:
            walk(child)

    for bone in arm.data.bones:
        if bone.parent is None:
            walk(bone)
    return order


bpy.context.scene.render.fps = FPS
import_model()
import_bvh()
RIG, SRC = find_rigs()

SOURCE_BONES = sorted(b for b in SRC.data.bones.keys())
unmapped = [b.name for b in RIG.data.bones
            if b.name not in MAP.values() and b.name not in
            (PREFIX + 'Hips', PREFIX + 'HeadTop_End')]
print('### RIGS  target=%s(%d) source=%s(%d)' %
      (RIG.name, len(RIG.data.bones), SRC.name, len(SRC.data.bones)))
print('### UNMAPPED TARGET BONES', unmapped)
missing_src = [s for s in MAP if s not in SRC.data.bones]
missing_tgt = [t for t in MAP.values() if t not in RIG.data.bones]
print('### MISSING SOURCE', missing_src)
print('### MISSING TARGET', missing_tgt)
assert not missing_src and not missing_tgt

RIG_ORDER = hierarchy_order(RIG)
RIG_REST_LOCAL = {b.name: b.matrix_local.copy() for b in RIG.data.bones}
SRC_REST_Q = {name: (SRC.matrix_world @ SRC.data.bones[name].matrix_local).to_quaternion().normalized()
              for name in MAP}
TGT_REST_Q = {name: (RIG.matrix_world @ RIG.data.bones[name].matrix_local).to_quaternion().normalized()
              for name in MAP.values()}
SRC_REST_HIP_Z = SRC.data.bones['Hips'].head_local.z
TGT_REST_HIP_Z = RIG.data.bones[PREFIX + 'Hips'].head_local.z
SCALE = TGT_REST_HIP_Z / SRC_REST_HIP_Z
print('### SCALE hips %.4f / %.4f = %.4f' % (TGT_REST_HIP_Z, SRC_REST_HIP_Z, SCALE))

for pb in RIG.pose.bones:
    pb.rotation_mode = 'QUATERNION'
    pb.matrix_basis = Matrix.Identity(4)
# The source armature is only ever read from: assigning to its pose bones
# (even resetting matrix_basis) stops its imported action evaluating.
update()


def world_q(arm, name):
    return (arm.matrix_world @ arm.pose.bones[name].matrix).to_quaternion().normalized()


def hips_yaw(arm):
    q = world_q(arm, 'Hips' if arm is SRC else PREFIX + 'Hips')
    return math.degrees(q.to_euler('XYZ').z)


def source_frame(f):
    bpy.context.scene.frame_set(f)
    update()


def desired_quats(yaw_offset_deg=0.0):
    corr = Quaternion((0, 0, 1), math.radians(yaw_offset_deg))
    out = {}
    for src_name, tgt_name in MAP.items():
        anim = world_q(SRC, src_name)
        delta = anim @ SRC_REST_Q[src_name].inverted()
        out[tgt_name] = corr @ delta @ TGT_REST_Q[tgt_name]
    return out


def apply_target(desired, hips_dz=0.0, capture=True):
    """Solve each target bone's basis from its desired world orientation."""
    pose_matrix = {}
    values = {}
    for bone in RIG_ORDER:
        name = bone.name
        if bone.parent:
            channel = pose_matrix[bone.parent.name] @ \
                bone.parent.matrix_local.inverted() @ bone.matrix_local
        else:
            channel = bone.matrix_local.copy()
        if name in desired:
            matrix = desired[name].to_matrix().to_4x4()
            matrix.translation = channel.translation
            if name == PREFIX + 'Hips' and hips_dz != 0.0:
                matrix.translation.z += hips_dz
        else:
            matrix = channel.copy()
        pose_matrix[name] = matrix
        basis = channel.inverted() @ matrix
        pb = RIG.pose.bones[name]
        pb.matrix_basis = basis
        if capture:
            values[name] = (pb.location.copy(), pb.rotation_quaternion.copy())
    update()
    if capture:
        return values


def source_hips_dz():
    posed = (SRC.matrix_world @ SRC.pose.bones['Hips'].head).z
    rest = (SRC.matrix_world @ SRC.data.bones['Hips'].head_local).z
    return (posed - rest) * SCALE


# ------------------------------------------------------------------ loop pick

def pose_signature(f, yaw_ref):
    source_frame(f)
    y = hips_yaw(SRC) - yaw_ref
    corr = Quaternion((0, 0, 1), math.radians(-y))
    sig = []
    for src_name in MAP:
        sig.append(corr @ world_q(SRC, src_name))
    return sig, source_hips_dz()


def pick_loop():
    yaw_ref = None
    signatures = {}
    for f in range(1, 181):
        if yaw_ref is None:
            source_frame(f)
            yaw_ref = hips_yaw(SRC)
        signatures[f] = pose_signature(f, yaw_ref)
    best = None
    candidates = []
    for start in range(1, 181 - LOOP_MIN):
        sig_a, dz_a = signatures[start]
        for end in range(start + LOOP_MIN, min(start + LOOP_MAX, 180) + 1):
            sig_b, dz_b = signatures[end]
            score = 0.0
            for qa, qb in zip(sig_a, sig_b):
                score += 1.0 - abs(qa.dot(qb))
            score += abs(dz_a - dz_b) * 8.0
            score += 0.0004 * abs((end - start) - 50)
            candidates.append((score, start, end))
    candidates.sort()
    for score, start, end in candidates[:8]:
        print('### LOOP CANDIDATE score=%.5f start=%d end=%d len=%d' %
              (score, start, end, end - start))
    best = candidates[0]
    return best[1], best[2]


# ---------------------------------------------------------------------- bake

def sample_move(start, end):
    samples = []
    yaw_start = None
    yaw_end = None
    source_frame(start)
    yaw_start = hips_yaw(SRC)
    source_frame(end)
    yaw_end = hips_yaw(SRC)
    span = float(end - start)
    for offset in range(end - start + 1):
        f = start + offset
        source_frame(f)
        ramp = (yaw_end - yaw_start) * (offset / span if span else 0.0)
        yaw_offset = -(yaw_start + ramp)
        desired = desired_quats(yaw_offset)
        captured = apply_target(desired, source_hips_dz())
        samples.append(captured)
    return samples


def idle_baseline():
    source_frame(1)
    yaw_offset = -hips_yaw(SRC)
    desired = desired_quats(yaw_offset)
    return apply_target(desired, source_hips_dz())


def sample_idle():
    baseline = idle_baseline()
    rest_basis = {name: RIG_REST_LOCAL[name].to_quaternion() for name in RIG_REST_LOCAL}
    spine = [PREFIX + n for n in ('Spine', 'Spine1', 'Spine2')]
    samples = []
    for frame in range(1, IDLE_FRAMES + 2):
        t = (frame - 1) / FPS
        phase = math.tau * t / (IDLE_FRAMES / FPS)   # one full cycle over 2 s
        breath = math.sin(phase)
        values = {}
        for name, (loc, rot) in baseline.items():
            pb = RIG.pose.bones[name]
            bone_rest = rest_basis[name]
            local = Quaternion()
            if name in spine:
                angle = math.radians((1.2 if name.endswith('Spine') else 0.9) * breath)
                world_delta = Quaternion((1, 0, 0), angle)
                local = bone_rest.inverted() @ world_delta @ bone_rest
            elif name == PREFIX + 'Neck':
                world_delta = Quaternion((1, 0, 0), math.radians(-0.7 * breath))
                local = bone_rest.inverted() @ world_delta @ bone_rest
            elif name == PREFIX + 'Head':
                world_delta = Quaternion((0, 1, 0), math.radians(0.9 * math.sin(phase - 0.5)))
                local = bone_rest.inverted() @ world_delta @ bone_rest
            pb.rotation_quaternion = rot @ local
            if name == PREFIX + 'Hips':
                bob = Vector((0, 0, 0.0035 * breath))
                pb.location = loc + bone_rest.inverted().to_matrix() @ bob
            else:
                pb.location = loc.copy()
            values[name] = (pb.location.copy(), pb.rotation_quaternion.copy())
        update()
        samples.append(values)
    return samples


def bake_actions():
    RIG.animation_data_create()
    RIG.animation_data.action = None
    for track in list(RIG.animation_data.nla_tracks):
        RIG.animation_data.nla_tracks.remove(track)
    for action in list(bpy.data.actions):
        if action.name.startswith(ACTION_PREFIX):
            action.use_fake_user = False
            if action.users == 0:
                bpy.data.actions.remove(action)

    start, end = pick_loop()
    move = sample_move(start, end)
    idle = sample_idle()
    print('### MOVE SAMPLES frame %d..%d -> %d keys (%.3fs)' %
          (start, end, len(move), (len(move) - 1) / FPS))

    for clip, samples in (('idle', idle), ('move', move)):
        action = bpy.data.actions.new(ACTION_PREFIX + clip)
        action.use_fake_user = True
        action.use_frame_range = True
        action.frame_start, action.frame_end = 1, len(samples)
        RIG.animation_data.action = action
        previous = {}
        for frame, bones in enumerate(samples, 1):
            for name, (location, rotation) in bones.items():
                pb = RIG.pose.bones[name]
                if name in previous:
                    rotation.make_compatible(previous[name])
                previous[name] = rotation.copy()
                pb.location, pb.rotation_quaternion = location, rotation
                pb.keyframe_insert('location', frame=frame, group=name)
                pb.keyframe_insert('rotation_quaternion', frame=frame, group=name)
        slot = RIG.animation_data.action_slot
        for layer in action.layers:
            for strip in layer.strips:
                bag = strip.channelbag(slot)
                if bag:
                    for curve in bag.fcurves:
                        for key in curve.keyframe_points:
                            key.interpolation = 'LINEAR'
        track = RIG.animation_data.nla_tracks.new()
        track.name = clip
        strip = track.strips.new(clip, 1, action)
        strip.action_slot = slot
        strip.extrapolation = 'NOTHING'
        strip.blend_type = 'REPLACE'
        track.mute = True
        RIG.animation_data.action = None
        print('### BAKED', clip, len(samples), 'keys')
    return start, end, len(move)


# ------------------------------------------------------------------- preview

def setup_preview():
    scene = bpy.context.scene
    try:
        scene.render.engine = 'BLENDER_WORKBENCH'
    except TypeError:
        pass
    scene.render.resolution_x = 640
    scene.render.resolution_y = 640
    scene.render.film_transparent = False
    scene.world.color = (0.05, 0.05, 0.06)
    scene.display.shading.light = 'STUDIO'
    scene.display.shading.color_type = 'MATERIAL'
    scene.display.shading.show_shadows = True
    target = Vector((0.0, 0.0, 0.5))
    cam_data = bpy.data.cameras.new('PreviewCam')
    cam = bpy.data.objects.new('PreviewCam', cam_data)
    scene.collection.objects.link(cam)
    cam.location = Vector((2.3, -0.35, 0.7))
    direction = (target - cam.location).normalized()
    cam.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    cam_data.lens = 50
    scene.camera = cam
    # Ground plane so foot contact is visible in the previews.
    mesh = bpy.data.meshes.new('PreviewGround')
    ground = bpy.data.objects.new('PreviewGround', mesh)
    scene.collection.objects.link(ground)
    mesh.from_pydata([(-3, -3, 0), (3, -3, 0), (3, 3, 0), (-3, 3, 0)], [], [(0, 1, 2, 3)])
    return scene


def render_previews(clip, frame_total):
    scene = setup_preview()
    RIG.animation_data.action = None
    for track in RIG.animation_data.nla_tracks:
        track.mute = track.name != clip
    out_dir = os.path.join(os.environ.get('TEMP', 'C:/Temp'), 'magidom_retarget', 'preview_imp')
    os.makedirs(out_dir, exist_ok=True)
    for i in range(PREVIEW_FRAMES):
        frame = 1 + round(i * (frame_total - 1) / max(PREVIEW_FRAMES - 1, 1))
        scene.frame_set(frame)
        update()
        scene.render.filepath = os.path.join(out_dir, '%s_%02d.png' % (clip, frame))
        bpy.ops.render.render(write_still=True)
        print('### PREVIEW', scene.render.filepath)


def lowest_mesh_z():
    """Lowest deformed vertex height: 0 means the feet meet the ground."""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    low = float('inf')
    for obj in RIG.children_recursive:
        if obj.type != 'MESH':
            continue
        evaluated = obj.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        for vertex in mesh.vertices:
            z = (evaluated.matrix_world @ vertex.co).z
            if z < low:
                low = z
        evaluated.to_mesh_clear()
    return low


def diagnose(clip, frame_total):
    scene = bpy.context.scene
    RIG.animation_data.action = None
    for track in RIG.animation_data.nla_tracks:
        track.mute = track.name != clip
    print('### DIAG', clip)
    for i in range(PREVIEW_FRAMES):
        frame = 1 + round(i * (frame_total - 1) / max(PREVIEW_FRAMES - 1, 1))
        scene.frame_set(frame)
        update()
        def p(bone_name):
            v = RIG.matrix_world @ RIG.pose.bones[bone_name].head
            return '(%.3f %.3f %.3f)' % (v.x, v.y, v.z)
        print('### DIAGFRAME %d hips%s Lfoot%s Rfoot%s Lhand%s Rhand%s floor=%+.3f' % (
            frame, p(PREFIX + 'Hips'), p(PREFIX + 'LeftFoot'),
            p(PREFIX + 'RightFoot'), p(PREFIX + 'LeftHand'), p(PREFIX + 'RightHand'),
            lowest_mesh_z()))


# -------------------------------------------------------------------- export

def export(out_path):
    scene = bpy.context.scene
    for obj in scene.objects:
        obj.select_set(False)
    RIG.select_set(True)
    for obj in RIG.children_recursive:
        if obj.type == 'MESH':
            obj.select_set(True)
    bpy.context.view_layer.objects.active = RIG
    RIG.animation_data.action = None
    for track in RIG.animation_data.nla_tracks:
        track.mute = False
    bpy.ops.export_scene.gltf(
        filepath=out_path, export_format='GLB', use_selection=True,
        use_active_scene=True, export_animations=True,
        export_animation_mode='NLA_TRACKS', export_frame_range=False,
        export_force_sampling=True, export_anim_slide_to_zero=True,
        export_cameras=False, export_lights=False, export_yup=True,
        export_image_quality=90)
    print('### EXPORTED', out_path, os.path.getsize(out_path))
    for track in RIG.animation_data.nla_tracks:
        track.mute = track.name != 'idle'
    # Write only this authoring scene and its dependencies.
    bpy.data.libraries.write(BLEND_OUT, {scene}, fake_user=True)
    print('### SAVED', BLEND_OUT)


if __name__ == '__main__':
    out_path, preview_only = cli()
    start, end, count = bake_actions()
    diagnose('move', count)
    render_previews('move', count)
    render_previews('idle', IDLE_FRAMES + 1)
    if not preview_only:
        export(out_path)
