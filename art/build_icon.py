"""Icono de la app: la cara de Nilo sobre el cielo de Bahía Aurora.

Uso: python3 art/build_icon.py   (necesita Pillow y Blender)
El mismo archivo se ejecuta dentro de Blender para el render y fuera para componer.
"""
import json, os, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
MOBILE = os.path.join(HERE, "..", "mobile")
BLENDER = os.environ.get("BLENDER", "/Applications/Blender.app/Contents/MacOS/Blender")


def render(out):
    import bpy, math
    from mathutils import Vector
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, "trineo_nilo.glb"))
    s = bpy.context.scene
    s.render.film_transparent = True
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"
    s.render.resolution_x = s.render.resolution_y = 1024
    s.view_settings.view_transform = "Standard"
    for rot, energy, color in (((42, 0, 150), 2.6, (1, .95, .87)), ((60, 0, -60), 1.2, (.55, .75, 1))):
        d = bpy.data.lights.new("l", "SUN"); d.energy = energy; d.color = color
        o = bpy.data.objects.new("l", d); o.rotation_euler = [math.radians(a) for a in rot]
        s.collection.objects.link(o)
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (.55, .7, 1, 1); bg.inputs[1].default_value = .5
    cd = bpy.data.cameras.new("c"); cd.type = "ORTHO"; cd.ortho_scale = 1.08; cd.shift_x = .08
    cam = bpy.data.objects.new("c", cd); s.collection.objects.link(cam); s.camera = cam
    target = Vector((0, 0, 1.47)); cam.location = target + Vector((-3, 8, 1.2)).normalized() * 20
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    s.render.filepath = out
    bpy.ops.render.render(write_still=True)


def compose(face):
    from PIL import Image
    stops = [(0, (11, 22, 56)), (.55, (28, 107, 117)), (1, (155, 227, 193))]
    strip = Image.new("RGB", (1, 1024))
    for y in range(1024):
        t = y / 1023
        (a, ca), (b, cb) = next(p for p in zip(stops, stops[1:]) if t <= p[1][0])
        k = (t - a) / (b - a)
        strip.putpixel((0, y), tuple(round(p + (q - p) * k) for p, q in zip(ca, cb)))
    icon = strip.resize((1024, 1024))      # RGB: Apple rechaza iconos con transparencia
    fox = Image.open(face).convert("RGBA")
    icon.paste(fox, (0, 0), fox)
    ios = os.path.join(MOBILE, "ios/Runner/Assets.xcassets/AppIcon.appiconset")
    for i in json.load(open(os.path.join(ios, "Contents.json")))["images"]:
        px = round(float(i["size"].split("x")[0]) * int(i["scale"][0]))
        icon.resize((px, px), Image.LANCZOS).save(os.path.join(ios, i["filename"]))
    for d, px in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)):
        icon.resize((px, px), Image.LANCZOS).save(
            os.path.join(MOBILE, f"android/app/src/main/res/mipmap-{d}/ic_launcher.png"))


if "--render" in sys.argv:
    render(sys.argv[-1])
else:
    with tempfile.TemporaryDirectory() as tmp:
        face = os.path.join(tmp, "nilo.png")
        subprocess.run([BLENDER, "-b", "--factory-startup", "-P", os.path.abspath(__file__), "--", "--render", face],
                       check=True, stdout=subprocess.DEVNULL)
        compose(face)
