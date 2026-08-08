import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../"

Item {
    property var notifModel
    property var liveNotifs
    property real layoutWidth: width
    property real layoutHeight: height

    MatugenColors { id: theme }

    Rectangle {
        anchors.fill: parent
        radius: 18
        color: theme.base
        border.color: theme.surface1

        ColumnLayout {
            anchors.centerIn: parent
            width: Math.min(parent.width - 64, 620)
            spacing: 18

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Updates are managed by NixOS"
                color: theme.text
                font.family: "JetBrains Mono"
                font.pixelSize: 24
                font.bold: true
            }

            Text {
                Layout.fillWidth: true
                text: "The upstream curl installer is intentionally disabled. This audited port is updated through /etc/nixos so every change remains reviewable and reversible."
                color: theme.subtext0
                font.family: "JetBrains Mono"
                font.pixelSize: 14
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }
}
