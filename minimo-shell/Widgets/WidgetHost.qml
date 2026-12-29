// SPDX-License-Identifier: MIT
// Copyright (c) 2026 byAdmes — MinimoOS+
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../Common"
import "cards"

// Host de widgets de escritorio en capa WlrLayer.Bottom (sobre el wallpaper y debajo
// de las ventanas normales). No reserva espacio ni roba foco de teclado.
Item {
    id: host

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            readonly property var clockCfg: WidgetsState.getWidget("clock")
            readonly property string clockZone: clockCfg ? clockCfg.zone : "top-left"
            readonly property bool isTargetScreen: {
                if (!clockCfg) return false
                if (clockCfg.monitor === "primary") {
                    return Quickshell.screens.length > 0 && win.modelData === Quickshell.screens[0]
                }
                return win.modelData.name === clockCfg.monitor
            }
            readonly property bool showClock: WidgetsState.isWidgetShown("clock") && isTargetScreen

            readonly property int safeTop: 68
            readonly property int safeSide: 24
            readonly property int safeBottom: 24

            visible: showClock
            color: "transparent"
            exclusiveZone: -1
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "minimo-widget-clock"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            anchors {
                top: clockZone === "top-left" || clockZone === "top-right"
                bottom: clockZone === "bottom-left" || clockZone === "bottom-right" || clockZone === "center-dock"
                left: clockZone === "top-left" || clockZone === "bottom-left"
                right: clockZone === "top-right" || clockZone === "bottom-right"
            }

            margins {
                top: safeTop
                left: safeSide
                right: safeSide
                bottom: safeBottom
            }

            implicitWidth: clockLoader.item ? clockLoader.item.implicitWidth : (clockCfg ? clockCfg.width : 252)
            implicitHeight: clockLoader.item ? clockLoader.item.implicitHeight : (clockCfg ? clockCfg.height : 112)

            Loader {
                id: clockLoader
                active: win.showClock
                anchors.fill: parent
                sourceComponent: ClockWidget {
                    active: win.showClock
                    options: win.clockCfg ? win.clockCfg.options : ({})
                }
            }
        }
    }
}
