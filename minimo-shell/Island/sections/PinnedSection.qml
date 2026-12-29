// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../../Common"
import ".."

// Elementos fijados del menú (Ajustes › Personalización › Menú de la isla):
// controles deslizantes arriba y botones en filas de 4 (como máximo 3 filas).
Column {
    id: root
    signal done()
    signal desktops()
    signal clipboard()
    signal notes()
    signal emoji()
    spacing: 18

    // true mientras el menú de la isla está abierto (lo fija IslandMenu): solo entonces se
    // consulta el estado de los accesos propios (VPN/Tailscale). No se usa `visible`: es false
    // para el hijo mientras el menú está oculto.
    property bool active: false
    property bool _held: false
    onActiveChanged: {
        if (active && !_held) { _held = true; QuickItems.acquire() }
        else if (!active && _held) { _held = false; QuickItems.release() }
    }
    Component.onCompleted: if (active && !_held) { _held = true; QuickItems.acquire() }
    Component.onDestruction: if (_held) { _held = false; QuickItems.release() }

    readonly property var sliders: QuickItems.pinnedSliders
    readonly property var buttons: QuickItems.pinnedButtons
    // Con hasta 6 botones se agrupan en filas de 3 (p. ej. 3 + 2), siempre centradas.
    readonly property var buttonRows: {
        const list = root.buttons
        const n = list.length <= 6 ? 3 : QuickItems.columns
        const rows = []
        for (let i = 0; i < list.length; i += n) rows.push(list.slice(i, i + n))
        return rows
    }
    readonly property string screenOffScript: Qt.resolvedUrl("../../scripts/pantalla-off.sh").toString().replace("file://", "")
    readonly property string shotScript: Qt.resolvedUrl("../../scripts/screenshot.sh").toString().replace("file://", "")

    function activate(id) {
        if (id === "terminal") { QuickItems.launchApp("terminal", "ghostty"); root.done() }
        // Grabar: cierra la isla y arranca a los 0,4 s (para no grabarla abierta).
        else if (id === "record") { if (Recorder.recording) Recorder.stop(); else Recorder.start(400); root.done() }
        else if (id === "capture") { Quickshell.execDetached(["sh", "-c", 'sleep 0.3; exec "$0" area', root.shotScript]); root.done() }
        // Apagar monitor: Minimo duerme (sin animaciones continuas), la isla se cierra y el
        // script apaga por DPMS tras 1 s. Nada se cierra ni se mueve.
        else if (id === "screenoff") { IdleState.sleepNow(); Quickshell.execDetached([root.screenOffScript]); root.done() }
        else if (id === "desktops") root.desktops()
        else if (id === "clipboard") root.clipboard()
        else if (id === "notes") root.notes()
        else if (id === "emoji") root.emoji()
        // Navegador / archivos: la isla se cierra solo si se lanzó; si no, aviso en línea.
        else if (id === "browser" || id === "files") Launch.open(id)
        else { const c = QuickItems.custom(id); if (c) {
            QuickItems.run(c.cmd)
            // Accesos con estado (statusCmd) son interruptores: la isla se queda abierta.
            if (c.statusCmd) QuickItems.refreshSoon(); else root.done()
        } }
    }

    // Deslizadores en el orden elegido en Ajustes: volumen antes o después del bloque
    // de pantalla (brillo y saturación van juntos en DisplaySection, en ese orden).
    Item {
        id: sl
        width: parent.width
        visible: root.sliders.length > 0
        readonly property int volAt: root.sliders.indexOf("volume")
        readonly property bool volFirst: volAt === 0
        readonly property real volH: vol.visible ? vol.height : 0
        readonly property real dispH: disp.visible ? disp.height : 0
        readonly property real gap: vol.visible && disp.visible ? 8 : 0
        height: volH + dispH + gap
        VolumeSection { id: vol; width: parent.width; visible: ready && sl.volAt >= 0; y: sl.volFirst ? 0 : sl.dispH + sl.gap }
        DisplaySection {
            id: disp
            width: parent.width
            visible: brightness || vibrance
            y: sl.volFirst ? sl.volH + sl.gap : 0
            brightness: root.sliders.indexOf("brightness") >= 0
            vibrance: root.sliders.indexOf("vibrance") >= 0
        }
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: root.buttons.length > 0
        spacing: 4
        Repeater {
            model: root.buttonRows
            delegate: Row {
                id: rowItem
                required property var modelData
                anchors.horizontalCenter: parent.horizontalCenter
                Repeater {
                    model: rowItem.modelData
                    delegate: MenuButton {
                        id: b
                        required property string modelData
                        readonly property var builtin: QuickItems.builtins.find(x => x.id === modelData) ?? null
                        readonly property var customItem: builtin ? null : QuickItems.custom(modelData)
                        readonly property var item: builtin ?? customItem
                        readonly property bool rec: modelData === "record" && Recorder.recording
                        icon: rec ? "stop" : (builtin && builtin.icon ? builtin.icon : "")
                        iconSource: !rec && customItem && customItem.iconPath ? ("file://" + customItem.iconPath) : ""
                        iconSourceOn: !rec && customItem && customItem.iconPathOn ? ("file://" + customItem.iconPathOn) : ""
                        letter: customItem ? customItem.label.charAt(0).toUpperCase() : ""
                        label: rec ? I18n.tr("Detener") : modelData === "record" ? I18n.tr("Grabar") : modelData === "screenoff" ? I18n.tr("Monitor off") : (item ? item.label : "")
                        active: rec
                        on: !!customItem && QuickItems.isOn(modelData)
                        onActivated: root.activate(b.modelData)
                    }
                }
            }
        }
    }

    Connections {
        target: Launch
        function onLaunched() { root.done() }
    }
    // Error al abrir (no bloquea; desaparece solo).
    Text {
        width: parent.width
        visible: Launch.error !== ""
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: Launch.error
        color: Theme.danger; font.family: Theme.font; font.pixelSize: Theme.fontCaption
    }
}
