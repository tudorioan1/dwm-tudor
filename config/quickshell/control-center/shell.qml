import QtQuick
import Quickshell
import Quickshell.Io
import QtQuick.Controls
import QtQuick.Effects
import Qt.labs.folderlistmodel

FloatingWindow {
    id: win
    readonly property string uiFont: "Inter Nerd Font Propo"
    // Match the config root used by theme-apply.sh, including custom XDG_CONFIG_HOME.
    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")
    title: "dwm-controlcenter"
    implicitWidth: 1140
    implicitHeight: 820
    minimumSize: Qt.size(1140, 820)
    maximumSize: Qt.size(1140, 820)
    color: bg

    // Colours come from colors.ini, which theme-apply.sh rewrites on every theme change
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

    // Wallpaper picker state. It is rendered inside this Control Center window.
    readonly property string home: Quickshell.env("HOME")
    readonly property string wallpaperStateFile: configHome + "/quickshell/wallpaper-picker/last-dir"
    property string wallpaperDir: home + "/Pictures/backgrounds"
    property string wallpaperCurrent: ""
    readonly property var sections: [
        ["health", "System Health", "Checks and fixes"],
        ["actions", "Quick Actions", "Launchers and restarts"],
        ["display", "Displays", "Resolution and layout"],
        ["input", "Input", "Mouse and touchpad"],
        ["network", "Network", "Interfaces and Wi-Fi"],
        ["bluetooth", "Bluetooth", "Adapters and devices"],
        ["audio", "Audio", "Outputs, inputs, volume"],
        ["power", "Power", "Sleep, lock, screen"],
        ["appearance", "Appearance", "Theme, clock, cursor"],
        ["defaults", "Default Apps", "mimeapps.list"],
        ["keys", "Keybindings", "Shortcuts"],
        ["info", "System Info", "About this machine"]]
    property string query: ""
    property string distro: "Linux"
    readonly property var cursorThemeRows: rows.filter(r => (r[0] || "").startsWith("set:cursor:"))
    readonly property var cursorSizeRows: rows.filter(r => (r[0] || "").startsWith("set:csize:"))
    readonly property var healthFailures: rows.filter(r => r[3] === "bad")
    readonly property var healthPassed: rows.filter(r => r[2] === "OK" && r[0] !== "health:summary")
    readonly property int healthTotal: healthFailures.length + healthPassed.length
    readonly property string healthSummary: {
        const summary = rows.find(r => r[0] === "health:summary")
        return summary ? summary[2] : ""
    }
    FileView {
        path: "/etc/os-release"
        onLoaded: {
            const m = text().match(/^PRETTY_NAME="?([^"\n]*)/m)
            if (m) win.distro = m[1]
        }
    }
    // Search catalogue. Every entry includes the words people are likely to type,
    // not just the page title. Multi-word queries are matched token-by-token.
    readonly property var searchIndex: [
        { label: "System Health", hint: "Dependency checks, services and fixes", keywords: "health status check checks dependencies packages services missing errors diagnostics repair fix", section: "health", target: "health" },
        { label: "Wi-Fi & Networks", hint: "Adapters, wireless networks and saved connections", keywords: "wifi wi-fi wireless network networks internet ethernet adapter connection loopback", section: "network", target: "network" },
        { label: "Bluetooth devices", hint: "Power, pairing, trusted and connected devices", keywords: "bluetooth bt devices pair pairing connect disconnect scan discover headphones mouse keyboard blueman", section: "bluetooth", target: "bluetooth" },
        { label: "Audio devices", hint: "Speakers, microphones, volume and mute", keywords: "audio sound speaker speakers output input microphone mic volume mute pulse pipewire", section: "audio", target: "audio" },
        { label: "Display layout", hint: "Monitors, resolution, refresh rate and position", keywords: "display monitor monitors screen resolution refresh rate hz layout arrangement xrandr", section: "display", target: "display" },
        { label: "Mouse & touchpad", hint: "Pointer speed, acceleration, tapping and scrolling", keywords: "mouse touchpad trackpad pointer speed acceleration natural scrolling tap click left handed", section: "input", target: "input" },
        { label: "Cursor theme and size", hint: "Change pointer appearance and scale", keywords: "cursor cursors pointer theme themes size scale small large", section: "appearance", target: "cursor" },
        { label: "Icon theme", hint: "Choose the desktop icon set", keywords: "icon icons theme appearance folder icons", section: "appearance", target: "icons" },
        { label: "Desktop theme", hint: "Switch the global color theme", keywords: "theme themes colors colours dark light palette accent appearance", section: "appearance", target: "themes" },
        { label: "Wallpaper picker", hint: "Browse and apply background images", keywords: "wallpaper background backdrop image pictures photo desktop appearance", section: "appearance", target: "wallpaper" },
        { label: "Clock format", hint: "Change the Polybar clock and date format", keywords: "clock time date format polybar seconds 12 24 hour", section: "appearance", target: "clock" },
        { label: "Bar widgets", hint: "Show or hide desktop bar modules", keywords: "bar polybar widgets modules cpu memory volume keyboard seconds appearance", section: "appearance", target: "bar" },
        { label: "Sleep timer", hint: "Set automatic suspend after inactivity", keywords: "sleep suspend auto idle inactivity timer minutes power", section: "power", target: "sleep" },
        { label: "Screen timeout", hint: "Turn the display off after inactivity", keywords: "screen display off dpms monitor timeout power", section: "power", target: "screen" },
        { label: "Auto lock", hint: "Set when the session locks", keywords: "lock locker screen security timeout inactivity power", section: "power", target: "lock" },
        { label: "Power profile", hint: "Choose power-saver, balanced or performance", keywords: "power profile battery saver balanced performance efficiency", section: "power", target: "power" },
        { label: "Default applications", hint: "Choose browser and file handler defaults", keywords: "default apps application browser file mime mimeapps", section: "defaults", target: "defaults" },
        { label: "Keyboard shortcuts", hint: "Browse desktop keybindings", keywords: "keyboard keys shortcut shortcuts keybindings hotkeys bindings", section: "keys", target: "keys" },
        { label: "System information", hint: "Kernel, uptime, host and desktop details", keywords: "system info information about kernel uptime hostname terminal compositor distro", section: "info", target: "info" },
        { label: "Applications launcher", hint: "Open the application launcher", keywords: "apps application launcher rofi start programs", section: "actions", target: "actions" },
        { label: "Restart desktop services", hint: "Restart Polybar, Picom or notifications", keywords: "restart reload picom compositor dunst notifications polybar bar clipboard service", section: "actions", target: "actions" }
    ]

    function closeEnough(a, b) {
        if (Math.abs(a.length - b.length) > 1) return false
        let i = 0, j = 0, edits = 0
        while (i < a.length && j < b.length) {
            if (a[i] === b[j]) { i++; j++; continue }
            if (++edits > 1) return false
            if (a.length > b.length) i++
            else if (b.length > a.length) j++
            else { i++; j++ }
        }
        edits += (a.length - i) + (b.length - j)
        return edits <= 1
    }

    function search(text) {
        query = String(text).toLowerCase().trim()
        if (!query) { open(section); return }

        const tokens = query.split(/\s+/).filter(Boolean)
        const matches = []
        for (const entry of searchIndex) {
            const searchable = (entry.label + " " + entry.hint + " " + entry.keywords).toLowerCase()
            const words = searchable.match(/[a-z0-9+.-]+/g) || []
            let score = 0
            let valid = true
            for (const token of tokens) {
                if (searchable.includes(token)) score += 3
                else if (words.some(word => word.startsWith(token))) score += 4
                else if (token.length >= 5 && words.some(word => closeEnough(word, token))) score += 1
                else { valid = false; break }
            }
            if (!valid) continue
            if (entry.label.toLowerCase().startsWith(query)) score += 8
            if (entry.label.toLowerCase().includes(query)) score += 5
            matches.push({ entry, score })
        }
        matches.sort((a, b) => b.score - a.score || a.entry.label.localeCompare(b.entry.label))
        page = "search"
        ++generation
        loading = false
        rows = matches.slice(0, 20).map(hit => [
            "go:" + hit.entry.section + ":" + hit.entry.target,
            hit.entry.label,
            hit.entry.hint,
            "", "", "", ""
        ])
        error = rows.length ? "" : "No matching settings. Try a shorter search or another keyword."
    }

    function applyTheme(text) {
        const map = { "bg": "bg", "bg-alt": "panel", "fg": "fg", "fg-alt": "dim", "blue": "accent", "red": "urgent" }
        for (const line of text.split("\n")) {
            const m = line.match(/^\s*([a-z-]+)\s*=\s*(#[0-9a-fA-F]{6})\s*$/)
            if (m && map[m[1]]) win[map[m[1]]] = m[2]
        }
    }
    function open(name) {
        // The wallpaper picker is an in-place page, not a separate process/window.
        if (name === "wallpaper" || name === "wallpaper-picker" || name === "picker") {
            ++generation
            page = "wallpaper"
            rows = []
            loading = false
            error = ""
            return
        }
        page = name
        rows = []
        load()
    }
    function load() {
        loading = true
        error = ""
        // one process per request: a slow page (System Health) can no longer
        // block or overwrite the page that was opened after it
        loader.createObject(win, { request: ++generation, command: ["dwm-controlcenter", "page", page] }).running = true
    }
    function activate(id) {
        if (id === "-") return
        if (id.startsWith("go:")) { const p = id.split(":"); searchBox.text = ""; section = p[1]; open(p[2]); return }
        if (id.startsWith("page:")) { open(id.slice(5)); return }
        // The Appearance page's existing picker action now opens this embedded view.
        if (id === "picker" || id === "wallpaper" || id === "wallpaper-picker") { open("wallpaper"); return }
        if (runner.running) return
        runner.command = ["dwm-controlcenter", "do", id]
        runner.quitAfter = ["installer", "checkdeps", "network", "gtk", "folder", "polycfg", "powermenu", "apps", "windows"].indexOf(id) >= 0
        runner.running = true
        // refresh once the 15 s automatic revert has happened
        if (id.startsWith("disp:set:")) revertTimer.restart()
    }
    function back() {
        if (page === "search") {
            // Clearing the field triggers search("") which restores the current section.
            if (searchBox.text.length > 0) searchBox.text = ""
            else open(section)
        } else if (page !== section) open(section)
        else Qt.quit()
    }

    function expandWallpaperPath(path) {
        path = path.trim()
        if (path === "~") path = home
        else if (path.startsWith("~/")) path = home + path.slice(1)
        if (path.length > 1 && path.endsWith("/")) path = path.slice(0, -1)
        return path
    }

    function applyWallpaperDir(path) {
        wallpaperDir = expandWallpaperPath(path)
        wallpaperPathField.text = wallpaperDir
        wallpaperDirStore.setText(wallpaperDir)
    }

    function setWallpaper(path) {
        wallpaperFeh.running = false
        wallpaperFeh.command = ["feh", "--bg-fill", path]
        wallpaperFeh.running = true
        wallpaperCurrent = path
    }

    Component.onCompleted: {
        const p = Quickshell.env("DWM_CC_PAGE")
        try {
            const savedDir = wallpaperDirStore.text().trim()
            if (savedDir.length > 0) wallpaperDir = expandWallpaperPath(savedDir)
        } catch (e) {}
        wallpaperPathField.text = wallpaperDir
        if (p === "wallpaper" || p === "wallpaper-picker") { section = "appearance"; open("wallpaper") }
        else if (p && sections.some(x => x[0] === p)) { section = p; open(p) }
        else load()
    }
    onClosed: Qt.quit()

    Timer { id: revertTimer; interval: 18200; onTriggered: if (win.section === "display") win.load() }
    FileView {
        id: colors
        // Use the generated palette shared with Polybar and the Power Menu.
        // theme-apply.sh updates this file whenever the general theme changes.
        path: win.configHome + "/polybar/themes/minimal/colors.ini"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: win.applyTheme(text())
    }
    FileView {
        id: wallpaperDirStore
        path: win.wallpaperStateFile
        blockLoading: true
    }
    Process { id: wallpaperFeh }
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
        height: 96

        Rectangle { x: 16; y: 16; width: 4; height: 64; radius: 2; color: win.accent }
        Column {
            x: 32; y: 14
            spacing: 2
            Text { text: "DESKTOP CONFIGURATION"; color: win.accent; font.family: win.uiFont; font.pixelSize: 13; font.letterSpacing: 2 }
            Text { text: "Control Center"; color: win.fg; font.family: win.uiFont; font.pixelSize: 30 }
            Text { text: win.distro + "  /  dwm desktop settings"; color: win.dim; font.family: win.uiFont; font.pixelSize: 15 }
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
            height: 40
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
        Keys.onEscapePressed: {
            if (searchBox.text.length > 0) searchBox.text = ""
            else win.back()
        }
        Keys.onLeftPressed: win.back()
        Shortcut {
            sequence: "Ctrl+K"
            onActivated: { searchBox.forceActiveFocus(); searchBox.selectAll() }
        }

        Column {
            id: side
            x: 16; y: 20
            width: 180
            spacing: 2
            Rectangle {
                width: side.width; height: 36; radius: 6; color: "transparent"
                border.width: 1; border.color: searchBox.activeFocus ? win.accent : win.panel
                TextInput {
                    id: searchBox
                    anchors.fill: parent
                    anchors.leftMargin: 9
                    anchors.rightMargin: 28
                    anchors.topMargin: 9
                    anchors.bottomMargin: 9
                    clip: true
                    color: win.fg
                    font.family: win.uiFont
                    font.pixelSize: 14
                    selectByMouse: true
                    onTextChanged: win.search(text)
                    Keys.onEscapePressed: {
                        if (text.length > 0) text = ""
                        else win.back()
                    }
                    Keys.onReturnPressed: {
                        if (win.page === "search" && win.rows.length > 0)
                            win.activate(win.rows[0][0])
                    }
                    Text { visible: !parent.text; text: "Search settings…"; color: win.dim; font: parent.font }
                }
                Text {
                    visible: searchBox.text.length > 0
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: "×"
                    color: clearSearch.containsMouse ? win.accent : win.dim
                    font.pixelSize: 20
                    MouseArea {
                        id: clearSearch
                        anchors.fill: parent
                        anchors.margins: -5
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { searchBox.text = ""; searchBox.forceActiveFocus() }
                    }
                }
            }
            Repeater {
                model: win.sections
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool active: win.section === modelData[0]
                    width: side.width; height: 50; radius: 6
                    Rectangle { visible: parent.active; width: 3; height: 26; y: 9; color: win.accent }
                    Text { x: 12; y: 29; text: parent.modelData[2]; color: win.dim; font.family: win.uiFont; font.pixelSize: 12 }
                    color: active || tabMouse.containsMouse ? win.panel : "transparent"
                    Text { font.family: win.uiFont;
                        y: 6
                        x: 12
                        text: parent.modelData[1]
                        color: parent.active ? win.accent : win.fg
                        font.pixelSize: 16
                    }
                    MouseArea {
                        id: tabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: { searchBox.text = ""; win.section = parent.modelData[0]; win.open(win.section) }
                    }
                }
            }
        }

        Rectangle { x: 212; width: 1; height: parent.height; color: win.panel }

        Text { font.family: win.uiFont;
            x: 236; y: 22
            color: win.fg
            font.pixelSize: 20
            text: win.page === "search" ? "Search results" : win.page === "wallpaper" ? "Wallpaper Picker" : win.page === "fix" ? "Fix" : win.page === "themes" ? "Select Theme" : win.page === "bar" ? "Bar Widgets" : win.page === "clock" ? "Clock Format" : win.page === "cursor" ? "Cursor" : win.page === "icons" ? "Icon Theme" : win.page === "sleep" ? "Sleep Timer" : win.page === "screen" ? "Turn Screen Off" : win.page === "lock" ? "Auto Lock" : win.sections.find(s => s[0] === win.section)[1]
        }
        Text { font.family: win.uiFont;
            visible: win.page !== win.section
            anchors.right: parent.right; anchors.rightMargin: 24
            y: 24
            text: "Back"
            color: win.accent
            font.pixelSize: 16
            MouseArea { anchors.fill: parent; anchors.margins: -10; onClicked: win.back() }
        }
        Text { font.family: win.uiFont;
            visible: win.page !== "wallpaper" && (win.loading || win.error !== "")
            x: 236; y: 70
            width: parent.width - 260
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: win.loading ? "Loading..." : win.error
            color: win.dim
        }

        ListView {
            id: settingsList
            visible: win.page !== "wallpaper" && win.page !== "bluetooth" && win.page !== "cursor" && win.page !== "health"
            x: 228; y: 60
            width: parent.width - 244
            height: parent.height - 72
            clip: true
            spacing: 8
            model: win.rows
            delegate: Rectangle {
                id: item
                required property var modelData
                readonly property bool clickable: modelData[0] !== "-" && modelData[3] !== "header"
                readonly property string mark: modelData[3] || ""
                readonly property bool header: mark === "header"
                width: ListView.view.width; height: modelData[6] ? 190 : header ? 40 : 54; radius: 6
                // monitor layout preview, drawn to scale
                Item {
                    id: preview
                    anchors.fill: parent; anchors.margins: 12
                    readonly property var boxes: (item.modelData[6] || "").split(";").filter(b => b).map(b => b.split(","))
                    readonly property real factor: Math.min(width / Math.max(1, ...boxes.map(b => +b[1] + +b[3])), height / Math.max(1, ...boxes.map(b => +b[2] + +b[4])))
                    Repeater {
                        model: preview.boxes
                        delegate: Rectangle {
                            required property var modelData
                            x: modelData[1] * preview.factor; y: modelData[2] * preview.factor
                            width: modelData[3] * preview.factor; height: modelData[4] * preview.factor
                            color: win.panel; border.width: 1; border.color: win.accent; radius: 4
                            Text { anchors.centerIn: parent; text: parent.modelData[0]; color: win.fg; font.family: win.uiFont }
                        }
                    }
                }
                color: clickable && mouse.containsMouse ? win.panel : "transparent"
                border.width: header ? 0 : 1
                border.color: mark === "on" ? win.accent : win.panel
                Rectangle {
                    visible: item.header
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    height: 1
                    color: win.panel
                }
                Text { font.family: win.uiFont;
                    anchors.verticalCenter: parent.verticalCenter
                    x: 14
                    width: parent.width * (item.modelData[5] ? 0.47 : 0.55)
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: item.header ? item.modelData[1].toUpperCase() : item.modelData[1]
                    color: item.mark === "bad" ? win.urgent : item.header ? win.accent : win.fg
                    font.pixelSize: item.header ? 13 : 16
                    font.letterSpacing: item.header ? 2 : 0
                    anchors.verticalCenterOffset: item.header ? 6 : 0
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
                    font.pixelSize: 14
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
                Row {
                    // drawn after the row's MouseArea so these receive their own clicks
                    x: parent.width * 0.5
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Repeater {
                        model: (item.modelData[5] || "").split("|").filter(b => b)
                        delegate: Rectangle {
                            required property string modelData
                            readonly property int cut: modelData.indexOf("=")
                            width: label.width + 22; height: 28; radius: 6; color: win.panel
                            Text { id: label; anchors.centerIn: parent; text: parent.modelData.slice(0, parent.cut); color: win.fg; font.family: win.uiFont }
                            MouseArea { anchors.fill: parent; onClicked: win.activate(parent.modelData.slice(parent.cut + 1)) }
                        }
                    }
                }
            }
        }


        // A quieter System Health dashboard: one status header, three metrics,
        // a focused attention list, and a compact grid of passing checks.
        Item {
            id: healthPage
            visible: win.page === "health" && !win.loading && win.error === ""
            x: 228; y: 60
            width: parent.width - 244
            height: parent.height - 72

            Flickable {
                anchors.fill: parent
                clip: true
                contentWidth: width
                contentHeight: healthContent.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {
                    width: 6
                    contentItem: Rectangle { implicitWidth: 6; color: win.dim; radius: 3 }
                    background: Rectangle { color: "transparent" }
                }

                Column {
                    id: healthContent
                    width: parent.width
                    spacing: 16

                    Row {
                        width: parent.width
                        height: 72
                        spacing: 12

                        Column {
                            width: parent.width - 148
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 5
                            Text {
                                text: "SYSTEM HEALTH  /  " + win.distro.toUpperCase()
                                color: win.accent
                                font.family: win.uiFont
                                font.pixelSize: 11
                                font.letterSpacing: 1.8
                            }
                            Text {
                                text: win.healthFailures.length === 0
                                    ? "Your desktop is looking good"
                                    : "A few things need attention"
                                color: win.fg
                                font.family: win.uiFont
                                font.pixelSize: 23
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                width: parent.width
                            }
                            Text {
                                text: win.healthPassed.length + " of " + win.healthTotal + " checks are passing"
                                color: win.dim
                                font.family: win.uiFont
                                font.pixelSize: 12
                            }
                        }

                        Rectangle {
                            width: 132
                            height: 34
                            radius: 17
                            color: "transparent"
                            border.width: 1
                            border.color: win.healthFailures.length > 0 ? win.urgent : win.accent
                            anchors.verticalCenter: parent.verticalCenter
                            Row {
                                anchors.centerIn: parent
                                spacing: 7
                                Rectangle {
                                    width: 7; height: 7; radius: 4
                                    color: win.healthFailures.length > 0 ? win.urgent : win.accent
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: win.healthFailures.length > 0 ? "ACTION NEEDED" : "ALL CLEAR"
                                    color: win.healthFailures.length > 0 ? win.urgent : win.accent
                                    font.family: win.uiFont
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                    font.letterSpacing: 1
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }
                    }

                    Row {
                        width: parent.width
                        height: 88
                        spacing: 10

                        Repeater {
                            model: [
                                { label: "TOTAL CHECKS", value: win.healthTotal, note: "system checks", tone: win.fg },
                                { label: "PASSING", value: win.healthPassed.length, note: "working as expected", tone: win.accent },
                                { label: "ATTENTION", value: win.healthFailures.length, note: win.healthFailures.length === 1 ? "item to review" : "items to review", tone: win.healthFailures.length > 0 ? win.urgent : win.dim }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                width: (healthContent.width - 20) / 3
                                height: 88
                                radius: 8
                                color: win.panel
                                border.width: 1
                                border.color: win.panel
                                Column {
                                    anchors.fill: parent
                                    anchors.leftMargin: 15
                                    anchors.rightMargin: 15
                                    anchors.topMargin: 12
                                    anchors.bottomMargin: 10
                                    spacing: 3
                                    Text {
                                        text: modelData.label
                                        color: win.dim
                                        font.family: win.uiFont
                                        font.pixelSize: 10
                                        font.letterSpacing: 1.2
                                    }
                                    Text {
                                        text: modelData.value
                                        color: modelData.tone
                                        font.family: win.uiFont
                                        font.pixelSize: 25
                                        font.weight: Font.DemiBold
                                    }
                                    Text {
                                        text: modelData.note
                                        color: win.dim
                                        font.family: win.uiFont
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                        width: parent.width
                                    }
                                }
                            }
                        }
                    }

                    Column {
                        width: parent.width
                        spacing: 9
                        visible: win.healthFailures.length > 0

                        Row {
                            width: parent.width
                            height: 25
                            spacing: 8
                            Text {
                                text: "NEEDS ATTENTION"
                                color: win.urgent
                                font.family: win.uiFont
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                font.letterSpacing: 1.5
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Rectangle {
                                width: 21; height: 18; radius: 9
                                color: win.bg
                                border.width: 1; border.color: win.urgent
                                Text {
                                    anchors.centerIn: parent
                                    text: win.healthFailures.length
                                    color: win.urgent
                                    font.family: win.uiFont
                                    font.pixelSize: 10
                                }
                            }
                        }
                        Text {
                            text: "Select a check to open its suggested fix."
                            color: win.dim
                            font.family: win.uiFont
                            font.pixelSize: 11
                        }
                        Repeater {
                            model: win.healthFailures
                            delegate: Rectangle {
                                required property var modelData
                                width: healthContent.width
                                height: 58
                                radius: 7
                                color: win.panel
                                border.width: 1
                                border.color: win.panel

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: 3
                                    color: win.urgent
                                    radius: 2
                                }
                                Row {
                                    anchors.fill: parent
                                    anchors.leftMargin: 15
                                    anchors.rightMargin: 14
                                    spacing: 11
                                    Rectangle {
                                        width: 27; height: 27; radius: 14
                                        color: win.bg
                                        border.width: 1; border.color: win.urgent
                                        anchors.verticalCenter: parent.verticalCenter
                                        Text {
                                            anchors.centerIn: parent
                                            text: "!"
                                            color: win.urgent
                                            font.family: win.uiFont
                                            font.pixelSize: 15
                                            font.weight: Font.DemiBold
                                        }
                                    }
                                    Column {
                                        width: parent.width - 120
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 3
                                        Text {
                                            text: modelData[1]
                                            color: win.fg
                                            font.family: win.uiFont
                                            font.pixelSize: 13
                                            elide: Text.ElideRight
                                            width: parent.width
                                        }
                                        Text {
                                            text: "Suggested fix available"
                                            color: win.dim
                                            font.family: win.uiFont
                                            font.pixelSize: 10
                                        }
                                    }
                                    Text {
                                        text: "Review  ›"
                                        color: win.accent
                                        font.family: win.uiFont
                                        font.pixelSize: 11
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.open("fix")
                                }
                            }
                        }
                    }

                    Column {
                        width: parent.width
                        spacing: 9

                        Row {
                            width: parent.width
                            height: 25
                            spacing: 8
                            Text {
                                text: "PASSING CHECKS"
                                color: win.dim
                                font.family: win.uiFont
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                font.letterSpacing: 1.5
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: win.healthPassed.length + " verified"
                                color: win.dim
                                font.family: win.uiFont
                                font.pixelSize: 10
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                        Rectangle {
                            width: parent.width
                            height: Math.max(62, Math.ceil(win.healthPassed.length / 2) * 38 + 22)
                            radius: 8
                            color: win.panel
                            border.width: 1
                            border.color: win.panel

                            GridView {
                                anchors.fill: parent
                                anchors.margins: 11
                                clip: true
                                interactive: false
                                cellWidth: Math.floor(width / 2)
                                cellHeight: 38
                                model: win.healthPassed
                                delegate: Item {
                                    required property var modelData
                                    width: GridView.view.cellWidth
                                    height: 38
                                    Row {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 10
                                        spacing: 9
                                        Rectangle {
                                            width: 19; height: 19; radius: 10
                                            color: win.bg
                                            border.width: 1
                                            border.color: win.accent
                                            anchors.verticalCenter: parent.verticalCenter
                                            Text {
                                                anchors.centerIn: parent
                                                text: "✓"
                                                color: win.accent
                                                font.family: win.uiFont
                                                font.pixelSize: 11
                                            }
                                        }
                                        Text {
                                            text: modelData[1]
                                            color: win.fg
                                            font.family: win.uiFont
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                            width: parent.width - 32
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Cursor controls are deliberately separated into two cards: themes on
        // the left, size choices on the right, instead of mixing them in one list.
        Item {
            id: cursorPage
            visible: win.page === "cursor" && !win.loading && win.error === ""
            x: 228; y: 60
            width: parent.width - 244
            height: parent.height - 72

            Row {
                anchors.fill: parent
                spacing: 14

                Rectangle {
                    width: (parent.width - 14) * 0.64
                    height: parent.height
                    radius: 10
                    color: win.panel
                    border.width: 1
                    border.color: win.panel

                    Column {
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 7
                        Text { text: "CURSOR THEME"; color: win.accent; font.family: win.uiFont; font.pixelSize: 12; font.letterSpacing: 2 }
                        Text { text: "Choose a pointer style"; color: win.fg; font.family: win.uiFont; font.pixelSize: 20 }
                        Text {
                            text: {
                                const selected = win.cursorThemeRows.find(r => r[3] === "on")
                                return win.cursorThemeRows.length + " themes available  ·  selected: " + (selected ? selected[1] : "System default")
                            }
                            color: win.dim
                            font.family: win.uiFont
                            font.pixelSize: 12
                            elide: Text.ElideRight
                            width: parent.width
                        }
                        GridView {
                            id: cursorThemeGrid
                            width: parent.width
                            height: parent.height - 90
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            cellWidth: Math.floor(width / 2)
                            cellHeight: 48
                            model: win.cursorThemeRows
                            ScrollBar.vertical: ScrollBar {
                                width: 6
                                contentItem: Rectangle { implicitWidth: 6; color: win.dim; radius: 3 }
                                background: Rectangle { color: "transparent" }
                            }
                            delegate: Rectangle {
                                required property var modelData
                                width: cursorThemeGrid.cellWidth - 7
                                height: 40
                                radius: 6
                                color: modelData[3] === "on" ? win.accent : win.bg
                                border.width: 1
                                border.color: modelData[3] === "on" ? win.accent : win.dim
                                Text {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    text: modelData[1]
                                    color: modelData[3] === "on" ? win.bg : win.fg
                                    font.family: win.uiFont
                                    font.pixelSize: 12
                                    verticalAlignment: Text.AlignVCenter
                                    elide: Text.ElideRight
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.activate(modelData[0])
                                }
                            }
                        }
                        Text {
                            visible: win.cursorThemeRows.length === 0
                            text: "No cursor themes were found in ~/.icons or /usr/share/icons."
                            color: win.dim
                            font.family: win.uiFont
                            font.pixelSize: 12
                            wrapMode: Text.WordWrap
                            width: parent.width
                        }
                    }
                }

                Rectangle {
                    width: (parent.width - 14) * 0.36
                    height: parent.height
                    radius: 10
                    color: win.panel
                    border.width: 1
                    border.color: win.panel

                    Column {
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 12
                        Text { text: "POINTER SIZE"; color: win.accent; font.family: win.uiFont; font.pixelSize: 12; font.letterSpacing: 2 }
                        Text { text: "Scale the cursor"; color: win.fg; font.family: win.uiFont; font.pixelSize: 20 }
                        Text { text: "Choose a comfortable size for your display."; color: win.dim; font.family: win.uiFont; font.pixelSize: 12; wrapMode: Text.WordWrap; width: parent.width }
                        Repeater {
                            model: win.cursorSizeRows
                            delegate: Rectangle {
                                required property var modelData
                                width: parent.width
                                height: 58
                                radius: 7
                                color: modelData[3] === "on" ? win.accent : win.bg
                                border.width: 1
                                border.color: modelData[3] === "on" ? win.accent : win.dim
                                Row {
                                    anchors.fill: parent
                                    anchors.leftMargin: 14
                                    anchors.rightMargin: 14
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData[1].replace("Size ", "") + " px"
                                        color: modelData[3] === "on" ? win.bg : win.fg
                                        font.family: win.uiFont
                                        font.pixelSize: 16
                                    }
                                    Text {
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData[3] === "on" ? "Selected" : "Apply"
                                        color: modelData[3] === "on" ? win.bg : win.dim
                                        font.family: win.uiFont
                                        font.pixelSize: 12
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.activate(modelData[0])
                                }
                            }
                        }
                        Text {
                            text: "Changes apply to GTK and X11 cursor settings."
                            color: win.dim
                            font.family: win.uiFont
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                            width: parent.width
                        }
                    }
                }
            }
        }

        // Integrated Bluetooth device manager. It uses BlueZ through bluetoothctl,
        // presenting the core Blueman device actions directly inside this page.
        ListView {
            id: bluetoothList
            visible: win.page === "bluetooth"
            x: 228; y: 60
            width: parent.width - 244
            height: parent.height - 72
            clip: true
            spacing: 6
            model: win.rows
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {
                width: 6
                contentItem: Rectangle { implicitWidth: 6; color: win.dim; radius: 3 }
                background: Rectangle { color: "transparent" }
            }

            delegate: Item {
                id: btRow
                required property var modelData
                readonly property bool heading: modelData[3] === "header"
                readonly property bool hasActions: (modelData[5] || "").length > 0
                readonly property bool active: modelData[3] === "on"
                readonly property bool bad: modelData[3] === "bad"
                readonly property bool clickable: !!modelData[0] && modelData[0] !== "-" && !heading
                width: bluetoothList.width
                height: heading ? 38 : hasActions ? 82 : 62

                Rectangle {
                    anchors.fill: parent
                    anchors.leftMargin: heading ? 0 : 2
                    anchors.rightMargin: heading ? 0 : 2
                    radius: heading ? 0 : 7
                    color: heading ? "transparent" : (btMouse.containsMouse && btRow.clickable ? win.panel : "transparent")
                    border.width: heading ? 0 : 1
                    border.color: active ? win.accent : win.panel
                }

                Rectangle {
                    visible: heading
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    color: win.panel
                }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    y: btRow.heading ? Math.round((parent.height - implicitHeight) / 2) : (btRow.hasActions ? 16 : 13)
                    text: btRow.heading ? String(btRow.modelData[1]).toUpperCase() : btRow.modelData[1]
                    color: btRow.bad ? win.urgent : btRow.heading ? win.accent : win.fg
                    font.family: win.uiFont
                    font.pixelSize: btRow.heading ? 12 : 16
                    font.letterSpacing: btRow.heading ? 2 : 0
                    elide: Text.ElideRight
                    width: btRow.hasActions ? parent.width * 0.46 : parent.width * 0.56
                }

                Text {
                    visible: !btRow.heading && btRow.hasActions
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    y: 47
                    width: parent.width * 0.46
                    text: btRow.modelData[2]
                    color: win.dim
                    font.family: win.uiFont
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }

                Text {
                    visible: !btRow.heading && !btRow.hasActions
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width * 0.42
                    horizontalAlignment: Text.AlignRight
                    text: btRow.modelData[2]
                    color: btRow.bad ? win.urgent : btRow.active ? win.accent : win.dim
                    font.family: win.uiFont
                    font.pixelSize: 13
                    elide: Text.ElideRight
                }

                Row {
                    visible: btRow.hasActions
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Repeater {
                        model: (btRow.modelData[5] || "").split("|").filter(b => b)
                        delegate: Rectangle {
                            required property string modelData
                            readonly property int splitAt: modelData.indexOf("=")
                            readonly property string actionLabel: splitAt >= 0 ? modelData.slice(0, splitAt) : modelData
                            readonly property string actionId: splitAt >= 0 ? modelData.slice(splitAt + 1) : ""
                            width: actionText.implicitWidth + 24
                            height: 30
                            radius: 6
                            color: actionMouse.containsMouse ? win.accent : win.panel
                            border.width: 1
                            border.color: actionMouse.containsMouse ? win.accent : win.dim
                            Text {
                                id: actionText
                                anchors.centerIn: parent
                                text: parent.actionLabel
                                color: actionMouse.containsMouse ? win.bg : win.fg
                                font.family: win.uiFont
                                font.pixelSize: 12
                            }
                            MouseArea {
                                id: actionMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (parent.actionId.length) win.activate(parent.actionId)
                                }
                            }
                        }
                    }
                }

                MouseArea {
                    id: btMouse
                    anchors.fill: parent
                    z: -1
                    hoverEnabled: true
                    cursorShape: btRow.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        if (btRow.clickable) win.activate(btRow.modelData[0])
                    }
                }
            }
        }

        // Embedded wallpaper picker: replaces the normal Appearance options in this window.
        Item {
            id: wallpaperPickerView
            visible: win.page === "wallpaper"
            x: 228; y: 60
            width: parent.width - 244
            height: parent.height - 72

            Column {
                anchors.fill: parent
                spacing: 12

                Row {
                    width: parent.width
                    height: 38
                    spacing: 8

                    Text {
                        text: "Folder"
                        color: win.dim
                        font.family: win.uiFont
                        font.pixelSize: 13
                        width: 48
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    TextField {
                        id: wallpaperPathField
                        width: parent.width - 48 - 90 - 16
                        height: parent.height
                        color: win.fg
                        selectionColor: win.accent
                        selectedTextColor: win.bg
                        font.family: win.uiFont
                        font.pixelSize: 13
                        leftPadding: 10
                        verticalAlignment: TextInput.AlignVCenter
                        placeholderText: "~/Pictures/backgrounds"
                        placeholderTextColor: win.dim
                        background: Rectangle {
                            color: win.panel
                            border.width: 1
                            border.color: wallpaperPathField.activeFocus ? win.accent : win.panel
                            radius: 5
                        }
                        onAccepted: win.applyWallpaperDir(text)
                    }

                    Rectangle {
                        width: 90
                        height: parent.height
                        radius: 5
                        color: wallpaperApplyArea.containsMouse ? win.accent : win.panel
                        border.width: 1
                        border.color: win.panel
                        Text {
                            anchors.centerIn: parent
                            text: "Apply"
                            font.family: win.uiFont
                            font.pixelSize: 13
                            color: wallpaperApplyArea.containsMouse ? win.bg : win.fg
                        }
                        MouseArea {
                            id: wallpaperApplyArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.applyWallpaperDir(wallpaperPathField.text)
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: parent.height - 38 - 12 - 22 - 12

                    FolderListModel {
                        id: wallpaperFolderModel
                        folder: "file://" + win.wallpaperDir
                        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.bmp"]
                        caseSensitive: false
                        showDirs: false
                        sortField: FolderListModel.Name
                    }

                    GridView {
                        id: wallpaperGrid
                        anchors.fill: parent
                        clip: true
                        model: wallpaperFolderModel
                        readonly property int columns: 4
                        cellWidth: Math.floor(width / columns)
                        cellHeight: Math.round(cellWidth * 0.66)
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: ScrollBar {
                            width: 6
                            contentItem: Rectangle { implicitWidth: 6; color: win.dim; radius: 3 }
                            background: Rectangle { color: "transparent" }
                        }

                        delegate: Item {
                            id: wallpaperCell
                            required property string fileName
                            required property string filePath
                            required property url fileUrl
                            width: wallpaperGrid.cellWidth
                            height: wallpaperGrid.cellHeight
                            readonly property bool hovered: wallpaperMouse.containsMouse
                            readonly property bool active: win.wallpaperCurrent === wallpaperCell.filePath

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 5
                                color: win.panel
                                radius: 5
                                border.width: (wallpaperCell.hovered || wallpaperCell.active) ? 2 : 1
                                border.color: wallpaperCell.active ? win.accent : (wallpaperCell.hovered ? win.dim : win.panel)

                                Image {
                                    id: wallpaperThumbnail
                                    anchors.fill: parent
                                    anchors.margins: 2
                                    source: wallpaperCell.fileUrl
                                    sourceSize.width: 420
                                    sourceSize.height: 280
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: false
                                    visible: false
                                }

                                MultiEffect {
                                    anchors.fill: wallpaperThumbnail
                                    source: wallpaperThumbnail
                                    saturation: 0.0
                                    brightness: 0.0
                                }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: 22
                                    color: Qt.rgba(win.bg.r, win.bg.g, win.bg.b, 0.82)
                                    Text {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        verticalAlignment: Text.AlignVCenter
                                        text: wallpaperCell.fileName
                                        elide: Text.ElideMiddle
                                        color: win.fg
                                        font.family: win.uiFont
                                        font.pixelSize: 11
                                    }
                                }
                            }

                            MouseArea {
                                id: wallpaperMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.setWallpaper(wallpaperCell.filePath)
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: wallpaperFolderModel.count === 0
                        text: "No images found in " + win.wallpaperDir
                        color: win.dim
                        font.family: win.uiFont
                        font.pixelSize: 14
                    }
                }

                Text {
                    width: parent.width
                    height: 22
                    text: wallpaperFolderModel.count + " images  |  backend = feh"
                    color: win.dim
                    font.family: win.uiFont
                    font.pixelSize: 11
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
    }
}
