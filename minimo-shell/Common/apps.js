// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
.pragma library
// Lógica pura del lanzador (tests/apps.test.js): categorías, uso reciente (frecuencia con
// decaimiento) y favoritas. Sin dependencias de Quickshell.

// Categorías mostradas (clave en español = texto de la interfaz). Cada app cae en UNA, por
// precedencia: la primera de esta lista cuyas categorías freedesktop coincidan.
var categories = [
    { name: "Juegos", match: ["Game"] },
    { name: "Desarrollo", match: ["Development", "IDE"] },
    { name: "Multimedia", match: ["AudioVideo", "Audio", "Video", "Graphics"] },
    { name: "Oficina", match: ["Office"] },
    { name: "Internet", match: ["Network", "WebBrowser", "Email", "InstantMessaging", "Chat"] },
    { name: "Sistema", match: ["System", "Settings", "PackageManager", "Monitor"] }
]
var OTHER = "Utilidades"

function categoryOf(cats) {
    const set = cats || []
    for (const c of categories) for (const m of c.match) if (set.indexOf(m) >= 0) return c.name
    return OTHER
}

// Uso: { n, t } = lanzamientos ponderados al instante t (ms). Vida media de 30 días: una app
// muy usada hace meses cede su lugar a las de ahora.
var HALF_LIFE = 30 * 24 * 3600 * 1000
var MIN_SCORE = 1.5          // al menos ~2 lanzamientos recientes para contar como "frecuente"

function score(u, now) {
    if (!u || !(u.n > 0)) return 0
    return u.n * Math.pow(0.5, Math.max(0, now - u.t) / HALF_LIFE)
}
// Registra un lanzamiento. Devuelve un objeto nuevo (no muta `usage`).
function record(usage, id, now) {
    const out = Object.assign({}, usage || {})
    out[id] = { n: score(out[id], now) + 1, t: now }
    return out
}
// ids más usados (de los `valid`), de mayor a menor; desempata por nombre.
function top(usage, now, valid, limit) {
    return valid.map(id => ({ id: id, s: score((usage || {})[id], now) }))
        .filter(x => x.s >= MIN_SCORE)
        .sort((a, b) => b.s - a.s || (a.id < b.id ? -1 : 1))
        .slice(0, limit).map(x => x.id)
}
// Quita ids que ya no existen y pasa a un objeto limpio (estado guardado a mano o viejo).
function cleanUsage(raw) {
    const out = {}
    if (!raw || typeof raw !== "object") return out
    for (const k of Object.keys(raw)) {
        const u = raw[k]
        if (u && isFinite(u.n) && u.n > 0 && isFinite(u.t)) out[k] = { n: Number(u.n), t: Number(u.t) }
    }
    return out
}
// Favoritas: alterna `id` (al final si se agrega). Sin duplicados.
function toggleFav(favs, id) {
    const list = (favs || []).filter(x => typeof x === "string")
    return list.indexOf(id) >= 0 ? list.filter(x => x !== id) : list.concat([id])
}
