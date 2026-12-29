// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../../Common"

// Subvista dedicada de audio dentro del panel de estado:
// - Salida principal (oculta HDMI/puertos desconectados).
// - Aplicaciones activas: silenciar por app y mover su salida (ej. Zen → Audífonos, Minecraft → HDMI 1).
// Consulta pactl solo mientras la subvista está abierta (0% en segundo plano).
Item {
    id: root
    signal back()
    property bool active: false
    property var unavailableNames: ({})
    property var availableSinks: []       // [{ index, name, label }]
    property var appStreams: []           // [{ index, app, media, mute, sinkIndex, sinkLabel }]
    implicitHeight: col.implicitHeight

    function refreshAudio() {
        queryProc.running = false
        queryProc.running = true
    }

    Timer {
        id: refreshLater
        interval: 180
        onTriggered: if (root.active) root.refreshAudio()
    }

    onActiveChanged: if (active) refreshAudio()
    Component.onCompleted: refreshAudio()

    Process {
        id: queryProc
        command: ["python3", "-c",
            "import json, re, subprocess\n" +
            "def pretty(raw):\n" +
            "    s = (raw or '').strip()\n" +
            "    s = re.sub(r'^.*On-Package HD Audio\\s*', '', s, flags=re.I)\n" +
            "    s = re.sub(r'^HDMI\\s*/\\s*DisplayPort\\s*(\\d+)\\s*Output.*$', r'HDMI \\1', s, flags=re.I)\n" +
            "    s = re.sub(r'\\s*\\(Stereo\\)\\s*$', '', s, flags=re.I)\n" +
            "    if re.match(r'^Headphones$', s, re.I): return 'Audífonos'\n" +
            "    if re.match(r'^Speakers?$', s, re.I): return 'Altavoces'\n" +
            "    return s or 'Audio'\n" +
            "try:\n" +
            "    sinks = json.loads(subprocess.check_output(['pactl', '-f', 'json', 'list', 'sinks'], text=True))\n" +
            "    unavail = {}\n" +
            "    avail = []\n" +
            "    sink_label = {}\n" +
            "    for s in sinks:\n" +
            "        nm = s.get('name', '')\n" +
            "        idx = s.get('index')\n" +
            "        props = s.get('properties') or {}\n" +
            "        lbl = pretty(props.get('node.nick') or s.get('description') or nm)\n" +
            "        sink_label[idx] = lbl\n" +
            "        ports = s.get('ports') or []\n" +
            "        if ports and all(p.get('availability') == 'not available' for p in ports):\n" +
            "            unavail[nm] = True\n" +
            "        else:\n" +
            "            avail.append({'index': idx, 'name': nm, 'label': lbl})\n" +
            "    avail.sort(key=lambda x: x['label'].lower())\n" +
            "    inputs = json.loads(subprocess.check_output(['pactl', '-f', 'json', 'list', 'sink-inputs'], text=True))\n" +
            "    apps = []\n" +
            "    for inp in inputs:\n" +
            "        props = inp.get('properties') or {}\n" +
            "        app = (props.get('application.name') or props.get('node.name') or props.get('application.process.binary') or '').strip()\n" +
            "        if not app:\n" +
            "            continue\n" +
            "        if app.lower() == 'java':\n" +
            "            try:\n" +
            "                out = subprocess.check_output(['pgrep', '-af', 'minecraft'], text=True, stderr=subprocess.DEVNULL)\n" +
            "                if out.strip():\n" +
            "                    app = 'Minecraft'\n" +
            "                else:\n" +
            "                    app = 'Java'\n" +
            "            except Exception:\n" +
            "                app = 'Java'\n" +
            "        media = (props.get('media.name') or '').strip()\n" +
            "        if media.lower() == 'playback stream':\n" +
            "            media = ''\n" +
            "        sidx = inp.get('sink')\n" +
            "        apps.append({\n" +
            "            'index': inp.get('index'),\n" +
            "            'app': app,\n" +
            "            'media': media,\n" +
            "            'mute': bool(inp.get('mute', False)),\n" +
            "            'sinkIndex': sidx,\n" +
            "            'sinkLabel': sink_label.get(sidx, 'Audio')\n" +
            "        })\n" +
            "    apps.sort(key=lambda x: x['app'].lower())\n" +
            "    print(json.dumps({'unavail': unavail, 'avail': avail, 'apps': apps}))\n" +
            "except Exception:\n" +
            "    print(json.dumps({'unavail': {}, 'avail': [], 'apps': []}))\n"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text)
                    root.unavailableNames = data.unavail || {}
                    root.availableSinks = data.avail || []
                    root.appStreams = data.apps || []
                } catch (e) {}
            }
        }
    }

    readonly property var sinks: {
        return Pipewire.nodes.values
            .filter(n => {
                if (!n || !n.isSink || n.isStream) return false
                const isDef = Pipewire.defaultAudioSink !== null && n.id === Pipewire.defaultAudioSink.id
                if (!isDef && root.unavailableNames[n.name]) return false
                return true
            })
            .sort((a, b) => {
                const da = Pipewire.defaultAudioSink && a.id === Pipewire.defaultAudioSink.id ? 0 : 1
                const db = Pipewire.defaultAudioSink && b.id === Pipewire.defaultAudioSink.id ? 0 : 1
                if (da !== db) return da - db
                return prettyName(a).localeCompare(prettyName(b))
            })
    }

    function prettyName(node) {
        if (!node) return I18n.tr("Audio")
        let raw = (node.nickname || node.description || node.name || "").trim()
        raw = raw.replace(/^.*On-Package HD Audio\s*/i, "")
        raw = raw.replace(/^HDMI\s*\/\s*DisplayPort\s*(\d+)\s*Output.*$/i, "HDMI $1")
        if (/^Headphones$/i.test(raw)) return I18n.tr("Audífonos")
        if (/^Speaker(s)?$/i.test(raw)) return I18n.tr("Altavoces")
        return raw || I18n.tr("Audio")
    }

    function subLabel(node) {
        const desc = (node.description || node.name || "").toLowerCase()
        if (desc.indexOf("hdmi") !== -1 || desc.indexOf("displayport") !== -1) return I18n.tr("Salida digital HDMI")
        if (desc.indexOf("bluez") !== -1) return "Bluetooth"
        if (desc.indexOf("headphone") !== -1) return I18n.tr("Jack 3.5 mm")
        if (desc.indexOf("speaker") !== -1) return I18n.tr("Integrado")
        return I18n.tr("Salida de audio")
    }

    function iconFor(node) {
        const desc = (node.description || node.name || "").toLowerCase()
        if (desc.indexOf("hdmi") !== -1 || desc.indexOf("displayport") !== -1) return "display"
        if (desc.indexOf("bluez") !== -1) return "bluetooth"
        return "volume"
    }

    function selectSink(node) {
        if (!node) return
        Quickshell.execDetached(["wpctl", "set-default", String(node.id)])
        refreshLater.restart()
    }

    function toggleAppMute(stream) {
        if (!stream) return
        Quickshell.execDetached(["pactl", "set-sink-input-mute", String(stream.index), "toggle"])
        refreshLater.restart()
    }

    function cycleAppSink(stream) {
        if (!stream || root.availableSinks.length < 2) return
        const curIdx = root.availableSinks.findIndex(s => s.index === stream.sinkIndex)
        const next = root.availableSinks[(curIdx + 1) % root.availableSinks.length]
        if (!next) return
        Quickshell.execDetached(["pactl", "move-sink-input", String(stream.index), String(next.index)])
        refreshLater.restart()
    }

    PwObjectTracker { objects: root.sinks }

    Column {
        id: col
        width: parent.width
        spacing: Theme.space3

        // Cabecera: botón atrás y título.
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
                text: I18n.tr("Audio")
                color: Theme.textPrimary
                font.family: Theme.font; font.pixelSize: Theme.fontHeading; font.weight: Font.DemiBold
            }
        }

        // Contenido desplazable: Salida principal + Aplicaciones activas.
        Flickable {
            id: flick
            width: parent.width
            height: Math.min(Math.max(list.implicitHeight, 64), 400)
            contentHeight: list.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height + 1

            Column {
                id: list
                width: flick.width
                spacing: 4

                Text {
                    leftPadding: 6; bottomPadding: 2
                    text: I18n.tr("Salida principal")
                    color: Theme.textSecondary
                    font.family: Theme.font; font.pixelSize: Theme.fontCaption; font.weight: Font.DemiBold
                }

                Text {
                    visible: root.sinks.length === 0
                    width: list.width; height: 52
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: I18n.tr("No se encontraron salidas de audio")
                    color: Theme.textSecondary
                    font.family: Theme.font; font.pixelSize: Theme.fontCaption
                }

                Repeater {
                    model: root.sinks
                    delegate: Rectangle {
                        id: sRow
                        required property PwNode modelData
                        readonly property bool isCurrent: Pipewire.defaultAudioSink !== null && modelData.id === Pipewire.defaultAudioSink.id
                        readonly property int volPct: modelData.audio ? Math.round(modelData.audio.volume * 100) : 0

                        width: list.width; height: 50; radius: 14
                        color: sMouse.containsMouse ? Theme.hover : Theme.surface
                        Behavior on color { ColorAnimation { duration: Theme.durMicro } }

                        Rectangle {
                            id: sIcon
                            x: 8; anchors.verticalCenter: parent.verticalCenter
                            width: 34; height: 34; radius: 17
                            color: sRow.isCurrent ? Theme.fill : Theme.field
                            Behavior on color { ColorAnimation { duration: Theme.durFast } }
                            Icon {
                                anchors.centerIn: parent
                                name: root.iconFor(sRow.modelData)
                                size: 16
                                tone: sRow.isCurrent ? "white" : "gray"
                            }
                        }

                        Column {
                            anchors.left: sIcon.right; anchors.leftMargin: 10
                            anchors.right: sRight.left; anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: root.prettyName(sRow.modelData)
                                color: Theme.textPrimary
                                font.family: Theme.font; font.pixelSize: Theme.fontLabel
                                font.weight: sRow.isCurrent ? Font.DemiBold : Font.Normal
                            }
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: root.subLabel(sRow.modelData)
                                color: Theme.textSecondary
                                font.family: Theme.font; font.pixelSize: Theme.fontTiny
                            }
                        }

                        Row {
                            id: sRight
                            anchors.right: parent.right; anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            Text {
                                text: sRow.volPct + "%"
                                color: Theme.textSecondary
                                font.family: Theme.font; font.pixelSize: Theme.fontTiny
                                font.features: { "tnum": 1 }
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Icon {
                                visible: sRow.isCurrent
                                name: "check"; size: 14
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: sMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectSink(sRow.modelData)
                        }
                    }
                }

                // Sección por aplicación: silenciar o cambiar salida individual.
                Item { visible: root.appStreams.length > 0; width: 1; height: 8 }
                Text {
                    visible: root.appStreams.length > 0
                    leftPadding: 6; bottomPadding: 2
                    text: I18n.tr("Aplicaciones")
                    color: Theme.textSecondary
                    font.family: Theme.font; font.pixelSize: Theme.fontCaption; font.weight: Font.DemiBold
                }

                Repeater {
                    model: root.appStreams
                    delegate: Rectangle {
                        id: aRow
                        required property var modelData
                        width: list.width; height: 48; radius: 14
                        color: Theme.surface

                        // Botón circular para silenciar/activar solo esta aplicación.
                        Rectangle {
                            id: aMuteBtn
                            x: 8; anchors.verticalCenter: parent.verticalCenter
                            width: 32; height: 32; radius: 16
                            color: aRow.modelData.mute ? Theme.field : (amMa.containsMouse ? Theme.hover : Theme.fill)
                            Behavior on color { ColorAnimation { duration: Theme.durFast } }
                            Icon {
                                anchors.centerIn: parent
                                name: aRow.modelData.mute ? "mute" : "volume"
                                size: 15
                                tone: aRow.modelData.mute ? "gray" : "white"
                            }
                            MouseArea {
                                id: amMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleAppMute(aRow.modelData)
                            }
                        }

                        Column {
                            anchors.left: aMuteBtn.right; anchors.leftMargin: 10
                            anchors.right: routeChip.left; anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: aRow.modelData.app
                                color: aRow.modelData.mute ? Theme.textSecondary : Theme.textPrimary
                                font.family: Theme.font; font.pixelSize: Theme.fontLabel
                                font.weight: Font.Medium
                            }
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: aRow.modelData.mute ? I18n.tr("Silenciada") : (aRow.modelData.media || I18n.tr("Sonando"))
                                color: Theme.textSecondary
                                font.family: Theme.font; font.pixelSize: Theme.fontTiny
                            }
                        }

                        // Chip de salida: un clic mueve esta app a la siguiente salida conectada.
                        Rectangle {
                            id: routeChip
                            anchors.right: parent.right; anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(routeLbl.implicitWidth + 20, 120)
                            height: 28; radius: 14
                            color: rcMa.containsMouse && root.availableSinks.length > 1 ? Theme.hover : Theme.field
                            Behavior on color { ColorAnimation { duration: Theme.durMicro } }
                            Text {
                                id: routeLbl
                                anchors.centerIn: parent
                                width: parent.width - 14
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: aRow.modelData.sinkLabel
                                color: Theme.textPrimary
                                font.family: Theme.font; font.pixelSize: Theme.fontTiny; font.weight: Font.Medium
                            }
                            MouseArea {
                                id: rcMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: root.availableSinks.length > 1 ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: root.cycleAppSink(aRow.modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
