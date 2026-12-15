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
    FileView {
        path: "/etc/os-release"
        onLoaded: {
            const m = text().match(/^PRETTY_NAME="?([^"\n]*)/m)
            if (m) win.distro = m[1]
        }
    }
    // searchable settings: words, section, page
    readonly property var index: ["mouse speed acceleration natural scrolling touchpad tap left handed|input|input",
        "resolution refresh rate monitor screen layout|display|display", "wifi wireless network ethernet interface|network|network",
        "bluetooth devices blueman|bluetooth|bluetooth", "audio volume sound speaker microphone pavucontrol|audio|audio",
        "theme colors|appearance|themes", "clock time date format bar|appearance|clock", "cursor pointer size|appearance|cursor",
        "icon theme|appearance|icons", "wallpaper background gtk|appearance|wallpaper", "bar widgets|appearance|bar",
        "sleep timer suspend|power|sleep", "screen off dpms|power|screen", "auto lock|power|lock", "default apps browser|defaults|defaults",
        "keyboard shortcuts keybindings|keys|keys", "health dependencies|health|health", "system info kernel|info|info",
        "restart picom notifications clipboard launcher|actions|actions"]
    function search(text) {
        query = text.toLowerCase().trim()
        if (!query) { open(section); return }
        page = section
        ++generation
        loading = false
        rows = index.map(e => e.split("|")).filter(e => e[0].indexOf(query) >= 0)
            .map(e => ["go:" + e[1] + ":" + e[2], e[0], sections.find(x => x[0] === e[1])[1]])
        error = rows.length ? "" : "No matching setting"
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
        if (page !== section) open(section)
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
        Keys.onEscapePressed: win.back()
        Keys.onLeftPressed: win.back()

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
                    anchors.fill: parent; anchors.margins: 9; clip: true
                    color: win.fg; font.family: win.uiFont; font.pixelSize: 15
                    onTextChanged: win.search(text)
                    Text { visible: !parent.text; text: "Search settings"; color: win.dim; font: parent.font }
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
                        onClicked: { win.section = parent.modelData[0]; win.open(win.section) }
                    }
                }
            }
        }

        Rectangle { x: 212; width: 1; height: parent.height; color: win.panel }

        Text { font.family: win.uiFont;
            x: 236; y: 22
            color: win.fg
            font.pixelSize: 20
            text: win.page === "wallpaper" ? "Wallpaper Picker" : win.page === "fix" ? "Fix" : win.page === "themes" ? "Select Theme" : win.page === "bar" ? "Bar Widgets" : win.page === "clock" ? "Clock Format" : win.page === "cursor" ? "Cursor" : win.page === "icons" ? "Icon Theme" : win.page === "sleep" ? "Sleep Timer" : win.page === "screen" ? "Turn Screen Off" : win.page === "lock" ? "Auto Lock" : win.sections.find(s => s[0] === win.section)[1]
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
            visible: win.page !== "wallpaper" && win.page !== "bluetooth"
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
