# Shared helpers for Pond's Blender build scripts (Blender 4.3, run headless).
# Lofted tubes with per-part UVs and bone weights, painted pictures from numpy, glb export, and the winding checks
# the user asked for (no inside-out faces: every face must point away from its part's axis or middle).
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def clear():
	bpy.ops.wm.read_factory_settings(use_empty=True)


def image_from_array(name, arr, path):
	"""arr: H x W x 4 floats 0..1 in sRGB, row 0 at the top. Saved as PNG at `path` and packed."""
	h, w = arr.shape[0], arr.shape[1]
	img = bpy.data.images.new(name, w, h, alpha=True)
	flipped = np.flipud(np.clip(arr, 0.0, 1.0)).astype(np.float32)
	img.pixels.foreach_set(flipped.ravel())
	img.filepath_raw = path
	img.file_format = "PNG"
	img.save()
	img.pack()
	return img


def material(name, img, rough=0.85, alpha=False):
	mat = bpy.data.materials.new(name)
	mat.use_nodes = True
	nt = mat.node_tree
	bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
	tex = nt.nodes.new("ShaderNodeTexImage")
	tex.image = img
	nt.links.new(tex.outputs[0], bsdf.inputs["Base Color"])
	if alpha:
		nt.links.new(tex.outputs[1], bsdf.inputs["Alpha"])
		mat.blend_method = "CLIP"
	bsdf.inputs["Roughness"].default_value = rough
	return mat


def noise2(shape, scale, seed, octaves=4):
	"""Smooth value noise, H x W, roughly 0..1."""
	rng = np.random.default_rng(seed)
	h, w = shape
	out = np.zeros(shape, np.float32)
	amp = 1.0
	total = 0.0
	for o in range(octaves):
		cells = max(2, int(scale * (2 ** o)))
		grid = rng.random((cells + 1, cells + 1)).astype(np.float32)
		ys = np.linspace(0, cells, h, endpoint=False)
		xs = np.linspace(0, cells, w, endpoint=False)
		y0 = ys.astype(int)
		x0 = xs.astype(int)
		fy = (ys - y0)[:, None]
		fx = (xs - x0)[None, :]
		fy = fy * fy * (3 - 2 * fy)
		fx = fx * fx * (3 - 2 * fx)
		a = grid[y0][:, x0]
		b = grid[y0][:, x0 + 1]
		c = grid[y0 + 1][:, x0]
		d = grid[y0 + 1][:, x0 + 1]
		out += amp * (a * (1 - fx) * (1 - fy) + b * fx * (1 - fy) + c * (1 - fx) * fy + d * fx * fy)
		total += amp
		amp *= 0.5
	return out / total


def frame_along(points, n0=None):
	"""Rotation-minimising frames (tangent, normal, binormal) along a polyline. n0: the first normal (made square to
	the first tangent), so a part's picture can be laid round it the way the painter expects."""
	pts = [Vector(p) for p in points]
	tans = []
	for i in range(len(pts)):
		a = pts[max(i - 1, 0)]
		b = pts[min(i + 1, len(pts) - 1)]
		tans.append((b - a).normalized())
	up = Vector((0, 0, 1)) if abs(tans[0].z) < 0.9 else Vector((1, 0, 0))
	n = tans[0].cross(up).normalized()
	if n0 is not None:
		n = (Vector(n0) - tans[0] * Vector(n0).dot(tans[0])).normalized()
	frames = []
	for t in tans:
		n = (n - t * n.dot(t)).normalized()
		b = t.cross(n).normalized()
		frames.append((t, n, b))
	return frames


def loft(bm, uv_layer, deform, points, radii, ring=12, uv_rect=(0, 0, 1, 1), weights=None, caps=(True, True),
		squash=None, frames=None, faces_out=None, n0=None):
	"""A tube through `points` (world), radius per point (or (rx, ry) per point, ry along the binormal).
	uv_rect: (u0, v0, u1, v1) in the picture: u round the tube (from the frame's normal), v along it.
	weights: per point a dict {group index: weight}. Caps close the ends with a fan. Returns the rings of BMVerts."""
	if frames is None:
		frames = frame_along(points, n0)
	rings = []
	u0, v0, u1, v1 = uv_rect
	for i, p in enumerate(points):
		t, n, b = frames[i]
		r = radii[i]
		rx, ry = (r, r) if not isinstance(r, (tuple, list)) else r
		row = []
		for k in range(ring):
			a = 2 * math.pi * k / ring
			pos = Vector(p) + n * (math.cos(a) * rx) + b * (math.sin(a) * ry)
			v = bm.verts.new(pos)
			if weights is not None and deform is not None:
				for g, wv in weights[i].items():
					v[deform][g] = wv
			row.append(v)
		rings.append(row)
	count = len(points)
	made = []
	for i in range(count - 1):
		for k in range(ring):
			a = rings[i][k]
			b2 = rings[i][(k + 1) % ring]
			c = rings[i + 1][(k + 1) % ring]
			d = rings[i + 1][k]
			f = bm.faces.new((a, b2, c, d))  # anticlockwise seen from outside: the normal points out
			made.append((f, i))
			uvs = [(k, i), (k + 1, i), (k + 1, i + 1), (k, i + 1)]
			for loop, (kk, ii) in zip(f.loops, uvs):
				loop[uv_layer].uv = (u0 + (u1 - u0) * kk / ring, v0 + (v1 - v0) * ii / max(count - 1, 1))
	cap_faces = []
	for end, on in ((0, caps[0]), (count - 1, caps[1])):
		if not on:
			continue
		outward = -frames[0][0] if end == 0 else frames[end][0]
		c = bm.verts.new(Vector(points[end]))
		if weights is not None and deform is not None:
			for g, wv in weights[end].items():
				c[deform][g] = wv
		for k in range(ring):
			a = rings[end][k]
			b2 = rings[end][(k + 1) % ring]
			f = bm.faces.new((c, a, b2) if end == count - 1 else (c, b2, a))
			cap_faces.append((f, outward))
			for loop in f.loops:
				loop[uv_layer].uv = (u0 + (u1 - u0) * 0.5, v0 if end == 0 else v1)
	if faces_out is not None:
		faces_out.append((made, points, cap_faces))
	return rings


def tube_inside_out(parts):
	"""parts: (faces, axis points, caps). A side face is inside out if its normal points toward the axis, a cap if
	its normal points back along the tube. Returns the count."""
	bad = 0
	for faces, pts, caps in parts:
		for f, outward in caps:
			f.normal_update()
			if f.normal.dot(outward) <= 0:
				bad += 1
		P = [Vector(p) for p in pts]
		for f, i in faces:
			# out from its own segment of the axis (not the nearest: a coiled tube passes close to its other turns)
			c = f.calc_center_median()
			a, b = P[i], P[i + 1]
			ab = b - a
			t = 0.0 if ab.length_squared < 1e-12 else (c - a).dot(ab) / ab.length_squared
			out = c - (a + ab * t)
			if out.length < 1e-9:
				continue
			f.normal_update()
			if f.normal.dot(out) <= 0:
				bad += 1
	return bad


def export_glb(path, objects=None, animations=False):
	bpy.ops.object.select_all(action="DESELECT")
	if objects:
		for o in objects:
			o.select_set(True)
	bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=bool(objects),
		export_apply=False, export_animations=animations, export_yup=True, export_image_format="AUTO")
