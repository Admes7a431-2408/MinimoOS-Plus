// Pruebas del sistema de widgets adaptativos v2 (node tests/widgets.test.js).
const fs = require("fs"), path = require("path"), assert = require("assert")
const src = fs.readFileSync(path.join(__dirname, "../minimo-shell/Common/widgets.js"), "utf8").replace(/^\.pragma library$/m, "")
const W = new Function(src + "; return { ZONES, SCHEMA_VERSION, CELL_W, CELL_H, GAP, getCatalog, catalogById, defaultState, normalizeWidget, normalizeState, mergeWidget, gridMetrics, spanToPixels, cellToPixels, pixelToCell, clampSpan, clampPlacement, rectsOverlap, hasOverlap, findFreeSpot, formatLabel }")()

// 1. ZONES & catálogo: 8 entradas; clock y calendar implementados, 6 planificados.
assert.deepStrictEqual(W.ZONES, ["top-left", "top-right", "bottom-left", "bottom-right", "center-dock"])
const catalog = W.getCatalog()
assert.strictEqual(catalog.length, 8)
const implemented = catalog.filter(w => w.status === "implemented").map(w => w.id).sort()
const planned = catalog.filter(w => w.status === "planned")
assert.deepStrictEqual(implemented, ["calendar", "clock"])
assert.strictEqual(planned.length, 6)
assert.strictEqual(W.catalogById("clock").activityTier, "always-lite")
assert.strictEqual(W.catalogById("calendar").activityTier, "on-demand")
assert.strictEqual(W.catalogById("nonexistent"), null)

// 2. defaultState(): schemaVersion 2, enabled true, locked false, layouts.primary.
const def = W.defaultState()
assert.strictEqual(def.schemaVersion, 2)
assert.strictEqual(def.enabled, true)
assert.strictEqual(def.locked, false)
assert.ok(def.layouts && def.layouts.primary && def.layouts.primary.clock)
assert.strictEqual(def.layouts.primary.clock.id, "clock")
assert.strictEqual(def.layouts.primary.clock.cols, 2)
assert.strictEqual(def.layouts.primary.clock.rows, 1)
assert.deepStrictEqual(def.layouts.primary.clock.options, { showSeconds: false, showDate: true, format24h: true })

// 3. Migración v1 -> v2 y tolerancia a entradas corruptas.
for (const bad of [null, undefined, "", "basura", 42, [], { layouts: "bad" }]) {
    const n = W.normalizeState(bad)
    assert.strictEqual(n.schemaVersion, 2)
    assert.strictEqual(n.enabled, true)
    assert.strictEqual(n.locked, false)
    assert.ok(n.layouts.primary.clock)
}
const migrated = W.normalizeState({
    schemaVersion: 1,
    enabled: false,
    widgets: {
        clock: {
            enabled: true,
            visible: false,
            zone: "bottom-right",
            options: { showSeconds: true, format24h: false }
        }
    }
})
assert.strictEqual(migrated.schemaVersion, 2)
assert.strictEqual(migrated.enabled, false)
assert.ok(migrated.layouts.primary.clock)
assert.strictEqual(migrated.layouts.primary.clock.visible, false)
assert.strictEqual(migrated.layouts.primary.clock.options.showSeconds, true)
assert.strictEqual(migrated.layouts.primary.clock.options.format24h, false)
assert.strictEqual(migrated.layouts.primary.clock.options.showDate, true)

// 4. Aislamiento de layouts multimonitor.
const multi = W.normalizeState({
    schemaVersion: 2,
    enabled: true,
    locked: true,
    layouts: {
        "eDP-1": {
            clock: { col: 0, row: 0, cols: 2, rows: 1, enabled: true, visible: true }
        },
        "HDMI-A-1": {
            calendar: { col: 1, row: 1, cols: 2, rows: 2, enabled: true, visible: true, options: { weekStartsMonday: false } }
        }
    }
})
assert.strictEqual(multi.locked, true)
assert.ok(multi.layouts["eDP-1"].clock)
assert.ok(!multi.layouts["eDP-1"].calendar)
assert.ok(multi.layouts["HDMI-A-1"].calendar)
assert.strictEqual(multi.layouts["HDMI-A-1"].calendar.options.weekStartsMonday, false)

// 5. Helpers geométricos de grilla.
const m = W.gridMetrics(1920, 1080)
assert.ok(m.cols >= 4 && m.rows >= 3)
assert.strictEqual(m.cellW, W.CELL_W)
assert.strictEqual(m.cellH, W.CELL_H)
assert.strictEqual(m.gap, W.GAP)

const tiny = W.gridMetrics(400, 300)
assert.ok(tiny.cols >= 4 && tiny.rows >= 3)

const px2x1 = W.spanToPixels(2, 1)
assert.strictEqual(px2x1.width, 2 * W.CELL_W + W.GAP)
assert.strictEqual(px2x1.height, W.CELL_H)

const pos = W.cellToPixels(2, 1, m)
assert.deepStrictEqual(W.pixelToCell(pos.x, pos.y, m), { col: 2, row: 1 })
assert.strictEqual(W.formatLabel(2, 2), "2x2")

// 6. Clamping de span y posición dentro de la grilla.
const sp = W.clampSpan("clock", 99, 0, m)
assert.strictEqual(sp.cols, 6)
assert.strictEqual(sp.rows, 1)

const placed = W.clampPlacement({ id: "clock", col: 99, row: -3, cols: 2, rows: 2 }, m)
assert.strictEqual(placed.col, m.cols - placed.cols)
assert.strictEqual(placed.row, 0)

// 7. Superposición y búsqueda de espacio libre.
assert.strictEqual(W.rectsOverlap({ col: 0, row: 0, cols: 2, rows: 1 }, { col: 1, row: 0, cols: 2, rows: 1 }), true)
assert.strictEqual(W.rectsOverlap({ col: 0, row: 0, cols: 2, rows: 1 }, { col: 2, row: 0, cols: 2, rows: 1 }), false)
assert.strictEqual(W.rectsOverlap({ col: 0, row: 0, cols: 2, rows: 2 }, { col: 0, row: 2, cols: 2, rows: 1 }), false)

const map = {
    clock: { id: "clock", enabled: true, visible: true, col: 0, row: 0, cols: 2, rows: 1 }
}
assert.strictEqual(W.hasOverlap(map, { col: 1, row: 0, cols: 2, rows: 1 }, "calendar"), true)
assert.strictEqual(W.hasOverlap(map, { col: 0, row: 0, cols: 2, rows: 1 }, "clock"), false)
const free = W.findFreeSpot(map, 2, 2, m, "calendar")
assert.strictEqual(W.hasOverlap(map, { col: free.col, row: free.row, cols: 2, rows: 2 }, "calendar"), false)

// 8. mergeWidget(): inmutable y preserva opciones hermanas.
const s0 = W.defaultState()
const s1 = W.mergeWidget(s0, "clock", { enabled: false, visible: false, options: { showSeconds: true } })
assert.strictEqual(s0.widgets.clock.enabled, true)
assert.strictEqual(s0.widgets.clock.options.showSeconds, false)
assert.strictEqual(s1.widgets.clock.enabled, false)
assert.strictEqual(s1.widgets.clock.visible, false)
assert.strictEqual(s1.widgets.clock.options.showSeconds, true)
assert.strictEqual(s1.widgets.clock.options.showDate, true)
assert.strictEqual(s1.widgets.clock.options.format24h, true)

console.log("widgets: 8 grupos de pruebas OK")
