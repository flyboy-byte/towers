"""The game's joints laid over MakeHuman's body: the pose garments are cut in, and who follows which joint."""
import json

import numpy as np

import human

SCALE = 0.96          # brings MakeHuman's hip to the game's 0.94

BONES = ["pelvis", "spine", "chest", "neck", "head",
         "shoulder_r", "upperarm_r", "forearm_r", "hand_r",
         "shoulder_l", "upperarm_l", "forearm_l", "hand_l",
         "thigh_r", "shin_r", "foot_r", "thigh_l", "shin_l", "foot_l",
         "weapon", "shield", "held"]             # what he carries: only the men drawn far off have these on the same mesh
B = {n: i for i, n in enumerate(BONES)}


def _belongs(name):
    """MakeHuman's 163 bones onto ours, as (ours, share) pairs"""
    side = "_l" if name.endswith(".L") else "_r"
    n = name.split(".")[0]
    if n in ("root", "pelvis", "spine05"):
        return [("pelvis", 1.0)]
    if n == "spine04":
        return [("pelvis", 0.4), ("spine", 0.6)]
    if n == "spine03":
        return [("spine", 0.7), ("chest", 0.3)]
    if n in ("spine02", "spine01", "breast"):
        return [("chest", 1.0)]
    if n == "clavicle":
        return [("chest", 0.85), ("shoulder" + side, 0.15)]
    if n == "shoulder01":
        return [("chest", 0.35), ("shoulder" + side, 0.65)]
    if n in ("upperarm01", "upperarm02"):
        return [("upperarm" + side, 1.0)]
    if n in ("lowerarm01", "lowerarm02"):
        return [("forearm" + side, 1.0)]
    if n == "wrist" or n.startswith(("metacarpal", "finger")):
        return [("hand" + side, 1.0)]
    if n in ("upperleg01", "upperleg02"):
        return [("thigh" + side, 1.0)]
    if n in ("lowerleg01", "lowerleg02"):
        return [("shin" + side, 1.0)]
    if n == "foot" or n.startswith("toe"):
        return [("foot" + side, 1.0)]
    if n in ("neck01", "neck02", "neck03"):
        return [("neck", 1.0)]
    return [("head", 1.0)]


_rig = json.load(open(human.DATA + "/rigs/standard/rig.default.json"))
_raw = json.load(open(human.DATA + "/rigs/standard/weights.default.json"))["weights"]


def mh_weights(bone):
    w = np.zeros(len(human.V0))
    for i, x in _raw.get(bone, []):
        w[i] = x
    return w


def weights():
    """vertex x our bones, rows sum to one"""
    w = np.zeros((len(human.V0), len(BONES)))
    for name in _raw:
        x = mh_weights(name)
        for ours, share in _belongs(name):
            w[:, B[ours]] += x * share
    s = w.sum(1)
    bare = s < 1e-6
    w[bare, B["pelvis"]] = 1
    s[bare] = 1
    return w / s[:, None]


def _place(v, end):
    if end["strategy"] == "CUBE":
        return human.joint(v, end["cube_name"].replace("joint-", ""))
    if end["strategy"] == "VERTEX":
        return v[end["vertex_index"]]
    return v[end["vertex_indices"]].mean(0)


def head_of(v, bone):
    return _place(v, _rig[bone]["head"])


def tail_of(v, bone):
    return _place(v, _rig[bone]["tail"])


def rot(axis, angle):
    axis = np.asarray(axis, float)
    axis = axis / np.linalg.norm(axis)
    k = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
    return np.eye(3) + np.sin(angle) * k + (1 - np.cos(angle)) * k @ k


def between(a, b):
    """shortest turn taking direction a to direction b"""
    a = a / np.linalg.norm(a)
    b = b / np.linalg.norm(b)
    ax = np.cross(a, b)
    s = np.linalg.norm(ax)
    if s < 1e-9:
        return np.eye(3)
    return rot(ax / s, np.arctan2(s, a @ b))


def _children():
    kids = {}
    for n, b in _rig.items():
        kids.setdefault(b["parent"], []).append(n)
    return kids


KIDS = _children()


def family(bone):
    out = [bone]
    for k in KIDS.get(bone, []):
        out += family(k)
    return out


def turn(v, bone, r, about=None):
    """rotate a MakeHuman bone and everything hanging from it, with its own soft weights"""
    at = head_of(v, bone) if about is None else about
    w = sum(mh_weights(b) for b in family(bone))
    w = np.clip(w, 0, 1)[:, None]
    # joint cubes carry no weights: move a cube with the bone it belongs to
    for b in family(bone):
        for end in ("head", "tail"):
            e = _rig[b][end]
            if b == bone and end == "head":
                continue
            ids = []
            if e["strategy"] == "CUBE":
                ids = sorted({i for f, g in zip(human.FACES, human.FGROUP) if g == e["cube_name"] for i in f})
            w[ids] = 1.0
    moved = (v - at) @ r.T + at
    return v * (1 - w) + moved * w


def fist(v, side, close=1.0):
    """curl the fingers round a shaft about 32 mm thick"""
    s = "." + side
    k = head_of(v, "finger3-1" + s)
    wrist = head_of(v, "wrist" + s)
    along = k - wrist
    along /= np.linalg.norm(along)
    across = head_of(v, "finger2-1" + s) - head_of(v, "finger5-1" + s)
    across -= along * (across @ along)
    across /= np.linalg.norm(across)
    # turning about "across" by this sign brings the finger tips to the palm
    tip = tail_of(v, "finger3-3" + s) - k
    palm = np.cross(along, across)
    if tip @ palm < 0:
        palm = -palm
    sign = 1.0 if np.cross(across, along) @ palm > 0 else -1.0
    for f in "2345":
        for joint, bend in (("1", 1.25), ("2", 1.45), ("3", 0.85)):
            bone = "finger%s-%s%s" % (f, joint, s)
            v = turn(v, bone, rot(across, sign * bend * close))
    # the thumb closes over the first two fingers
    b = "finger1-1" + s
    v = turn(v, b, rot(along, 0.0))
    t0 = head_of(v, "finger1-2" + s)
    t1 = tail_of(v, "finger1-3" + s)
    goal = head_of(v, "finger2-2" + s) * 0.55 + head_of(v, "finger3-2" + s) * 0.45 + palm * 0.012
    v = turn(v, "finger1-2" + s, between(t1 - t0, goal - t0))
    v = turn(v, "finger1-3" + s, rot(np.cross(t1 - t0, palm), 0.35 * close))
    return v


def straight(v):
    """arms straight, 42 degrees down and in the plane of the body, the way a coat is cut"""
    for side, sgn in (("L", 1.0), ("R", -1.0)):
        s = "." + side
        sh = head_of(v, "upperarm01" + s)
        el = head_of(v, "lowerarm01" + s)
        want = np.array([sgn * np.cos(np.radians(42)), -np.sin(np.radians(42)), 0.0])
        v = turn(v, "upperarm01" + s, between(el - sh, want))
        el = head_of(v, "lowerarm01" + s)
        wr = head_of(v, "wrist" + s)
        v = turn(v, "lowerarm01" + s, between(wr - el, want))
        el = head_of(v, "lowerarm01" + s)
        wr = head_of(v, "wrist" + s)
    return v


def man(fists=True, details=None, **how):
    v = human.shaped(details, **how) * SCALE
    v = straight(v)
    if fists:
        v = fist(v, "L")
        v = fist(v, "R")
    return v


def bind(v):
    """origin and axes of every joint in the cutting pose. Axes are the game's: a hanging limb runs down -Y."""
    out = {}
    j = lambda n: human.joint(v, n)
    eye = np.eye(3)
    out["pelvis"] = (np.array([0, 0.94, 0.0]), eye)
    out["spine"] = (np.array([0, 0.94, 0.0]), eye)
    out["chest"] = (np.array([0, 0.94, 0.0]), eye)
    h = j("head")
    out["neck"] = (h, eye)
    out["head"] = (h, eye)

    def limb(a, b, hinge):
        y = a - b
        y /= np.linalg.norm(y)
        x = hinge - y * (hinge @ y)
        x /= np.linalg.norm(x)
        return np.stack([x, y, np.cross(x, y)], 1)

    for s, side in (("l", "_l"), ("r", "_r")):
        S = "." + s.upper()
        sh, el, wr = head_of(v, "upperarm01" + S), head_of(v, "lowerarm01" + S), head_of(v, "wrist" + S)
        # with the arm hung down the elbow folds the hand forward: hinge along x, and forward is +Z here too
        up = limb(sh, el, np.cross(np.array([0, 0, 1.0]), el - sh))
        out["shoulder" + side] = (sh, up)
        out["upperarm" + side] = (sh, up)
        out["forearm" + side] = (el, limb(el, wr, up[:, 0]))
        out["hand" + side] = (wr, limb(el, wr, up[:, 0]))
        hip, kn, an = j(s + "-upper-leg"), j(s + "-knee"), j(s + "-ankle")
        out["thigh" + side] = (hip, limb(hip, kn, np.array([1.0, 0, 0])))
        out["shin" + side] = (kn, limb(kn, an, np.array([1.0, 0, 0])))
        out["foot" + side] = (an, eye)
    for n in ("weapon", "shield", "held"):
        out[n] = (np.zeros(3), eye)
    return out


if __name__ == "__main__":
    v = man()
    for k, (o, r) in bind(v).items():
        print("%-12s %s  down %s  hinge %s" % (k, np.round(o, 3), np.round(-r[:, 1], 2), np.round(r[:, 0], 2)))
    w = weights()
    print(w.shape, w.max(0).round(2))
