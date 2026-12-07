import QtQuick
import Quickshell
import Quickshell.Wayland
import QtMultimedia
import "./shim"


ShellRoot {
    id: shellRoot

    property string activeTheme: Quickshell.env("QS_THEME") || "nier-automata"
    property string themePath: Quickshell.env("QS_THEME_PATH") || (Quickshell.shellDir + "/themes_link/" + activeTheme)

    readonly property var sddm: sddmShim.sddm
    readonly property var config: sddmShim.config
    readonly property var userModel: sddmShim.userModel
    readonly property var sessionModel: sddmShim.sessionModel
    readonly property bool isWayland: Quickshell.env("XDG_SESSION_TYPE") === "wayland"
    property bool authenticated: false
    property bool sessionLocked: true
    property bool isTesting: Quickshell.env("QS_TESTING") === "1"

    SddmShim {
        id: sddmShim
        themePath: shellRoot.themePath
    }

    Connections {
        target: sddmShim.sddm
        function onLoginSucceeded() {
            shellRoot.authenticated = true

            // Dynamic exit delay
            let delay = 100;
            if (activeTheme.includes("clockwork") && sddmShim.config.enableWindup === "true") {
                delay = 500;
            }
            quitTimer.interval = delay;
            quitTimer.start()
        }
    }

    Timer {
        id: quitTimer
        interval: 3000
        onTriggered: {
            shellRoot.sessionLocked = false
            Qt.quit()
        }
    }

    Component {
        id: themeComponent
        Loader {
            anchors.fill: parent
            // theme.conf を読み終えてからテーマを作る (起動時に設定を一度だけ読むテーマ向け)
            active: sddmShim.configReady
            source: "file://" + shellRoot.themePath + "/Main.qml"
            
            onLoaded: {
                item.forceActiveFocus()
            }
            onStatusChanged: {
                if (status === Loader.Error) {
                    console.error("FAILED to load theme:", source)
                }
            }
        }
    }

    // プレビュー専用: 実際にはロックせず、普通のウィンドウにテーマを表示する
    FloatingWindow {
        title: "qylock-preview"
        implicitWidth: Number(Quickshell.env("QS_PREVIEW_W") || 1600)
        implicitHeight: Number(Quickshell.env("QS_PREVIEW_H") || 900)
        // 大きさを固定すると Hyprland が自動でフロート表示にする
        minimumSize: Qt.size(implicitWidth, implicitHeight)
        maximumSize: Qt.size(implicitWidth, implicitHeight)
        color: "black"
        onClosed: Qt.quit()
        Loader {
            anchors.fill: parent
            sourceComponent: themeComponent
        }
    }
}
