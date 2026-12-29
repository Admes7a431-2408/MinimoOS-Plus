// SPDX-License-Identifier: MIT
// Copyright (c) 2026 byAdmes — MinimoOS+
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "widgets.js" as WidgetsLib

// Estado y persistencia del sistema de widgets adaptativos en ~/.config/minimo-os/widgets.json.
// Esquema v2 con layouts por monitor, rejilla modular y modo edición con respaldo/cancelar.
Singleton {
    id: root

    readonly property var catalog: WidgetsLib.getCatalog()
    readonly property var zones: WidgetsLib.ZONES
    property bool globalEnabled: true
    property bool layoutLocked: false
    property bool editMode: false
    property string editMonitor: "primary"
    property var layouts: WidgetsLib.defaultState().layouts
    property var widgets: WidgetsLib.defaultState().widgets
    property int revision: 0
    property bool loaded: false
    property var _editBackup: null
    readonly property string dir: Quickshell.env("HOME") + "/.config/minimo-os"

    function currentState() {
        return {
            schemaVersion: WidgetsLib.SCHEMA_VERSION,
            enabled: root.globalEnabled,
            locked: root.layoutLocked,
            layouts: root.layouts,
            widgets: root.widgets
        }
    }

    function _bump() {
        root.revision = root.revision + 1
    }

    function applyState(nextState, immediate, skipSave) {
        const norm = WidgetsLib.normalizeState(nextState)
        root.globalEnabled = norm.enabled
        root.layoutLocked = norm.locked
        root.layouts = norm.layouts
        root.widgets = norm.widgets
        root._bump()
        if (skipSave) return
        if (immediate) save()
        else saveLater.restart()
    }

    function gridMetrics(screenW, screenH) {
        return WidgetsLib.gridMetrics(screenW, screenH)
    }

    function monitorKey(screenName) {
        if (screenName && root.layouts && root.layouts[screenName]) return screenName
        return "primary"
    }

    function _targetKey(screenName) {
        return (screenName && typeof screenName === "string" && screenName.length > 0) ? screenName : "primary"
    }

    function getWidgetsForMonitor(screenName) {
        const key = monitorKey(screenName)
        return (root.layouts && root.layouts[key]) ? root.layouts[key] : ({})
    }

    function getWidget(id, screenName) {
        const map = getWidgetsForMonitor(screenName)
        if (map && map[id]) return map[id]
        return WidgetsLib.normalizeWidget(id, null)
    }

    function isWidgetShown(id, screenName) {
        if (!root.globalEnabled) return false
        const map = getWidgetsForMonitor(screenName)
        const w = map ? map[id] : null
        return !!(w && w.enabled && w.visible)
    }

    function hasOverlap(candidate, ignoreId, screenName) {
        return WidgetsLib.hasOverlap(getWidgetsForMonitor(screenName), candidate, ignoreId)
    }

    function setGlobalEnabled(v) {
        const b = !!v
        if (root.globalEnabled === b) return
        root.globalEnabled = b
        root._bump()
        saveLater.restart()
    }

    function setLayoutLocked(v) {
        const b = !!v
        if (root.layoutLocked === b) return
        root.layoutLocked = b
        if (b && root.editMode) root.editMode = false
        root._bump()
        saveLater.restart()
    }

    function enterEditMode(screenName) {
        if (root.layoutLocked) return
        if (!root.editMode) {
            root._editBackup = WidgetsLib.cloneDeep(currentState())
        }
        root.editMonitor = _targetKey(screenName)
        root.editMode = true
        root._bump()
    }

    function saveAndExitEdit() {
        root._editBackup = null
        root.editMode = false
        root._bump()
        save()
    }

    function cancelEdit() {
        if (root._editBackup) {
            applyState(root._editBackup, false, true)
            root._editBackup = null
        }
        root.editMode = false
        root._bump()
    }

    function setWidgetEnabled(id, v, screenName) {
        const entry = WidgetsLib.catalogById(id)
        if (!entry) return
        const key = _targetKey(screenName)
        const nextVal = !!v
        const map = getWidgetsForMonitor(key)
        const patch = { enabled: nextVal }
        if (nextVal && (!map || !map[id])) {
            const spot = WidgetsLib.findFreeSpot(map, entry.defaultSpan.cols, entry.defaultSpan.rows, WidgetsLib.gridMetrics(1920, 1080), id)
            patch.col = spot.col
            patch.row = spot.row
            patch.cols = entry.defaultSpan.cols
            patch.rows = entry.defaultSpan.rows
            patch.visible = true
        }
        applyState(WidgetsLib.mergeWidget(currentState(), id, patch, key), false, root.editMode)
    }

    function setWidgetVisible(id, v, screenName) {
        if (!WidgetsLib.catalogById(id)) return
        applyState(WidgetsLib.mergeWidget(currentState(), id, { visible: !!v }, _targetKey(screenName)), false, root.editMode)
    }

    function setWidgetZone(id, zone, screenName) {
        if (!WidgetsLib.catalogById(id)) return
        if (!WidgetsLib.isZone(zone)) return
        applyState(WidgetsLib.mergeWidget(currentState(), id, { zone: zone }, _targetKey(screenName)), false, root.editMode)
    }

    function setWidgetPlacement(id, col, row, cols, rows, screenName) {
        if (!WidgetsLib.catalogById(id)) return
        const key = _targetKey(screenName)
        const m = WidgetsLib.gridMetrics(1920, 1080)
        const clamped = WidgetsLib.clampPlacement({ id: id, col: col, row: row, cols: cols, rows: rows }, m)
        applyState(WidgetsLib.mergeWidget(currentState(), id, clamped, key), false, root.editMode)
    }

    function setWidgetOption(id, keyName, value, screenName) {
        if (!WidgetsLib.catalogById(id)) return
        const patch = {}
        patch[keyName] = value
        applyState(WidgetsLib.mergeWidget(currentState(), id, { options: patch }, _targetKey(screenName)), false, root.editMode)
    }

    function addWidgetToMonitor(id, screenName, screenW, screenH) {
        const entry = WidgetsLib.catalogById(id)
        if (!entry) return
        const key = _targetKey(screenName)
        const m = WidgetsLib.gridMetrics(screenW, screenH)
        const map = getWidgetsForMonitor(key)
        const span = WidgetsLib.clampSpan(id, entry.defaultSpan.cols, entry.defaultSpan.rows, m)
        const spot = WidgetsLib.findFreeSpot(map, span.cols, span.rows, m, id)
        applyState(WidgetsLib.mergeWidget(currentState(), id, {
            enabled: true,
            visible: true,
            col: spot.col,
            row: spot.row,
            cols: span.cols,
            rows: span.rows
        }, key), false, root.editMode)
    }

    function removeWidgetFromMonitor(id, screenName) {
        if (!WidgetsLib.catalogById(id)) return
        const key = _targetKey(screenName)
        const nextLayouts = WidgetsLib.cloneDeep(root.layouts)
        if (!nextLayouts[key]) return
        delete nextLayouts[key][id]
        applyState({
            schemaVersion: WidgetsLib.SCHEMA_VERSION,
            enabled: root.globalEnabled,
            locked: root.layoutLocked,
            layouts: nextLayouts,
            widgets: nextLayouts.primary
        }, false, root.editMode)
    }

    function resetWidget(id, screenName) {
        const entry = WidgetsLib.catalogById(id)
        if (!entry) return
        const key = _targetKey(screenName)
        const nextLayouts = WidgetsLib.cloneDeep(root.layouts)
        if (!nextLayouts[key]) nextLayouts[key] = {}
        nextLayouts[key][id] = WidgetsLib.normalizeWidget(id, null)
        applyState({
            schemaVersion: WidgetsLib.SCHEMA_VERSION,
            enabled: root.globalEnabled,
            locked: root.layoutLocked,
            layouts: nextLayouts,
            widgets: nextLayouts.primary
        }, true, false)
    }

    function resetMonitorLayout(screenName) {
        const key = _targetKey(screenName)
        const nextLayouts = WidgetsLib.cloneDeep(root.layouts)
        nextLayouts[key] = WidgetsLib.defaultLayout()
        applyState({
            schemaVersion: WidgetsLib.SCHEMA_VERSION,
            enabled: root.globalEnabled,
            locked: root.layoutLocked,
            layouts: nextLayouts,
            widgets: nextLayouts.primary
        }, true, false)
    }

    function resetAll() {
        root._editBackup = null
        root.editMode = false
        applyState(WidgetsLib.defaultState(), true, false)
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
            root.layoutLocked = norm.locked
            root.layouts = norm.layouts
            root.widgets = norm.widgets
            root.loaded = true
            root._bump()
        }
        onLoadFailed: root.loaded = true
    }

    IpcHandler {
        target: "widgets"
        function toggle(): void { root.setGlobalEnabled(!root.globalEnabled) }
        function edit(): void { root.enterEditMode(root.editMonitor) }
        function done(): void { root.saveAndExitEdit() }
        function cancel(): void { root.cancelEdit() }
        function lock(): void { root.setLayoutLocked(true) }
        function unlock(): void { root.setLayoutLocked(false) }
        function enable(id: string): void { root.setWidgetEnabled(id, true, root.editMonitor) }
        function disable(id: string): void { root.setWidgetEnabled(id, false, root.editMonitor) }
        function show(id: string): void { root.setWidgetVisible(id, true, root.editMonitor) }
        function hide(id: string): void { root.setWidgetVisible(id, false, root.editMonitor) }
        function reset(): void { root.resetAll() }
    }
}
