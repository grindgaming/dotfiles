import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.CustomTheme

// Eigenes Modul: LAN-Status (Bildschirm mit Stecker, wie unter Windows).
// Gegenstück zum Wi-Fi-Modul, es ist immer genau eins von beiden zu sehen:
//   • LAN verbunden                    → Symbol „Bildschirm + Stecker“
//   • kein WLAN-Adapter und offline    → dasselbe Symbol mit Kreuz
//   • sonst (WLAN-Rechner ohne Kabel)  → ausgeblendet, das Wi-Fi-Modul zeigt den Stand
// „Offline“ heißt auch: Kabel steckt, aber NetworkManager sieht kein Internet
// (Konnektivität none/limited). Daten aus nmcli, live über `nmcli monitor`.
//   • Linksklick / Return → Netzwerkeinstellungen (nm-connection-editor)
Rectangle {
    id: lan

    property bool hasWifiDevice: true
    property bool wired: false
    property string connectivity: "full"   // full, limited, portal, none, unknown

    property bool focused: false
    readonly property bool online: wired && connectivity !== "none" && connectivity !== "limited"
    readonly property bool collapsed: !wired && hasWifiDevice
    readonly property bool active: mouseArea.containsMouse || focused

    function activate(): void {
        Quickshell.execDetached(["nm-connection-editor"])
    }

    function parseState(text) {
        let lines = text.split("\n")
        lan.connectivity = (lines[0] || "").trim() || "unknown"
        let hasWifi = false, wired = false
        for (let i = 1; i < lines.length; i++) {
            let f = lines[i].split(":")      // TYPE:STATE
            if (f[0] === "wifi") hasWifi = true
            if (f[0] === "ethernet" && (f[1] || "").startsWith("connected")) wired = true
        }
        lan.hasWifiDevice = hasWifi
        lan.wired = wired
    }

    function refresh(): void {
        if (!stateProc.running) stateProc.running = true
    }

    Process {
        id: stateProc
        command: ["sh", "-c", "nmcli -t -f CONNECTIVITY g; nmcli -t -f TYPE,STATE dev"]
        stdout: StdioCollector { onStreamFinished: lan.parseState(text) }
    }

    // Live updates: any NetworkManager event triggers a (debounced) refresh.
    Process {
        id: monitorProc
        running: true
        command: ["nmcli", "monitor"]
        stdout: SplitParser { onRead: debounce.restart() }
        onExited: monitorRestart.start()
    }
    Timer { id: monitorRestart; interval: 5000; onTriggered: monitorProc.running = true }
    Timer { id: debounce; interval: 300; onTriggered: lan.refresh() }
    // Connectivity changes (router down) don't always show up in the monitor.
    Timer { interval: 30000; running: true; repeat: true; onTriggered: lan.refresh() }
    Component.onCompleted: refresh()

    visible: !collapsed
    implicitWidth: collapsed ? 0 : 30
    implicitHeight: 30
    radius: 15
    color: active ? Theme.primary : "transparent"
    Behavior on color { ColorAnimation { duration: 500; easing.type: Easing.OutQuint } }

    Image {
        anchors.centerIn: parent
        source: lan.online ? "../shared/icons/lan.svg" : "../shared/icons/lan-off.svg"
        width: 18; height: 18
        sourceSize.width: 18; sourceSize.height: 18
        opacity: (!lan.online && !lan.active) ? 0.6 : 1
        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: 1.0
            colorizationColor: lan.active ? Theme.background : Theme.primary
            Behavior on colorizationColor { ColorAnimation { duration: 500; easing.type: Easing.OutQuint } }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: lan.activate()
    }
}
