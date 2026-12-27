# The pond diorama's ground: a square block of land 4.4 m across with the pond's basin dug into it, the block cut
# square on all four sides (the cut faces show the soil in layers), the pond reaching the front cut so its water
# and mud are seen in section there. Colour is in two painted pictures (the ground from above, the soil in
# section), not in a shader. Also writes the heights as JSON for the game (where plants, frogs and snails sit).
#
#   "/c/Program Files/Blender Foundation/Blender 4.3/blender.exe" -b --factory-startup --python tools/build_pond_ground.py
#
# Coordinates in this file are the game's (Godot): x right, y up, z toward the front. Blender's are (x, -z, y).
import json
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import blender_lib as L  # noqa: E402

HALF = 2.2            # the block is 4.4 m square
BOTTOM = -1.25        # its underside
WATER = -0.12         # the still water's surface (scripts/pond_ground.gd keeps the same number)
N = 110               # grid cells a side
CENTRE = (0.0, 0.75)  # the pond's middle (x, z)
RX = 1.55
RZ_BACK = 1.45
RZ_FRONT = 2.6        # long toward the front, so the front cut goes through deep water


def smooth(a, b, x):
	t = min(max((x - a) / (b - a), 0.0), 1.0)
	return t * t * (3 - 2 * t)


def pond_r(x, z):
	dx = (x - CENTRE[0]) / RX
	dz = (z - CENTRE[1]) / (RZ_FRONT if z > CENTRE[1] else RZ_BACK)
	a = math.atan2(dz, dx)
	wob = 1.0 + 0.07 * math.sin(3 * a + 1.0) + 0.04 * math.sin(5 * a + 2.3) + 0.025 * math.sin(9 * a + 0.4)
	return math.sqrt(dx * dx + dz * dz) * wob


def land(x, z):
	h = 0.04
	h += 0.20 * math.exp(-((x + 1.25) ** 2 + (z + 1.55) ** 2) / 0.55)
	h += 0.12 * math.exp(-((x - 1.45) ** 2 + (z + 1.2) ** 2) / 0.45)
	h += 0.07 * math.exp(-((x - 1.7) ** 2 + (z - 1.6) ** 2) / 0.35)
	h += 0.012 * math.sin(x * 4.1 + 0.7) * math.sin(z * 3.3 + 1.9)
	return h


def height(x, z):
	r = pond_r(x, z)
	deep = -0.86 + 0.12 * r * r + 0.03 * math.sin(x * 2.3 + z * 1.7)
	shelf = -0.23 + 0.02 * math.sin(x * 5.0 + z * 3.0)
	l = land(x, z)
	if r < 0.58:
		return deep
	if r < 0.76:
		return deep + (shelf - deep) * smooth(0.58, 0.76, r)
	if r < 0.9:
		return shelf
	return shelf + (l - shelf) * smooth(0.9, 1.1, r)


def paint_ground(heights, size):
	"""The ground seen from above, from the heights: mud deep down, silt, a wet shore, damp earth, grass."""
	H = size
	# heights sampled to the picture, bilinear (row 0 = back, z = -HALF)
	ys = np.linspace(0, N, H)
	i0 = np.clip(ys.astype(int), 0, N - 1)
	f = (ys - i0).astype(np.float32)
	a = heights[np.ix_(i0, i0)]
	b = heights[np.ix_(i0, i0 + 1)]
	c = heights[np.ix_(i0 + 1, i0)]
	d = heights[np.ix_(i0 + 1, i0 + 1)]
	fx = f[None, :]
	fy = f[:, None]
	hmap = a * (1 - fx) * (1 - fy) + b * fx * (1 - fy) + c * (1 - fx) * fy + d * fx * fy
	n1 = L.noise2((H, H), 6, 11)
	n2 = L.noise2((H, H), 40, 12, 3)
	n3 = L.noise2((H, H), 120, 13, 2)
	h = hmap + (n1 - 0.5) * 0.05
	deep_mud = np.array([0.16, 0.13, 0.09])
	silt = np.array([0.29, 0.24, 0.16])
	shore = np.array([0.43, 0.36, 0.25])
	earth = np.array([0.33, 0.25, 0.16])
	grass = np.array([0.30, 0.42, 0.16])
	grass2 = np.array([0.42, 0.48, 0.20])
	col = np.zeros((H, H, 3), np.float32)

	def band(a, b, x):
		t = np.clip((x - a) / (b - a), 0, 1)
		return (t * t * (3 - 2 * t))[..., None]

	col[:] = deep_mud
	col = col + (silt - deep_mud) * band(-0.62, -0.38, h)
	col = col + (shore - silt) * band(-0.2, -0.13, h)
	col = col + (earth - shore) * band(-0.08, -0.02, h)
	g = grass + (grass2 - grass) * n1[..., None]
	col = col + (g - earth) * band(0.0, 0.05, h)
	col *= (0.82 + 0.36 * n2)[..., None]
	col *= (0.9 + 0.2 * n3)[..., None]
	# pebbles along the shore
	rng = np.random.default_rng(5)
	for _ in range(900):
		px, py = rng.integers(0, H, 2)
		hh = hmap[py, px]
		if -0.3 < hh < -0.02:
			r = rng.integers(1, 4)
			tone = rng.uniform(0.38, 0.62)
			col[max(py - r, 0):py + r, max(px - r, 0):px + r] = np.array([tone, tone * 0.95, tone * 0.88])
	out = np.ones((H, H, 4), np.float32)
	out[..., :3] = col
	return out


SECTION_SKIN = 0.08     # v of the land skin band (0..0.08), then the muck band (0.08..0.16)
SECTION_TOP = 0.3       # the absolute height at v = 0.2 in the strata part
STRATA_V0 = 0.2


def strata_v(y):
	return STRATA_V0 + (1.0 - STRATA_V0) * (SECTION_TOP - y) / (SECTION_TOP - BOTTOM)


def paint_section(w, h):
	"""The soil in section: a band of turf with roots, a band of black muck (under the water), then layers by
	height: dark loam, brown clay loam, grey clay, gravel."""
	out = np.ones((h, w, 4), np.float32)
	v = np.linspace(0, 1, h)[:, None] * np.ones((1, w))
	n1 = L.noise2((h, w), 8, 21)
	n2 = L.noise2((h, w), 60, 22, 3)
	col = np.zeros((h, w, 3), np.float32)
	turf = np.array([0.20, 0.15, 0.09])
	roots = np.array([0.42, 0.34, 0.22])
	muck = np.array([0.08, 0.07, 0.05])
	loam = np.array([0.24, 0.17, 0.10])
	clay = np.array([0.42, 0.30, 0.19])
	grey = np.array([0.40, 0.38, 0.34])
	gravel = np.array([0.50, 0.46, 0.40])
	y = SECTION_TOP - (v - STRATA_V0) / (1.0 - STRATA_V0) * (SECTION_TOP - BOTTOM)
	y = y + (n1 - 0.5) * 0.12

	def band(a, b, x):
		t = np.clip((x - a) / (b - a), 0, 1)
		return (t * t * (3 - 2 * t))[..., None]

	col[:] = loam
	col = col + (clay - loam) * (1 - band(-0.35, -0.25, y))
	col = col + (grey - clay) * (1 - band(-0.78, -0.66, y))
	col = col + (gravel - grey) * (1 - band(-1.08, -1.0, y))
	col *= (0.8 + 0.4 * n2)[..., None]
	skin = v < SECTION_SKIN
	mk = (v >= SECTION_SKIN) & (v < 0.16)
	col[skin] = turf * (0.8 + 0.4 * n2[skin])[..., None]
	col[mk] = muck * (0.8 + 0.5 * n2[mk])[..., None]
	# roots in the turf band, stones in the gravel
	rng = np.random.default_rng(9)
	sh = int(SECTION_SKIN * h)
	for _ in range(260):
		x0 = rng.integers(0, w)
		ln = rng.integers(3, sh)
		for k in range(ln):
			yy = min(k, sh - 1)
			xx = (x0 + int(math.sin(k * 0.7 + x0) * 2)) % w
			col[yy, xx] = roots
	gy0 = int((STRATA_V0 + (1 - STRATA_V0) * (SECTION_TOP + 1.0) / (SECTION_TOP - BOTTOM)) * h)
	for _ in range(700):
		px = rng.integers(0, w)
		py = rng.integers(min(gy0, h - 2), h)
		r = rng.integers(1, 4)
		t = rng.uniform(0.45, 0.7)
		col[max(py - r, 0):py + r, max(px - r, 0):px + r] = np.array([t, t * 0.96, t * 0.9])
	for _ in range(120):
		px = rng.integers(0, w)
		py = rng.integers(int(0.3 * h), gy0)
		r = rng.integers(1, 3)
		t = rng.uniform(0.5, 0.65)
		col[max(py - r, 0):py + r, max(px - r, 0):px + r] = np.array([t, t * 0.95, t * 0.85])
	out[..., :3] = col
	return out


def main():
	L.clear()
	step = 2 * HALF / N
	xs = [-HALF + i * step for i in range(N + 1)]
	heights = np.zeros((N + 1, N + 1), np.float32)   # [row = z index, col = x index]
	for j, z in enumerate(xs):
		for i, x in enumerate(xs):
			heights[j, i] = height(x, z)

	models = os.path.join(L.ROOT, "models")
	os.makedirs(models, exist_ok=True)
	tex_dir = os.path.join(L.ROOT, "art", "ground")
	os.makedirs(tex_dir, exist_ok=True)
	ground_img = L.image_from_array("pond_ground", paint_ground(heights, 1024), os.path.join(tex_dir, "pond_ground.png"))
	section_img = L.image_from_array("pond_section", paint_section(512, 512), os.path.join(tex_dir, "pond_section.png"))
	m_top = L.material("ground", ground_img, 0.95)
	m_side = L.material("section", section_img, 0.95)

	mesh = bpy.data.meshes.new("pond_ground")
	obj = bpy.data.objects.new("pond_ground", mesh)
	bpy.context.scene.collection.objects.link(obj)
	mesh.materials.append(m_top)
	mesh.materials.append(m_side)
	bm = bmesh.new()
	uv = bm.loops.layers.uv.new("UVMap")

	def B(x, y, z):  # game -> Blender
		return Vector((x, -z, y))

	grid = [[bm.verts.new(B(xs[i], float(heights[j, i]), xs[j])) for i in range(N + 1)] for j in range(N + 1)]
	top_faces = []
	for j in range(N):
		for i in range(N):
			# in Blender, +x then -y (toward the game's back) winds anticlockwise seen from above: wind so up is out
			a, b, c, d = grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]
			f = bm.faces.new((a, d, c, b))
			f.material_index = 0
			for loop in f.loops:
				co = loop.vert.co
				loop[uv].uv = ((co.x + HALF) / (2 * HALF), 1.0 - (-co.y + HALF) / (2 * HALF))
			top_faces.append(f)

	# The four cut faces. Each column: the surface point, a point SKIN below it, and the bottom.
	SKIN = 0.06
	side_faces = []
	edges = [
		("front", [(xs[i], HALF) for i in range(N + 1)], (0, 1)),
		("back", [(xs[N - i], -HALF) for i in range(N + 1)], (0, -1)),
		("left", [(-HALF, xs[j]) for j in range(N + 1)], (-1, 0)),
		("right", [(HALF, xs[N - j]) for j in range(N + 1)], (1, 0)),
	]

	def h_at(x, z):
		i = round((x + HALF) / step)
		j = round((z + HALF) / step)
		return float(heights[j, i])

	for name, pts, out in edges:
		run = 0.0
		cols = []
		for k, (x, z) in enumerate(pts):
			if k:
				run += step
			y = h_at(x, z)
			cols.append((x, z, y, run))
		for k in range(len(cols) - 1):
			x0, z0, y0, r0 = cols[k]
			x1, z1, y1, r1 = cols[k + 1]
			u0, u1 = r0 / 4.4, r1 / 4.4
			wet = min(y0, y1) < WATER
			s0, s1 = (SECTION_SKIN, 0.16) if wet else (0.0, SECTION_SKIN)
			rows = [
				((y0, s0), (y1, s0), (y1 - SKIN, s1), (y0 - SKIN, s1)),
				((y0 - SKIN, strata_v(y0 - SKIN)), (y1 - SKIN, strata_v(y1 - SKIN)), (BOTTOM, strata_v(BOTTOM)), (BOTTOM, strata_v(BOTTOM))),
			]
			for quad in rows:
				vs = [bm.verts.new(B(x0, quad[0][0], z0)), bm.verts.new(B(x1, quad[1][0], z1)),
					bm.verts.new(B(x1, quad[2][0], z1)), bm.verts.new(B(x0, quad[3][0], z0))]
				f = bm.faces.new(vs)
				f.normal_update()
				want = Vector((out[0], -out[1], 0))
				if f.normal.dot(want) < 0:
					f.normal_flip()
				f.material_index = 1
				uvs = [(u0, quad[0][1]), (u1, quad[1][1]), (u1, quad[2][1]), (u0, quad[3][1])]
				for loop in f.loops:
					idx = vs.index(loop.vert)
					loop[uv].uv = (uvs[idx][0], 1.0 - uvs[idx][1])
				side_faces.append((f, want))
	# underside
	c = [bm.verts.new(B(x, BOTTOM, z)) for x, z in ((-HALF, -HALF), (HALF, -HALF), (HALF, HALF), (-HALF, HALF))]
	f = bm.faces.new(c)
	f.normal_update()
	if f.normal.z > 0:
		f.normal_flip()
	f.material_index = 1
	for loop in f.loops:
		loop[uv].uv = (0.5, 0.02)
	bm.normal_update()
	# winding check: every top face up, every cut face out, the underside down
	bad = sum(1 for f in top_faces if f.normal.z <= 0)
	bad += sum(1 for f, want in side_faces if f.normal.dot(want) <= 0)
	print("POND_GROUND faces", len(bm.faces), "inside-out", bad)
	if bad:
		raise SystemExit("inside-out faces in the ground")
	bm.to_mesh(mesh)
	bm.free()
	for p in mesh.polygons:
		p.use_smooth = True
	bpy.ops.wm.save_as_mainfile(filepath=os.path.join(L.ROOT, "art", "blender", "pond_ground.blend"))
	L.export_glb(os.path.join(models, "pond_ground.glb"), [obj])
	with open(os.path.join(models, "pond_ground_heights.json"), "w") as fh:
		json.dump({"half": HALF, "cells": N, "water": WATER, "bottom": BOTTOM,
			"centre": CENTRE, "heights": [round(float(v), 4) for v in heights.ravel()]}, fh)
	print("POND_GROUND done")


main()
