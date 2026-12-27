# Renders a .glb from the front, back, one side and above (Workbench, textured) into one picture, to look a model
# over before it ships (the user's rule: four sides for every model).
#   blender -b --factory-startup --python tools/look_model.py -- <model.glb> <out.png> [action name to pose at frame]
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
src, out = os.path.abspath(args[0]), os.path.abspath(args[1])
action = args[2] if len(args) > 2 else ""
frame = int(args[3]) if len(args) > 3 else 1

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
scene = bpy.context.scene
if action:
	for ob in scene.objects:
		if ob.type == "ARMATURE":
			act = next((a for a in bpy.data.actions if a.name == action or a.name.startswith(action)), None)
			print("LOOK actions", [a.name for a in bpy.data.actions], "->", act)
			if ob.animation_data is None:
				ob.animation_data_create()
			if act:
				ob.animation_data.action = act
	scene.frame_set(frame)
meshes = [o for o in scene.objects if o.type == "MESH" and o.visible_get() and not o.name.startswith("Icosphere")]
lo = Vector((1e9, 1e9, 1e9))
hi = -lo
deps = bpy.context.evaluated_depsgraph_get()
for o in meshes:
	ev = o.evaluated_get(deps)
	for c in ev.bound_box:
		w = ev.matrix_world @ Vector(c)
		lo = Vector((min(lo.x, w.x), min(lo.y, w.y), min(lo.z, w.z)))
		hi = Vector((max(hi.x, w.x), max(hi.y, w.y), max(hi.z, w.z)))
mid = (lo + hi) / 2
size = max((hi - lo).x, (hi - lo).y, (hi - lo).z)
print("LOOK bounds", lo, hi)
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "STUDIO"
scene.display.shading.color_type = "TEXTURE"
scene.display.shading.show_backface_culling = True
scene.render.resolution_x = 400
scene.render.resolution_y = 400
scene.render.film_transparent = False
scene.world = bpy.data.worlds.new("w")
cam_data = bpy.data.cameras.new("c")
cam_data.type = "ORTHO"
cam_data.ortho_scale = size * 1.15
cam = bpy.data.objects.new("c", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam
views = {"front": Vector((0, 1, 0)), "back": Vector((0, -1, 0)), "side": Vector((1, 0, 0)), "top": Vector((0, 0.001, 1))}
# Blender +Y is the game's -Z: "front" here looks at a model whose nose is -Z in the game (+Y here)
tiles = []
for name, d in views.items():
	cam.location = mid + d * size * 3
	direction = mid - cam.location
	cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
	path = out.replace(".png", "_%s.png" % name)
	scene.render.filepath = path
	bpy.ops.render.render(write_still=True)
	img = bpy.data.images.load(path)
	px = np.array(img.pixels[:]).reshape(img.size[1], img.size[0], 4)
	tiles.append(px)
strip = np.concatenate(tiles, axis=1)
img = bpy.data.images.new("strip", strip.shape[1], strip.shape[0], alpha=True)
img.pixels.foreach_set(strip.ravel().astype(np.float32))
img.filepath_raw = out
img.file_format = "PNG"
img.save()
print("LOOK", out)
