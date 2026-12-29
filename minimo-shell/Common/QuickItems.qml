// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "pinorder.js" as PinOrder

// Catálogo de lo que se puede fijar en el menú de la isla y reglas de fijado.
// El estado (qué está fijado, en qué orden, y los accesos propios) vive en DisplayState.
Singleton {
    id: root
    readonly property int columns: 4
    readonly property int maxRows: 3
    readonly property int maxButtons: columns * maxRows

    readonly property var builtins: [
        { id: "volume", label: I18n.tr("Volumen"), icon: "volume", slider: true },
        { id: "brightness", label: I18n.tr("Brillo"), icon: "sun", slider: true },
        { id: "vibrance", label: I18n.tr("Saturación"), icon: "drop", slider: true },
        { id: "terminal", label: "Terminal", icon: "terminal", slider: false },
        { id: "record", label: I18n.tr("Grabar pantalla"), icon: "record", slider: false },
        { id: "capture", label: I18n.tr("Captura"), icon: "capture", slider: false },
        { id: "desktops", label: I18n.tr("Escritorios"), icon: "desktops", slider: false },
        { id: "clipboard", label: I18n.tr("Portapapeles"), icon: "clipboard", slider: false },
        { id: "notes", label: I18n.tr("Notas"), icon: "note", slider: false },
        { id: "emoji", label: I18n.tr("Emojis"), icon: "emoji", slider: false },
        { id: "browser", label: I18n.tr("Navegador"), icon: "globe", slider: false },
        { id: "files", label: I18n.tr("Archivos"), icon: "folder", slider: false },
        // Apaga solo el monitor (DPMS): juegos y apps siguen andando; vuelve con mouse o tecla.
        { id: "screenoff", label: I18n.tr("Apagar monitor"), icon: "display", slider: false }
    ]

    function isSlider(id) { return id === "volume" || id === "brightness" || id === "vibrance" }
    function custom(id) { return DisplayState.customItems.find(c => c.id === id) ?? null }
    function exists(id) { return builtins.some(b => b.id === id) || custom(id) !== null }

    // Fijados que existen (ignora accesos propios borrados).
    // Orden de todos los elementos (catálogo + propios); define el orden en la isla.
    readonly property var allIds: builtins.map(b => b.id).concat(DisplayState.customItems.map(c => c.id))
    readonly property var order: PinOrder.full(DisplayState.pinOrder, DisplayState.pins, allIds)
    readonly property var orderedPins: PinOrder.sortPins(DisplayState.pins, order)
    readonly property var pinnedSliders: orderedPins.filter(p => isSlider(p))
    readonly property var pinnedButtons: orderedPins.filter(p => !isSlider(p)).slice(0, maxButtons)
    function item(id) { return builtins.find(b => b.id === id) ?? custom(id) }
    function move(id, delta) { DisplayState.setPinOrder(PinOrder.move(order, id, delta)) }
    readonly property bool full: pinnedButtons.length >= maxButtons

    function pinned(id) { return DisplayState.pins.indexOf(id) >= 0 }
    function canPin(id) { return pinned(id) || isSlider(id) || !full }
    function setPinned(id, on) {
        const rest = DisplayState.pins.filter(p => p !== id)
        if (on && !canPin(id)) return
        // Congela el orden actual la primera vez, para que reactivar no lo mueva al final.
        if (DisplayState.pinOrder.length === 0) DisplayState.pinOrder = order.slice()
        DisplayState.setPins(on ? rest.concat([id]) : rest)
    }
    property var _copyQueue: []
    property var _copyCurrent: null

    function _iconExt(path) {
        const base = path.substring(path.lastIndexOf("/") + 1)
        const dot = base.lastIndexOf(".")
        if (dot <= 0) return "png"
        const ext = base.substring(dot + 1).toLowerCase().replace(/[^a-z0-9]/g, "")
        return ext || "png"
    }
    function _enqueueCopy(src, dest, onDone) {
        _copyQueue = _copyQueue.concat([{ src: src, dest: dest, onDone: onDone }])
        if (!copyProc.running) _nextCopy()
    }
    function _nextCopy() {
        if (_copyQueue.length === 0) { _copyCurrent = null; return }
        _copyCurrent = _copyQueue[0]
        _copyQueue = _copyQueue.slice(1)
        copyProc.command = ["sh", "-c", 'mkdir -p "$1" && cp -fL -- "$2" "$3"', "sh", DisplayState.iconsDir, _copyCurrent.src, _copyCurrent.dest]
        copyProc.running = true
    }
    Process {
        id: copyProc
        onExited: code => {
            if (root._copyCurrent && root._copyCurrent.onDone) root._copyCurrent.onDone(code === 0)
            root._nextCopy()
        }
    }

    function addCustom(label, cmd, iconSrc) {
        label = label.trim(); cmd = cmd.trim(); iconSrc = (iconSrc || "").trim()
        if (!label || !cmd) return false
        const id = "c" + Date.now().toString(36)
        if (!iconSrc) {
            DisplayState.setCustomItems(DisplayState.customItems.concat([{ id: id, label: label, cmd: cmd }]))
            if (!full) setPinned(id, true)
            return true
        }
        const dest = DisplayState.iconsDir + "/" + id + "-" + Date.now().toString(36) + "." + _iconExt(iconSrc)
        _enqueueCopy(iconSrc, dest, ok => {
            const entry = ok ? { id: id, label: label, cmd: cmd, iconPath: dest } : { id: id, label: label, cmd: cmd }
            DisplayState.setCustomItems(DisplayState.customItems.concat([entry]))
            if (!full) setPinned(id, true)
        })
        return true
    }
    function setCustomIcon(id, iconSrc) {
        iconSrc = (iconSrc || "").trim()
        const cur = custom(id)
        if (!cur || !iconSrc) return
        const dest = DisplayState.iconsDir + "/" + id + "-" + Date.now().toString(36) + "." + _iconExt(iconSrc)
        const oldPath = cur.iconPath || ""
        _enqueueCopy(iconSrc, dest, ok => {
            if (!ok) return
            DisplayState.setCustomItems(DisplayState.customItems.map(c => c.id === id ? Object.assign({}, c, { iconPath: dest }) : c))
            if (oldPath && oldPath !== dest && oldPath.startsWith(DisplayState.iconsDir + "/"))
                Quickshell.execDetached(["rm", "-f", "--", oldPath])
        })
    }
    function removeCustom(id) {
        const old = custom(id)
        if (old && old.iconPath && old.iconPath.startsWith(DisplayState.iconsDir + "/"))
            Quickshell.execDetached(["rm", "-f", "--", old.iconPath])
        if (old && old.iconPathOn && old.iconPathOn.startsWith(DisplayState.iconsDir + "/"))
            Quickshell.execDetached(["rm", "-f", "--", old.iconPathOn])
        DisplayState.setCustomItems(DisplayState.customItems.filter(c => c.id !== id))
        DisplayState.setPins(DisplayState.pins.filter(p => p !== id))
        DisplayState.setPinOrder(DisplayState.pinOrder.filter(p => p !== id))
    }
    function run(cmd) { Quickshell.execDetached(["sh", "-c", cmd]) }

    // Estado "encendido" de accesos propios: si el acceso trae `statusCmd` (opcional, en
    // state.json), se ejecuta cada pocos segundos; código de salida 0 = encendido.
    property var statuses: ({})
    function isOn(id) { return statuses[id] === true }
    function refreshStatus() {
        if (statusProc.running) return
        const parts = DisplayState.customItems.filter(c => c.statusCmd)
            .map(c => '( ' + c.statusCmd + ' ) >/dev/null 2>&1 && echo "' + c.id + '=1" || echo "' + c.id + '=0"')
        if (parts.length === 0) return
        statusProc.command = ["sh", "-c", parts.join("; ")]
        statusProc.running = true
    }
    // Tras pulsar un acceso: el servicio tarda en cambiar, así que se consulta un par de veces.
    function refreshSoon() { refreshStatus(); soon.count = 0; soon.restart() }
    Process {
        id: statusProc
        stdout: StdioCollector {
            onStreamFinished: {
                const next = {}
                for (const l of text.split("\n")) { const m = l.trim().split("="); if (m.length === 2) next[m[0]] = m[1] === "1" }
                root.statuses = next
            }
        }
    }
    // Solo consulta mientras alguien lo usa (acquire/release: el menú de la isla abierto); al
    // abrir hace una lectura inmediata (triggeredOnStart). Los últimos `statuses` se conservan.
    property int users: 0
    function acquire() { users++ }
    function release() { users = Math.max(0, users - 1) }
    Timer { interval: 5000; running: root.users > 0; repeat: true; triggeredOnStart: true; onTriggered: root.refreshStatus() }

    // Abre una app vía scripts/launch-app.sh (fuera del cgroup del shell). Con Process propio y
    // lectores de stdout/stderr (execDetached no lanzaba de forma fiable en Quickshell 0.3.2).
    // Si el script falla o no existe, cae al comando directo como antes.
    readonly property string launchScript: Qt.resolvedUrl("../scripts/launch-app.sh").toString().replace("file://", "")
    property string _launchCmd: ""
    function launchApp(id, cmd) {
        if (appProc.running) { Quickshell.execDetached([cmd]); return }
        _launchCmd = cmd
        appProc.command = [root.launchScript, id, cmd]
        appProc.running = true
    }
    Process {
        id: appProc
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: code => { if (code !== 0 && root._launchCmd !== "") Quickshell.execDetached([root._launchCmd]); root._launchCmd = "" }
    }
    Timer {
        id: soon
        property int count: 0
        interval: 1500; repeat: true
        onTriggered: { root.refreshStatus(); if (++count >= 4) stop() }
    }
}
