"""Run in a fresh Blender background process only. Nose +Y becomes -Z in Godot."""
import bpy, bmesh, math
from pathlib import Path
from mathutils import Vector
from math import sin,cos,tau
root=Path(__file__).resolve().parents[2]
out=root/'assets'/'recon'
out.mkdir(exist_ok=True)
scene=bpy.data.scenes.new('Operations')
bpy.context.window.scene=scene
palette=[]
for color in ['354d68','142438','ffad34','a6c4d6','ee3273','42e5ff']:
    m=bpy.data.materials.new('Ops_'+color)
    m.diffuse_color=tuple((int(color[i:i+2],16)/255)**2.2 for i in [0,2,4])+(1,)
    m.roughness=.32
    m.use_backface_culling=True
    m.use_nodes=True
    shader=m.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value=m.diffuse_color
    shader.inputs["Roughness"].default_value=.32
    palette.append(m)
parts=[]
def loft(rows,mat,n=12,vertical=False):
    rings=[]
    for a,w,h,x,z in rows:
        rings.append([(x+w*cos(i*tau/n),z+h*sin(i*tau/n),a) if vertical else
                      (x+w*cos(i*tau/n),a,z+h*sin(i*tau/n)) for i in range(n)])
    solid(rings,mat)
def solid(rings,mat):
    n=len(rings[0])
    verts=sum(rings,[])
    fs=[list(range(n)),list(range(len(verts)-n,len(verts)))]
    for k in range(0,len(verts)-n,n):
        for i in range(n):
            a,b=k+i,k+(i+1)%n
            fs.append([a,b,b+n,a+n])
    parts.append((verts,fs,mat))
def slab(points,z,t,mat):
    solid([[(x,y,z+d) for x,y in points] for d in [-t,t]],mat)
def box(x,y,z,w,l,h,m):
    slab([(x+i*w/2,y+j*l/2) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]],z,h/2,m)
def save(name):
    bm=bmesh.new()
    for vs,fs,m in parts:
        verts=[bm.verts.new(v) for v in vs]
        for f in fs:
            bm.faces.new([verts[i] for i in f]).material_index=m
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    assert all(f.calc_area()>1e-10 for f in bm.faces)
    mesh=bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for mat in palette: mesh.materials.append(mat)
    ob=bpy.data.objects.new(name,mesh)
    scene.collection.objects.link(ob)
    bpy.ops.object.select_all(action='DESELECT')
    ob.select_set(True)
    bpy.context.view_layer.objects.active=ob
    bpy.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),use_selection=True,export_materials='EXPORT',export_yup=True)
    print('TRIS',name,len(mesh.polygons))
    parts.clear()
    return ob
def hull(rows,m):
    loft([(y,w,h,0,z) for y,w,h,z in rows],m)
hull([(-1.35,.19,.18,0),(-.85,.27,.22,0),(.15,.35,.2,0),(.72,.235,.2,.02),(1.25,.14,.13,.01),(1.9,.009,.009,-.04)],0)
hull([(-1.56,.15,.15,0),(-1.45,.18,.18,0),(-1.29,.2,.2,0)],1)
hull([(-1.565,.115,.115,0),(-1.55,.12,.12,0)],2)
hull([(.17,.13,.06,.17),(.55,.18,.19,.18),(.89,.15,.16,.19),(1.19,.06,.045,.15)],2)
hull([(.54,.185,.195,.18),(.58,.185,.195,.18)],1)
hull([(-.76,.14,.09,-.13),(.51,.21,.14,-.16)],1)
for s in [-1,1]:
    def wing(p,z,t,m): slab([(s*x,y) for x,y in p],z,t,m)
    wing([(.16,.98),(.55,.18),(1.5,-.35),(1.5,-.6),(.18,-.79)],0,.027,0)
    wing([(.32,-.52),(1.24,-.5),(1.24,-.625),(.32,-.76)],.029,.003,1)
    wing([(1.25,-.22),(1.41,-.31),(1.41,-.59),(1.25,-.62)],.029,.004,2)
    wing([(.16,-.82),(.8,-1.26),(.8,-1.48),(.16,-1.39)],-.04,.022,0)
    loft([(-.77,.038,.04,1.48*s,0),(-.04,.04,.04,1.48*s,0),(.13,.008,.008,1.48*s,0)],1,8)
    box(s*.32,-.08,.068,.05,.58,.04,3)
for a,b,m in [(0,.72,0),(.72,.81,2),(.81,.92,1)]:
    solid([[(-.026,-.32-z*.84,z),(.026,-.32-z*.84,z),(.026,-1.34,z),(-.026,-1.34,z)] for z in [a,b]],m)
jet=save('falcon')
hull([(-.8,.13,.13,0),(-.1,.32,.23,0),(.74,.045,.045,0)],1)
for s in [-1,1]:
    wing([(.13,.41),(1.12,-.34),(.97,-.64),(.19,-.39)],0,.045,4)
    wing([(.26,.08),(.8,-.31),(.76,-.43),(.26,-.22)],.05,.01,1)
    loft([(-.7,.09,.08,s*.83,0),(-.05,.06,.07,s*.83,0)],3,8)
box(0,.4,.08,.3,.15,.09,5)
drone=save('sentinel')
def tower(rows,m,n=16):
    loft([(z,r,r,0,0) for z,r in rows],m,n,True)
tower([(11,14),(17,12),(32,10)],0)
tower([(19,12),(21,12)],2)
tower([(31,14),(34,14)],1)
tower([(34,13),(35,13)],2)
tower([(35,9),(39,9)],0)
for i in range(12):
    a=tau*i/12
    box(10*cos(a),10*sin(a),26,2,2,6,3)
tower([(38,9),(42,12),(48,14),(54,12),(59,8),(62,.5)],3)
tower([(47,14.15),(49,14.15)],4)
radar=save('observatory')
for s in [-1,1]:
    box(18*s,0,15,8,17,7,0)
    box(18*s,0,19,9,18,1,3)
    for i in [-5,0,5]: box(18*s,i,19.7,7,3,.5,1)
    for i in range(4): box(s*(4+i*4),17,13,3,5,3,2 if i==2 else 0)
    box(20*s,-12,17,2,2,12,1)
    box(20*s,-12,23,2,2,1,2)
base=save('outpost')
# The deck follows the existing carrier. Local Blender +Y points to the bow.
box(0,0,8.6,23,144,1,1)
for side in [-1,1]:
    box(11*side,0,9.2,.5,140,.15,2)
    for y in range(-60,70,20):
        box(10*side,y,6,3,11,2,0)
        box(11.6*side,y,6,.3,8,.8,3)
for y in range(-60,70,10):
    box(-2,y,9.2,.6,6,.15,3)
box(6.5,-18,14,6,16,11,0)
box(6.5,-18,18,8,19,2,3)
box(6.5,-18,19.7,8,18,1.35,1)
box(6.5,-18,21,9,20,1.4,2)
box(6.5,-18,23,4,6,4,0)
box(6.5,-18,26,8,.9,2,3)
for y in [-52,-35,16,33,50]:
    x=6
    slab([(x-4,y-3),(x,y+4),(x+4,y-3)],10,.29,3)
    loft([(y-4,.8,.86,x,10),(y+1,1,1,x,10),(y+6,.09,.09,x,10)],0,6)
    box(x,y-3,11,.5,2,2,2)
    box(x,y+1,11,1,2,.8,1)
flight_deck=save('flight_deck')
flight_deck.location.x=-70

jet.location.x=42
drone.location.x=46
bpy.data.libraries.write(str(root/'art_work/blender/operations.blend'),{scene})


