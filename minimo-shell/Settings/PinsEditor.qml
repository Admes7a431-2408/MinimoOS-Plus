// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "../Common"

// Menú de la isla: qué controles y botones aparecen fijados, más accesos propios
// (nombre + comando + icono opcional). Los botones ocupan filas de 4 y hay como máximo 3 filas.
Column {
    id: root
    spacing: Theme.space2
    signal pickerOpened()

    readonly property var customs: DisplayState.customItems
    readonly property int used: QuickItems.pinnedButtons.length
    property string pendingIcon: ""
    property string targetCustomId: ""

    function pickIcon(customId) {
        if (iconPicker.running) return
        root.targetCustomId = customId || ""
        SettingsState.pickers++
        root.pickerOpened()
        iconPicker.running = true
    }

    function add() {
        if (QuickItems.addCustom(nameIn.text, cmdIn.text, root.pendingIcon)) {
            nameIn.text = ""; cmdIn.text = ""; root.pendingIcon = ""
            nameIn.focus = false; cmdIn.focus = false
        }
    }

    Process {
        id: iconPicker
        command: ["zenity", "--file-selection", "--title=" + I18n.tr("Elegir icono"),
                  "--filename=" + Quickshell.env("HOME") + (I18n.lang === "en" ? "/Downloads/" : "/Descargas/"),
                  "--file-filter=" + I18n.tr("Imágenes") + " | *.png *.svg *.jpg *.jpeg *.webp *.ico *.PNG *.SVG *.JPG *.JPEG *.WEBP *.ICO"]
        stdout: SplitParser {
            onRead: line => {
                const p = line.trim()
                if (p === "") return
                if (root.targetCustomId !== "") QuickItems.setCustomIcon(root.targetCustomId, p)
                else root.pendingIcon = p
            }
        }
        onExited: root.targetCustomId = ""
        onRunningChanged: if (!running) {
            SettingsState.show()
            SettingsState.pickers = Math.max(0, SettingsState.pickers - 1)
        }
    }

    Item {
        width: parent.width; height: title.implicitHeight
        SectionTitle { id: title; text: I18n.tr("Menú de la isla") }
        Text {
            anchors.right: parent.right; anchors.baseline: title.baseline
            text: I18n.tr("%1 de %2 botones", root.used, QuickItems.maxButtons) + (QuickItems.full ? I18n.tr(" · completo") : "")
            color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.fontCaption
        }
    }

    Rectangle {
        width: parent.width; height: list.implicitHeight; radius: Theme.radiusSection; color: Theme.surface
        Column {
            id: list
            width: parent.width
            // Una sola lista en el orden del menú: catálogo y accesos propios mezclados.
            Repeater {
                model: QuickItems.order
                delegate: PinRow {
                    id: pr
                    required property string modelData
                    required property int index
                    readonly property var it: QuickItems.item(modelData)
                    readonly property bool isCustom: QuickItems.custom(modelData) !== null
                    width: list.width
                    icon: isCustom ? "" : (it?.icon ?? "")
                    iconSource: isCustom && it?.iconPath ? ("file://" + it.iconPath) : ""
                    text: it?.label ?? ""
                    detail: isCustom ? it.cmd : (it?.slider ? I18n.tr("Control deslizante") : "")
                    removable: isCustom
                    pinned: QuickItems.pinned(modelData)
                    canPin: QuickItems.canPin(modelData)
                    canUp: index > 0
                    canDown: index < QuickItems.order.length - 1
                    last: index === QuickItems.order.length - 1
                    onToggled: v => QuickItems.setPinned(modelData, v)
                    onMoveRequested: d => QuickItems.move(modelData, d)
                    onRemoveRequested: QuickItems.removeCustom(modelData)
                    onIconClicked: root.pickIcon(modelData)
                }
            }
        }
    }

    // Nuevo acceso propio.
    Row {
        width: parent.width
        spacing: Theme.space2
        topPadding: 4
        Rectangle {
            id: iconBtn
            width: 36; height: 36; radius: 18
            color: iconMouse.containsMouse ? Theme.hover : Theme.field
            Behavior on color { ColorAnimation { duration: Theme.durFast } }
            Image {
                id: pendingPreview
                anchors.centerIn: parent
                visible: root.pendingIcon !== "" && status === Image.Ready
                source: root.pendingIcon !== "" ? ("file://" + root.pendingIcon) : ""
                width: 20; height: 20
                sourceSize: Qt.size(40, 40)
                fillMode: Image.PreserveAspectFit
                smooth: true; mipmap: true
            }
            Icon {
                anchors.centerIn: parent
                visible: !pendingPreview.visible
                name: "folder"; size: 16; tone: "gray"
            }
            MouseArea {
                id: iconMouse
                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) root.pendingIcon = ""
                    else root.pickIcon("")
                }
            }
        }
        Rectangle {
            id: nameBox
            width: Math.round(Math.min(188, (root.width - iconBtn.width - addBtn.width - Theme.space2 * 3) * 0.36)); height: 36; radius: 18; color: Theme.field
            TextInput {
                id: nameIn
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.textPrimary; font.family: Theme.font; font.pixelSize: Theme.fontLabel
                clip: true; selectByMouse: true; maximumLength: 24
                KeyNavigation.tab: cmdIn
                onAccepted: cmdIn.forceActiveFocus()
            }
            Text { anchors.fill: nameIn; verticalAlignment: Text.AlignVCenter; visible: !nameIn.text; text: I18n.tr("Nombre"); color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.fontLabel }
        }
        Rectangle {
            width: parent.width - iconBtn.width - nameBox.width - addBtn.width - Theme.space2 * 3; height: 36; radius: 18; color: Theme.field
            TextInput {
                id: cmdIn
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.textPrimary; font.family: Theme.font; font.pixelSize: Theme.fontLabel
                clip: true; selectByMouse: true
                onAccepted: root.add()
            }
            Text { anchors.fill: cmdIn; verticalAlignment: Text.AlignVCenter; visible: !cmdIn.text; text: I18n.tr("Comando (p. ej. firefox)"); color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.fontLabel }
        }
        PillButton {
            id: addBtn
            icon: "plus"; text: I18n.tr("Agregar"); primary: nameIn.text.trim() !== "" && cmdIn.text.trim() !== ""
            onClicked: root.add()
        }
    }
    Text {
        width: parent.width
        wrapMode: Text.WordWrap
        topPadding: 2
        text: QuickItems.full ? I18n.tr("Con 3 filas llenas, desactivá un botón para fijar otro.") : I18n.tr("Los accesos propios ejecutan el comando con sh y se fijan al agregarlos.")
        color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.fontCaption
    }
}
