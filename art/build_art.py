"""Modela y renderiza todo el arte del juego con Blender, sin abrir la interfaz.

    blender -b --factory-startup -P art/build_art.py

Genera los sprites de mobile/assets/sprites/, su índice sprites.json y los
modelos art/trineo_<piloto>.glb. Diseños originales. El frente mira a +Y.
"""
import json, math, os, random
import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "mobile", "assets", "sprites")
os.makedirs(OUT, exist_ok=True)
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
scene = bpy.context.scene
scene.render.engine = "BLENDER_EEVEE"
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.view_settings.view_transform = "Standard"

MATS = {}
def mat(name, rgb, rough=.5, metal=0, emit=0):
    if name in MATS: return MATS[name]
    m = MATS[name] = bpy.data.materials.new(name); m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*rgb, 1); b.inputs["Emission Strength"].default_value = emit
    return m

PARTS = []
def finish(o, m, bevel=0, smooth=True, sub=0):
    o.data.materials.clear(); o.data.materials.append(m)
    if bevel:
        b = o.modifiers.new("b", "BEVEL"); b.width = bevel; b.segments = 3
    if sub:
        s = o.modifiers.new("s", "SUBSURF"); s.levels = s.render_levels = sub
    if smooth and o.type == "MESH":
        for p in o.data.polygons: p.use_smooth = True
    PARTS.append(o); return o
def box(loc, size, m, rot=(0,0,0), bevel=.03, **k):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot); o = bpy.context.object; o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True); return finish(o, m, bevel, **k)
def ball(loc, size, m, rot=(0,0,0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=14, radius=1, location=loc, rotation=rot); o = bpy.context.object
    o.scale = size; return finish(o, m)
def cone(loc, r1, r2, h, m, rot=(0,0,0), v=24, smooth=True, bevel=0):
    bpy.ops.mesh.primitive_cone_add(vertices=v, radius1=r1, radius2=r2, depth=h, location=loc, rotation=rot)
    return finish(bpy.context.object, m, bevel, smooth)
def tube(pts, r, m, radii=None):
    c = bpy.data.curves.new("t", "CURVE"); c.dimensions = "3D"; c.bevel_depth = r; c.bevel_resolution = 4; c.use_fill_caps = True
    s = c.splines.new("BEZIER"); s.bezier_points.add(len(pts)-1)
    for i, (p, q) in enumerate(zip(s.bezier_points, pts)):
        p.co = q; p.handle_left_type = p.handle_right_type = "AUTO"
        if radii: p.radius = radii[i]
    o = bpy.data.objects.new("t", c); scene.collection.objects.link(o); return finish(o, m)
def group(name):
    root = bpy.data.objects.new(name, None); scene.collection.objects.link(root)
    for o in PARTS: o.parent = root
    PARTS.clear(); return root

WOOD = mat("madera", (.42,.2,.08), .6); STEEL = mat("acero", (.6,.66,.72), .25, .9); DARK = mat("oscuro", (.03,.04,.07), .5)
SNOW = mat("nieve", (.86,.93,1), .8); GLASS = mat("visor", (.05,.5,.6), .15, .3)

def sled(pilot, paint, accent, fur, belly):
    P = mat(pilot+"_pintura", paint, .3); A = mat(pilot+"_acento", accent, .6); F = mat(pilot+"_pelo", fur, .9); B = mat(pilot+"_claro", belly, .9)
    for s in (-1, 1):
        tube([(s*.52,-1.05,.09),(s*.52,-.2,.06),(s*.52,.75,.07),(s*.5,1.2,.3),(s*.44,1.18,.58)], .045, STEEL)
        for y in (-.75, 0, .6): tube([(s*.52,y,.07),(s*.4,y,.34)], .035, WOOD)
        tube([(s*.47,-.95,.47),(s*.5,-.2,.52),(s*.44,.75,.5)], .045, P)
    for i in range(5): box((-.32+i*.16,-.15,.37), (.13,1.75,.06), WOOD, bevel=.02)
    ball((0,.82,.46), (.44,.52,.26), P)                     # proa
    ball((0,1.0,.52), (.16,.4,.24), A)                      # franja
    box((0,-.92,.62), (.86,.12,.5), P, rot=(.22,0,0), bevel=.06)  # respaldo
    box((0,-1.0,.64), (.3,.06,.34), A, rot=(.22,0,0), bevel=.025)
    # piloto sentado
    ball((0,-.38,.72), (.31,.28,.38), P); ball((0,-.4,1.0), (.3,.27,.14), A)   # abrigo y bufanda
    tube([(.12,-.62,1.0),(.3,-.95,1.06),(.46,-1.3,.96)], .075, A, [1,.9,.6])
    ball((0,-.34,1.3), (.32,.3,.29), F); ball((0,-.1,1.22), (.17,.14,.12), B); ball((0,.03,1.25), (.05,.04,.04), DARK)
    tube([(-.31,-.34,1.36),(0,-.66,1.36),(.31,-.34,1.36)], .035, DARK)
    for s in (-1, 1):
        ball((s*.13,-.08,1.38), (.115,.06,.095), GLASS)
        tube([(s*.27,-.35,.88),(s*.4,-.05,.72),(s*.26,.3,.68)], .085, P); ball((s*.26,.32,.68), (.1,.1,.1), DARK)
        if pilot == "nilo":      # zorro ártico: orejas altas
            cone((s*.2,-.36,1.66), .13, .015, .34, F, rot=(0,s*.22,0)); cone((s*.2,-.32,1.64), .075, .01, .24, B, rot=(0,s*.22,0))
        if pilot == "brasa":     # panda rojo: orejas redondas
            ball((s*.27,-.38,1.55), (.13,.06,.13), F); ball((s*.27,-.33,1.55), (.075,.05,.075), B)
        if pilot == "bruma":     # búho: penachos y alas
            cone((s*.22,-.36,1.62), .09, .01, .32, F, rot=(.2,s*.65,0)); ball((s*.33,-.5,.74), (.09,.24,.32), F)
        if pilot == "tundra":    # buey almizclero: cuernos caídos
            tube([(s*.08,-.32,1.58),(s*.36,-.34,1.5),(s*.46,-.26,1.24),(s*.58,-.18,1.34)], .075, B, [1.3,1.1,.7,.25])
    if pilot == "nilo": tube([(-.1,-.6,.6),(-.35,-1.15,.85),(-.42,-1.3,1.2)], .15, F, [.7,1.2,.3])
    if pilot == "brasa":
        for i, (p, r) in enumerate([((-.15,-.95,.82),.12),((-.26,-1.08,.95),.15),((-.34,-1.16,1.1),.15),((-.38,-1.2,1.26),.12)]):
            ball(p, (r,r,.11), F if i % 2 == 0 else B)
    if pilot == "tundra": ball((0,-.42,1.33), (.36,.3,.26), F)
    return group("Trineo_"+pilot)

def light(kind, rot, energy, color):
    d = bpy.data.lights.new("l", kind); d.energy = energy; d.color = color
    o = bpy.data.objects.new("l", d); o.rotation_euler = rot; scene.collection.objects.link(o)
light("SUN", (math.radians(42),0,math.radians(-28)), 3.6, (1,.95,.87))
light("SUN", (math.radians(60),0,math.radians(150)), 1.4, (.55,.75,1))
world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (.55,.7,1,1); bg.inputs[1].default_value = .75
cd = bpy.data.cameras.new("c"); cd.type = "ORTHO"; cam = bpy.data.objects.new("c", cd); scene.collection.objects.link(cam); scene.camera = cam
INDEX = {}
def shoot(name, root, direction, center_z, width, px, aspect=1):
    """aspect = alto / ancho. Guarda dónde cae el suelo para apoyar el sprite."""
    for o in scene.objects:
        if o.type not in ("LIGHT","CAMERA"): o.hide_render = not (o == root or o.parent == root)
    target = Vector((0,0,center_z)); cam.location = target + Vector(direction).normalized()*20
    cam.rotation_euler = (target-cam.location).to_track_quat("-Z","Y").to_euler()
    scene.render.resolution_x = px; scene.render.resolution_y = int(px*aspect); scene.render.resolution_percentage = 100
    cd.ortho_scale = width*max(1, aspect); bpy.context.view_layer.update()
    g = world_to_camera_view(scene, cam, Vector((0,0,0)))
    INDEX[name] = {"width_m": width, "ground": round(1-g.y, 4)}
    scene.render.filepath = os.path.join(OUT, name+".png"); bpy.ops.render.render(write_still=True)

BACK = (0,-9,4.6)
PILOTS = {
    "nilo":   ((.95,.25,.04),(.02,.32,.36),(.8,.88,.95),(.98,.8,.76)),
    "brasa":  ((.93,.62,.04),(.12,.05,.2),(.55,.12,.03),(.95,.82,.65)),
    "bruma":  ((.3,.12,.62),(.95,.7,.2),(.3,.33,.45),(.8,.8,.88)),
    "tundra": ((.0,.38,.34),(.85,.12,.2),(.13,.07,.045),(.78,.68,.5)),
}
for pilot, colors in PILOTS.items():
    r = sled(pilot, *colors)
    bpy.ops.object.select_all(action="DESELECT"); r.select_set(True)
    for o in r.children: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(HERE, f"trineo_{pilot}.glb"), export_format="GLB", use_selection=True, export_apply=True)
    for i, a in enumerate((0,15,30)):      # el lado contrario se dibuja en espejo
        r.rotation_euler = (0, math.radians(a*.35), -math.radians(a)); shoot(f"{pilot}_{i}", r, BACK, .85, 2.9, 320)
    r.rotation_euler = (0,0,0); shoot(f"{pilot}_retrato", r, (-5,8,3.2), .85, 3.1, 560)

random.seed(7)
G1 = mat("pino1", (.02,.17,.15), .9); G2 = mat("pino2", (.03,.25,.2), .9)
cone((0,0,.4), .22, .18, .9, WOOD)
for i, (z, r, h) in enumerate(((1.35,1.35,1.7),(2.4,1.08,1.6),(3.4,.76,1.5))):
    cone((0,0,z), r, .06, h, (G1,G2,G1)[i], v=9, smooth=False); cone((0,0,z+h*.24), r*.7, .05, h*.6, SNOW, v=9, smooth=False)
shoot("pino", group("Pino"), BACK, 1.95, 3.6, 300, 1.35)

bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=.8, location=(0,0,.42)); o = bpy.context.object
for v in o.data.vertices: v.co *= random.uniform(.8,1.12)
o.scale = (1,.8,.8); finish(o, mat("roca", (.16,.19,.27), .85), smooth=False)
ball((0,0,.92), (.5,.42,.16), SNOW)
shoot("roca", group("Roca"), BACK, .55, 2.1, 220)

ICE = mat("cristal", (.02,.75,.85), .1, 0, 1.4); ICE2 = mat("cristal2", (.5,1,.9), .1, 0, 1.2)
cone((0,0,1.15), .42, 0, .9, ICE, v=6, smooth=False); cone((0,0,.45), 0, .42, .5, ICE2, v=6, smooth=False)
shoot("cristal", group("Cristal"), BACK, .9, 1.7, 200)

RED = mat("arco", (.95,.25,.04), .5)
for s in (-1,1):
    cone((s*6,0,2.4), .26, .22, 4.8, RED, bevel=.03); ball((s*6,0,.2), (.8,.7,.45), SNOW); ball((s*6,0,4.9), (.36,.36,.36), SNOW)
for i in range(16):
    for j in range(2): box((-5.63+i*.75,0,4.05+j*.62), (.75,.14,.62), SNOW if (i+j)%2 else DARK, bevel=.005, smooth=False)
shoot("meta", group("Meta"), (0,-9,1.2), 2.6, 14, 900, .45)
json.dump(INDEX, open(os.path.join(OUT, "sprites.json"), "w"), indent=1)
print("LISTO", len(INDEX))
