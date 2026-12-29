// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../Common"

// Ventana del Monitor de rendimiento de Minimo OS (Fase 3: tarjetas de recursos + monitor.py).
PanelWindow {
    id: win
    readonly property bool open: MonitorState.open
    screen: MonitorState.targetScreen ? MonitorState.targetScreen : (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)

    // Estado de datos en memoria (máx. 60 s = 30 muestras cada 2 s)
    property var snap: null
    property bool loaded: false
    property var cpuHist: []
    property var rxHist: []
    property var txHist: []
    readonly property int maxHist: 30

    // Estado de procesos (Fase 4)
    property string sortBy: "cpu"          // "name" | "cpu" | "mem"
    property bool sortAsc: false
    property string searchQuery: ""
    property int confirmPid: -1
    property string confirmName: ""
    property var displayedProcs: []
    property string procMsg: ""
    property bool procMsgErr: false
    readonly property string currentUser: Quickshell.env("USER") || ""

    property real t: open ? 1 : 0
    Behavior on t { NumberAnimation { duration: Theme.durClose; easing.type: Easing.OutQuint } }

    visible: open || t > 0.01
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: -1
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "minimo-monitor"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onOpenChanged: {
        if (open) {
            card.forceActiveFocus()
        } else {
            loaded = false
            snap = null
            cpuHist = []
            rxHist = []
            txHist = []
            displayedProcs = []
            cancelConfirm()
            searchInput.text = ""
            searchQuery = ""
            procMsg = ""
            cpuChart.requestPaint()
            netChart.requestPaint()
        }
    }

    function cancelConfirm() {
        confirmTimer.stop()
        if (confirmPid !== -1) {
            confirmPid = -1
            confirmName = ""
            rebuildProcs()
        }
    }

    function showProcMsg(msg, isErr) {
        procMsg = msg
        procMsgErr = isErr
        procMsgTimer.restart()
    }

    function isProtectedProc(p) {
        if (!p) return true
        const n = (p.name || "").toLowerCase()
        if (n === "hyprland" || n === "quickshell" || n === "qs" || n === "monitor.py") return true
        if (n.indexOf("monitor.py") !== -1) return true
        if (currentUser && p.user && p.user !== currentUser) return true
        return false
    }

    function toggleSort(col) {
        if (confirmPid !== -1) return
        if (sortBy === col) {
            sortAsc = !sortAsc
        } else {
            sortBy = col
            sortAsc = (col === "name")
        }
        rebuildProcs()
    }

    function sortArrow(col) {
        if (sortBy !== col) return ""
        return sortAsc ? " ↑" : " ↓"
    }

    function rebuildProcs() {
        // Mientras haya confirmación pendiente, congelamos el orden y contenido visible.
        if (confirmPid !== -1) return
        const raw = (win.snap && win.snap.procs) ? win.snap.procs : []
        const q = searchQuery.trim().toLowerCase()
        let arr = []
        for (let i = 0; i < raw.length; i++) {
            const p = raw[i]
            if (q && (p.name || "").toLowerCase().indexOf(q) === -1) continue
            arr.push(p)
        }
        const key = sortBy
        const dir = sortAsc ? 1 : -1
        arr.sort((a, b) => {
            if (key === "name") {
                const na = (a.name || "").toLowerCase()
                const nb = (b.name || "").toLowerCase()
                if (na < nb) return -1 * dir
                if (na > nb) return 1 * dir
                return a.pid - b.pid
            }
            if (key === "mem") return ((a.mem - b.mem) * dir) || ((b.cpu - a.cpu)) || (a.pid - b.pid)
            return ((a.cpu - b.cpu) * dir) || ((b.mem - a.mem)) || (a.pid - b.pid)
        })
        displayedProcs = arr
    }

    function requestKill(p) {
        if (!p || isProtectedProc(p)) {
            showProcMsg(I18n.tr("Proceso protegido"), true)
            return
        }
        if (confirmPid === p.pid) {
            // Segundo clic: verificar y enviar SIGTERM
            const pid = p.pid
            const name = p.name || ""
            confirmTimer.stop()
            confirmPid = -1
            confirmName = ""
            killProc.targetPid = pid
            killProc.targetName = name
            killProc.command = [
                "python3", "-c",
                "import sys, json, getpass, psutil\n" +
                "pid, expected = int(sys.argv[1]), sys.argv[2]\n" +
                "blocked = {'hyprland', 'quickshell', 'qs'}\n" +
                "try:\n" +
                "  p = psutil.Process(pid)\n" +
                "  name = p.name()\n" +
                "  if name != expected:\n" +
                "    print(json.dumps({'ok': False, 'msg': 'El PID cambió de proceso'})); sys.exit(0)\n" +
                "  cmd = ' '.join(p.cmdline()).lower()\n" +
                "  if name.lower() in blocked or 'monitor.py' in cmd:\n" +
                "    print(json.dumps({'ok': False, 'msg': 'Proceso protegido'})); sys.exit(0)\n" +
                "  if p.username() != getpass.getuser():\n" +
                "    print(json.dumps({'ok': False, 'msg': 'Sin permiso (otro usuario)'})); sys.exit(0)\n" +
                "  p.terminate()\n" +
                "  print(json.dumps({'ok': True, 'msg': 'Señal SIGTERM enviada a ' + name}))\n" +
                "except psutil.NoSuchProcess:\n" +
                "  print(json.dumps({'ok': False, 'msg': 'El proceso ya terminó'}))\n" +
                "except psutil.AccessDenied:\n" +
                "  print(json.dumps({'ok': False, 'msg': 'Sin permiso para cerrar'}))\n" +
                "except Exception as e:\n" +
                "  print(json.dumps({'ok': False, 'msg': str(e)}))\n",
                String(pid),
                name
            ]
            killProc.running = true
        } else {
            confirmPid = p.pid
            confirmName = p.name || ""
            confirmTimer.restart()
        }
    }

    function handleEscape() {
        if (confirmPid !== -1) { cancelConfirm(); return }
        if (searchQuery.length > 0) {
            searchInput.text = ""
            searchQuery = ""
            rebuildProcs()
            return
        }
        MonitorState.hide()
    }

    Timer {
        id: confirmTimer
        interval: 3000
        onTriggered: win.cancelConfirm()
    }

    Timer {
        id: procMsgTimer
        interval: 3500
        onTriggered: win.procMsg = ""
    }

    Connections {
        target: Theme
        function onDarkChanged() {
            cpuChart.requestPaint()
            netChart.requestPaint()
        }
        function onHighContrastChanged() {
            cpuChart.requestPaint()
            netChart.requestPaint()
        }
    }

    Process {
        id: killProc
        property int targetPid: -1
        property string targetName: ""
        stdout: SplitParser {
            onRead: line => {
                if (!line || !line.trim()) return
                try {
                    const res = JSON.parse(line)
                    win.showProcMsg(res.msg || (res.ok ? I18n.tr("Proceso cerrado") : I18n.tr("Error")), !res.ok)
                } catch (e) {
                    win.showProcMsg(I18n.tr("Error al cerrar proceso"), true)
                }
                win.rebuildProcs()
            }
        }
    }

    // Proceso persistente: corre solo mientras win.open sea true.
    Process {
        id: monProc
        running: win.open
        command: [Qt.resolvedUrl("../scripts/monitor.py").toString().replace("file://", "")]
        stdout: SplitParser {
            onRead: line => {
                if (!line || !line.trim()) return
                try {
                    const data = JSON.parse(line)
                    win.snap = data
                    win.loaded = true

                    const ch = win.cpuHist.slice()
                    ch.push(data.cpu ? data.cpu.total : 0)
                    if (ch.length > win.maxHist) ch.shift()
                    win.cpuHist = ch

                    const rh = win.rxHist.slice()
                    rh.push(data.net ? data.net.rx : 0)
                    if (rh.length > win.maxHist) rh.shift()
                    win.rxHist = rh

                    const th = win.txHist.slice()
                    th.push(data.net ? data.net.tx : 0)
                    if (th.length > win.maxHist) th.shift()
                    win.txHist = th

                    cpuChart.requestPaint()
                    netChart.requestPaint()
                    win.rebuildProcs()
                } catch (e) {
                    console.warn("monitor.py JSON inválido:", e)
                }
            }
        }
    }

    // Helpers de formato legible
    function fmtGiB(bytes) {
        if (bytes === undefined || bytes === null || isNaN(bytes)) return "—"
        return (bytes / (1024 * 1024 * 1024)).toFixed(1) + " GiB"
    }
    function fmtMemShort(bytes) {
        if (bytes === undefined || bytes === null || isNaN(bytes)) return "—"
        const mb = bytes / (1024 * 1024)
        if (mb >= 1024) return (mb / 1024).toFixed(1) + " G"
        return Math.round(mb) + " M"
    }
    function fmtRate(bps) {
        if (bps === undefined || bps === null || isNaN(bps)) return "—"
        if (bps < 1024 * 1024) return (bps / 1024).toFixed(1) + " KB/s"
        return (bps / (1024 * 1024)).toFixed(2) + " MB/s"
    }
    function fmtFreq(mhz) {
        if (!mhz) return "—"
        return (mhz / 1000).toFixed(2) + " GHz"
    }

    // Velo + clic afuera cierra.
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.14 * win.t)
        MouseArea { anchors.fill: parent; onClicked: MonitorState.hide() }
    }

    // Sombra de la tarjeta.
    Rectangle {
        x: card.x; y: card.y; width: card.width; height: card.height
        radius: card.radius; color: Theme.card
        opacity: win.t; scale: card.scale
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true; shadowColor: Theme.shadow
            shadowBlur: 0.75; blurMax: 24; shadowVerticalOffset: 8; autoPaddingEnabled: true
        }
    }

    // Tarjeta principal centrada (880×540 con límite seguro en pantallas pequeñas).
    Rectangle {
        id: card
        width: Math.min(880, win.width - 80)
        height: Math.min(540, win.height - 80)
        anchors.centerIn: parent
        radius: Theme.radiusCard
        color: Theme.card
        border.width: Theme.highContrast ? 1 : 0
        border.color: Theme.track
        opacity: win.t
        scale: 0.94 + 0.06 * win.t
        clip: true
        focus: true
        Keys.onEscapePressed: win.handleEscape()

        MouseArea { anchors.fill: parent } // no cerrar al hacer clic dentro

        // Cabecera
        Item {
            id: header
            anchors { top: parent.top; left: parent.left; right: parent.right }
            height: 48

            Row {
                anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                spacing: Theme.space3
                Text {
                    text: I18n.tr("Monitor del sistema")
                    color: Theme.textPrimary
                    font.family: Theme.font
                    font.pixelSize: Theme.fontHeading
                    font.weight: Font.DemiBold
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    visible: !win.loaded
                    text: I18n.tr("Cargando…")
                    color: Theme.textSecondary
                    font.family: Theme.font
                    font.pixelSize: Theme.fontCaption
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Rectangle {
                id: btopBtn
                anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                width: 60; height: Theme.controlH - 2
                radius: Theme.radiusCircle
                color: btopMa.containsMouse ? Theme.hover : Theme.field
                Behavior on color { ColorAnimation { duration: Theme.durMicro } }
                Text {
                    anchors.centerIn: parent
                    text: "btop"
                    color: Theme.textPrimary
                    font.family: Theme.font
                    font.pixelSize: Theme.fontCaption
                    font.weight: Font.Medium
                }
                MouseArea {
                    id: btopMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached(["ghostty", "-e", "btop"])
                }
            }

            Rectangle {
                anchors { bottom: parent.bottom; left: parent.left; right: parent.right; leftMargin: 16; rightMargin: 16 }
                height: 1
                color: Theme.track
            }
        }

        // Cuerpo de dos columnas fijas: métricas ~58%, procesos ~42% (sin scroll en 880×540)
        RowLayout {
            id: bodyRow
            anchors {
                top: header.bottom; bottom: parent.bottom
                left: parent.left; right: parent.right
                topMargin: 12; bottomMargin: 12
                leftMargin: 16; rightMargin: 16
            }
            spacing: 12

            // --- COLUMNA IZQUIERDA (~58%): Recursos ---
            ColumnLayout {
                readonly property int fixedW: Math.floor((bodyRow.width - bodyRow.spacing) * 0.58)
                Layout.preferredWidth: fixedW
                Layout.minimumWidth: fixedW
                Layout.maximumWidth: fixedW
                Layout.fillHeight: true
                spacing: 8

                // Tarjeta CPU
                Rectangle {
                    id: cpuCard
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 164
                    radius: Theme.radiusSection
                    color: Theme.subtle
                    clip: true

                    readonly property var c: win.snap && win.snap.cpu ? win.snap.cpu : null
                    readonly property bool hot: c ? (c.total > 85 || (c.temp !== null && c.temp >= 85)) : false

                    ColumnLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 12; topMargin: 10; bottomMargin: 10 }
                        spacing: 6

                        // Fila superior: CPU % + temp + freq
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: "CPU"
                                color: Theme.textSecondary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontCaption
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: cpuCard.c ? Math.round(cpuCard.c.total) + "%" : "—"
                                color: cpuCard.hot ? Theme.danger : Theme.textPrimary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontHeading + 2
                                font.weight: Font.DemiBold
                                font.features: ({ "tnum": 1 })
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: cpuCard.c && cpuCard.c.temp !== null ? cpuCard.c.temp + " °C" : "—"
                                color: (cpuCard.c && cpuCard.c.temp !== null && cpuCard.c.temp >= 85) ? Theme.danger : Theme.textSecondary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontCaption
                                font.weight: Font.Medium
                                font.features: ({ "tnum": 1 })
                            }
                            Text {
                                text: cpuCard.c ? win.fmtFreq(cpuCard.c.freq) : "—"
                                color: Theme.textSecondary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontCaption
                                font.features: ({ "tnum": 1 })
                            }
                        }

                        // Mini-gráfica de historial 60 s a todo el ancho
                        Canvas {
                            id: cpuChart
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.minimumHeight: 44
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                const data = win.cpuHist
                                if (!data || data.length === 0) return

                                const strokeCol = cpuCard.hot ? Theme.danger : Theme.fill
                                const fillCol = Qt.rgba(strokeCol.r, strokeCol.g, strokeCol.b, Theme.dark ? 0.16 : 0.10)

                                ctx.beginPath()
                                if (data.length === 1) {
                                    const y = height - 2 - (Math.min(100, Math.max(0, data[0])) / 100) * (height - 4)
                                    ctx.moveTo(0, y)
                                    ctx.lineTo(width, y)
                                } else {
                                    const step = width / (data.length - 1)
                                    for (let i = 0; i < data.length; i++) {
                                        const x = i * step
                                        const y = height - 2 - (Math.min(100, Math.max(0, data[i])) / 100) * (height - 4)
                                        if (i === 0) ctx.moveTo(x, y)
                                        else ctx.lineTo(x, y)
                                    }
                                }
                                ctx.lineWidth = 1.8
                                ctx.strokeStyle = strokeCol
                                ctx.lineJoin = "round"
                                ctx.stroke()

                                ctx.lineTo(width, height)
                                ctx.lineTo(0, height)
                                ctx.closePath()
                                ctx.fillStyle = fillCol
                                ctx.fill()
                            }
                        }

                        // 8 hilos (barras verticales compactas)
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            spacing: 6

                            Repeater {
                                model: 8
                                delegate: Item {
                                    required property int index
                                    readonly property real pct: cpuCard.c && cpuCard.c.cores && index < cpuCard.c.cores.length ? cpuCard.c.cores[index] : 0
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    Rectangle {
                                        anchors { top: parent.top; left: parent.left; right: parent.right; bottom: coreLbl.top; bottomMargin: 2 }
                                        radius: 4
                                        color: Theme.track
                                        clip: true
                                        Rectangle {
                                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                            height: Math.max(2, parent.height * Math.min(100, pct) / 100)
                                            radius: 4
                                            color: pct > 85 ? Theme.danger : Theme.fill
                                            Behavior on height { NumberAnimation { duration: Theme.durFast } }
                                        }
                                    }
                                    Text {
                                        id: coreLbl
                                        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                                        text: index
                                        color: Theme.textSecondary
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontTiny - 1
                                        font.features: ({ "tnum": 1 })
                                    }
                                }
                            }
                        }
                    }
                }

                // Tarjeta RAM y Swap
                Rectangle {
                    id: ramCard
                    Layout.fillWidth: true
                    Layout.preferredHeight: 102
                    radius: Theme.radiusSection
                    color: Theme.subtle
                    clip: true

                    readonly property var r: win.snap && win.snap.ram ? win.snap.ram : null
                    readonly property bool ramHigh: r ? r.pct >= 85 : false

                    ColumnLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 12; topMargin: 10; bottomMargin: 10 }
                        spacing: 8

                        // RAM (incluye Caché en esta línea)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6
                                Text {
                                    text: ramCard.r ? "RAM · " + I18n.tr("Caché ") + win.fmtGiB(ramCard.r.cached) : "RAM"
                                    color: Theme.textSecondary
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontCaption
                                    font.weight: Font.DemiBold
                                    font.features: ({ "tnum": 1 })
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: ramCard.r ? win.fmtGiB(ramCard.r.used) + " / " + win.fmtGiB(ramCard.r.total) + " (" + Math.round(ramCard.r.pct) + "%)" : "—"
                                    color: ramCard.ramHigh ? Theme.danger : Theme.textPrimary
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontCaption
                                    font.weight: Font.Medium
                                    font.features: ({ "tnum": 1 })
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 6; radius: 3; color: Theme.track
                                Rectangle {
                                    height: parent.height; radius: 3
                                    width: ramCard.r ? parent.width * Math.min(100, ramCard.r.pct) / 100 : 0
                                    color: ramCard.ramHigh ? Theme.danger : Theme.fill
                                    Behavior on width { NumberAnimation { duration: Theme.durFast } }
                                }
                            }
                        }

                        // Swap en su propia línea
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6
                                Text {
                                    text: "Swap"
                                    color: Theme.textSecondary
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontTiny
                                    font.weight: Font.Medium
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: ramCard.r ? win.fmtGiB(ramCard.r.swapUsed) + " / " + win.fmtGiB(ramCard.r.swapTotal) + " (" + Math.round(ramCard.r.swapPct) + "%)" : "—"
                                    color: Theme.textSecondary
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontTiny
                                    font.features: ({ "tnum": 1 })
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 5; radius: 2.5; color: Theme.track
                                Rectangle {
                                    height: parent.height; radius: 2.5
                                    width: ramCard.r && ramCard.r.swapTotal > 0 ? parent.width * Math.min(100, ramCard.r.swapPct) / 100 : 0
                                    color: Theme.textSecondary
                                    Behavior on width { NumberAnimation { duration: Theme.durFast } }
                                }
                            }
                        }
                    }
                }

                // Tarjeta Disco
                Rectangle {
                    id: diskCard
                    Layout.fillWidth: true
                    Layout.preferredHeight: 60
                    radius: Theme.radiusSection
                    color: Theme.subtle
                    clip: true

                    readonly property var d: win.snap && win.snap.disk ? win.snap.disk : null

                    ColumnLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 12; topMargin: 10; bottomMargin: 10 }
                        spacing: 5
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: I18n.tr("Disco (/)")
                                color: Theme.textSecondary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontCaption
                                font.weight: Font.DemiBold
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: diskCard.d ? win.fmtGiB(diskCard.d.total - diskCard.d.used) + " " + I18n.tr("libres") + " · " + Math.round(diskCard.d.pct) + "%" : "—"
                                color: (diskCard.d && diskCard.d.pct > 90) ? Theme.danger : Theme.textPrimary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontCaption
                                font.weight: Font.Medium
                                font.features: ({ "tnum": 1 })
                            }
                        }
                        Rectangle {
                            Layout.fillWidth: true; height: 6; radius: 3; color: Theme.track
                            Rectangle {
                                height: parent.height; radius: 3
                                width: diskCard.d ? parent.width * Math.min(100, diskCard.d.pct) / 100 : 0
                                color: (diskCard.d && diskCard.d.pct > 90) ? Theme.danger : Theme.fill
                                Behavior on width { NumberAnimation { duration: Theme.durFast } }
                            }
                        }
                    }
                }

                // Tarjeta Red
                Rectangle {
                    id: netCard
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: 102
                    radius: Theme.radiusSection
                    color: Theme.subtle
                    clip: true

                    readonly property var n: win.snap && win.snap.net ? win.snap.net : null

                    ColumnLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 12; topMargin: 10; bottomMargin: 10 }
                        spacing: 6
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            Text {
                                text: netCard.n && netCard.n.iface ? I18n.tr("Red") + " · " + netCard.n.iface : I18n.tr("Red")
                                color: Theme.textSecondary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontCaption
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: netCard.n ? "↓ " + win.fmtRate(netCard.n.rx) : "↓ —"
                                color: Theme.fill
                                font.family: Theme.font
                                font.pixelSize: Theme.fontCaption
                                font.weight: Font.Medium
                                font.features: ({ "tnum": 1 })
                                Layout.minimumWidth: 84
                                horizontalAlignment: Text.AlignRight
                            }
                            Text {
                                text: netCard.n ? "↑ " + win.fmtRate(netCard.n.tx) : "↑ —"
                                color: Qt.rgba(Theme.fill.r, Theme.fill.g, Theme.fill.b, 0.45)
                                font.family: Theme.font
                                font.pixelSize: Theme.fontCaption
                                font.weight: Font.Medium
                                font.features: ({ "tnum": 1 })
                                Layout.minimumWidth: 84
                                horizontalAlignment: Text.AlignRight
                            }
                        }

                        // Mini-gráfica dual RX/TX 60 s a todo el ancho (dos opacidades de Theme.fill)
                        Canvas {
                            id: netChart
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.minimumHeight: 40
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                const rx = win.rxHist
                                const tx = win.txHist
                                if (!rx || rx.length === 0) return

                                let peak = 1024 // mínimo 1 KB/s para evitar ruido visual
                                for (let i = 0; i < rx.length; i++) if (rx[i] > peak) peak = rx[i]
                                for (let i = 0; i < tx.length; i++) if (tx[i] > peak) peak = tx[i]

                                const txColor = Qt.rgba(Theme.fill.r, Theme.fill.g, Theme.fill.b, 0.42)
                                const rxFill = Qt.rgba(Theme.fill.r, Theme.fill.g, Theme.fill.b, Theme.dark ? 0.16 : 0.09)

                                // TX (opacidad baja)
                                ctx.beginPath()
                                if (tx.length === 1) {
                                    const y = height - 2 - (tx[0] / peak) * (height - 4)
                                    ctx.moveTo(0, y)
                                    ctx.lineTo(width, y)
                                } else {
                                    const step = width / (tx.length - 1)
                                    for (let i = 0; i < tx.length; i++) {
                                        const x = i * step
                                        const y = height - 2 - (tx[i] / peak) * (height - 4)
                                        if (i === 0) ctx.moveTo(x, y)
                                        else ctx.lineTo(x, y)
                                    }
                                }
                                ctx.lineWidth = 1.6
                                ctx.strokeStyle = txColor
                                ctx.lineJoin = "round"
                                ctx.stroke()

                                // RX (opacidad alta + relleno suave)
                                ctx.beginPath()
                                if (rx.length === 1) {
                                    const y = height - 2 - (rx[0] / peak) * (height - 4)
                                    ctx.moveTo(0, y)
                                    ctx.lineTo(width, y)
                                } else {
                                    const step = width / (rx.length - 1)
                                    for (let i = 0; i < rx.length; i++) {
                                        const x = i * step
                                        const y = height - 2 - (rx[i] / peak) * (height - 4)
                                        if (i === 0) ctx.moveTo(x, y)
                                        else ctx.lineTo(x, y)
                                    }
                                }
                                ctx.lineWidth = 1.8
                                ctx.strokeStyle = Theme.fill
                                ctx.lineJoin = "round"
                                ctx.stroke()

                                ctx.lineTo(width, height)
                                ctx.lineTo(0, height)
                                ctx.closePath()
                                ctx.fillStyle = rxFill
                                ctx.fill()
                            }
                        }
                    }
                }
            }

            // --- COLUMNA DERECHA (~42%): Procesos (Fase 4) ---
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Theme.radiusSection
                color: Theme.subtle
                clip: true

                ColumnLayout {
                    anchors { fill: parent; leftMargin: 12; rightMargin: 12; topMargin: 10; bottomMargin: 10 }
                    spacing: 8

                    // Cabecera de la tarjeta (sin selector CPU | Mem)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: I18n.tr("Procesos")
                            color: Theme.textSecondary
                            font.family: Theme.font
                            font.pixelSize: Theme.fontCaption
                            font.weight: Font.DemiBold
                        }
                        Text {
                            text: win.loaded ? "(" + win.displayedProcs.length + ")" : ""
                            color: Theme.textSecondary
                            font.family: Theme.font
                            font.pixelSize: Theme.fontTiny
                            font.features: ({ "tnum": 1 })
                        }
                        Item { Layout.fillWidth: true }
                    }

                    // Campo de búsqueda por nombre
                    Rectangle {
                        Layout.fillWidth: true
                        height: 30
                        radius: Theme.radiusField
                        color: Theme.field
                        border.width: searchInput.activeFocus ? 1 : 0
                        border.color: Theme.track

                        TextInput {
                            id: searchInput
                            anchors { fill: parent; leftMargin: 10; rightMargin: clearSearchBtn.visible ? 26 : 10 }
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.textPrimary
                            font.family: Theme.font
                            font.pixelSize: Theme.fontCaption
                            clip: true
                            selectByMouse: true
                            onTextChanged: {
                                win.searchQuery = text
                                if (win.confirmPid === -1) win.rebuildProcs()
                            }
                            Keys.onEscapePressed: win.handleEscape()
                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: I18n.tr("Buscar proceso…")
                                color: Theme.textSecondary
                                font: parent.font
                                visible: !parent.text
                            }
                        }

                        Text {
                            id: clearSearchBtn
                            visible: searchInput.text.length > 0
                            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                            text: "×"
                            color: Theme.textSecondary
                            font.family: Theme.font
                            font.pixelSize: Theme.fontBody
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -4
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    searchInput.text = ""
                                    win.searchQuery = ""
                                    if (win.confirmPid === -1) win.rebuildProcs()
                                }
                            }
                        }
                    }

                    // Encabezado de columnas ordenables (mismos anchos y márgenes que las filas)
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 18

                        RowLayout {
                            anchors { fill: parent; leftMargin: 6; rightMargin: 4 }
                            spacing: 6

                            Text {
                                Layout.fillWidth: true
                                text: I18n.tr("Nombre") + win.sortArrow("name")
                                color: win.sortBy === "name" ? Theme.textPrimary : Theme.textSecondary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontTiny - 1
                                font.weight: win.sortBy === "name" ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: win.confirmPid !== -1 ? Qt.ArrowCursor : Qt.PointingHandCursor
                                    onClicked: win.toggleSort("name")
                                }
                            }
                            Text {
                                Layout.preferredWidth: 46; Layout.minimumWidth: 46; Layout.maximumWidth: 46
                                horizontalAlignment: Text.AlignRight
                                text: "CPU" + win.sortArrow("cpu")
                                color: win.sortBy === "cpu" ? Theme.textPrimary : Theme.textSecondary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontTiny - 1
                                font.weight: win.sortBy === "cpu" ? Font.DemiBold : Font.Normal
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: win.confirmPid !== -1 ? Qt.ArrowCursor : Qt.PointingHandCursor
                                    onClicked: win.toggleSort("cpu")
                                }
                            }
                            Text {
                                Layout.preferredWidth: 50; Layout.minimumWidth: 50; Layout.maximumWidth: 50
                                horizontalAlignment: Text.AlignRight
                                text: "Mem" + win.sortArrow("mem")
                                color: win.sortBy === "mem" ? Theme.textPrimary : Theme.textSecondary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontTiny - 1
                                font.weight: win.sortBy === "mem" ? Font.DemiBold : Font.Normal
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: win.confirmPid !== -1 ? Qt.ArrowCursor : Qt.PointingHandCursor
                                    onClicked: win.toggleSort("mem")
                                }
                            }
                            Item { Layout.preferredWidth: 48; Layout.minimumWidth: 48; Layout.maximumWidth: 48 }
                        }
                    }

                    // Lista desplazable de procesos
                    ListView {
                        id: procList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        spacing: 2
                        model: win.displayedProcs

                        delegate: Rectangle {
                            id: rowItem
                            required property var modelData
                            readonly property bool isConfirm: win.confirmPid === modelData.pid
                            readonly property bool isProt: win.isProtectedProc(modelData)
                            readonly property bool showKill: isConfirm || rowMa.containsMouse || killMa.containsMouse || rowItem.activeFocus

                            width: procList.width
                            height: 32
                            radius: 10
                            activeFocusOnTab: true
                            color: isConfirm ? Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, Theme.dark ? 0.18 : 0.10)
                                 : rowMa.containsMouse ? Theme.hover : "transparent"

                            MouseArea {
                                id: rowMa
                                anchors.fill: parent
                                hoverEnabled: true
                            }

                            ToolTip.visible: rowMa.containsMouse && nameTxt.truncated
                            ToolTip.delay: 400
                            ToolTip.text: (modelData.name || "") + " (PID " + modelData.pid + ")"

                            RowLayout {
                                anchors { fill: parent; leftMargin: 6; rightMargin: 4 }
                                spacing: 6

                                Column {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    spacing: 0
                                    clip: true
                                    Text {
                                        id: nameTxt
                                        width: parent.width
                                        text: modelData.name || "—"
                                        color: Theme.textPrimary
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontCaption - 1
                                        font.weight: Font.Medium
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        width: parent.width
                                        text: "PID " + modelData.pid + (modelData.user && win.currentUser && modelData.user !== win.currentUser ? " · " + modelData.user : "")
                                        color: Theme.textSecondary
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontTiny - 2
                                        font.features: ({ "tnum": 1 })
                                        elide: Text.ElideRight
                                    }
                                }

                                Text {
                                    Layout.preferredWidth: 46; Layout.minimumWidth: 46; Layout.maximumWidth: 46
                                    horizontalAlignment: Text.AlignRight
                                    text: modelData.cpu.toFixed(1) + "%"
                                    color: modelData.cpu > 25 ? Theme.danger : Theme.textPrimary
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontTiny
                                    font.features: ({ "tnum": 1 })
                                }

                                Text {
                                    Layout.preferredWidth: 50; Layout.minimumWidth: 50; Layout.maximumWidth: 50
                                    horizontalAlignment: Text.AlignRight
                                    text: win.fmtMemShort(modelData.mem)
                                    color: Theme.textSecondary
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontTiny
                                    font.features: ({ "tnum": 1 })
                                }

                                // Columna fija de 48 px: botón visible solo con hover, foco o confirmación
                                Item {
                                    Layout.preferredWidth: 48; Layout.minimumWidth: 48; Layout.maximumWidth: 48
                                    Layout.preferredHeight: 22

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Theme.radiusCircle
                                        opacity: rowItem.showKill ? (isProt ? 0.35 : 1.0) : 0.0
                                        enabled: rowItem.showKill
                                        color: isConfirm ? Theme.danger
                                             : (killMa.containsMouse && !isProt ? Theme.track : Theme.field)
                                        Behavior on opacity { NumberAnimation { duration: Theme.durMicro } }
                                        Behavior on color { ColorAnimation { duration: Theme.durMicro } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: isConfirm ? I18n.tr("¿Cerrar?") : "×"
                                            color: isConfirm ? Theme.onAccent : (isProt ? Theme.textSecondary : Theme.textPrimary)
                                            font.family: Theme.font
                                            font.pixelSize: isConfirm ? Theme.fontTiny - 2 : Theme.fontBody
                                            font.weight: isConfirm ? Font.DemiBold : Font.Normal
                                        }
                                        MouseArea {
                                            id: killMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: isProt ? Qt.ForbiddenCursor : Qt.PointingHandCursor
                                            onClicked: win.requestKill(modelData)
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: win.loaded && procList.count === 0
                            text: I18n.tr("Sin coincidencias")
                            color: Theme.textSecondary
                            font.family: Theme.font
                            font.pixelSize: Theme.fontCaption
                        }
                    }

                    // Aviso temporal (protegido / sin permiso / cerrado)
                    Rectangle {
                        visible: win.procMsg.length > 0
                        Layout.fillWidth: true
                        height: 26
                        radius: 8
                        color: win.procMsgErr ? Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, Theme.dark ? 0.22 : 0.12) : Theme.field
                        Text {
                            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                            verticalAlignment: Text.AlignVCenter
                            text: win.procMsg
                            color: win.procMsgErr ? Theme.danger : Theme.textPrimary
                            font.family: Theme.font
                            font.pixelSize: Theme.fontTiny
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
