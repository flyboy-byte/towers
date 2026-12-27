"""Three scanned rocks (rubberduck's Mossy Rock pack, CC0), cut down to what a battlefield needs. Writes rocks.bin and,
for each, rockN.jpg (colour) and rockN_r.jpg (slope, and how open to the sky). usage: rocks.py MOSSY_FOLDER OUT"""
import sys

import bpy
import numpy as np
from PIL import Image

import pack

NAMES = ["Rock-Mossy-01", "Rock-Mossy-02", "Rock-Formation-Mossy"]


def shape(ob, count):
    """the rock with about this many triangles: points, normals, tangents, places on its picture"""
    bpy.context.view_layer.objects.active = ob
    m = ob.modifiers.new("few", "DECIMATE")
    m.ratio = min(1.0, count / max(sum(len(p.vertices) - 2 for p in ob.data.polygons), 1))
    m.use_collapse_triangulate = True
    got = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    me = got.to_mesh()
    me.calc_loop_triangles()
    me.calc_tangents()
    n = len(me.loops)
    at = np.empty(n, np.int32)
    me.loops.foreach_get("vertex_index", at)
    v = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", v)
    v = v.reshape(-1, 3)[at]
    nor, tan, sign = np.empty(n * 3, np.float32), np.empty(n * 3, np.float32), np.empty(n, np.float32)
    me.loops.foreach_get("normal", nor)
    me.loops.foreach_get("tangent", tan)
    me.loops.foreach_get("bitangent_sign", sign)
    uv = np.empty(n * 2, np.float32)
    me.uv_layers.active.data.foreach_get("uv", uv)
    tri = np.empty(len(me.loop_triangles) * 3, np.int32)
    me.loop_triangles.foreach_get("loops", tri)
    ob.modifiers.remove(m)
    turn = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], np.float32)       # Blender stands on z, the game on y
    v, nor, tan = v @ turn.T, nor.reshape(-1, 3) @ turn.T, tan.reshape(-1, 3) @ turn.T
    uv = uv.reshape(-1, 2) * (1, -1) + (0, 1)
    whole = np.round(np.concatenate([v, nor, tan, sign[:, None], uv], 1), 4)
    uniq, back = np.unique(whole, axis=0, return_inverse=True)
    tri = back.reshape(-1)[tri].reshape(-1, 3)
    tri = tri[(tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])]
    return uniq[:, :3], uniq[:, 3:6], uniq[:, 6:10], uniq[:, 10:], tri[:, ::-1].astype(np.int32)      # Godot winds the other way


def main(folder, out):
    rocks = []
    for i, name in enumerate(NAMES):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.fbx(filepath="%s/%s.fbx" % (folder, name))
        obs = [o for o in bpy.data.objects if o.type == "MESH"]
        for o in obs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        if len(obs) > 1:
            bpy.ops.object.join()
        ob = bpy.context.view_layer.objects.active
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        full = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        d = {}
        for how, count in (("near", 1500), ("far", 220)):
            v, n, t, uv, tri = shape(ob, count)
            if how == "near":
                lo, hi = v.min(0), v.max(0)
                mid, size = (lo + hi) / 2, (hi - lo).max()
                mid[1] = lo[1] + (hi[1] - lo[1]) * 0.30       # sunk by a third, so no gap shows on a slope
            v = (v - mid) / size                              # a metre at its longest
            d[how] = {"v": pack.neat(v, 0.0005), "n": pack.neat(n, 0.004), "t": pack.neat(t, 0.004).reshape(-1), "uv": pack.neat(uv, 0.0005), "i": tri.reshape(-1)}
            print(name, how, full, "->", len(tri), "triangles", (v.max(0) - v.min(0)).round(2))
        rocks.append(d)
        c = Image.open("%s/T_%s_Color.jpg" % (folder, name)).convert("RGB").resize((512, 512), Image.LANCZOS)
        n = np.asarray(Image.open("%s/T_%s_Normal.jpg" % (folder, name)).convert("RGB").resize((512, 512), Image.BOX)).astype(np.float32) / 255
        a = np.asarray(c).astype(np.float32) / 255
        light = np.where(a > 0.04045, ((a + 0.055) / 1.055) ** 2.4, a / 12.92)
        print("  colour", light.mean((0, 1)).round(3), "slope", n.mean((0, 1)).round(3))
        pack.picture(a, "%s/rock%d.jpg" % (out, i), 88)
        # OpenGL's green points up the picture, ours down it
        pack.picture(np.dstack([n[..., 0], 1 - n[..., 1], np.clip(n[..., 2] * 2 - 1, 0, 1)]), "%s/rock%d_r.jpg" % (out, i), 88)
    print(pack.save(out + "/rocks.bin", {"rocks": rocks}) // 1024, "KB unpacked")


main(*sys.argv[1:3])
