#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
"""Escritorios por monitor sin huecos fantasma:
- Nunca deja persistentes escritorios vacíos solo porque otro monitor tenga un ID mayor
  (p. ej. HDMI-A-1 en el escritorio 6 ya no fuerza vacíos 2..5 en eDP-1).
- En un solo monitor (p. ej. tras desconectar el HDMI), Hyprland ya reúne todos los
  escritorios con ventanas; aquí solo se mantienen sin persistencia los vacíos.
"""
import json, subprocess

def hypr(*a):
    return subprocess.run(["hyprctl", *a], capture_output=True, text=True, timeout=3).stdout

try:
    wss = json.loads(hypr("workspaces", "-j"))
    mons = json.loads(hypr("monitors", "-j"))
except Exception:
    raise SystemExit(0)

# Active workspace id per monitor
active_ids = {m["name"]: m.get("activeWorkspace", {}).get("id", 0) for m in mons}

# Group positive workspaces by monitor
by_mon = {}
for w in wss:
    wid = w.get("id", 0)
    if wid <= 0:
        continue
    mname = w.get("monitor", "")
    by_mon.setdefault(mname, []).append(w)

lua = []
for mname, mwss in by_mon.items():
    act = active_ids.get(mname, 0)
    for w in mwss:
        wid = w["id"]
        # Occupied or active workspaces are naturally kept alive by Hyprland.
        # Clear persistent=true on all empty ones so no ghost dots linger across monitors.
        has_wins = w.get("windows", 0) > 0
        if not has_wins and wid != act:
            lua.append('hl.workspace_rule({workspace="%d",persistent=false})' % wid)

if lua:
    hypr("eval", "; ".join(lua))
