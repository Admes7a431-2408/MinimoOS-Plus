// SPDX-License-Identifier: MIT
// Copyright (c) 2026 byAdmes — MinimoOS+
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../Common"
import "../Common/widgets.js" as WidgetsLib
import "cards"

// Host de widgets adaptativos con dos modos:
// - Normal (!WidgetsState.editMode): una PanelWindow liviana por widget visible en WlrLayer.Bottom.
// - Edición (WidgetsState.editMode): overlay por monitor en WlrLayer.Overlay con rejilla discreta,
//   arrastre con snap, redimensionado por bordes/esquina, detección de solapamientos y barra flotante.
Item {
    id: host

    // Lista de widgets implementados (clock, calendar).
    readonly property var implementedIds: {
        const list = []
        const cat = WidgetsState.catalog
        for (let i = 0; i < cat.length; i++) {
            if (cat[i].status === "implemented") list.push(cat[i].id)
        }
        return list
    }

    function activeWidgetsFor(screenName) {
        // Leer revision para reactividad inmediata al editar/mover/redimensionar.
        const _rev = WidgetsState.revision
        if (!WidgetsState.globalEnabled) return []
        const map = WidgetsState.getWidgetsForMonitor(screenName)
        const out = []
        const ids = host.implementedIds
        for (let i = 0; i < ids.length; i++) {
            const id = ids[i]
            const w = map ? map[id] : null
            if (w && w.enabled && w.visible) out.push(id)
        }
        return out
    }

    function availableToAdd(screenName) {
        const _rev = WidgetsState.revision
        const map = WidgetsState.getWidgetsForMonitor(screenName)
        const out = []
        const cat = WidgetsState.catalog
        for (let i = 0; i < cat.length; i++) {
            const entry = cat[i]
            if (entry.status !== "implemented") continue
            const w = map ? map[entry.id] : null
            if (!w || !w.enabled || !w.visible) out.push(entry)
        }
        return out
    }

    // -------------------------------------------------------------------------
    // MODO NORMAL: una PanelWindow independiente por widget visible y monitor.
    // Cero rejilla, cero bordes, cero asas, cero sobrecarga cuando no se edita.
    // -------------------------------------------------------------------------
    Variants {
        model: WidgetsState.editMode ? [] : Quickshell.screens

        delegate: Item {
            id: screenGroup
            required property var modelData
            readonly property var scr: modelData
            readonly property string scrName: scr ? scr.name : "primary"
            readonly property var metrics: WidgetsState.gridMetrics(scr ? scr.width : 1920, scr ? scr.height : 1080)

            Repeater {
                model: host.activeWidgetsFor(screenGroup.scrName)

                delegate: PanelWindow {
                    id: win
                    required property string modelData
                    readonly property string widgetId: modelData
                    readonly property var wCfg: {
                        const _rev = WidgetsState.revision
                        return WidgetsState.getWidget(win.widgetId, screenGroup.scrName)
                    }
                    readonly property var placed: WidgetsLib.clampPlacement(
                        win.wCfg ? win.wCfg : { id: win.widgetId, col: 0, row: 0, cols: 2, rows: 1 },
                        screenGroup.metrics
                    )
                    readonly property var pos: WidgetsLib.cellToPixels(win.placed.col, win.placed.row, screenGroup.metrics)
                    readonly property var sz: WidgetsLib.spanToPixels(win.placed.cols, win.placed.rows)
                    readonly property bool showCard: {
                        const _rev = WidgetsState.revision
                        return !WidgetsState.editMode && WidgetsState.isWidgetShown(win.widgetId, screenGroup.scrName)
                    }

                    screen: screenGroup.scr
                    visible: win.showCard
                    color: "transparent"
                    exclusiveZone: -1
                    WlrLayershell.layer: WlrLayer.Bottom
                    WlrLayershell.exclusionMode: ExclusionMode.Ignore
                    WlrLayershell.namespace: "minimo-widget-" + win.widgetId
                    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                    anchors {
                        top: true
                        left: true
                    }
                    margins {
                        top: win.pos.y
                        left: win.pos.x
                    }

                    implicitWidth: win.sz.width
                    implicitHeight: win.sz.height

                    Loader {
                        id: cardLoader
                        anchors.fill: parent
                        active: win.showCard
                        sourceComponent: win.widgetId === "calendar" ? normalCalendarComp : normalClockComp
                    }

                    Component {
                        id: normalClockComp
                        ClockWidget {
                            active: win.showCard
                            editing: false
                            spanCols: win.placed.cols
                            spanRows: win.placed.rows
                            options: win.wCfg ? win.wCfg.options : ({})
                        }
                    }

                    Component {
                        id: normalCalendarComp
                        CalendarWidget {
                            active: win.showCard
                            editing: false
                            spanCols: win.placed.cols
                            spanRows: win.placed.rows
                            options: win.wCfg ? win.wCfg.options : ({})
                        }
                    }
                }
            }
        }
    }

    // -------------------------------------------------------------------------
    // MODO EDICIÓN: overlay por monitor con rejilla discreta, drag & snap,
    // redimensionado por bordes/esquina, preview de solapamiento y barra superior.
    // -------------------------------------------------------------------------
    Variants {
        model: WidgetsState.editMode ? Quickshell.screens : []

        delegate: PanelWindow {
            id: editorWin
            required property var modelData
            readonly property var scr: modelData
            readonly property string scrName: scr ? scr.name : "primary"
            readonly property var metrics: WidgetsState.gridMetrics(scr ? scr.width : 1920, scr ? scr.height : 1080)
            readonly property real stepX: metrics.cellW + metrics.gap
            readonly property real stepY: metrics.cellH + metrics.gap
            readonly property var toAddList: host.availableToAdd(scrName)

            property bool addMenuOpen: false
            property string activeId: ""
            property string interactionMode: ""   // "drag" | "resize-r" | "resize-b" | "resize-br" | ""
            property int previewCol: 0
            property int previewRow: 0
            property int previewCols: 2
            property int previewRows: 1
            property bool previewOverlap: false

            function beginInteraction(id, mode, col, row, cols, rows) {
                editorWin.addMenuOpen = false
                editorWin.activeId = id
                editorWin.interactionMode = mode
                editorWin.previewCol = col
                editorWin.previewRow = row
                editorWin.previewCols = cols
                editorWin.previewRows = rows
                editorWin.previewOverlap = false
            }

            function updatePreview(col, row, cols, rows) {
                const m = editorWin.metrics
                const span = WidgetsLib.clampSpan(editorWin.activeId, cols, rows, m)
                const c = Math.max(0, Math.min(Math.max(0, m.cols - span.cols), col))
                const r = Math.max(0, Math.min(Math.max(0, m.rows - span.rows), row))
                editorWin.previewCol = c
                editorWin.previewRow = r
                editorWin.previewCols = span.cols
                editorWin.previewRows = span.rows
                const map = WidgetsState.getWidgetsForMonitor(editorWin.scrName)
                editorWin.previewOverlap = WidgetsLib.hasOverlap(
                    map,
                    { col: c, row: r, cols: span.cols, rows: span.rows },
                    editorWin.activeId
                )
            }

            function finishInteraction() {
                if (editorWin.activeId !== "" && !editorWin.previewOverlap) {
                    WidgetsState.setWidgetPlacement(
                        editorWin.activeId,
                        editorWin.previewCol,
                        editorWin.previewRow,
                        editorWin.previewCols,
                        editorWin.previewRows,
                        editorWin.scrName
                    )
                }
                editorWin.activeId = ""
                editorWin.interactionMode = ""
                editorWin.previewOverlap = false
            }

            screen: editorWin.scr
            visible: WidgetsState.editMode
            color: "transparent"
            exclusiveZone: -1
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "minimo-widget-editor"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            Item {
                id: overlayCanvas
                anchors.fill: parent
                focus: true

                Keys.onEscapePressed: {
                    if (editorWin.addMenuOpen) {
                        editorWin.addMenuOpen = false
                    } else {
                        WidgetsState.cancelEdit()
                    }
                }

                // Scrim translúcido para resaltar rejilla y tarjetas activas
                Rectangle {
                    anchors.fill: parent
                    color: Theme.dark ? Qt.rgba(0, 0, 0, 0.42) : Qt.rgba(0.92, 0.92, 0.95, 0.46)
                    MouseArea {
                        anchors.fill: parent
                        onClicked: editorWin.addMenuOpen = false
                    }
                }

                // Rejilla discreta de alineación (visible solo en modo edición)
                Repeater {
                    model: editorWin.metrics.rows * editorWin.metrics.cols

                    delegate: Rectangle {
                        required property int index
                        readonly property int cellCol: index % editorWin.metrics.cols
                        readonly property int cellRow: Math.floor(index / editorWin.metrics.cols)
                        readonly property var cPos: WidgetsLib.cellToPixels(cellCol, cellRow, editorWin.metrics)

                        x: cPos.x
                        y: cPos.y
                        width: editorWin.metrics.cellW
                        height: editorWin.metrics.cellH
                        radius: Math.min(Theme.radiusCard, 20)
                        color: Theme.dark ? Qt.rgba(1, 1, 1, 0.04) : Qt.rgba(0, 0, 0, 0.035)
                        border.width: 1
                        border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.10)
                    }
                }

                // Marco de vista previa de snap / solapamiento (solo durante arrastre o redimensionado)
                Rectangle {
                    id: snapPreview
                    visible: editorWin.activeId !== ""
                    z: 20
                    readonly property var pPos: WidgetsLib.cellToPixels(editorWin.previewCol, editorWin.previewRow, editorWin.metrics)
                    readonly property var pSz: WidgetsLib.spanToPixels(editorWin.previewCols, editorWin.previewRows)

                    x: pPos.x
                    y: pPos.y
                    width: pSz.width
                    height: pSz.height
                    radius: Theme.radiusCard
                    color: editorWin.previewOverlap
                        ? Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, 0.18)
                        : Qt.rgba(Theme.fill.r, Theme.fill.g, Theme.fill.b, 0.12)
                    border.width: 2
                    border.color: editorWin.previewOverlap ? Theme.danger : Theme.fill

                    Behavior on x { NumberAnimation { duration: Theme.reduceMotion ? 0 : 90; easing.type: Easing.OutCubic } }
                    Behavior on y { NumberAnimation { duration: Theme.reduceMotion ? 0 : 90; easing.type: Easing.OutCubic } }
                    Behavior on width { NumberAnimation { duration: Theme.reduceMotion ? 0 : 90; easing.type: Easing.OutCubic } }
                    Behavior on height { NumberAnimation { duration: Theme.reduceMotion ? 0 : 90; easing.type: Easing.OutCubic } }
                }

                // Marcos interactivos de los widgets activos en este monitor
                Repeater {
                    model: host.activeWidgetsFor(editorWin.scrName)

                    delegate: Item {
                        id: frame
                        required property string modelData
                        readonly property string widgetId: modelData
                        readonly property bool isInteracting: editorWin.activeId === frame.widgetId
                        readonly property var wCfg: {
                            const _rev = WidgetsState.revision
                            return WidgetsState.getWidget(frame.widgetId, editorWin.scrName)
                        }
                        readonly property var placed: WidgetsLib.clampPlacement(
                            frame.wCfg ? frame.wCfg : { id: frame.widgetId, col: 0, row: 0, cols: 2, rows: 1 },
                            editorWin.metrics
                        )
                        readonly property var basePos: WidgetsLib.cellToPixels(frame.placed.col, frame.placed.row, editorWin.metrics)
                        readonly property var baseSz: WidgetsLib.spanToPixels(frame.placed.cols, frame.placed.rows)
                        readonly property int curCols: frame.isInteracting ? editorWin.previewCols : frame.placed.cols
                        readonly property int curRows: frame.isInteracting ? editorWin.previewRows : frame.placed.rows
                        readonly property var curPos: frame.isInteracting
                            ? WidgetsLib.cellToPixels(editorWin.previewCol, editorWin.previewRow, editorWin.metrics)
                            : frame.basePos
                        readonly property var curSz: frame.isInteracting
                            ? WidgetsLib.spanToPixels(editorWin.previewCols, editorWin.previewRows)
                            : frame.baseSz
                        readonly property var catEntry: WidgetsLib.catalogById(frame.widgetId)
                        readonly property string displayName: frame.catEntry ? I18n.tr(frame.catEntry.name) : frame.widgetId
                        readonly property bool locked: WidgetsState.layoutLocked

                        x: frame.curPos.x
                        y: frame.curPos.y
                        width: frame.curSz.width
                        height: frame.curSz.height
                        z: frame.isInteracting ? 30 : 10

                        Behavior on x { enabled: !frame.isInteracting; NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } }
                        Behavior on y { enabled: !frame.isInteracting; NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } }
                        Behavior on width { enabled: !frame.isInteracting; NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } }
                        Behavior on height { enabled: !frame.isInteracting; NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } }

                        // Tarjeta adaptativa en vivo (preview de la nueva composición al redimensionar)
                        Loader {
                            id: liveLoader
                            anchors.fill: parent
                            sourceComponent: frame.widgetId === "calendar" ? edCalendarComp : edClockComp
                        }

                        Component {
                            id: edClockComp
                            ClockWidget {
                                active: true
                                editing: true
                                spanCols: frame.curCols
                                spanRows: frame.curRows
                                options: frame.wCfg ? frame.wCfg.options : ({})
                            }
                        }

                        Component {
                            id: edCalendarComp
                            CalendarWidget {
                                active: true
                                editing: true
                                spanCols: frame.curCols
                                spanRows: frame.curRows
                                options: frame.wCfg ? frame.wCfg.options : ({})
                            }
                        }

                        // Borde sutil de selección / advertencia de solapamiento
                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.radiusCard
                            color: "transparent"
                            border.width: frame.isInteracting ? 2.5 : 1.5
                            border.color: (frame.isInteracting && editorWin.previewOverlap)
                                ? Theme.danger
                                : (frame.locked ? Theme.track : Theme.fill)
                        }

                        // Área de arrastre sobre la tarjeta completa (solo si no está bloqueada)
                        MouseArea {
                            id: dragArea
                            anchors.fill: parent
                            enabled: !frame.locked
                            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                            property real startX: 0
                            property real startY: 0
                            property int startCol: 0
                            property int startRow: 0
                            property int startCols: 2
                            property int startRows: 1

                            onPressed: mouse => {
                                const pt = dragArea.mapToItem(overlayCanvas, mouse.x, mouse.y)
                                startX = pt.x
                                startY = pt.y
                                startCol = frame.placed.col
                                startRow = frame.placed.row
                                startCols = frame.placed.cols
                                startRows = frame.placed.rows
                                editorWin.beginInteraction(frame.widgetId, "drag", startCol, startRow, startCols, startRows)
                            }
                            onPositionChanged: mouse => {
                                if (!pressed || editorWin.interactionMode !== "drag") return
                                const pt = dragArea.mapToItem(overlayCanvas, mouse.x, mouse.y)
                                const dCol = Math.round((pt.x - startX) / editorWin.stepX)
                                const dRow = Math.round((pt.y - startY) / editorWin.stepY)
                                editorWin.updatePreview(startCol + dCol, startRow + dRow, startCols, startRows)
                            }
                            onReleased: editorWin.finishInteraction()
                            onCanceled: editorWin.finishInteraction()
                        }

                        // Etiqueta compacta superior: nombre + formato actual (ej. "2×2")
                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.leftMargin: 12
                            anchors.topMargin: -14
                            height: 24
                            width: badgeRow.implicitWidth + 16
                            radius: Theme.radiusPill
                            color: (frame.isInteracting && editorWin.previewOverlap) ? Theme.danger : Theme.fill
                            z: 5

                            Row {
                                id: badgeRow
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    text: frame.displayName
                                    color: Theme.onAccent
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontTiny
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    text: frame.curCols + "×" + frame.curRows
                                    color: Qt.rgba(Theme.onAccent.r, Theme.onAccent.g, Theme.onAccent.b, 0.8)
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontTiny
                                }
                            }
                        }

                        // Botón × para ocultar/quitar de este monitor
                        Rectangle {
                            visible: !frame.locked
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.rightMargin: -6
                            anchors.topMargin: -10
                            width: 24
                            height: 24
                            radius: Theme.radiusCircle
                            color: closeArea.containsMouse ? Theme.danger : Theme.card
                            border.width: 1
                            border.color: Theme.track
                            z: 6

                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                color: closeArea.containsMouse ? Theme.onAccent : Theme.textPrimary
                                font.family: Theme.font
                                font.pixelSize: 14
                                font.weight: Font.Bold
                            }

                            MouseArea {
                                id: closeArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: WidgetsState.removeWidgetFromMonitor(frame.widgetId, editorWin.scrName)
                            }
                        }

                        // Asa de redimensionado: borde derecho
                        MouseArea {
                            id: resizeRight
                            visible: !frame.locked
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.topMargin: 18
                            anchors.bottomMargin: 22
                            anchors.rightMargin: -5
                            width: 12
                            cursorShape: Qt.SizeHorCursor
                            z: 5

                            property real startX: 0
                            property int startCol: 0
                            property int startRow: 0
                            property int startCols: 2
                            property int startRows: 1

                            onPressed: mouse => {
                                const pt = resizeRight.mapToItem(overlayCanvas, mouse.x, mouse.y)
                                startX = pt.x
                                startCol = frame.placed.col
                                startRow = frame.placed.row
                                startCols = frame.placed.cols
                                startRows = frame.placed.rows
                                editorWin.beginInteraction(frame.widgetId, "resize-r", startCol, startRow, startCols, startRows)
                            }
                            onPositionChanged: mouse => {
                                if (!pressed || editorWin.interactionMode !== "resize-r") return
                                const pt = resizeRight.mapToItem(overlayCanvas, mouse.x, mouse.y)
                                const dCols = Math.round((pt.x - startX) / editorWin.stepX)
                                const maxColsHere = Math.max(1, editorWin.metrics.cols - startCol)
                                editorWin.updatePreview(startCol, startRow, Math.min(maxColsHere, startCols + dCols), startRows)
                            }
                            onReleased: editorWin.finishInteraction()
                            onCanceled: editorWin.finishInteraction()

                            Rectangle {
                                anchors.centerIn: parent
                                width: 4
                                height: Math.min(34, parent.height * 0.5)
                                radius: 2
                                color: resizeRight.pressed ? Theme.fill : Qt.rgba(Theme.textSecondary.r, Theme.textSecondary.g, Theme.textSecondary.b, 0.55)
                            }
                        }

                        // Asa de redimensionado: borde inferior
                        MouseArea {
                            id: resizeBottom
                            visible: !frame.locked
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 22
                            anchors.rightMargin: 22
                            anchors.bottomMargin: -5
                            height: 12
                            cursorShape: Qt.SizeVerCursor
                            z: 5

                            property real startY: 0
                            property int startCol: 0
                            property int startRow: 0
                            property int startCols: 2
                            property int startRows: 1

                            onPressed: mouse => {
                                const pt = resizeBottom.mapToItem(overlayCanvas, mouse.x, mouse.y)
                                startY = pt.y
                                startCol = frame.placed.col
                                startRow = frame.placed.row
                                startCols = frame.placed.cols
                                startRows = frame.placed.rows
                                editorWin.beginInteraction(frame.widgetId, "resize-b", startCol, startRow, startCols, startRows)
                            }
                            onPositionChanged: mouse => {
                                if (!pressed || editorWin.interactionMode !== "resize-b") return
                                const pt = resizeBottom.mapToItem(overlayCanvas, mouse.x, mouse.y)
                                const dRows = Math.round((pt.y - startY) / editorWin.stepY)
                                const maxRowsHere = Math.max(1, editorWin.metrics.rows - startRow)
                                editorWin.updatePreview(startCol, startRow, startCols, Math.min(maxRowsHere, startRows + dRows))
                            }
                            onReleased: editorWin.finishInteraction()
                            onCanceled: editorWin.finishInteraction()

                            Rectangle {
                                anchors.centerIn: parent
                                width: Math.min(34, parent.width * 0.5)
                                height: 4
                                radius: 2
                                color: resizeBottom.pressed ? Theme.fill : Qt.rgba(Theme.textSecondary.r, Theme.textSecondary.g, Theme.textSecondary.b, 0.55)
                            }
                        }

                        // Asa de redimensionado: esquina inferior derecha
                        MouseArea {
                            id: resizeCorner
                            visible: !frame.locked
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.rightMargin: -6
                            anchors.bottomMargin: -6
                            width: 24
                            height: 24
                            cursorShape: Qt.SizeFDiagCursor
                            z: 7

                            property real startX: 0
                            property real startY: 0
                            property int startCol: 0
                            property int startRow: 0
                            property int startCols: 2
                            property int startRows: 1

                            onPressed: mouse => {
                                const pt = resizeCorner.mapToItem(overlayCanvas, mouse.x, mouse.y)
                                startX = pt.x
                                startY = pt.y
                                startCol = frame.placed.col
                                startRow = frame.placed.row
                                startCols = frame.placed.cols
                                startRows = frame.placed.rows
                                editorWin.beginInteraction(frame.widgetId, "resize-br", startCol, startRow, startCols, startRows)
                            }
                            onPositionChanged: mouse => {
                                if (!pressed || editorWin.interactionMode !== "resize-br") return
                                const pt = resizeCorner.mapToItem(overlayCanvas, mouse.x, mouse.y)
                                const dCols = Math.round((pt.x - startX) / editorWin.stepX)
                                const dRows = Math.round((pt.y - startY) / editorWin.stepY)
                                const maxColsHere = Math.max(1, editorWin.metrics.cols - startCol)
                                const maxRowsHere = Math.max(1, editorWin.metrics.rows - startRow)
                                editorWin.updatePreview(
                                    startCol,
                                    startRow,
                                    Math.min(maxColsHere, startCols + dCols),
                                    Math.min(maxRowsHere, startRows + dRows)
                                )
                            }
                            onReleased: editorWin.finishInteraction()
                            onCanceled: editorWin.finishInteraction()

                            Rectangle {
                                anchors.centerIn: parent
                                width: 14
                                height: 14
                                radius: 7
                                color: resizeCorner.pressed ? Theme.fill : Theme.card
                                border.width: 2
                                border.color: (frame.isInteracting && editorWin.previewOverlap) ? Theme.danger : Theme.fill
                            }
                        }
                    }
                }

                // Barra flotante superior del editor (One UI–style)
                Rectangle {
                    id: toolbar
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.topMargin: 12
                    height: 46
                    width: toolbarRow.implicitWidth + 16
                    radius: Theme.radiusPill
                    color: Theme.card
                    border.width: 1
                    border.color: Theme.track
                    z: 50

                    Row {
                        id: toolbarRow
                        anchors.centerIn: parent
                        spacing: 6

                        // Botón: Añadir widget
                        Rectangle {
                            id: addBtn
                            height: 32
                            width: addLabel.implicitWidth + 24
                            radius: Theme.radiusPill
                            color: editorWin.addMenuOpen ? Theme.fill : (addArea.containsMouse ? Theme.hover : Theme.field)
                            opacity: editorWin.toAddList.length > 0 ? 1.0 : 0.45

                            Text {
                                id: addLabel
                                anchors.centerIn: parent
                                text: I18n.tr("Añadir widget")
                                color: editorWin.addMenuOpen ? Theme.onAccent : Theme.textPrimary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontLabel
                                font.weight: Font.Medium
                            }

                            MouseArea {
                                id: addArea
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: editorWin.toAddList.length > 0
                                cursorShape: Qt.PointingHandCursor
                                onClicked: editorWin.addMenuOpen = !editorWin.addMenuOpen
                            }
                        }

                        // Botón: Bloquear / Desbloquear
                        Rectangle {
                            height: 32
                            width: lockLabel.implicitWidth + 22
                            radius: Theme.radiusPill
                            color: WidgetsState.layoutLocked ? Theme.fill : (lockArea.containsMouse ? Theme.hover : Theme.field)

                            Text {
                                id: lockLabel
                                anchors.centerIn: parent
                                text: WidgetsState.layoutLocked ? I18n.tr("Desbloquear") : I18n.tr("Bloquear")
                                color: WidgetsState.layoutLocked ? Theme.onAccent : Theme.textPrimary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontLabel
                                font.weight: Font.Medium
                            }

                            MouseArea {
                                id: lockArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: WidgetsState.setLayoutLocked(!WidgetsState.layoutLocked)
                            }
                        }

                        // Botón: Restablecer
                        Rectangle {
                            height: 32
                            width: resetLabel.implicitWidth + 22
                            radius: Theme.radiusPill
                            color: resetArea.containsMouse ? Theme.hover : Theme.field

                            Text {
                                id: resetLabel
                                anchors.centerIn: parent
                                text: I18n.tr("Restablecer")
                                color: Theme.textPrimary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontLabel
                                font.weight: Font.Medium
                            }

                            MouseArea {
                                id: resetArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    editorWin.addMenuOpen = false
                                    WidgetsState.resetMonitorLayout(editorWin.scrName)
                                }
                            }
                        }

                        Rectangle {
                            width: 1
                            height: 20
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.track
                        }

                        // Botón: Cancelar
                        Rectangle {
                            height: 32
                            width: cancelLabel.implicitWidth + 22
                            radius: Theme.radiusPill
                            color: cancelArea.containsMouse ? Theme.hover : "transparent"

                            Text {
                                id: cancelLabel
                                anchors.centerIn: parent
                                text: I18n.tr("Cancelar")
                                color: Theme.textSecondary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontLabel
                                font.weight: Font.Medium
                            }

                            MouseArea {
                                id: cancelArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: WidgetsState.cancelEdit()
                            }
                        }

                        // Botón: Guardar (primario)
                        Rectangle {
                            height: 32
                            width: saveLabel.implicitWidth + 26
                            radius: Theme.radiusPill
                            color: saveArea.containsMouse ? Theme.fillHover : Theme.fill

                            Text {
                                id: saveLabel
                                anchors.centerIn: parent
                                text: I18n.tr("Guardar")
                                color: Theme.onAccent
                                font.family: Theme.font
                                font.pixelSize: Theme.fontLabel
                                font.weight: Font.DemiBold
                            }

                            MouseArea {
                                id: saveArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: WidgetsState.saveAndExitEdit()
                            }
                        }
                    }
                }

                // Desplegable compacto para añadir widgets implementados ocultos
                Rectangle {
                    id: addDropdown
                    visible: editorWin.addMenuOpen && editorWin.toAddList.length > 0
                    anchors.top: toolbar.bottom
                    anchors.left: toolbar.left
                    anchors.topMargin: 8
                    width: 220
                    height: addCol.implicitHeight + 12
                    radius: Theme.radiusField
                    color: Theme.card
                    border.width: 1
                    border.color: Theme.track
                    z: 55

                    Column {
                        id: addCol
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 4

                        Repeater {
                            model: editorWin.toAddList

                            delegate: Rectangle {
                                id: addItem
                                required property var modelData
                                width: addCol.width
                                height: 36
                                radius: 8
                                color: addItemArea.containsMouse ? Theme.hover : "transparent"

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    spacing: 8
                                    Icon {
                                        name: addItem.modelData.icon
                                        size: Theme.iconSm
                                        tone: "dark"
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Text {
                                        text: I18n.tr(addItem.modelData.name)
                                        color: Theme.textPrimary
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontLabel
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: addItemArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        editorWin.addMenuOpen = false
                                        WidgetsState.addWidgetToMonitor(
                                            addItem.modelData.id,
                                            editorWin.scrName,
                                            editorWin.scr ? editorWin.scr.width : 1920,
                                            editorWin.scr ? editorWin.scr.height : 1080
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
