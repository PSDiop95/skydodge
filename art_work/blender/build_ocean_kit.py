"""Kit de décors Océan SKY DODGE (low-poly). Exécuté par Blender 5.2 en arrière-plan.
Usage : blender --background --python build_ocean_kit.py
Sortie : art_work/blender/ocean_env.blend + assets/environments/ocean/ocean_kit.glb
Chaque pièce est un objet nommé (origine à la base, Y haut) ; matériaux partagés (5)."""
import bpy, bmesh, math, random
from mathutils import Vector, noise

OUT_GLB = "D:/Projet/skydodge/assets/environments/ocean/ocean_kit.glb"
OUT_BLEND = "D:/Projet/skydodge/art_work/blender/ocean_env.blend"

bpy.ops.wm.read_factory_settings(use_empty=True)
for _c in [c for c in bpy.data.collections if c.name.startswith("OceanKit")]: bpy.data.collections.remove(_c)
for _m in [m for m in bpy.data.materials if m.name in ("rock","sand","grass","foam","cloud","metal")]: bpy.data.materials.remove(_m)
col = bpy.data.collections.new("OceanKit"); bpy.context.scene.collection.children.link(col)

def mat(name, rgb, rough=0.9):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree
    b = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if b is None:  # session interactive : arbre vide
        b = nt.nodes.new("ShaderNodeBsdfPrincipled")
        out = next((n for n in nt.nodes if n.type == "OUTPUT_MATERIAL"), None) or nt.nodes.new("ShaderNodeOutputMaterial")
        nt.links.new(b.outputs["BSDF"], out.inputs["Surface"])
    b.inputs["Base Color"].default_value = (*[c ** 2.2 for c in rgb], 1); b.inputs["Roughness"].default_value = rough  # rgb donné en sRGB -> converti en linéaire
    m.diffuse_color = (*rgb, 1)
    return m
M = {"rock": mat("rock", (0.30, 0.26, 0.24)), "sand": mat("sand", (0.93, 0.82, 0.55)),
     "grass": mat("grass", (0.25, 0.60, 0.27)), "foam": mat("foam", (0.95, 0.99, 1.0), 0.5),
     "cloud": mat("cloud", (1, 1, 1), 1.0), "metal": mat("metal", (0.55, 0.60, 0.65), 0.5),
     "hull": mat("hull", (0.42, 0.48, 0.54), 0.7), "deck": mat("deck", (0.28, 0.31, 0.34)), "dark": mat("dark", (0.10, 0.11, 0.13)),
     "red": mat("red", (0.80, 0.14, 0.11)), "yellow": mat("yellow", (0.96, 0.80, 0.14)), "white": mat("white", (0.93, 0.94, 0.96)),
     "trunk": mat("trunk", (0.40, 0.27, 0.17)), "leaf": mat("leaf", (0.09, 0.44, 0.19)), "roof": mat("roof", (0.72, 0.26, 0.20)),
     "camo": mat("camo", (0.30, 0.38, 0.27))}

def new_obj(name, bm, materials, offset=None):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for k in materials: me.materials.append(M[k])
    me.polygons.foreach_set("use_smooth", [False]*len(me.polygons))
    ob = bpy.data.objects.new(name, me); col.objects.link(ob); return ob

def blob(bm, radius, scale, seed, subdiv=2, jitter=0.25):
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    for v in bm.verts:
        n = noise.noise(v.co * 1.7 + Vector((seed, seed, seed)))
        v.co = Vector((v.co.x*scale[0], v.co.y*scale[1], v.co.z*scale[2])) * radius * (1 + n*jitter)

def island(name, seed, radius, height, peaks):
    random.seed(seed); bm = bmesh.new()
    # base rocheuse : cône bruité
    bmesh.ops.create_cone(bm, cap_ends=True, segments=14, radius1=radius, radius2=radius*0.35, depth=height)
    for v in bm.verts:
        n = noise.noise(Vector((v.co.x, v.co.y, v.co.z))*0.18 + Vector((seed,0,seed)))
        v.co.x *= 1+n*0.35; v.co.y *= 1+n*0.35; v.co.z += n*height*0.15
    for f in bm.faces: f.material_index = 0
    for i in range(peaks):
        a = random.random()*math.tau; d = random.random()*radius*0.4
        bmesh.ops.create_cone(bm, cap_ends=True, segments=7, radius1=radius*0.28, radius2=radius*0.04,
            depth=height*random.uniform(0.6, 1.1), matrix=__import__("mathutils").Matrix.Translation((math.cos(a)*d, math.sin(a)*d, height*0.5)))
    # plage + herbe en haut
    # Z du cône centré : ligne d'eau à -0.15 h. Sable = bande de plage, herbe = dessus.
    for f in bm.faces:
        z = f.calc_center_median().z
        if f.normal.z > 0.3 and z > height*0.0: f.material_index = 2
        elif f.normal.z > 0.2 and -height*0.25 < z <= height*0.0: f.material_index = 1
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0,0,0), matrix=__import__("mathutils").Matrix.Rotation(-math.pi/2, 3, 'X'))
    for v in bm.verts: v.co.y += height*0.0  # origine à mi-hauteur -> on remonte
    mn = min(v.co.y for v in bm.verts)
    for v in bm.verts: v.co.y -= mn - (-height*0.35)  # 35 % sous l'eau
    return new_obj(name, bm, ["rock", "sand", "grass"])

def foam_ring(name, radius, seed):
    bm = bmesh.new()
    bmesh.ops.create_circle(bm, cap_ends=False, segments=20, radius=radius)
    bm.clear()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=radius, radius2=radius*0.8, depth=0.3)
    for v in bm.verts:
        n = noise.noise(v.co*0.2 + Vector((seed,0,0))); v.co.x *= 1+n*0.2; v.co.y *= 1+n*0.2
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0,0,0), matrix=__import__("mathutils").Matrix.Rotation(-math.pi/2, 3, 'X'))
    return new_obj(name, bm, ["foam"])

def spire(name, seed, h):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=h*0.22, radius2=h*0.06, depth=h)
    for v in bm.verts:
        n = noise.noise(v.co*0.3 + Vector((seed,seed,0))); v.co.x += n*h*0.06; v.co.y += n*h*0.06
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0,0,0), matrix=__import__("mathutils").Matrix.Rotation(-math.pi/2, 3, 'X'))
    for v in bm.verts: v.co.y += h*0.35
    return new_obj(name, bm, ["rock"])

def cloud(name, seed, size):
    random.seed(seed); bm = bmesh.new()
    for i in range(5):
        tmp = bmesh.new(); blob(tmp, size*random.uniform(0.5, 0.9), (1.0, 0.55, 0.8), seed+i, 1, 0.15)
        off = Vector(((i-2)*size*0.7, random.uniform(-0.1, 0.2)*size, random.uniform(-0.3, 0.3)*size))
        for v in tmp.verts: v.co += off
        me = bpy.data.meshes.new("t"); tmp.to_mesh(me); tmp.free(); bm.from_mesh(me); bpy.data.meshes.remove(me)
    return new_obj(name, bm, ["cloud"])

def reef(name, seed):
    bm = bmesh.new(); blob(bm, 14, (1.0, 0.12, 0.8), seed, 2, 0.3)
    for v in bm.verts: v.co.y = max(v.co.y, -0.5)
    return new_obj(name, bm, ["sand"])

def _unused_platform(name):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts: v.co = Vector((v.co.x*26, v.co.y*3, v.co.z*18)) + Vector((0, 11, 0))
    for dx in (-10, 10):
        for dz in (-6, 6):
            bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=1.6, radius2=1.6, depth=14,
                matrix=__import__("mathutils").Matrix.Translation((dx, 3.0, dz)) @ __import__("mathutils").Matrix.Rotation(math.pi/2, 4, 'X'))
    bmesh.ops.create_cube(bm, size=1.0, matrix=__import__("mathutils").Matrix.Translation((6, 17, 2)) @ __import__("mathutils").Matrix.Diagonal((6, 5, 6, 1)))
    return new_obj(name, bm, ["metal", "rock"])

island("island_small", 3, 40, 28, 1); island("island_medium", 7, 70, 45, 3); island("island_large", 11, 110, 70, 4)
foam_ring("foam_small", 52, 3); foam_ring("foam_medium", 88, 7); foam_ring("foam_large", 135, 11)
spire("spire_a", 2, 55); spire("spire_b", 5, 90)
cloud("cloud_a", 1, 40); cloud("cloud_b", 4, 55); cloud("cloud_c", 9, 70)
reef("reef_a", 2); reef("reef_b", 8)


# --- Pièces ajoutées (île principale, plateformes militaires, navires, sillages) ------------
from mathutils import Matrix
RX = Matrix.Rotation(-math.pi/2, 4, 'X')  # axe Z des primitives -> axe Y (haut)

class Comp:
    """Assemble des primitives (Y haut) avec un matériau par primitive."""
    def __init__(self, mats): self.bm = bmesh.new(); self.mats = mats
    def _tag(self, n0, mat):
        self.bm.faces.ensure_lookup_table()
        for f in self.bm.faces[n0:]: f.material_index = self.mats.index(mat)
    def box(self, c, size, mat):
        n0 = len(self.bm.faces)
        bmesh.ops.create_cube(self.bm, size=1.0, matrix=Matrix.Translation(c) @ Matrix.Diagonal((*size, 1)))
        self._tag(n0, mat)
    def cyl(self, c, r1, r2, h, mat, segs=8):
        n0 = len(self.bm.faces)
        bmesh.ops.create_cone(self.bm, cap_ends=True, segments=segs, radius1=r1, radius2=r2, depth=h, matrix=Matrix.Translation(c) @ RX)
        self._tag(n0, mat)
    def build(self, name): return new_obj(name, self.bm, self.mats)

def tree(c, comp, h=9.0):
    comp.cyl((c[0], c[1] + h*0.2, c[2]), 0.7, 0.5, h*0.4, "trunk", 5)
    comp.cyl((c[0], c[1] + h*0.65, c[2]), h*0.38, 0.2, h*0.75, "leaf", 6)

def island_main(name, seed):
    random.seed(seed)
    base = bmesh.new()
    R, H = 150.0, 62.0
    bmesh.ops.create_cone(base, cap_ends=True, segments=18, radius1=R, radius2=R*0.42, depth=H)
    for v in base.verts:
        n = noise.noise(Vector((v.co.x, v.co.y, v.co.z))*0.12 + Vector((seed, 0, seed)))
        v.co.x *= 1 + n*0.30; v.co.y *= 1 + n*0.30; v.co.z += n*H*0.12
    for i in range(3):
        a = random.random()*math.tau; d = random.random()*R*0.30
        bmesh.ops.create_cone(base, cap_ends=True, segments=8, radius1=R*0.30, radius2=R*0.06, depth=H*random.uniform(0.7, 1.15),
                              matrix=Matrix.Translation((math.cos(a)*d, math.sin(a)*d, H*0.5)))
    for f in base.faces:
        z = f.calc_center_median().z
        f.material_index = 2 if (f.normal.z > 0.3 and z > 0) else (1 if (f.normal.z > 0.2 and -H*0.25 < z <= 0) else 0)
    bmesh.ops.rotate(base, verts=base.verts, cent=(0,0,0), matrix=RX)   # Y haut
    mn = min(v.co.y for v in base.verts)
    for v in base.verts: v.co.y += -H*0.35 - mn                          # 35 % sous l'eau
    comp = Comp(["rock", "sand", "grass", "white", "red", "trunk", "leaf", "roof", "deck", "yellow"])
    comp.bm.from_mesh(_tmp_mesh(base))
    top = max(v.co.y for v in comp.bm.verts)
    peak = max(comp.bm.verts, key=lambda v: v.co.y).co
    from mathutils.bvhtree import BVHTree
    bvh = BVHTree.FromBMesh(comp.bm)
    def ground(x, z):
        hit = bvh.ray_cast(Vector((x, 500.0, z)), Vector((0, -1, 0)))
        return hit[0].y if hit[0] is not None else -999.0
    # phare au sommet
    px, pz = peak.x, peak.z
    comp.cyl((px, top + 14, pz), 5.5, 3.5, 28, "white", 8); comp.cyl((px, top + 18, pz), 4.9, 4.6, 5, "red", 8)
    comp.cyl((px, top + 30, pz), 3.4, 3.4, 4, "yellow", 8); comp.cyl((px, top + 34.5, pz), 4.2, 0.4, 5, "roof", 8)
    # arbres et cabanes
    for i in range(16):
        a = random.random()*math.tau; d = random.uniform(0.25, 0.7)*R
        x, z = math.cos(a)*d, math.sin(a)*d
        g = ground(x, z)
        if g > 3: tree((x, g - 1, z), comp, random.uniform(7, 11))
    for (x, z) in ((-60, 38), (70, -30)):
        g = ground(x, z)
        if g > 3:
            comp.box((x, g + 3, z), (12, 6, 9), "white"); comp.cyl((x, g + 8, z), 9.5, 0.5, 5, "roof", 4)
    # ponton
    comp.box((R*0.98, 0.9, 0), (30, 0.8, 5), "deck")
    return comp.build(name)

def _tmp_mesh(bm):
    me = bpy.data.meshes.new("tmp"); bm.to_mesh(me); bm.free(); return me

def platform_mil_a(name):
    c = Comp(["hull", "deck", "dark", "yellow", "white", "red", "camo"])
    for dx in (-17, 17):
        for dz in (-11, 11): c.cyl((dx, 2, dz), 2.2, 2.2, 16, "dark", 6)
    c.box((0, 11, 0), (44, 3, 30), "hull"); c.box((0, 12.7, 0), (40, 0.5, 26), "deck")
    c.cyl((-11, 13.2, 3), 8.5, 8.5, 0.4, "yellow", 14); c.cyl((-11, 13.5, 3), 5.5, 5.5, 0.3, "white", 14)   # héliport
    c.box((13, 17, -6), (11, 8, 9), "camo"); c.cyl((13, 24, -6), 0.5, 0.5, 8, "dark", 4)                   # bâtiment + mât
    c.box((13, 28.5, -6), (7, 0.7, 0.7), "dark"); c.cyl((15.5, 26.5, 6), 2.4, 4.2, 1.4, "white", 10)         # radar
    c.box((13, 14.2, 8), (9, 2.8, 4.5), "camo")                                                              # conteneur
    for k in (-1, 0, 1):                                                                                      # silos sol-air
        c.box((-16 + k*4.2, 14.8, -10), (3.4, 4.2, 3.4), "dark"); c.cyl((-16 + k*4.2, 17.6, -10), 0.7, 0.7, 3, "red", 5)
    return c.build(name)

def platform_mil_b(name):
    c = Comp(["hull", "deck", "dark", "yellow", "white", "red", "camo"])
    c.cyl((0, 3, 0), 7.0, 5.0, 12, "dark", 10); c.cyl((0, 10, 0), 17, 17, 3, "hull", 12); c.cyl((0, 11.7, 0), 15.5, 15.5, 0.5, "deck", 12)
    c.cyl((0, 18, 0), 4.0, 2.0, 11, "camo", 8); c.cyl((0, 25, 0), 7.5, 0.5, 6, "white", 12)                 # dôme radar
    for a in (0.8, 2.9, 4.6):
        x, z = math.cos(a)*11, math.sin(a)*11
        c.cyl((x, 13.3, z), 2.4, 2.0, 2.2, "camo", 8); c.cyl((x + math.cos(a)*3.0, 14.2, z + math.sin(a)*3.0), 0.35, 0.35, 5, "dark", 4)
    c.box((0, 12.6, 14), (7, 0.5, 5), "yellow")
    return c.build(name)

def ship(name, L, W, Hh, bridge_n, turrets, carrier=False):
    c = Comp(["hull", "deck", "dark", "red", "white", "camo", "yellow"])
    n0 = len(c.bm.verts)
    c.box((0, Hh*0.5 - Hh*0.2, 0), (W, Hh, L), "hull")
    bow = [v for v in list(c.bm.verts)[n0:] if v.co.z < -L*0.4]
    for v in bow: v.co.x *= 0.12; v.co.y += Hh*0.15
    c.box((0, Hh*0.8, L*0.02), (W*0.92, 0.25, L*0.96), "deck")
    if carrier:
        c.box((0, Hh*0.82, 0), (W*0.96, 0.15, L*0.96), "dark")
        c.box((W*0.27, Hh + 5.5, L*0.12), (W*0.2, 11, L*0.09), "hull"); c.box((W*0.27, Hh + 12, L*0.12), (W*0.22, 1.2, L*0.06), "white")
        c.cyl((W*0.27, Hh + 17, L*0.12), 0.3, 0.3, 8, "dark", 4); c.box((0, Hh*0.86, 0), (0.7, 0.05, L*0.8), "yellow")
        c.box((-W*0.18, Hh*0.9, -L*0.1), (3.5, 0.5, 4), "camo"); c.box((-W*0.1, Hh*0.9, L*0.22), (3.5, 0.5, 4), "camo")
    else:
        c.box((0, Hh + Hh*0.9, L*0.12), (W*0.6, Hh*1.8, L*0.2), "white"); c.box((0, Hh*2.1, L*0.12), (W*0.7, 0.4, L*0.17), "deck")
        c.cyl((0, Hh*3.4, L*0.14), 0.35, 0.2, Hh*3.0, "dark", 4); c.box((0, Hh*4.2, L*0.14), (W*0.55, 0.3, 0.3), "dark")
        c.cyl((0, Hh*1.4 + 1.2, L*0.30), 1.5, 1.2, 1.6, "camo", 8) if turrets > 1 else None
        for i in range(turrets):
            z = -L*0.28 + i*L*0.02
            if i == 0:
                c.cyl((0, Hh*1.0 + 0.9, z), 1.7, 1.4, 1.5, "camo", 8); c.box((0, Hh*1.0 + 1.1, z - 3.0), (0.4, 0.4, 4.2), "dark")
        c.box((W*0.2, Hh*1.0 + 0.9, L*0.36), (1.4, 1.8, 3.2), "red")
    return c.build(name)

def wake(name, L, W):
    bm = bmesh.new()
    v = [bm.verts.new(p) for p in ((-W*0.12, 0.15, 0), (W*0.12, 0.15, 0), (W*0.5, 0.15, L), (-W*0.5, 0.15, L))]
    bm.faces.new(v)
    return new_obj(name, bm, ["foam"])

island_main("island_main", 21); foam_ring("foam_main", 170, 21)
platform_mil_a("platform_mil_a"); platform_mil_b("platform_mil_b")
ship("ship_destroyer", 66, 9, 5.5, 1, 1); ship("ship_boat", 20, 4.6, 2.2, 1, 1); ship("ship_carrier", 150, 24, 9, 1, 0, carrier=True)
wake("wake_s", 50, 12); wake("wake_m", 120, 22); wake("wake_l", 260, 50)

# Les pièces sont modélisées Y-haut : bascule en Z-haut Blender (l'export glTF redonne Y-haut).
for o in col.objects:
    o.data.transform(__import__("mathutils").Matrix.Rotation(math.pi/2, 4, 'X'))
stats = {o.name: len(o.data.polygons) for o in col.objects}
print("KIT_TRIS", sum(len(p.vertices)-2 for o in col.objects for p in o.data.polygons), stats)
bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
import os; os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format='GLB', export_apply=True, export_yup=True)
print("EXPORT_OK", os.path.getsize(OUT_GLB))
