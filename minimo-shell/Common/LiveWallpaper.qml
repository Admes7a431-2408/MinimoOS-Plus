// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "livewall.js" as LW

// Fondo animado: videos/GIF con mpvpaper y scenes de Wallpaper Engine con linux-wallpaperengine
// (ambos opcionales, AUR; un solo proceso a la vez, sin audio). Videos: un proceso para todos los
// monitores con decodificación por hardware. Scenes: scripts/wpe-run.py (15 fps pixel art, 30 el resto).
// Para gastar lo mínimo se pausa (IPC de mpv; SIGSTOP/SIGCONT en los scenes):
//   · cuando todos los monitores muestran un escritorio con ventanas (si la opción está activa),
//   · cuando nadie usa la PC (inactividad).
// Las ventanas se re-evalúan solo con eventos de Hyprland (sin sondeo) y solo con el fondo activo.
// Si el archivo guardado no existe (al iniciar o al elegirlo), se limpia liveWallpaper y
// vuelve el fondo estático. Tras pedir stop, un watchdog de 2 s (una sola vez) manda
// SIGTERM y luego SIGKILL si el proceso no termina, para liberar stopping.
Singleton {
    id: root
    property bool available: false          // mpvpaper (videos y GIF)
    property bool sceneAvailable: false     // linux-wallpaperengine (scenes del Workshop)
    readonly property bool anyAvailable: available || sceneAvailable
    readonly property bool active: anyAvailable && DisplayState.liveWallpaper !== ""
    readonly property bool running: player.running
    readonly property string sock: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/minimo-wallpaper.sock"
    property bool covered: false
    readonly property bool paused: (DisplayState.livePauseCovered && covered) || IdleState.idle
    readonly property var extensions: ["mp4", "webm", "mkv", "mov", "gif"]

    Process { running: true; command: ["sh", "-c", "command -v mpvpaper >/dev/null"]; onExited: code => root.available = code === 0 }
    Process { running: true; command: ["sh", "-c", "command -v linux-wallpaperengine >/dev/null"]; onExited: code => root.sceneAvailable = code === 0 }
    readonly property string wpeScript: Qt.resolvedUrl("../scripts/wpe-run.py").toString().replace("file://", "")
    readonly property string mpvScript: Qt.resolvedUrl("../scripts/mpv-wall.sh").toString().replace("file://", "")
    // Un scene se guarda como la ruta de su project.json.
    // ¿Hay motor para este fondo del Workshop ({ kind: "video" | "scene" })?
    function playable(w) { return w.kind === "scene" ? sceneAvailable : available }
    function isScene(path) { return path.endsWith("/project.json") }

    // Sin bindings en running/command: antes \`running: root.active\` se rompía al asignar
    // \`player.running = false\` para cambiar de archivo, y después de Quitar ya no arrancaba otro.
    // Ahora el ciclo lo decide Common/livewall.js (nunca dos procesos; reinicio tras exited).
    property var lw: LW.initial()
    readonly property string wanted: active ? DisplayState.liveWallpaper : ""
    property string checking: ""
    property int checkGen: 0
    property string appliedFit: "fill"
    property bool appliedHideWidgets: true
    onWantedChanged: sync()
    function mpvFitOpts(mode) {
        if (mode === "fit") return "panscan=0 keepaspect=yes"
        if (mode === "stretch") return "panscan=0 keepaspect=no"
        return "panscan=1.0 keepaspect=yes"
    }
    function restartCurrent() {
        if (!lw.running || lw.stopping) return
        // Detiene con stopping=true (no marca failed); al salir, onExited llama sync() con las opciones nuevas.
        applyWant("")
    }
    Connections {
        target: DisplayState
        function onLiveFitChanged() {
            if (root.active && root.lw.running && DisplayState.liveFit !== root.appliedFit) root.restartCurrent()
        }
        function onLiveHideWidgetsChanged() {
            if (root.active && root.lw.running && root.isScene(root.lw.current) && DisplayState.liveHideWidgets !== root.appliedHideWidgets) root.restartCurrent()
        }
    }
    function sync() {
        const path = wanted
        if (path !== "") {
            if (lw.running && lw.current === path && !lw.stopping) return
            root.checkGen++
            root.checking = path
            existsCheck.running = false
            // test no acepta -- (sale 2 aunque el archivo exista). Las rutas son absolutas.
            existsCheck.command = ["test", "-f", path]
            existsCheck.gen = root.checkGen
            existsCheck.running = true
            return
        }
        root.checkGen++
        root.checking = ""
        existsCheck.running = false
        applyWant("")
    }
    function applyWant(path) {
        const r = LW.want(lw, path, Date.now())
        lw = r.state
        if (r.act === "start") {
            const fit = DisplayState.liveFit
            const hide = DisplayState.liveHideWidgets
            root.appliedFit = fit
            root.appliedHideWidgets = hide
            // Borra un socket viejo (de un mpvpaper que murió) y `exec`: el PID es el de mpvpaper,
            // así que detener el Process le llega directo a él.
            if (isScene(lw.current))
                player.command = ["python3", "-I", root.wpeScript, "--scaling", fit, hide ? "--hide-widgets" : "--keep-widgets", lw.current].concat(Quickshell.screens.map(s => s.name))
            else {
                let sw = 1366, sh = 768
                if (Quickshell.screens.length > 0) {
                    sw = 0; sh = 0
                    for (let i = 0; i < Quickshell.screens.length; i++) {
                        const s = Quickshell.screens[i]
                        if (s.width * s.height > sw * sh) { sw = s.width; sh = s.height }
                    }
                }
                player.command = [root.mpvScript, root.sock, fit, root.mpvFitOpts(fit), String(sw), String(sh), lw.current]
            }
            player.running = true
            stopWatch.stop()
            killWatch.stop()
        } else if (r.act === "stop") {
            if (player.running) player.signal(18)   // SIGCONT: un scene en pausa (SIGSTOP) no atiende SIGTERM
            player.running = false
            stopWatch.restart()
        }
    }
    Process {
        id: existsCheck
        property int gen: 0
        onExited: code => {
            if (gen !== root.checkGen) return
            const path = root.checking
            root.checking = ""
            if (path === "" || root.wanted !== path) { Qt.callLater(root.sync); return }
            // 1 = no existe; otro no-cero (p. ej. uso inválido de test) no debe impedir el arranque.
            if (code === 1) {
                if (DisplayState.liveWallpaper !== "") DisplayState.setLiveWallpaper("")
                return
            }
            root.applyWant(path)
        }
    }
    Process {
        id: player
        onRunningChanged: if (running) { root.ipcRetries = 0; sendLater.restart() }
        onExited: {
            stopWatch.stop()
            killWatch.stop()
            root.lw = LW.exited(root.lw, Date.now())
            Qt.callLater(root.sync)
        }
    }
    // Solo corre después de un stop: 2 s, si sigue vivo SIGTERM; 400 ms después, SIGKILL.
    Timer { id: stopWatch; interval: 2000; repeat: false; onTriggered: {
        if (!player.running) return
        player.signal(15)
        killWatch.restart()
    } }
    Timer { id: killWatch; interval: 400; repeat: false; onTriggered: { if (player.running) player.signal(9) } }

    onPausedChanged: {
        send()
        if (!paused && pendingShuffle && root.active && DisplayState.liveShuffle > 0) root.shuffleNow()
    }
    // El socket aparece un instante después de arrancar mpv.
    Timer { id: sendLater; interval: 800; onTriggered: root.send() }
    // Estado de pausa pendiente de enviar a mpv (se fusiona: solo importa el último).
    property bool ipcDirty: false
    property int ipcRetries: 0
    // Cliente IPC mínimo: reintenta conectar (el socket tarda en aparecer o mpv está ocupado),
    // manda el comando, lee la respuesta de mpv (saltando eventos) y sale 0 solo si fue "success".
    readonly property string ipcHelper: [
        "import socket,sys,time,json",
        "p,m=sys.argv[1],(sys.argv[2]+'\\n').encode()",
        "for _ in range(10):",
        " s=socket.socket(socket.AF_UNIX)",
        " s.settimeout(1.5)",
        " try:",
        "  s.connect(p); s.sendall(m); b=b''",
        "  while True:",
        "   d=s.recv(4096)",
        "   if not d: break",
        "   b+=d",
        "   for l in b.split(b'\\n')[:-1]:",
        "    try: r=json.loads(l)",
        "    except ValueError: continue",
        "    if isinstance(r,dict) and 'error' in r: sys.exit(0 if r['error']=='success' else 1)",
        "   b=b[b.rfind(b'\\n')+1:]",
        " except OSError: pass",
        " finally: s.close()",
        " time.sleep(0.4)",
        "sys.exit(1)"
    ].join("\n")
    function send() {
        if (!player.running) return
        // Los scenes no tienen IPC: pausa = SIGSTOP (queda el último cuadro), reanudar = SIGCONT.
        if (isScene(lw.current)) { player.signal(root.paused ? 19 : 18); return }
        // Un envío en curso: se anota que hay un estado más nuevo y se manda al terminar.
        if (ipc.running) { ipcDirty = true; return }
        sendNow()
    }
    function sendNow() {
        ipcDirty = false
        retryIpc.stop()
        ipc.sentPause = root.paused
        ipc.command = ["python3", "-c", root.ipcHelper, root.sock, JSON.stringify({ command: ["set_property", "pause", root.paused] })]
        ipc.running = true
    }
    // Quickshell.execDetached no lanzaba el proceso de forma fiable (0.3.2): se usa un Process
    // propio con lectores de stdout/stderr.
    Process {
        id: ipc
        property bool sentPause: false
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: code => {
            // mpv ya no está (o ahora es un scene): nada que reintentar; el siguiente arranque reenvía.
            if (!player.running || root.isScene(root.lw.current)) { root.ipcDirty = false; root.ipcRetries = 0; return }
            // Cambió el estado deseado mientras se enviaba: mandar el último ya.
            if (root.ipcDirty || ipc.sentPause !== root.paused) { root.sendNow(); return }
            if (code === 0) { root.ipcRetries = 0; return }
            // Falló con mpv vivo: reintento con espera creciente, acotado.
            if (root.ipcRetries < 4) { root.ipcRetries++; retryIpc.interval = 500 * root.ipcRetries; retryIpc.restart() }
        }
    }
    Timer { id: retryIpc; repeat: false; onTriggered: root.send() }

    function evaluate() {
        const mons = Hyprland.monitors.values
        root.covered = mons.length > 0 && mons.every(m => m.activeWorkspace && m.activeWorkspace.toplevels.values.length > 0)
    }
    Connections {
        target: Hyprland
        enabled: root.active && DisplayState.livePauseCovered
        function onRawEvent(ev) {
            const n = ev.name
            if (n === "openwindow" || n === "closewindow" || n === "movewindowv2" || n === "workspacev2" || n === "focusedmonv2") refresh.restart()
        }
    }
    // Una sola actualización por ráfaga de eventos.
    // refreshToplevels() es asíncrono: se evalúa ya y otra vez a los 300 ms, cuando ya llegó.
    Timer { id: refresh; interval: 250; onTriggered: { Hyprland.refreshToplevels(); Qt.callLater(root.evaluate); refresh2.restart() } }
    Timer { id: refresh2; interval: 300; onTriggered: root.evaluate() }
    onActiveChanged: if (active) refresh.restart()
    // También se re-evalúa al cambiar la opción, al terminar de cargar el estado y al cambiar los monitores.
    Connections {
        target: DisplayState
        function onLivePauseCoveredChanged() { if (root.active) refresh.restart() }
        function onLoadedChanged() { if (DisplayState.loaded && root.active) refresh.restart() }
    }
    Connections {
        target: Hyprland.monitors
        function onValuesChanged() { if (root.active) refresh.restart() }
    }

    // Aleatorio: cada liveShuffle minutos cambia a otro video o scene del Workshop (se vuelve a listar cada vez,
    // así entran los recién descargados). Si el fondo está en pausa cuando vence el tiempo, difiere el cambio
    // hasta que vuelva a quedar visible para no gastar recursos con ventanas encima ni perder el turno.
    property bool pendingShuffle: false
    readonly property string workshopScript: Qt.resolvedUrl("../scripts/workshop-videos.py").toString().replace("file://", "")
    function shuffleNow() {
        pendingShuffle = false
        if (shuffleTimer.running) shuffleTimer.restart()
        if (!shuffler.running) shuffler.running = true
    }
    Timer {
        id: shuffleTimer
        interval: DisplayState.liveShuffle * 60000
        repeat: true
        running: root.active && DisplayState.liveShuffle > 0
        onRunningChanged: if (!running) root.pendingShuffle = false
        onTriggered: {
            if (root.paused) root.pendingShuffle = true
            else root.shuffleNow()
        }
    }
    Process {
        id: shuffler
        property var found: []
        command: ["python3", "-I", root.workshopScript]
        onStarted: found = []
        stdout: SplitParser {
            onRead: line => {
                const f = line.split("\t")
                if (f.length < 4 || f[1] === "" || f[1] === DisplayState.liveWallpaper) return
                if (f[3] === "scene" ? root.sceneAvailable : root.available) shuffler.found.push(f[1])
            }
        }
        onExited: if (found.length > 0) DisplayState.setLiveWallpaper(found[Math.floor(Math.random() * found.length)])
    }

    function isAnimated(path) {
        const m = path.toLowerCase().match(/\.([a-z0-9]+)$/)
        return !!m && extensions.indexOf(m[1]) >= 0
    }
}
