// SPDX-License-Identifier: MIT
// Copyright (c) 2026 byAdmes — MinimoOS+
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../../Common"

// Widget de reloj adaptativo para el escritorio (MinimoOS+).
// Reorganiza su composición según (spanCols, spanRows) y usa SystemClock nativo
// (sin subprocesos ni timers manuales).
Rectangle {
    id: root
    property bool active: true
    property var options: ({})
    property int spanCols: 2
    property int spanRows: 1
    property bool editing: false

    readonly property bool showSeconds: !!(options && options.showSeconds)
    readonly property bool showDate: options && typeof options.showDate === "boolean" ? options.showDate : true
    readonly property bool format24h: options && typeof options.format24h === "boolean" ? options.format24h : true

    readonly property string mode: {
        if (spanCols <= 1 && spanRows <= 1) return "compact"
        if (spanCols <= 1 && spanRows >= 2) return "vertical"
        if (spanCols >= 4 && spanRows >= 2) return "expanded"
        if (spanCols >= 2 && spanRows >= 2) return "square"
        return "horizontal"
    }

    readonly property date now: clock.date
    readonly property string hhText: {
        const h = now.getHours()
        const disp = format24h ? h : (h % 12 === 0 ? 12 : h % 12)
        return (disp < 10 ? "0" : "") + disp
    }
    readonly property string mmText: (now.getMinutes() < 10 ? "0" : "") + now.getMinutes()
    readonly property string ssText: (now.getSeconds() < 10 ? "0" : "") + now.getSeconds()
    readonly property string ampmText: now.getHours() < 12 ? "AM" : "PM"

    readonly property string timeCore: hhText + ":" + mmText
    readonly property string timeWithSec: showSeconds ? (timeCore + ":" + ssText) : timeCore

    readonly property string weekdayFull: capitalize(Qt.formatDateTime(now, "dddd"))
    readonly property string weekdayShort: capitalize(Qt.formatDateTime(now, "ddd")).replace(".", "")
    readonly property string dateShort: capitalize(Qt.formatDateTime(now, "d MMM"))
    readonly property string dateFull: capitalize(Qt.formatDateTime(now, "d 'de' MMMM"))
    readonly property string dateLong: capitalize(Qt.formatDateTime(now, "d 'de' MMMM 'de' yyyy"))

    readonly property real dayProgress: Math.max(0, Math.min(1, (now.getHours() * 60 + now.getMinutes()) / 1440))
    readonly property int dayPercent: Math.round(dayProgress * 100)

    readonly property string greeting: {
        const h = now.getHours()
        if (h < 6) return I18n.tr("Buenas noches")
        if (h < 12) return I18n.tr("Buenos días")
        if (h < 19) return I18n.tr("Buenas tardes")
        return I18n.tr("Buenas noches")
    }

    readonly property int dayOfYear: {
        const start = new Date(now.getFullYear(), 0, 0)
        const diff = (now - start) + ((start.getTimezoneOffset() - now.getTimezoneOffset()) * 60000)
        return Math.floor(diff / 86400000)
    }

    readonly property int isoWeek: {
        const d = new Date(Date.UTC(now.getFullYear(), now.getMonth(), now.getDate()))
        const dayNum = d.getUTCDay() || 7
        d.setUTCDate(d.getUTCDate() + 4 - dayNum)
        const yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1))
        return Math.ceil((((d - yearStart) / 86400000) + 1) / 7)
    }

    readonly property int daysLeftInMonth: {
        const total = new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate()
        return Math.max(0, total - now.getDate())
    }

    readonly property string utcTimeText: {
        const h = now.getUTCHours()
        const m = now.getUTCMinutes()
        return (h < 10 ? "0" : "") + h + ":" + (m < 10 ? "0" : "") + m + " UTC"
    }

    function capitalize(s) {
        if (!s || s.length === 0) return ""
        return s.charAt(0).toUpperCase() + s.slice(1)
    }

    implicitWidth: 238
    implicitHeight: 104
    radius: Theme.radiusCard
    color: Theme.card
    border.width: 1
    border.color: Theme.track
    clip: true

    Behavior on color { ColorAnimation { duration: Theme.durColor } }
    Behavior on border.color { ColorAnimation { duration: Theme.durColor } }

    SystemClock {
        id: clock
        precision: (root.showSeconds && root.active) ? SystemClock.Seconds : SystemClock.Minutes
        enabled: root.active
    }

    // ── 1×1: COMPACTO ────────────────────────────────────────────────────────
    Item {
        anchors.fill: parent
        anchors.margins: Theme.space2
        visible: opacity > 0.01
        opacity: root.mode === "compact" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.durFast } }

        Column {
            anchors.centerIn: parent
            spacing: 2

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.timeCore
                color: Theme.textPrimary
                font.family: Theme.font
                font.pixelSize: 28
                font.weight: Font.DemiBold
                font.features: ({ "tnum": 1 })
            }

            Rectangle {
                visible: !root.format24h
                anchors.horizontalCenter: parent.horizontalCenter
                height: 16
                width: ampmChipText.implicitWidth + 10
                radius: 8
                color: Theme.field
                Text {
                    id: ampmChipText
                    anchors.centerIn: parent
                    text: root.ampmText
                    color: Theme.textSecondary
                    font.family: Theme.font
                    font.pixelSize: 9
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    // ── 1×2: VERTICAL ────────────────────────────────────────────────────────
    Item {
        anchors.fill: parent
        anchors.margins: Theme.space3
        visible: opacity > 0.01
        opacity: root.mode === "vertical" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.durFast } }

        Column {
            anchors.centerIn: parent
            width: parent.width
            spacing: Theme.space1

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.hhText
                color: Theme.textPrimary
                font.family: Theme.font
                font.pixelSize: 38
                font.weight: Font.DemiBold
                font.features: ({ "tnum": 1 })
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.mmText
                color: Theme.textPrimary
                font.family: Theme.font
                font.pixelSize: 38
                font.weight: Font.Light
                font.features: ({ "tnum": 1 })
            }

            Text {
                visible: !root.format24h
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.ampmText
                color: Theme.textSecondary
                font.family: Theme.font
                font.pixelSize: 10
                font.weight: Font.DemiBold
            }

            Rectangle {
                visible: root.showDate
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width, 52)
                height: 1
                color: Theme.track
            }

            Item {
                visible: root.showDate
                width: parent.width
                height: Theme.space1
            }

            Rectangle {
                visible: root.showDate
                anchors.horizontalCenter: parent.horizontalCenter
                height: 22
                width: Math.min(parent.width, vDateText.implicitWidth + 14)
                radius: 11
                color: Theme.field
                Text {
                    id: vDateText
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, parent.width - 10)
                    elide: Text.ElideRight
                    text: root.weekdayShort + " " + root.now.getDate()
                    color: Theme.textSecondary
                    font.family: Theme.font
                    font.pixelSize: Theme.fontTiny
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    // ── 2×1 / 4×1: HORIZONTAL ────────────────────────────────────────────────
    Item {
        anchors.fill: parent
        anchors.leftMargin: Theme.padPanel
        anchors.rightMargin: Theme.padPanel
        anchors.topMargin: Theme.space2
        anchors.bottomMargin: Theme.space2
        visible: opacity > 0.01
        opacity: root.mode === "horizontal" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.durFast } }

        Row {
            anchors.centerIn: parent
            spacing: root.spanCols >= 4 ? Theme.space6 : Theme.space4

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.timeWithSec
                    color: Theme.textPrimary
                    font.family: Theme.font
                    font.pixelSize: root.spanCols >= 4 ? 46 : (root.showSeconds ? 28 : 34)
                    font.weight: Font.DemiBold
                    font.features: ({ "tnum": 1 })
                }
                Text {
                    visible: !root.format24h
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.ampmText
                    color: Theme.textSecondary
                    font.family: Theme.font
                    font.pixelSize: root.spanCols >= 4 ? Theme.fontCaption : 10
                    font.weight: Font.DemiBold
                }
            }

            Rectangle {
                visible: root.showDate
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: root.spanCols >= 4 ? 44 : 36
                color: Theme.track
            }

            Column {
                visible: root.showDate
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Text {
                    text: root.weekdayFull
                    color: Theme.textPrimary
                    font.family: Theme.font
                    font.pixelSize: root.spanCols >= 4 ? Theme.fontHeading : Theme.fontLabel
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    text: root.spanCols >= 4 ? root.dateLong : root.dateShort
                    color: Theme.textSecondary
                    font.family: Theme.font
                    font.pixelSize: root.spanCols >= 4 ? Theme.fontBody : Theme.fontCaption
                    elide: Text.ElideRight
                }
            }
        }
    }

    // ── 2×2: CUADRADO ────────────────────────────────────────────────────────
    Item {
        anchors.fill: parent
        anchors.margins: Theme.padPanel
        visible: opacity > 0.01
        opacity: root.mode === "square" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.durFast } }

        Column {
            anchors.centerIn: parent
            width: parent.width
            spacing: Theme.space2

            Text {
                visible: root.showDate
                width: parent.width
                text: root.weekdayFull
                color: Theme.textSecondary
                font.family: Theme.font
                font.pixelSize: Theme.fontCaption
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            Row {
                spacing: 6
                Text {
                    text: root.timeWithSec
                    color: Theme.textPrimary
                    font.family: Theme.font
                    font.pixelSize: root.showSeconds ? 34 : 44
                    font.weight: Font.DemiBold
                    font.features: ({ "tnum": 1 })
                }
                Text {
                    visible: !root.format24h
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 8
                    text: root.ampmText
                    color: Theme.textSecondary
                    font.family: Theme.font
                    font.pixelSize: Theme.fontCaption
                    font.weight: Font.DemiBold
                }
            }

            Text {
                visible: root.showDate
                width: parent.width
                text: root.dateFull
                color: Theme.textPrimary
                font.family: Theme.font
                font.pixelSize: Theme.fontBody
                elide: Text.ElideRight
            }

            Item { width: 1; height: Theme.space1 }

            Column {
                width: parent.width
                spacing: 4
                Row {
                    width: parent.width
                    Text {
                        width: parent.width - sqPct.implicitWidth
                        text: I18n.tr("Progreso del día")
                        color: Theme.textSecondary
                        font.family: Theme.font
                        font.pixelSize: Theme.fontTiny
                    }
                    Text {
                        id: sqPct
                        text: root.dayPercent + "%"
                        color: Theme.textPrimary
                        font.family: Theme.font
                        font.pixelSize: Theme.fontTiny
                        font.weight: Font.DemiBold
                        font.features: ({ "tnum": 1 })
                    }
                }
                Rectangle {
                    width: parent.width
                    height: 6
                    radius: 3
                    color: Theme.track
                    Rectangle {
                        width: parent.width * root.dayProgress
                        height: parent.height
                        radius: 3
                        color: Theme.fill
                    }
                }
            }
        }
    }

    // ── 4×2 / 6×4: EXPANDIDO ─────────────────────────────────────────────────
    Item {
        anchors.fill: parent
        anchors.margins: root.spanRows >= 4 ? Theme.space6 : Theme.padPanel
        visible: opacity > 0.01
        opacity: root.mode === "expanded" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.durFast } }

        Row {
            anchors.fill: parent
            spacing: Theme.space6

            // Panel izquierdo: reloj principal, saludo y fecha completa.
            Item {
                width: Math.floor((parent.width - parent.spacing - 1) * 0.56)
                height: parent.height

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    spacing: root.spanRows >= 4 ? Theme.space3 : Theme.space1

                    Text {
                        width: parent.width
                        text: root.greeting
                        color: Theme.textSecondary
                        font.family: Theme.font
                        font.pixelSize: root.spanRows >= 4 ? Theme.fontHeading : Theme.fontLabel
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Row {
                        spacing: 8
                        Text {
                            text: root.timeWithSec
                            color: Theme.textPrimary
                            font.family: Theme.font
                            font.pixelSize: root.spanRows >= 4 ? (root.showSeconds ? 58 : 74) : (root.showSeconds ? 44 : 56)
                            font.weight: Font.DemiBold
                            font.features: ({ "tnum": 1 })
                        }
                        Text {
                            visible: !root.format24h
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: root.spanRows >= 4 ? 14 : 10
                            text: root.ampmText
                            color: Theme.textSecondary
                            font.family: Theme.font
                            font.pixelSize: root.spanRows >= 4 ? Theme.fontHeading : Theme.fontLabel
                            font.weight: Font.DemiBold
                        }
                    }

                    Text {
                        visible: root.showDate
                        width: parent.width
                        text: root.weekdayFull + ", " + root.dateLong
                        color: Theme.textSecondary
                        font.family: Theme.font
                        font.pixelSize: root.spanRows >= 4 ? Theme.fontHeading : Theme.fontBody
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                }
            }

            Rectangle {
                width: 1
                height: parent.height - Theme.space2
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.track
            }

            // Panel derecho: métricas reales del calendario y del día.
            Item {
                width: parent.width - Math.floor((parent.width - parent.spacing - 1) * 0.56) - parent.spacing - 1
                height: parent.height

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    spacing: root.spanRows >= 4 ? Theme.space4 : Theme.space2

                    Column {
                        width: parent.width
                        spacing: 6
                        Row {
                            width: parent.width
                            Text {
                                width: parent.width - exPct.implicitWidth
                                text: I18n.tr("Progreso del día")
                                color: Theme.textSecondary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontCaption
                                elide: Text.ElideRight
                            }
                            Text {
                                id: exPct
                                text: root.dayPercent + "%"
                                color: Theme.textPrimary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontCaption
                                font.weight: Font.DemiBold
                                font.features: ({ "tnum": 1 })
                            }
                        }
                        Rectangle {
                            width: parent.width
                            height: 8
                            radius: 4
                            color: Theme.track
                            Rectangle {
                                width: parent.width * root.dayProgress
                                height: parent.height
                                radius: 4
                                color: Theme.fill
                            }
                        }
                    }

                    Grid {
                        width: parent.width
                        columns: 2
                        rowSpacing: root.spanRows >= 4 ? Theme.space3 : Theme.space2
                        columnSpacing: Theme.space2

                        Rectangle {
                            width: (parent.width - parent.columnSpacing) / 2
                            height: root.spanRows >= 4 ? 64 : 46
                            radius: Theme.radiusField
                            color: Theme.field
                            Column {
                                anchors.centerIn: parent
                                spacing: 1
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "S" + root.isoWeek
                                    color: Theme.textPrimary
                                    font.family: Theme.font
                                    font.pixelSize: root.spanRows >= 4 ? Theme.fontHeading : Theme.fontBody
                                    font.weight: Font.DemiBold
                                    font.features: ({ "tnum": 1 })
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: I18n.tr("Semana ISO")
                                    color: Theme.textSecondary
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontTiny - 1
                                }
                            }
                        }

                        Rectangle {
                            width: (parent.width - parent.columnSpacing) / 2
                            height: root.spanRows >= 4 ? 64 : 46
                            radius: Theme.radiusField
                            color: Theme.field
                            Column {
                                anchors.centerIn: parent
                                spacing: 1
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: String(root.dayOfYear)
                                    color: Theme.textPrimary
                                    font.family: Theme.font
                                    font.pixelSize: root.spanRows >= 4 ? Theme.fontHeading : Theme.fontBody
                                    font.weight: Font.DemiBold
                                    font.features: ({ "tnum": 1 })
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: I18n.tr("Día del año")
                                    color: Theme.textSecondary
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontTiny - 1
                                }
                            }
                        }

                        Rectangle {
                            width: (parent.width - parent.columnSpacing) / 2
                            height: root.spanRows >= 4 ? 64 : 46
                            radius: Theme.radiusField
                            color: Theme.field
                            Column {
                                anchors.centerIn: parent
                                spacing: 1
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: String(root.daysLeftInMonth)
                                    color: Theme.textPrimary
                                    font.family: Theme.font
                                    font.pixelSize: root.spanRows >= 4 ? Theme.fontHeading : Theme.fontBody
                                    font.weight: Font.DemiBold
                                    font.features: ({ "tnum": 1 })
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: I18n.tr("Restan del mes")
                                    color: Theme.textSecondary
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontTiny - 1
                                }
                            }
                        }

                        Rectangle {
                            width: (parent.width - parent.columnSpacing) / 2
                            height: root.spanRows >= 4 ? 64 : 46
                            radius: Theme.radiusField
                            color: Theme.field
                            Column {
                                anchors.centerIn: parent
                                spacing: 1
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.utcTimeText.replace(" UTC", "")
                                    color: Theme.textPrimary
                                    font.family: Theme.font
                                    font.pixelSize: root.spanRows >= 4 ? Theme.fontHeading : Theme.fontBody
                                    font.weight: Font.DemiBold
                                    font.features: ({ "tnum": 1 })
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "UTC"
                                    color: Theme.textSecondary
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontTiny - 1
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
