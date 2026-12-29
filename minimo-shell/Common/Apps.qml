// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "apps.js" as AppsLogic

// Búsqueda de aplicaciones instaladas, compartida por la isla y el lanzador.
Singleton {
    id: root
    readonly property string launchScript: Qt.resolvedUrl("../scripts/launch-app.sh").toString().replace("file://", "")
    property var launchQueue: []
    // Devuelve hasta `limit` DesktopEntry ordenadas: empieza con > contiene > genérico/keywords.
    function search(query, limit) {
        const q = (query || "").trim().toLowerCase()
        if (q === "") return []
        const out = []
        for (const e of DesktopEntries.applications.values) {
            if (e.noDisplay) continue
            const name = (e.name || "").toLowerCase()
            let score = -1
            if (name.startsWith(q)) score = 0
            else if (name.includes(q)) score = 1
            else if ((e.genericName || "").toLowerCase().includes(q) || (e.keywords || []).join(" ").toLowerCase().includes(q)) score = 2
            if (score >= 0) out.push({ e: e, s: score, n: name })
        }
        // A igual coincidencia, primero lo que más usás.
        const now = Date.now(), u = DisplayState.appUsage
        for (const o of out) o.u = AppsLogic.score(u[o.e.id], now)
        out.sort((a, b) => a.s - b.s || b.u - a.u || a.n.localeCompare(b.n))
        return out.slice(0, limit || 5).map(o => o.e)
    }

    // Ejecuta la app fuera del cgroup de minimo-shell (app.slice, NI=0) y cuenta el uso (para "Frecuentes").
    function launch(entry) {
        if (!entry) return
        const cmd = entry.command
        if (!entry.runInTerminal && cmd && cmd.length > 0 && String(cmd[0]).trim() !== "") {
            const tag = String(entry.id || entry.name || "app")
            const args = [root.launchScript, tag]
            if (entry.workingDirectory && entry.workingDirectory !== "") {
                args.push("env", "-C", String(entry.workingDirectory))
            }
            for (let i = 0; i < cmd.length; i++) args.push(String(cmd[i]))
            launchQueue = launchQueue.concat([args])
            _drainLaunchQueue()
        } else {
            entry.execute()
        }
        if (entry.id) DisplayState.setAppUsage(AppsLogic.record(DisplayState.appUsage, entry.id, Date.now()))
    }

    function _drainLaunchQueue() {
        if (launchProc.running || launchQueue.length === 0) return
        const args = launchQueue[0]
        launchQueue = launchQueue.slice(1)
        launchProc.command = args
        launchProc.running = true
    }

    // Quickshell 0.3.2: execDetached no es confiable y Process necesita lectores de stdout/stderr (ver Workspaces.qml).
    Process {
        id: launchProc
        stdout: StdioCollector {}
        stderr: StdioCollector { id: launchErr }
        onExited: code => {
            if (code !== 0) console.warn("Apps: launch-app.sh exited", code, (launchErr.text || "").trim())
            root._drainLaunchQueue()
        }
    }

    // ---- Lanzador: catálogo, categorías, favoritas y frecuentes ----
    readonly property var categoryNames: AppsLogic.categories.map(c => c.name).concat(["Utilidades"])
    function all() {
        const out = DesktopEntries.applications.values.filter(e => !e.noDisplay && e.id)
        out.sort((a, b) => (a.name || "").toLowerCase().localeCompare((b.name || "").toLowerCase()))
        return out
    }
    function categoryOf(entry) { return AppsLogic.categoryOf(entry ? entry.categories : []) }
    function isFavorite(entry) { return !!entry && DisplayState.favoriteApps.indexOf(entry.id) >= 0 }
    function toggleFavorite(entry) { if (entry) DisplayState.setFavoriteApps(AppsLogic.toggleFav(DisplayState.favoriteApps, entry.id)) }
    function favorites(list) {
        const by = {}; for (const e of list) by[e.id] = e
        return DisplayState.favoriteApps.map(id => by[id]).filter(e => !!e)       // en el orden elegido
    }
    function frequent(list, limit) {
        const by = {}; for (const e of list) by[e.id] = e
        return AppsLogic.top(DisplayState.appUsage, Date.now(), list.map(e => e.id), limit || 10).map(id => by[id])
    }

    function iconFor(entry) {
        const p = Quickshell.iconPath(entry ? entry.icon : "", true)
        return p !== "" ? p : Qt.resolvedUrl("../assets/icons/gray/apps.svg")
    }
}
