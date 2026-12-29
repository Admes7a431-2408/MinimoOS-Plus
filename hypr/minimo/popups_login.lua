-- SPDX-License-Identifier: MIT
-- Ventanas emergentes de navegadores y diálogos de autenticación.
--
-- Lógica instantánea (0 ms, sin depender de títulos):
-- 1. Si en el workspace actual hay una ventana de Antigravity, toda nueva
--    ventana de navegador nace flotante y centrada (560x680).
-- 2. En cualquier otro workspace, la 1.ª ventana del navegador abre normal en
--    mosaico; a partir de la 2.ª ventana del mismo navegador en ese workspace,
--    nace flotante y centrada (560x680).
-- 3. Para pasar manualmente una ventana flotante a mosaico: Super + F.

-- Capa 1: Diálogos nativos de autenticación del sistema.
for _, clase in ipairs({
	"^(gcr-prompter)$",
	"^(pinentry-gtk.*)$",
	"^(pinentry-qt.*)$",
	"^(pinentry-gnome3)$",
	"^(xdg-desktop-portal-gtk)$",
}) do
	hl.window_rule({ match = { class = clase }, float = true, center = true, rounding = 20 })
end

-- Capa 2: Regla instantánea para ventanas nuevas de navegadores.
local NAVEGADORES = {
	["zen"] = true,
	["zen-browser"] = true,
	["zen-beta"] = true,
	["zen-alpha"] = true,
	["firefox"] = true,
	["chromium"] = true,
	["google-chrome"] = true,
	["brave-browser"] = true,
	["vivaldi-stable"] = true,
}

local POPUP_W, POPUP_H = 560, 680

local function convertir_a_popup(win)
	hl.dispatch(hl.dsp.window.float({ action = "set", window = win }))
	hl.dispatch(hl.dsp.window.resize({ x = POPUP_W, y = POPUP_H, window = win }))
	hl.dispatch(hl.dsp.window.center())
end

hl.on("window.open", function(win)
	if not win or win.floating then return end

	local clase = (win.class and win.class ~= "" and win.class or win.initial_class or ""):lower()
	if not NAVEGADORES[clase] then return end

	local ws = win.workspace
	if not ws then return end

	local ventanas = hl.get_workspace_windows(ws) or {}
	local hay_antigravity = false
	local hay_otro_navegador_mosaico = false

	for _, otra in ipairs(ventanas) do
		if otra.address ~= win.address then
			local otra_clase = (otra.class and otra.class ~= "" and otra.class or otra.initial_class or ""):lower()
			if otra_clase:find("antigravity", 1, true) then
				hay_antigravity = true
				break
			end
			if otra_clase == clase and not otra.floating then
				hay_otro_navegador_mosaico = true
			end
		end
	end

	if hay_antigravity or hay_otro_navegador_mosaico then
		convertir_a_popup(win)
	end
end)
