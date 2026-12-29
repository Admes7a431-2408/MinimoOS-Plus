// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Bluetooth
import "../../Common"

// Bluetooth: fila compacta con estado e interruptor; al tocarla abre la subvista
// BluetoothView dentro del panel de estado (sin estirar ni cortar el panel principal).
Item {
    id: root
    signal openDevices()
    property int radius: 18

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool adapterOn: adapter !== null && adapter.enabled
    readonly property var connectedDevices: {
        if (!adapter || !adapter.devices) return []
        return adapter.devices.values.filter(d => d && d.connected)
    }

    function deviceLabel(d) {
        if (!d) return ""
        const base = d.name || d.deviceName || d.address
        if (d.batteryAvailable && d.battery >= 0) {
            const pct = d.battery <= 1 ? Math.round(d.battery * 100) : Math.round(d.battery)
            return base + " · " + pct + "%"
        }
        return base
    }

    visible: adapter !== null
    implicitHeight: visible ? 52 : 0
    height: implicitHeight

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: rowMouse.containsMouse ? Theme.hover : Theme.surface
        Behavior on color { ColorAnimation { duration: Theme.durMicro } }

        Rectangle {
            id: badge
            x: 8; anchors.verticalCenter: parent.verticalCenter
            width: 36; height: 36; radius: 18
            color: root.adapterOn ? Theme.fill : Theme.field
            Behavior on color { ColorAnimation { duration: Theme.durFast } }
            Icon {
                anchors.centerIn: parent
                name: "bluetooth"
                size: 18
                tone: root.adapterOn ? "white" : "gray"
            }
        }

        Column {
            anchors.left: badge.right; anchors.leftMargin: 12
            anchors.right: chev.left; anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            Text {
                width: parent.width; elide: Text.ElideRight
                text: "Bluetooth"
                color: Theme.textPrimary
                font.family: Theme.font; font.pixelSize: Theme.fontLabel; font.weight: Font.DemiBold
            }
            Text {
                width: parent.width; elide: Text.ElideRight
                text: !root.adapterOn ? I18n.tr("Desactivado")
                    : root.connectedDevices.length === 1 ? root.deviceLabel(root.connectedDevices[0])
                    : root.connectedDevices.length > 1 ? I18n.tr("%1 conectados", root.connectedDevices.length)
                    : I18n.tr("Sin conexión")
                color: Theme.textSecondary
                font.family: Theme.font; font.pixelSize: Theme.fontCaption
            }
        }

        MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.openDevices()
        }

        Icon {
            id: chev
            anchors.right: sw.left; anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            name: "back"; size: 14; tone: "gray"
            rotation: 180
            opacity: rowMouse.containsMouse ? 1 : 0.6
            Behavior on opacity { NumberAnimation { duration: Theme.durMicro } }
        }

        MSwitch {
            id: sw
            anchors.right: parent.right; anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            checked: root.adapterOn
            onToggled: v => {
                if (root.adapter) root.adapter.enabled = v
            }
        }
    }
}
