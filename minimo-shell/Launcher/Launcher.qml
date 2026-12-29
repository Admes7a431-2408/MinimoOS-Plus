// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import "../Common"

// Lanzador estilo Spotlight (Super+Espacio): tarjeta centrada con buscador y, con el campo
// vacío, una cuadrícula de apps por pestañas (Favoritas, Frecuentes, Todas y categorías).
// Al escribir pasa a la lista de resultados. Clic derecho en una app: agregar/quitar de
// favoritas. Teclado: flechas, Tab (pestañas), Enter, Ctrl+D (favorita), Escape.
PanelWindow {
    id: win
    readonly property bool open: LauncherState.open
    // Apertura: fundido (durFast) + escala (durNormal, OutQuint), sin rebote ni escalonado.
    property real fade: open ? 1 : 0
    property real t: open ? 1 : 0
    Behavior on fade { NumberAnimation { duration: Theme.durFast } }
    Behavior on t { NumberAnimation { duration: Theme.durNormal; easing.type: Easing.OutQuint } }

    visible: open || fade > 0 || t > 0.01
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: -1
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "minimo-launcher"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property int cols: Theme.launcherCols
    readonly property int cellH: Theme.launcherCellH
    readonly property int maxRows: Theme.launcherRows

    // ---- Datos ----
    readonly property string query: field.text.trim()
    readonly property bool gridMode: query === ""
    property var apps: Apps.all()
    property var results: Apps.search(field.text, Theme.launcherResults)
    property string tab: "all"
    // Pestañas: Favoritas y Frecuentes siempre; las categorías solo si tienen apps.
    readonly property var tabs: {
        const have = {}
        for (const e of apps) have[Apps.categoryOf(e)] = true
        return [{ id: "fav", label: I18n.tr("Favoritas") }, { id: "freq", label: I18n.tr("Frecuentes") }, { id: "all", label: I18n.tr("Todas") }]
            .concat(Apps.categoryNames.filter(c => have[c]).map(c => ({ id: c, label: I18n.tr(c) })))
    }
    readonly property var gridApps: {
        if (tab === "fav") return Apps.favorites(apps)
        if (tab === "freq") return Apps.frequent(apps, Theme.launcherFrequent)
        if (tab === "all") return apps
        return apps.filter(e => Apps.categoryOf(e) === tab)
    }
    readonly property var current: gridMode ? gridApps : results
    property int selected: 0
    onCurrentChanged: selected = Math.max(0, Math.min(selected, current.length - 1))
    onTabChanged: { selected = 0; swap.restart() }
    onQueryChanged: { selected = 0; menuApp = null }

    // Pestaña inicial: favoritas si hay, si no frecuentes, si no todas.
    function defaultTab() {
        if (Apps.favorites(apps).length > 0) return "fav"
        if (Apps.frequent(apps, Theme.launcherFrequent).length > 0) return "freq"
        return "all"
    }
    function stepTab(d) {
        let i = 0
        for (let k = 0; k < tabs.length; k++) if (tabs[k].id === tab) i = k
        tab = tabs[(i + d + tabs.length) % tabs.length].id
    }
    function move(d) { if (current.length > 0) selected = Math.max(0, Math.min(selected + d, current.length - 1)) }

    onOpenChanged: {
        if (open) { field.text = ""; menuApp = null; tab = defaultTab(); selected = 0; focusLater.restart() }
    }
    Timer { id: focusLater; interval: Theme.durMicro; onTriggered: field.forceActiveFocus() }

    function launch(entry) {
        if (!entry) return
        Apps.launch(entry)
        LauncherState.hide()
    }

    // Menú contextual (clic derecho): app y posición dentro de la tarjeta.
    property var menuApp: null
    property real menuX: 0
    property real menuY: 0
    function openMenu(entry, item, mx, my) {
        const p = item.mapToItem(card, mx, my)
        menuX = Math.max(Theme.space2, Math.min(p.x, card.width - menuBox.width - Theme.space2))
        menuY = Math.max(Theme.space2, Math.min(p.y, card.height - menuBox.height - Theme.space2))
        menuApp = entry
    }

    // Capa transparente a pantalla completa: solo sirve para cerrar con un clic afuera.
    MouseArea { anchors.fill: parent; onPressed: LauncherState.hide() }

    Rectangle {
        id: shadowSrc
        x: card.x; y: card.y; width: card.width; height: card.height
        radius: card.radius; color: Theme.card
        opacity: win.fade; scale: card.scale
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true; shadowColor: Theme.shadow
            shadowBlur: Theme.shadowBlur; blurMax: Theme.shadowBlurMax
            shadowVerticalOffset: Theme.shadowOffsetY; autoPaddingEnabled: true
        }
    }

    Rectangle {
        id: card
        width: Theme.launcherW
        height: col.implicitHeight + Theme.launcherPad * 2
        x: (win.width - width) / 2
        y: Math.max(Theme.space6, Math.min(win.height * Theme.launcherTopRatio, win.height - Theme.launcherMaxH))
        radius: Theme.radiusCard
        color: Theme.card
        Behavior on color { ColorAnimation { duration: Theme.durColor } }
        opacity: win.fade
        scale: Theme.launcherScaleFrom + (1 - Theme.launcherScaleFrom) * win.t
        clip: true
        Behavior on height { NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } }

        MouseArea { anchors.fill: parent }   // no cerrar al hacer clic dentro

        Column {
            id: col
            x: Theme.launcherPad; y: Theme.launcherPad
            width: parent.width - Theme.launcherPad * 2
            spacing: Theme.space1

            // ---- Buscador (mismo estilo que el de la isla) ----
            Rectangle {
                id: box
                width: parent.width; height: Theme.launcherSearchH
                radius: height / 2
                readonly property bool on: field.activeFocus
                color: on ? Theme.raised : Theme.field
                border.width: 1
                border.color: Qt.rgba(Theme.textPrimary.r, Theme.textPrimary.g, Theme.textPrimary.b, on ? Theme.launcherBorderFocusAlpha : Theme.launcherBorderAlpha)
                Behavior on color { ColorAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } }
                Behavior on border.color { ColorAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } }
                antialiasing: true
                Rectangle {            // aro de foco
                    anchors.fill: parent; anchors.margins: -Theme.launcherRing
                    radius: parent.radius + Theme.launcherRing
                    color: "transparent"
                    border.width: Theme.launcherRing
                    border.color: Qt.rgba(Theme.textPrimary.r, Theme.textPrimary.g, Theme.textPrimary.b, Theme.launcherRingAlpha)
                    opacity: box.on ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } }
                    antialiasing: true
                }
                Icon { id: lupa; x: Theme.space4; anchors.verticalCenter: parent.verticalCenter; name: "search"; tone: "gray"; size: Theme.iconSm }
                TextInput {
                    id: field
                    onTextChanged: if (activeFocus) CharacterBus.typed()
                    onActiveFocusChanged: if (!activeFocus) CharacterBus.typingStopped()
                    anchors.left: lupa.right; anchors.leftMargin: Theme.space2
                    anchors.right: parent.right; anchors.rightMargin: Theme.space4
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.textPrimary
                    font.family: Theme.font; font.pixelSize: Theme.fontBody
                    selectionColor: Theme.hover; selectedTextColor: Theme.textPrimary
                    cursorDelegate: Rectangle { width: 2; radius: 1; color: Theme.textPrimary; visible: field.activeFocus }
                    clip: true
                    Text { visible: !field.text; text: I18n.tr("Buscar aplicaciones"); color: Theme.textSecondary; font: field.font }
                    Keys.onEscapePressed: { if (win.menuApp) win.menuApp = null; else LauncherState.hide() }
                    // Cuadrícula: flechas en 4 direcciones. Lista (al escribir): arriba/abajo; izquierda/derecha mueven el cursor.
                    Keys.onDownPressed: win.move(win.gridMode ? win.cols : 1)
                    Keys.onUpPressed: win.move(win.gridMode ? -win.cols : -1)
                    Keys.onRightPressed: e => { if (win.gridMode) win.move(1); else e.accepted = false }
                    Keys.onLeftPressed: e => { if (win.gridMode) win.move(-1); else e.accepted = false }
                    // Tab: cambia de pestaña con la cuadrícula; en la lista recorre los resultados.
                    Keys.onTabPressed: { if (win.gridMode) win.stepTab(1); else win.selected = (win.selected + 1) % Math.max(1, win.results.length) }
                    Keys.onBacktabPressed: { if (win.gridMode) win.stepTab(-1); else win.selected = (win.selected - 1 + Math.max(1, win.results.length)) % Math.max(1, win.results.length) }
                    Keys.onPressed: e => {
                        if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_D) { Apps.toggleFavorite(win.current[win.selected]); e.accepted = true }
                    }
                    onAccepted: if (win.current.length > 0) win.launch(win.current[win.selected])
                }
            }

            // ---- Pestañas (solo con el campo vacío). Si desbordan, se desvanecen en los bordes. ----
            Item {
                id: tabsBox
                visible: win.gridMode
                width: parent.width; height: visible ? Theme.launcherTabH + Theme.space1 : 0
                readonly property bool fadeL: tabsView.contentX > 0
                readonly property bool fadeR: tabsView.contentX + tabsView.width < tabsView.contentWidth - 1
                layer.enabled: fadeL || fadeR
                layer.effect: MultiEffect { maskEnabled: true; maskSource: tabsMask }
                Item {
                    id: tabsMask
                    anchors.fill: parent
                    visible: false
                    layer.enabled: true
                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Qt.rgba(0, 0, 0, tabsBox.fadeL ? 0 : 1) }
                            GradientStop { position: Theme.launcherFadeW / tabsBox.width; color: "black" }
                            GradientStop { position: 1 - Theme.launcherFadeW / tabsBox.width; color: "black" }
                            GradientStop { position: 1; color: Qt.rgba(0, 0, 0, tabsBox.fadeR ? 0 : 1) }
                        }
                    }
                }
                Flickable {
                    id: tabsView
                    anchors.fill: parent
                    contentWidth: tabsRow.width; contentHeight: height
                    flickableDirection: Flickable.HorizontalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true
                    WheelHandler { onWheel: e => tabsView.contentX = Math.max(0, Math.min(tabsView.contentX - (e.angleDelta.y || e.angleDelta.x), Math.max(0, tabsView.contentWidth - tabsView.width))) }
                    Behavior on contentX { enabled: !tabsView.moving && !tabsView.dragging; NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic } }
                    Row {
                        id: tabsRow
                        x: Math.max(0, (tabsView.width - width) / 2)   // centradas si caben
                        y: Theme.space1 / 2; spacing: Theme.space1 / 2
                        Repeater {
                            model: win.tabs
                            delegate: Rectangle {
                                id: chip
                                required property var modelData
                                readonly property bool on: win.tab === modelData.id
                                height: Theme.launcherTabH; width: lbl.implicitWidth + Theme.launcherTabPad; radius: height / 2
                                color: on ? Theme.fill : (cm.containsMouse ? Theme.hover : Qt.rgba(Theme.hover.r, Theme.hover.g, Theme.hover.b, 0))
                                Behavior on color { ColorAnimation { duration: Theme.durFast } }
                                onOnChanged: if (on) {
                                    const l = chip.x + tabsRow.x, r = l + width
                                    if (l < tabsView.contentX) tabsView.contentX = Math.max(0, l - Theme.launcherFadeW)
                                    else if (r > tabsView.contentX + tabsView.width) tabsView.contentX = r - tabsView.width + Theme.launcherFadeW
                                }
                                Text {
                                    id: lbl
                                    anchors.centerIn: parent
                                    text: chip.modelData.label
                                    color: chip.on ? Theme.onAccent : (cm.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                                    Behavior on color { ColorAnimation { duration: Theme.durFast } }
                                    font.family: Theme.font; font.pixelSize: Theme.fontCaption
                                    font.weight: chip.on ? Font.DemiBold : Font.Normal
                                }
                                MouseArea {
                                    id: cm
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: { win.tab = chip.modelData.id; field.forceActiveFocus() }
                                }
                            }
                        }
                    }
                }
            }

            // ---- Cuadrícula ----
            Item {
                id: gridArea
                visible: win.gridMode
                width: parent.width
                height: !visible ? 0 : win.gridApps.length > 0 ? Math.min(Math.ceil(win.gridApps.length / win.cols), win.maxRows) * win.cellH : Theme.launcherEmptyH
                clip: true

                // Al cambiar de pestaña el contenido entra con fundido + 4 px de desplazamiento.
                Item {
                    id: swapItem
                    width: parent.width; height: parent.height
                    ParallelAnimation {
                        id: swap
                        NumberAnimation { target: swapItem; property: "opacity"; from: 0; to: 1; duration: Theme.durFast; easing.type: Easing.OutQuint }
                        NumberAnimation { target: swapItem; property: "x"; from: Theme.space1; to: 0; duration: Theme.durFast; easing.type: Easing.OutQuint }
                    }

                    GridView {
                        id: gv
                        anchors.fill: parent
                        visible: win.gridApps.length > 0
                        model: win.gridApps
                        cellWidth: Math.floor(width / win.cols); cellHeight: win.cellH
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        currentIndex: win.selected
                        onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)
                        delegate: AppCell {
                            required property var modelData
                            required property int index
                            width: gv.cellWidth; height: gv.cellHeight
                            entry: modelData
                            selected: index === win.selected
                            favorite: win.tab !== "fav" && Apps.isFavorite(modelData)   // en Favoritas la marca sobra
                            onActivated: win.launch(modelData)
                            onMenuRequested: (mx, my) => { win.selected = index; win.openMenu(modelData, this, mx, my) }
                        }
                    }

                    // Pestaña vacía: dice qué hacer en vez de quedar en blanco.
                    Column {
                        visible: win.gridApps.length === 0
                        anchors.centerIn: parent; spacing: Theme.space1 + 2; width: parent.width - Theme.space8
                        Text {
                            width: parent.width; horizontalAlignment: Text.AlignHCenter
                            text: win.tab === "fav" ? I18n.tr("Sin favoritas") : I18n.tr("Aún no hay apps frecuentes")
                            color: Theme.textPrimary; font.family: Theme.font; font.pixelSize: Theme.fontBody; font.weight: Font.DemiBold
                        }
                        Text {
                            width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                            text: win.tab === "fav" ? I18n.tr("Clic derecho en una app y elige «Agregar a favoritas».") : I18n.tr("Aquí aparecerán las que más uses.")
                            color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.fontCaption
                        }
                    }
                }
            }

            // ---- Pie: ayuda y cuenta (solo con la cuadrícula) ----
            Item {
                visible: win.gridMode
                width: parent.width; height: visible ? Theme.launcherFooterH : 0
                Text {
                    anchors.left: parent.left; anchors.leftMargin: Theme.space4; anchors.verticalCenter: parent.verticalCenter
                    text: I18n.tr("↵ Abrir  ·  Clic derecho: favoritas")
                    color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.fontTiny
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: Theme.space4; anchors.verticalCenter: parent.verticalCenter
                    text: win.gridApps.length === 1 ? I18n.tr("1 aplicación") : I18n.tr("%1 aplicaciones", win.gridApps.length)
                    color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.fontTiny
                }
            }

            // ---- Resultados de búsqueda (lista): mismo hover y colores que la isla ----
            Item { width: 1; height: Theme.space1; visible: !win.gridMode && win.results.length > 0 }
            Text {
                visible: !win.gridMode && win.results.length === 0
                width: parent.width; height: Theme.launcherRowH
                verticalAlignment: Text.AlignVCenter; leftPadding: Theme.space5
                elide: Text.ElideRight
                text: I18n.tr("Sin resultados para «%1»", win.query)
                color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.fontBody
            }

            Repeater {
                model: win.gridMode ? [] : win.results
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool lit: index === win.selected || rm.containsMouse
                    width: col.width; height: Theme.launcherRowH; radius: height / 2
                    color: lit ? Theme.hover : Qt.rgba(Theme.hover.r, Theme.hover.g, Theme.hover.b, 0)
                    Behavior on color { ColorAnimation { duration: Theme.durFast } }
                    Image {
                        id: ic
                        x: Theme.space3; anchors.verticalCenter: parent.verticalCenter
                        width: Theme.launcherRowIcon; height: Theme.launcherRowIcon
                        sourceSize: Qt.size(width * 2, height * 2)
                        fillMode: Image.PreserveAspectFit
                        smooth: true; mipmap: true; asynchronous: true
                        property bool failed: false
                        readonly property url fallback: Qt.resolvedUrl("../assets/icons/" + (Theme.dark ? "graydark" : "gray") + "/apps.svg")
                        source: failed ? fallback : Apps.iconFor(row.modelData)
                        onStatusChanged: if (status === Image.Error) failed = true
                    }
                    Column {
                        anchors.left: ic.right; anchors.leftMargin: Theme.space3
                        anchors.right: favMark.left; anchors.rightMargin: Theme.space2
                        anchors.verticalCenter: parent.verticalCenter
                        Text { width: parent.width; elide: Text.ElideRight; text: row.modelData.name; color: Theme.textPrimary; font.family: Theme.font; font.pixelSize: Theme.fontBody }
                        Text { width: parent.width; elide: Text.ElideRight; text: row.modelData.genericName || row.modelData.comment || ""; visible: text !== ""; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.fontCaption }
                    }
                    Icon {
                        id: favMark
                        visible: Apps.isFavorite(row.modelData)
                        anchors.right: parent.right; anchors.rightMargin: Theme.space4; anchors.verticalCenter: parent.verticalCenter
                        name: "pin"; tone: "gray"; size: Theme.iconSm
                        width: visible ? size : 0
                    }
                    MouseArea {
                        id: rm
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: m => {
                            if (m.button === Qt.RightButton) { win.selected = row.index; win.openMenu(row.modelData, rm, m.x, m.y) }
                            else win.launch(row.modelData)
                        }
                    }
                }
            }
        }

        // ---- Menú contextual ----
        MouseArea {
            anchors.fill: parent
            visible: win.menuApp !== null
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: win.menuApp = null
        }
        Rectangle {
            id: menuBox
            visible: win.menuApp !== null
            x: win.menuX; y: win.menuY
            width: Theme.launcherMenuW; height: menuCol.implicitHeight + Theme.space1 * 2
            radius: Math.min(height / 2, Theme.radiusCard); color: Theme.raised
            border.width: 1; border.color: Theme.track
            Column {
                id: menuCol
                x: Theme.space1; y: Theme.space1; width: parent.width - Theme.space1 * 2
                Repeater {
                    model: [
                        { act: "open", icon: "external" },
                        { act: "fav", icon: "pin" }
                    ]
                    delegate: Rectangle {
                        id: mrow
                        required property var modelData
                        width: menuCol.width; height: Theme.launcherMenuRowH; radius: height / 2
                        color: mm.containsMouse ? Theme.hover : Qt.rgba(Theme.hover.r, Theme.hover.g, Theme.hover.b, 0)
                        Behavior on color { ColorAnimation { duration: Theme.durFast } }
                        Icon { id: mi; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; name: mrow.modelData.icon; tone: "gray"; size: Theme.iconSm }
                        Text {
                            anchors.left: mi.right; anchors.leftMargin: Theme.space2 + 2; anchors.right: parent.right; anchors.rightMargin: Theme.space3
                            anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight
                            text: mrow.modelData.act === "open" ? I18n.tr("Abrir")
                                : (Apps.isFavorite(win.menuApp) ? I18n.tr("Quitar de favoritas") : I18n.tr("Agregar a favoritas"))
                            color: Theme.textPrimary; font.family: Theme.font; font.pixelSize: Theme.fontLabel
                        }
                        MouseArea {
                            id: mm
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const e = win.menuApp
                                win.menuApp = null
                                if (mrow.modelData.act === "open") win.launch(e)
                                else { Apps.toggleFavorite(e); field.forceActiveFocus() }
                            }
                        }
                    }
                }
            }
        }
    }
}
