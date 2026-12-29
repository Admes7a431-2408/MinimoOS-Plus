#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
# Lanza un scene del Workshop de Wallpaper Engine con linux-wallpaperengine (opcional, AUR) como
# fondo del escritorio: uso `wpe-run.py [--scaling fill|fit|stretch] [--keep-widgets] <.../project.json> <pantalla>...`.
# Hace `exec`: el PID pasa a ser el del motor, así Minimo lo pausa (SIGSTOP/SIGCONT) y lo detiene directo.
# FPS: 15 para los de pixel art (no ganan nada con más), 30 para el resto. Sin audio ni captura de audio.
# Por defecto escala en modo fill con bordes limpios (--clamp border) y apaga propiedades booleanas
# de widgets (relojes, fechas, reproductor multimedia, barras de audio) que suelen fallar en Linux.
import json, os, re, signal, struct, sys, time

PIXEL_ART_FPS, DEFAULT_FPS = 15, 30
SCALINGS = ("fill", "fit", "stretch")
WIDGET_RE = re.compile(
    r"(?:clock|date|(?<!day)(?<!night)(?<!real)time|calendar|weather|show_?day|"
    r"media\s*player|music|song|track|spotify|audio\s*(?:bar|vis|spec|resp)|visualizer|spectrum|fps\s*counter)",
    re.IGNORECASE,
)
TEXT_WIDGET_RE = re.compile(
    r"(?:clock|date|d\s*a\s*y|time|vhs|vcr|calendar|weather|media|music|song|artist|album|spotify|audio|часы|时钟|日期)",
    re.IGNORECASE,
)


def fps_for(project):
    tags = project.get("tags") if isinstance(project, dict) else None
    tags = [str(t).strip().lower() for t in tags] if isinstance(tags, list) else []
    return PIXEL_ART_FPS if "pixel art" in tags else DEFAULT_FPS


def widget_props(project):
    gen = project.get("general") if isinstance(project, dict) else None
    props = gen.get("properties") if isinstance(gen, dict) else None
    if not isinstance(props, dict):
        return []
    out = []
    for k, v in sorted(props.items()):
        if not isinstance(v, dict) or v.get("type") != "bool" or v.get("value") is not True:
            continue
        haystack = f"{k} {v.get('text', '')}"
        if WIDGET_RE.search(haystack):
            out.append(k)
    return out


def read_scene_json(base, project):
    raw = str(project.get("file") or "scene.json") if isinstance(project, dict) else "scene.json"
    direct = os.path.realpath(os.path.join(base, raw))
    if direct.startswith(base + os.sep) and os.path.isfile(direct):
        try:
            with open(direct, encoding="utf-8", errors="replace") as f:
                return json.load(f)
        except (OSError, ValueError):
            return None
    stem = os.path.splitext(raw)[0]
    targets = {raw.lower(), "scene.json"}
    for pkg_name in (stem + ".pkg", "scene.pkg"):
        pkg = os.path.realpath(os.path.join(base, pkg_name))
        if not pkg.startswith(base + os.sep) or not os.path.isfile(pkg):
            continue
        try:
            with open(pkg, "rb") as f:
                hdr = f.read(4)
                if len(hdr) < 4:
                    continue
                vlen = struct.unpack("<I", hdr)[0]
                if vlen > 64:
                    continue
                f.read(vlen)
                cnt_b = f.read(4)
                if len(cnt_b) < 4:
                    continue
                count = struct.unpack("<I", cnt_b)[0]
                if count > 10000:
                    continue
                entries = []
                for _ in range(count):
                    nlen = struct.unpack("<I", f.read(4))[0]
                    if nlen > 1024:
                        raise ValueError("bad entry")
                    fname = f.read(nlen).decode("utf-8", errors="replace")
                    offset, size = struct.unpack("<II", f.read(8))
                    entries.append((fname, offset, size))
                start = f.tell()
                for fname, offset, size in entries:
                    if fname.lower() in targets and size <= 20 * 1024 * 1024:
                        f.seek(start + offset)
                        return json.loads(f.read(size).decode("utf-8", errors="replace"))
        except (OSError, ValueError, struct.error):
            continue
    return None


def widget_skip_objects(base, project, hidden_props):
    # Algunos scenes ocultan textos con SceneScript (alpha.script) o con una propiedad que no existe
    # en project.json; --set-property no llega ahí, pero --render-debug skip-object=<id> sí los salta.
    sc = read_scene_json(base, project)
    if not isinstance(sc, dict):
        return []
    objs = sc.get("objects")
    if not isinstance(objs, list):
        return []
    props = ((project.get("general") or {}).get("properties")) if isinstance(project, dict) else {}
    props = props if isinstance(props, dict) else {}
    hidden = set(hidden_props)
    by_id = {o.get("id"): o for o in objs if isinstance(o, dict) and isinstance(o.get("id"), int)}

    def already_hidden(o):
        cur, seen = o, set()
        while isinstance(cur, dict):
            vis = cur.get("visible")
            if vis is False:
                return True
            if isinstance(vis, dict) and "user" in vis:
                u = vis.get("user")
                uname = u.get("name") if isinstance(u, dict) else (u if isinstance(u, str) else None)
                if uname and (uname in hidden or (uname in props and isinstance(props[uname], dict) and props[uname].get("value") is False)):
                    return True
            pid = cur.get("parent")
            if pid is None or pid in seen:
                break
            seen.add(pid)
            cur = by_id.get(pid)
        return False

    ids = []
    for o in objs:
        if not isinstance(o, dict) or not isinstance(o.get("id"), int):
            continue
        if "text" not in o and not o.get("font"):
            continue
        if already_hidden(o):
            continue
        bits = [str(o.get("name") or "")]
        vis = o.get("visible")
        if isinstance(vis, dict) and isinstance(vis.get("user"), str):
            bits.append(vis["user"])
        alpha = o.get("alpha")
        if isinstance(alpha, dict) and isinstance(alpha.get("script"), str):
            bits.append(alpha["script"])
        txt = o.get("text")
        if isinstance(txt, dict) and isinstance(txt.get("script"), str):
            bits.append(txt["script"])
        if TEXT_WIDGET_RE.search(" ".join(bits)):
            ids.append(o["id"])
    return sorted(set(ids))


def build(project_json, screens, scaling="fill", hide_widgets=True):
    base = os.path.dirname(os.path.realpath(project_json))
    try:
        with open(os.path.join(base, "project.json"), encoding="utf-8", errors="replace") as f:
            project = json.load(f)
    except (OSError, ValueError):
        project = {}
    mode = scaling if scaling in SCALINGS else "fill"
    argv = ["linux-wallpaperengine"]
    for s in screens:
        argv += ["--screen-root", s, "--bg", base, "--scaling", mode, "--clamp", "border"]
    argv += ["--layer", "background", "--fps", str(fps_for(project)), "--silent",
             "--no-audio-processing", "--no-fullscreen-pause", "--disable-mouse"]
    if hide_widgets:
        hidden = widget_props(project)
        for k in hidden:
            argv += ["--set-property", f"{k}=0"]
        for oid in widget_skip_objects(base, project, hidden):
            argv += ["--render-debug", f"skip-object={oid}"]
    return argv


def parse_args(args):
    scaling = "fill"
    hide_widgets = True
    pos = []
    i = 0
    while i < len(args):
        a = args[i]
        if a == "--scaling" and i + 1 < len(args):
            scaling = args[i + 1]
            i += 2
        elif a == "--keep-widgets":
            hide_widgets = False
            i += 1
        elif a == "--hide-widgets":
            hide_widgets = True
            i += 1
        else:
            pos.append(a)
            i += 1
    return scaling, hide_widgets, pos


def pidfile_path():
    rt = os.environ.get("XDG_RUNTIME_DIR")
    if rt and os.path.isdir(rt):
        return os.path.join(rt, "minimo-wpe.pid")
    return f"/tmp/minimo-wpe-{os.getuid()}.pid"


def _is_wpe_pid(pid):
    try:
        with open(f"/proc/{pid}/comm", encoding="utf-8", errors="replace") as f:
            if "linux-wallpaper" in f.read():
                return True
    except OSError:
        return False
    try:
        with open(f"/proc/{pid}/cmdline", "rb") as f:
            if b"linux-wallpaperengine" in f.read():
                return True
    except OSError:
        return False
    return False


def _mpv_sock_arg():
    rt = os.environ.get("XDG_RUNTIME_DIR")
    if not (rt and os.path.isdir(rt)):
        rt = f"/run/user/{os.getuid()}"
    return f"input-ipc-server={os.path.join(rt, 'minimo-wallpaper.sock')}".encode()


def _find_mpvpaper_pids(uid, needle):
    pids = []
    for entry in os.listdir("/proc"):
        if not entry.isdigit():
            continue
        pid = int(entry)
        if pid == os.getpid():
            continue
        try:
            if os.stat(f"/proc/{pid}").st_uid != uid:
                continue
            with open(f"/proc/{pid}/cmdline", "rb") as f:
                cmd = f.read()
        except OSError:
            continue
        if b"mpvpaper" in cmd and needle in cmd:
            pids.append(pid)
    return pids


def _stop_mpvpaper():
    uid = os.getuid()
    needle = _mpv_sock_arg()
    pids = _find_mpvpaper_pids(uid, needle)
    if not pids:
        return
    for pid in pids:
        try:
            os.kill(pid, signal.SIGTERM)
        except OSError:
            pass
    deadline = time.monotonic() + 1.5
    remaining = pids
    while remaining and time.monotonic() < deadline:
        alive = []
        for pid in remaining:
            try:
                os.kill(pid, 0)
                alive.append(pid)
            except OSError:
                pass
        remaining = alive
        if remaining:
            time.sleep(0.05)
    for pid in remaining:
        try:
            if pid in _find_mpvpaper_pids(uid, needle):
                os.kill(pid, signal.SIGKILL)
        except OSError:
            pass


def stop_previous_wpe(path):
    _stop_mpvpaper()
    try:
        with open(path, encoding="utf-8") as f:
            old_pid = int(f.read().strip())
    except (OSError, ValueError):
        return
    if old_pid <= 0 or old_pid == os.getpid() or not _is_wpe_pid(old_pid):
        return
    for sig in (signal.SIGCONT, signal.SIGTERM):
        try:
            os.kill(old_pid, sig)
        except OSError:
            return
    deadline = time.monotonic() + 1.5
    while time.monotonic() < deadline:
        try:
            os.kill(old_pid, 0)
        except OSError:
            return
        time.sleep(0.05)
    try:
        if _is_wpe_pid(old_pid):
            os.kill(old_pid, signal.SIGKILL)
    except OSError:
        pass


def write_pidfile(path):
    tmp = f"{path}.tmp.{os.getpid()}"
    try:
        with open(tmp, "w", encoding="utf-8") as f:
            f.write(f"{os.getpid()}\n")
        os.replace(tmp, path)
    except OSError:
        try:
            os.unlink(tmp)
        except OSError:
            pass


if __name__ == "__main__":
    scaling, hide_widgets, pos = parse_args(sys.argv[1:])
    if len(pos) < 2:
        sys.exit("uso: wpe-run.py [--scaling fill|fit|stretch] [--keep-widgets] <project.json> <pantalla>...")
    argv = build(pos[0], pos[1:], scaling=scaling, hide_widgets=hide_widgets)
    pfile = pidfile_path()
    stop_previous_wpe(pfile)
    write_pidfile(pfile)
    os.execvp(argv[0], argv)
