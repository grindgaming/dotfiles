import Quickshell
import QtQuick

// Burger menu -> toggles the ML4W sidebar via IPC.
BarButton {
    iconSrc: "../shared/icons/menu.svg"
    onClicked: {
        Quickshell.execDetached(["qs", "ipc", "call", "sidebar", "toggle"])
    }
}
