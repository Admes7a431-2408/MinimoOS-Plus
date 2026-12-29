//@ pragma UseQApplication
// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
import QtQuick
import Quickshell
import "Island"
import "Wallpaper"
import "Launcher"
import "Settings"
import "Monitor"
import "Overview"
import "Widgets"
import "Common"

// Minimo OS shell root: fondo de pantalla e isla por monitor.
ShellRoot {
    Variants {
        model: Quickshell.screens
        delegate: Wallpaper {
            required property var modelData
            screen: modelData
        }
    }
    Variants {
        model: Quickshell.screens
        delegate: Island {
            required property var modelData
            screen: modelData
        }
    }
    Launcher {}
    // Ajustes se monta al primer open y se libera al cerrar (tras la animación).
    // `keep` sigue a item.visible (la ventana sigue visible durante la animación de cierre) sin
    // que `active` dependa de `item` (eso era un binding loop Loader → item → active).
    Loader {
        id: settingsLoader
        property bool keep: false
        active: SettingsState.open || SettingsState.pickers > 0 || keep
        sourceComponent: SettingsWindow {}
        onLoaded: keep = item.visible
        Connections {
            target: settingsLoader.item
            function onVisibleChanged() { settingsLoader.keep = settingsLoader.item.visible }
        }
    }
    Loader {
        id: monitorLoader
        property bool keep: false
        active: MonitorState.open || keep
        sourceComponent: MonitorWindow {}
        onLoaded: keep = item.visible
        Connections {
            target: monitorLoader.item
            function onVisibleChanged() { monitorLoader.keep = monitorLoader.item.visible }
        }
    }
    Overview {}
    WidgetHost {}
}
