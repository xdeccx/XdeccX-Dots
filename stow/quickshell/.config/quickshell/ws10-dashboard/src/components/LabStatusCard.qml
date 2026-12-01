import QtQuick
import QtQuick.Layouts
import ".."

GlassCard {
    id: root
    required property var dashState
    title: (root.dashState.config.cards && root.dashState.config.cards.lab_title)
        ? root.dashState.config.cards.lab_title
        : "LAB & HOMELAB STATUS"

    readonly property var serviceList: {
        let conf = root.dashState.config.services || {};
        let keys = ["node", "tailscale", "web", "process", "ollama"];
        let out = [];
        for (let i = 0; i < keys.length; i++) {
            let key = keys[i];
            let entry = conf[key] || {};
            out.push({
                name: entry.label || key,
                data: root.dashState.services[key] || { state: "offline", detail: "IDLE" }
            });
        }
        return out;
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 7

        Repeater {
            model: root.serviceList
            delegate: RowLayout {
                required property var modelData
                Layout.fillWidth: true
                spacing: 10

                Rectangle {
                    width: 7
                    height: 7
                    radius: 3.5
                    Layout.alignment: Qt.AlignTop
                    Layout.topMargin: 5
                    color: Theme.statusColor(modelData.data ? modelData.data.state : "offline")
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 1

                    Text {
                        Layout.fillWidth: true
                        text: modelData.name
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: Theme.textPrimary
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: modelData.data ? modelData.data.detail : "IDLE"
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        color: Theme.textMuted
                        elide: Text.ElideRight
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }

        PillButton {
            Layout.fillWidth: true
            text: "⏻  " + (((root.dashState.config.services || {}).wol || {}).label || "Wake-on-LAN Trigger")
            pixelSize: 11
            padV: 6
            onClicked: root.dashState.runAction("wol")
        }
    }
}
