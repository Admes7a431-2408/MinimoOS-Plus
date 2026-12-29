-- SPDX-License-Identifier: MIT
-- Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
-- Reglas de ventanas y capas.

local function flotar(clase) hl.window_rule({ match = { class = clase }, float = true }) end
local function mosaico(clase) hl.window_rule({ match = { class = clase }, tile = true }) end

-- Utilidades pequeñas que se ven mejor flotando.
for _, c in ipairs({
	"^(org\\.gnome\\.Calculator)$", "^(gnome-calculator)$", "^(galculator)$",
	"^(blueman-manager)$", "^(org\\.gnome\\.Nautilus)$", "^(xdg-desktop-portal)$", "^(zoom)$",
}) do flotar(c) end

-- Dolphin (Super + E): siempre flotante y centrado; tamaño proporcional solo en la ventana principal
-- para que los diálogos (copiar, propiedades, confirmar) mantengan su tamaño natural.
hl.window_rule({
	match = { class = "^(org\\.kde\\.dolphin|dolphin)$" },
	float = true,
	center = true,
})
hl.window_rule({
	match = {
		class = "^(org\\.kde\\.dolphin|dolphin)$",
		title = "([—-]\\s*Dolphin|^Dolphin)$",
	},
	size = { "monitor_w*0.65", "monitor_h*0.72" },
})

-- Paneles de configuración y terminales que conviene acomodar en mosaico.
for _, c in ipairs({
	"^(org\\.wezfurlong\\.wezterm)$", "^(gnome-control-center)$", "^(pavucontrol)$", "^(nm-connection-editor)$",
}) do mosaico(c) end

hl.window_rule({ match = { class = "^(org\\.gnome\\.)" }, rounding = 12 })
-- Diálogo de contraseña (hyprpolkitagent): flotante, centrado y con el radio de las tarjetas de Minimo
-- (sus colores salen de hypr/hyprtoolkit/*.conf).
hl.window_rule({ match = { class = "^(hyprpolkitagent)$" }, float = true, center = true, rounding = 20 })
hl.window_rule({ match = { class = "^(firefox|zen)$", title = "^(Picture-in-Picture)$" }, float = true })

-- Ventanas emergentes de navegadores (popups de login / Antigravity) y diálogos de autenticación.
require("minimo.popups_login")
hl.window_rule({ match = { class = "^(steam)$", title = "^(notificationtoasts)" }, no_initial_focus = true, pin = true })

-- GeForce NOW: evitar blur, sombras y animaciones para minimizar carga en la iGPU y micro-tirones.
hl.window_rule({
	match = { class = "^(GeForceNOW|chrome-play\\.geforcenow\\.com)$" },
	no_blur = true,
	no_shadow = true,
	no_anim = true,
	opaque = true,
	rounding = 0,
})

-- Capas de la shell de Minimo: sin animación de Hyprland (la shell anima sola).
hl.layer_rule({ match = { namespace = "^(quickshell)$" }, no_anim = true })
hl.layer_rule({ match = { namespace = "^minimo-.*" }, no_anim = true })

-- Doble monitor: escritorios 1–5 fijados al portátil (eDP-1) y 6–9 al externo (HDMI-A-1).
for i = 1, 5 do
	hl.workspace_rule({ workspace = tostring(i), monitor = "eDP-1", default = (i == 1) })
end
for i = 6, 9 do
	hl.workspace_rule({ workspace = tostring(i), monitor = "HDMI-A-1", default = (i == 6) })
end

