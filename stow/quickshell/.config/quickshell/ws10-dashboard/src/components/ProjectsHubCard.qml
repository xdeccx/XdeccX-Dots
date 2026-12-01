import QtQuick
import QtQuick.Layouts
import ".."

GlassCard {
    id: root
    required property var dashState
    title: (root.dashState.config.cards && root.dashState.config.cards.projects_title)
        ? root.dashState.config.cards.projects_title
        : "PROJECTS HUB & DEV BOARD"

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 7

        Repeater {
            model: root.dashState.projects
            delegate: RowLayout {
                required property var modelData
                Layout.fillWidth: true
                spacing: 10

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.rightMargin: 2
                    spacing: 1

                    Text {
                        Layout.fillWidth: true
                        text: modelData.name || ""
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: Theme.textPrimary
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: modelData.meta || ""
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        color: Theme.textMuted
                        elide: Text.ElideRight
                    }
                }

                PillButton {
                    text: modelData.action_label || "Open"
                    pixelSize: 10
                    padH: 9
                    padV: 4
                    Layout.alignment: Qt.AlignVCenter
                    onClicked: root.dashState.runAction("project", modelData.key)
                }
            }
        }

        Item { Layout.fillHeight: true }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.divider
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            PillButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                text: "Open Editor"
                pixelSize: 10
                padH: 6
                padV: 5
                onClicked: root.dashState.runAction("open_editor")
            }
            PillButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                text: "Terminal"
                pixelSize: 10
                padH: 6
                padV: 5
                onClicked: root.dashState.runAction("launch_terminal")
            }
            PillButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                text: "Restart Service"
                pixelSize: 10
                padH: 6
                padV: 5
                onClicked: root.dashState.runAction("restart_service", "web")
            }
        }
    }
}
