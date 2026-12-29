// SPDX-License-Identifier: MIT
// Copyright (c) 2026 byAdmes — MinimoOS+
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "widgets.js" as WidgetsLib

// Estado y persistencia del sistema de widgets en ~/.config/minimo-os/widgets.json.
// Escritura atómica (FileView escribe un temporal y lo renombra) con debounce de 400 ms.
Singleton {
    id: root

    readonly property var zones: WidgetsLib.ZONES
    readonly property var catalog: WidgetsLib.getCatalog()
    property bool globalEnabled: true
    property var widgets: WidgetsLib.defaultState().widgets
    property bool loaded: false
    readonly property string dir: Quickshell.env("HOME") + "/.config/minimo-os"

    function currentState() {
        return {
            schemaVersion: WidgetsLib.SCHEMA_VERSION,
            enabled: root.globalEnabled,
            widgets: root.widgets
        }
    }

    function applyState(nextState, immediate) {
        const norm = WidgetsLib.normalizeState(nextState)
        root.globalEnabled = norm.enabled
        root.widgets = norm.widgets
        if (immediate) save()
        else saveLater.restart()
    }

    function getWidget(id) {
        if (root.widgets && root.widgets[id]) return root.widgets[id]
        const norm = WidgetsLib.normalizeWidget(id, null)
        return norm
    }

    function setGlobalEnabled(v) {
        const b = !!v
        if (root.globalEnabled === b) return
        root.globalEnabled = b
        saveLater.restart()
    }

    function setWidgetEnabled(id, v) {
        if (!WidgetsLib.catalogById(id)) return
        applyState(WidgetsLib.mergeWidget(currentState(), id, { enabled: !!v }), false)
    }

    function setWidgetVisible(id, v) {
        if (!WidgetsLib.catalogById(id)) return
        applyState(WidgetsLib.mergeWidget(currentState(), id, { visible: !!v }), false)
    }

    function setWidgetZone(id, zone) {
        if (!WidgetsLib.catalogById(id)) return
        if (WidgetsLib.ZONES.indexOf(zone) < 0) return
        applyState(WidgetsLib.mergeWidget(currentState(), id, { zone: zone }), false)
    }

    function setWidgetOption(id, key, value) {
        if (!WidgetsLib.catalogById(id)) return
        const patch = {}
        patch[key] = value
        applyState(WidgetsLib.mergeWidget(currentState(), id, { options: patch }), false)
    }

    function resetWidget(id) {
        const entry = WidgetsLib.catalogById(id)
        if (!entry) return
        const nextWidgets = Object.assign({}, root.widgets)
        nextWidgets[id] = WidgetsLib.normalizeWidget(id, null)
        applyState({ schemaVersion: WidgetsLib.SCHEMA_VERSION, enabled: root.globalEnabled, widgets: nextWidgets }, true)
    }

    function resetAll() {
        applyState(WidgetsLib.defaultState(), true)
    }

    function isWidgetShown(id) {
        if (!root.globalEnabled) return false
        const w = getWidget(id)
        return !!(w && w.enabled && w.visible)
    }

    function save() {
        saveLater.stop()
        if (!root.loaded) return
        file.setText(JSON.stringify(currentState(), null, 2) + "\n")
    }

    Timer {
        id: saveLater
        interval: 400
        onTriggered: root.save()
    }

    Process {
        running: true
        command: ["mkdir", "-p", root.dir]
        onExited: file.path = root.dir + "/widgets.json"
    }

    FileView {
        id: file
        blockLoading: false
        printErrors: false
        atomicWrites: true
        onLoaded: {
            const norm = WidgetsLib.normalizeState(text())
            root.globalEnabled = norm.enabled
            root.widgets = norm.widgets
            root.loaded = true
        }
        onLoadFailed: root.loaded = true
    }

    IpcHandler {
        target: "widgets"
        function toggle(): void { root.setGlobalEnabled(!root.globalEnabled) }
        function enable(id: string): void { root.setWidgetEnabled(id, true) }
        function disable(id: string): void { root.setWidgetEnabled(id, false) }
        function show(id: string): void { root.setWidgetVisible(id, true) }
        function hide(id: string): void { root.setWidgetVisible(id, false) }
        function reset(): void { root.resetAll() }
    }
}
