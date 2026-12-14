import QtQuick
import Quickshell
import Quickshell.Io

FloatingWindow {
    id: win
    readonly property string uiFont: "Inter Nerd Font Propo"
    title: "dwm-controlcenter"
    implicitWidth: 960
    implicitHeight: 700
    minimumSize: Qt.size(960, 700)
    maximumSize: Qt.size(960, 700)
    color: bg

    // Colours come from polybar's colors.ini, which theme-apply.sh rewrites on every theme change
    property color bg: "#080808"
    property color panel: "#333333"
    property color fg: "#cccccc"
    property color dim: "#777777"
    property color accent: "#ffffff"
    property color urgent: "#ff5555"

    property string section: "health"
    property string page: "health"
    property var rows: []
    property bool loading: true
    property int generation: 0
    property string error: ""
    readonly property var sections: [
        ["health", "System Health"], ["actions", "Quick Actions"], ["display", "Display"], ["keys", "Keybindings"],
        ["appearance", "Appearance"], ["power", "Power"], ["defaults", "Default Apps"], ["info", "System Info"]]

    function applyTheme(text) {
        const map = { "bg": "bg", "bg-alt": "panel", "fg": "fg", "fg-alt": "dim", "blue": "accent", "red": "urgent" }
        for (const line of text.split("\n")) {
            const m = line.match(/^\s*([a-z-]+)\s*=\s*(#[0-9a-fA-F]{6})\s*$/)
            if (m && map[m[1]]) win[map[m[1]]] = m[2]
        }
    }
    function open(name) { page = name; rows = []; load() }
    function load() {
        loading = true
        error = ""
        // one process per request: a slow page (System Health) can no longer
        // block or overwrite the page that was opened after it
        loader.createObject(win, { request: ++generation, command: ["dwm-controlcenter", "page", page] }).running = true
    }
    function activate(id) {
        if (id === "-") return
        if (id.startsWith("page:")) { open(id.slice(5)); return }
        if (runner.running) return
        runner.command = ["dwm-controlcenter", "do", id]
        runner.quitAfter = ["picker", "installer", "checkdeps", "network", "gtk", "folder", "polycfg", "powermenu", "apps", "windows"].indexOf(id) >= 0
        runner.running = true
        // refresh once the 15 s automatic revert has happened
        if (id.startsWith("disp:set:")) revertTimer.restart()
    }
    function back() {
        if (page !== section) open(section)
        else Qt.quit()
    }

    Component.onCompleted: load()
    onClosed: Qt.quit()

    Timer { id: revertTimer; interval: 17000; onTriggered: if (win.section === "display") win.load() }
    FileView {
        id: colors
        path: Quickshell.env("HOME") + "/.config/polybar/themes/minimal/colors.ini"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: win.applyTheme(text())
    }
    Component {
        id: loader
        Process {
            id: proc
            property int request
            stdout: StdioCollector { id: out }
            stderr: StdioCollector { id: err }
            onExited: code => Qt.callLater(() => {
                if (proc.request === win.generation) {
                    win.rows = out.text.split("\n").filter(l => l).map(l => l.split("\t"))
                    if (!win.rows.length) win.error = err.text.trim() || "Nothing to show (exit code " + code + ")"
                    win.loading = false
                }
                proc.destroy()
            })
        }
    }
    Process {
        id: runner
        property bool quitAfter: false
        onExited: { if (quitAfter) Qt.quit(); else win.load() }
    }

    Item {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 32

        Text { font.family: win.uiFont;
            anchors.left: parent.left
            anchors.leftMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            text: "DWM Control Center"
            color: win.dim
            font.pixelSize: 12
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: win.panel
        }

        Rectangle {
            id: closeBtn
            anchors.top: parent.top
            anchors.right: parent.right
            width: 40
            height: parent.height - 1
            color: closeArea.containsMouse ? win.fg : "transparent"

            // The X is drawn with two rotated bars, so it does not depend on any font
            Item {
                anchors.centerIn: parent
                width: 14
                height: 14
                Rectangle {
                    anchors.centerIn: parent
                    width: 16
                    height: 1.5
                    rotation: 45
                    antialiasing: true
                    color: closeArea.containsMouse ? win.bg : win.fg
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 16
                    height: 1.5
                    rotation: -45
                    antialiasing: true
                    color: closeArea.containsMouse ? win.bg : win.fg
                }
            }

            MouseArea {
                id: closeArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Qt.quit()
            }
        }
    }

    Item {
        anchors.fill: parent
        anchors.topMargin: header.height
        focus: true
        Keys.onEscapePressed: win.back()
        Keys.onLeftPressed: win.back()

        Column {
            id: side
            x: 16; y: 20
            width: 180
            spacing: 4
            Repeater {
                model: win.sections
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool active: win.section === modelData[0]
                    width: side.width; height: 38; radius: 8
                    color: active || tabMouse.containsMouse ? win.panel : "transparent"
                    Text { font.family: win.uiFont;
                        anchors.verticalCenter: parent.verticalCenter
                        x: 12
                        text: parent.modelData[1]
                        color: parent.active ? win.accent : win.fg
                        font.pixelSize: 14
                    }
                    MouseArea {
                        id: tabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: { win.section = parent.modelData[0]; win.open(win.section) }
                    }
                }
            }
        }

        Rectangle { x: 212; width: 1; height: parent.height; color: win.panel }

        Text { font.family: win.uiFont;
            x: 236; y: 22
            color: win.fg
            font.pixelSize: 18
            text: win.page === "fix" ? "Fix" : win.page === "themes" ? "Select Theme" : win.page === "bar" ? "Bar Widgets" : win.page === "sleep" ? "Sleep Timer" : win.page === "screen" ? "Turn Screen Off" : win.page === "lock" ? "Auto Lock" : win.sections.find(s => s[0] === win.section)[1]
        }
        Text { font.family: win.uiFont;
            visible: win.page !== win.section
            anchors.right: parent.right; anchors.rightMargin: 24
            y: 24
            text: "Back"
            color: win.accent
            font.pixelSize: 14
            MouseArea { anchors.fill: parent; anchors.margins: -10; onClicked: win.back() }
        }
        Text { font.family: win.uiFont;
            visible: win.loading || win.error !== ""
            x: 236; y: 70
            width: parent.width - 260
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: win.loading ? "Loading..." : win.error
            color: win.dim
        }

        ListView {
            x: 228; y: 60
            width: parent.width - 244
            height: parent.height - 72
            clip: true
            spacing: 6
            model: win.rows
            delegate: Rectangle {
                id: item
                required property var modelData
                readonly property bool clickable: modelData[0] !== "-"
                readonly property string mark: modelData[3] || ""
                width: ListView.view.width; height: 44; radius: 8
                color: clickable && mouse.containsMouse ? win.panel : "transparent"
                border.width: 1
                border.color: mark === "on" ? win.accent : win.panel
                Text { font.family: win.uiFont;
                    anchors.verticalCenter: parent.verticalCenter
                    x: 14
                    width: parent.width * 0.55
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: item.modelData[1]
                    color: item.mark === "bad" ? win.urgent : win.fg
                    font.pixelSize: 14
                }
                Text { font.family: win.uiFont;
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right; anchors.rightMargin: 14
                    width: parent.width * 0.4
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: item.modelData[2]
                    color: item.mark === "on" ? win.accent : win.dim
                    font.pixelSize: 12
                }
                Row {
                    x: parent.width * 0.55
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Repeater {
                        model: item.modelData[4] ? item.modelData[4].split(",") : []
                        delegate: Rectangle {
                            required property string modelData
                            width: 18; height: 18; radius: 9
                            color: modelData || "transparent"
                            border.width: 1; border.color: win.dim
                        }
                    }
                }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: win.activate(item.modelData[0])
                }
            }
        }
    }
}
