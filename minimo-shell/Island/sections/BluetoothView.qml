// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Bluetooth
import Quickshell.Io
import "../../Common"

// Subvista dedicada de Bluetooth dentro del panel de estado.
// Escanea solo mientras está activa y Bluetooth está encendido; al salir detiene el escaneo.
Item {
    id: root
    signal back()
    property bool active: false
    implicitHeight: col.implicitHeight

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool adapterOn: adapter !== null && adapter.enabled
    readonly property bool scanning: adapter !== null && adapter.discovering

    // Confirmación de dos pasos para olvidar un dispositivo (mismo patrón que Portapapeles).
    property string armedForgetAddr: ""
    Timer { id: disarmForget; interval: 3000; onTriggered: root.armedForgetAddr = "" }

    // Emparejamiento con agente NoInputNoOutput (BlueZ rechaza pair() sin agente activo).
    // Tras emparejar, confía y conecta automáticamente (imprescindible para mandos PS4/audífonos).
    property string pairingAddr: ""
    property string pairError: ""
    Timer { id: clearPairErr; interval: 4500; onTriggered: root.pairError = "" }

    Process {
        id: pairProc
        property string targetAddr: ""
        stdout: StdioCollector { id: pairOut }
        stderr: StdioCollector { id: pairErr }
        onExited: (code, status) => {
            root.pairingAddr = ""
            if (code !== 0) {
                root.pairError = I18n.tr("No se pudo conectar. Pon el dispositivo en modo emparejamiento e inténtalo de nuevo.")
                clearPairErr.restart()
            }
            if (root.active && root.adapterOn && root.adapter) root.adapter.discovering = true
        }
    }

    function pairAndConnect(dev) {
        if (!dev || pairProc.running) return
        const addr = dev.address
        if (!/^[0-9A-Fa-f]{2}(:[0-9A-Fa-f]{2}){5}$/.test(addr)) return
        root.pairError = ""
        root.pairingAddr = addr
        // Pausar escaneo brevemente reduce interferencia en adaptadores combo Wi-Fi+BT al emparejar.
        if (root.adapter && root.adapter.discovering) root.adapter.discovering = false
        pairProc.targetAddr = addr
        pairProc.command = [
            "bash", "-c",
            "mac=\"$1\"; " +
            "bluetoothctl pairable on >/dev/null 2>&1 || true; " +
            "( printf 'agent NoInputNoOutput\\ndefault-agent\\npair %s\\n' \"$mac\"; " +
            "sleep 3; " +
            "printf 'trust %s\\nconnect %s\\n' \"$mac\" \"$mac\"; " +
            "for i in 1 2 3 4 5 6 7 8; do sleep 1; bluetoothctl info \"$mac\" 2>/dev/null | grep -q 'Connected: yes' && break; done; " +
            "printf 'quit\\n'; ) | bluetoothctl >/dev/null 2>&1; " +
            "bluetoothctl info \"$mac\" | grep -q 'Connected: yes'",
            "_", addr
        ]
        pairProc.running = true
    }

    function isMacLike(s) {
        return /^[0-9A-Fa-f]{2}([:-][0-9A-Fa-f]{2}){5}$/.test(s || "")
    }

    function iconFor(dev) {
        const ic = (dev && dev.icon ? dev.icon : "").toLowerCase()
        if (ic.indexOf("audio") !== -1 || ic.indexOf("head") !== -1) return "volume"
        if (ic.indexOf("keyboard") !== -1) return "keyboard"
        if (ic.indexOf("mouse") !== -1) return "mouse"
        return "bluetooth"
    }

    function statusFor(dev) {
        if (!dev) return ""
        if (dev.pairing) return I18n.tr("Emparejando…")
        if (dev.state === BluetoothDeviceState.Connecting) return I18n.tr("Conectando…")
        if (dev.state === BluetoothDeviceState.Disconnecting) return I18n.tr("Desconectando…")
        if (dev.connected) {
            if (dev.batteryAvailable && dev.battery >= 0) {
                const pct = dev.battery <= 1 ? Math.round(dev.battery * 100) : Math.round(dev.battery)
                return I18n.tr("Conectado") + " · " + pct + "%"
            }
            return I18n.tr("Conectado")
        }
        if (dev.paired || dev.bonded) return I18n.tr("Emparejado")
        return I18n.tr("Disponible")
    }

    readonly property var allDevices: adapter && adapter.devices ? adapter.devices.values : []

    readonly property var knownDevices: {
        return allDevices
            .filter(d => d && (d.connected || d.paired || d.bonded))
            .sort((a, b) => {
                if (a.connected !== b.connected) return a.connected ? -1 : 1
                const na = (a.name || a.deviceName || a.address || "").toLowerCase()
                const nb = (b.name || b.deviceName || b.address || "").toLowerCase()
                return na.localeCompare(nb)
            })
    }

    readonly property var nearbyDevices: {
        return allDevices
            .filter(d => {
                if (!d || d.connected || d.paired || d.bonded) return false
                const label = (d.name || d.deviceName || "").trim()
                return label.length > 0 && !isMacLike(label)
            })
            .sort((a, b) => {
                const na = (a.name || a.deviceName || "").toLowerCase()
                const nb = (b.name || b.deviceName || "").toLowerCase()
                return na.localeCompare(nb)
            })
    }

    function syncDiscovery() {
        if (!adapter) return
        if (active && adapter.enabled) {
            if (!adapter.discovering) adapter.discovering = true
        } else {
            if (adapter.discovering) adapter.discovering = false
        }
    }

    onActiveChanged: {
        if (!active) { armedForgetAddr = ""; disarmForget.stop() }
        syncDiscovery()
    }
    onAdapterOnChanged: syncDiscovery()
    Component.onDestruction: {
        if (adapter && adapter.discovering) adapter.discovering = false
    }

    Column {
        id: col
        width: parent.width
        spacing: Theme.space3

        // Cabecera: botón atrás, título y switch maestro.
        Item {
            width: parent.width; height: 32
            Rectangle {
                width: 32; height: 32; radius: 16
                color: bm.containsMouse ? Theme.hover : Theme.surface
                Behavior on color { ColorAnimation { duration: Theme.durMicro } }
                Icon { anchors.centerIn: parent; name: "back"; size: 18 }
                MouseArea {
                    id: bm; anchors.fill: parent; anchors.margins: -6
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: root.back()
                }
            }
            Text {
                anchors.centerIn: parent
                text: "Bluetooth"
                color: Theme.textPrimary
                font.family: Theme.font; font.pixelSize: Theme.fontHeading; font.weight: Font.DemiBold
            }
            MSwitch {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                checked: root.adapterOn
                onToggled: v => { if (root.adapter) root.adapter.enabled = v }
            }
        }

        // Estado apagado.
        Rectangle {
            visible: !root.adapterOn
            width: parent.width
            height: offCol.implicitHeight + 36
            radius: 18
            color: Theme.surface
            Column {
                id: offCol
                anchors.centerIn: parent
                width: parent.width - 32
                spacing: 10
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 44; height: 44; radius: 22
                    color: Theme.field
                    Icon { anchors.centerIn: parent; name: "bluetooth"; size: 22; tone: "gray" }
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: I18n.tr("Bluetooth desactivado")
                    color: Theme.textPrimary
                    font.family: Theme.font; font.pixelSize: Theme.fontLabel; font.weight: Font.DemiBold
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: I18n.tr("Actívalo para conectar audífonos, teclados u otros dispositivos.")
                    color: Theme.textSecondary
                    font.family: Theme.font; font.pixelSize: Theme.fontCaption
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: onLbl.implicitWidth + 28; height: 32; radius: 16
                    color: onMouse.containsMouse ? Theme.fill : Theme.field
                    Behavior on color { ColorAnimation { duration: Theme.durFast } }
                    Text {
                        id: onLbl
                        anchors.centerIn: parent
                        text: I18n.tr("Activar Bluetooth")
                        color: onMouse.containsMouse ? Theme.onAccent : Theme.textPrimary
                        font.family: Theme.font; font.pixelSize: Theme.fontCaption; font.weight: Font.DemiBold
                    }
                    MouseArea {
                        id: onMouse; anchors.fill: parent
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { if (root.adapter) root.adapter.enabled = true }
                    }
                }
            }
        }

        // Barra de escaneo (solo cuando está encendido).
        Item {
            visible: root.adapterOn
            width: parent.width; height: 28
            Text {
                anchors.left: parent.left; anchors.leftMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                text: root.scanning ? I18n.tr("Buscando dispositivos…") : I18n.tr("Escaneo en pausa")
                color: Theme.textSecondary
                font.family: Theme.font; font.pixelSize: Theme.fontCaption
            }
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: scanRow.implicitWidth + 20; height: 26; radius: 13
                color: scanMouse.containsMouse ? Theme.hover : Theme.surface
                Behavior on color { ColorAnimation { duration: Theme.durMicro } }
                Row {
                    id: scanRow
                    anchors.centerIn: parent
                    spacing: 6
                    Icon {
                        name: "restart"; size: 12; tone: "gray"
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: root.scanning ? I18n.tr("Detener") : I18n.tr("Buscar")
                        color: Theme.textPrimary
                        font.family: Theme.font; font.pixelSize: Theme.fontTiny; font.weight: Font.Medium
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                MouseArea {
                    id: scanMouse; anchors.fill: parent
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: { if (root.adapter) root.adapter.discovering = !root.adapter.discovering }
                }
            }
        }

        // Aviso breve si falló un emparejamiento.
        Text {
            visible: root.adapterOn && root.pairError !== ""
            width: parent.width
            leftPadding: 6; rightPadding: 6
            wrapMode: Text.WordWrap
            text: root.pairError
            color: Theme.danger
            font.family: Theme.font; font.pixelSize: Theme.fontTiny
        }

        // Lista desplazable de dispositivos (nunca estira ni desborda la isla).
        Flickable {
            id: flick
            visible: root.adapterOn
            width: parent.width
            height: Math.min(Math.max(list.implicitHeight, 64), 380)
            contentHeight: list.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height + 1

            Column {
                id: list
                width: flick.width
                spacing: 4

                // Mis dispositivos (conectados / emparejados).
                Text {
                    visible: root.knownDevices.length > 0
                    leftPadding: 6; bottomPadding: 2
                    text: I18n.tr("Mis dispositivos")
                    color: Theme.textSecondary
                    font.family: Theme.font; font.pixelSize: Theme.fontCaption; font.weight: Font.DemiBold
                }

                Repeater {
                    model: root.knownDevices
                    delegate: Rectangle {
                        id: kRow
                        required property var modelData
                        readonly property bool busy: modelData.pairing
                            || modelData.state === BluetoothDeviceState.Connecting
                            || modelData.state === BluetoothDeviceState.Disconnecting
                        readonly property bool armed: root.armedForgetAddr === modelData.address

                        width: list.width; height: 48; radius: 14
                        color: kMouse.containsMouse ? Theme.hover : Theme.surface
                        Behavior on color { ColorAnimation { duration: Theme.durMicro } }

                        Rectangle {
                            id: kIcon
                            x: 8; anchors.verticalCenter: parent.verticalCenter
                            width: 32; height: 32; radius: 16
                            color: kRow.modelData.connected ? Theme.fill : Theme.field
                            Icon {
                                anchors.centerIn: parent
                                name: root.iconFor(kRow.modelData)
                                size: 16
                                tone: kRow.modelData.connected ? "white" : "gray"
                            }
                        }

                        Column {
                            anchors.left: kIcon.right; anchors.leftMargin: 10
                            anchors.right: kActions.left; anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: kRow.modelData.name || kRow.modelData.deviceName || kRow.modelData.address
                                color: Theme.textPrimary
                                font.family: Theme.font; font.pixelSize: Theme.fontLabel
                                font.weight: kRow.modelData.connected ? Font.DemiBold : Font.Normal
                            }
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: kRow.armed ? I18n.tr("Toca × de nuevo para olvidar") : root.statusFor(kRow.modelData)
                                color: kRow.armed ? Theme.danger : Theme.textSecondary
                                font.family: Theme.font; font.pixelSize: Theme.fontTiny
                            }
                        }

                        MouseArea {
                            id: kMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: kRow.busy ? Qt.BusyCursor : Qt.PointingHandCursor
                            onClicked: {
                                if (kRow.busy) return
                                root.armedForgetAddr = ""
                                if (kRow.modelData.connected) kRow.modelData.disconnect()
                                else if (!kRow.modelData.paired && !kRow.modelData.bonded) root.pairAndConnect(kRow.modelData)
                                else kRow.modelData.connect()
                            }
                        }

                        Row {
                            id: kActions
                            anchors.right: parent.right; anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            Icon {
                                visible: kRow.modelData.connected
                                name: "check"; size: 14
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Rectangle {
                                width: 24; height: 24; radius: 12
                                anchors.verticalCenter: parent.verticalCenter
                                visible: kMouse.containsMouse || fMouse.containsMouse || kRow.armed
                                color: kRow.armed ? Theme.danger : (fMouse.containsMouse ? Theme.field : "transparent")
                                Behavior on color { ColorAnimation { duration: Theme.durMicro } }
                                Icon {
                                    anchors.centerIn: parent
                                    name: "dismiss"; size: 12
                                    tone: kRow.armed ? "white" : "gray"
                                }
                                MouseArea {
                                    id: fMouse
                                    anchors.fill: parent; anchors.margins: -3
                                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (!kRow.armed) {
                                            root.armedForgetAddr = kRow.modelData.address
                                            disarmForget.restart()
                                        } else {
                                            root.armedForgetAddr = ""
                                            disarmForget.stop()
                                            kRow.modelData.forget()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Item { visible: root.knownDevices.length > 0 && root.nearbyDevices.length > 0; width: 1; height: 8 }

                // Dispositivos disponibles cercanos.
                Text {
                    visible: root.nearbyDevices.length > 0
                    leftPadding: 6; bottomPadding: 2
                    text: I18n.tr("Disponibles")
                    color: Theme.textSecondary
                    font.family: Theme.font; font.pixelSize: Theme.fontCaption; font.weight: Font.DemiBold
                }

                Repeater {
                    model: root.nearbyDevices
                    delegate: Rectangle {
                        id: nRow
                        required property var modelData
                        readonly property bool busy: modelData.pairing
                            || root.pairingAddr === modelData.address
                            || modelData.state === BluetoothDeviceState.Connecting

                        width: list.width; height: 44; radius: 14
                        color: nMouse.containsMouse ? Theme.hover : Theme.surface
                        Behavior on color { ColorAnimation { duration: Theme.durMicro } }

                        Rectangle {
                            id: nIcon
                            x: 8; anchors.verticalCenter: parent.verticalCenter
                            width: 30; height: 30; radius: 15
                            color: Theme.field
                            Icon {
                                anchors.centerIn: parent
                                name: root.iconFor(nRow.modelData)
                                size: 15; tone: "gray"
                            }
                        }

                        Column {
                            anchors.left: nIcon.right; anchors.leftMargin: 10
                            anchors.right: parent.right; anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: nRow.modelData.name || nRow.modelData.deviceName || nRow.modelData.address
                                color: Theme.textPrimary
                                font.family: Theme.font; font.pixelSize: Theme.fontLabel
                            }
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: root.pairingAddr === nRow.modelData.address ? I18n.tr("Emparejando y conectando…") : root.statusFor(nRow.modelData)
                                color: Theme.textSecondary
                                font.family: Theme.font; font.pixelSize: Theme.fontTiny
                            }
                        }

                        MouseArea {
                            id: nMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: nRow.busy ? Qt.BusyCursor : Qt.PointingHandCursor
                            onClicked: {
                                if (nRow.busy) return
                                root.pairAndConnect(nRow.modelData)
                            }
                        }
                    }
                }

                // Estado vacío cuando no hay emparejados ni cercanos aún.
                Text {
                    visible: root.knownDevices.length === 0 && root.nearbyDevices.length === 0
                    width: list.width; height: 64
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    wrapMode: Text.WordWrap
                    text: root.scanning ? I18n.tr("Buscando dispositivos cercanos…") : I18n.tr("No hay dispositivos disponibles")
                    color: Theme.textSecondary
                    font.family: Theme.font; font.pixelSize: Theme.fontCaption
                }
            }
        }
    }
}
