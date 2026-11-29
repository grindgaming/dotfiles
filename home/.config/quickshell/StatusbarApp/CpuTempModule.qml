import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.CustomTheme

// CPU-Temperatur. Sucht den CPU-Sensor unter /sys/class/hwmon (AMD: k10temp,
// zenpower; Intel: coretemp; ARM: cpu_thermal) und liest temp1_input alle
// 3 Sekunden. Ohne passenden Sensor blendet sich das Modul aus.
// Ab 80 °C wird der Wert rot.
Rectangle {
    id: cputemp
    property string sensorPath: ""
    property int celsius: 0
    readonly property bool collapsed: sensorPath === ""
    readonly property bool hot: celsius >= 80
    readonly property bool active: false

    Process {
        id: detectProc
        command: ["sh", "-c", "for h in /sys/class/hwmon/hwmon*; do case \"$(cat $h/name 2>/dev/null)\" in k10temp|zenpower|coretemp|cpu_thermal) [ -r $h/temp1_input ] && { echo $h/temp1_input; exit; } ;; esac; done"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: cputemp.sensorPath = this.text.trim()
        }
    }

    FileView {
        id: tempFile
        path: cputemp.sensorPath
        blockLoading: true
        onLoaded: {
            let v = parseInt(text().trim())
            if (!isNaN(v)) cputemp.celsius = Math.round(v / 1000)
        }
    }

    Timer {
        interval: 3000
        running: !cputemp.collapsed
        repeat: true
        triggeredOnStart: true
        onTriggered: tempFile.reload()
    }

    visible: !collapsed
    implicitWidth: collapsed ? 0 : row.implicitWidth + 6
    implicitHeight: 30
    radius: 15
    color: "transparent"

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 4

        Image {
            Layout.alignment: Qt.AlignVCenter
            source: "../shared/icons/thermometer.svg"
            sourceSize.width: 18
            sourceSize.height: 18
            width: 18
            height: 18
            fillMode: Image.PreserveAspectFit
            layer.enabled: true
            layer.effect: MultiEffect {
                colorization: 1.0
                colorizationColor: cputemp.hot ? Theme.error : Theme.primary
            }
        }

        Text {
            Layout.alignment: Qt.AlignVCenter
            text: cputemp.celsius + "°C"
            color: cputemp.hot ? Theme.error : Theme.primary
            font.family: Theme.fontFamily
            font.pixelSize: 14
            font.bold: true
        }
    }
}
