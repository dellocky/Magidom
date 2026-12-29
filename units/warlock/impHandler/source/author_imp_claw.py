"""Author the imp's ``claw`` auto-attack on the Mixamo rig and re-export.

Run in Blender:

    blender --background --python author_imp_claw.py -- [--no-export]

Opens ``imp_rig.blend`` (idle + move already baked by retarget_imp_bvh.py),
authors a one-shot ``claw`` clip and re-exports ``imp.glb`` with all three.

The clip is a right-hand diagonal rake:

    1 - 8    coil away from the target: hips and chest twist right, hand
             lifts high and back, weight settles onto the back foot
    8 - 9    a one-frame beat on the wind-up so the pose reads
    9 - 11.5 whip across the front, torso uncoiling, weight driving forward
    11.5     contact - lines up with release_time 0.35 s in imp_claw.tres
    11.5-15  follow-through: hand keeps travelling, body overshoots
    15 - 28  settle back to the exact idle stance

Poses are written as world-space deltas from the idle stance and solved with
two-bone IK for arms and legs, so the feet stay planted and the hand travels
a clean arc instead of drifting with FK guesswork. The imp faces -Y.

Arm targets are stored shoulder-relative: a world direction plus a radius in
metres. Interpolating those (slerp on the direction, lerp on the radius) keeps
the hand on an arc at a controlled extension all the way through the swing,
which is what keeps the arm's silhouette long and the strike legible. Absolute
wrist positions would chord straight through the shoulder and fold the elbow.

Source stays under source/ (``.gdignore``) so Godot never imports it.
"""
import math
import os
import sys

import bpy
from mathutils import Quaternion, Vector

FPS = 30
P = 'mixamorig:'
UNIT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE_DIR = os.path.dirname(os.path.abspath(__file__))
BLEND_PATH = os.path.join(SOURCE_DIR, 'imp_rig.blend')
MODEL_GLB = os.path.join(UNIT_DIR, 'imp.glb')
ACTION_PREFIX = 'Imp_'
CLIP = 'claw'
FRAMES = 28                 # 0.9 s at 30 fps, matching imp_claw.tres duration
CONTACT_FRAME = 11.5        # 0.35 s release_time

SIDES = ('Left', 'Right')
FINGERS = ('Index', 'Middle', 'Ring', 'Pinky')

# Curl axis sign: rotating the fingers about index->pinky axis by +x should
# fold the tips toward the palm. Flip if a wrist preview shows them bending back.
RIGHT_CURL_SIGN = -1.0
LEFT_CURL_SIGN = -1.0


# ------------------------------------------------------------------ helpers

def cli():
    args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    return '--no-export' not in args


def update():
    bpy.context.view_layer.update()


def delta(yaw=0.0, pitch=0.0, roll=0.0):
    """World-space rotation: yaw about Z, pitch about X, roll about Y."""
    return (Quaternion((0.0, 0.0, 1.0), math.radians(yaw)) @
            Quaternion((1.0, 0.0, 0.0), math.radians(pitch)) @
            Quaternion((0.0, 1.0, 0.0), math.radians(roll)))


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


def dir_quat(rest_q, rest_dir, target_dir, roll=0.0):
    """World orientation whose +Y axis (bone direction) points at target_dir."""
    target_dir = target_dir.normalized()
    q = rest_dir.normalized().rotation_difference(target_dir) @ rest_q
    if roll:
        q = Quaternion(target_dir, math.radians(roll)) @ q
    return q


def solve_two_bone(root, target, upper, lower, pole):
    """Elbow/knee position for a chain rooted at `root`, reaching for `target`.

    `pole` is a world point the joint should bend toward.
    Returns (joint, reached_target, clamped_distance).
    """
    offset = target - root
    distance = offset.length
    reachable = min(max(distance, abs(upper - lower) + 1e-4), upper + lower - 1e-4)
    axis = offset.normalized() if distance > 1e-6 else Vector((0.0, -1.0, 0.0))
    cos_angle = (upper * upper + reachable * reachable - lower * lower) / (2.0 * upper * reachable)
    angle = math.acos(min(max(cos_angle, -1.0), 1.0))
    bend = pole - root
    bend -= axis * bend.dot(axis)
    if bend.length < 1e-5:
        bend = axis.cross(Vector((0.0, 0.0, 1.0)))
        if bend.length < 1e-5:
            bend = axis.cross(Vector((1.0, 0.0, 0.0)))
    bend.normalize()
    joint = root + axis * (upper * math.cos(angle)) + bend * (upper * math.sin(angle))
    reached = root + axis * reachable
    return joint, reached, distance - reachable


def apply_world_pose(rig, order, desired, offsets):
    """Pose every bone from an absolute world orientation, then capture it."""
    pose_matrix = {}
    values = {}
    for bone in order:
        name = bone.name
        if bone.parent:
            channel = (pose_matrix[bone.parent.name] @
                       bone.parent.matrix_local.inverted() @ bone.matrix_local)
        else:
            channel = bone.matrix_local.copy()
        if name in desired:
            matrix = desired[name].to_matrix().to_4x4()
            matrix.translation = channel.translation + offsets.get(name, Vector())
        else:
            matrix = channel.copy()
        pose_matrix[name] = matrix
        pb = rig.pose.bones[name]
        pb.matrix_basis = channel.inverted() @ matrix
        values[name] = (pb.location.copy(), pb.rotation_quaternion.copy())
    update()
    return values


# --------------------------------------------------------------- idle stance

def capture_idle(rig):
    """Read the retargeted idle pose at frame 1: our neutral for the clip."""
    for track in rig.animation_data.nla_tracks:
        track.mute = True
    rig.animation_data.action = bpy.data.actions[ACTION_PREFIX + 'idle']
    bpy.context.scene.frame_set(1)
    update()

    world_q = {}
    head = {}
    for pb in rig.pose.bones:
        world_q[pb.name] = (rig.matrix_world @ pb.matrix).to_quaternion().normalized()
        head[pb.name] = rig.matrix_world @ pb.head
    rest_dir = {name: (q @ Vector((0.0, 1.0, 0.0))).normalized()
                for name, q in world_q.items()}

    rig.animation_data.action = None
    return world_q, head, rest_dir


# ------------------------------------------------------------------- poses

def blank_pose():
    return dict(
        hips_yaw=0.0, hips_pitch=0.0, hips_roll=0.0,
        hips_dx=0.0, hips_dy=0.0, hips_dz=0.0,
        spine_yaw=0.0, spine_pitch=0.0, spine_roll=0.0,
        neck_yaw=0.0, neck_pitch=0.0,
        head_yaw=0.0, head_pitch=0.0,
        rs_protract=0.0, rs_elevate=0.0,
        ls_protract=0.0, ls_elevate=0.0,
        rw_dir=(-0.442, 0.115, -0.890), rw_r=0.195,
        lw_dir=(0.520, -0.162, -0.838), lw_r=0.176,
        rpole=(-0.75, 0.45, 0.10), lpole=(0.75, 0.45, 0.10),
        curl=0.25,
    )


def key_pose(frame, ease, **overrides):
    pose = blank_pose()
    pose.update(overrides)
    pose['frame'] = frame
    pose['ease'] = ease
    return pose


# Arm targets are directions from the shoulder plus an extension radius; the
# neutral values are the idle stance's own reach, so frame 1/28 match idle.
NEUTRAL = dict(
    rw_dir=(-0.442, 0.115, -0.890), rw_r=0.195,
    lw_dir=(0.520, -0.162, -0.838), lw_r=0.176,
    rpole=(-0.75, 0.45, 0.10),
    lpole=(0.75, 0.45, 0.10),
)

KEYS = [
    key_pose(1, 'out', **NEUTRAL),

    # Wind up: twist away, cock the striking hand high and back, plant the
    # weight on the trailing foot. The hand sits above the shoulder line and
    # clear of the body silhouette.
    key_pose(8, 'out',
             hips_yaw=15.0, hips_pitch=-4.0, hips_roll=-5.0,
             hips_dx=0.014, hips_dy=0.030, hips_dz=-0.012,
             spine_yaw=18.0, spine_pitch=-5.0, spine_roll=-4.0,
             neck_yaw=10.0, neck_pitch=-2.0,
             head_yaw=20.0, head_pitch=-3.0,
             rs_protract=-8.0, rs_elevate=8.0,
             ls_protract=6.0, ls_elevate=-2.0,
             rw_dir=(-0.336, 0.671, 0.660), rw_r=0.210,
             rpole=(-0.55, 0.55, 0.55),
             lw_dir=(0.394, -0.705, -0.590), lw_r=0.189,
             curl=0.75),

    # One-frame beat: the wind-up is held just long enough to read.
    key_pose(9, 'smooth',
             hips_yaw=15.0, hips_pitch=-4.0, hips_roll=-5.0,
             hips_dx=0.014, hips_dy=0.030, hips_dz=-0.012,
             spine_yaw=18.0, spine_pitch=-5.0, spine_roll=-4.0,
             neck_yaw=10.0, neck_pitch=-2.0,
             head_yaw=20.0, head_pitch=-3.0,
             rs_protract=-8.0, rs_elevate=8.0,
             ls_protract=6.0, ls_elevate=-2.0,
             rw_dir=(-0.336, 0.671, 0.660), rw_r=0.210,
             rpole=(-0.55, 0.55, 0.55),
             lw_dir=(0.394, -0.705, -0.590), lw_r=0.189,
             curl=0.75),

    # Contact: the torso has whipped the other way and the claw is out in
    # front of the chest, clear of the body, at the moment damage lands.
    key_pose(11.5, 'in',
             hips_yaw=-8.0, hips_pitch=9.0, hips_roll=5.0,
             hips_dx=-0.010, hips_dy=-0.032, hips_dz=-0.016,
             spine_yaw=-22.0, spine_pitch=6.0, spine_roll=4.0,
             neck_yaw=-9.0, neck_pitch=1.0,
             head_yaw=-18.0, head_pitch=3.0,
             rs_protract=13.0, rs_elevate=3.0,
             ls_protract=-7.0, ls_elevate=2.0,
             # Passes around the imp's right flank, not through the centre,
             # so the claw clears the torso silhouette from the game camera.
             rw_dir=(-0.281, -0.863, -0.421), rw_r=0.207,
             rpole=(-0.75, 0.15, -0.35),
             lw_dir=(0.209, 0.815, -0.541), lw_r=0.200,
             curl=0.15),

    # Follow-through: the hand keeps travelling across and finishes out to the
    # imp's left, clear of the body silhouette from any camera angle, while the
    # body overshoots and the offhand drops back to counterbalance.
    key_pose(15, 'out',
             hips_yaw=-12.0, hips_pitch=10.0, hips_roll=4.0,
             hips_dx=-0.012, hips_dy=-0.034, hips_dz=-0.016,
             spine_yaw=-26.0, spine_pitch=5.0, spine_roll=3.0,
             neck_yaw=-11.0, neck_pitch=1.0,
             head_yaw=-22.0, head_pitch=3.0,
             rs_protract=15.0, rs_elevate=0.0,
             ls_protract=-9.0, ls_elevate=3.0,
             rw_dir=(0.925, 0.031, -0.380), rw_r=0.212,
             rpole=(-0.80, 0.10, -0.45),
             lw_dir=(0.072, 0.957, -0.281), lw_r=0.210,
             curl=0.20),

    # Recover: unwind halfway, hand drops back toward the hanging stance.
    key_pose(21, 'smooth',
             hips_yaw=-4.0, hips_pitch=3.0, hips_roll=1.0,
             hips_dx=-0.004, hips_dy=-0.012, hips_dz=-0.006,
             spine_yaw=-9.0, spine_pitch=2.0, spine_roll=1.0,
             neck_yaw=-3.0, neck_pitch=0.0,
             head_yaw=-7.0, head_pitch=1.0,
             rs_protract=5.0, rs_elevate=1.0,
             ls_protract=-3.0, ls_elevate=1.0,
             rw_dir=(0.184, -0.077, -0.980), rw_r=0.162,
             rpole=(-0.75, 0.40, -0.10),
             lw_dir=(0.405, 0.512, -0.758), lw_r=0.180,
             curl=0.30),

    # A small counter-overshoot stops the settle feeling mechanical.
    key_pose(26, 'smooth',
             hips_yaw=2.0, hips_pitch=-1.0, hips_roll=-1.0,
             hips_dy=0.006, hips_dz=-0.002,
             spine_yaw=3.0, spine_pitch=-1.0, spine_roll=-1.0,
             neck_yaw=1.0, head_yaw=2.0,
             rw_dir=(-0.498, 0.158, -0.853), rw_r=0.188,
             lpole=(0.75, 0.45, 0.10),
             lw_dir=(0.526, -0.222, -0.821), lw_r=0.177,
             curl=0.28),

    key_pose(FRAMES, 'smooth', **NEUTRAL),
]


def ease(t, kind):
    t = min(max(t, 0.0), 1.0)
    if kind == 'in':
        return t * t
    if kind == 'out':
        return 1.0 - (1.0 - t) * (1.0 - t)
    if kind == 'linear':
        return t
    return t * t * (3.0 - 2.0 * t)


def sample_params(frame):
    """Interpolate the key poses at a (possibly fractional) frame."""
    for index in range(1, len(KEYS)):
        prev, nxt = KEYS[index - 1], KEYS[index]
        if frame <= nxt['frame']:
            span = nxt['frame'] - prev['frame']
            t = 0.0 if span <= 0 else (frame - prev['frame']) / span
            t = ease(t, nxt['ease'])
            out = {}
            for name, value in prev.items():
                if name in ('frame', 'ease'):
                    continue
                other = nxt[name]
                if name.endswith('_dir'):
                    # Directions travel around the shoulder, not across it.
                    out[name] = tuple(Vector(value).slerp(Vector(other), t))
                elif isinstance(value, tuple):
                    out[name] = tuple(a + (b - a) * t for a, b in zip(value, other))
                else:
                    out[name] = value + (other - value) * t
            return out
    last = KEYS[-1]
    return {k: v for k, v in last.items() if k not in ('frame', 'ease')}


def curl_axis(idle_head, side):
    """World axis across the knuckles, from index base toward pinky base.

    Read from the idle stance: the curl is applied in that frame, then carried
    into the current pose by the hand's own delta.
    """
    index = idle_head[P + side + 'HandIndex1']
    pinky = idle_head[P + side + 'HandPinky1']
    return (pinky - index).normalized()


def pose_frame(rig, order, idle_q, idle_head, rest_dir, ankle, knee_pole, params):
    """Build one full-body pose and return the baked bone values."""
    q_hips = delta(params['hips_yaw'], params['hips_pitch'], params['hips_roll'])
    desired = {P + 'Hips': q_hips @ idle_q[P + 'Hips']}

    shares = (0.30, 0.33, 0.37)
    acc = 0.0
    q_spine = q_hips
    for name, share in zip(('Spine', 'Spine1', 'Spine2'), shares):
        acc += params['spine_yaw'] * share
        q = q_hips @ delta(acc, params['spine_pitch'] * share, params['spine_roll'] * share)
        desired[P + name] = q @ idle_q[P + name]
        q_spine = q

    # Clavicles ride the chest; protraction/elevation are mirrored per side.
    desired[P + 'RightShoulder'] = q_spine @ delta(
        params['rs_protract'], 0.0, params['rs_elevate']) @ idle_q[P + 'RightShoulder']
    desired[P + 'LeftShoulder'] = q_spine @ delta(
        -params['ls_protract'], 0.0, -params['ls_elevate']) @ idle_q[P + 'LeftShoulder']

    # The head is aimed in world space so it keeps tracking the target while
    # the body twists underneath it.
    for name, yaw, pitch in (('Neck', params['neck_yaw'], params['neck_pitch']),
                             ('Head', params['head_yaw'], params['head_pitch'])):
        desired[P + name] = delta(yaw, pitch) @ idle_q[P + name]

    offsets = {P + 'Hips': Vector((params['hips_dx'], params['hips_dy'], params['hips_dz']))}
    apply_world_pose(rig, order, desired, offsets)

    # Legs: solve to the planted ankles read from the idle stance.
    for side in SIDES:
        hip = rig.matrix_world @ rig.pose.bones[P + side + 'UpLeg'].head
        joint, reached, clamp = solve_two_bone(
            hip, ankle[side], rig.data.bones[P + side + 'UpLeg'].length,
            rig.data.bones[P + side + 'Leg'].length, knee_pole[side])
        if abs(clamp) > 0.002:
            print('### LEGCLAMP %s frame %.1f by %.4f' % (side, params['frame'], clamp))
        desired[P + side + 'UpLeg'] = dir_quat(idle_q[P + side + 'UpLeg'],
                                               rest_dir[P + side + 'UpLeg'], joint - hip)
        desired[P + side + 'Leg'] = dir_quat(idle_q[P + side + 'Leg'],
                                             rest_dir[P + side + 'Leg'], reached - joint)
        desired[P + side + 'Foot'] = idle_q[P + side + 'Foot']

    # Arms: solve to the authored wrist targets, elbow bending toward the pole.
    # The wrist sits on an arc of fixed radius around the posed shoulder, so
    # the elbow keeps a natural bend instead of collapsing mid-swing.
    for side, wdir, radius, pole in (
            ('Right', params['rw_dir'], params['rw_r'], params['rpole']),
            ('Left', params['lw_dir'], params['lw_r'], params['lpole'])):
        shoulder = rig.matrix_world @ rig.pose.bones[P + side + 'Arm'].head
        target = shoulder + Vector(wdir).normalized() * radius
        pole_point = shoulder + Vector(pole).normalized() * 0.25
        elbow, reached, clamp = solve_two_bone(
            shoulder, target, rig.data.bones[P + side + 'Arm'].length,
            rig.data.bones[P + side + 'ForeArm'].length, pole_point)
        if abs(clamp) > 0.002:
            print('### ARMCLAMP %s frame %.1f by %.4f' % (side, params['frame'], clamp))
        desired[P + side + 'Arm'] = dir_quat(idle_q[P + side + 'Arm'],
                                             rest_dir[P + side + 'Arm'], elbow - shoulder)
        forearm_dir = (reached - elbow).normalized()
        desired[P + side + 'ForeArm'] = dir_quat(idle_q[P + side + 'ForeArm'],
                                                 rest_dir[P + side + 'ForeArm'], forearm_dir)
        desired[P + side + 'Hand'] = dir_quat(idle_q[P + side + 'Hand'],
                                              rest_dir[P + side + 'Hand'],
                                              forearm_dir, roll=8.0)

    values = apply_world_pose(rig, order, desired, offsets)

    # Claw curl: fold the fingers relative to the freshly-posed hand.
    curl = params['curl']
    for side, sign in (('Right', RIGHT_CURL_SIGN), ('Left', LEFT_CURL_SIGN)):
        hand_delta = desired[P + side + 'Hand'] @ idle_q[P + side + 'Hand'].inverted()
        axis = curl_axis(idle_head, side) * sign
        for finger in FINGERS:
            for joint in (1, 2, 3):
                bone = P + side + 'Hand%s%d' % (finger, joint)
                angle = math.radians(52.0 * curl * joint)
                desired[bone] = hand_delta @ Quaternion(axis, angle) @ idle_q[bone]
        # Thumb folds across the palm with about half the curl.
        for joint in (1, 2):
            bone = P + side + 'HandThumb%d' % joint
            desired[bone] = (hand_delta @
                             Quaternion(axis, math.radians(26.0 * curl * joint)) @
                             idle_q[bone])
    values.update(apply_world_pose(rig, order, desired, offsets))
    return values


# --------------------------------------------------------------------- bake

def build_samples(rig):
    idle_q, idle_head, rest_dir = capture_idle(rig)
    order = hierarchy_order(rig)
    ankle = {side: idle_head[P + side + 'Foot'] for side in SIDES}
    knee_pole = {side: idle_head[P + side + 'Leg'] for side in SIDES}
    samples = []
    for frame in range(1, FRAMES + 1):
        params = sample_params(frame)
        params['frame'] = float(frame)
        samples.append(pose_frame(rig, order, idle_q, idle_head, rest_dir,
                                  ankle, knee_pole, params))
    return samples


def bake_action(rig, samples):
    rig.animation_data_create()
    rig.animation_data.action = None
    for track in list(rig.animation_data.nla_tracks):
        if track.name == CLIP:
            rig.animation_data.nla_tracks.remove(track)
    for action in list(bpy.data.actions):
        if action.name == ACTION_PREFIX + CLIP:
            action.use_fake_user = False
            if action.users == 0:
                bpy.data.actions.remove(action)

    action = bpy.data.actions.new(ACTION_PREFIX + CLIP)
    action.use_fake_user = True
    action.use_frame_range = True
    action.frame_start, action.frame_end = 1, FRAMES
    rig.animation_data.action = action
    previous = {}
    for frame, bones in enumerate(samples, 1):
        for name, (location, rotation) in bones.items():
            pb = rig.pose.bones[name]
            if name in previous:
                rotation.make_compatible(previous[name])
            previous[name] = rotation.copy()
            pb.location, pb.rotation_quaternion = location, rotation
            pb.keyframe_insert('location', frame=frame, group=name)
            pb.keyframe_insert('rotation_quaternion', frame=frame, group=name)
    slot = rig.animation_data.action_slot
    for layer in action.layers:
        for strip in layer.strips:
            bag = strip.channelbag(slot)
            if bag:
                for curve in bag.fcurves:
                    for key in curve.keyframe_points:
                        key.interpolation = 'LINEAR'
    track = rig.animation_data.nla_tracks.new()
    track.name = CLIP
    strip = track.strips.new(CLIP, 1, action)
    strip.action_slot = slot
    strip.extrapolation = 'NOTHING'
    strip.blend_type = 'REPLACE'
    track.mute = True
    rig.animation_data.action = None
    print('### BAKED', CLIP, len(samples), 'frames')


def diagnose(rig, samples):
    """Foot drift and hand travel: the two things that break readability."""
    print('### DIAG frames %d, contact %.1f' % (FRAMES, CONTACT_FRAME))
    for frame in (1, 8, 9, 10, 11, 12, 13, 15, 21, 26, 28):
        track = next(t for t in rig.animation_data.nla_tracks if t.name == CLIP)
        for other in rig.animation_data.nla_tracks:
            other.mute = other.name != CLIP
        bpy.context.scene.frame_set(frame)
        update()
        def pos(name):
            v = rig.matrix_world @ rig.pose.bones[P + name].head
            return '(%.3f %.3f %.3f)' % (v.x, v.y, v.z)
        print('### F%02d hips%s Rhand%s Lhand%s Rfoot%s Lfoot%s head%s' % (
            frame, pos('Hips'), pos('RightHand'), pos('LeftHand'),
            pos('RightFoot'), pos('LeftFoot'), pos('Head')))


# ------------------------------------------------------------------- export

def export(rig):
    scene = bpy.context.scene
    rig.animation_data.action = None
    for track in rig.animation_data.nla_tracks:
        track.mute = False
    for obj in scene.objects:
        obj.select_set(False)
    rig.select_set(True)
    for obj in rig.children_recursive:
        if obj.type == 'MESH':
            obj.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(
        filepath=MODEL_GLB, export_format='GLB', use_selection=True,
        use_active_scene=True, export_animations=True,
        export_animation_mode='NLA_TRACKS', export_frame_range=False,
        export_force_sampling=True, export_anim_slide_to_zero=True,
        export_cameras=False, export_lights=False, export_yup=True,
        export_image_quality=90)
    print('### EXPORTED', MODEL_GLB, os.path.getsize(MODEL_GLB))
    for track in rig.animation_data.nla_tracks:
        track.mute = track.name != 'idle'
    bpy.ops.wm.save_mainfile()
    print('### SAVED', BLEND_PATH)


def main():
    do_export = cli()
    if os.path.normcase(os.path.abspath(bpy.data.filepath)) != \
            os.path.normcase(os.path.abspath(BLEND_PATH)):
        bpy.ops.wm.open_mainfile(filepath=BLEND_PATH)
    bpy.context.scene.render.fps = FPS
    rig = next(o for o in bpy.context.scene.objects
               if o.type == 'ARMATURE' and P + 'Hips' in o.pose.bones)
    print('### RIG', rig.name)
    samples = build_samples(rig)
    bake_action(rig, samples)
    diagnose(rig, samples)
    if do_export:
        export(rig)


if __name__ == '__main__':
    main()
