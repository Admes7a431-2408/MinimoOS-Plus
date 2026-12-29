// node tests/updates.test.js — notas de versión y reglas de comprobación.
const fs = require("fs"), path = require("path"), assert = require("assert")
const src = fs.readFileSync(path.join(__dirname, "../minimo-shell/Common/updates.js"), "utf8").replace(".pragma library", "")
const U = new Function(src + "; return { MIN_MANUAL, AUTO_EVERY, AUTO_FIRST, normVersion, parseChangelog, canCheck, autoDelay, sane, newerNotes, stale, parseLine, progress }")()

for (const [file, titles] of [["CHANGELOG.md", ["Nuevas funciones", "Correcciones", "Optimizaciones"]], ["CHANGELOG.en.md", ["New features", "Fixes", "Optimizations"]]]) {
    const v = U.parseChangelog(fs.readFileSync(path.join(__dirname, "../minimo-shell", file), "utf8"))
    assert.ok(v.length >= 1, file)
    const cur = fs.readFileSync(path.join(__dirname, "../minimo-shell/VERSION"), "utf8").trim()
    assert.ok(U.normVersion(v[0].version) === U.normVersion(cur) && !v[0].next && v[0].date, file + ": primero la versión instalada, con fecha")
    for (const x of v) for (const s of x.sections) assert.ok(titles.indexOf(s.title) >= 0, file + ": sección desconocida " + s.title)
    assert.ok(v[0].sections.every(s => s.items.length > 0))
}
// La versión de VERSION tiene su entrada en el CHANGELOG.
const ver = fs.readFileSync(path.join(__dirname, "../minimo-shell/VERSION"), "utf8").trim()
assert.ok(U.parseChangelog(fs.readFileSync(path.join(__dirname, "../minimo-shell/CHANGELOG.md"), "utf8")).some(v => U.normVersion(v.version) === U.normVersion(ver)), "VERSION en CHANGELOG")
assert.deepStrictEqual(U.parseChangelog("## 2.0.0\n### Correcciones\n"), [])   // sin puntos: se omite
assert.strictEqual(U.parseChangelog("## v2.0 — 2027-01-02\n### X\n- **a** `b`")[0].sections[0].items[0], "a b")

// Formatos V.x.y.z, Vx.y.z, x.y.z y beta con espacio.
for (const [heading, expected] of [
    ["## V.0.4.3 — 2026-12-29", "0.4.3"],
    ["## V0.4.3 — 2026-12-29", "0.4.3"],
    ["## 0.4.3 — 2026-12-29", "0.4.3"],
    ["## V.0.1.0 — 2026-12-29", "0.1.0"],
    ["## 1.2.10 beta — 2026-12-01", "1.2.10 beta"],
]) {
    const parsed = U.parseChangelog(heading + "\n### Nuevas funciones\n- ok")
    assert.strictEqual(parsed.length, 1, heading)
    assert.strictEqual(parsed[0].next, false, heading + ": no debe ser next")
    assert.strictEqual(parsed[0].version, expected, heading)
}
const remotePrefixed = "## V.0.4.3 — 2026-12-29\n### Nuevas funciones\n- a\n## V.0.1.0 — 2026-12-20\n### Nuevas funciones\n- b\n"
assert.deepStrictEqual(U.newerNotes(remotePrefixed, "V.0.1.0").map(v => v.version), ["0.4.3"])
assert.deepStrictEqual(U.newerNotes(remotePrefixed, "0.1.0").map(v => v.version), ["0.4.3"])
assert.deepStrictEqual(U.newerNotes(remotePrefixed, "V0.4.3"), [])
assert.deepStrictEqual(U.newerNotes(remotePrefixed, "0.4.3"), [])
assert.strictEqual(U.stale({ version: "V.0.4.3" }, "0.4.3"), false)
assert.strictEqual(U.stale({ version: "V0.4.3" }, "V.0.4.3"), false)
assert.strictEqual(U.stale({ version: "V.0.1.0" }, "V.0.4.3"), true)

// Reglas.
const now = 1e12
assert.strictEqual(U.canCheck(now, 0, false, true), true)
assert.strictEqual(U.canCheck(now, now - 1000, true, true), false, "nunca dos a la vez")
assert.strictEqual(U.canCheck(now, now - 30e3, false, true), false, "mínimo entre manuales")
assert.strictEqual(U.canCheck(now, now - 61e3, false, true), true)
assert.strictEqual(U.canCheck(now, now - 3600e3, false, false), false, "automática: una por día")
assert.strictEqual(U.canCheck(now, now - U.AUTO_EVERY, false, false), true)
assert.strictEqual(U.autoDelay(now, 0), U.AUTO_FIRST, "sin comprobaciones previas: a los 2 min")
assert.strictEqual(U.autoDelay(now, now - 3600e3), U.AUTO_EVERY - 3600e3)
assert.strictEqual(U.autoDelay(now, now - 10 * U.AUTO_EVERY), U.AUTO_FIRST, "atrasada: pronto, pero no en el arranque")
assert.strictEqual(U.autoDelay(now, now + 1e9), U.AUTO_EVERY, "reloj hacia atrás: tope de 24 h")
assert.strictEqual(U.canCheck(now, now + 1e9, false, true), true, "reloj hacia atrás: la manual sigue disponible")
assert.strictEqual(U.canCheck(now, now + 1e9, false, false), false, "reloj hacia atrás: la automática espera")
assert.strictEqual(U.sane("uptodate"), "uptodate"); assert.strictEqual(U.sane("raro"), "unknown"); assert.strictEqual(U.sane(undefined), "unknown")
// Novedades remotas: solo lo que no está instalado.
const remote = "## Próxima versión\n### X\n- p\n## 1.2.1 beta — 2026-10-25\n### Nuevas funciones\n- ojos\n## 1.2.0 beta — 2026-10-24\n### Nuevas funciones\n- laptop\n"
assert.deepStrictEqual(U.newerNotes(remote, "1.2.0 beta").map(v => v.version), ["1.2.1 beta"])
assert.deepStrictEqual(U.newerNotes(remote, "1.2.1 beta"), [])
assert.deepStrictEqual(U.newerNotes(remote, "0.9").map(v => v.version), ["1.2.1 beta"], "versión desconocida: solo la más nueva")
// Estado guardado viejo tras actualizar.
assert.strictEqual(U.stale({ version: "1.2.0 beta", state: "available" }, "1.2.1 beta"), true)
assert.strictEqual(U.stale({ version: "1.2.1 beta" }, "1.2.1 beta"), false)
assert.strictEqual(U.stale({}, "1.2.1 beta"), false)
// Líneas de progreso.
assert.deepStrictEqual(U.parseLine("@@STEP 3 9 Configuración de Hyprland"), { kind: "step", step: 3, total: 9, title: "Configuración de Hyprland" })
assert.deepStrictEqual(U.parseLine("@@NEEDS_SUDO cava ghostty").packages, ["cava", "ghostty"])
assert.strictEqual(U.parseLine("@@ERROR dirty").reason, "dirty")
assert.strictEqual(U.parseLine("@@VERSION 1.2.1 beta").version, "1.2.1 beta")
assert.strictEqual(U.parseLine("hola").kind, "")
assert.strictEqual(U.progress(9, 9), 1); assert.strictEqual(U.progress(0, 0), 0)
console.log("updates: changelog (es/en) y reglas OK")
