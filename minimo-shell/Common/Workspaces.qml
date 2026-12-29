// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Workspaces de Hyprland (sintaxis de dispatch Lua de Hyprland 0.56).
Singleton {
    id: root
    readonly property var list: Hyprland.workspaces.values.filter(w => w.id > 0).sort((a, b) => a.id - b.id)
    readonly property int activeId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1
    function listForMonitor(monName) {
        if (!monName || Hyprland.monitors.values.length <= 1) return list
        return list.filter(w => w.monitor && w.monitor.name === monName)
    }
    function activeIdForMonitor(monName) {
        if (!monName) return activeId
        const mon = Hyprland.monitors.values.find(m => m.name === monName)
        return mon && mon.activeWorkspace ? mon.activeWorkspace.id : activeId
    }
    property real lastSwitch: 0      // para el indicador de puntos (reloj monotónico)
    property real lastWheel: 0
    property real wheelAcc: 0
    property real wheelT: 0

    // Reloj monotónico: Date.now() se rompe si NTP/RTC salta al arrancar.
    ElapsedTimer { id: monoClock }
    function monoNow() { return monoClock.elapsedMs() }

    function dispatchWs(target) {
        // Hyprland.dispatch() no entiende la sintaxis Lua: se usa hyprctl.
        // Quickshell 0.3.2: execDetached no lanzaba el proceso; se usa un Process propio.
        wsProc.running = false
        wsProc.command = ["hyprctl", "dispatch", "hl.dsp.focus({workspace=\"" + target + "\"})"]
        wsProc.running = true
        lastSwitch = monoNow()
    }
    // Una muesca de rueda = un workspace (con enfriamiento).
    function wheel(deltaY) {
        const now = monoNow()
        if (deltaY === 0) return
        // Touchpads mandan muchos deltas chicos: se acumulan hasta una "muesca" (120)
        // para que un roce accidental no cambie de escritorio. Pausa o cambio de sentido: reinicia.
        const sinceT = now - wheelT
        if (sinceT < 0 || sinceT > 300 || (wheelAcc > 0) !== (deltaY > 0)) wheelAcc = 0
        wheelT = now
        wheelAcc += deltaY
        const sinceLast = now - lastWheel
        // Solo enfriar si el delta monotónico está en [0, 220). Negativo/absurdo no bloquea.
        if (Math.abs(wheelAcc) < 120 || (sinceLast >= 0 && sinceLast < 220)) return
        lastWheel = now
        wheelAcc = 0
        // En doble monitor, permitir avanzar al siguiente escritorio vacío dentro del rango del monitor
        // (eDP-1: 1–5, HDMI-A-1: 6–9) sin saltar nunca al otro monitor.
        const mon = Hyprland.focusedMonitor
        const mname = mon ? mon.name : ""
        if (Hyprland.monitors.values.length > 1 && mon && mon.activeWorkspace) {
            const cur = mon.activeWorkspace.id
            const minId = mname === "HDMI-A-1" ? 6 : 1
            const maxId = mname === "HDMI-A-1" ? 9 : 5
            const next = deltaY > 0 ? cur - 1 : cur + 1
            if (next >= minId && next <= maxId) {
                dispatchWs(String(next))
            }
            return
        }
        dispatchWs(deltaY > 0 ? "r-1" : "r+1")
    }
    // Reordenar: `order` es la nueva secuencia de IDs; el contenido del escritorio que
    // quedó en la posición i pasa al ID i-ésimo original. Ignora si ya hay uno en curso.
    function reorder(order) {
        const ids = list.map(w => w.id)
        if (reorderProc.running || order.length !== ids.length || order.every((id, i) => id === ids[i])) { reordered(); return }
        reorderProc.command = [Qt.resolvedUrl("../scripts/reorder-ws.py").toString().replace("file://", ""),
                               ids.join(","), order.join(","), String(activeId)]
        reorderProc.running = true
        lastSwitch = monoNow()
    }
    // Sin lectores de stdout/stderr el proceso no llegaba a ejecutar hyprctl (Quickshell 0.3.2).
    Process {
        id: wsProc
        stdout: StdioCollector {}
        stderr: StdioCollector {}
    }
    signal reordered()
    Process { id: reorderProc; onExited: { Hyprland.refreshWorkspaces(); Hyprland.refreshToplevels(); root.reordered() } }
    // Sin huecos forzados: un escritorio vacío solo desaparece si no hay ninguno con
    // ventanas (ni el activo) a su derecha. keep-ws.py marca persistentes los ids bajo ese
    // límite; las ventanas nunca cambian de número. Solo por eventos, una ejecución por ráfaga.
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            const n = ev.name
            if (n === "closewindow" || n === "openwindow" || n === "movewindowv2" || n === "workspacev2"
                || n === "createworkspacev2" || n === "destroyworkspacev2") keepLater.restart()
        }
    }
    Timer { id: keepLater; interval: 250; onTriggered: { if (reorderProc.running) restart(); else if (!keepProc.running) keepProc.running = true } }
    Process {
        id: keepProc
        command: [Qt.resolvedUrl("../scripts/keep-ws.py").toString().replace("file://", "")]
        onExited: { Hyprland.refreshWorkspaces(); Hyprland.refreshToplevels() }
    }
    Component.onCompleted: { monoClock.restart(); keepProc.running = true }
    function goTo(id) { dispatchWs(String(id)) }
    // Nuevo escritorio: el siguiente número tras el último existente.
    function goEmpty() { dispatchWs(String(list.reduce((m, w) => Math.max(m, w.id), 0) + 1)) }
}
