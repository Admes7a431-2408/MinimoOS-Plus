// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Estado de la ventana del Monitor de rendimiento.
// Desde Hyprland / terminal:
//   qs -p ~/Proyectos/minimo-os/minimo-shell ipc call monitor toggle
Singleton {
    id: root
    property bool open: false
    property var targetScreen: null

    function show(screen) {
        if (screen) targetScreen = screen
        open = true
    }
    function hide() { open = false }
    function toggle(screen) {
        if (open) hide()
        else show(screen)
    }

    IpcHandler {
        target: "monitor"
        function toggle(): void { root.toggle(null) }
        function open(): void { root.show(null) }
        function close(): void { root.hide() }
    }
}
