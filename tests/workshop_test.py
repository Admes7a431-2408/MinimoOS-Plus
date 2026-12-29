#!/usr/bin/env python3
# python3 tests/workshop_test.py — workshop-videos.py (listado) y wpe-run.py (comando del motor)
# con una carpeta de Workshop falsa en un HOME temporal.
import json, os, subprocess, sys, tempfile, importlib.util
HERE = os.path.dirname(os.path.realpath(__file__))
SC = os.path.join(HERE, "..", "minimo-shell", "scripts")
home = tempfile.mkdtemp()
ws = os.path.join(home, ".local/share/Steam/steamapps/workshop/content/431960")

def item(id, project, files=()):
    d = os.path.join(ws, id); os.makedirs(d)
    json.dump(project, open(os.path.join(d, "project.json"), "w"))
    for f in files: open(os.path.join(d, f), "w").write("x")

item("1", {"type": "Video", "title": "Un  video", "file": "a.mp4", "preview": "p.gif", "tags": ["Pixel art"]}, ["a.mp4", "p.gif"])
item("2", {"type": "scene", "title": "Escena", "file": "scene.json", "preview": "../../x.gif",
           "general": {"properties": {
               "showclock": {"type": "bool", "text": "Show Clock", "value": True},
               "showday": {"type": "bool", "text": "Show Day", "value": True},
               "audiobars": {"type": "bool", "text": "Audio Bars", "value": True},
               "mediaplayer1": {"type": "bool", "text": "Media Player 1", "value": True},
               "fogonoff": {"type": "bool", "text": "Fog ON/OFF", "value": True},
               "daytime": {"type": "bool", "text": "Daytime", "value": True},
               "dateandclock": {"type": "bool", "text": "Date and Clock", "value": False},
           }}}, ["scene.pkg"])
item("3", {"type": "web", "title": "Web", "file": "index.html"}, ["index.html"])
item("4", {"type": "video", "title": "Roto", "file": "falta.mp4"})
item("5", {"type": "video", "title": "Escape", "file": "../1/a.mp4"}, [])
item("6", {"type": "scene", "title": "Sin datos", "file": "scene.json"})
item("7", {"type": "scene", "title": "Gif escena", "file": "gifscene.json"}, ["gifscene.pkg"])
item("8", {"type": "application", "title": "App", "file": "app.exe"}, ["app.exe"])
item("9", {"type": "scene", "title": "Escena 3D sin ortho", "file": "scene.json"}, [])
json.dump({"general": {"orthogonalprojection": None}, "objects": []}, open(os.path.join(ws, "9", "scene.json"), "w"))
item("10", {"type": "scene", "title": "Escena script widget", "file": "scene.json",
            "general": {"properties": {"showclock": {"type": "bool", "text": "Show Clock", "value": True}}}}, [])
json.dump({
    "general": {"orthogonalprojection": {"width": 1920, "height": 1080}},
    "objects": [
        {"id": 10, "name": "Clock", "text": {"value": "00:00"}, "alpha": {"script": "return engine.userProperties.showclock ? 1 : 0;", "value": 1.0}},
        {"id": 11, "name": "VHS Time and Date", "text": {"value": "1999"}, "visible": {"user": "missing_prop", "value": True}},
        {"id": 12, "name": "Hidden Clock", "text": {"value": "00:00"}, "visible": {"user": "showclock", "value": True}},
        {"id": 13, "name": "Logo decorativo", "text": {"value": "Studio"}},
    ],
}, open(os.path.join(ws, "10", "scene.json"), "w"))

out = subprocess.run([sys.executable, "-I", os.path.join(SC, "workshop-videos.py")], capture_output=True, text=True,
                     env=dict(os.environ, HOME=home)).stdout.splitlines()
rows = [l.split("\t") for l in out]
out_stats = subprocess.run([sys.executable, "-I", os.path.join(SC, "workshop-videos.py"), "--stats"], capture_output=True, text=True,
                           env=dict(os.environ, HOME=home)).stdout.splitlines()
res = []
def case(n, c): res.append(c); print(("OK   " if c else "FALLA"), n)
case("solo video y scene válidos (incl. gifscene.pkg; web, app, 3D sin ortho, roto, escape y scene sin datos se descartan)",
     [r[0] for r in rows] == ["Escena", "Escena script widget", "Gif escena", "Un video"])
case("--stats reporta fondos web/application/3D omitidos sin alterar la salida normal",
     out_stats[-1] == "#skipped\t3" and len(out_stats) == len(out) + 1)
case("scene: ruta = project.json, tipo scene", rows[0][1] == os.path.join(ws, "2", "project.json") and rows[0][3] == "scene")
case("scene con gifscene.pkg se acepta igual", rows[2][1] == os.path.join(ws, "7", "project.json") and rows[2][3] == "scene")
case("vista previa fuera de la carpeta se ignora", rows[0][2] == "")
case("video: archivo, vista previa y tipo", rows[3][1].endswith("/1/a.mp4") and rows[3][2].endswith("/1/p.gif") and rows[3][3] == "video")
case("título con espacios repetidos se normaliza", rows[3][0] == "Un video")

spec = importlib.util.spec_from_file_location("wpe", os.path.join(SC, "wpe-run.py")); wpe = importlib.util.module_from_spec(spec); spec.loader.exec_module(wpe)
a = wpe.build(os.path.join(ws, "1", "project.json"), ["DP-3", "HDMI-A-1"])
case("pixel art → 15 fps", a[a.index("--fps") + 1] == "15")
b = wpe.build(os.path.join(ws, "2", "project.json"), ["DP-3"])
case("sin etiqueta → 30 fps", b[b.index("--fps") + 1] == "30")
case("cada --screen-root lleva --bg <carpeta> --scaling fill --clamp border, capa background, sin audio ni audio-processing",
     a[:17] == ["linux-wallpaperengine",
                "--screen-root", "DP-3", "--bg", os.path.join(ws, "1"), "--scaling", "fill", "--clamp", "border",
                "--screen-root", "HDMI-A-1", "--bg", os.path.join(ws, "1"), "--scaling", "fill", "--clamp", "border"]
     and a[a.index("--layer") + 1] == "background" and "--silent" in a and "--no-audio-processing" in a)
case("widgets activos se apagan con --set-property=0 sin tocar efectos normales ni los ya apagados",
     [b[i + 1] for i, x in enumerate(b) if x == "--set-property"] == ["audiobars=0", "mediaplayer1=0", "showclock=0", "showday=0"])
d = wpe.build(os.path.join(ws, "10", "project.json"), ["DP-3"])
case("widgets con alpha.script o propiedad ausente se saltan con --render-debug skip-object=<id> sin tocar texto decorativo ni ya ocultos",
     [d[i + 1] for i, x in enumerate(d) if x == "--render-debug"] == ["skip-object=10", "skip-object=11"])
c = wpe.build(os.path.join(ws, "10", "project.json"), ["DP-3"], scaling="fit", hide_widgets=False)
case("scaling=fit y hide_widgets=False respeta ambos parámetros",
     c[5:9] == ["--scaling", "fit", "--clamp", "border"] and "--set-property" not in c and "--render-debug" not in c)
case("parse_args reconoce --scaling y --keep-widgets",
     wpe.parse_args(["--scaling", "stretch", "--keep-widgets", "/p/project.json", "DP-3"]) == ("stretch", False, ["/p/project.json", "DP-3"]))
sys.exit(0 if all(res) else 1)
