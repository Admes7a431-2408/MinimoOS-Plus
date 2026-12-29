// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick.Effects
import "../Common"

// Ventana de la isla: layer-shell arriba, overlay, sin reservar espacio.
// Una sola región de hover (hoverZone) en la máscara de input: cuando la isla
// está oculta es una franja de 3px; cuando se muestra crece hasta cubrir la isla.
PanelWindow {
    id: win

    property bool expanded: false
    property bool panel: false            // panel deslizable abierto
    // Qué panel: izquierda→derecha = "status" (recursos), derecha→izquierda = "apps" (apps en segundo plano).
    // Hacia abajo abre el menú normal (igual que un clic).
    property string panelKind: "status"
    readonly property bool open: expanded || panel
    // Posición espacial en el carrusel: -1 = status (izq), 0 = menu (centro), +1 = apps (der).
    readonly property int panelIndex: expanded ? 0 : (panel ? (panelKind === "status" ? -1 : 1) : 0)
    // Mientras se arrastra el puntero puede salir de la zona: sigue contando como encima
    // (si no, el auto-ocultar escondía la isla a mitad del gesto y lo cortaba).
    readonly property bool hovered: hoverZone.containsMouse || hoverZone.pressed || bellMa.containsMouse
    // Burbuja satélite (estilo Dynamic Island): aparece solo si hay notificaciones pendientes,
    // No molestar activo, o al pasar el mouse por la isla; se absorbe al abrir cualquier panel.
    readonly property bool bellWanted: shown && !open && Notifs.current === null && (Notifs.unreadCount > 0 || Notifs.dnd || hovered)
    property bool shown: true
    // Ocultamiento inteligente: hay ventanas en el escritorio activo del monitor de ESTA isla.
    // Solo se evalúa con la opción activa; los escritorios especiales (id < 0) no cuentan.
    readonly property var monitorWs: DisplayState.islandSmartHide ? (Hyprland.monitorFor(win.screen)?.activeWorkspace ?? null) : null
    readonly property int wsWindows: monitorWs && monitorWs.id > 0 ? monitorWs.toplevels.values.length : 0
    readonly property bool occupied: wsWindows > 0
    readonly property bool hideWanted: DisplayState.islandAutoHide || (DisplayState.islandSmartHide && occupied && !Recorder.recording)

    anchors { top: true; left: true; right: true; bottom: win.open }
    implicitHeight: Theme.maxExpandedH + Theme.topMargin + 8
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "minimo-island"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: Region {
        x: win.open ? 0 : hoverZone.x
        y: 0
        width: win.open ? win.width : hoverZone.width + (bellPill.visible ? (bellPill.size + bellPill.gap + 8) : 0)
        height: win.open ? win.height : hoverZone.height
    }

    function collapse() { expanded = false; panel = false }

    function setPanelIndex(idx) {
        const clamped = Math.max(-1, Math.min(1, idx))
        if (clamped === 0) {
            panel = false
            expanded = true
        } else {
            expanded = false
            panelKind = clamped < 0 ? "status" : "apps"
            panel = true
        }
    }

    // Gesto horizontal con 2 dedos (trackpad): dir > 0 = derecha ("Atrás" / panel izquierdo),
    // dir < 0 = izquierda (panel derecho).
    function handleHorizontalSwipe(dir) {
        if (!open) return
        if (dir > 0) {
            if (expanded && menu.page !== "menu") { menu.page = "menu"; return }
            if (panel && panelKind === "status" && status.page !== "main") { status.page = "main"; return }
        }
        if (expanded && menu.page !== "menu") return
        if (panel && panelKind === "status" && status.page !== "main") return
        setPanelIndex(panelIndex - dir)
    }

    // Auto-ocultar
    Timer {
        id: hideTimer
        interval: Theme.hideDelay
        onTriggered: if (win.hideWanted && !win.hovered && !win.open && !menu.searchFocused && Recorder.notice === "" && Laptop.notice === "" && Notifs.current === null) win.shown = false
    }
    onHoveredChanged: {
        Notifs.hovers = Math.max(0, Notifs.hovers + (hovered ? 1 : -1))
        if (hovered) { hideTimer.stop(); shown = true }
        else if (!open) hideTimer.restart()
    }
    onPanelChanged: {
        pill.forceActiveFocus()
        if (panel) { hideTimer.stop(); shown = true }
        else if (!hovered) hideTimer.restart()
    }
    onExpandedChanged: {
        // Al abrir y al cerrar, el foco va a la píldora (no al buscador), así no
        // queda el cursor "|" parpadeando. El buscador se activa solo con un clic.
        menu.opened(); pill.forceActiveFocus(); unfocusLater.restart()
        if (expanded) { hideTimer.stop(); shown = true }
        else if (!hovered) hideTimer.restart()
    }
    Timer { id: unfocusLater; interval: 150; onTriggered: { menu.opened(); pill.forceActiveFocus() } }
    Component.onCompleted: hideTimer.restart()
    // Si se desactiva el auto-ocultar, la isla queda siempre visible.
    Connections {
        target: DisplayState
        function onIslandAutoHideChanged() { win.syncHide() }
        function onIslandSmartHideChanged() { win.syncHide() }
    }
    // Reactivo a abrir/cerrar/mover ventanas y cambiar de escritorio (eventos de Hyprland).
    onHideWantedChanged: syncHide()
    // Tras cerrar/mover ventanas se refresca la lista de toplevels (un evento, sin sondeo).
    Connections {
        target: Hyprland
        enabled: DisplayState.islandSmartHide
        function onRawEvent(ev) {
            const n = ev.name
            if (n === "closewindow" || n === "movewindowv2" || n === "openwindow") toplevelsLater.restart()
        }
    }
    // Una sola actualización por ráfaga de eventos, fuera del manejador de eventos de Hyprland.
    Timer { id: toplevelsLater; interval: 120; onTriggered: Hyprland.refreshToplevels() }
    function syncHide() {
        if (!hideWanted) { hideTimer.stop(); shown = true }
        else if (!hovered && !open) hideTimer.restart()
    }

    // Mensajes de la grabadora: mostrar la isla mientras dure el aviso.
    Connections {
        target: Recorder
        function onNoticeChanged() {
            if (Recorder.notice !== "") { win.shown = true; hideTimer.stop() }
            else if (!win.hovered && !win.open) hideTimer.restart()
        }
    }

    // Avisos de batería, volumen y brillo: la isla oculta aparece mientras duran.
    Connections {
        target: Laptop
        function onNoticeChanged() {
            if (Laptop.notice !== "") { win.shown = true; hideTimer.stop() }
            else if (!win.hovered && !win.open) hideTimer.restart()
        }
    }
    // Notificaciones: la isla aparece mientras haya una en pantalla; el mouse encima pausa el tiempo.
    Connections {
        target: Notifs
        function onCurrentChanged() {
            if (Notifs.current !== null) { win.shown = true; hideTimer.stop() }
            else if (!win.hovered && !win.open) hideTimer.restart()
        }
    }
    // Cada isla suma/resta su hover (con varios monitores no se pisan entre sí).
    Component.onDestruction: if (hovered) Notifs.hovers = Math.max(0, Notifs.hovers - 1)

    // Clic afuera de la isla mientras está expandida: colapsa al soltar (no al presionar),
    // así un arrastre que empieza fuera y entra no dispara un cierre accidental a medias.
    MouseArea {
        anchors.fill: parent
        enabled: win.open
        acceptedButtons: Qt.LeftButton
        onClicked: win.collapse()
    }

    // Región única de hover/input. Nunca se reemplaza por otro item.
    // También es el ÚNICO receptor de clics de la isla compacta (cubre toda la píldora y
    // el margen superior, con su tamaño final aunque la píldora esté animando).
    MouseArea {
        id: hoverZone
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: win.expanded ? Qt.ArrowCursor : Qt.PointingHandCursor
        // Margen extra alrededor de la píldora: un clic/arrastre que empieza justo en el
        // borde no "se escapa" a la ventana de abajo (que seleccionaría su texto).
        readonly property int pad: 8
        x: win.shown ? pill.x - pad : 0
        y: 0
        width: win.shown ? pill.width + pad * 2 : win.width
        height: win.shown ? Theme.topMargin + pill.height + pad : 3

        preventStealing: true
        // Clic → menú (al soltar). Arrastre horizontal (>8 px) → panel de estado del sistema;
        // con el panel abierto, deslizar de nuevo lo cierra. La píldora sigue al dedo (elástico).
        property real pressX: 0
        property real pressY: 0
        property bool dragging: false
        property bool pulling: false     // arrastre hacia abajo (menú)
        property real dragDy: 0
        property real dragDx: 0
        // Velocidad (px/ms, suavizada) para decidir con un gesto rápido y corto.
        property real vel: 0
        property real velY: 0
        property real lastY: 0
        property real lastX: 0
        property real lastT: 0
        // Coordenadas de ventana: la zona se mueve con la píldora mientras se arrastra.
        onPressed: m => { const p = mapToItem(null, m.x, m.y); pressX = p.x; pressY = p.y; dragging = false; pulling = false; dragDx = 0; dragDy = 0; vel = 0; velY = 0; lastX = pressX; lastY = pressY; lastT = Date.now() }
        onPositionChanged: m => {
            if (!pressed || win.expanded) return
            const p = mapToItem(null, m.x, m.y), now = Date.now()
            if (now > lastT) {
                vel = vel * 0.6 + 0.4 * (p.x - lastX) / (now - lastT)
                velY = velY * 0.6 + 0.4 * (p.y - lastY) / (now - lastT)
                lastX = p.x; lastY = p.y; lastT = now
            }
            const dx = p.x - pressX, dy = p.y - pressY
            // La dirección se decide una sola vez, por el eje dominante, al pasar 6 px:
            // horizontal → paneles; hacia abajo → menú (hacia arriba no hace nada).
            if (!dragging && !pulling && Math.hypot(dx, dy) > 6) {
                if (Math.abs(dx) > Math.abs(dy)) dragging = true
                else if (dy > 0 && !win.panel) pulling = true
            }
            if (dragging) dragDx = dx
            if (pulling) dragDy = Math.max(0, dy)
        }
        onReleased: m => {
            // Con una notificación: clic = abrir la app, clic derecho = descartar.
            if (!dragging && !pulling && !win.open && Notifs.current !== null) {
                if (m.button === Qt.RightButton) Notifs.dismiss(); else Notifs.activate()
                dragging = false; dragDx = 0; return
            }
            if (m.button === Qt.RightButton) return
            if (pulling) {
                if (Date.now() - lastT > 80) velY = 0
                // Hacia abajo: menú normal (mismo resultado que un clic).
                if (dragDy > 24 || (velY > 0.5 && dragDy > 10)) win.expanded = true
                pulling = false; dragDy = 0; return
            }
            if (dragging) {
                if (Date.now() - lastT > 80) vel = 0          // se detuvo antes de soltar: no es un "fling"
                const fling = Math.abs(vel) > 0.6 && Math.abs(dragDx) > 16
                if (Math.abs(dragDx) > 40 || fling) {
                    if (win.panel) win.panel = false          // abierto: deslizar en cualquier sentido cierra
                    else { win.panelKind = (fling ? vel : dragDx) > 0 ? "status" : "apps"; win.panel = true }
                }
            } else if (!win.open) win.expanded = true
            dragging = false; dragDx = 0
        }
        onCanceled: { dragging = false; dragDx = 0; pulling = false; dragDy = 0 }
        // Rueda sobre la isla compacta: escritorio anterior/siguiente.
        onWheel: w => { if (!win.open) Workspaces.wheel(w.angleDelta.y) }
    }


    // Sombra suave de la burbuja satélite de notificaciones.
    Rectangle {
        x: bellPill.x; y: bellPill.y; width: bellPill.width; height: bellPill.height
        radius: bellPill.radius
        scale: bellPill.scale
        color: Theme.card
        opacity: bellPill.opacity
        visible: bellPill.visible
        Behavior on color { ColorAnimation { duration: Theme.durColor } }
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Theme.shadow
            shadowBlur: 0.85
            blurMax: 20
            shadowVerticalOffset: 6
            autoPaddingEnabled: true
        }
    }

    // Burbuja satélite (campana / luna): nace desde el borde derecho de la píldora principal.
    // Clic directo → abre el panel de Notificaciones y Apps en segundo plano.
    Rectangle {
        id: bellPill
        readonly property int size: Theme.compactH
        readonly property int gap: 8
        x: win.bellWanted ? pill.x + pill.width + gap : pill.x + pill.width - size
        y: pill.y
        width: size; height: size; radius: size / 2
        color: bellMa.containsMouse ? Theme.hover : Theme.card
        scale: win.bellWanted ? (bellMa.pressed ? 0.92 : 1) : 0.72
        opacity: win.bellWanted ? 1 : 0
        visible: opacity > 0.01
        Behavior on x { NumberAnimation { duration: Theme.durNormal; easing.type: Easing.OutQuint } }
        Behavior on scale { NumberAnimation { duration: Theme.durNormal; easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
        Behavior on opacity { NumberAnimation { duration: Theme.durFast + 40 } }
        Behavior on color { ColorAnimation { duration: Theme.durMicro } }

        // Modo "No molestar": muestra la luna nativa.
        Icon {
            visible: Notifs.dnd
            anchors.centerIn: parent
            name: "moon"; size: 15; tone: "dark"
        }

        // Campana vectorial minimalista monocromática.
        Canvas {
            id: bellCanvas
            visible: !Notifs.dnd
            anchors.centerIn: parent
            width: 16; height: 16
            property color tint: (Notifs.unreadCount > 0 || bellMa.containsMouse) ? Theme.textPrimary : Theme.textSecondary
            onTintChanged: requestPaint()
            onVisibleChanged: if (visible) requestPaint()
            onPaint: {
                const c = getContext("2d")
                c.reset()
                c.fillStyle = String(tint)
                // Cuerpo de la campana
                c.beginPath()
                c.moveTo(8, 2.0)
                c.bezierCurveTo(5.1, 2.0, 3.6, 4.1, 3.6, 6.8)
                c.lineTo(3.6, 9.6)
                c.lineTo(2.1, 11.4)
                c.quadraticCurveTo(1.7, 12.0, 2.4, 12.3)
                c.lineTo(13.6, 12.3)
                c.quadraticCurveTo(14.3, 12.0, 13.9, 11.4)
                c.lineTo(12.4, 9.6)
                c.lineTo(12.4, 6.8)
                c.bezierCurveTo(12.4, 4.1, 10.9, 2.0, 8, 2.0)
                c.closePath()
                c.fill()
                // Badajo inferior
                c.beginPath()
                c.arc(8, 13.3, 1.45, 0, Math.PI, false)
                c.closePath()
                c.fill()
            }
        }

        // Puntito indicador sobre la campana cuando hay notificaciones pendientes o fijadas.
        Rectangle {
            visible: Notifs.unreadCount > 0
            x: parent.width - 12; y: 6
            width: 7; height: 7; radius: 3.5
            color: Theme.fill
            border.width: 1.5; border.color: bellPill.color
        }

        // Puente izquierdo (-10 px) para cruzar el hueco de 8 px sin perder hover.
        MouseArea {
            id: bellMa
            anchors.fill: parent
            anchors.leftMargin: -10
            enabled: win.bellWanted
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                win.expanded = false
                win.panelKind = "apps"
                win.panel = true
            }
        }
    }

    // Sombra suave y difusa detrás de la tarjeta (no recorta, no recibe input).
    Rectangle {
        id: shadowSrc
        x: pill.x; y: pill.y; width: pill.width; height: pill.height
        radius: pill.radius
        color: Theme.card
        Behavior on color { ColorAnimation { duration: Theme.durColor } }
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.durFast } }
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Theme.shadow
            shadowBlur: 0.85
            blurMax: 20
            shadowVerticalOffset: 6
            autoPaddingEnabled: true
        }
    }

    Rectangle {
        id: pill
        // Elástico: mientras se arrastra, la píldora se estira y se corre un poco con el dedo.
        readonly property real pull: hoverZone.pulling ? hoverZone.dragDy / (1 + hoverZone.dragDy / 70) : 0
        readonly property real rubber: hoverZone.dragging ? hoverZone.dragDx / (1 + Math.abs(hoverZone.dragDx) / 60) : 0
        width: win.expanded ? Theme.expandedW
             : win.panel ? Theme.expandedW
             : Math.max(Theme.compactW, compact.implicitWidth + Theme.compactPadX * 2) + Math.abs(rubber) * 1.2
        height: win.expanded ? Math.min(menu.implicitHeight, Theme.maxExpandedH)
              : win.panel ? Math.min(win.panelKind === "apps" ? apps.implicitHeight : status.implicitHeight, Theme.maxExpandedH)
              : compact.implicitHeight + pull * 0.65   // al tirar hacia abajo: se estira y baja un poco
        x: (win.width - width) / 2 + rubber * 0.5
        y: win.shown ? Theme.topMargin + pull * 0.35 : -height - 64
        radius: Math.min(height / 2, Theme.radiusCard)
        color: Theme.card
        Behavior on color { ColorAnimation { duration: Theme.durColor } }
        clip: true

        // Rebote elástico solo al abrir/cerrar. Con la isla ya abierta (cambio de página: calendario,
        // portapapeles…) el cambio de tamaño es un deslizamiento suave, sin rebote.
        property bool settled: false
        Timer { id: settleTimer; interval: Theme.durNormal + 80; onTriggered: pill.settled = win.open }
        Connections { target: win; function onOpenChanged() { pill.settled = false; if (win.open) settleTimer.restart() } }
        Behavior on width { NumberAnimation { duration: Theme.durNormal; easing.type: Easing.OutBack; easing.overshoot: pill.settled ? 0 : 0.9 } }
        // Durante el tirón la píldora sigue al dedo sin retraso (la animación vuelve al soltar).
        Behavior on height { enabled: !hoverZone.pulling; NumberAnimation { duration: Theme.durNormal + 40; easing.type: Easing.OutBack; easing.overshoot: pill.settled ? 0 : 0.7 } }
        Behavior on y { enabled: !hoverZone.pulling; NumberAnimation { duration: Theme.durNormal; easing.type: Easing.OutQuint } }

        focus: win.open
        // Escape en una subpágina (escritorios, portapapeles, calendario, bluetooth…) vuelve atrás;
        // en el menú principal cierra la isla.
        Keys.onEscapePressed: {
            if (win.expanded && menu.page !== "menu") menu.page = "menu"
            else if (win.panel && win.panelKind === "status" && status.page !== "main") status.page = "main"
            else win.collapse()
        }

        // Gesto horizontal de 2 dedos sobre la isla abierta (estilo Zen Browser):
        // cambia entre Estado ↔ Menú ↔ Apps en segundo plano, o regresa desde subvistas.
        property real swipeAccum: 0
        Timer { id: swipeReset; interval: 220; onTriggered: pill.swipeAccum = 0 }
        Timer { id: swipeCooldown; interval: 360 }
        WheelHandler {
            enabled: win.open
            target: null
            orientation: Qt.Horizontal
            acceptedDevices: PointerDevice.TouchPad | PointerDevice.Mouse
            onWheel: e => {
                const dx = e.pixelDelta.x !== 0 ? e.pixelDelta.x : e.angleDelta.x * 0.5
                const dy = e.pixelDelta.y !== 0 ? e.pixelDelta.y : e.angleDelta.y * 0.5
                // Solo gestos claramente horizontales: el scroll vertical sigue libre para las listas.
                if (Math.abs(dx) <= Math.abs(dy) * 1.2 || Math.abs(dx) < 1) {
                    e.accepted = false
                    return
                }
                e.accepted = true
                if (swipeCooldown.running) return
                pill.swipeAccum += dx
                swipeReset.restart()
                if (Math.abs(pill.swipeAccum) >= 45) {
                    const dir = pill.swipeAccum > 0 ? 1 : -1
                    pill.swipeAccum = 0
                    swipeReset.stop()
                    swipeCooldown.restart()
                    win.handleHorizontalSwipe(dir)
                }
            }
        }

        IslandCompact {
            id: compact
            anchors.horizontalCenter: parent.horizontalCenter
            // con vista previa crece hacia abajo desde arriba; si no, centrada (tirón incluido)
            y: compact.hasShot ? 0 : (parent.height - height) / 2
            active: win.shown && !win.open
            monitorName: win.screen ? win.screen.name : ""
            opacity: win.open ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Theme.durFast } }
        }

        IslandMenu {
            id: menu
            width: Theme.expandedW
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            open: win.expanded
            opacity: win.expanded ? 1 : 0
            visible: opacity > 0
            enabled: win.expanded
            transform: Translate {
                x: !win.open || win.panelIndex === 0 ? 0 : (win.panelIndex < 0 ? Theme.expandedW * 0.28 : -Theme.expandedW * 0.28)
                Behavior on x { NumberAnimation { duration: Theme.durNormal; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: Theme.durFast + 40 } }
            onDone: win.collapse()
        }

        StatusPanel {
            id: status
            width: Theme.expandedW
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            open: win.panel && win.panelKind === "status"
            opacity: win.panel && win.panelKind === "status" ? 1 : 0
            visible: opacity > 0
            enabled: open
            transform: Translate {
                x: !win.open || win.panelIndex === -1 ? 0 : -Theme.expandedW * 0.28
                Behavior on x { NumberAnimation { duration: Theme.durNormal; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: Theme.durFast + 40 } }
        }
        AppsPanel {
            id: apps
            width: Theme.expandedW
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            open: win.panel && win.panelKind === "apps"
            opacity: win.panel && win.panelKind === "apps" ? 1 : 0
            visible: opacity > 0
            enabled: open
            transform: Translate {
                x: !win.open || win.panelIndex === 1 ? 0 : Theme.expandedW * 0.28
                Behavior on x { NumberAnimation { duration: Theme.durNormal; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: Theme.durFast + 40 } }
        }
    }

    // Control externo (ipc "island"): show/hide/open/close.
    Connections {
        target: CharacterBus
        function onIslandCommand(cmd) {
            if (cmd === "show") { win.shown = true; hideTimer.stop() }
            else if (cmd === "hide") { win.expanded = false; win.shown = false }
            else if (cmd === "open") win.expanded = true
            // Ctrl+Alt+B: abre la isla; si ya hay algo abierto (menú o panel), la cierra.
            else if (cmd === "toggle") { if (win.open) win.collapse(); else win.expanded = true }
            else if (cmd === "clipboard") {
                // Super+V: abre la isla en el portapapeles (o la cierra si ya está ahí).
                if (win.expanded && menu.page === "clip") win.collapse()
                else { win.panel = false; win.expanded = true; menu.showClipboard() }
            }
            else if (cmd === "close") win.collapse()
            else if (cmd === "pet") { win.panel = false; win.expanded = true }  // legado: IPC "pet" abre el menú
            else if (cmd === "status" || cmd === "apps") {
                // Si ya está abierto el otro panel, cambiar a este en vez de cerrar.
                win.panel = !(win.panel && win.panelKind === cmd)
                win.panelKind = cmd
            }
        }
    }

    // Reacciones del personaje.
    onShownChanged: if (shown && !expanded) compact.character.hop()
    Connections {
        target: win
        function onExpandedChanged() {
            if (win.expanded) menu.character.opened()
        }
    }
}
