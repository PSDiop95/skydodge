"""Kit V2 : flotte, courrier, bouée radar, balise et hangar. Création procédurale originale.
Usage : blender --background --factory-startup --python art_work/blender/v2_kit.py
Le nez pointe vers +Y dans Blender et devient -Z dans Godot. Aucun logo ni cocarde."""
import bpy, bmesh
from pathlib import Path
from math import sin, cos, tau, pi
root = Path(__file__).resolve().parents[2]
out = root / 'assets' / 'fleet'
out.mkdir(exist_ok=True)
scene = bpy.data.scenes.new('V2')
bpy.context.window.scene = scene
# Noms de matériaux stables : la livrée remplace Hull et Accent dans Godot.
COLORS = {'Hull': '354d68', 'Dark': '121d2e', 'Accent': 'ffad34', 'Light': 'a6c4d6',
          'Red': 'ee3a4e', 'Cyan': '42e5ff', 'Glass': 'd98a1c', 'Steel': '5a6b80'}
HULL, DARK, ACC, LIGHT, RED, CYAN, GLASS, STEEL = range(8)
GLOW = {'Red', 'Cyan'}
palette = []
for name, c in COLORS.items():
    m = bpy.data.materials.new(name)
    rgb = tuple((int(c[i:i+2], 16) / 255) ** 2.2 for i in (0, 2, 4)) + (1,)
    m.use_backface_culling = True
    m.use_nodes = True
    s = m.node_tree.nodes.get('Principled BSDF')
    s.inputs['Base Color'].default_value = rgb
    s.inputs['Roughness'].default_value = .18 if name == 'Glass' else .38
    s.inputs['Metallic'].default_value = .55 if name == 'Steel' else .15
    if name in GLOW:
        s.inputs['Emission Color'].default_value = rgb
        s.inputs['Emission Strength'].default_value = 2.0
    palette.append(m)
parts = []

def solid(rings, mat):
    n = len(rings[0]); vs = sum(rings, [])
    fs = [list(range(n)), list(range(len(vs) - n, len(vs)))]
    for k in range(0, len(vs) - n, n):
        for i in range(n):
            a, b = k + i, k + (i + 1) % n
            fs.append([a, b, b + n, a + n])
    parts.append((vs, fs, mat))
def loft(rows, mat, n=12, x0=0.0, chine=0.0):
    """rows : (y, demi-largeur, demi-hauteur, z). chine : aplatit la section en losange."""
    rings = []
    for y, w, h, z in rows:
        ring = []
        for i in range(n):
            a = i * tau / n
            c, s = cos(a), sin(a)
            k = 1 - chine * abs(s * c) * 1.1
            ring.append((x0 + w * c * k, y, z + h * s * k))
        rings.append(ring)
    solid(rings, mat)
def slab(pts, z, t, mat):
    solid([[(x, y, z + d) for x, y in pts] for d in (-t, t)], mat)
def wing(pts, z, t, mat, dihedral=0.0):
    for s in (-1, 1):
        solid([[(s * x, y, z + abs(x) * dihedral + d) for x, y in pts] for d in (-t, t)], mat)
def fin(pts, x, cant, t, mat):
    """pts : (y, hauteur) ; cant : décalage latéral par unité de hauteur, vers l'extérieur."""
    for s in ((-1, 1) if x else (1,)):
        solid([[(s * (x + h * cant) + d, y, h) for y, h in pts] for d in (-t, t)], mat)
def box(x, y, z, w, l, h, mat):
    slab([(x - w/2, y - l/2), (x + w/2, y - l/2), (x + w/2, y + l/2), (x - w/2, y + l/2)], z, h/2, mat)
def post(x, y, rows, mat, n=12):
    solid([[(x + r * cos(i*tau/n), y + r * sin(i*tau/n), z) for i in range(n)] for z, r in rows], mat)
def nozzle(x, y, r, z=0.0):
    loft([(y - .02, r * .92, r * .92, z), (y + .12, r * 1.08, r * 1.08, z), (y + .34, r * 1.15, r * 1.12, z)], STEEL, 12, x)
    loft([(y - .035, r * .7, r * .7, z), (y - .015, r * .72, r * .72, z)], ACC, 12, x)
offset = 0.0
def save(name):
    global offset
    bm = bmesh.new()
    for vs, fs, mat in parts:
        verts = [bm.verts.new(v) for v in vs]
        for f in fs:
            bm.faces.new([verts[i] for i in f]).material_index = mat
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bad = [f for f in bm.faces if f.calc_area() < 1e-9]
    if bad: bmesh.ops.delete(bm, geom=bad, context='FACES_ONLY')
    mesh = bpy.data.meshes.new(name); bm.to_mesh(mesh); bm.free()
    for m in palette: mesh.materials.append(m)
    ob = bpy.data.objects.new(name, mesh); scene.collection.objects.link(ob)
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=str(out / (name + '.glb')), use_selection=True, export_materials='EXPORT', export_yup=True)
    print('TRIS', name, len(mesh.polygons), [round(v, 2) for v in ob.dimensions])
    offset += 8; ob.location.x = offset
    parts.clear()

# --- Raptor : losange large, deux dérives inclinées, tuyères plates. ---
loft([(-1.35, .5, .13, 0), (-.7, .56, .19, .01), (.1, .5, .22, .02), (.7, .3, .2, .04), (1.35, .16, .13, .03), (2.0, .01, .01, -.02)], HULL, 12, 0, .35)
loft([(.35, .1, .05, .2), (.68, .15, .16, .19), (1.05, .13, .13, .16), (1.4, .03, .03, .1)], GLASS)
for s in (-1, 1):
    slab([(s*.3, .62), (s*.56, .42), (s*.56, -.6), (s*.3, -.6)], -.02, .15, HULL)
    slab([(s*.33, .64), (s*.53, .48), (s*.53, .42), (s*.33, .58)], -.02, .11, DARK)
    box(s*.26, -1.42, 0, .3, .22, .15, STEEL)
    box(s*.26, -1.535, 0, .22, .012, .08, ACC)
wing([(.45, .5), (1.52, -.38), (1.52, -.62), (1.1, -.82), (.45, -.72)], 0, .026, HULL)
wing([(.62, -.62), (1.1, -.76), (1.1, -.82), (.62, -.76)], .028, .004, DARK)
wing([(1.34, -.24), (1.52, -.39), (1.52, -.61), (1.34, -.7)], .028, .004, ACC)
wing([(.42, -.88), (1.02, -1.28), (1.02, -1.5), (.72, -1.6), (.42, -1.4)], 0, .022, HULL)
fin([(-.42, .08), (-1.22, .08), (-1.36, .78), (-1.06, .78)], .42, .5, .024, HULL)
fin([(-.88, .62), (-1.33, .62), (-1.36, .78), (-1.06, .78)], .42, .5, .03, ACC)
save('raptor')

# --- Rafale : aile delta, plans canards, dérive unique, entrées semi-circulaires. ---
loft([(-1.4, .3, .17, 0), (-.6, .33, .2, 0), (.2, .27, .21, .01), (.85, .19, .19, .02), (1.45, .11, .11, 0), (1.95, .008, .008, -.05)], HULL)
loft([(1.9, .012, .012, -.045), (2.18, .004, .004, -.05)], DARK, 6)
loft([(.3, .1, .05, .17), (.65, .15, .19, .19), (1.02, .14, .15, .17), (1.38, .03, .03, .09)], GLASS)
loft([(1.12, .012, .012, .2), (1.4, .01, .01, .24), (1.52, .004, .004, .26)], DARK, 6)
for s in (-1, 1):
    loft([(-.5, .14, .14, -.06), (.3, .16, .16, -.07), (.62, .15, .15, -.07)], HULL, 10, s*.24)
    loft([(.6, .12, .12, -.07), (.63, .12, .12, -.07)], DARK, 10, s*.24)
    nozzle(s*.16, -1.62, .15)
    loft([(-.8, .035, .035, 0), (-.1, .04, .04, 0), (.2, .006, .006, 0)], LIGHT, 8, s*1.42)
wing([(.24, .5), (1.4, -.62), (1.4, -.88), (.24, -1.02)], -.03, .025, HULL)
wing([(.4, -.84), (1.3, -.8), (1.3, -.88), (.4, -1.0)], -.002, .004, DARK)
wing([(1.12, -.37), (1.4, -.64), (1.4, -.86), (1.12, -.9)], -.002, .004, ACC)
wing([(.2, .98), (.74, .58), (.74, .44), (.2, .6)], .1, .016, HULL)
wing([(.5, .72), (.74, .58), (.74, .45), (.5, .52)], .117, .003, ACC)
fin([(-.45, .12), (-1.32, .12), (-1.42, .98), (-1.12, .98)], 0, 0, .026, HULL)
fin([(-.93, .74), (-1.39, .74), (-1.42, .98), (-1.12, .98)], 0, 0, .032, ACC)
save('rafale')

# --- Blackbird : fuselage à arêtes très long, delta arrondi, deux nacelles à cône. ---
loft([(-1.5, .05, .05, .02), (-.9, .24, .13, .02), (0, .34, .15, .02), (.8, .32, .14, .02), (1.6, .2, .1, .02), (2.2, .1, .06, .01), (2.65, .006, .006, 0)], HULL, 12, 0, .3)
loft([(1.28, .06, .04, .1), (1.5, .1, .1, .1), (1.78, .08, .07, .08), (1.95, .02, .02, .05)], GLASS)
wing([(.28, .55), (.7, -.02), (1.36, -.78), (1.46, -1.02), (1.32, -1.2), (.12, -1.3)], .01, .024, HULL)
wing([(1.12, -.52), (1.36, -.79), (1.45, -1.02), (1.32, -1.18), (1.12, -1.18)], .036, .003, ACC)
wing([(.2, -1.12), (1.0, -1.08), (1.0, -1.16), (.2, -1.24)], .036, .003, DARK)
for s in (-1, 1):
    loft([(-1.3, .16, .16, .02), (-.7, .2, .2, .02), (0, .19, .19, .02), (.22, .16, .16, .02)], HULL, 14, s*.82)
    loft([(.18, .15, .15, .02), (.235, .15, .15, .02)], DARK, 14, s*.82)
    loft([(.2, .1, .1, .02), (.36, .06, .06, .02), (.5, .004, .004, .02)], STEEL, 10, s*.82)
    nozzle(s*.82, -1.52, .14, .02)
fin([(-.55, .16), (-1.32, .16), (-1.4, .62), (-1.05, .62)], .82, -.28, .022, HULL)
fin([(-.93, .5), (-1.38, .5), (-1.4, .62), (-1.05, .62)], .82, -.28, .028, ACC)
save('blackbird')

# --- Corbeau : avion courrier fictif, ailes en flèche inversée, sombre, feux rouges. ---
loft([(-1.5, .22, .16, 0), (-.6, .32, .23, 0), (.4, .3, .22, 0), (1.1, .2, .17, 0), (1.9, .01, .01, -.03)], DARK, 12, 0, .2)
loft([(.55, .08, .04, .18), (.85, .14, .13, .18), (1.2, .1, .1, .14), (1.45, .02, .02, .08)], RED)
wing([(.26, -.35), (1.5, .4), (1.55, .16), (.26, -1.0)], 0, .028, DARK)
wing([(1.2, .18), (1.5, .37), (1.54, .2), (1.2, -.02)], .03, .005, RED)
wing([(.2, 1.12), (.72, .86), (.72, .7), (.2, .78)], .04, .018, DARK)
fin([(-.7, .12), (-1.4, .12), (-1.6, .8), (-1.3, .8)], .24, .35, .026, DARK)
fin([(-1.18, .68), (-1.56, .68), (-1.6, .8), (-1.3, .8)], .24, .35, .032, RED)
nozzle(-.13, -1.66, .12); nozzle(.13, -1.66, .12)
save('corbeau')

# --- Bouée radar : flotteur, mât treillis, antenne. Mètres réels. ---
post(0, 0, [(-1, 7), (1.2, 8), (3, 6.5)], STEEL, 10)
post(0, 0, [(3, 6.55), (3.7, 6.55)], ACC, 10)
for sx in (-1, 1):
    for sy in (-1, 1):
        solid([[(sx*4 + a, sy*4 + b, 3) for a, b in ((-.35,-.35),(.35,-.35),(.35,.35),(-.35,.35))],
               [(sx*1 + a, sy*1 + b, 20) for a, b in ((-.25,-.25),(.25,-.25),(.25,.25),(-.25,.25))]], STEEL)
for z in (8, 14): post(0, 0, [(z, 3.6 - z*.12), (z + .5, 3.6 - z*.12)], DARK, 4)
post(0, 0, [(20, 2.2), (22, 2.2), (23, .8)], HULL, 10)
box(0, 0, 24.6, 9, .7, 2.4, LIGHT); box(0, -.45, 24.6, 8, .2, 1.4, DARK)
post(0, 0, [(25.8, .5), (27, .5)], RED, 8)
save('radar_buoy')

# --- Balise de signal : octaèdre et anneau. ---
solid([[(1.5*cos(i*tau/4), 1.5*sin(i*tau/4), 0) for i in range(4)], [(.02*cos(i*tau/4), .02*sin(i*tau/4), 2.4) for i in range(4)]], CYAN)
solid([[(1.5*cos(i*tau/4), 1.5*sin(i*tau/4), 0) for i in range(4)], [(.02*cos(i*tau/4), .02*sin(i*tau/4), -2.4) for i in range(4)]], CYAN)
save('signal')

# --- Hangar : voûte nervurée, bandes lumineuses, porte sur la nuit, matériel. ---
N = 14
def arch(y, w, r_in, r_out, mat):
    pts = [(cos(pi*i/N), sin(pi*i/N)) for i in range(N + 1)]
    for a, b in zip(pts, pts[1:]):
        quad = [(a[0]*r_in, a[1]*r_in*.62), (b[0]*r_in, b[1]*r_in*.62), (b[0]*r_out, b[1]*r_out*.62), (a[0]*r_out, a[1]*r_out*.62)]
        solid([[(x, y + d, z) for x, z in quad] for d in (-w/2, w/2)], mat)
arch(0, 34, 11.2, 11.5, DARK)
for k in range(-4, 5): arch(k*3.8, .5, 10.5, 11.3, HULL)
for k in range(-4, 4):
    arch(k*3.8 + 1.9, .05, 10.95, 11.05, CYAN) if k % 2 == 0 else None
for s in (-1, 1):
    box(s*8.6, 0, .55, 1.4, 32, 1.1, HULL); box(s*7.86, 0, .9, .06, 32, .1, CYAN)
    for k in range(-3, 4):
        box(s*9.2, k*4.2, 2.1, .8, 1.5, 2.0, STEEL if k % 2 else HULL)
        box(s*8.75, k*4.2, 2.6, .05, .9, .18, ACC)
    box(s*4.4, -5.2, .45, 1.1, 1.1, .9, HULL); box(s*4.4, -5.2, .93, 1.15, 1.15, .07, ACC)
    box(s*5.4, -4.2, .3, .7, 1.5, .6, STEEL)
    loft([(4.6, .2, .2, .55), (6.2, .22, .22, .55), (6.6, .03, .03, .55)], LIGHT, 8, s*5.4)
    box(s*5.4, 5.4, .22, .9, 1.6, .16, DARK)
save('hangar')
bpy.data.libraries.write(str(root / 'art_work/blender/v2_kit.blend'), {scene})
