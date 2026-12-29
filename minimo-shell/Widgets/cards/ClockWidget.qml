// SPDX-License-Identifier: MIT
// Copyright (c) 2026 byAdmes — MinimoOS+
import QtQuick
import Quickshell
import "../../Common"

// Widget de reloj minimalista para el escritorio.
// Usa SystemClock nativo (sin subprocesos ni timers manuales).
Rectangle {
    id: root
    property bool active: true
    property var options: ({})

    readonly property bool showSeconds: !!(options && options.showSeconds)
    readonly property bool showDate: options && typeof options.showDate === "boolean" ? options.showDate : true
    readonly property bool format24h: options && typeof options.format24h === "boolean" ? options.format24h : true

    readonly property string timePattern: format24h
        ? (showSeconds ? "HH:mm:ss" : "HH:mm")
        : (showSeconds ? "hh:mm:ss ap" : "hh:mm ap")

    readonly property string timeText: Qt.formatDateTime(clock.date, timePattern)
    readonly property string dateText: {
        const s = Qt.formatDateTime(clock.date, "dddd, d 'de' MMMM")
        return s.length > 0 ? s.charAt(0).toUpperCase() + s.slice(1) : s
    }

    implicitWidth: 252
    implicitHeight: showDate ? 112 : 84
    radius: Theme.radiusCard
    color: Theme.card
    border.width: 1
    border.color: Theme.track

    Behavior on color { ColorAnimation { duration: Theme.durColor } }
    Behavior on border.color { ColorAnimation { duration: Theme.durColor } }

    SystemClock {
        id: clock
        precision: (root.showSeconds && root.active) ? SystemClock.Seconds : SystemClock.Minutes
        enabled: root.active
    }

    Column {
        anchors.centerIn: parent
        width: parent.width - Theme.padPanel * 2
        spacing: Theme.space1

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.timeText
            color: Theme.textPrimary
            font.family: Theme.font
            font.pixelSize: root.showSeconds ? 36 : 44
            font.weight: Font.DemiBold
            font.features: ({ "tnum": 1 })
            elide: Text.ElideRight
        }

        Text {
            visible: root.showDate
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.dateText
            color: Theme.textSecondary
            font.family: Theme.font
            font.pixelSize: Theme.fontLabel
            font.weight: Font.Normal
            elide: Text.ElideRight
        }
    }
}
