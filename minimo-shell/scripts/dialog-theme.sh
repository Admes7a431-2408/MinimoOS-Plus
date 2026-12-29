#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
# Uso: dialog-theme.sh claro|oscuro
# Cambia el tema del diálogo de contraseña (hyprtoolkit), Ghostty y apps GTK/Qt (Dolphin)
# junto con el de la shell. Para hyprtoolkit y Ghostty solo toca symlinks creados por Minimo OS.
set -eu
case "${1:-}" in claro|oscuro) ;; *) exit 2 ;; esac
theme="$1"
cfg_home="${XDG_CONFIG_HOME:-$HOME/.config}"

swap_link() {
    cfg="$1"
    suffix_claro="$2"
    suffix_oscuro="$3"
    [ -L "$cfg" ] || return 1
    dest=$(readlink "$cfg")
    case "$dest" in
        *"$suffix_claro"|*"$suffix_oscuro") ;;
        *) return 1 ;;
    esac
    want="$(dirname "$dest")/$theme.conf"
    [ "$dest" = "$want" ] && return 1
    [ -f "$want" ] || return 1
    ln -sfn "$want" "$cfg"
    return 0
}

# 1. Diálogo de contraseña (hyprpolkitagent / hyprtoolkit)
swap_link "$cfg_home/hypr/hyprtoolkit.conf" "/hypr/hyprtoolkit/claro.conf" "/hypr/hyprtoolkit/oscuro.conf" || true

# 2. Terminal (Ghostty)
if swap_link "$cfg_home/ghostty/theme.conf" "/terminal/ghostty/claro.conf" "/terminal/ghostty/oscuro.conf"; then
    pkill -USR2 ghostty 2>/dev/null || true
fi

# 3. Apps GTK y Qt/Dolphin (via QT_QPA_PLATFORMTHEME=gtk3)
if [ "$theme" = "oscuro" ]; then
    gtk_dark="true"
    gnome_scheme="prefer-dark"
else
    gtk_dark="false"
    gnome_scheme="prefer-light"
fi

if command -v gsettings >/dev/null 2>&1; then
    gsettings set org.gnome.desktop.interface color-scheme "$gnome_scheme" >/dev/null 2>&1 || true
fi

for ini in "$cfg_home/gtk-3.0/settings.ini" "$cfg_home/gtk-4.0/settings.ini"; do
    [ -f "$ini" ] || continue
    if grep -q '^gtk-application-prefer-dark-theme=' "$ini"; then
        sed -i "s/^gtk-application-prefer-dark-theme=.*/gtk-application-prefer-dark-theme=$gtk_dark/" "$ini"
    else
        printf '\ngtk-application-prefer-dark-theme=%s\n' "$gtk_dark" >> "$ini"
    fi
done
