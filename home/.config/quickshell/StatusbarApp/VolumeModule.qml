import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.CustomTheme

// Shows the default output sink's volume next to a speaker icon.
//   • left click / Return   → open the sound panel
//   • right click           → mute; right click again restores the level
//   • mouse wheel (hovered)  → raise/lower the volume in 5% steps
//   • Up / Down arrows (keyboard-focused) → raise/lower the volume
// Panel: volume slider + mute switch, list of output devices (click = make it
// the default for everything; WirePlumber moves all streams along, see
// wireplumber.conf.d/51-ein-ausgabegeraet.conf) and a shortcut to pavucontrol.
// Volume and mute come from the Pipewire service; PwObjectTracker keeps the
// sink's audio properties bound while this module is alive.
Rectangle {
    id: volume

    // The system default output sink (speakers/headphones).
    readonly property PwNode sink: Pipewire.defaultAudioSink
    // The sink's audio binding is only valid once the node is ready and is an
    // audio node; guard every access against it being null.
    readonly property bool ready: sink !== null && sink.ready && sink.audio !== null
    // Current volume as a 0.0–1.0 fraction and its rounded percentage.
    readonly property real level: ready ? sink.audio.volume : 0
    readonly property bool muted: ready ? sink.audio.muted : false
    readonly property int percent: muted ? 0 : Math.round(level * 100)

    // All hardware output devices (no app streams), sorted by name.
    readonly property var outputs: Pipewire.nodes.values
        .filter(n => n.isSink && !n.isStream && n.audio !== null)
        .sort((a, b) => nodeLabel(a).localeCompare(nodeLabel(b)))

    // How much one wheel notch / arrow press changes the volume.
    readonly property real stepSize: 0.05

    // Set by the keyboard navigation in StatusbarWindow.
    property bool focused: false
    property bool menuOpen: false

    readonly property bool active: mouseArea.containsMouse || volume.focused || volume.menuOpen

    // Keep the sink's audio (volume/muted) properties live and writable.
    PwObjectTracker { objects: sink !== null ? [sink] : [] }

    function nodeLabel(n) { return n.description || n.nickname || n.name }

    // Set the volume to an absolute fraction, unmuting first so a scroll/arrow
    // while muted brings the sound back.
    function setVolume(v: real): void {
        if (!ready)
            return
        sink.audio.muted = false
        sink.audio.volume = Math.max(0, Math.min(1, v))
    }

    // Raise (dir > 0) or lower (dir < 0) the volume by one step. Called by the
    // mouse wheel and by the Up/Down keys when this module is keyboard-focused.
    function step(dir: int): void {
        setVolume(level + dir * stepSize)
    }

    // Right click: toggle mute. Pipewire keeps the volume value while muted, so
    // un-muting restores exactly the level from before.
    function toggleMute(): void {
        if (ready)
            sink.audio.muted = !sink.audio.muted
    }

    // Left click / keyboard Return: open or close the sound panel.
    function activate(): void { menuOpen = !menuOpen }

    function useOutput(n): void { Pipewire.preferredDefaultAudioSink = n }

    // qs ipc call volume toggle — e.g. for a Hyprland keybinding.
    property bool ipcEnabled: true
    IpcHandler {
        enabled: volume.ipcEnabled
        target: "volume"
        function toggle(): void { volume.activate() }
    }

    implicitWidth: row.implicitWidth + 6
    implicitHeight: 30
    radius: 15

    // Same accent-filled highlight as the other modules on hover/selection.
    color: active ? Theme.primary : "transparent"

    // Fade the accent circle in/out like BarButton does.
    Behavior on color {
        ColorAnimation { duration: 500; easing.type: Easing.OutQuint }
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 4

        Image {
            Layout.alignment: Qt.AlignVCenter
            source: volume.percent <= 0
                ? "../shared/icons/volume-muted.svg"
                : "../shared/icons/volume.svg"
            sourceSize.width: 18
            sourceSize.height: 18
            width: 18
            height: 18
            fillMode: Image.PreserveAspectFit
            layer.enabled: true
            layer.effect: MultiEffect {
                colorization: 1.0
                colorizationColor: volume.active ? Theme.background : Theme.primary
                Behavior on colorizationColor {
                    ColorAnimation { duration: 500; easing.type: Easing.OutQuint }
                }
            }
        }

        Text {
            Layout.alignment: Qt.AlignVCenter
            text: volume.percent + "%"
            color: volume.active ? Theme.background : Theme.primary
            font.family: Theme.fontFamily
            font.pixelSize: 14
            font.bold: true
            Behavior on color {
                ColorAnimation { duration: 500; easing.type: Easing.OutQuint }
            }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                volume.toggleMute()
            else
                volume.activate()
        }
        onWheel: wheel => volume.step(wheel.angleDelta.y > 0 ? 1 : -1)
    }

    // ==========================================
    // PANEL
    // ==========================================
    component Icon: Image {
        id: ic
        property color tint: Theme.primary
        width: 16; height: 16
        sourceSize.width: width; sourceSize.height: height
        fillMode: Image.PreserveAspectFit
        layer.enabled: true
        layer.effect: MultiEffect { colorization: 1.0; colorizationColor: ic.tint }
    }

    component SectionTitle: Text {
        color: Theme.on_surface_variant
        font.family: Theme.fontFamily
        font.pixelSize: 11
        font.letterSpacing: 1
    }

    // One row per output device.
    component OutputRow: Rectangle {
        id: orow
        required property var modelData
        readonly property var node: modelData
        readonly property bool current: volume.sink !== null && node.id === volume.sink.id
        Layout.fillWidth: true
        implicitHeight: 38
        radius: 8
        color: current ? Theme.primary_container
             : outMouse.containsMouse ? Theme.surface_container_high : "transparent"
        Behavior on color { ColorAnimation { duration: 150 } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 10

            Icon {
                source: "../shared/icons/volume.svg"
                width: 18; height: 18
                tint: orow.current ? Theme.on_primary_container : Theme.primary
            }
            Text {
                Layout.fillWidth: true
                text: volume.nodeLabel(orow.node)
                elide: Text.ElideRight
                color: orow.current ? Theme.on_primary_container : Theme.on_surface
                font.family: Theme.fontFamily
                font.pixelSize: 14
                font.bold: orow.current
            }
            Icon {
                visible: orow.current
                source: "../shared/icons/check.svg"
                tint: Theme.on_primary_container
            }
        }

        MouseArea {
            id: outMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (!orow.current) volume.useOutput(orow.node)
        }
    }

    PopupWindow {
        id: popup
        anchor.item: volume
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
        anchor.margins.top: 10
        visible: volume.menuOpen
        color: "transparent"
        implicitWidth: 320
        implicitHeight: panel.implicitHeight + 24

        HyprlandFocusGrab {
            windows: [popup]
            active: volume.menuOpen
            onCleared: volume.menuOpen = false
        }

        onVisibleChanged: if (visible) keyScope.forceActiveFocus()

        FocusScope {
            id: keyScope
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: volume.menuOpen = false
            Keys.onLeftPressed: volume.step(-1)
            Keys.onRightPressed: volume.step(1)
            Keys.onUpPressed: volume.step(1)
            Keys.onDownPressed: volume.step(-1)
            Keys.onSpacePressed: volume.toggleMute()
        }

        Rectangle {
            anchors.fill: parent
            radius: 14
            color: Theme.background
            border.color: Theme.primary
            border.width: 1
        }

        ColumnLayout {
            id: panel
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            // ---- header ----
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Icon {
                    source: volume.percent <= 0 ? "../shared/icons/volume-muted.svg" : "../shared/icons/volume.svg"
                    width: 20; height: 20
                }
                Text {
                    Layout.fillWidth: true
                    text: "Sound"
                    color: Theme.on_surface
                    font.family: Theme.fontFamily
                    font.pixelSize: 17
                    font.bold: true
                }

                // sound on/off (mute) switch
                Rectangle {
                    id: muteSwitch
                    visible: volume.ready
                    implicitWidth: 44; implicitHeight: 24; radius: 12
                    readonly property bool on: !volume.muted
                    color: on ? Theme.primary : Theme.surface_container_highest
                    border.width: on ? 0 : 1
                    border.color: Theme.outline
                    Behavior on color { ColorAnimation { duration: 200 } }
                    Rectangle {
                        width: 18; height: 18; radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        x: muteSwitch.on ? muteSwitch.width - width - 3 : 3
                        color: muteSwitch.on ? Theme.background : Theme.outline
                        Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: volume.toggleMute()
                    }
                }
            }

            // ---- volume slider ----
            RowLayout {
                Layout.fillWidth: true
                visible: volume.ready
                spacing: 10

                Item {
                    id: slider
                    Layout.fillWidth: true
                    implicitHeight: 24
                    readonly property real shown: volume.muted ? 0 : volume.level

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 6
                        radius: 3
                        color: Theme.surface_container_highest
                        Rectangle {
                            width: slider.shown * parent.width
                            height: parent.height
                            radius: 3
                            color: Theme.primary
                        }
                    }
                    Rectangle {
                        width: 16; height: 16; radius: 8
                        anchors.verticalCenter: parent.verticalCenter
                        x: slider.shown * (slider.width - width)
                        color: sliderMouse.pressed ? Theme.background : Theme.primary
                        border.color: Theme.primary
                        border.width: 2
                    }
                    MouseArea {
                        id: sliderMouse
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        function apply(x) { volume.setVolume(x / width) }
                        onPressed: mouse => apply(mouse.x)
                        onPositionChanged: mouse => { if (pressed) apply(mouse.x) }
                        onWheel: wheel => volume.step(wheel.angleDelta.y > 0 ? 1 : -1)
                    }
                }
                Text {
                    Layout.preferredWidth: 40
                    horizontalAlignment: Text.AlignRight
                    text: volume.percent + " %"
                    color: Theme.on_surface
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                }
            }

            // ---- output devices ----
            SectionTitle { text: "OUTPUT"; Layout.topMargin: 4 }
            Text {
                visible: volume.outputs.length === 0
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: "No output devices"
                color: Theme.on_surface_variant
                font.family: Theme.fontFamily
                font.pixelSize: 13
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Repeater {
                    model: volume.outputs
                    delegate: OutputRow {}
                }
            }

            // ---- footer ----
            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.outline_variant }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 32
                radius: 8
                color: settingsMouse.containsMouse ? Theme.surface_container_high : "transparent"
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    spacing: 10
                    Icon { source: "../shared/icons/settings.svg" }
                    Text {
                        Layout.fillWidth: true
                        text: "Sound settings"
                        color: Theme.on_surface
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                    }
                }
                MouseArea {
                    id: settingsMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        volume.menuOpen = false
                        Quickshell.execDetached(["pavucontrol"])
                    }
                }
            }
        }
    }
}
