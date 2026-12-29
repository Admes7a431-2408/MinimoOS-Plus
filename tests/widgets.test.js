// Pruebas del sistema de widgets (node tests/widgets.test.js).
const fs = require("fs"), path = require("path"), assert = require("assert")
const src = fs.readFileSync(path.join(__dirname, "../minimo-shell/Common/widgets.js"), "utf8").replace(/^\.pragma library$/m, "")
const W = new Function(src + "; return { ZONES, getCatalog, catalogById, defaultState, normalizeState, mergeWidget }")()

// 1. ZONES: contiene las 5 zonas esperadas.
assert.deepStrictEqual(W.ZONES, ["top-left", "top-right", "bottom-left", "bottom-right", "center-dock"])

// 2. getCatalog(): 8 entradas; solo clock implementado y 7 planificados.
const catalog = W.getCatalog()
assert.strictEqual(catalog.length, 8)
const implemented = catalog.filter(w => w.status === "implemented")
const planned = catalog.filter(w => w.status === "planned")
assert.deepStrictEqual(implemented.map(w => w.id), ["clock"])
assert.strictEqual(planned.length, 7)
assert.strictEqual(W.catalogById("clock").activityTier, "always-lite")
assert.strictEqual(W.catalogById("nonexistent"), null)

// 3. defaultState(): schemaVersion 1, enabled true, instancia clock válida.
const def = W.defaultState()
assert.strictEqual(def.schemaVersion, 1)
assert.strictEqual(def.enabled, true)
assert.ok(def.widgets && def.widgets.clock)
assert.strictEqual(def.widgets.clock.id, "clock")
assert.strictEqual(def.widgets.clock.type, "clock")
assert.strictEqual(def.widgets.clock.enabled, true)
assert.strictEqual(def.widgets.clock.visible, true)
assert.strictEqual(def.widgets.clock.zone, "top-left")
assert.deepStrictEqual(def.widgets.clock.options, { showSeconds: false, showDate: true, format24h: true })

// 4. normalizeState(): tolera null/vacío/corrupto, conserva zonas/opciones válidas y rechaza zonas inválidas.
for (const bad of [null, undefined, "", "basura", 42, [], { widgets: "bad" }]) {
    const n = W.normalizeState(bad)
    assert.strictEqual(n.schemaVersion, 1)
    assert.strictEqual(n.enabled, true)
    assert.strictEqual(n.widgets.clock.zone, "top-left")
}
const custom = W.normalizeState({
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
assert.strictEqual(custom.enabled, false)
assert.strictEqual(custom.widgets.clock.visible, false)
assert.strictEqual(custom.widgets.clock.zone, "bottom-right")
assert.strictEqual(custom.widgets.clock.options.showSeconds, true)
assert.strictEqual(custom.widgets.clock.options.format24h, false)
assert.strictEqual(custom.widgets.clock.options.showDate, true)

const badZone = W.normalizeState({
    widgets: { clock: { zone: "mars-orbit", enabled: true } }
})
assert.strictEqual(badZone.widgets.clock.zone, "top-left")

// 5. mergeWidget(): actualiza campos y options de forma inmutable sin perder claves hermanas.
const s0 = W.defaultState()
const s1 = W.mergeWidget(s0, "clock", { enabled: false, visible: false, zone: "center-dock", options: { showSeconds: true } })
assert.strictEqual(s0.widgets.clock.enabled, true)
assert.strictEqual(s0.widgets.clock.visible, true)
assert.strictEqual(s0.widgets.clock.zone, "top-left")
assert.strictEqual(s0.widgets.clock.options.showSeconds, false)

assert.strictEqual(s1.widgets.clock.enabled, false)
assert.strictEqual(s1.widgets.clock.visible, false)
assert.strictEqual(s1.widgets.clock.zone, "center-dock")
assert.strictEqual(s1.widgets.clock.options.showSeconds, true)
assert.strictEqual(s1.widgets.clock.options.showDate, true)
assert.strictEqual(s1.widgets.clock.options.format24h, true)

console.log("widgets: 5 grupos de pruebas OK")
