import QtQuick
import QtQuick.Layouts
import ".."

Rectangle {
    id: card
    property string title: ""
    default property alias bodyContent: innerCol.data

    color: Theme.cardBg
    border.color: Theme.cardBorder
    border.width: 1
    radius: 12
    clip: true

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 14
        anchors.bottomMargin: 14
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        spacing: 10

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8
            visible: card.title !== ""

            Text {
                Layout.fillWidth: true
                text: card.title.toUpperCase()
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.weight: Font.DemiBold
                font.letterSpacing: 0.9
                color: Theme.titleColor
                elide: Text.ElideRight
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.divider
            }
        }

        ColumnLayout {
            id: innerCol
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6
        }
    }
}
