// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import "../Common"

// Selector de fondos animados del Workshop de Wallpaper Engine: diálogo flotante sobre Ajustes
// (velo + tarjeta centrada, como la confirmación de pantalla) con una cuadrícula de miniaturas.
// La lista la llena LiveWallpaperCard en SettingsState.workshop ([{ title, path, preview }]).
// Clic en una miniatura la aplica y cierra; clic afuera o Escape (lo maneja SettingsWindow) cierra.
Rectangle {
    id: root
    color: Theme.scrim
    visible: SettingsState.workshopOpen
    MouseArea { anchors.fill: parent; onClicked: SettingsState.workshopOpen = false }

    Rectangle {
        id: dlg
        anchors.centerIn: parent
        width: Math.min(800, root.width - Theme.space8)
        height: Math.min(560, root.height - Theme.space8)
        radius: Theme.radiusCard
        color: Theme.cardSolid
        MouseArea { anchors.fill: parent }   // no cerrar al hacer clic dentro

        Text {
            id: title
            x: Theme.space6; y: Theme.space5
            text: I18n.tr("Fondos del Workshop")
            color: Theme.textPrimary; font.family: Theme.font; font.pixelSize: Theme.fontHeading; font.weight: Font.DemiBold
        }
        Text {
            anchors.left: title.left; anchors.right: doneBtn.left; anchors.rightMargin: Theme.space4
            anchors.top: title.bottom; anchors.topMargin: 2
            elide: Text.ElideRight
            text: I18n.tr("Videos y escenas de Wallpaper Engine que ya tienes en Steam")
                + (SettingsState.workshopSkipped > 0
                    ? " · " + (SettingsState.workshopSkipped === 1
                        ? I18n.tr("1 fondo no compatible omitido")
                        : I18n.tr("%1 fondos no compatibles omitidos", SettingsState.workshopSkipped))
                    : "")
            color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.fontCaption
        }
        PillButton {
            id: doneBtn
            anchors.right: parent.right; anchors.rightMargin: Theme.space6
            y: Theme.space5
            text: I18n.tr("Listo"); outlined: true
            onClicked: SettingsState.workshopOpen = false
        }

        GridView {
            id: grid
            anchors.fill: parent
            anchors.topMargin: 80
            anchors.leftMargin: Theme.space6 - 6; anchors.rightMargin: Theme.space6 - 6
            anchors.bottomMargin: Theme.space4
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            readonly property int columns: width >= 700 ? 3 : 2
            cellWidth: Math.floor(width / columns)
            cellHeight: Math.round(cellWidth * 9 / 16) + 8
            model: root.visible ? SettingsState.workshop.filter(w => LiveWallpaper.playable(w)) : []
            delegate: Item {
                id: tile
                required property var modelData
                readonly property bool current: modelData.path === DisplayState.liveWallpaper
                width: grid.cellWidth; height: grid.cellHeight

                Item {
                    id: card
                    anchors.fill: parent; anchors.margins: 6
                    Image {
                        id: thumb
                        anchors.fill: parent
                        visible: false
                        source: tile.modelData.preview !== "" ? "file://" + tile.modelData.preview : ""
                        sourceSize: Qt.size(480, 270)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                    }
                    Item {
                        id: mask
                        anchors.fill: parent; visible: false
                        layer.enabled: true; layer.smooth: true
                        Rectangle { anchors.fill: parent; radius: 14; antialiasing: true }
                    }
                    Rectangle { anchors.fill: parent; radius: 14; color: Theme.field }
                    MultiEffect {
                        anchors.fill: parent; source: thumb
                        maskEnabled: true; maskSource: mask
                        maskThresholdMin: 0.5; maskSpreadAtMin: 1.0
                    }
                    // Título sobre un degradado, para que se lea con cualquier miniatura.
                    Rectangle {
                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                        height: 44; radius: 14
                        gradient: Gradient {
                            GradientStop { position: 0; color: "transparent" }
                            GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.72) }
                        }
                        Text {
                            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                            anchors.leftMargin: 12; anchors.rightMargin: 12; anchors.bottomMargin: 8
                            text: tile.modelData.title
                            elide: Text.ElideRight
                            color: "white"; font.family: Theme.font; font.pixelSize: Theme.fontCaption; font.weight: Font.DemiBold
                        }
                    }
                    Rectangle {
                        anchors.fill: parent; radius: 14
                        color: "transparent"; antialiasing: true
                        border.width: tile.current ? 2.5 : (hover.hovered ? 1.5 : 0)
                        border.color: tile.current ? Theme.textPrimary : Theme.track
                    }
                    // Etiqueta de los scenes (los videos no llevan: son lo habitual).
                    Rectangle {
                        visible: tile.modelData.kind === "scene"
                        anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 8
                        height: 22; width: badge.implicitWidth + 16; radius: 11
                        color: Qt.rgba(0, 0, 0, 0.55)
                        Text { id: badge; anchors.centerIn: parent; text: I18n.tr("Escena"); color: "white"; font.family: Theme.font; font.pixelSize: Theme.fontTiny; font.weight: Font.DemiBold }
                    }
                    HoverHandler { id: hover }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: { DisplayState.setLiveWallpaper(tile.modelData.path); SettingsState.workshopOpen = false }
                    }
                }
            }
        }
    }
}
