import QtQuick
import QtQuick.Layouts
import ".."

GlassCard {
    id: root
    required property var dashState
    title: (root.dashState.config.cards && root.dashState.config.cards.logs_title)
        ? root.dashState.config.cards.logs_title
        : "SYSTEM LOGS"

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 5

        Repeater {
            model: root.dashState.logs
            delegate: RowLayout {
                required property string modelData
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: "•"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textMuted
                    Layout.alignment: Qt.AlignTop
                }

                Text {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: modelData
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    color: Theme.textLog
                    elide: Text.ElideRight
                }
            }
        }

        Item { Layout.fillHeight: true }
    }
}
