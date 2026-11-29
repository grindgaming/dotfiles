import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Bluetooth
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.CustomTheme

// Bluetooth status icon + themed device popup (same look as WifiModule).
// Backed by Quickshell.Bluetooth (BlueZ over D-Bus), updates live.
//   • left click / Return → open the Bluetooth panel
//   • right click         → toggle the adapter on/off
// Panel: power switch, scan, paired devices (click = connect / disconnect,
// right click = forget), found devices (click = pair, trust and connect)
// and a shortcut to blueman-manager for advanced settings.
// PIN/confirmation dialogs come from blueman-applet (runs as agent, its tray
// icon is disabled in ml4w-autostart).
Rectangle {
    id: bt

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null
    readonly property bool powered: available && adapter.enabled
    readonly property bool scanning: available && adapter.discovering

    readonly property var allDevices: available ? adapter.devices.values : []
    readonly property var pairedDevices: allDevices
        .filter(d => d.paired || d.bonded)
        .sort((a, b) => (b.connected - a.connected) || deviceLabel(a).localeCompare(deviceLabel(b)))
    readonly property var otherDevices: allDevices
        .filter(d => !d.paired && !d.bonded && d.name && d.name !== d.address.replace(/:/g, "-"))
        .sort((a, b) => deviceLabel(a).localeCompare(deviceLabel(b)))
    readonly property var connectedDevices: pairedDevices.filter(d => d.connected)
    readonly property bool connected: connectedDevices.length > 0

    // ---- UI state ----
    property bool menuOpen: false
    property bool focused: false
    property string statusText: ""
    property bool statusError: false

    readonly property bool active: mouseArea.containsMouse || focused || menuOpen

    function deviceLabel(d) { return d.name || d.deviceName || d.address }

    function barIcon() {
        if (!powered) return "../shared/icons/bluetooth-off.svg"
        if (connected) return "../shared/icons/bluetooth-connected.svg"
        return "../shared/icons/bluetooth.svg"
    }

    function activate(): void { menuOpen = !menuOpen }

    function setPower(on): void {
        if (!available) return
        // Adapter may be soft-blocked by rfkill; unblock before powering on.
        if (on) Quickshell.execDetached(["rfkill", "unblock", "bluetooth"])
        adapter.enabled = on
    }

    function setScan(on): void {
        if (!powered) return
        adapter.discovering = on
    }

    function clickDevice(d): void {
        bt.statusError = false
        bt.statusText = ""
        if (d.connected) {
            d.disconnect()
        } else if (d.paired || d.bonded) {
            bt.statusText = "Connecting to " + deviceLabel(d) + "…"
            d.connect()
        } else {
            bt.statusText = "Pairing with " + deviceLabel(d) + "…"
            d.trusted = true
            d.pair()
        }
    }

    // Clear the "Connecting/Pairing…" note once something changes.
    Connections {
        target: bt
        function onConnectedDevicesChanged() { if (!bt.statusError) bt.statusText = "" }
        function onPairedDevicesChanged() { if (!bt.statusError) bt.statusText = "" }
    }

    // Scan while the panel is open, stop when it closes.
    onMenuOpenChanged: {
        if (menuOpen) setScan(true)
        else if (scanning) setScan(false)
        if (!menuOpen) { statusText = ""; statusError = false }
    }

    // A freshly paired device: connect it right away.
    Instantiator {
        model: bt.allDevices
        delegate: Connections {
            required property var modelData
            target: modelData
            function onPairedChanged() {
                if (modelData.paired && !modelData.connected) modelData.connect()
            }
        }
    }

    // qs ipc call bluetooth toggle — e.g. for a Hyprland keybinding.
    property bool ipcEnabled: true
    IpcHandler {
        enabled: bt.ipcEnabled
        target: "bluetooth"
        function toggle(): void { bt.activate() }
    }

    // ==========================================
    // BAR ICON
    // ==========================================
    implicitWidth: 30
    implicitHeight: 30
    radius: 15
    color: active ? Theme.primary : "transparent"
    Behavior on color { ColorAnimation { duration: 500; easing.type: Easing.OutQuint } }

    Image {
        anchors.centerIn: parent
        source: bt.barIcon()
        width: 18; height: 18
        sourceSize.width: 18; sourceSize.height: 18
        opacity: (!bt.powered && !bt.active) ? 0.6 : 1
        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: 1.0
            colorizationColor: bt.active ? Theme.background : Theme.primary
            Behavior on colorizationColor { ColorAnimation { duration: 500; easing.type: Easing.OutQuint } }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) bt.setPower(!bt.powered)
            else bt.activate()
        }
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

    // One row per device.
    component DeviceRow: Rectangle {
        id: row
        required property var modelData
        readonly property var dev: modelData
        readonly property bool busy: dev.pairing
            || dev.state === BluetoothDeviceState.Connecting
            || dev.state === BluetoothDeviceState.Disconnecting
        Layout.fillWidth: true
        implicitHeight: 42
        radius: 8
        color: dev.connected ? Theme.primary_container
             : rowMouse.containsMouse ? Theme.surface_container_high : "transparent"
        Behavior on color { ColorAnimation { duration: 150 } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 10

            Icon {
                source: row.dev.connected ? "../shared/icons/bluetooth-connected.svg" : "../shared/icons/bluetooth.svg"
                width: 18; height: 18
                tint: row.dev.connected ? Theme.on_primary_container : Theme.primary
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Text {
                    Layout.fillWidth: true
                    text: bt.deviceLabel(row.dev)
                    elide: Text.ElideRight
                    color: row.dev.connected ? Theme.on_primary_container : Theme.on_surface
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    font.bold: row.dev.connected
                }
                Text {
                    visible: text !== ""
                    text: row.busy ? (row.dev.pairing ? "Pairing…"
                                     : row.dev.state === BluetoothDeviceState.Connecting ? "Connecting…" : "Disconnecting…")
                        : row.dev.connected ? "Connected" : ""
                    color: row.dev.connected ? Theme.on_primary_container : Theme.primary
                    opacity: 0.8
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }
            }
            Text {
                visible: row.dev.batteryAvailable
                text: Math.round(row.dev.battery * 100) + " %"
                color: row.dev.connected ? Theme.on_primary_container : Theme.on_surface_variant
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }
        }

        MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (row.busy) return
                if (mouse.button === Qt.RightButton && (row.dev.paired || row.dev.bonded))
                    row.dev.forget()
                else
                    bt.clickDevice(row.dev)
            }
        }
    }

    PopupWindow {
        id: popup
        anchor.item: bt
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
        anchor.margins.top: 10
        anchor.rect.x: bt.width / 2 - popup.width / 2
        visible: bt.menuOpen
        color: "transparent"
        implicitWidth: 340
        implicitHeight: panel.implicitHeight + 24

        HyprlandFocusGrab {
            windows: [popup]
            active: bt.menuOpen
            onCleared: bt.menuOpen = false
        }

        onVisibleChanged: if (visible) keyScope.forceActiveFocus()

        FocusScope {
            id: keyScope
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: bt.menuOpen = false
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
                    source: bt.powered ? "../shared/icons/bluetooth.svg" : "../shared/icons/bluetooth-off.svg"
                    width: 20; height: 20
                }
                Text {
                    Layout.fillWidth: true
                    text: "Bluetooth"
                    color: Theme.on_surface
                    font.family: Theme.fontFamily
                    font.pixelSize: 17
                    font.bold: true
                }

                // scan on/off
                Rectangle {
                    visible: bt.powered
                    implicitWidth: 28; implicitHeight: 28; radius: 14
                    color: scanMouse.containsMouse ? Theme.surface_container_high : "transparent"
                    Icon {
                        id: scanIcon
                        anchors.centerIn: parent
                        source: "../shared/icons/refresh.svg"
                        RotationAnimation on rotation {
                            running: bt.scanning
                            from: 0; to: 360; duration: 900
                            loops: Animation.Infinite
                            onRunningChanged: if (!running) scanIcon.rotation = 0
                        }
                    }
                    MouseArea {
                        id: scanMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: bt.setScan(!bt.scanning)
                    }
                }

                // power switch
                Rectangle {
                    visible: bt.available
                    implicitWidth: 44; implicitHeight: 24; radius: 12
                    color: bt.powered ? Theme.primary : Theme.surface_container_highest
                    border.width: bt.powered ? 0 : 1
                    border.color: Theme.outline
                    Behavior on color { ColorAnimation { duration: 200 } }
                    Rectangle {
                        width: 18; height: 18; radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        x: bt.powered ? parent.width - width - 3 : 3
                        color: bt.powered ? Theme.background : Theme.outline
                        Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: bt.setPower(!bt.powered)
                    }
                }
            }

            // ---- off / missing ----
            Text {
                Layout.fillWidth: true
                Layout.topMargin: 12
                Layout.bottomMargin: 12
                visible: !bt.powered
                horizontalAlignment: Text.AlignHCenter
                text: bt.available ? "Bluetooth is turned off" : "No Bluetooth adapter found"
                color: Theme.on_surface_variant
                font.family: Theme.fontFamily
                font.pixelSize: 13
            }

            Flickable {
                id: listFlick
                Layout.fillWidth: true
                visible: bt.powered
                implicitHeight: Math.min(devColumn.implicitHeight, 360)
                contentHeight: devColumn.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: devColumn
                    width: listFlick.width
                    spacing: 2

                    // ---- paired devices ----
                    SectionTitle { text: "PAIRED DEVICES" }
                    Text {
                        visible: bt.pairedDevices.length === 0
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        Layout.bottomMargin: 6
                        horizontalAlignment: Text.AlignHCenter
                        text: "No paired devices"
                        color: Theme.on_surface_variant
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                    }
                    Repeater {
                        model: bt.pairedDevices
                        delegate: DeviceRow {}
                    }

                    // ---- other devices ----
                    SectionTitle { text: "AVAILABLE DEVICES"; Layout.topMargin: 10 }
                    Text {
                        visible: bt.otherDevices.length === 0
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        Layout.bottomMargin: 6
                        horizontalAlignment: Text.AlignHCenter
                        text: bt.scanning ? "Searching…" : "No devices found"
                        color: Theme.on_surface_variant
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                    }
                    Repeater {
                        model: bt.otherDevices
                        delegate: DeviceRow {}
                    }
                }
            }

            // ---- status ----
            Text {
                Layout.fillWidth: true
                visible: bt.statusText !== ""
                text: bt.statusText
                wrapMode: Text.Wrap
                color: bt.statusError ? Theme.error : Theme.primary
                font.family: Theme.fontFamily
                font.pixelSize: 12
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
                        text: "Bluetooth settings"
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
                        bt.menuOpen = false
                        Quickshell.execDetached(["blueman-manager"])
                    }
                }
            }
        }
    }
}
