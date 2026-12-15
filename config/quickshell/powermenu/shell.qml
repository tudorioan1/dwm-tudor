import QtQuick
import Quickshell
import Quickshell.Io

FloatingWindow {
    id: win
    title: "dwm-powermenu"   // dwm.c floats and centres this title
    implicitWidth: 680
    implicitHeight: 270
    minimumSize: Qt.size(680, 270)
    maximumSize: Qt.size(680, 270)
    color: bg
    onClosed: Qt.quit()

    // colours follow the dwm theme through polybar's colors.ini
    property color bg: "#2e3440"
    property color panel: "#3b4252"
    property color fg: "#d8dee9"
    property color dim: "#8894ab"
    property color accent: "#81a1c1"
    property color urgent: "#bf616a"
    readonly property string uiFont: "Inter Nerd Font Propo"
    readonly property string iconFont: "JetBrainsMono Nerd Font"

    property var pending: null   // action waiting for Yes / No
    property int current: 0
    property string uptime: ""
    readonly property var actions: [
        { name: "Shut down", icon: "\uf011", ask: "Power off now?", cmd: "systemctl poweroff" },
        { name: "Reboot", icon: "\uf021", ask: "Reboot now?", cmd: "systemctl reboot" },
        { name: "Lock", icon: "\uf023", ask: "", cmd: "sleep 0.3; dwm-lock --detach" },
        { name: "Suspend", icon: "\uf186", ask: "", cmd: "systemctl suspend" },
        { name: "Log out", icon: "\uf08b", ask: "Log out now?", cmd: "loginctl terminate-session \"$XDG_SESSION_ID\"" }]
    readonly property var choices: pending ? [{ name: "Yes", icon: "\uf00c" }, { name: "No", icon: "\uf00d" }] : actions

    function run(cmd) {
        Quickshell.execDetached(["sh", "-c", cmd])
        Qt.callLater(Qt.quit)
    }
    function choose(i) {
        if (pending) {
            if (i === 0) run(pending.cmd)
            else back()
        } else if (actions[i].ask) {
            pending = actions[i]
            current = 1   // start on "No", so a double Enter never powers off
        } else run(actions[i].cmd)
    }
    function back() {
        if (!pending) { Qt.quit(); return }
        const i = actions.indexOf(pending)
        pending = null
        current = i
    }
    function move(step) { current = (current + step + choices.length) % choices.length }

    FileView {
        path: Quickshell.env("HOME") + "/.config/polybar/themes/minimal/colors.ini"
        onLoaded: {
            const map = { "bg": "bg", "bg-alt": "panel", "fg": "fg", "fg-alt": "dim", "blue": "accent", "red": "urgent" }
            for (const line of text().split("\n")) {
                const m = line.match(/^\s*([a-z-]+)\s*=\s*(#[0-9a-fA-F]{6})\s*$/)
                if (m && map[m[1]]) win[map[m[1]]] = m[2]
            }
        }
    }
    FileView {
        path: "/proc/uptime"
        onLoaded: {
            const s = parseInt(text()), d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60)
            win.uptime = "Up " + (d ? d + "d " : "") + (d || h ? h + "h " : "") + m + "m"
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.width: 2; border.color: win.accent
        focus: true
        Keys.onEscapePressed: win.back()
        Keys.onLeftPressed: win.move(-1)
        Keys.onRightPressed: win.move(1)
        Keys.onTabPressed: win.move(1)
        Keys.onBacktabPressed: win.move(-1)
        Keys.onReturnPressed: win.choose(win.current)
        Keys.onEnterPressed: win.choose(win.current)

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 24
            text: win.pending ? win.pending.ask : "Power Menu"
            color: win.fg; font.family: win.uiFont; font.pixelSize: 22
        }
        Row {
            anchors.centerIn: parent
            spacing: 12
            Repeater {
                model: win.choices
                delegate: Rectangle {
                    id: card
                    required property var modelData
                    required property int index
                    readonly property bool active: win.current === index
                    readonly property bool danger: modelData.name === "Shut down" || modelData.name === "Yes"
                    width: 116; height: 124; radius: 14
                    color: active ? (danger ? win.urgent : win.accent) : win.panel
                    scale: active ? 1.05 : 1
                    Behavior on scale { NumberAnimation { duration: 90 } }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 26
                        text: card.modelData.icon
                        color: card.active ? win.bg : win.fg
                        font.family: win.iconFont; font.pixelSize: 38
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 90
                        text: card.modelData.name
                        color: card.active ? win.bg : win.fg
                        font.family: win.uiFont; font.pixelSize: 14
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onPositionChanged: win.current = card.index
                        onClicked: win.choose(card.index)
                    }
                }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom; anchors.bottomMargin: 18
            text: win.uptime
            color: win.dim; font.family: win.uiFont; font.pixelSize: 13
        }
    }
}
