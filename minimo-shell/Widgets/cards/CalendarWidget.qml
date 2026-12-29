// SPDX-License-Identifier: MIT
// Copyright (c) 2026 byAdmes — MinimoOS+
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../../Common"
import "../../Common/calendar.js" as Cal

// Widget de calendario adaptativo para el escritorio (MinimoOS+).
// Reutiliza Common/calendar.js y reorganiza su composición según (spanCols, spanRows).
Rectangle {
    id: root
    property bool active: true
    property var options: ({})
    property int spanCols: 2
    property int spanRows: 2
    property bool editing: false

    readonly property bool weekStartsMonday: options && typeof options.weekStartsMonday === "boolean" ? options.weekStartsMonday : true
    readonly property int firstDay: weekStartsMonday ? 1 : 0

    readonly property string mode: {
        if (spanCols <= 1 && spanRows <= 1) return "today"
        if (spanCols >= 4 && spanRows >= 3) return "full"
        if (spanCols >= 4 && spanRows >= 2) return "split"
        return "mini"
    }

    readonly property date today: clock.date
    readonly property int todayY: today.getFullYear()
    readonly property int todayM: today.getMonth()
    readonly property int todayD: today.getDate()

    property int viewYear: today.getFullYear()
    property int viewMonth: today.getMonth()

    function stepMonth(delta) {
        if (root.editing) return
        const next = Cal.addMonths(root.viewYear, root.viewMonth, delta)
        root.viewYear = next.y
        root.viewMonth = next.m
    }

    function resetToToday() {
        if (root.editing) return
        root.viewYear = root.todayY
        root.viewMonth = root.todayM
    }

    function capitalize(s) {
        if (!s || s.length === 0) return ""
        return s.charAt(0).toUpperCase() + s.slice(1)
    }

    readonly property var cells: Cal.monthGrid(viewYear, viewMonth, firstDay)
    readonly property var weekdayLabels: weekStartsMonday
        ? ["L", "M", "X", "J", "V", "S", "D"]
        : ["D", "L", "M", "X", "J", "V", "S"]

    readonly property string monthLabel: capitalize(Qt.formatDateTime(new Date(viewYear, viewMonth, 1), "MMMM yyyy"))
    readonly property string monthShortToday: capitalize(Qt.formatDateTime(today, "MMM")).replace(".", "").toUpperCase()
    readonly property string monthFullToday: capitalize(Qt.formatDateTime(today, "MMMM"))
    readonly property string weekdayFullToday: capitalize(Qt.formatDateTime(today, "dddd"))
    readonly property string weekdayShortToday: capitalize(Qt.formatDateTime(today, "ddd")).replace(".", "")

    readonly property int dayOfYear: {
        const start = new Date(todayY, 0, 0)
        const diff = (today - start) + ((start.getTimezoneOffset() - today.getTimezoneOffset()) * 60000)
        return Math.floor(diff / 86400000)
    }
    readonly property int totalYearDays: Cal.isLeap(todayY) ? 366 : 365
    readonly property int isoWeek: {
        const d = new Date(Date.UTC(todayY, todayM, todayD))
        const dayNum = d.getUTCDay() || 7
        d.setUTCDate(d.getUTCDate() + 4 - dayNum)
        const yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1))
        return Math.ceil((((d - yearStart) / 86400000) + 1) / 7)
    }
    readonly property int daysLeftInMonth: Math.max(0, Cal.daysIn(todayY, todayM) - todayD)
    readonly property int quarter: Math.floor(todayM / 3) + 1

    function isToday(c) {
        return c.y === root.todayY && c.m === root.todayM && c.d === root.todayD
    }

    implicitWidth: 238
    implicitHeight: 222
    radius: Theme.radiusCard
    color: Theme.card
    border.width: 1
    border.color: Theme.track
    clip: true

    Behavior on color { ColorAnimation { duration: Theme.durColor } }
    Behavior on border.color { ColorAnimation { duration: Theme.durColor } }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
        enabled: root.active
    }

    // ── 1×1: HOY COMPACTO ────────────────────────────────────────────────────
    Item {
        anchors.fill: parent
        anchors.margins: Theme.space2
        visible: opacity > 0.01
        opacity: root.mode === "today" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.durFast } }

        Column {
            anchors.centerIn: parent
            spacing: 0

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.monthShortToday
                color: Theme.danger
                font.family: Theme.font
                font.pixelSize: 10
                font.weight: Font.Bold
                font.letterSpacing: 1
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: String(root.todayD)
                color: Theme.textPrimary
                font.family: Theme.font
                font.pixelSize: 40
                font.weight: Font.DemiBold
                font.features: ({ "tnum": 1 })
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.weekdayShortToday
                color: Theme.textSecondary
                font.family: Theme.font
                font.pixelSize: Theme.fontTiny
            }
        }
    }

    // ── 2×2: MINI MENSUAL ────────────────────────────────────────────────────
    Item {
        anchors.fill: parent
        anchors.margins: Theme.space4
        visible: opacity > 0.01
        opacity: root.mode === "mini" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.durFast } }

        Column {
            anchors.fill: parent
            spacing: Theme.space1

            Item {
                width: parent.width
                height: 22
                Text {
                    anchors.left: parent.left
                    anchors.right: miniNav.left
                    anchors.rightMargin: Theme.space1
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.monthLabel
                    color: Theme.textPrimary
                    font.family: Theme.font
                    font.pixelSize: Theme.fontLabel
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Row {
                    id: miniNav
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    visible: !root.editing
                    Rectangle {
                        width: 20; height: 20; radius: 10
                        color: miniPrevM.containsMouse ? Theme.hover : "transparent"
                        Text { anchors.centerIn: parent; text: "‹"; color: Theme.textSecondary; font.pixelSize: 15 }
                        MouseArea { id: miniPrevM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.stepMonth(-1) }
                    }
                    Rectangle {
                        width: 20; height: 20; radius: 10
                        color: miniNextM.containsMouse ? Theme.hover : "transparent"
                        Text { anchors.centerIn: parent; text: "›"; color: Theme.textSecondary; font.pixelSize: 15 }
                        MouseArea { id: miniNextM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.stepMonth(1) }
                    }
                }
            }

            Row {
                width: parent.width
                height: 16
                Repeater {
                    model: root.weekdayLabels
                    Text {
                        required property string modelData
                        width: parent.width / 7
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: modelData
                        color: Theme.textSecondary
                        font.family: Theme.font
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }
                }
            }

            Grid {
                width: parent.width
                height: parent.height - 46
                columns: 7
                rows: 6
                Repeater {
                    model: root.cells
                    Item {
                        id: mc
                        required property var modelData
                        readonly property bool cur: root.isToday(modelData)
                        width: parent.width / 7
                        height: parent.height / 6
                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.min(parent.width, parent.height) - 2
                            height: width
                            radius: width / 2
                            color: mc.cur ? Theme.fill : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: String(mc.modelData.d)
                                color: mc.cur ? Theme.onAccent : (mc.modelData.inMonth ? Theme.textPrimary : Theme.dot)
                                font.family: Theme.font
                                font.pixelSize: Theme.fontTiny
                                font.weight: mc.cur ? Font.DemiBold : Font.Normal
                                font.features: ({ "tnum": 1 })
                            }
                        }
                    }
                }
            }
        }
    }

    // ── 4×2: DIVIDIDO (HOY + MES) ────────────────────────────────────────────
    Item {
        anchors.fill: parent
        anchors.margins: Theme.padPanel
        visible: opacity > 0.01
        opacity: root.mode === "split" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.durFast } }

        Row {
            anchors.fill: parent
            spacing: Theme.space5

            // Izquierda: tarjeta de hoy.
            Item {
                width: Math.floor((parent.width - parent.spacing - 1) * 0.36)
                height: parent.height

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    spacing: 2

                    Text {
                        text: root.weekdayFullToday
                        color: Theme.danger
                        font.family: Theme.font
                        font.pixelSize: Theme.fontCaption
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Text {
                        text: String(root.todayD)
                        color: Theme.textPrimary
                        font.family: Theme.font
                        font.pixelSize: 58
                        font.weight: Font.DemiBold
                        font.features: ({ "tnum": 1 })
                    }
                    Text {
                        text: root.monthFullToday + " " + root.todayY
                        color: Theme.textSecondary
                        font.family: Theme.font
                        font.pixelSize: Theme.fontLabel
                        elide: Text.ElideRight
                    }
                    Item { width: 1; height: Theme.space1 }
                    Rectangle {
                        height: 22
                        width: spWeekText.implicitWidth + 14
                        radius: 11
                        color: Theme.field
                        Text {
                            id: spWeekText
                            anchors.centerIn: parent
                            text: I18n.tr("Semana %1", root.isoWeek)
                            color: Theme.textSecondary
                            font.family: Theme.font
                            font.pixelSize: Theme.fontTiny
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }

            Rectangle {
                width: 1
                height: parent.height - Theme.space2
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.track
            }

            // Derecha: cuadrícula mensual compacta.
            Column {
                width: parent.width - Math.floor((parent.width - parent.spacing - 1) * 0.36) - parent.spacing - 1
                height: parent.height
                spacing: Theme.space1

                Item {
                    width: parent.width
                    height: 22
                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.monthLabel
                        color: Theme.textPrimary
                        font.family: Theme.font
                        font.pixelSize: Theme.fontLabel
                        font.weight: Font.DemiBold
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        visible: !root.editing
                        Rectangle {
                            width: 22; height: 22; radius: 11
                            color: spPrevM.containsMouse ? Theme.hover : "transparent"
                            Text { anchors.centerIn: parent; text: "‹"; color: Theme.textSecondary; font.pixelSize: 16 }
                            MouseArea { id: spPrevM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.stepMonth(-1) }
                        }
                        Rectangle {
                            width: 22; height: 22; radius: 11
                            color: spNextM.containsMouse ? Theme.hover : "transparent"
                            Text { anchors.centerIn: parent; text: "›"; color: Theme.textSecondary; font.pixelSize: 16 }
                            MouseArea { id: spNextM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.stepMonth(1) }
                        }
                    }
                }

                Row {
                    width: parent.width
                    height: 16
                    Repeater {
                        model: root.weekdayLabels
                        Text {
                            required property string modelData
                            width: parent.width / 7
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData
                            color: Theme.textSecondary
                            font.family: Theme.font
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }
                    }
                }

                Grid {
                    width: parent.width
                    height: parent.height - 46
                    columns: 7
                    rows: 6
                    Repeater {
                        model: root.cells
                        Item {
                            id: sc
                            required property var modelData
                            readonly property bool cur: root.isToday(modelData)
                            width: parent.width / 7
                            height: parent.height / 6
                            Rectangle {
                                anchors.centerIn: parent
                                width: Math.min(parent.width, parent.height) - 2
                                height: width
                                radius: width / 2
                                color: sc.cur ? Theme.fill : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: String(sc.modelData.d)
                                    color: sc.cur ? Theme.onAccent : (sc.modelData.inMonth ? Theme.textPrimary : Theme.dot)
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontCaption
                                    font.weight: sc.cur ? Font.DemiBold : Font.Normal
                                    font.features: ({ "tnum": 1 })
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ── 4×4 / 6×4: COMPLETO + RESUMEN ────────────────────────────────────────
    Item {
        anchors.fill: parent
        anchors.margins: Theme.space6
        visible: opacity > 0.01
        opacity: root.mode === "full" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.durFast } }

        Row {
            anchors.fill: parent
            spacing: Theme.space6

            // Calendario mensual completo.
            Column {
                width: Math.floor((parent.width - parent.spacing - 1) * 0.68)
                height: parent.height
                spacing: Theme.space3

                Item {
                    width: parent.width
                    height: 32
                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.monthLabel
                        color: Theme.textPrimary
                        font.family: Theme.font
                        font.pixelSize: Theme.fontHeading + 3
                        font.weight: Font.DemiBold
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.space2
                        visible: !root.editing
                        Rectangle {
                            visible: root.viewYear !== root.todayY || root.viewMonth !== root.todayM
                            height: 28
                            width: todayBtnTxt.implicitWidth + 18
                            radius: 14
                            color: todayBtnM.containsMouse ? Theme.hover : Theme.field
                            Text {
                                id: todayBtnTxt
                                anchors.centerIn: parent
                                text: I18n.tr("Hoy")
                                color: Theme.textPrimary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontCaption
                                font.weight: Font.DemiBold
                            }
                            MouseArea { id: todayBtnM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.resetToToday() }
                        }
                        Rectangle {
                            width: 28; height: 28; radius: 14
                            color: flPrevM.containsMouse ? Theme.hover : Theme.field
                            Text { anchors.centerIn: parent; text: "‹"; color: Theme.textPrimary; font.pixelSize: 18 }
                            MouseArea { id: flPrevM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.stepMonth(-1) }
                        }
                        Rectangle {
                            width: 28; height: 28; radius: 14
                            color: flNextM.containsMouse ? Theme.hover : Theme.field
                            Text { anchors.centerIn: parent; text: "›"; color: Theme.textPrimary; font.pixelSize: 18 }
                            MouseArea { id: flNextM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.stepMonth(1) }
                        }
                    }
                }

                Row {
                    width: parent.width
                    height: 22
                    Repeater {
                        model: root.weekdayLabels
                        Text {
                            required property string modelData
                            width: parent.width / 7
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: modelData
                            color: Theme.textSecondary
                            font.family: Theme.font
                            font.pixelSize: Theme.fontCaption
                            font.weight: Font.DemiBold
                        }
                    }
                }

                Grid {
                    width: parent.width
                    height: parent.height - 78
                    columns: 7
                    rows: 6
                    Repeater {
                        model: root.cells
                        Item {
                            id: fc
                            required property var modelData
                            readonly property bool cur: root.isToday(modelData)
                            width: parent.width / 7
                            height: parent.height / 6
                            Rectangle {
                                anchors.centerIn: parent
                                width: Math.min(parent.width, parent.height, 44) - 4
                                height: width
                                radius: width / 2
                                color: fc.cur ? Theme.fill : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: String(fc.modelData.d)
                                    color: fc.cur ? Theme.onAccent : (fc.modelData.inMonth ? Theme.textPrimary : Theme.dot)
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontBody
                                    font.weight: fc.cur ? Font.DemiBold : Font.Normal
                                    font.features: ({ "tnum": 1 })
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                width: 1
                height: parent.height - Theme.space2
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.track
            }

            // Panel lateral con metadatos reales de la fecha.
            Column {
                width: parent.width - Math.floor((parent.width - parent.spacing - 1) * 0.68) - parent.spacing - 1
                height: parent.height
                spacing: Theme.space3

                Column {
                    width: parent.width
                    spacing: 2
                    Text {
                        text: root.weekdayFullToday
                        color: Theme.danger
                        font.family: Theme.font
                        font.pixelSize: Theme.fontCaption
                        font.weight: Font.DemiBold
                    }
                    Text {
                        text: String(root.todayD)
                        color: Theme.textPrimary
                        font.family: Theme.font
                        font.pixelSize: 52
                        font.weight: Font.DemiBold
                        font.features: ({ "tnum": 1 })
                    }
                    Text {
                        text: root.monthFullToday + " " + root.todayY
                        color: Theme.textSecondary
                        font.family: Theme.font
                        font.pixelSize: Theme.fontLabel
                    }
                }

                Rectangle { width: parent.width; height: 1; color: Theme.track }

                Column {
                    width: parent.width
                    spacing: Theme.space2

                    Row {
                        width: parent.width
                        Text { width: parent.width - wv.implicitWidth; text: I18n.tr("Semana ISO"); color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.fontCaption }
                        Text { id: wv; text: "S" + root.isoWeek; color: Theme.textPrimary; font.family: Theme.font; font.pixelSize: Theme.fontCaption; font.weight: Font.DemiBold; font.features: ({ "tnum": 1 }) }
                    }
                    Row {
                        width: parent.width
                        Text { width: parent.width - dy.implicitWidth; text: I18n.tr("Día del año"); color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.fontCaption }
                        Text { id: dy; text: root.dayOfYear + "/" + root.totalYearDays; color: Theme.textPrimary; font.family: Theme.font; font.pixelSize: Theme.fontCaption; font.weight: Font.DemiBold; font.features: ({ "tnum": 1 }) }
                    }
                    Row {
                        width: parent.width
                        Text { width: parent.width - dm.implicitWidth; text: I18n.tr("Restan del mes"); color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.fontCaption }
                        Text { id: dm; text: String(root.daysLeftInMonth); color: Theme.textPrimary; font.family: Theme.font; font.pixelSize: Theme.fontCaption; font.weight: Font.DemiBold; font.features: ({ "tnum": 1 }) }
                    }
                    Row {
                        width: parent.width
                        Text { width: parent.width - qv.implicitWidth; text: I18n.tr("Trimestre"); color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.fontCaption }
                        Text { id: qv; text: "T" + root.quarter + (Cal.isLeap(root.todayY) ? " · " + I18n.tr("Bisiesto") : ""); color: Theme.textPrimary; font.family: Theme.font; font.pixelSize: Theme.fontCaption; font.weight: Font.DemiBold }
                    }
                }
            }
        }
    }
}
