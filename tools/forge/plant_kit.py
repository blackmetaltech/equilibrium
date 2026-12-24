"""EQUILIBRIUM's plant hardware, modelled in Blender: python plant_kit.py OUTDIR   (pip install bpy). Metres, y up in the glTF, bevelled edges.
Surfaces by name: paint (the unit's colour), steel, bright (machined), dark, brass, yellow, glass, dial. Kit.part() in godot/look2/kit.gd dresses them."""
import bpy, sys, math, random
from mathutils import Vector, Matrix
OUT = sys.argv[-1]; PARTS = []; MATS = {}
def reset():
    global PARTS, MATS; bpy.ops.wm.read_factory_settings(use_empty=True); PARTS = []; MATS = {}
def fin(o, mat, bev=0.0, seg=2, smooth=True):
    if mat not in MATS: MATS[mat] = bpy.data.materials.new(mat)
    o.data.materials.clear(); o.data.materials.append(MATS[mat])
    if bev: m = o.modifiers.new('b', 'BEVEL'); m.width = bev; m.segments = seg; m.limit_method = 'ANGLE'; m.angle_limit = math.radians(40)
    PARTS.append(o); return o
def V(p): return Vector((p[0], -p[2], p[1]))   # game axes (y up) to Blender's
def cyl(a, b, r, mat, r2=None, n=24, bev=0.0, cap=True):
    a, b = V(a), V(b); d = b - a; bpy.ops.mesh.primitive_cone_add(vertices=n, radius1=r, radius2=r if r2 is None else r2, depth=d.length, end_fill_type='NGON' if cap else 'NOTHING', location=(a + b) / 2); o = bpy.context.object
    o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = d.to_track_quat('Z', 'Y'); return fin(o, mat, bev)
def box(c, s, mat, bev=.004, rot=None):
    bpy.ops.mesh.primitive_cube_add(size=1, location=V(c)); o = bpy.context.object; o.scale = (s[0], s[2], s[1])
    if rot: o.rotation_euler = (rot[0], -rot[2], rot[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True); return fin(o, mat, bev)
def ball(c, r, mat, s=(1, 1, 1), n=24): bpy.ops.mesh.primitive_uv_sphere_add(segments=n, ring_count=n // 2, radius=r, location=V(c)); o = bpy.context.object; o.scale = (s[0], s[2], s[1]); return fin(o, mat)
def tor(c, axis, R, r, mat, n=32, m=8):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=n, minor_segments=m, location=V(c)); o = bpy.context.object; o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = V(axis).to_track_quat('Z', 'Y'); return fin(o, mat)
def lathe(prof, c, axis, mat, n=32):   # prof: (radius, along)
    me = bpy.data.meshes.new('l'); vs, fs = [], []
    for r, h in prof:
        for k in range(n): a = k / n * math.tau; vs.append((r * math.cos(a), r * math.sin(a), h))
    for i in range(len(prof) - 1):
        for k in range(n): j = (k + 1) % n; fs.append((i * n + k, i * n + j, (i + 1) * n + j, (i + 1) * n + k))
    me.from_pydata(vs, [], fs); o = bpy.data.objects.new('l', me); bpy.context.collection.objects.link(o); o.location = V(c); o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = V(axis).to_track_quat('Z', 'Y'); return fin(o, mat)
def bolts(c, axis, R, n, r, L, mat='steel', off=0.0):   # studs with hexagon nuts both ends
    ax = V(axis).normalized(); u = ax.orthogonal().normalized(); w = ax.cross(u); cc = V(c); g = lambda v: (v.x, v.z, -v.y)
    for i in range(n):
        a = i / n * math.tau + off; p = cc + (u * math.cos(a) + w * math.sin(a)) * R; cyl(g(p - ax * L / 2), g(p + ax * L / 2), r * .5, mat, n=6)
        for s in (-1, 1): cyl(g(p + ax * s * L * .28), g(p + ax * s * L * .43), r, mat, n=6)
def flange(c, axis, r, mat='steel', nb=8, gap=.012):   # a raised-face pair on a pipe of radius r
    ax = Vector(axis).normalized(); cc = Vector(c); t = r * .34
    for s in (-1, 1): a = cc + ax * s * gap / 2; b = a + ax * s * t; cyl(a, b, r * 1.85, mat, bev=r * .05, n=28); cyl(b, b + ax * s * r * .7, r * 1.42, mat, r2=r * 1.04, n=24)
    cyl(cc - ax * gap / 2, cc + ax * gap / 2, r * 1.35, 'dark', n=24); bolts(c, axis, r * 1.55, nb, r * .15, t * 2.9)
def save(name, sharp=38):
    dg = bpy.context.evaluated_depsgraph_get(); bpy.ops.object.select_all(action='DESELECT')
    for o in PARTS:
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); mw = o.matrix_world.copy(); o.modifiers.clear(); o.data = me; me.transform(mw); o.matrix_world = Matrix.Identity(4)
        if mw.determinant() < 0: me.flip_normals()
        o.select_set(True)
    bpy.context.view_layer.objects.active = PARTS[0]; bpy.ops.object.join(); o = bpy.context.object; o.data.polygons.foreach_set('use_smooth', [True] * len(o.data.polygons)); o.data.set_sharp_from_angle(angle=math.radians(sharp)); o.name = name
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/{name}.glb', export_format='GLB', use_selection=True, export_yup=True); n = sum(len(p.vertices) - 2 for p in o.data.polygons); print(name, n, 'tris', [m.name for m in o.data.materials])

# flange pair on a pipe of radius 1 along +Y (scaled by the pipe's radius)
reset(); flange((0, 0, 0), (0, 1, 0), 1.0, nb=8); save('flange')
# a gate valve: pipe radius 1 along +X, stem up. Rising-stem, outside screw and yoke
reset(); cyl((-2.4, 0, 0), (2.4, 0, 0), 1.18, 'paint', n=28, bev=.06); ball((0, 0, 0), 1.75, 'paint', (.72, 1.15, 1)); lathe([(1.25, 0), (1.15, 1.3), (1.3, 1.9), (2.05, 1.95), (2.05, 2.3), (0, 2.3)], (0, 0, 0), (0, 1, 0), 'paint')
lathe([(2.05, 2.34), (2.05, 2.7), (1.35, 2.75), (.95, 3.3), (.7, 3.9), (.7, 4.2), (0, 4.2)], (0, 0, 0), (0, 1, 0), 'paint'); bolts((0, 2.35, 0), (0, 1, 0), 1.75, 8, .2, 1.1)
for s in (-1, 1): cyl((-2.4 * s, 0, 0), (-2.75 * s, 0, 0), 1.85, 'paint', bev=.05, n=28); bolts((2.62 * s, 0, 0), (1, 0, 0), 1.55, 8, .16, .9); cyl((2.75 * s, 0, 0), (3.1 * s, 0, 0), 1.85, 'steel', bev=.05, n=28); cyl((3.1 * s, 0, 0), (3.7 * s, 0, 0), 1.4, 'steel', r2=1.03)
for s in (-1, 1): box((s * .62, 5.0, 0), (.24, 2.0, .42), 'paint', .05, (0, 0, s * .07))
box((0, 6.05, 0), (1.5, .35, .7), 'paint', .06); cyl((0, 3.9, 0), (0, 8.2, 0), .2, 'bright', n=16); cyl((0, 4.15, 0), (0, 4.5, 0), .5, 'brass', n=16); cyl((0, 6.2, 0), (0, 6.75, 0), .42, 'steel', n=6)
tor((0, 6.55, 0), (0, 1, 0), 2.15, .17, 'paint', 40, 10); cyl((0, 6.4, 0), (0, 6.7, 0), .55, 'paint', n=20)
for i in range(5): a = i / 5 * math.tau; cyl((math.cos(a) * .4, 6.55, math.sin(a) * .4), (math.cos(a) * 2.1, 6.55, math.sin(a) * 2.1), .13, 'paint', n=8)
save('gate_valve')
# a diaphragm control valve: pipe radius 1 along +X
reset(); cyl((-2.2, 0, 0), (2.2, 0, 0), 1.2, 'steel', n=28, bev=.05); ball((0, .1, 0), 1.9, 'steel', (.9, 1, 1))
for s in (-1, 1): cyl((-2.2 * s, 0, 0), (-2.6 * s, 0, 0), 1.85, 'steel', bev=.05, n=28); bolts((2.6 * s, 0, 0), (1, 0, 0), 1.55, 8, .16, .9)
lathe([(1.1, 1.5), (1.1, 2.6), (1.5, 2.65), (1.5, 3.0), (.5, 3.05), (.45, 3.6), (0, 3.6)], (0, 0, 0), (0, 1, 0), 'steel'); bolts((0, 2.85, 0), (0, 1, 0), 1.3, 6, .16, .7); cyl((0, 3.4, 0), (0, 7.2, 0), .16, 'bright', n=12)
for s in (-1, 1): box((s * .85, 5.0, 0), (.26, 3.4, .5), 'paint', .05)
box((0, 6.7, 0), (2.2, .4, .9), 'paint', .06); box((.0, 5.2, .32), (.5, .9, .1), 'bright', .02)
lathe([(.9, 6.9), (1.2, 7.1), (3.4, 7.6), (3.9, 7.9), (3.95, 8.05), (3.95, 8.25)], (0, 0, 0), (0, 1, 0), 'paint', 40); lathe([(3.95, 8.3), (3.95, 8.5), (3.6, 8.75), (2.6, 9.2), (1.0, 9.45), (0, 9.5)], (0, 0, 0), (0, 1, 0), 'paint', 40); bolts((0, 8.28, 0), (0, 1, 0), 3.75, 16, .15, .8)
box((1.75, 5.4, 0), (1.1, 1.5, 1.2), 'dark', .08); cyl((2.32, 5.6, .15), (2.42, 5.6, .15), .28, 'dial', n=20); cyl((1.75, 6.15, 0), (1.75, 8.0, 0), .06, 'brass', n=8); cyl((1.75, 8.0, 0), (1.2, 9.35, 0), .06, 'brass', n=8); save('control_valve')

def motor(x0, y, L, r, mat='paint'):   # a finned TEFC frame along +X from x0, axis height y
    cyl((x0, y, 0), (x0 + L, y, 0), r * .90, mat, n=36)
    for i in range(40):
        a = i / 40 * math.tau
        if abs(math.cos(a)) < .22 and math.sin(a) < 0: continue
        c = (x0 + L / 2, y + math.sin(a) * r * .96, math.cos(a) * r * .96); box(c, (L * .94, r * .035, r * .20), mat, 0, (-a, 0, 0))
    for xx in (x0 - .02, x0 + L): lathe([(0, -.05), (r * .55, -.05), (r * .98, -.01), (r * 1.03, .05), (r * 1.03, .09), (r * .9, .1)] if xx < x0 else [(r * .9, -.05), (r * 1.03, -.04), (r * 1.03, .02), (r * .9, .06), (0, .07)], (xx, y, 0), (1, 0, 0), mat, 36)
    lathe([(r * 1.04, .06), (r * 1.06, .14), (r * 1.04, r * .62), (r * .94, r * .70), (r * .5, r * .72), (0, r * .72)], (x0 + L, y, 0), (1, 0, 0), 'dark', 36)
    for k in range(5): tor((x0 + L + r * .725, y, 0), (1, 0, 0), r * (.2 + .14 * k), r * .018, 'steel', 28, 6)
    for k in range(6): a = k / 6 * math.tau; cyl((x0 + L + r * .725, y, 0), (x0 + L + r * .725, y + math.sin(a) * r * .78, math.cos(a) * r * .78), r * .016, 'steel', n=6)
    box((x0 + L * .42, y + r * .62, r * .92), (L * .36, r * .52, r * .42), mat, r * .04); box((x0 + L * .42, y + r * .62, r * 1.15), (L * .30, r * .44, r * .05), mat, .004); cyl((x0 + L * .42, y + r * .36, r * .95), (x0 + L * .42, y - r * .9, r * 1.02), r * .055, 'dark', n=10)
    for s in (-1, 1):
        for xx in (x0 + L * .16, x0 + L * .84): box((xx, y - r * .98, s * r * .72), (L * .16, r * .16, r * .42), mat, r * .03); cyl((xx, y - r * .9, s * r * .8), (xx, y - r * .80, s * r * .8), r * .07, 'steel', n=6)
    tor((x0 + L * .5, y + r * 1.10, 0), (0, 0, 1), r * .13, r * .04, 'steel', 20, 8); box((x0 + L * .72, y + .1 * r, r * .985), (L * .18, r * .22, .006), 'bright', 0)
# an end-suction process pump with its motor on a baseplate; 1.9 m long, suction at -X (y .55), discharge up
reset(); y = .55
box((.15, .06, 0), (2.0, .12, .72), 'dark', .012); [box((.15, .135, s * .33), (2.0, .03, .06), 'dark', .004) for s in (-1, 1)]; [cyl((x, .12, s * .30), (x, .19, s * .30), .02, 'steel', n=6) for x in (-.75, -.1, .55, 1.05) for s in (-1, 1)]
lathe([(.10, -.16), (.13, -.12), (.26, -.10), (.31, -.03), (.31, .05), (.24, .10), (.12, .12), (0, .12)], (-.45, y, 0), (1, 0, 0), 'paint', 36)   # the volute
tor((-.46, y, 0), (1, 0, 0), .25, .085, 'paint', 36, 14); cyl((-.46, y + .08, .20), (-.46, y + .50, .20), .075, 'paint', n=20, r2=.06); flange((-.46, y + .53, .20), (0, 1, 0), .06); flange((-.68, y, 0), (1, 0, 0), .08); cyl((-.68, y, 0), (-.55, y, 0), .085, 'paint', n=20)
lathe([(.20, 0), (.20, .05), (.12, .09), (.10, .22), (.15, .26), (.15, .46), (.09, .50), (0, .5)], (-.33, y, 0), (1, 0, 0), 'paint', 28); bolts((-.32, y, 0), (1, 0, 0), .185, 8, .015, .07); box((-.12, .30, 0), (.10, .36, .22), 'paint', .01); box((-.46, .28, 0), (.16, .32, .30), 'paint', .01)
box((.27, y + .02, 0), (.22, .30, .26), 'yellow', .05); [box((.27, y - .10 + k * .055, .134), (.17, .018, .006), 'dark', 0) for k in range(5)]; motor(.44, y, .52, .20); box((.70, .24, 0), (.5, .16, .42), 'dark', .01); cyl((-.12, y + .13, 0), (-.12, y + .24, 0), .022, 'brass', n=12); cyl((-.12, y + .24, 0), (-.12, y + .32, 0), .034, 'glass', n=14)
save('pump')
# a barrel compressor train: grout pad, skid, split casing, bearing housings, seal pots, gearbox, coupling guards, motor, lube console; 4.9 m
reset(); y = 1.45; box((0, .09, 0), (5.0, .18, 2.1), 'concrete', .02)
for s in (-1, 1): box((0, .36, s * .86), (4.7, .36, .05), 'dark', .004); [box((0, yy, s * .80), (4.7, .035, .20), 'dark', .004) for yy in (.20, .53)]; [box((-2.2 + k * .55, .36, s * .81), (.02, .32, .16), 'dark', 0) for k in range(9)]
box((0, .56, 0), (4.7, .03, 1.75), 'dark', .003); [cyl((-2.2 + .49 * k, .55, s * .9), (-2.2 + .49 * k, .60, s * .9), .028, 'steel', n=6) for k in range(10) for s in (-1, 1)]
lathe([(.30, -.98), (.52, -.96), (.60, -.90), (.74, -.86), (.74, -.70), (.66, -.66), (.68, -.3), (.70, 0), (.68, .3), (.66, .66), (.74, .70), (.74, .86), (.60, .90), (.52, .96), (.30, .98)], (-.95, y, 0), (1, 0, 0), 'paint', 48)
for s in (-1, 1): box((-.95, y, s * .74), (1.7, .17, .22), 'paint', .01); [cyl((-1.7 + k * .1875, y - .14, s * .77), (-1.7 + k * .1875, y + .15, s * .77), .03, 'steel', n=6) for k in range(9)]; bolts((-.95 + s * .78, y, 0), (1, 0, 0), .665, 20, .026, .22)
for k in range(5): tor((-1.35 + k * .2, y, 0), (1, 0, 0), .69, .018, 'paint', 48, 6)
for x in (-2.12, .20): lathe([(.0, -.17), (.24, -.17), (.27, -.12), (.27, .12), (.24, .17), (0, .17)], (x, y, 0), (1, 0, 0), 'paint', 28); cyl((x, y + .22, 0), (x, y + .42, 0), .05, 'steel', n=14); cyl((x, y + .42, 0), (x, y + .52, 0), .085, 'dark', n=18); box((x, 1.0, 0), (.30, .84, .52), 'paint', .015); cyl((x, y - .2, .26), (x, .62, .42), .035, 'steel', n=10)
for x, h in ((-1.45, .95), (-.45, .95)): cyl((x, y + .5, 0), (x, y + h, 0), .20, 'paint', n=28); flange((x, y + h + .05, 0), (0, 1, 0), .19, nb=12); [cyl((x, y + .62, s * .19), (x, y + .62, s * .30), .02, 'steel', n=8) for s in (-1, 1)]
box((-.95, .84, 0), (1.3, .52, .95), 'dark', .02); box((.72, y - .28, 0), (.44, 1.15, .86), 'paint', .05); box((.72, y + .16, 0), (.48, .05, .94), 'paint', .008); [cyl((.72 + a, y + .14, b), (.72 + a, y + .22, b), .02, 'steel', n=6) for a in (-.2, .2) for b in (-.4, 0, .4)]; cyl((.72, y + .30, .2), (.72, y + .42, .2), .05, 'dark', n=16)
for x, L in ((.44, .20), (1.08, .26)): box((x, y, 0), (L, .42, .42), 'yellow', .07); [box((x, y - .14 + k * .07, .213), (L * .7, .02, .006), 'dark', 0) for k in range(5)]
motor(1.24, y, .92, .44); box((1.70, .77, 0), (.95, .42, .84), 'dark', .012)
box((-1.0, .80, -.92), (1.5, .42, .30), 'steel', .015); [cyl((-1.6 + k * .4, 1.02, -.92), (-1.6 + k * .4, 1.42, -.92), .075, 'steel', n=18) for k in range(3)]; [cyl((-1.5 + k * .4, 1.44, -.92), (-1.5 + k * .4 + .2, 1.44, -.92), .02, 'steel', n=8) for k in range(3)]; cyl((-.35, 1.05, -.92), (-.35, 1.32, -.92), .11, 'paint', n=20)
box((-2.28, 1.25, .78), (.10, .9, .55), 'steel', .01); box((-2.22, 1.72, .78), (.03, .5, .6), 'steel', .006); [cyl((-2.35, 1.62 - .22 * (k // 2), .64 + .26 * (k % 2)), (-2.30, 1.62 - .22 * (k // 2), .64 + .26 * (k % 2)), .085, 'steel', n=24) for k in range(4)]; [cyl((-2.362, 1.62 - .22 * (k // 2), .64 + .26 * (k % 2)), (-2.355, 1.62 - .22 * (k // 2), .64 + .26 * (k % 2)), .072, 'dial', n=24) for k in range(4)]
save('compressor')
# a standard gas cylinder (1.6 m) with its valve and guard; the pack's frame and manifold for six
reset(); lathe([(0, .02), (.09, 0), (.112, .012), (.115, .05), (.115, 1.28), (.108, 1.36), (.085, 1.43), (.05, 1.475), (.036, 1.49), (.036, 1.53), (0, 1.53)], (0, 0, 0), (0, 1, 0), 'paint', 28); tor((0, 1.50, 0), (0, 1, 0), .038, .010, 'steel', 20, 8)
box((0, 1.575, 0), (.045, .10, .045), 'brass', .006); cyl((0, 1.585, 0), (0, 1.585, .055), .016, 'brass', n=10); cyl((0, 1.62, 0), (0, 1.655, 0), .012, 'brass', n=8); cyl((0, 1.655, 0), (0, 1.675, 0), .033, 'dark', n=16); lathe([(.062, 1.49), (.066, 1.50), (.066, 1.62), (.058, 1.70), (.052, 1.70), (.060, 1.615), (.060, 1.50)], (0, 0, 0), (0, 1, 0), 'steel', 6); save('gas_cylinder')
reset()
for x in (-.58, .58):
    for z in (-.40, .40): box((x, .98, z), (.045, 1.9, .045), 'steel', .004)
for yy in (.55, 1.12): [box((0, yy, z), (1.16, .05, .03), 'steel', .003) for z in (-.40, .40)]; [box((x, yy, 0), (.03, .05, .8), 'steel', .003) for x in (-.58, .58)]
box((0, .055, 0), (1.26, .02, .92), 'steel', .003); [box((x, .025, 0), (.10, .05, .92), 'dark', .003) for x in (-.4, .4)]; [box((0, 1.93, z), (1.21, .05, .05), 'steel', .004) for z in (-.40, .40)]; [box((x, 1.93, 0), (.05, .05, .8), 'steel', .004) for x in (-.58, .58)]
for z in (-.18, .18): cyl((-.52, 1.80, z), (.52, 1.80, z), .013, 'bright', n=10)
for k in range(6): x, z = (k % 3 - 1) * .34, (k // 3) * .36 - .18; pts = [(x, 1.585, z + .055), (x + .05, 1.64, z + .10), (x + .07, 1.74, z + .06), (x + .05, 1.80, z)]; [cyl(pts[i], pts[i + 1], .007, 'dark', n=8) for i in range(3)]
cyl((.52, 1.80, -.18), (.52, 1.80, .18), .013, 'bright', n=10); box((.60, 1.74, 0), (.10, .10, .10), 'brass', .012); lathe([(.05, 0), (.055, .02), (.055, .06), (.03, .08), (0, .08)], (.65, 1.74, 0), (1, 0, 0), 'dark'); [(cyl((.60, 1.80 + 0, s * .07), (.60, 1.87, s * .07), .01, 'brass', n=8), cyl((.585, 1.905, s * .07), (.62, 1.905, s * .07), .042, 'steel', n=20), cyl((.620, 1.905, s * .07), (.624, 1.905, s * .07), .036, 'dial', n=20)) for s in (-1, 1)]
save('cylinder_rack')
# field instruments: a smart pressure transmitter on a bracket (faces +Z); a dial gauge on a syphon (faces +Z), foot at the origin
reset(); cyl((0, 0, 0), (0, .10, 0), .012, 'bright', n=10); box((0, .13, 0), (.075, .07, .075), 'bright', .006); [cyl((s * .038, .13, 0), (s * .075, .13, 0), .03, 'bright', n=6) for s in (-1, 1)]; cyl((0, .16, 0), (0, .20, 0), .022, 'steel', n=14)
cyl((0, .26, -.055), (0, .26, .055), .058, 'paint', n=28, bev=.004); [cyl((0, .26, s * .055), (0, .26, s * .085), .062, 'paint', n=28, bev=.006) for s in (-1, 1)]; cyl((0, .26, .084), (0, .26, .087), .042, 'dial', n=24); cyl((.05, .26, 0), (.10, .26, 0), .018, 'dark', n=12); cyl((.10, .26, 0), (.14, .02, 0), .009, 'dark', n=8); save('transmitter')
reset(); cyl((0, 0, 0), (0, .05, 0), .011, 'bright', n=10); tor((0, .085, 0), (1, 0, 0), .035, .010, 'bright', 24, 8); cyl((0, .12, 0), (0, .15, 0), .011, 'bright', n=10); box((0, .165, 0), (.03, .035, .03), 'brass', .004); cyl((.015, .165, 0), (.05, .165, 0), .006, 'brass', n=8); box((.055, .165, 0), (.008, .05, .012), 'dark', .002); cyl((0, .18, 0), (0, .20, 0), .012, 'brass', n=6)
cyl((0, .265, -.018), (0, .265, .014), .062, 'bright', n=36, bev=.004); tor((0, .265, .014), (0, 0, 1), .060, .006, 'bright', 36, 8); cyl((0, .265, .0145), (0, .265, .0155), .056, 'dial', n=32); save('dial_gauge')
# a hinged manway on a neck of radius .3 along +X (scaled), its davit and bolts
reset(); cyl((0, 0, 0), (.24, 0, 0), .30, 'steel', n=36); cyl((.20, 0, 0), (.26, 0, 0), .40, 'steel', n=36, bev=.006); cyl((.27, 0, 0), (.33, 0, 0), .40, 'paint', n=36, bev=.008); lathe([(.28, .33), (.24, .36), (.12, .385), (0, .39)], (0, 0, 0), (1, 0, 0), 'paint'); bolts((.265, 0, 0), (1, 0, 0), .355, 16, .022, .20)
for s in (-1, 1): cyl((.35, .02, s * .13), (.42, .02, s * .13), .010, 'steel', n=8)
cyl((.42, .02, -.13), (.42, .02, .13), .010, 'steel', n=8); box((.18, 0, .43), (.12, .16, .07), 'steel', .008); cyl((.18, -.12, .47), (.18, .62, .47), .025, 'steel', n=12); cyl((.18, .60, .47), (.32, .60, .0), .022, 'steel', n=12); cyl((.32, .60, 0), (.32, .40, 0), .014, 'steel', n=10); tor((.32, .42, 0), (1, 0, 0), .035, .010, 'steel', 18, 8); save('manway')
# a pipe shoe with its guide on a base plate: pipe radius 1 along +X, resting height 1.0 below the axis
reset(); box((0, -1.35, 0), (1.6, .12, 1.7), 'steel', .02); box((0, -1.15, 0), (1.5, .5, .12), 'steel', .02); tor((-.5, 0, 0), (1, 0, 0), 1.06, .07, 'steel', 28, 6); tor((.5, 0, 0), (1, 0, 0), 1.06, .07, 'steel', 28, 6); save('pipe_shoe')
