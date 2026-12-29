// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
pragma ComponentBehavior: Bound
import QtQuick
import "../../Common"

// Subvista dedicada de Wi-Fi dentro del panel de estado.
// Muestra las redes cercanas con scroll propio sin estirar ni cortar el panel principal.
Item {
    id: root
    signal back()
    property bool active: false
    property string askFor: ""             // SSID que pide contraseña
    property string menuFor: ""            // SSID con menú contextual (clic derecho) abierto
    property string armedForget: ""        // Confirmación 2 pasos para "Olvidar red"
    implicitHeight: col.implicitHeight

    Timer { id: disarmForget; interval: 3000; onTriggered: root.armedForget = "" }

    onActiveChanged: {
        if (active && Network.wifiEnabled) Network.scan()
        if (!active) { askFor = ""; menuFor = ""; armedForget = ""; disarmForget.stop(); Network.error = ""; Network.failedAuthSsid = "" }
    }

    Connections {
        target: Network
        function onFailedAuthSsidChanged() {
            if (Network.failedAuthSsid !== "") root.askFor = Network.failedAuthSsid
        }
    }

    Column {
        id: col
        width: parent.width
        spacing: Theme.space3

        // Cabecera: botón atrás, título y switch maestro.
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
                text: "Wi-Fi"
                color: Theme.textPrimary
                font.family: Theme.font; font.pixelSize: Theme.fontHeading; font.weight: Font.DemiBold
            }
            MSwitch {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                checked: Network.wifiEnabled
                onToggled: v => Network.setEnabled(v)
            }
        }

        // Estado apagado.
        Rectangle {
            visible: !Network.wifiEnabled
            width: parent.width
            height: offCol.implicitHeight + 36
            radius: 18
            color: Theme.surface
            Column {
                id: offCol
                anchors.centerIn: parent
                width: parent.width - 32
                spacing: 10
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 44; height: 44; radius: 22
                    color: Theme.field
                    Icon { anchors.centerIn: parent; name: "wifi"; size: 22; tone: "gray" }
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: I18n.tr("Wi-Fi desactivado")
                    color: Theme.textPrimary
                    font.family: Theme.font; font.pixelSize: Theme.fontLabel; font.weight: Font.DemiBold
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: I18n.tr("Actívalo para ver y conectarte a las redes inalámbricas cercanas.")
                    color: Theme.textSecondary
                    font.family: Theme.font; font.pixelSize: Theme.fontCaption
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: onLbl.implicitWidth + 28; height: 32; radius: 16
                    color: onMouse.containsMouse ? Theme.fill : Theme.field
                    Behavior on color { ColorAnimation { duration: Theme.durFast } }
                    Text {
                        id: onLbl
                        anchors.centerIn: parent
                        text: I18n.tr("Activar Wi-Fi")
                        color: onMouse.containsMouse ? Theme.onAccent : Theme.textPrimary
                        font.family: Theme.font; font.pixelSize: Theme.fontCaption; font.weight: Font.DemiBold
                    }
                    MouseArea {
                        id: onMouse; anchors.fill: parent
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: Network.setEnabled(true)
                    }
                }
            }
        }

        // Barra de estado y botón de actualización (solo cuando está encendido).
        Item {
            visible: Network.wifiEnabled
            width: parent.width; height: 28
            Text {
                anchors.left: parent.left; anchors.leftMargin: 6
                anchors.right: scanBtn.left; anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: Network.connecting ? I18n.tr("Conectando a %1…", Network.connecting)
                    : Network.networks.length === 0 ? I18n.tr("Buscando redes…")
                    : I18n.tr("Redes disponibles")
                color: Theme.textSecondary
                font.family: Theme.font; font.pixelSize: Theme.fontCaption
            }
            Rectangle {
                id: scanBtn
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: scanRow.implicitWidth + 20; height: 26; radius: 13
                color: scanMouse.containsMouse ? Theme.hover : Theme.surface
                Behavior on color { ColorAnimation { duration: Theme.durMicro } }
                Row {
                    id: scanRow
                    anchors.centerIn: parent
                    spacing: 6
                    Icon {
                        name: "restart"; size: 12; tone: "gray"
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: I18n.tr("Buscar")
                        color: Theme.textPrimary
                        font.family: Theme.font; font.pixelSize: Theme.fontTiny; font.weight: Font.Medium
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                MouseArea {
                    id: scanMouse; anchors.fill: parent
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: Network.scan()
                }
            }
        }

        // Mensaje de error de conexión (si existe).
        Text {
            visible: Network.wifiEnabled && Network.error !== ""
            width: parent.width
            leftPadding: 6; rightPadding: 6
            wrapMode: Text.WordWrap
            text: Network.error
            color: Theme.danger
            font.family: Theme.font; font.pixelSize: Theme.fontTiny
        }

        // Lista desplazable de redes.
        Flickable {
            id: flick
            visible: Network.wifiEnabled
            width: parent.width
            height: Math.min(Math.max(listCol.implicitHeight, 64), 380)
            contentHeight: listCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height + 1

            Column {
                id: listCol
                width: flick.width
                spacing: 4

                Text {
                    visible: Network.networks.length === 0
                    width: listCol.width; height: 64
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: I18n.tr("Buscando redes cercanas…")
                    color: Theme.textSecondary
                    font.family: Theme.font; font.pixelSize: Theme.fontCaption
                }

                Repeater {
                    model: Network.networks.slice(0, 16)
                    delegate: Column {
                        id: net
                        required property var modelData
                        width: listCol.width
                        spacing: 4

                        Rectangle {
                            width: parent.width; height: 44; radius: 14
                            color: nm.containsMouse ? Theme.hover : Theme.surface
                            Behavior on color { ColorAnimation { duration: Theme.durMicro } }

                            Text {
                                x: 14; anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 104; elide: Text.ElideRight
                                text: net.modelData.ssid
                                color: Theme.textPrimary
                                font.family: Theme.font; font.pixelSize: Theme.fontLabel
                                font.weight: net.modelData.active ? Font.DemiBold : Font.Normal
                            }

                            Row {
                                anchors.right: parent.right; anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 8
                                Icon { name: "check"; size: 14; visible: net.modelData.active; anchors.verticalCenter: parent.verticalCenter }
                                Icon { name: "lock"; size: 13; tone: "gray"; visible: net.modelData.secure; anchors.verticalCenter: parent.verticalCenter }
                                SignalBars { signal: net.modelData.signal; anchors.verticalCenter: parent.verticalCenter }
                            }

                            MouseArea {
                                id: nm
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: m => {
                                    const n = net.modelData
                                    if (m.button === Qt.RightButton) {
                                        root.armedForget = ""
                                        disarmForget.stop()
                                        root.menuFor = root.menuFor === n.ssid ? "" : n.ssid
                                        return
                                    }
                                    root.menuFor = ""
                                    root.armedForget = ""
                                    if (n.active) { Network.disconnect(); return }
                                    if (n.secure && !n.known) {
                                        root.askFor = root.askFor === n.ssid ? "" : n.ssid
                                        pass.text = ""
                                        Qt.callLater(() => pass.forceActiveFocus())
                                    } else {
                                        root.askFor = ""
                                        Network.connect(n.ssid, "")
                                    }
                                }
                            }
                        }

                        // Menú contextual (clic derecho): desplegado bajo la fila, estilo AppsPanel.
                        Rectangle {
                            visible: root.menuFor === net.modelData.ssid
                            width: parent.width
                            height: visible ? ctxCol.implicitHeight + 10 : 0
                            radius: 14
                            color: Theme.field
                            clip: true
                            Column {
                                id: ctxCol
                                x: 5; y: 5; width: parent.width - 10
                                spacing: 2

                                // Conectar / Desconectar
                                Rectangle {
                                    width: parent.width; height: 34; radius: 10
                                    color: cConnMa.containsMouse ? Theme.hover : "transparent"
                                    Text {
                                        x: 12; anchors.verticalCenter: parent.verticalCenter
                                        text: net.modelData.active ? I18n.tr("Desconectar") : I18n.tr("Conectar")
                                        color: Theme.textPrimary
                                        font.family: Theme.font; font.pixelSize: Theme.fontCaption; font.weight: Font.Medium
                                    }
                                    MouseArea {
                                        id: cConnMa; anchors.fill: parent
                                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const n = net.modelData
                                            root.menuFor = ""
                                            if (n.active) Network.disconnect()
                                            else if (n.secure && !n.known) {
                                                root.askFor = n.ssid; pass.text = ""
                                                Qt.callLater(() => pass.forceActiveFocus())
                                            } else Network.connect(n.ssid, "")
                                        }
                                    }
                                }

                                // Cambiar / ingresar contraseña (solo redes protegidas)
                                Rectangle {
                                    visible: net.modelData.secure
                                    width: parent.width; height: 34; radius: 10
                                    color: cPassMa.containsMouse ? Theme.hover : "transparent"
                                    Text {
                                        x: 12; anchors.verticalCenter: parent.verticalCenter
                                        text: net.modelData.known ? I18n.tr("Cambiar contraseña") : I18n.tr("Introducir contraseña")
                                        color: Theme.textPrimary
                                        font.family: Theme.font; font.pixelSize: Theme.fontCaption; font.weight: Font.Medium
                                    }
                                    MouseArea {
                                        id: cPassMa; anchors.fill: parent
                                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.menuFor = ""
                                            root.askFor = net.modelData.ssid
                                            pass.text = ""
                                            Qt.callLater(() => pass.forceActiveFocus())
                                        }
                                    }
                                }

                                // Olvidar red (solo redes guardadas, confirmación en 2 clics)
                                Rectangle {
                                    visible: net.modelData.known || net.modelData.active
                                    width: parent.width; height: 34; radius: 10
                                    color: root.armedForget === net.modelData.ssid ? Theme.danger : (cFgtMa.containsMouse ? Theme.hover : "transparent")
                                    Behavior on color { ColorAnimation { duration: Theme.durMicro } }
                                    Text {
                                        x: 12; anchors.verticalCenter: parent.verticalCenter
                                        text: root.armedForget === net.modelData.ssid ? I18n.tr("Confirmar: olvidar red") : I18n.tr("Olvidar red")
                                        color: root.armedForget === net.modelData.ssid ? Theme.onAccent : Theme.danger
                                        font.family: Theme.font; font.pixelSize: Theme.fontCaption; font.weight: Font.DemiBold
                                    }
                                    MouseArea {
                                        id: cFgtMa; anchors.fill: parent
                                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const s = net.modelData.ssid
                                            if (root.armedForget !== s) {
                                                root.armedForget = s
                                                disarmForget.restart()
                                            } else {
                                                root.armedForget = ""
                                                disarmForget.stop()
                                                root.menuFor = ""
                                                root.askFor = ""
                                                Network.forget(s)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Contraseña (solo para la red elegida).
                        Rectangle {
                            visible: root.askFor === net.modelData.ssid
                            width: parent.width; height: visible ? 40 : 0; radius: 20
                            color: Theme.field
                            border.width: 1; border.color: Theme.track
                            TextInput {
                                id: pass
                                onTextChanged: if (activeFocus) CharacterBus.typed()
                                onActiveFocusChanged: if (!activeFocus) CharacterBus.typingStopped()
                                anchors.left: parent.left; anchors.leftMargin: 14
                                anchors.right: go.left; anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                echoMode: TextInput.Password
                                color: Theme.textPrimary; font.family: Theme.font; font.pixelSize: Theme.fontLabel
                                clip: true
                                cursorDelegate: Rectangle { width: 2; radius: 1; color: Theme.textPrimary; visible: pass.activeFocus }
                                Text { visible: !pass.text; text: I18n.tr("Contraseña"); color: Theme.textSecondary; font: pass.font }
                                onAccepted: go.submit()
                            }
                            Rectangle {
                                id: go
                                function submit() {
                                    if (pass.text.length > 0) {
                                        Network.connect(net.modelData.ssid, pass.text)
                                        pass.text = ""
                                        root.askFor = ""
                                    }
                                }
                                anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter
                                width: 76; height: 32; radius: 16
                                color: pass.text.length > 0 ? Theme.fill : Theme.track
                                Text {
                                    anchors.centerIn: parent
                                    text: I18n.tr("Unirse")
                                    color: pass.text.length > 0 ? Theme.onAccent : Theme.textSecondary
                                    font.family: Theme.font; font.pixelSize: Theme.fontCaption; font.weight: Font.DemiBold
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: go.submit() }
                            }
                        }
                    }
                }
            }
        }
    }
}
