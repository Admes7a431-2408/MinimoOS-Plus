#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
# Abre el navegador o el gestor de archivos predeterminados.
#   open-default.sh browser | files
# Sale con 0 si se lanzó; si no, con 1 y un mensaje corto en stderr (lo muestra la isla).
set -u
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
LAUNCH_APP="$SCRIPT_DIR/launch-app.sh"

has_desktop() {   # $1 = desktop id sin .desktop
    d_id=$1
    [ -n "$d_id" ] || return 1
    data_home=${XDG_DATA_HOME:-"$HOME/.local/share"}
    [ -f "$data_home/applications/$d_id.desktop" ] && return 0
    old_ifs=$IFS
    IFS=:
    for d in ${XDG_DATA_DIRS:-/usr/local/share:/usr/share}; do
        [ -n "$d" ] || continue
        if [ -f "$d/applications/$d_id.desktop" ]; then
            IFS=$old_ifs
            return 0
        fi
    done
    IFS=$old_ifs
    return 1
}

launch_app() {   # $1 = tag, resto = comando y argumentos
    if [ -x "$LAUNCH_APP" ]; then
        "$LAUNCH_APP" "$@"
    else
        shift
        setsid -f "$@" </dev/null >/dev/null 2>&1
    fi
}

launch_desktop() {   # $1 = archivo .desktop, resto = argumentos
    id=${1%.desktop}; shift
    [ -n "$id" ] && command -v gtk-launch >/dev/null 2>&1 && has_desktop "$id" || return 1
    launch_app "$id" gtk-launch "$id" "$@" >/dev/null 2>&1
}

case "${1:-}" in
    browser)
        b=$(xdg-settings get default-web-browser 2>/dev/null || true)
        launch_desktop "$b" && exit 0
        command -v xdg-open >/dev/null 2>&1 && launch_app "browser" xdg-open "https://duckduckgo.com" >/dev/null 2>&1 && exit 0
        echo "No se pudo abrir el navegador." >&2; exit 1 ;;
    files)
        f=$(xdg-mime query default inode/directory 2>/dev/null || true)
        launch_desktop "$f" "$HOME" && exit 0
        command -v xdg-open >/dev/null 2>&1 && launch_app "files" xdg-open "$HOME" >/dev/null 2>&1 && exit 0
        echo "No se pudo abrir el gestor de archivos." >&2; exit 1 ;;
    *) echo "uso: open-default.sh browser|files" >&2; exit 2 ;;
esac
