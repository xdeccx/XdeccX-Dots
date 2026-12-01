import QtQuick
import QtQuick.Layouts
import ".."

GlassCard {
    id: root
    required property var dashState
    title: (root.dashState.config.cards && root.dashState.config.cards.toggles_title)
        ? root.dashState.config.cards.toggles_title
        : "QUICK TOGGLES & AUTOMATION"

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 6

        Repeater {
            model: root.dashState.config.toggles || []
            delegate: PillButton {
                required property var modelData
                Layout.fillWidth: true
                Layout.fillHeight: true
                hAlign: Text.AlignLeft
                padH: 12
                padV: 4
                pixelSize: 11
                baseBg: Theme.toggleBg
                active: modelData.state === "gamemode" ? root.dashState.gameModeOn : false
                text: (modelData.icon || "•") + "  " + (modelData.label || modelData.action || "")
                    + (modelData.state === "gamemode"
                        ? ": " + (root.dashState.gameModeOn ? "ON" : "OFF")
                        : "")
                onClicked: root.dashState.runAction(modelData.action, modelData.service || "")
            }
        }
    }
}
