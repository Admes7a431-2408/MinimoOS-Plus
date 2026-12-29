// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
pragma ComponentBehavior: Bound
import QtQuick
import "../../Common"

// Subvista dedicada de dispositivos conectados dentro del panel de estado.
Item {
    id: root
    signal back()
    property var devices: null
    implicitHeight: col.implicitHeight

    readonly property var rows: {
        if (!devices) return []
        const out = []
        for (const k of (devices.keyboards || [])) out.push({ icon: "keyboard", label: I18n.tr("Teclado"), value: k })
        for (const m of (devices.mice || [])) out.push({ icon: "mouse", label: I18n.tr("Mouse"), value: m })
        if (devices.audio) out.push({ icon: "volume", label: "Audio", value: devices.audio })
        for (const b of (devices.bluetooth || [])) out.push({ icon: "bluetooth", label: "Bluetooth", value: b })
        for (const u of (devices.usb || [])) out.push({ icon: "usb", label: "USB", value: u })
        return out
    }

    Column {
        id: col
        width: parent.width
        spacing: Theme.space3

        // Cabecera: botón atrás y título.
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
                text: I18n.tr("Dispositivos")
                color: Theme.textPrimary
                font.family: Theme.font; font.pixelSize: Theme.fontHeading; font.weight: Font.DemiBold
            }
        }

        // Lista desplazable de dispositivos.
        Flickable {
            id: flick
            width: parent.width
            height: Math.min(Math.max(list.implicitHeight, 64), 400)
            contentHeight: list.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height + 1

            Column {
                id: list
                width: flick.width
                spacing: 4

                Text {
                    visible: root.rows.length === 0
                    width: list.width; height: 64
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: !root.devices ? I18n.tr("Buscando…") : I18n.tr("Sin dispositivos detectados")
                    color: Theme.textSecondary
                    font.family: Theme.font; font.pixelSize: Theme.fontCaption
                }

                Repeater {
                    model: root.rows
                    delegate: Rectangle {
                        id: dRow
                        required property var modelData
                        width: list.width; height: 48; radius: 14
                        color: Theme.surface

                        Rectangle {
                            id: dIcon
                            x: 8; anchors.verticalCenter: parent.verticalCenter
                            width: 32; height: 32; radius: 16
                            color: Theme.field
                            Icon {
                                anchors.centerIn: parent
                                name: dRow.modelData.icon
                                size: 16; tone: "dark"
                            }
                        }

                        Column {
                            anchors.left: dIcon.right; anchors.leftMargin: 10
                            anchors.right: parent.right; anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: dRow.modelData.label
                                color: Theme.textPrimary
                                font.family: Theme.font; font.pixelSize: Theme.fontLabel; font.weight: Font.Medium
                            }
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: dRow.modelData.value
                                color: Theme.textSecondary
                                font.family: Theme.font; font.pixelSize: Theme.fontTiny
                            }
                        }
                    }
                }
            }
        }
    }
}
