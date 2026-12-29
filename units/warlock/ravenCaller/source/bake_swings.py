"""Rebake the Raven Caller GLB's attack and reap tracks with Python, NumPy and SciPy.

Run this file directly. Only the existing packed animation outputs are replaced.
The rig faces +X, Y is up and +Z is the character's right. Times are seconds.
"""

import json
import struct
from pathlib import Path

import numpy as np
from numpy.linalg import norm
from scipy.interpolate import PchipInterpolator
from scipy.spatial.transform import Rotation as R
from scipy.spatial.transform import RotationSpline

MODEL = Path(__file__).resolve().parents[1] / "raven_caller.glb"
X, Y, Z = np.eye(3)
IDENTITY = R.identity()


def unit(v):
    return v / norm(v)


def turn(axis, degrees):
    return R.from_rotvec(axis * np.radians(degrees))


def align(a, b):
    a, b = unit(a), unit(b)
    return R.from_quat(np.r_[np.cross(a, b), 1 + a @ b])


def weapon_frame(shaft, edge):
    y = unit(np.array(shaft))
    z = unit(np.cross(edge, y))
    return R.from_matrix(np.stack([np.cross(y, z), y, z], axis=1))


def ease(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def solve(a, b, c, start, target, pole):
    """Two-bone IK with a pole vector controlling the knee or elbow bend."""
    u, v = rest[b] - rest[a], rest[c] - rest[b]
    axis = unit(target - start)
    length = np.clip(
        norm(target - start), abs(norm(u) - norm(v)) + 1e-5, norm(u) + norm(v) - 1e-5
    )
    along = (length**2 + u @ u - v @ v) / (2 * length)
    bend = unit(pole - axis * (pole @ axis))
    mid = along * axis + bend * np.sqrt(max(0, u @ u - along**2))
    upper = align(u, mid)
    lower = align(upper.apply(v), length * axis - mid) * upper
    return upper, lower


def swing(times, reap):
    duration = times[-1]
    # Keep contact fixed. Lead the shoulders with the pelvis and let the blade
    # finish its arc after the chest brakes. Reap is a steep, reaching cut.
    end = duration
    keys = [
        0,
        0.08,
        0.155,
        0.225,
        0.275,
        0.32,
        0.365,
        0.445,
        end - 0.21,
        end - 0.11,
        end,
    ]
    body = PchipInterpolator(
        keys,
        [
            # forward, dip, lateral shift, pelvis yaw, chest yaw, lean, bank
            [0, 0, 0, 0, 0, -5, 0],
            [-0.028, -0.033, 0.025, 13, 12, -2, -5],
            [-0.055, -0.078, 0.055, 19, 34, 3, -10],
            [-0.012, -0.084, 0.032, -2, 32, -3, -8],
            [0.063, -0.069, -0.004, -21, 5, -14, -1],
            [
                0.135 if reap else 0.092,
                -0.091,
                -0.04,
                -28,
                -32,
                -25 if reap else -18,
                9,
            ],
            [
                0.157 if reap else 0.098,
                -0.112,
                -0.057,
                -26,
                -54,
                -29 if reap else -21,
                14,
            ],
            [0.128 if reap else 0.072, -0.087, -0.05, -13, -47, -21, 12],
            [0.022, -0.045, -0.009, 5, -9, -10, 2],
            [-0.013, -0.012, 0.012, 3, 6, -3, -3],
            [0, 0, 0, 0, 0, -5, 0],
        ],
    )
    # Use a smooth spatial path with separate timing. The scythe hangs for
    # a beat at the top, cuts through contact, then rolls back to the shoulder.
    start = turn(Z, -5)
    pivot = rest["Spine01"]
    carry = start * weapon_frame([-0.8, 0.584, 0.02], [0, -1, -0.85])
    initial = pivot + start.apply(np.array([0.196, 0.818, -0.163]) - pivot)
    frames = [
        carry,
        weapon_frame([-0.48, 0.53, -0.7], [0.83, -0.27, -0.62]),
        weapon_frame(
            [-0.29, 0.83, -0.48] if reap else [-0.23, 0.27, -0.94], [1, 0.1, -0.13]
        ),
        weapon_frame(
            [0.32, 0.90, -0.34] if reap else [0.09, 0.18, -0.98], [1, 0.03, 0.26]
        ),
        weapon_frame(
            [0.94, 0.24, -0.26] if reap else [0.84, -0.02, -0.54], [0.52, -0.13, 0.84]
        ),
        weapon_frame(
            [0.88, -0.46, 0.11] if reap else [0.82, -0.22, 0.52], [-0.5, -0.44, 0.76]
        ),
        weapon_frame(
            [0.70, -0.4, 0.58] if reap else [0.55, -0.19, 0.81], [-0.82, -0.4, 0.45]
        ),
        weapon_frame([0.89, 0.38, 0.15], [-0.19, -0.9, 0.52]),
        weapon_frame([0.03, 0.79, -0.61], [0.12, -0.67, -0.8]),
        carry,
    ]
    spline = RotationSpline(np.arange(len(frames)), R.concatenate(frames))
    # Equal-distance sampling avoids a second burst of speed in the recovery.
    samples = np.linspace(0, len(frames) - 1, 451)
    axes = spline(samples)
    path = np.column_stack((axes.apply(0.58 * Y), axes.apply(0.51 * X + 0.22 * Y)))
    distance = np.r_[0.0, np.cumsum(norm(np.diff(path, axis=0), axis=1))]
    distance /= distance[-1]
    arc = PchipInterpolator(distance, samples)
    wind, impact, finish = distance[[100, 200, 300]]
    clock = PchipInterpolator(
        [
            0,
            0.02,
            0.11,
            0.165,
            0.22,
            0.27,
            0.315,
            0.36,
            0.425,
            0.48,
            end - 0.13,
            end - 0.035,
            end,
        ],
        [
            0,
            wind * 0.035,
            wind * 0.69,
            wind,
            wind + 0.014,
            impact - 0.109,
            impact,
            finish - 0.065,
            finish,
            finish + 0.038,
            0.873,
            0.989,
            1.0,
        ],
    )
    palm = PchipInterpolator(
        keys,
        [
            initial,
            [0.192, 0.858, -0.183],
            [0.121, 0.997 if reap else 0.922, -0.21],
            [0.15, 1.03 if reap else 0.924, -0.201],
            [0.224, 0.967 if reap else 0.89, -0.159],
            [0.31, 0.834, -0.067],
            [0.304, 0.715 if reap else 0.773, 0.054],
            [0.229, 0.677 if reap else 0.742, 0.142],
            [0.186, 0.753, 0.018],
            [0.174, 0.861, -0.174],
            initial,
        ],
    )
    for tick in times:
        # Feather the entry and final settle without moving the contact key.
        t = tick
        if tick < 0.05:
            t = tick * (1 - (1 - tick / 0.05) ** 2)
        elif tick > end - 0.09:
            t = tick + (end - tick) * (1 - (end - tick) / 0.09) ** 2
        dx, dy, dz, hips, yaw, lean, bank = body(t)
        shift = np.array([dx, dy, dz])
        pelvis = turn(Y, hips)
        chest = turn(Y, yaw) * turn(Z, lean) * turn(X, bank)
        pose = {}

        def bone(name, rotation, pose=pose):
            pose[name, "rotation"] = (
                bind[parent[name]].inv() * rotation * bind[name]
            ).as_quat()

        def upper(pt, shift=shift, pelvis=pelvis, chest=chest):
            return (
                rest["BoneRoot"]
                + shift
                + pelvis.apply(pivot - rest["BoneRoot"])
                + chest.apply(pt - pivot)
            )

        pose["BoneRoot", "translation"] = rest["BoneRoot"] + shift
        bone("BoneRoot", pelvis)
        bone("Spine01", pelvis.inv() * chest)
        # Hold the gaze on the victim. Head and feathers settle after the cut.
        delayed = body(max(0, t - 0.048))
        fade = ease((end - t) / 0.12)
        bone(
            "Head",
            chest.inv()
            * turn(Y, 0.27 * delayed[4] * fade)
            * turn(Z, 0.25 * (delayed[5] + 5) * fade),
        )
        mantle = (
            chest
            * turn(Y, 0.55 * (delayed[4] - yaw) * fade)
            * turn(X, (delayed[6] - bank) * fade)
        )
        pose["Mantle", "translation"] = upper(rest["Mantle"])
        pose["Mantle", "rotation"] = (mantle * bind["Mantle"]).as_quat()
        for side, sign in [("L", -1), ("R", 1)]:
            wing = "LeftWing" if side == "L" else "RightWing"
            pose[wing, "rotation"] = turn(
                Z, sign * (delayed[5] + 5) * 0.85 * fade
            ).as_quat()
            a, b, c = [side + "_" + part for part in ("Thigh", "Calf", "Foot")]
            planted = ease((t - 0.085) / 0.165) * ease((end - t - 0.035) / 0.20)
            step = (0.234 if reap else 0.141) if sign < 0 else -0.052
            height = (
                0.043 * np.sin(np.pi * planted)
                if sign < 0
                else 0.017 * np.sin(np.pi * planted)
            )
            goal = rest[c] + np.array([step * planted, height, sign * 0.062 * planted])
            hip = rest["BoneRoot"] + shift + pelvis.apply(rest[a] - rest["BoneRoot"])
            thigh, shin = solve(a, b, c, hip, goal, X + sign * 0.36 * Z)
            weight = ease(t / 0.085) * ease((end - t) / 0.088)
            foot = turn(Y, sign * planted * 14) * turn(Z, -sign * height * 128)
            bone(a, R.from_rotvec((pelvis.inv() * thigh).as_rotvec() * weight))
            bone(b, R.from_rotvec((thigh.inv() * shin).as_rotvec() * weight))
            bone(c, R.from_rotvec((shin.inv() * foot).as_rotvec() * weight))

        tool = spline(arc(clock(t)))
        spacing = tool.apply(0.204 * Y)
        front = palm(t) + shift
        reach = ease(t / 0.122) * ease((end - t) / 0.164)
        # Constrain the shaft as a rigid object against both reach limits.
        for _ in range(5):
            for side, gap in [("R", spacing), ("L", np.zeros(3))]:
                a, b, c = [
                    side + "_" + part for part in ("Upperarm", "Forearm", "Hand")
                ]
                delta = front - gap - upper(rest[a])
                radius = norm(rest[b] - rest[a]) + norm(rest[c] - rest[b]) - 0.006
                if side == "R" and reach < 0.8:
                    continue
                front -= (
                    (ease((reach - 0.8) / 0.2) if side == "R" else 1)
                    * max(0, norm(delta) - radius)
                    * unit(delta)
                )
        loose = upper(np.array([0.048, 0.672, 0.227]))
        # The off hand reaches around the shaft, outside the rib cage.
        loose += np.array([0.092, 0.028, 0.086]) * np.sin(np.pi * reach)
        for side, target, pole in [
            ("L", front, [-0.35, -1, -1.05]),
            ("R", loose + (front - spacing - loose) * reach, [-0.54, -0.95, 1.22]),
        ]:
            a, b, c = [side + "_" + part for part in ("Upperarm", "Forearm", "Hand")]
            arm, forearm = solve(a, b, c, upper(rest[a]), target, np.array(pole))
            bone(a, chest.inv() * arm)
            bone(b, arm.inv() * forearm)
        pose["Scythe", "translation"] = front
        pose["Scythe", "rotation"] = tool.as_quat()
        yield pose


def track(index):
    a = model["accessors"][index]
    view = model["bufferViews"][a["bufferView"]]
    assert a["componentType"] == 5126 and "byteStride" not in view
    width = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
    offset = data_start + view["byteOffset"] + a.get("byteOffset", 0)
    return np.ndarray((a["count"], width), dtype="<f4", buffer=raw, offset=offset)


def load_bind(i, parent_name="", position=(0, 0, 0), rotation=IDENTITY):
    node = model["nodes"][i]
    name = node["name"]
    parent[name] = parent_name
    rest[name] = position + rotation.apply(node.get("translation", [0, 0, 0]))
    bind[name] = rotation * R.from_quat(node.get("rotation", [0, 0, 0, 1]))
    for child in node.get("children", []):
        load_bind(child, name, rest[name], bind[name])


if __name__ == "__main__":
    raw = bytearray(MODEL.read_bytes())
    data_start = 28 + struct.unpack_from("<I", raw, 12)[0]
    model = json.loads(raw[20 : data_start - 8])
    parent, rest, bind = {}, {}, {}
    load_bind(model["scenes"][0]["nodes"][0])
    for clip in model["animations"]:
        if clip["name"] not in ("attack", "reap"):
            continue
        samplers = clip["samplers"]
        times = track(samplers[0]["input"])[:, 0].astype(float)
        frames = list(swing(times, clip["name"] == "reap"))
        for channel in clip["channels"]:
            target = channel["target"]
            key = model["nodes"][target["node"]]["name"], target["path"]
            sampler = samplers[channel["sampler"]]
            assert np.array_equal(track(sampler["input"])[:, 0], times)
            values = np.array([frame[key] for frame in frames])
            if key[1] == "rotation":
                for i in range(1, len(values)):
                    if values[i] @ values[i - 1] < 0:
                        values[i] *= -1
            track(sampler["output"])[:] = values
            accessor = model["accessors"][sampler["output"]]
            accessor["min"] = track(sampler["output"]).min(0).tolist()
            accessor["max"] = track(sampler["output"]).max(0).tolist()
    header = json.dumps(model, separators=(",", ":")).encode()
    header += b" " * (-len(header) % 4)
    chunks = raw[data_start - 8 :]
    MODEL.write_bytes(
        struct.pack(
            "<4s4I", b"glTF", 2, 20 + len(header) + len(chunks), len(header), 0x4E4F534A
        )
        + header
        + chunks
    )
