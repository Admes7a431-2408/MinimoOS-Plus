// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
import QtQuick
import "../Common"

// Celda de app del lanzador: mismo lenguaje que MenuButton de la isla (círculo de hover
// detrás del icono, etiqueta debajo que se oscurece al pasar, hundido al pulsar), pero con el
// icono a todo color de la app. Hover y selección por teclado se ven idénticos. No usa
// Theme.fill: ese estado significa "encendido" y aquí no aplica.
Item {
    id: cell
    property var entry: null
    property bool selected: false
    property bool favorite: false
    signal activated()
    signal menuRequested(real x, real y)

    readonly property bool lit: selected || mouse.containsMouse
    readonly property real contentY: (height - Theme.launcherCircle - Theme.space2 - Theme.launcherLabelH) / 2

    Rectangle {
        id: circle
        y: cell.contentY
        anchors.horizontalCenter: parent.horizontalCenter
        width: Theme.launcherCircle; height: Theme.launcherCircle; radius: width / 2
        color: cell.lit ? Theme.hover : Qt.rgba(Theme.hover.r, Theme.hover.g, Theme.hover.b, 0)
        scale: mouse.pressed && mouse.containsMouse ? Theme.launcherPressScale : 1
        Behavior on color { ColorAnimation { duration: Theme.durFast } }
        Behavior on scale { NumberAnimation { duration: Theme.durMicro; easing.type: Easing.OutQuad } }
        Image {
            id: img
            anchors.centerIn: parent
            width: Theme.launcherIcon; height: Theme.launcherIcon
            sourceSize: Qt.size(width * 2, height * 2)
            fillMode: Image.PreserveAspectFit
            smooth: true; mipmap: true; asynchronous: true
            // Si el tema no tiene el icono (o no carga), el genérico de Minimo.
            property bool failed: false
            readonly property url fallback: Qt.resolvedUrl("../assets/icons/" + (Theme.dark ? "graydark" : "gray") + "/apps.svg")
            source: failed ? fallback : Apps.iconFor(cell.entry)
            onStatusChanged: if (status === Image.Error) failed = true
        }
    }
    Icon {
        visible: cell.favorite
        anchors.left: circle.right; anchors.leftMargin: -Theme.space2
        y: cell.contentY
        name: "pin"; tone: "gray"; size: Theme.launcherFavMark
    }
    Text {
        anchors.top: circle.bottom; anchors.topMargin: Theme.space2
        anchors.horizontalCenter: parent.horizontalCenter
        width: cell.width - Theme.space2 * 2
        height: Theme.launcherLabelH
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        maximumLineCount: 1
        text: cell.entry ? cell.entry.name : ""
        color: cell.lit ? Theme.textPrimary : Theme.textSecondary
        Behavior on color { ColorAnimation { duration: Theme.durFast } }
        font.family: Theme.font; font.pixelSize: Theme.fontTiny
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => { if (m.button === Qt.RightButton) cell.menuRequested(m.x, m.y); else cell.activated() }
    }
}
