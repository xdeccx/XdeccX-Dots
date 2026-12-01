import QtQuick
import QtQuick.Layouts
import ".."

GlassCard {
    id: root
    required property var dashState
    title: (root.dashState.config.weather && root.dashState.config.weather.card_title)
        ? root.dashState.config.weather.card_title
        : "WEATHER"

    function iconColor(ic) {
        if (ic === "☀" || ic === "⛅") return "#FBBF24";
        return "#94A3B8";
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 6

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                text: root.dashState.weather.city
                    || ((root.dashState.config.weather && root.dashState.config.weather.city) || "London")
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.textMuted
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                Text {
                    text: root.dashState.weather.temp || "--°C"
                    font.family: Theme.fontFamily
                    font.pixelSize: 28
                    font.weight: Font.Bold
                    color: Theme.textBright
                }

                Text {
                    Layout.fillWidth: true
                    text: root.dashState.weather.condition || "Loading..."
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: Theme.textPrimary
                    elide: Text.ElideRight
                    Layout.alignment: Qt.AlignVCenter
                }
            }

            Text {
                Layout.fillWidth: true
                text: "Humidity: " + (root.dashState.weather.humidity || "--%") +
                      " • Wind: " + (root.dashState.weather.wind || "--") +
                      " • Sunset: " + (root.dashState.weather.sunset || "--:--")
                font.family: Theme.fontFamily
                font.pixelSize: 10
                color: Theme.textMuted
                elide: Text.ElideRight
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.divider
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: root.dashState.weather.forecast || []
                delegate: Item {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: fCol.implicitHeight

                    ColumnLayout {
                        id: fCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        spacing: 2

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData.day || ""
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.textMuted
                        }
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData.icon || "☁"
                            font.family: Theme.fontFamily
                            font.pixelSize: 17
                            color: root.iconColor(modelData.icon || "☁")
                        }
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData.temp || "--°C"
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: Theme.textBright
                        }
                    }
                }
            }
        }
    }
}
