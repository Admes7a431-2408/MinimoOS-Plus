// SPDX-License-Identifier: MIT
// Copyright (c) 2026 byAdmes — MinimoOS+
.pragma library
// Lógica pura del sistema de widgets (sin dependencias de Quickshell):
// catálogo, zonas, estado por defecto, normalización y actualización inmutable.

var SCHEMA_VERSION = 1

var ZONES = ["top-left", "top-right", "bottom-left", "bottom-right", "center-dock"]

var CATALOG = [
    {
        id: "clock",
        name: "Reloj",
        description: "Hora actual y fecha opcional en el escritorio.",
        icon: "sun",
        status: "implemented",
        activityTier: "always-lite",
        defaultZone: "top-left",
        defaultSize: { width: 252, height: 112 },
        defaultOptions: { showSeconds: false, showDate: true, format24h: true }
    },
    {
        id: "notes",
        name: "Notas rápidas",
        description: "Acceso directo a tus notas guardadas.",
        icon: "note",
        status: "planned",
        activityTier: "visible-only",
        defaultZone: "top-right",
        defaultSize: { width: 280, height: 220 },
        defaultOptions: {}
    },
    {
        id: "calendar",
        name: "Calendario",
        description: "Fecha actual y próximos eventos.",
        icon: "desktops",
        status: "planned",
        activityTier: "on-demand",
        defaultZone: "top-right",
        defaultSize: { width: 280, height: 260 },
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
        defaultSize: { width: 260, height: 160 },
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
        defaultSize: { width: 280, height: 220 },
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
        defaultSize: { width: 300, height: 220 },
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
        defaultSize: { width: 280, height: 160 },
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
        defaultSize: { width: 240, height: 130 },
        defaultOptions: {}
    }
]

function cloneObj(o) {
    if (!o || typeof o !== "object" || Array.isArray(o)) return {}
    var out = {}
    var keys = Object.keys(o)
    for (var i = 0; i < keys.length; i++) {
        var k = keys[i]
        out[k] = o[k]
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

function defaultInstance(entry) {
    return {
        id: entry.id,
        type: entry.id,
        enabled: entry.status === "implemented",
        visible: entry.status === "implemented",
        monitor: "primary",
        zone: entry.defaultZone,
        x: 0,
        y: 0,
        width: entry.defaultSize.width,
        height: entry.defaultSize.height,
        pinned: false,
        activityTier: entry.activityTier,
        options: cloneObj(entry.defaultOptions)
    }
}

function defaultState() {
    var clock = catalogById("clock")
    var widgets = {}
    if (clock) widgets.clock = defaultInstance(clock)
    return {
        schemaVersion: SCHEMA_VERSION,
        enabled: true,
        widgets: widgets
    }
}

function normalizeWidget(id, raw) {
    var entry = catalogById(id)
    if (!entry) return null
    var base = defaultInstance(entry)
    if (!raw || typeof raw !== "object" || Array.isArray(raw)) return base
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
    return {
        id: entry.id,
        type: entry.id,
        enabled: typeof raw.enabled === "boolean" ? raw.enabled : base.enabled,
        visible: typeof raw.visible === "boolean" ? raw.visible : base.visible,
        monitor: typeof raw.monitor === "string" && raw.monitor.length > 0 ? raw.monitor : base.monitor,
        zone: isZone(raw.zone) ? raw.zone : base.zone,
        x: isFinite(raw.x) ? Number(raw.x) : base.x,
        y: isFinite(raw.y) ? Number(raw.y) : base.y,
        width: isFinite(raw.width) && Number(raw.width) >= 120 ? Number(raw.width) : base.width,
        height: isFinite(raw.height) && Number(raw.height) >= 64 ? Number(raw.height) : base.height,
        pinned: typeof raw.pinned === "boolean" ? raw.pinned : base.pinned,
        activityTier: entry.activityTier,
        options: opts
    }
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
    var widgets = {}
    var src = obj.widgets && typeof obj.widgets === "object" && !Array.isArray(obj.widgets) ? obj.widgets : {}
    var keys = Object.keys(src)
    for (var i = 0; i < keys.length; i++) {
        var id = keys[i]
        var norm = normalizeWidget(id, src[id])
        if (norm) widgets[id] = norm
    }
    if (!widgets.clock) {
        widgets.clock = defaultInstance(catalogById("clock"))
    }
    return {
        schemaVersion: SCHEMA_VERSION,
        enabled: typeof obj.enabled === "boolean" ? obj.enabled : true,
        widgets: widgets
    }
}

function mergeWidget(state, id, patch) {
    var baseState = normalizeState(state)
    var entry = catalogById(id)
    if (!entry) return baseState
    var cur = baseState.widgets[id] ? baseState.widgets[id] : defaultInstance(entry)
    var p = patch && typeof patch === "object" ? patch : {}
    var mergedRaw = cloneObj(cur)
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
        } else {
            mergedRaw[k] = p[k]
        }
    }
    var nextWidgets = cloneObj(baseState.widgets)
    nextWidgets[id] = normalizeWidget(id, mergedRaw)
    return {
        schemaVersion: SCHEMA_VERSION,
        enabled: baseState.enabled,
        widgets: nextWidgets
    }
}
