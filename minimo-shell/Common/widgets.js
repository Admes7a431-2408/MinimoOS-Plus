// SPDX-License-Identifier: MIT
// Copyright (c) 2026 byAdmes — MinimoOS+
.pragma library
// Lógica pura del sistema de widgets adaptativos (sin dependencias de Quickshell):
// catálogo, rejilla, formatos por celdas, migración v1→v2 y actualización inmutable.

var SCHEMA_VERSION = 2

var CELL_W = 112
var CELL_H = 104
var GAP = 14
var SAFE_TOP = 68
var SAFE_SIDE = 24
var SAFE_BOTTOM = 24

var ZONES = ["top-left", "top-right", "bottom-left", "bottom-right", "center-dock"]

var CATALOG = [
    {
        id: "clock",
        name: "Reloj",
        description: "Hora actual y fecha adaptable al tamaño.",
        icon: "sun",
        status: "implemented",
        activityTier: "always-lite",
        defaultZone: "top-left",
        defaultSpan: { cols: 2, rows: 1 },
        minSpan: { cols: 1, rows: 1 },
        maxSpan: { cols: 6, rows: 4 },
        formats: ["1x1", "2x1", "1x2", "2x2", "4x1", "4x2", "6x4"],
        defaultOptions: { showSeconds: false, showDate: true, format24h: true }
    },
    {
        id: "calendar",
        name: "Calendario",
        description: "Fecha actual, mes y navegación rápida.",
        icon: "desktops",
        status: "implemented",
        activityTier: "on-demand",
        defaultZone: "top-right",
        defaultSpan: { cols: 2, rows: 2 },
        minSpan: { cols: 1, rows: 1 },
        maxSpan: { cols: 6, rows: 4 },
        formats: ["1x1", "2x2", "4x2", "4x4", "6x4"],
        defaultOptions: { weekStartsMonday: true }
    },
    {
        id: "notes",
        name: "Notas rápidas",
        description: "Acceso directo a tus notas guardadas.",
        icon: "note",
        status: "planned",
        activityTier: "visible-only",
        defaultZone: "top-right",
        defaultSpan: { cols: 2, rows: 2 },
        minSpan: { cols: 2, rows: 2 },
        maxSpan: { cols: 4, rows: 4 },
        formats: ["2x2", "2x3", "4x2", "4x4"],
        defaultOptions: {}
    },
    {
        id: "monitor",
        name: "Monitor del sistema",
        description: "Resumen compacto de CPU, RAM y recursos.",
        icon: "chip",
        status: "planned",
        activityTier: "visible-only",
        defaultZone: "bottom-right",
        defaultSpan: { cols: 2, rows: 1 },
        minSpan: { cols: 2, rows: 1 },
        maxSpan: { cols: 4, rows: 2 },
        formats: ["2x1", "2x2", "4x1", "4x2"],
        defaultOptions: {}
    },
    {
        id: "tasks",
        name: "Tareas",
        description: "Lista rápida de pendientes y prioridades.",
        icon: "check",
        status: "planned",
        activityTier: "visible-only",
        defaultZone: "bottom-left",
        defaultSpan: { cols: 2, rows: 2 },
        minSpan: { cols: 2, rows: 2 },
        maxSpan: { cols: 4, rows: 4 },
        formats: ["2x2", "2x3", "4x2", "4x4"],
        defaultOptions: {}
    },
    {
        id: "projects",
        name: "Proyectos",
        description: "Seguimiento de proyectos y siguientes pasos.",
        icon: "folder",
        status: "planned",
        activityTier: "visible-only",
        defaultZone: "bottom-left",
        defaultSpan: { cols: 4, rows: 2 },
        minSpan: { cols: 2, rows: 2 },
        maxSpan: { cols: 6, rows: 4 },
        formats: ["2x2", "4x2", "4x4", "6x4"],
        defaultOptions: {}
    },
    {
        id: "habits",
        name: "Hábitos",
        description: "Rutinas diarias y progreso acumulado.",
        icon: "restart",
        status: "planned",
        activityTier: "visible-only",
        defaultZone: "center-dock",
        defaultSpan: { cols: 2, rows: 1 },
        minSpan: { cols: 2, rows: 1 },
        maxSpan: { cols: 4, rows: 2 },
        formats: ["2x1", "2x2", "4x1", "4x2"],
        defaultOptions: {}
    },
    {
        id: "weather",
        name: "Clima",
        description: "Condiciones locales con actualización espaciada.",
        icon: "drop",
        status: "planned",
        activityTier: "throttled",
        defaultZone: "top-right",
        defaultSpan: { cols: 2, rows: 1 },
        minSpan: { cols: 1, rows: 1 },
        maxSpan: { cols: 4, rows: 2 },
        formats: ["1x1", "2x1", "2x2", "4x2"],
        defaultOptions: {}
    }
]

function cloneObj(o) {
    if (!o || typeof o !== "object" || Array.isArray(o)) return {}
    var out = {}
    var keys = Object.keys(o)
    for (var i = 0; i < keys.length; i++) {
        out[keys[i]] = o[keys[i]]
    }
    return out
}

function cloneDeep(v) {
    if (!v || typeof v !== "object") return v
    if (Array.isArray(v)) {
        var arr = []
        for (var i = 0; i < v.length; i++) arr.push(cloneDeep(v[i]))
        return arr
    }
    var out = {}
    var keys = Object.keys(v)
    for (var j = 0; j < keys.length; j++) {
        var k = keys[j]
        out[k] = cloneDeep(v[k])
    }
    return out
}

function isZone(z) {
    return ZONES.indexOf(z) >= 0
}

function getCatalog() {
    return CATALOG.slice()
}

function catalogById(id) {
    for (var i = 0; i < CATALOG.length; i++) {
        if (CATALOG[i].id === id) return CATALOG[i]
    }
    return null
}

function formatLabel(cols, rows) {
    return String(cols) + "x" + String(rows)
}

// --- Pure Grid Helpers ---

function gridMetrics(screenW, screenH) {
    var sw = isFinite(screenW) && Number(screenW) > 0 ? Number(screenW) : 1920
    var sh = isFinite(screenH) && Number(screenH) > 0 ? Number(screenH) : 1080
    var availW = Math.max(0, sw - SAFE_SIDE * 2)
    var availH = Math.max(0, sh - SAFE_TOP - SAFE_BOTTOM)
    var cols = Math.max(4, Math.floor((availW + GAP) / (CELL_W + GAP)))
    var rows = Math.max(3, Math.floor((availH + GAP) / (CELL_H + GAP)))
    var usableW = cols * CELL_W + (cols - 1) * GAP
    var usableH = rows * CELL_H + (rows - 1) * GAP
    var originX = Math.round(SAFE_SIDE + Math.max(0, (availW - usableW) / 2))
    var originY = Math.round(SAFE_TOP + Math.max(0, (availH - usableH) / 2))
    return {
        cols: cols,
        rows: rows,
        cellW: CELL_W,
        cellH: CELL_H,
        gap: GAP,
        originX: originX,
        originY: originY,
        usableW: usableW,
        usableH: usableH
    }
}

function spanToPixels(cols, rows) {
    var c = Math.max(1, Math.round(isFinite(cols) ? Number(cols) : 1))
    var r = Math.max(1, Math.round(isFinite(rows) ? Number(rows) : 1))
    return {
        width: c * CELL_W + (c - 1) * GAP,
        height: r * CELL_H + (r - 1) * GAP
    }
}

function cellToPixels(col, row, metrics) {
    var m = metrics || gridMetrics(1920, 1080)
    var c = isFinite(col) ? Number(col) : 0
    var r = isFinite(row) ? Number(row) : 0
    return {
        x: Math.round(m.originX + c * (m.cellW + m.gap)),
        y: Math.round(m.originY + r * (m.cellH + m.gap))
    }
}

function pixelToCell(px, py, metrics) {
    var m = metrics || gridMetrics(1920, 1080)
    var stepX = m.cellW + m.gap
    var stepY = m.cellH + m.gap
    var c = Math.round(((isFinite(px) ? Number(px) : m.originX) - m.originX) / stepX)
    var r = Math.round(((isFinite(py) ? Number(py) : m.originY) - m.originY) / stepY)
    return {
        col: Math.max(0, Math.min(m.cols - 1, c)),
        row: Math.max(0, Math.min(m.rows - 1, r))
    }
}

function clampSpan(id, cols, rows, metrics) {
    var entry = catalogById(id)
    var minC = entry && entry.minSpan ? entry.minSpan.cols : 1
    var minR = entry && entry.minSpan ? entry.minSpan.rows : 1
    var maxC = entry && entry.maxSpan ? entry.maxSpan.cols : 6
    var maxR = entry && entry.maxSpan ? entry.maxSpan.rows : 4
    var m = metrics || gridMetrics(1920, 1080)
    var c = Math.round(isFinite(cols) ? Number(cols) : (entry ? entry.defaultSpan.cols : 2))
    var r = Math.round(isFinite(rows) ? Number(rows) : (entry ? entry.defaultSpan.rows : 1))
    c = Math.max(minC, Math.min(Math.min(maxC, m.cols), c))
    r = Math.max(minR, Math.min(Math.min(maxR, m.rows), r))
    return { cols: c, rows: r }
}

function clampPlacement(w, metrics) {
    var m = metrics || gridMetrics(1920, 1080)
    var span = clampSpan(w ? w.id : "", w ? w.cols : 2, w ? w.rows : 1, m)
    var col = Math.round(w && isFinite(w.col) ? Number(w.col) : 0)
    var row = Math.round(w && isFinite(w.row) ? Number(w.row) : 0)
    col = Math.max(0, Math.min(Math.max(0, m.cols - span.cols), col))
    row = Math.max(0, Math.min(Math.max(0, m.rows - span.rows), row))
    return { col: col, row: row, cols: span.cols, rows: span.rows }
}

function rectsOverlap(a, b) {
    if (!a || !b) return false
    var ax1 = Number(a.col)
    var ay1 = Number(a.row)
    var ax2 = ax1 + Number(a.cols)
    var ay2 = ay1 + Number(a.rows)
    var bx1 = Number(b.col)
    var by1 = Number(b.row)
    var bx2 = bx1 + Number(b.cols)
    var by2 = by1 + Number(b.rows)
    return ax1 < bx2 && ax2 > bx1 && ay1 < by2 && ay2 > by1
}

function hasOverlap(widgetsMap, candidate, ignoreId) {
    if (!widgetsMap || typeof widgetsMap !== "object" || !candidate) return false
    var keys = Object.keys(widgetsMap)
    for (var i = 0; i < keys.length; i++) {
        var k = keys[i]
        if (k === ignoreId) continue
        var w = widgetsMap[k]
        if (!w || !w.enabled || !w.visible) continue
        if (rectsOverlap(candidate, w)) return true
    }
    return false
}

function findFreeSpot(widgetsMap, cols, rows, metrics, ignoreId) {
    var m = metrics || gridMetrics(1920, 1080)
    var c = Math.max(1, Math.min(m.cols, Math.round(isFinite(cols) ? Number(cols) : 1)))
    var r = Math.max(1, Math.min(m.rows, Math.round(isFinite(rows) ? Number(rows) : 1)))
    for (var row = 0; row <= m.rows - r; row++) {
        for (var col = 0; col <= m.cols - c; col++) {
            var cand = { col: col, row: row, cols: c, rows: r }
            if (!hasOverlap(widgetsMap, cand, ignoreId)) {
                return { col: col, row: row }
            }
        }
    }
    return { col: 0, row: 0 }
}

function zoneToCell(zone, cols, rows) {
    var defW = 8
    var defH = 5
    var c = Math.max(1, cols || 2)
    var r = Math.max(1, rows || 1)
    if (zone === "top-right") return { col: Math.max(0, defW - c), row: 0 }
    if (zone === "bottom-left") return { col: 0, row: Math.max(0, defH - r) }
    if (zone === "bottom-right") return { col: Math.max(0, defW - c), row: Math.max(0, defH - r) }
    if (zone === "center-dock") return { col: Math.max(0, Math.floor((defW - c) / 2)), row: Math.max(0, defH - r) }
    return { col: 0, row: 0 }
}

// --- State Helpers (Schema v2 + v1 Migration) ---

function defaultInstance(entry) {
    var cols = entry.defaultSpan ? entry.defaultSpan.cols : 2
    var rows = entry.defaultSpan ? entry.defaultSpan.rows : 1
    var px = spanToPixels(cols, rows)
    return {
        id: entry.id,
        type: entry.id,
        enabled: entry.id === "clock",
        visible: entry.id === "clock",
        monitor: "primary",
        zone: entry.defaultZone,
        col: 0,
        row: 0,
        cols: cols,
        rows: rows,
        width: px.width,
        height: px.height,
        pinned: false,
        activityTier: entry.activityTier,
        appearance: { style: "default" },
        options: cloneObj(entry.defaultOptions)
    }
}

function defaultLayout() {
    var clock = catalogById("clock")
    var out = {}
    if (clock) out.clock = defaultInstance(clock)
    return out
}

function defaultState() {
    var primary = defaultLayout()
    return {
        schemaVersion: SCHEMA_VERSION,
        enabled: true,
        locked: false,
        layouts: { primary: primary },
        widgets: cloneDeep(primary)
    }
}

function normalizeWidget(id, raw) {
    var entry = catalogById(id)
    if (!entry) return null
    var base = defaultInstance(entry)
    if (!raw || typeof raw !== "object" || Array.isArray(raw)) return base

    var cols = isFinite(raw.cols) ? Math.round(Number(raw.cols)) : base.cols
    var rows = isFinite(raw.rows) ? Math.round(Number(raw.rows)) : base.rows
    cols = Math.max(entry.minSpan.cols, Math.min(entry.maxSpan.cols, cols))
    rows = Math.max(entry.minSpan.rows, Math.min(entry.maxSpan.rows, rows))

    var zone = isZone(raw.zone) ? raw.zone : base.zone
    var hasCell = isFinite(raw.col) && isFinite(raw.row)
    var pos = hasCell ? { col: Math.max(0, Math.round(Number(raw.col))), row: Math.max(0, Math.round(Number(raw.row))) }
                      : zoneToCell(zone, cols, rows)

    var px = spanToPixels(cols, rows)
    var opts = cloneObj(entry.defaultOptions)
    if (raw.options && typeof raw.options === "object" && !Array.isArray(raw.options)) {
        var ok = Object.keys(raw.options)
        for (var i = 0; i < ok.length; i++) {
            var k = ok[i]
            if (typeof opts[k] === "boolean") opts[k] = !!raw.options[k]
            else if (typeof opts[k] === "number" && isFinite(raw.options[k])) opts[k] = Number(raw.options[k])
            else if (typeof opts[k] === "string") opts[k] = String(raw.options[k])
            else opts[k] = raw.options[k]
        }
    }

    var appearance = { style: "default" }
    if (raw.appearance && typeof raw.appearance === "object" && !Array.isArray(raw.appearance)) {
        appearance = cloneObj(raw.appearance)
        if (typeof appearance.style !== "string" || !appearance.style) appearance.style = "default"
    }

    return {
        id: entry.id,
        type: entry.id,
        enabled: typeof raw.enabled === "boolean" ? raw.enabled : base.enabled,
        visible: typeof raw.visible === "boolean" ? raw.visible : base.visible,
        monitor: typeof raw.monitor === "string" && raw.monitor.length > 0 ? raw.monitor : base.monitor,
        zone: zone,
        col: pos.col,
        row: pos.row,
        cols: cols,
        rows: rows,
        width: px.width,
        height: px.height,
        pinned: typeof raw.pinned === "boolean" ? raw.pinned : base.pinned,
        activityTier: entry.activityTier,
        appearance: appearance,
        options: opts
    }
}

function normalizeLayoutMap(rawMap) {
    var out = {}
    if (!rawMap || typeof rawMap !== "object" || Array.isArray(rawMap)) return out
    var keys = Object.keys(rawMap)
    for (var i = 0; i < keys.length; i++) {
        var id = keys[i]
        var norm = normalizeWidget(id, rawMap[id])
        if (norm) out[id] = norm
    }
    return out
}

function normalizeState(raw) {
    var fallback = defaultState()
    var obj = raw
    if (typeof raw === "string") {
        try {
            obj = JSON.parse(raw)
        } catch (e) {
            return fallback
        }
    }
    if (!obj || typeof obj !== "object" || Array.isArray(obj)) return fallback

    var layouts = {}
    var hasLayouts = obj.layouts && typeof obj.layouts === "object" && !Array.isArray(obj.layouts)
    if (hasLayouts) {
        var lkeys = Object.keys(obj.layouts)
        for (var i = 0; i < lkeys.length; i++) {
            var mon = lkeys[i]
            if (!mon) continue
            layouts[mon] = normalizeLayoutMap(obj.layouts[mon])
        }
    }

    // v1 -> v2 migration: flat `widgets` map migrates into `layouts.primary`
    if (!hasLayouts || Object.keys(layouts).length === 0) {
        var migrated = normalizeLayoutMap(obj.widgets)
        if (!migrated.clock) {
            migrated.clock = defaultInstance(catalogById("clock"))
        }
        layouts.primary = migrated
    }

    if (!layouts.primary) {
        var firstKey = Object.keys(layouts)[0]
        layouts.primary = firstKey ? cloneDeep(layouts[firstKey]) : defaultLayout()
    }

    if (!layouts.primary.clock) {
        layouts.primary.clock = defaultInstance(catalogById("clock"))
    }

    return {
        schemaVersion: SCHEMA_VERSION,
        enabled: typeof obj.enabled === "boolean" ? obj.enabled : true,
        locked: typeof obj.locked === "boolean" ? obj.locked : false,
        layouts: layouts,
        widgets: cloneDeep(layouts.primary)
    }
}

function getLayout(state, monitorName) {
    var s = normalizeState(state)
    var key = monitorName && s.layouts[monitorName] ? monitorName : "primary"
    return s.layouts[key] ? cloneDeep(s.layouts[key]) : {}
}

function mergeWidget(state, id, patch, monitorName) {
    var baseState = normalizeState(state)
    var entry = catalogById(id)
    if (!entry) return baseState
    var mon = monitorName && typeof monitorName === "string" ? monitorName : "primary"
    var nextLayouts = cloneDeep(baseState.layouts)
    var targetLayout = nextLayouts[mon] ? cloneDeep(nextLayouts[mon]) : cloneDeep(nextLayouts.primary)
    var cur = targetLayout[id] ? targetLayout[id] : defaultInstance(entry)
    var p = patch && typeof patch === "object" ? patch : {}
    var mergedRaw = cloneDeep(cur)
    var pkeys = Object.keys(p)
    for (var i = 0; i < pkeys.length; i++) {
        var k = pkeys[i]
        if (k === "options") {
            var nextOpts = cloneObj(cur.options)
            var patchOpts = p.options && typeof p.options === "object" ? p.options : {}
            var okeys = Object.keys(patchOpts)
            for (var j = 0; j < okeys.length; j++) {
                nextOpts[okeys[j]] = patchOpts[okeys[j]]
            }
            mergedRaw.options = nextOpts
        } else if (k === "appearance") {
            var nextApp = cloneObj(cur.appearance)
            var patchApp = p.appearance && typeof p.appearance === "object" ? p.appearance : {}
            var akeys = Object.keys(patchApp)
            for (var a = 0; a < akeys.length; a++) {
                nextApp[akeys[a]] = patchApp[akeys[a]]
            }
            mergedRaw.appearance = nextApp
        } else {
            mergedRaw[k] = p[k]
        }
    }
    targetLayout[id] = normalizeWidget(id, mergedRaw)
    nextLayouts[mon] = targetLayout
    return {
        schemaVersion: SCHEMA_VERSION,
        enabled: baseState.enabled,
        locked: baseState.locked,
        layouts: nextLayouts,
        widgets: cloneDeep(nextLayouts.primary)
    }
}
