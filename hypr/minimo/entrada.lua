-- SPDX-License-Identifier: MIT
-- Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
-- Entrada: distribución del sistema, Bloq Num activo, foco sigue al puntero, touchpad natural.

hl.config({
	input = {
		kb_layout = "us",             -- teclado físico en inglés (US)
		kb_variant = "altgr-intl",    -- Alt Derecho + n = ñ; vocales = áéíóú (sin dead keys normales)
		numlock_by_default = true,
		follow_mouse = 1,             -- el foco sigue al puntero sin necesidad de clic
		touchpad = {
			tap_to_click = true,
			natural_scroll = true,
			disable_while_typing = true,   -- la palma no mueve el puntero mientras escribís
			clickfinger_behavior = true,   -- clic con dos dedos = clic derecho (como en macOS)
			drag_lock = true,              -- arrastrar con toque: levantar el dedo un instante no suelta
		},
	},
	gestures = {
		workspace_swipe_distance = 260,          -- recorrido más corto: menos esfuerzo
		workspace_swipe_cancel_ratio = 0.25,     -- un desliz corto que no llega se cancela suave
		workspace_swipe_min_speed_to_force = 20, -- un golpe rápido cambia aunque sea corto
		workspace_swipe_forever = true,          -- sin soltar, sigue pasando escritorios
	},
})

-- Tres dedos en horizontal: cambiar de escritorio.
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

-- Tres dedos arriba/abajo: abrir y cerrar la vista de ventanas de Minimo OS.
local overview_ipc = "qs -p " .. os.getenv("HOME") .. "/Proyectos/minimo-os/minimo-shell ipc call overview "
hl.gesture({
	fingers = 3,
	direction = "up",
	action = {
		finish = function()
			hl.exec_cmd(overview_ipc .. "open")
		end,
	},
})
hl.gesture({
	fingers = 3,
	direction = "down",
	action = {
		finish = function()
			hl.exec_cmd(overview_ipc .. "close")
		end,
	},
})

-- Desactivar el panel táctil del mando PS4 (Bluetooth y USB) como ratón del escritorio:
-- evita que mueva el cursor o envíe clics al escritorio en GeForce NOW/juegos,
-- manteniendo intacto el botón del panel táctil en el gamepad (/dev/input/js0).
hl.device({
	name = "wireless-controller-touchpad",
	enabled = false,
})
hl.device({
	name = "sony-interactive-entertainment-wireless-controller-touchpad",
	enabled = false,
})
