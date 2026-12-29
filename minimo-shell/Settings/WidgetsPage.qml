// SPDX-License-Identifier: MIT
// Copyright (c) 2026 byAdmes — MinimoOS+
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import "../Common"

// Ajustes › Widgets: activación global, acceso al editor visual de escritorio
// y catálogo de widgets con formatos adaptativos. Los widgets "implemented"
// (Reloj y Calendario) muestran controles reales vinculados a WidgetsState;
// los "planned" muestran únicamente la insignia "Próximamente".
Item {
    id: root
    property bool shown: false
    implicitHeight: col.implicitHeight + Theme.space8

    function formatsText(list) {
        if (!list || !list.length) return ""
        return list.map(f => String(f).replace("x", "×")).join(", ")
    }

    component Card: Rectangle {
        default property alias content: inner.data
        width: col.width
        height: inner.implicitHeight + 36
        radius: Theme.radiusSection
        color: Theme.surface
        Column {
            id: inner
            x: Theme.padSection
            y: 18
            width: parent.width - Theme.padSection * 2
            spacing: Theme.space2
        }
    }

    component OptionRow: Item {
        id: optRow
        property string label
        property bool checked: false
        property bool controlEnabled: true
        signal toggled(bool v)
        width: parent ? parent.width : 0
        implicitHeight: Theme.controlH + 6
        opacity: controlEnabled ? 1 : 0.45
        Text {
            anchors.left: parent.left
            anchors.right: optSw.left
            anchors.rightMargin: Theme.space3
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: optRow.label
            color: Theme.textPrimary
            font.family: Theme.font
            font.pixelSize: Theme.fontLabel
        }
        MSwitch {
            id: optSw
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            checked: optRow.checked
            enabled: optRow.controlEnabled
            onToggled: v => optRow.toggled(v)
        }
    }

    Column {
        id: col
        width: root.width
        spacing: 14

        SectionTitle { text: I18n.tr("General") }
        Rectangle {
            width: col.width
            height: generalCol.implicitHeight
            radius: Theme.radiusSection
            color: Theme.surface
            Column {
                id: generalCol
                width: parent.width

                SwitchRow {
                    width: parent.width
                    text: I18n.tr("Activar widgets de escritorio")
                    detail: I18n.tr("Muestra u oculta todos los widgets activos en el escritorio.")
                    checked: WidgetsState.globalEnabled
                    onToggled: v => WidgetsState.setGlobalEnabled(v)
                }

                Rectangle {
                    x: Theme.padSection
                    width: parent.width - Theme.padSection * 2
                    height: 1
                    color: Theme.track
                }

                SwitchRow {
                    width: parent.width
                    text: I18n.tr("Bloquear distribución")
                    detail: I18n.tr("Evita mover o redimensionar widgets accidentalmente en el editor.")
                    checked: WidgetsState.layoutLocked
                    onToggled: v => WidgetsState.setLayoutLocked(v)
                }

                Rectangle {
                    x: Theme.padSection
                    width: parent.width - Theme.padSection * 2
                    height: 1
                    color: Theme.track
                }

                Item {
                    width: parent.width
                    height: editBar.implicitHeight + 24
                    Row {
                        id: editBar
                        x: Theme.padSection
                        width: parent.width - Theme.padSection * 2
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.space3

                        Column {
                            width: Math.max(0, editBar.width - editBtn.width - editBar.spacing)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: I18n.tr("Editor visual de escritorio")
                                color: Theme.textPrimary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontBody
                            }
                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: I18n.tr("Arrastrá y redimensioná widgets directamente sobre el escritorio.")
                                color: Theme.textSecondary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontCaption
                                lineHeight: Theme.lineCaption
                            }
                        }

                        PillButton {
                            id: editBtn
                            anchors.verticalCenter: parent.verticalCenter
                            primary: true
                            icon: "desktops"
                            text: I18n.tr("Editar escritorio")
                            onClicked: {
                                const mon = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "primary"
                                WidgetsState.enterEditMode(mon)
                                SettingsState.hide()
                            }
                        }
                    }
                }
            }
        }

        SectionTitle { text: I18n.tr("Catálogo") }
        Repeater {
            model: WidgetsState.catalog
            delegate: Card {
                id: wCard
                required property var modelData
                readonly property bool implemented: modelData.status === "implemented"
                readonly property var widgetCfg: {
                    const _rev = WidgetsState.revision
                    return WidgetsState.getWidget(wCard.modelData.id)
                }
                readonly property var opts: (widgetCfg && widgetCfg.options) ? widgetCfg.options : ({})
                readonly property int curCols: (widgetCfg && widgetCfg.cols) ? widgetCfg.cols : (modelData.defaultSpan ? modelData.defaultSpan.cols : 2)
                readonly property int curRows: (widgetCfg && widgetCfg.rows) ? widgetCfg.rows : (modelData.defaultSpan ? modelData.defaultSpan.rows : 1)
                readonly property bool shownNow: {
                    const _rev = WidgetsState.revision
                    return WidgetsState.isWidgetShown(wCard.modelData.id)
                }

                // Encabezado con icono, nombre, descripción y estado.
                Item {
                    width: parent.width
                    height: Math.max(iconBox.height, metaCol.implicitHeight, badge.height)
                    opacity: wCard.implemented ? 1 : 0.65

                    Rectangle {
                        id: iconBox
                        width: 36; height: 36
                        radius: Theme.radiusField
                        color: Theme.field
                        anchors.verticalCenter: parent.verticalCenter
                        Icon {
                            anchors.centerIn: parent
                            name: wCard.modelData.icon || "apps"
                            size: Theme.iconSm + 2
                            tone: "dark"
                        }
                    }

                    Column {
                        id: metaCol
                        anchors.left: iconBox.right
                        anchors.leftMargin: Theme.space3
                        anchors.right: badge.left
                        anchors.rightMargin: Theme.space3
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: I18n.tr(wCard.modelData.name)
                            color: Theme.textPrimary
                            font.family: Theme.font
                            font.pixelSize: Theme.fontBody
                            font.weight: Font.DemiBold
                        }
                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: I18n.tr(wCard.modelData.description)
                            color: Theme.textSecondary
                            font.family: Theme.font
                            font.pixelSize: Theme.fontCaption
                            lineHeight: Theme.lineCaption
                        }
                    }

                    Rectangle {
                        id: badge
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 24
                        width: badgeText.implicitWidth + Theme.space4
                        radius: 12
                        color: wCard.implemented ? Theme.fill : Theme.field
                        Text {
                            id: badgeText
                            anchors.centerIn: parent
                            text: wCard.implemented ? I18n.tr("Implementado") : I18n.tr("Próximamente")
                            color: wCard.implemented ? Theme.onAccent : Theme.textSecondary
                            font.family: Theme.font
                            font.pixelSize: Theme.fontTiny
                            font.weight: Font.DemiBold
                        }
                    }
                }

                // Controles reales únicamente para widgets implementados.
                Column {
                    visible: wCard.implemented
                    width: parent.width
                    spacing: Theme.space2
                    topPadding: Theme.space1

                    Rectangle { width: parent.width; height: 1; color: Theme.track }

                    // Resumen de tamaño actual y formatos admitidos (sin selector de zona fija).
                    Row {
                        width: parent.width
                        spacing: Theme.space2
                        Rectangle {
                            height: 24
                            width: sizePillText.implicitWidth + Theme.space4
                            radius: 12
                            color: Theme.field
                            Text {
                                id: sizePillText
                                anchors.centerIn: parent
                                text: wCard.curCols + "×" + wCard.curRows + " · " + (wCard.shownNow ? I18n.tr("En escritorio") : I18n.tr("Oculto"))
                                color: Theme.textPrimary
                                font.family: Theme.font
                                font.pixelSize: Theme.fontTiny
                                font.weight: Font.DemiBold
                            }
                        }
                        Text {
                            visible: (wCard.modelData.formats || []).length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: I18n.tr("Formatos: %1", root.formatsText(wCard.modelData.formats))
                            color: Theme.textSecondary
                            font.family: Theme.font
                            font.pixelSize: Theme.fontTiny
                        }
                    }

                    OptionRow {
                        label: I18n.tr("Activado")
                        checked: !!(wCard.widgetCfg && wCard.widgetCfg.enabled)
                        onToggled: v => WidgetsState.setWidgetEnabled(wCard.modelData.id, v)
                    }

                    OptionRow {
                        label: I18n.tr("Visible")
                        checked: !!(wCard.widgetCfg && wCard.widgetCfg.visible)
                        controlEnabled: !!(WidgetsState.globalEnabled && wCard.widgetCfg && wCard.widgetCfg.enabled)
                        onToggled: v => WidgetsState.setWidgetVisible(wCard.modelData.id, v)
                    }

                    // Opciones específicas del widget Reloj.
                    Column {
                        visible: wCard.modelData.id === "clock"
                        width: parent.width
                        spacing: Theme.space1
                        topPadding: Theme.space1

                        Rectangle { width: parent.width; height: 1; color: Theme.track }

                        Text {
                            topPadding: Theme.space1
                            text: I18n.tr("Opciones del reloj")
                            color: Theme.textSecondary
                            font.family: Theme.font
                            font.pixelSize: Theme.fontCaption
                            font.weight: Font.DemiBold
                        }

                        OptionRow {
                            label: I18n.tr("Formato 24 h")
                            checked: wCard.opts.format24h !== undefined ? !!wCard.opts.format24h : true
                            onToggled: v => WidgetsState.setWidgetOption("clock", "format24h", v)
                        }

                        OptionRow {
                            label: I18n.tr("Mostrar segundos")
                            checked: !!wCard.opts.showSeconds
                            onToggled: v => WidgetsState.setWidgetOption("clock", "showSeconds", v)
                        }

                        OptionRow {
                            label: I18n.tr("Mostrar fecha")
                            checked: wCard.opts.showDate !== undefined ? !!wCard.opts.showDate : true
                            onToggled: v => WidgetsState.setWidgetOption("clock", "showDate", v)
                        }
                    }

                    // Opciones específicas del widget Calendario.
                    Column {
                        visible: wCard.modelData.id === "calendar"
                        width: parent.width
                        spacing: Theme.space1
                        topPadding: Theme.space1

                        Rectangle { width: parent.width; height: 1; color: Theme.track }

                        Text {
                            topPadding: Theme.space1
                            text: I18n.tr("Opciones del calendario")
                            color: Theme.textSecondary
                            font.family: Theme.font
                            font.pixelSize: Theme.fontCaption
                            font.weight: Font.DemiBold
                        }

                        OptionRow {
                            label: I18n.tr("Semana empieza en lunes")
                            checked: wCard.opts.weekStartsMonday !== undefined ? !!wCard.opts.weekStartsMonday : true
                            onToggled: v => WidgetsState.setWidgetOption("calendar", "weekStartsMonday", v)
                        }
                    }

                    // Botón Restablecer por widget.
                    Item {
                        width: parent.width
                        height: resetBtn.height + Theme.space1
                        PillButton {
                            id: resetBtn
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            outlined: true
                            text: I18n.tr("Restablecer")
                            onClicked: WidgetsState.resetWidget(wCard.modelData.id)
                        }
                    }
                }
            }
        }

        // Acción global de pie de página.
        Item {
            width: col.width
            height: resetAllBtn.height + Theme.space2
            PillButton {
                id: resetAllBtn
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("Restablecer escritorio")
                onClicked: WidgetsState.resetAll()
            }
        }
    }
}
