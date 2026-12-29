-- SPDX-License-Identifier: MIT
-- Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
-- Atajos de teclado de Minimo OS. Super es la tecla principal.

local bind, dsp = hl.bind, hl.dsp
local qs = "qs -p " .. os.getenv("HOME") .. "/Proyectos/minimo-os/minimo-shell ipc call "

-- Aplicaciones y shell
bind("SUPER + Return", dsp.exec_cmd("ghostty"))
bind("SUPER + E", dsp.exec_cmd("dolphin"))
bind("SUPER + comma", dsp.exec_cmd(qs .. "settings toggle"))
bind("CTRL + ALT + B", dsp.exec_cmd(qs .. "island toggle"))   -- abre la isla; si ya está abierta, la cierra
-- Ayuda: todos los atajos (Super + F1 o Super + /)
bind("SUPER + F1", dsp.exec_cmd(qs .. "settings section atajos"))
bind("SUPER + slash", dsp.exec_cmd(qs .. "settings section atajos"))
-- Avisos: No molestar y descartar todos
bind("SUPER + N", dsp.exec_cmd(qs .. "notifs dnd"))
bind("SUPER + SHIFT + N", dsp.exec_cmd(qs .. "notifs clear"))
bind("SUPER + SHIFT + R", dsp.exec_cmd(qs .. "recorder toggle"))

-- Sesión
bind("SUPER + SHIFT + E", dsp.exit())
bind("SUPER + SHIFT + P", dsp.dpms({ action = "toggle" }))
-- Apagar pantalla (DPMS): todo sigue andando; se enciende con el mouse o una tecla
bind("SUPER + SHIFT + M", dsp.exec_cmd(os.getenv("HOME") .. "/Proyectos/minimo-os/minimo-shell/scripts/pantalla-off.sh"))

-- Volumen y música (funcionan también con la pantalla bloqueada)
local fijo, repite = { locked = true }, { locked = true, repeating = true }
bind("XF86AudioRaiseVolume", dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 3%+; " .. qs .. "laptop volume sink"), repite)
bind("XF86AudioLowerVolume", dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 3%-; " .. qs .. "laptop volume sink"), repite)
bind("XF86AudioMute", dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle; " .. qs .. "laptop volume sink"), fijo)
bind("XF86AudioMicMute", dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle; " .. qs .. "laptop volume mic"), fijo)
bind("XF86AudioPlay", dsp.exec_cmd("playerctl play-pause"), fijo)
bind("XF86AudioPause", dsp.exec_cmd("playerctl play-pause"), fijo)
bind("XF86AudioNext", dsp.exec_cmd("playerctl next"), fijo)
bind("XF86AudioPrev", dsp.exec_cmd("playerctl previous"), fijo)

-- Capturas (en ~/Imágenes/Capturas y al portapapeles; aviso con miniatura)
local shot = os.getenv("HOME") .. "/Proyectos/minimo-os/minimo-shell/scripts/screenshot.sh "
bind("Print", dsp.exec_cmd(shot .. "area"))
bind("CTRL + Print", dsp.exec_cmd(shot .. "full"))

-- Ventanas
bind("SUPER + Q", dsp.window.close())
bind("SUPER + F", dsp.window.float({ action = "toggle" }))
bind("SUPER + SHIFT + F", dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
bind("SUPER + CTRL + F", dsp.window.fullscreen({ mode = "maximized", action = "toggle" }))
bind("SUPER + W", dsp.group.toggle())
bind("SUPER + R", dsp.layout("togglesplit"))
bind("SUPER + bracketleft", dsp.layout("preselect l"))
bind("SUPER + bracketright", dsp.layout("preselect r"))
bind("SUPER + Home", dsp.focus({ window = "first" }))
bind("SUPER + End", dsp.focus({ window = "last" }))

-- Mover/redimensionar con el mouse (Super + clic izquierdo/derecho)
bind("SUPER + mouse:272", dsp.window.drag(), { mouse = true, description = "Mover ventana" })
bind("SUPER + mouse:273", dsp.window.resize(), { mouse = true, description = "Redimensionar ventana" })

-- Foco entre ventanas: exclusivamente Super + flechas
for _, t in ipairs({ { "left", "l" }, { "down", "d" }, { "up", "u" }, { "right", "r" } }) do
	bind("SUPER + " .. t[1], dsp.focus({ direction = t[2] }))
end

-- Mover, redimensionar y mover a monitor: flechas o h/j/k/l
local r = { repeating = true }
local dirs = {
	left  = { d = "l", rx = -100, ry = 0 },
	down  = { d = "d", rx = 0,    ry = 100 },
	up    = { d = "u", rx = 0,    ry = -100 },
	right = { d = "r", rx = 100,  ry = 0 },
	H     = { d = "l", rx = -100, ry = 0 },
	J     = { d = "d", rx = 0,    ry = 100 },
	K     = { d = "u", rx = 0,    ry = -100 },
	L     = { d = "r", rx = 100,  ry = 0 },
}
for tecla, v in pairs(dirs) do
	bind("SUPER + ALT + " .. tecla, dsp.window.move({ direction = v.d }))
	bind("SUPER + SHIFT + " .. tecla, dsp.window.resize({ x = v.rx, y = v.ry, relative = true }), r)
	bind("SUPER + SHIFT + CTRL + " .. tecla, dsp.window.move({ monitor = v.d }))
end

-- Escritorios: anterior/siguiente (relativo, incluye escritorios vacíos)
for _, t in ipairs({ { "Page_Down", "m+1" }, { "Page_Up", "m-1" } }) do
	local k, ws = t[1], t[2]
	bind("SUPER + " .. k, dsp.focus({ workspace = ws }))
	bind("SUPER + SHIFT + " .. k, dsp.window.move({ workspace = ws }))
end
bind("CTRL + SUPER + left", dsp.focus({ workspace = "m-1" }))
bind("CTRL + SUPER + right", dsp.focus({ workspace = "m+1" }))
bind("SUPER + mouse_down", dsp.focus({ workspace = "m+1" }))
bind("SUPER + mouse_up", dsp.focus({ workspace = "m-1" }))
bind("SUPER + CTRL + mouse_down", dsp.window.move({ workspace = "m+1" }))
bind("SUPER + CTRL + mouse_up", dsp.window.move({ workspace = "m-1" }))

-- Doble monitor: cambiar foco, mover ventana e intercambiar escritorios entre monitores
bind("SUPER + ALT + left", dsp.focus({ monitor = "l" }))
bind("SUPER + ALT + right", dsp.focus({ monitor = "r" }))
bind("SUPER + ALT + SHIFT + left", dsp.window.move({ monitor = "l" }))
bind("SUPER + ALT + SHIFT + right", dsp.window.move({ monitor = "r" }))
bind("SUPER + ALT + S", dsp.exec_cmd("hyprctl dispatch swapactiveworkspaces eDP-1 HDMI-A-1"))

-- Escritorios 1–9
for i = 1, 9 do
	bind("SUPER + " .. i, dsp.focus({ workspace = tostring(i) }))
	bind("SUPER + SHIFT + " .. i, dsp.window.move({ workspace = tostring(i) }))
end

-- Laptop: teclas de brillo (brillo real con brightnessctl si hay retroiluminación; si no,
-- el brillo por software de Minimo) y tapa (con monitor externo apaga la pantalla interna;
-- sin él bloquea con hyprlock si está instalado; la suspensión la decide systemd).
bind("XF86MonBrightnessUp", dsp.exec_cmd(qs .. "laptop brightness up"), repite)
bind("XF86MonBrightnessDown", dsp.exec_cmd(qs .. "laptop brightness down"), repite)
bind("switch:on:Lid Switch", dsp.exec_cmd(qs .. "laptop lid close"), fijo)
bind("switch:off:Lid Switch", dsp.exec_cmd(qs .. "laptop lid open"), fijo)
