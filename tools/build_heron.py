# A grey heron (Ardea cinerea), standing about 0.9 m tall: a long body with its wings folded along it, an S-necked
# neck, a small head with a black stripe and crest plume, a dagger bill, long legs and four toes. Rigged (root, body,
# three neck bones, head, and two legs of thigh, shin and foot) and animated here in Blender (the user's rule):
#   idle   - 4 s loop: breathing, the neck swaying, the head turning to look about
#   walk   - 2 s loop: a slow stalking wade, the head bobbing with each step
#   strike - 1.25 s: the neck drawn back, the stab down and forward into the water, back up
# Colour in one painted picture. Nose toward the game's -Z (Blender +Y).
#
#   "/c/Program Files/Blender Foundation/Blender 4.3/blender.exe" -b --factory-startup --python tools/build_heron.py
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import blender_lib as L  # noqa: E402

FPS = 24
X = (1.0, 0.0, 0.0)

# atlas rectangles (u0, v0, u1, v1)
R_BODY = (0.0, 0.0, 0.5, 0.5)
R_NECK = (0.5, 0.0, 0.75, 0.5)
R_HEAD = (0.75, 0.0, 1.0, 0.25)
R_BILL = (0.75, 0.25, 0.875, 0.5)
R_LEG = (0.875, 0.25, 1.0, 0.5)
R_CREST = (0.0, 0.5, 0.25, 0.75)


def catmull(ctrl, n):
	P = [Vector(c) for c in ctrl]
	P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
	out = []
	segs = len(ctrl) - 1
	for i in range(n + 1):
		s = i / n * segs
		k = min(int(s), segs - 1)
		t = s - k
		p0, p1, p2, p3 = P[k], P[k + 1], P[k + 2], P[k + 3]
		out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
	return out


def paint(size=512):
	"""Painted in UV space (row = v * size), flipped to a picture at the end."""
	img = np.ones((size, size, 4), np.float32)
	noise = L.noise2((size, size), 30, 7, 3)
	grey = np.array([0.62, 0.64, 0.68])
	slate = np.array([0.40, 0.43, 0.50])
	black = np.array([0.08, 0.08, 0.1])
	white = np.array([0.90, 0.90, 0.88])
	yellow = np.array([0.86, 0.66, 0.22])
	legc = np.array([0.55, 0.44, 0.26])

	def rect(r):
		u0, v0, u1, v1 = r
		return slice(int(v0 * size), int(v1 * size)), slice(int(u0 * size), int(u1 * size))

	def uv_grid(r):
		ys, xs = rect(r)
		h = ys.stop - ys.start
		w = xs.stop - xs.start
		v = (np.arange(h)[:, None] + 0.5) / h * np.ones((1, w))
		u = (np.arange(w)[None, :] + 0.5) / w * np.ones((h, 1))
		return ys, xs, u, v

	# body: u 0 right side, .25 belly, .5 left side, .75 back; v tail (0) to breast (1)
	ys, xs, u, v = uv_grid(R_BODY)
	col = np.zeros(u.shape + (3,)) + grey
	side = np.minimum(np.abs(u - 0.0), np.minimum(np.abs(u - 1.0), np.abs(u - 0.5)))
	wing = (side < 0.17) & (v < 0.85)
	col[wing] = slate
	prim = (side < 0.2) & (v < 0.22)
	col[prim] = black
	belly = np.abs(u - 0.25) < 0.12
	col[belly & (v > 0.35)] = white
	# feather edges on the wing
	feather = wing & (np.sin(v * 70) > 0.85)
	col[feather] *= 0.82
	img[ys, xs, :3] = col * (0.9 + 0.2 * noise[ys, xs])[..., None]
	# neck: u .25 front; white with a black dotted streak down the front, grey at the back
	ys, xs, u, v = uv_grid(R_NECK)
	col = np.zeros(u.shape + (3,)) + white
	back = np.abs(u - 0.75) < 0.2
	col[back] = grey * 1.08
	streak = (np.abs(u - 0.25) < 0.035) & (np.sin(v * 90) > -0.2) & (v < 0.85)
	col[streak] = black
	img[ys, xs, :3] = col * (0.93 + 0.12 * noise[ys, xs])[..., None]
	# head: tube along +Y: u .25 chin, .75 crown; v back (0) to front (1). White, a black stripe over each eye to the nape
	ys, xs, u, v = uv_grid(R_HEAD)
	col = np.zeros(u.shape + (3,)) + white
	for c in (0.62, 0.88):
		stripe = (np.abs(u - c) < 0.07) & (v < 0.7)
		col[stripe] = black
	for c in (0.0, 0.5, 1.0):
		eye = (np.abs(u - c) < 0.05) & (np.abs(v - 0.72) < 0.07)
		col[eye] = yellow
		pupil = (np.abs(u - c) < 0.02) & (np.abs(v - 0.72) < 0.025)
		col[pupil] = black
	img[ys, xs, :3] = col
	ys, xs, u, v = uv_grid(R_BILL)
	img[ys, xs, :3] = yellow * (0.85 + 0.25 * v)[..., None]
	ys, xs, u, v = uv_grid(R_LEG)
	img[ys, xs, :3] = legc * (0.85 + 0.25 * noise[ys, xs])[..., None]
	ys, xs, u, v = uv_grid(R_CREST)
	img[ys, xs, :3] = black
	return np.flipud(img)


BONES = {
	# name: (head, tail, parent)
	"root": ((0, 0, 0), (0, 0.12, 0), None),
	"body": ((0, -0.06, 0.52), (0, 0.13, 0.6), "root"),
	"neck1": ((0, 0.13, 0.6), (0, 0.19, 0.71), "body"),
	"neck2": ((0, 0.19, 0.71), (0, 0.12, 0.81), "neck1"),
	"neck3": ((0, 0.12, 0.81), (0, 0.17, 0.9), "neck2"),
	"head": ((0, 0.17, 0.9), (0, 0.4, 0.91), "neck3"),
}
for s, x in (("L", 0.055), ("R", -0.055)):
	BONES["thigh." + s] = ((x, 0.0, 0.5), (x, -0.03, 0.3), "root")  # not the body: its tilt must not lift the feet
	BONES["shin." + s] = ((x, -0.03, 0.3), (x, 0.01, 0.025), "thigh." + s)
	BONES["foot." + s] = ((x, 0.01, 0.025), (x, 0.09, 0.005), "shin." + s)
NAMES = list(BONES.keys())


def main():
	L.clear()
	pic = L.image_from_array("heron_paint", paint(), os.path.join(L.ROOT, "art", "creatures", "heron_paint.png"))
	mat = L.material("heron", pic, 0.8)
	mesh = bpy.data.meshes.new("heron_mesh")
	obj = bpy.data.objects.new("heron_body_mesh", mesh)
	bpy.context.scene.collection.objects.link(obj)
	mesh.materials.append(mat)
	for n in NAMES:
		obj.vertex_groups.new(name=n)
	G = {n: i for i, n in enumerate(NAMES)}
	bm = bmesh.new()
	uv = bm.loops.layers.uv.new("UVMap")
	deform = bm.verts.layers.deform.verify()
	parts = []

	def one(name, count):
		return [{G[name]: 1.0} for _ in range(count)]

	# body: tail (back, low) to breast (front, higher), a long egg
	bp = catmull([(0, -0.27, 0.5), (0, -0.1, 0.53), (0, 0.08, 0.58), (0, 0.17, 0.62)], 14)
	br = []
	for i in range(len(bp)):
		s = i / (len(bp) - 1)
		w = 0.085 * math.sin(math.pi * (0.06 + 0.9 * s)) ** 0.7 + 0.008
		h = 0.095 * math.sin(math.pi * (0.06 + 0.9 * s)) ** 0.7 + 0.006
		br.append((w, h))
	L.loft(bm, uv, deform, bp, br, ring=16, uv_rect=R_BODY, weights=one("body", len(bp)), faces_out=parts, n0=X)

	# neck: an S from inside the breast to inside the head, weights shared out along the neck bones
	npnts = catmull([(0, 0.11, 0.58), (0, 0.19, 0.7), (0, 0.13, 0.8), (0, 0.16, 0.89), (0, 0.2, 0.915)], 20)
	nr = [0.042 - 0.02 * (i / 20) for i in range(21)]
	chain = ["neck1", "neck2", "neck3", "head"]
	nw = []
	for p in npnts:
		best = []
		for b in chain:
			h, t, _ = BONES[b]
			h, t = Vector(h), Vector(t)
			ab = t - h
			q = h + ab * max(0.0, min(1.0, (p - h).dot(ab) / ab.length_squared))
			best.append(((p - q).length, b))
		best.sort()
		d0, b0 = best[0]
		d1, b1 = best[1]
		w0 = d1 / (d0 + d1 + 1e-9)
		nw.append({G[b0]: w0, G[b1]: 1 - w0})
	L.loft(bm, uv, deform, npnts, nr, ring=12, uv_rect=R_NECK, weights=nw, faces_out=parts, n0=X)

	# head
	hp = catmull([(0, 0.15, 0.915), (0, 0.19, 0.925), (0, 0.235, 0.92), (0, 0.265, 0.912)], 8)
	hr = [(0.02 + 0.012 * math.sin(math.pi * i / 8), 0.022 + 0.012 * math.sin(math.pi * i / 8)) for i in range(9)]
	L.loft(bm, uv, deform, hp, hr, ring=12, uv_rect=R_HEAD, weights=one("head", 9), faces_out=parts, n0=X)
	# bill: a long dagger
	bp2 = [Vector((0, 0.255, 0.913)).lerp(Vector((0, 0.395, 0.9)), i / 8) for i in range(9)]
	brr = [(0.012 * (1 - i / 8) ** 0.8 + 0.0008, 0.015 * (1 - i / 8) ** 0.8 + 0.0008) for i in range(9)]
	L.loft(bm, uv, deform, bp2, brr, ring=8, uv_rect=R_BILL, weights=one("head", 9), faces_out=parts, n0=X)
	# crest: two thin black plumes from the nape
	for dx in (-0.006, 0.006):
		cp = catmull([(dx, 0.19, 0.935), (dx, 0.14, 0.94), (dx * 2, 0.09, 0.925)], 8)
		cr = [0.0045 * (1 - i / 8) + 0.0006 for i in range(9)]
		L.loft(bm, uv, deform, cp, cr, ring=6, uv_rect=R_CREST, weights=one("head", 9), faces_out=parts, n0=X)

	# legs: thigh (feathered, inside the body) shows only below; shin; toes
	for s, x in (("L", 0.055), ("R", -0.055)):
		tp = [Vector((x, 0.0, 0.5)).lerp(Vector((x, -0.03, 0.3)), i / 6) for i in range(7)]
		L.loft(bm, uv, deform, tp, [0.022 - 0.01 * i / 6 for i in range(7)], ring=8, uv_rect=R_BODY,
			weights=one("thigh." + s, 7), faces_out=parts, n0=X)
		sp = [Vector((x, -0.03, 0.3)).lerp(Vector((x, 0.01, 0.025)), i / 8) for i in range(9)]
		L.loft(bm, uv, deform, sp, [0.008 if i else 0.011 for i in range(9)], ring=8, uv_rect=R_LEG,
			weights=one("shin." + s, 9), faces_out=parts, n0=X)
		foot = Vector((x, 0.01, 0.022))
		for ang in (-35, 0, 35, 180):
			a = math.radians(ang)
			d = Vector((math.sin(a) * (1 if s == "L" else -1), math.cos(a), 0))
			ln = 0.05 if ang == 180 else 0.085
			pts = [foot + d * (ln * i / 5) + Vector((0, 0, -0.017 * i / 5)) for i in range(6)]
			L.loft(bm, uv, deform, pts, [0.005 - 0.003 * i / 5 for i in range(6)], ring=6, uv_rect=R_LEG,
				weights=one("foot." + s, 6), faces_out=parts, n0=X)

	bm.normal_update()
	bad = L.tube_inside_out(parts)
	print("HERON faces", len(bm.faces), "inside-out", bad)
	if bad:
		raise SystemExit("inside-out faces in the heron")
	bm.to_mesh(mesh)
	bm.free()
	for p in mesh.polygons:
		p.use_smooth = True

	# --- the rig
	arm_data = bpy.data.armatures.new("heron_rig")
	arm = bpy.data.objects.new("heron", arm_data)
	bpy.context.scene.collection.objects.link(arm)
	bpy.context.view_layer.objects.active = arm
	bpy.ops.object.mode_set(mode="EDIT")
	eb = {}
	for n in NAMES:
		h, t, parent = BONES[n]
		b = arm_data.edit_bones.new(n)
		b.head = h
		b.tail = t
		b.roll = 0.0
		if parent:
			b.parent = eb[parent]
			b.use_connect = False
		eb[n] = b
	bpy.ops.object.mode_set(mode="OBJECT")
	obj.parent = arm
	mod = obj.modifiers.new("rig", "ARMATURE")
	mod.object = arm

	# --- the clips, keyed in Blender
	def pose(frame, rot):
		for n in NAMES:
			pb = arm.pose.bones[n]
			pb.rotation_mode = "XYZ"
			pb.rotation_euler = Euler(rot.get(n, (0, 0, 0)))
			pb.keyframe_insert("rotation_euler", frame=frame)
			pb.location = rot.get(n + "@", (0, 0, 0))
			pb.keyframe_insert("location", frame=frame)

	def clip(name, keys, cyclic):
		act = bpy.data.actions.new(name)
		arm.animation_data_create()
		arm.animation_data.action = act
		for frame, rot in keys:
			pose(frame, rot)
		for fc in act.fcurves:
			if cyclic:
				fc.modifiers.new("CYCLES")
		track = arm.animation_data.nla_tracks.new()
		track.name = name
		track.strips.new(name, int(keys[0][0]), act)
		track.mute = True
		arm.animation_data.action = None
		return act

	r = math.radians
	idle = []
	for frame, sway, turn, breathe in ((1, 0.0, 0.0, 0.0), (25, 3.0, 25.0, 1.0), (49, 0.0, 0.0, 0.0),
			(73, -3.0, -30.0, 1.0), (97, 0.0, 0.0, 0.0)):
		idle.append((frame, {
			"body": (r(-1.5 * breathe), 0, 0),
			"neck1": (r(sway), 0, r(turn * 0.15)),
			"neck2": (r(-sway), 0, 0),
			"neck3": (0, 0, r(turn * 0.3)),
			"head": (0, 0, r(turn * 0.55)),
		}))
	clip("idle", idle, True)

	walk = []
	for frame, ph in ((1, 0.0), (13, 0.25), (25, 0.5), (37, 0.75), (49, 1.0)):
		a = math.sin(ph * 2 * math.pi)
		lift_l = max(0.0, math.sin(ph * 2 * math.pi))
		lift_r = max(0.0, -math.sin(ph * 2 * math.pi))
		walk.append((frame, {
			"body": (r(2.0 * abs(a)), 0, r(2.5 * a)),
			"thigh.L": (r(-22 * a), 0, 0), "shin.L": (r(35 * lift_l), 0, 0), "foot.L": (r(-30 * lift_l), 0, 0),
			"thigh.R": (r(22 * a), 0, 0), "shin.R": (r(35 * lift_r), 0, 0), "foot.R": (r(-30 * lift_r), 0, 0),
			"neck1": (r(6 * abs(a)), 0, 0),
			"neck3": (r(-6 * abs(a)), 0, 0),
			"head": (r(-3 * abs(a)), 0, 0),
			"root@": (0, 0, -0.012 * abs(a)),
		}))
	clip("walk", walk, True)

	# (a positive turn about X tips a bone back and up: the stab is negative)
	strike = [
		(1, {}),
		(9, {"neck1": (r(18), 0, 0), "neck2": (r(-25), 0, 0), "neck3": (r(20), 0, 0), "head": (r(-12), 0, 0),
			"body": (r(4), 0, 0)}),
		(14, {"body": (r(-28), 0, 0), "neck1": (r(-48), 0, 0), "neck2": (r(40), 0, 0), "neck3": (r(-30), 0, 0),
			"head": (r(-30), 0, 0)}),
		(20, {"body": (r(-30), 0, 0), "neck1": (r(-50), 0, 0), "neck2": (r(42), 0, 0), "neck3": (r(-32), 0, 0),
			"head": (r(-26), 0, 0)}),
		(31, {}),
	]
	clip("strike", strike, False)
	bpy.context.scene.render.fps = FPS

	bpy.ops.wm.save_as_mainfile(filepath=os.path.join(L.ROOT, "art", "blender", "heron.blend"))
	bpy.ops.object.select_all(action="DESELECT")
	arm.select_set(True)
	obj.select_set(True)
	bpy.ops.export_scene.gltf(filepath=os.path.join(L.ROOT, "models", "heron.glb"), export_format="GLB",
		use_selection=True, export_animations=True, export_animation_mode="NLA_TRACKS", export_yup=True)
	print("HERON done")


main()
