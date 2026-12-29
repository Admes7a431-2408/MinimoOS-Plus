// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import "../Common"
import "../Character"

// Panel "En segundo plano" (deslizar la isla de derecha a izquierda): las apps de la
// bandeja del sistema (Steam, Discord…), como los iconos ocultos de Windows 11.
// Clic = pedir Activate y, si la app lo ignora, enfocar su ventana o relanzarla (ver scripts/tray-open.py).
Item {
    id: root
    property bool open: false
    property real nowTick: Date.now()
    property bool clearArmed: false
    implicitHeight: Math.min(col.implicitHeight + Theme.space8, Theme.maxExpandedH)

    Timer { id: disarmClear; interval: 3000; onTriggered: root.clearArmed = false }

    onOpenChanged: {
        menuFor = null
        clearArmed = false
        disarmClear.stop()
        if (open) { nowTick = Date.now(); greetLater.restart() }
    }

    // Menú contextual (clic derecho): el de la propia app, dentro del panel. Uno a la vez.
    property var menuFor: null
    focus: menuFor !== null
    Keys.onEscapePressed: menuFor = null
    // Clic en cualquier otro lugar del panel cierra el menú.
    MouseArea { anchors.fill: parent; enabled: root.menuFor !== null; onClicked: root.menuFor = null }
    function quit(i) {
        Quickshell.execDetached([Qt.resolvedUrl("../scripts/tray-open.py").toString().replace("file://", ""), "--quit", i.id])
        menuFor = null
    }
    function trigger(e) {
        e.triggered()
        menuFor = null
        CharacterBus.islandCommand("close")
    }
    Timer { id: greetLater; interval: 280; onTriggered: chr.react("greet") }

    // Tocar SystemTray siempre registra el StatusNotifierWatcher, así las apps publican
    // su icono aunque el panel esté cerrado. La lista solo se enlaza con el panel abierto.
    readonly property var trayItems: SystemTray.items.values
    readonly property var items: open ? trayItems.filter(i => !!i) : []
    // Si la app del menú abierto desaparece (p. ej. tras "Salir"), olvidar el menú.
    onItemsChanged: if (menuFor && items.indexOf(menuFor) < 0) menuFor = null

    // Ids SNI crudos ("Grok Bot_status_icon_1", "chrome_status_icon_1", "steam-2") → nombre limpio.
    function cleanId(s) {
        return (s || "").replace(/_status_icon_\d+$/i, "").replace(/[-_ ]\d+$/, "").replace(/[_-]+/g, " ").trim()
    }
    function entryOf(i) {
        for (const k of [cleanId(i.id), i.id, i.title, i.tooltipTitle]) {
            if (!k) continue
            const e = DesktopEntries.heuristicLookup(k) || DesktopEntries.byId(k.toLowerCase().replace(/ /g, "-"))
            if (e) return e
        }
        return null
    }
    function nameOf(i) {
        const e = entryOf(i)
        if (e && e.name) return e.name
        const n = i.title || i.tooltipTitle || cleanId(i.id)
        return n.replace(/\b\w/g, c => c.toUpperCase())
    }
    function entryIcon(i) { const e = entryOf(i); return e ? Quickshell.iconPath(e.icon, true) : "" }
    function iconOf(i) { return i.icon ? i.icon : entryIcon(i) }
    // Pedir Activate (algunas apps lo atienden) y dejar que el script complete:
    // enfocar la ventana si apareció/existe, o relanzar la app si no hay ninguna.
    function activate(i) {
        if (!i.onlyMenu) i.activate()
        const e = entryOf(i)
        Quickshell.execDetached([Qt.resolvedUrl("../scripts/tray-open.py").toString().replace("file://", ""), i.id, e ? e.id : ""])
        CharacterBus.islandCommand("close")
    }

    component Title: Text {
        color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.fontCaption; font.weight: Font.DemiBold
        leftPadding: 4
    }

    Column {
        id: col
        x: Theme.padPanel - 4; y: Theme.padPanel - 4; width: parent.width - (Theme.padPanel - 4) * 2
        spacing: Theme.space2

        Item {
            width: parent.width; height: 76
            Character {
                id: chr
                size: 60
                anchors.centerIn: parent
                active: root.open && DisplayState.characterAnimated
                MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: m => chr.clicked((m.x - width / 2) / (width / 2)) }
            }
        }

        Title {
            visible: root.items.length > 0 || Notifs.history.length === 0
            text: I18n.tr("En segundo plano")
        }
        Rectangle {
            visible: root.items.length > 0 || Notifs.history.length === 0
            width: parent.width; radius: Theme.radiusPill - 2; color: Theme.surface
            height: (root.items.length === 0 ? empty.height : list.implicitHeight) + 8
            Behavior on height { NumberAnimation { duration: Theme.durFast + 100; easing.type: Easing.OutCubic } }
            clip: true
            Text {
                id: empty
                visible: root.items.length === 0
                y: 4; width: parent.width; height: 44
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: I18n.tr("No hay apps en segundo plano"); color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.fontBody
            }
            Column {
                id: list
                y: 4; width: parent.width
                Repeater {
                    model: root.items
                    delegate: Item {
                        id: row
                        required property var modelData
                        readonly property bool menuOpen: root.menuFor === modelData
                        width: list.width; height: 40 + menuBox.height
                        Rectangle {
                            x: 6; y: 2; width: parent.width - 12; height: Theme.controlH + 4; radius: Theme.radiusPill - 2
                            color: ma.containsMouse || row.menuOpen ? Theme.hover : "transparent"
                            Behavior on color { ColorAnimation { duration: Theme.durMicro } }
                        }
                        Image {
                            x: 16; y: 10; width: 20; height: 20
                            property bool failed: false
                            source: failed ? root.entryIcon(row.modelData) : root.iconOf(row.modelData)
                            onStatusChanged: if (status === Image.Error && !failed) failed = true
                            sourceSize: Qt.size(40, 40); asynchronous: true
                        }
                        Text {
                            x: 46; y: 0; height: 40; width: parent.width - 60; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
                            text: root.nameOf(row.modelData)
                            color: Theme.textPrimary; font.family: Theme.font; font.pixelSize: Theme.fontLabel
                        }
                        MouseArea {
                            id: ma
                            width: parent.width; height: 40
                            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: m => {
                                if (m.button === Qt.RightButton) root.menuFor = row.menuOpen ? null : row.modelData
                                else { root.menuFor = null; root.activate(row.modelData) }
                            }
                        }

                        // Menú de la app, desplegado bajo la fila.
                        Rectangle {
                            id: menuBox
                            x: 12; y: 40; width: parent.width - 24; radius: Theme.radiusChip
                            color: Theme.field
                            height: row.menuOpen ? menuCol.implicitHeight + 8 : 0
                            opacity: row.menuOpen ? 1 : 0
                            visible: height > 0
                            clip: true
                            Behavior on height { NumberAnimation { duration: Theme.durFast + 60; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: Theme.durFast } }
                            QsMenuOpener { id: opener; menu: row.menuOpen && row.modelData.hasMenu ? row.modelData.menu : null }
                            Column {
                                id: menuCol
                                y: 4; width: parent.width
                                Repeater {
                                    model: opener.children
                                    delegate: Column {
                                        id: top
                                        required property var modelData
                                        width: menuCol.width
                                        TrayMenuRow { id: topRow; entry: top.modelData; onToggle: expanded = !expanded; onActivated: root.trigger(top.modelData) }
                                        // Submenú en línea (un nivel), con sangría.
                                        Column {
                                            x: 12; width: parent.width - 12
                                            visible: topRow.expanded
                                            QsMenuOpener { id: sub; menu: topRow.expanded ? top.modelData : null }
                                            Repeater {
                                                model: sub.children
                                                delegate: TrayMenuRow { required property var modelData; entry: modelData; onActivated: root.trigger(modelData) }
                                            }
                                        }
                                    }
                                }
                                // Sin menú propio: cerrar la app con amabilidad (SIGTERM).
                                Item {
                                    visible: !row.modelData.hasMenu
                                    width: parent.width; height: visible ? 32 : 0
                                    Rectangle {
                                        x: 4; width: parent.width - 8; height: Theme.controlH - 4; radius: Theme.radiusChip - 2; anchors.verticalCenter: parent.verticalCenter
                                        color: qMa.containsMouse ? Theme.hover : "transparent"
                                    }
                                    Text {
                                        x: 16; anchors.verticalCenter: parent.verticalCenter
                                        text: I18n.tr("Cerrar"); color: Theme.textPrimary; font.family: Theme.font; font.pixelSize: Theme.fontLabel
                                    }
                                    MouseArea { id: qMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.quit(row.modelData) }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Notificaciones: fijadas (actualizaciones, caché, críticas) arriba y recientes debajo.
        Item { width: 1; height: 2 }
        Item {
            width: parent.width; height: 28
            Row {
                anchors.left: parent.left; anchors.leftMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Text {
                    text: I18n.tr("Notificaciones")
                    color: Theme.textSecondary
                    font.family: Theme.font; font.pixelSize: Theme.fontCaption; font.weight: Font.DemiBold
                }
                Text {
                    visible: Notifs.unreadCount > 0
                    text: "· " + Notifs.unreadCount
                    color: Theme.textPrimary
                    font.family: Theme.font; font.pixelSize: Theme.fontCaption; font.weight: Font.DemiBold
                }
            }
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                // Botón "No molestar" (luna).
                Rectangle {
                    width: 26; height: 26; radius: 13
                    color: Notifs.dnd ? Theme.fill : (dndMa.containsMouse ? Theme.hover : Theme.surface)
                    Behavior on color { ColorAnimation { duration: Theme.durFast } }
                    Icon {
                        anchors.centerIn: parent
                        name: "moon"; size: 13
                        tone: Notifs.dnd ? "white" : "gray"
                    }
                    MouseArea {
                        id: dndMa; anchors.fill: parent
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: Notifs.setDnd(!Notifs.dnd)
                    }
                }

                // Marcar todas como leídas.
                Rectangle {
                    visible: Notifs.unreadCount > 0
                    width: readLbl.implicitWidth + 18; height: 26; radius: 13
                    color: readMa.containsMouse ? Theme.hover : Theme.surface
                    Behavior on color { ColorAnimation { duration: Theme.durMicro } }
                    Text {
                        id: readLbl; anchors.centerIn: parent
                        text: I18n.tr("Leídas")
                        color: Theme.textPrimary
                        font.family: Theme.font; font.pixelSize: Theme.fontTiny; font.weight: Font.Medium
                    }
                    MouseArea {
                        id: readMa; anchors.fill: parent
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: Notifs.markAllRead()
                    }
                }

                // Limpiar historial (2 toques para confirmar).
                Rectangle {
                    visible: Notifs.history.length > 0
                    width: clrLbl.implicitWidth + 18; height: 26; radius: 13
                    color: root.clearArmed ? Theme.fill : (clrMa.containsMouse ? Theme.hover : Theme.surface)
                    Behavior on color { ColorAnimation { duration: Theme.durFast } }
                    Text {
                        id: clrLbl; anchors.centerIn: parent
                        text: root.clearArmed ? I18n.tr("Confirmar") : I18n.tr("Limpiar")
                        color: root.clearArmed ? Theme.onAccent : Theme.textPrimary
                        font.family: Theme.font; font.pixelSize: Theme.fontTiny
                        font.weight: root.clearArmed ? Font.DemiBold : Font.Medium
                    }
                    MouseArea {
                        id: clrMa; anchors.fill: parent
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!root.clearArmed) { root.clearArmed = true; disarmClear.restart() }
                            else { root.clearArmed = false; disarmClear.stop(); Notifs.clearHistory() }
                        }
                    }
                }
            }
        }

        Flickable {
            id: notifFlick
            width: parent.width
            height: Math.min(Math.max(notifCol.implicitHeight, 48), 320)
            contentHeight: notifCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height + 1

            Column {
                id: notifCol
                width: notifFlick.width
                spacing: 5

                Rectangle {
                    visible: Notifs.history.length === 0
                    width: notifCol.width; height: 48; radius: Theme.radiusPill - 2
                    color: Theme.surface
                    Text {
                        anchors.centerIn: parent
                        text: Notifs.dnd ? I18n.tr("No molestar activado") : I18n.tr("Sin notificaciones recientes")
                        color: Theme.textSecondary
                        font.family: Theme.font; font.pixelSize: Theme.fontBody
                    }
                }

                Repeater {
                    model: Notifs.history
                    delegate: Rectangle {
                        id: nCard
                        required property var modelData
                        readonly property bool isUnread: !!modelData.unread || !!modelData.pinned
                        width: notifCol.width
                        height: Math.max(54, textCol.implicitHeight + 18)
                        radius: 14
                        color: nMa.containsMouse ? Theme.hover : Theme.surface
                        border.width: modelData.pinned ? 1 : 0
                        border.color: Theme.track
                        Behavior on color { ColorAnimation { duration: Theme.durMicro } }

                        Rectangle {
                            id: nBadge
                            x: 10; y: 12
                            width: 30; height: 30; radius: 15
                            color: Theme.field
                            Image {
                                anchors.centerIn: parent
                                width: 18; height: 18; sourceSize: Qt.size(36, 36)
                                source: nCard.modelData.icon || ""
                                visible: status === Image.Ready
                                asynchronous: true; smooth: true
                            }
                            Icon {
                                anchors.centerIn: parent
                                name: nCard.modelData.pinned ? "pin" : "info"
                                size: 14; tone: "gray"
                                visible: !nCard.modelData.icon
                            }
                        }

                        // Punto sutil de no leída (o pin si es persistente).
                        Rectangle {
                            visible: nCard.modelData.unread && !nCard.modelData.pinned
                            x: 34; y: 11; width: 6; height: 6; radius: 3
                            color: Theme.fill
                        }

                        Column {
                            id: textCol
                            anchors.left: nBadge.right; anchors.leftMargin: 10
                            anchors.right: nActs.left; anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Row {
                                width: parent.width
                                spacing: 6
                                Icon {
                                    visible: !!nCard.modelData.pinned
                                    name: "pin"; size: 11; tone: "gray"
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: nCard.modelData.appName
                                    color: Theme.textSecondary
                                    font.family: Theme.font; font.pixelSize: Theme.fontTiny; font.weight: Font.Medium
                                    elide: Text.ElideRight
                                    width: Math.min(implicitWidth, parent.width - 70)
                                }
                                Text {
                                    text: "· " + Notifs.relativeTime(nCard.modelData.time, root.nowTick)
                                    color: Theme.textSecondary; opacity: 0.75
                                    font.family: Theme.font; font.pixelSize: Theme.fontTiny
                                }
                            }

                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: nCard.modelData.summary || nCard.modelData.body
                                color: Theme.textPrimary
                                font.family: Theme.font; font.pixelSize: Theme.fontLabel
                                font.weight: nCard.isUnread ? Font.DemiBold : Font.Normal
                            }

                            Text {
                                visible: nCard.modelData.body !== "" && nCard.modelData.summary !== ""
                                width: parent.width
                                maximumLineCount: 2; wrapMode: Text.WordWrap; elide: Text.ElideRight
                                text: nCard.modelData.body
                                color: Theme.textSecondary
                                font.family: Theme.font; font.pixelSize: Theme.fontTiny
                            }
                        }

                        MouseArea {
                            id: nMa
                            anchors.fill: parent
                            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: Notifs.openHistory(nCard.modelData)
                        }

                        Row {
                            id: nActs
                            anchors.right: parent.right; anchors.rightMargin: 8
                            anchors.top: parent.top; anchors.topMargin: 8
                            spacing: 4

                            Rectangle {
                                visible: nCard.isUnread && (nMa.containsMouse || chkMa.containsMouse || delMa.containsMouse)
                                width: 22; height: 22; radius: 11
                                color: chkMa.containsMouse ? Theme.fill : Theme.field
                                Behavior on color { ColorAnimation { duration: Theme.durMicro } }
                                Icon { anchors.centerIn: parent; name: "check"; size: 11; tone: chkMa.containsMouse ? "white" : "gray" }
                                MouseArea {
                                    id: chkMa; anchors.fill: parent
                                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: Notifs.markRead(nCard.modelData.id)
                                }
                            }

                            Rectangle {
                                visible: nMa.containsMouse || chkMa.containsMouse || delMa.containsMouse
                                width: 22; height: 22; radius: 11
                                color: delMa.containsMouse ? Theme.field : "transparent"
                                Behavior on color { ColorAnimation { duration: Theme.durMicro } }
                                Icon { anchors.centerIn: parent; name: "dismiss"; size: 11; tone: "gray" }
                                MouseArea {
                                    id: delMa; anchors.fill: parent
                                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: Notifs.removeHistory(nCard.modelData.id)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
