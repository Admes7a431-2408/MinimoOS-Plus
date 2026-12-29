#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
# Lista los fondos de tipo "video" y "scene" que el usuario ya tiene del Workshop de Wallpaper Engine
# (app 431960 de Steam). Solo lee; no copia ni modifica nada. Una línea por fondo:
#   título<TAB>ruta<TAB>vista previa (vacía si no hay)<TAB>tipo (video|scene)
# Ruta: el archivo de video, o el project.json del scene (lo reproduce wpe-run.py).
import json, os, re, struct, sys

APP = "431960"
EXT = {"mp4", "webm", "mkv", "mov", "gif"}   # lo mismo que LiveWallpaper.extensions


def read_scene_json(base_real, raw_file):
    p = inside(base_real, raw_file)
    if p:
        try:
            with open(p, encoding="utf-8", errors="replace") as f:
                return json.load(f)
        except (OSError, ValueError):
            return None
    stem = os.path.splitext(raw_file)[0]
    targets = {raw_file.lower(), "scene.json"}
    for pkg_name in (stem + ".pkg", "scene.pkg"):
        pkg = inside(base_real, pkg_name)
        if not pkg:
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


def scene_supported(base_real, raw_file):
    # linux-wallpaperengine aborta si orthogonalprojection es null (escenas 3D en perspectiva).
    # Si no se puede leer scene.json (p. ej. formato distinto), no bloqueamos (fail-open).
    sc = read_scene_json(base_real, raw_file)
    if not isinstance(sc, dict):
        return True
    gen = sc.get("general")
    if isinstance(gen, dict) and "orthogonalprojection" in gen and gen["orthogonalprojection"] is None:
        return False
    return True


def libraries():
    home = os.path.expanduser("~")
    roots = [home + "/.local/share/Steam", home + "/.steam/steam",
             home + "/.var/app/com.valvesoftware.Steam/.local/share/Steam"]
    for r in list(roots):
        try:
            with open(r + "/config/libraryfolders.vdf", encoding="utf-8", errors="replace") as f:
                roots += re.findall(r'"path"\s+"([^"]+)"', f.read())
        except OSError:
            pass
    seen, out = set(), []
    for r in roots:
        d = os.path.realpath(os.path.join(r, "steamapps", "workshop", "content", APP))
        if d not in seen and os.path.isdir(d):
            seen.add(d)
            out.append(d)
    return out


def inside(base_real, rel):
    if not isinstance(rel, str) or not rel:
        return ""
    cand = os.path.realpath(os.path.join(base_real, rel))
    return cand if cand.startswith(base_real + os.sep) and os.path.isfile(cand) else ""


def main():
    stats = "--stats" in sys.argv[1:]
    items = []
    skipped = 0
    for lib in libraries():
        for name in os.listdir(lib):
            base = os.path.join(lib, name)
            base_real = os.path.realpath(base)
            try:
                with open(os.path.join(base, "project.json"), encoding="utf-8", errors="replace") as f:
                    p = json.load(f)
            except (OSError, ValueError):
                continue
            kind = str(p.get("type", "")).lower() if isinstance(p, dict) else ""
            if kind not in ("video", "scene"):
                if kind in ("web", "application"):
                    skipped += 1
                continue
            fn = p.get("file")
            if kind == "scene":
                raw = fn if isinstance(fn, str) and fn else "scene.json"
                stem = os.path.splitext(raw)[0]
                if not (inside(base_real, raw) or inside(base_real, stem + ".pkg") or inside(base_real, "scene.pkg")):
                    continue
                if not scene_supported(base_real, raw):
                    skipped += 1
                    continue
                path = inside(base_real, "project.json")
            else:
                if not isinstance(fn, str) or fn.rsplit(".", 1)[-1].lower() not in EXT:
                    continue
                path = inside(base_real, fn)
            if not path:
                continue
            prev = inside(base_real, p.get("preview"))
            title = re.sub(r"\s+", " ", str(p.get("title") or name)).strip() or name
            items.append((title, path, prev, kind))
    for title, path, prev, kind in sorted(items, key=lambda t: t[0].lower()):
        sys.stdout.write(title + "\t" + path + "\t" + prev + "\t" + kind + "\n")
    if stats and skipped > 0:
        sys.stdout.write(f"#skipped\t{skipped}\n")


if __name__ == "__main__":
    main()
