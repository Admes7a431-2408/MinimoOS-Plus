// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
pragma ComponentBehavior: Bound
import QtQuick
import "../../Common"

// Wi-Fi: fila compacta con red actual, señal e interruptor; al tocarla abre la subvista
// WifiView dentro del panel de estado (sin estirar ni cortar el panel principal).
Item {
    id: root
    signal openNetworks()
    property bool active: false            // panel abierto: consultar NetworkManager
    property int radius: 18                // igual que las tarjetas del panel de estado

    visible: Network.hasNmcli && Network.hasWifi
    implicitHeight: visible ? 52 : 0
    height: implicitHeight

    onActiveChanged: {
        active ? Network.acquire() : Network.release()
        if (!active) Network.error = ""
    }
    Component.onDestruction: if (active) Network.release()

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: rowMouse.containsMouse ? Theme.hover : Theme.surface
        Behavior on color { ColorAnimation { duration: Theme.durMicro } }

        Rectangle {
            id: badge
            x: 8; anchors.verticalCenter: parent.verticalCenter
            width: 36; height: 36; radius: 18
            color: Network.wifiEnabled ? Theme.fill : Theme.field
            Behavior on color { ColorAnimation { duration: Theme.durFast } }
            Icon { anchors.centerIn: parent; name: "wifi"; size: 18; tone: Network.wifiEnabled ? "white" : "gray" }
        }

        Column {
            anchors.left: badge.right; anchors.leftMargin: 12
            anchors.right: sigRow.left; anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            Text {
                width: parent.width; elide: Text.ElideRight
                text: "Wi-Fi"
                color: Theme.textPrimary
                font.family: Theme.font; font.pixelSize: Theme.fontLabel; font.weight: Font.DemiBold
            }
            Text {
                width: parent.width; elide: Text.ElideRight
                text: !Network.wifiEnabled ? I18n.tr("Desactivado")
                    : Network.connecting ? I18n.tr("Conectando a %1…", Network.connecting)
                    : Network.ssid || I18n.tr("Sin conexión")
                color: Theme.textSecondary
                font.family: Theme.font; font.pixelSize: Theme.fontCaption
            }
        }

        MouseArea {
            id: rowMouse
            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: root.openNetworks()
        }

        Row {
            id: sigRow
            anchors.right: sw.left; anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            SignalBars {
                signal: Network.signal
                visible: Network.ssid !== "" && Network.wifiEnabled
                anchors.verticalCenter: parent.verticalCenter
            }
            Icon {
                name: "back"; size: 14; tone: "gray"
                rotation: 180
                opacity: rowMouse.containsMouse ? 1 : 0.6
                anchors.verticalCenter: parent.verticalCenter
                Behavior on opacity { NumberAnimation { duration: Theme.durMicro } }
            }
        }

        MSwitch {
            id: sw
            anchors.right: parent.right; anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            checked: Network.wifiEnabled
            onToggled: v => Network.setEnabled(v)
        }
    }
}
