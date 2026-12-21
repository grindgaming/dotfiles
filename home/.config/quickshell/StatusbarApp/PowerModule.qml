import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.CustomTheme

// Ausknopf: öffnet das Power-Menü als Popup direkt unter der Leiste (gleicher
// Aufbau wie VolumeModule). Das seitliche Menü (PowerApp) bleibt für das
// Tastenkürzel "qs ipc call power toggle" bestehen.
// Bedienung: Maus oder Pfeiltasten + Return, Escape schließt.
BarButton {
    id: power

    property bool menuOpen: false
    property int selectedIndex: -1

    readonly property var actions: [
        { "label": "Sperren",        "icon": "../shared/icons/lock.svg",    "arg": "-l" },
        { "label": "Bereitschaft",   "icon": "../shared/icons/suspend.svg", "arg": "-s" },
        { "label": "Abmelden",       "icon": "../shared/icons/logout.svg",  "arg": "-e" },
        { "label": "Neu starten",    "icon": "../shared/icons/reboot.svg",  "arg": "-r" },
        { "label": "Herunterfahren", "icon": "../shared/icons/power.svg",   "arg": "-p" }
    ]

    iconSrc: "../shared/icons/power.svg"
    onClicked: menuOpen = !menuOpen
    onMenuOpenChanged: selectedIndex = -1

    function run(index: int): void {
        if (index < 0 || index >= actions.length)
            return
        let arg = actions[index].arg
        menuOpen = false
        Quickshell.execDetached([Quickshell.env("HOME") + "/.config/ml4w/scripts/ml4w-power", arg])
    }

    PopupWindow {
        id: popup
        anchor.item: power
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
        // Negativer Rand unten vergrößert den Ankerbereich: Popup beginnt unter der Leiste.
        anchor.margins.bottom: -14
        visible: power.menuOpen
        color: "transparent"
        implicitWidth: 210
        implicitHeight: panel.implicitHeight + 24

        HyprlandFocusGrab {
            windows: [popup]
            active: power.menuOpen
            onCleared: power.menuOpen = false
        }

        onVisibleChanged: if (visible) keyScope.forceActiveFocus()

        FocusScope {
            id: keyScope
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: power.menuOpen = false
            Keys.onUpPressed: power.selectedIndex = power.selectedIndex <= 0
                ? power.actions.length - 1 : power.selectedIndex - 1
            Keys.onDownPressed: power.selectedIndex = (power.selectedIndex + 1) % power.actions.length
            Keys.onReturnPressed: power.run(power.selectedIndex)
            Keys.onEnterPressed: power.run(power.selectedIndex)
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
            spacing: 4

            Repeater {
                model: power.actions
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool highlighted: rowMouse.containsMouse || power.selectedIndex === index
                    Layout.fillWidth: true
                    implicitHeight: 40
                    radius: 8
                    color: highlighted ? Theme.primary : "transparent"
                    Behavior on color { ColorAnimation { duration: 150 } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 12

                        Image {
                            source: row.modelData.icon
                            sourceSize.width: 18
                            sourceSize.height: 18
                            fillMode: Image.PreserveAspectFit
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                colorization: 1.0
                                colorizationColor: row.highlighted ? Theme.background : Theme.primary
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            text: row.modelData.label
                            color: row.highlighted ? Theme.background : Theme.on_surface
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: power.run(row.index)
                    }
                }
            }
        }
    }
}
