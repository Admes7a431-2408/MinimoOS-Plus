// Pruebas del lanzador (node tests/apps.test.js).
const fs = require("fs"), path = require("path"), assert = require("assert")
const src = fs.readFileSync(path.join(__dirname, "../minimo-shell/Common/apps.js"), "utf8").replace(/^\.pragma library$/m, "")
const A = new Function(src + "; return { categoryOf, score, record, top, cleanUsage, toggleFav, categories }")()
const D = 24 * 3600 * 1000, now = 1e12
// 1. Categorías: precedencia y fallback.
assert.equal(A.categoryOf(["Utility", "Game"]), "Juegos")
assert.equal(A.categoryOf(["Network", "WebBrowser"]), "Internet")
assert.equal(A.categoryOf(["Development", "TextEditor"]), "Desarrollo")
assert.equal(A.categoryOf(["System", "TerminalEmulator"]), "Sistema")
assert.equal(A.categoryOf(["Graphics"]), "Multimedia")
assert.equal(A.categoryOf([]), "Utilidades"); assert.equal(A.categoryOf(undefined), "Utilidades")
// 2. record no muta y acumula; el peso decae a la mitad a los 30 días.
const u0 = {}; const u1 = A.record(u0, "a", now); assert.deepEqual(u0, {}); assert.equal(u1.a.n, 1)
const u2 = A.record(u1, "a", now); assert.equal(u2.a.n, 2)
assert.ok(Math.abs(A.score(u2.a, now + 30 * D) - 1) < 1e-9)
assert.equal(A.score(undefined, now), 0); assert.equal(A.score({ n: -1, t: now }, now), 0)
// 3. top: umbral, orden, límite, ids inexistentes se ignoran.
let u = {}; for (let i = 0; i < 5; i++) u = A.record(u, "alta", now); u = A.record(A.record(u, "media", now), "media", now); u = A.record(u, "una", now)
assert.deepEqual(A.top(u, now, ["una", "media", "alta", "fantasma"], 10), ["alta", "media"])
assert.deepEqual(A.top(u, now, ["una", "media", "alta"], 1), ["alta"])
// 4. Lo viejo cede: 5 usos hace 120 días (5/16) < 2 usos hoy.
let v = {}; for (let i = 0; i < 6; i++) v = A.record(v, "vieja", now - 120 * D); v = A.record(A.record(v, "nueva", now), "nueva", now)
assert.deepEqual(A.top(v, now, ["vieja", "nueva"], 5), ["nueva"])
// 5. cleanUsage descarta basura.
assert.deepEqual(A.cleanUsage({ a: { n: 2, t: 5 }, b: { n: "x", t: 1 }, c: null, d: { n: 1 } }), { a: { n: 2, t: 5 } })
assert.deepEqual(A.cleanUsage(null), {}); assert.deepEqual(A.cleanUsage([1]), {})
// 6. toggleFav: agrega al final, quita, sin duplicados.
let f = A.toggleFav([], "x"); f = A.toggleFav(f, "y"); assert.deepEqual(f, ["x", "y"])
assert.deepEqual(A.toggleFav(f, "x"), ["y"]); assert.deepEqual(A.toggleFav(["x", 3], "z"), ["x", "z"])
console.log("apps: 6 grupos de pruebas OK")
