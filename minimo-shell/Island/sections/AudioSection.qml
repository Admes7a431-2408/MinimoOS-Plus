// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.Pipewire
import "../../Common"

// Fila compacta de Audio dentro de StatusPanel: muestra la salida activa y abre AudioView.
Item {
    id: root
    signal openOutputs()
    property int radius: 18

    readonly property PwNode sink: Pipewire.defaultAudioSink
    PwObjectTracker { objects: root.sink ? [root.sink] : [] }

    function prettyName(node) {
        if (!node) return I18n.tr("Sin salida")
        let raw = (node.nickname || node.description || node.name || "").trim()
        raw = raw.replace(/^.*On-Package HD Audio\s*/i, "")
        raw = raw.replace(/^HDMI\s*\/\s*DisplayPort\s*(\d+)\s*Output.*$/i, "HDMI $1")
        if (/^Headphones$/i.test(raw)) return I18n.tr("Audífonos")
        if (/^Speaker(s)?$/i.test(raw)) return I18n.tr("Altavoces")
        return raw || I18n.tr("Audio")
    }

    readonly property bool isMuted: sink !== null && sink.audio !== null && sink.audio.muted
    readonly property int volPct: sink !== null && sink.audio !== null ? Math.round(sink.audio.volume * 100) : 0

    visible: sink !== null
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
            color: root.isMuted ? Theme.field : Theme.fill
            Behavior on color { ColorAnimation { duration: Theme.durFast } }
            Icon {
                anchors.centerIn: parent
                name: root.isMuted ? "mute" : "volume"
                size: 18
                tone: root.isMuted ? "gray" : "white"
            }
        }

        Column {
            anchors.left: badge.right; anchors.leftMargin: 12
            anchors.right: volLbl.left; anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            Text {
                width: parent.width; elide: Text.ElideRight
                text: I18n.tr("Audio")
                color: Theme.textPrimary
                font.family: Theme.font; font.pixelSize: Theme.fontLabel; font.weight: Font.DemiBold
            }
            Text {
                width: parent.width; elide: Text.ElideRight
                text: root.prettyName(root.sink)
                color: Theme.textSecondary
                font.family: Theme.font; font.pixelSize: Theme.fontCaption
            }
        }

        Text {
            id: volLbl
            anchors.right: chev.left; anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: root.isMuted ? I18n.tr("Silencio") : root.volPct + "%"
            color: Theme.textSecondary
            font.family: Theme.font; font.pixelSize: Theme.fontCaption
            font.features: { "tnum": 1 }
        }

        Icon {
            id: chev
            anchors.right: parent.right; anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            name: "back"; size: 14; tone: "gray"
            rotation: 180
            opacity: rowMouse.containsMouse ? 1 : 0.6
            Behavior on opacity { NumberAnimation { duration: Theme.durMicro } }
        }

        MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.openOutputs()
        }
    }
}
