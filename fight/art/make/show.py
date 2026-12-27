"""Quick looks at meshes with Cycles on the CPU. Not part of the game."""
import math

import bpy
import numpy as np


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mesh(name, v, faces, uv=None, smooth=True, color=(0.6, 0.55, 0.5), rough=0.7, mat=None):
    """game axes in, Blender's out: x, y up, z forward -> x, -z, y"""
    v = np.asarray(v)
    m = bpy.data.meshes.new(name)
    m.from_pydata(np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1).tolist(), [], [list(map(int, f)) for f in faces])
    if uv is not None:
        layer = m.uv_layers.new(name="UVMap")
        layer.data.foreach_set("uv", np.asarray(uv, dtype=np.float32).ravel())
    if smooth:
        m.polygons.foreach_set("use_smooth", [True] * len(m.polygons))
    m.update()
    o = bpy.data.objects.new(name, m)
    bpy.context.scene.collection.objects.link(o)
    if mat is None:
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        b = mat.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*color, 1)
        b.inputs["Roughness"].default_value = rough
    m.materials.append(mat)
    return o


def shoot(path, target=(0, 0.95, 0), dist=5.0, yaw=0.0, pitch=0.05, size=(600, 900), fov=24, samples=24):
    """yaw 0 looks at his face"""
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = samples
    s.cycles.use_denoising = True
    s.render.resolution_x, s.render.resolution_y = size
    s.render.image_settings.file_format = "PNG"
    s.render.filepath = path
    s.view_settings.view_transform = "AgX"
    if "cam" not in bpy.data.objects:
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        s.collection.objects.link(cam)
        sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
        sun.data.energy = 3.5
        sun.data.angle = 0.02
        sun.rotation_euler = (math.radians(50), math.radians(5), math.radians(35))
        s.collection.objects.link(sun)
        w = bpy.data.worlds.new("w")
        s.world = w
        w.use_nodes = True
        w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.72, 1)
        w.node_tree.nodes["Background"].inputs[1].default_value = 0.7
    cam = bpy.data.objects["cam"]
    s.camera = cam
    cam.data.angle = math.radians(fov)
    t = np.array([target[0], -target[2], target[1]])
    at = t + dist * np.array([math.sin(yaw) * math.cos(pitch), -math.cos(yaw) * math.cos(pitch), math.sin(pitch)])
    cam.location = at
    d = t - at
    import mathutils
    cam.rotation_euler = mathutils.Vector(d).to_track_quat("-Z", "Y").to_euler()
    bpy.ops.render.render(write_still=True)
