# A great pond snail (Lymnaea stagnalis): a tall pointed right-handed shell (Raup's coiling, the whorls growing
# fast and stepping down steeply), a soft grey-olive foot and head with two flat triangular feelers. About 4.5 cm
# long. Colour in one painted picture. Nose toward the game's -Z (Blender +Y), up +Y in the game.
#
#   "/c/Program Files/Blender Foundation/Blender 4.3/blender.exe" -b --factory-startup --python tools/build_snail.py
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import blender_lib as L  # noqa: E402


def paint(size=256):
	out = np.ones((size, size, 4), np.float32)
	h = size
	w = size // 2
	v = np.linspace(0, 1, h)[:, None] * np.ones((1, w))
	n = L.noise2((h, w), 10, 3)
	# the shell (left half): horn brown, darker toward the apex, fine growth lines across the tube, a pale lip
	lines = 0.5 + 0.5 * np.sin(v * 260.0 + n * 6.0)
	shell = np.array([0.56, 0.42, 0.24]) * (0.8 + 0.25 * n)[..., None]
	shell = shell * (1.0 - 0.18 * lines)[..., None]
	shell = shell * (0.7 + 0.3 * v)[..., None]
	lip = v > 0.97
	shell[lip] = np.array([0.72, 0.62, 0.45])
	out[:, :w, :3] = shell
	# the body (right half): grey olive with pale flecks
	nb = L.noise2((h, w), 30, 4, 3)
	body = np.array([0.36, 0.34, 0.26]) * (0.75 + 0.4 * nb)[..., None]
	rng = np.random.default_rng(2)
	for _ in range(300):
		x, y = rng.integers(0, w), rng.integers(0, h)
		body[y:y + 2, x:x + 2] = np.array([0.62, 0.6, 0.5])
	out[:, w:, :3] = body
	return out


def main():
	L.clear()
	img = L.image_from_array("snail_paint", paint(), os.path.join(L.ROOT, "art", "creatures", "snail_paint.png"))
	mat = L.material("snail", img, 0.4)
	mesh = bpy.data.meshes.new("snail")
	obj = bpy.data.objects.new("snail", mesh)
	bpy.context.scene.collection.objects.link(obj)
	mesh.materials.append(mat)
	bm = bmesh.new()
	uv = bm.loops.layers.uv.new("UVMap")
	parts = []

	# --- the shell, built about its own coiling axis (local -Z down from the apex), then laid on the back
	whorls = 4.6
	T = whorls * 2 * math.pi
	W = 2.3                      # how much a whorl widens in one turn
	k = math.log(W) / (2 * math.pi)
	R_end = 0.0105
	r0 = R_end / math.exp(k * T)
	step_down = 1.5              # how far each whorl drops, in its own radius (a high spire)
	steps = 90
	pts = []
	radii = []
	for i in range(steps + 1):
		t = T * i / steps
		R = r0 * math.exp(k * t)
		pts.append(Vector((R * math.cos(t), R * math.sin(t), -step_down * R)))
		radii.append(0.88 * R)  # under the coil's own bend (about 1.3 R), so the tube never folds through itself
	lay = Matrix.Translation((0.0, -0.014, 0.027)) @ Matrix.Rotation(math.radians(45), 4, "X") @ Matrix.Rotation(math.radians(-20), 4, "Z")
	pts = [lay @ p for p in pts]
	L.loft(bm, uv, None, pts, radii, ring=14, uv_rect=(0.0, 0.0, 0.5, 1.0), faces_out=parts)

	# --- the foot and head: a long soft slug flattened below, its front a head with two flat feelers
	fp = []
	fr = []
	n = 16
	for i in range(n + 1):
		s = i / n
		y = -0.024 + 0.05 * s
		width = 0.0095 * math.sin(math.pi * min(1.0, 0.1 + 0.95 * s)) ** 0.6 + 0.0012
		high = 0.0055 * math.sin(math.pi * min(1.0, 0.1 + 0.95 * s)) ** 0.6 + 0.001
		fp.append(Vector((0.0, y, high * 0.9)))
		fr.append((width, high))
	L.loft(bm, uv, None, fp, fr, ring=12, uv_rect=(0.5, 0.0, 1.0, 1.0), faces_out=parts)
	for side in (-1, 1):
		root = Vector((side * 0.004, 0.022, 0.007))
		tip = root + Vector((side * 0.009, 0.010, 0.004))
		tp = [root + (tip - root) * (j / 5) for j in range(6)]
		tr = [(0.0022 * (1 - j / 5) + 0.0002, 0.0006) for j in range(6)]
		L.loft(bm, uv, None, tp, tr, ring=6, uv_rect=(0.55, 0.9, 0.95, 1.0), faces_out=parts)

	bm.normal_update()
	bad = L.tube_inside_out(parts)
	print("SNAIL per part", [L.tube_inside_out([p]) for p in parts])
	print("SNAIL faces", len(bm.faces), "inside-out", bad)
	if bad:
		raise SystemExit("inside-out faces in the snail")
	bm.to_mesh(mesh)
	bm.free()
	for p in mesh.polygons:
		p.use_smooth = True
	bpy.ops.wm.save_as_mainfile(filepath=os.path.join(L.ROOT, "art", "blender", "snail.blend"))
	L.export_glb(os.path.join(L.ROOT, "models", "snail.glb"), [obj])
	print("SNAIL done")


main()
