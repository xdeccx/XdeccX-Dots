import QtQuick
import ".."

Rectangle {
    id: btn
    property string text: ""
    property bool active: false
    property color baseBg: Theme.pillBg
    property int pixelSize: 11
    property int hAlign: Text.AlignHCenter
    property int padH: 10
    property int padV: 5
    signal clicked()

    implicitHeight: label.implicitHeight + padV * 2
    implicitWidth: label.implicitWidth + padH * 2
    radius: 7
    color: active ? Theme.pillActiveBg : (ma.containsMouse ? Theme.pillHover : baseBg)
    border.color: active ? Theme.pillActiveBorder : (ma.containsMouse ? Theme.cardBorderHover : Theme.cardBorder)
    border.width: 1

    Behavior on color { ColorAnimation { duration: 120 } }
    Behavior on border.color { ColorAnimation { duration: 120 } }

    Text {
        id: label
        anchors.fill: parent
        anchors.leftMargin: btn.padH
        anchors.rightMargin: btn.padH
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: btn.hAlign
        text: btn.text
        font.family: Theme.fontFamily
        font.pixelSize: btn.pixelSize
        font.weight: btn.active ? Font.DemiBold : Font.Medium
        color: btn.active ? Theme.textBright : Theme.textPrimary
        elide: Text.ElideRight
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }
}
