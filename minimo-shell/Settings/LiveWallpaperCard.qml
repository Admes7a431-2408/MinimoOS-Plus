// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
import QtQuick
import Quickshell
import Quickshell.Io
import "../Common"

// Fondo animado: video o GIF en bucle con mpvpaper (opcional). Se elige con el selector
// de archivos o, si hay Wallpaper Engine en Steam, desde sus videos del Workshop (solo se leen,
// no se copian); mientras está activo reemplaza al fondo estático (que vuelve al quitarlo).
Rectangle {
    id: root
    signal pickerOpened()
    readonly property string file: DisplayState.liveWallpaper
    readonly property bool canShuffle: SettingsState.workshop.filter(w => LiveWallpaper.playable(w)).length > 1
    readonly property bool hasScenes: SettingsState.workshop.some(w => w.kind === "scene")
    readonly property string workshopScript: Qt.resolvedUrl("../scripts/workshop-videos.py").toString().replace("file://", "")
    // Nombre legible: el título del Workshop si es uno de ellos; si no, el nombre del archivo.
    readonly property string fileName: {
        const w = SettingsState.workshop.find(x => x.path === file)
        return w ? w.title : file.substring(file.lastIndexOf("/") + 1)
    }
    height: col.implicitHeight
    radius: Theme.radiusSection
    color: Theme.surface

    Process {
        id: picker
        command: ["zenity", "--file-selection", "--title=" + I18n.tr("Elegir fondo animado"),
                  "--filename=" + Quickshell.env("HOME") + "/Vídeos/",
                  "--file-filter=" + I18n.tr("Videos y GIF") + " | *.mp4 *.webm *.mkv *.mov *.gif *.MP4 *.WEBM *.GIF"]
        stdout: SplitParser { onRead: line => { const p = line.trim(); if (p !== "" && LiveWallpaper.isAnimated(p)) DisplayState.setLiveWallpaper(p) } }
        onRunningChanged: if (!running) SettingsState.pickers = Math.max(0, SettingsState.pickers - 1)
    }

    // Videos y escenas del Workshop de Wallpaper Engine que el usuario ya tiene (los muestra WorkshopPicker).
    Process {
        id: wsScan
        property var found: []
        property int skipped: 0
        running: true
        command: ["python3", "-I", root.workshopScript, "--stats"]
        onStarted: { found = []; skipped = 0 }
        stdout: SplitParser {
            onRead: line => {
                const f = line.split("\t")
                if (f[0] === "#skipped" && f.length >= 2) { wsScan.skipped = parseInt(f[1], 10) || 0; return }
                if (f.length >= 4 && f[1] !== "") wsScan.found.push({ title: f[0], path: f[1], preview: f[2], kind: f[3] })
            }
        }
        onExited: { SettingsState.workshop = found; SettingsState.workshopSkipped = skipped }
    }

    Column {
        id: col
        width: parent.width
        Item {
            width: parent.width; height: 64
            Column {
                anchors.left: parent.left; anchors.leftMargin: Theme.padSection
                anchors.right: buttons.left; anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Text { text: I18n.tr("Fondo animado"); color: Theme.textPrimary; font.family: Theme.font; font.pixelSize: Theme.fontBody }
                Text {
                    width: parent.width; elide: Text.ElideMiddle
                    text: !LiveWallpaper.anyAvailable ? I18n.tr("Necesita mpvpaper (AUR): yay -S mpvpaper")
                        : root.file !== "" ? root.fileName + (LiveWallpaper.paused ? I18n.tr(" · en pausa") : "")
                        : I18n.tr("Un video o GIF en bucle, sin sonido.")
                    color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.fontCaption
                }
            }
            Row {
                id: buttons
                anchors.right: parent.right; anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.space2
                PillButton {
                    visible: root.file !== ""
                    text: I18n.tr("Quitar"); outlined: true
                    border.color: Theme.dot
                    onClicked: { DisplayState.setLiveWallpaper(""); DisplayState.setLiveShuffle(0) }
                }
                PillButton {
                    visible: SettingsState.workshop.length > 0
                    text: I18n.tr("Workshop…"); outlined: true
                    opacity: LiveWallpaper.anyAvailable ? 1 : 0.4
                    enabled: LiveWallpaper.anyAvailable
                    onClicked: SettingsState.workshopOpen = true
                }
                PillButton {
                    text: root.file !== "" ? I18n.tr("Cambiar…") : I18n.tr("Elegir…")
                    opacity: LiveWallpaper.available ? 1 : 0.4
                    enabled: LiveWallpaper.available
                    onClicked: if (!picker.running) { SettingsState.pickers++; root.pickerOpened(); picker.running = true }
                }
            }
        }
        Rectangle { visible: root.file !== ""; x: Theme.padSection; width: parent.width - Theme.padSection * 2; height: 1; color: Theme.track }
        SwitchRow {
            visible: root.file !== ""
            width: parent.width
            text: I18n.tr("Pausar con ventanas abiertas")
            detail: I18n.tr("Ahorra GPU y batería: se mueve solo con el escritorio libre. Siempre se pausa en inactividad.")
            checked: DisplayState.livePauseCovered
            onToggled: v => DisplayState.setLivePauseCovered(v)
        }
        Item {
            visible: root.file !== ""
            width: parent.width; height: 52
            Text {
                id: fitLbl
                anchors.left: parent.left; anchors.leftMargin: Theme.padSection; anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("Ajuste de pantalla"); color: Theme.textSecondary
                font.family: Theme.font; font.pixelSize: Theme.fontCaption
            }
            Row {
                anchors.left: fitLbl.right; anchors.leftMargin: Theme.space3; anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.space2
                Repeater {
                    model: [{ id: "fill", l: I18n.tr("Llenar") }, { id: "fit", l: I18n.tr("Ajustar") }, { id: "stretch", l: I18n.tr("Estirar") }]
                    delegate: PillButton {
                        required property var modelData
                        text: modelData.l
                        primary: DisplayState.liveFit === modelData.id
                        outlined: DisplayState.liveFit !== modelData.id
                        onClicked: DisplayState.setLiveFit(modelData.id)
                    }
                }
            }
        }
        SwitchRow {
            visible: root.file !== "" && LiveWallpaper.sceneAvailable && (LiveWallpaper.isScene(root.file) || root.hasScenes)
            width: parent.width
            text: I18n.tr("Ocultar widgets de escenas")
            detail: I18n.tr("Apaga relojes, fechas y reproductores de las escenas que suelen fallar en Linux.")
            checked: DisplayState.liveHideWidgets
            onToggled: v => DisplayState.setLiveHideWidgets(v)
        }
        Rectangle { visible: root.canShuffle; x: Theme.padSection; width: parent.width - Theme.padSection * 2; height: 1; color: Theme.track }
        SwitchRow {
            visible: root.canShuffle
            width: parent.width
            text: I18n.tr("Aleatorio del Workshop")
            detail: I18n.tr("Cambia solo de fondo cada cierto tiempo, entre los videos y escenas que ya tienes en el Workshop.")
            checked: DisplayState.liveShuffle > 0
            onToggled: v => {
                DisplayState.setLiveShuffle(v ? 15 : 0)
                if (v) LiveWallpaper.shuffleNow()
            }
        }
        Item {
            visible: root.canShuffle && DisplayState.liveShuffle > 0
            width: parent.width; height: 52
            Text {
                id: everyLbl
                anchors.left: parent.left; anchors.leftMargin: Theme.padSection; anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("Cambiar cada"); color: Theme.textSecondary
                font.family: Theme.font; font.pixelSize: Theme.fontCaption
            }
            Row {
                anchors.left: everyLbl.right; anchors.leftMargin: Theme.space3; anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.space2
                Repeater {
                    model: [{ m: 5, l: "5 min" }, { m: 15, l: "15 min" }, { m: 30, l: "30 min" }, { m: 60, l: "1 h" }]
                    delegate: PillButton {
                        required property var modelData
                        text: modelData.l
                        primary: DisplayState.liveShuffle === modelData.m
                        outlined: DisplayState.liveShuffle !== modelData.m
                        onClicked: DisplayState.setLiveShuffle(modelData.m)
                    }
                }
            }
        }
    }
}
