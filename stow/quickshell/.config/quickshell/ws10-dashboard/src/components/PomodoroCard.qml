import QtQuick
import QtQuick.Layouts
import ".."

GlassCard {
    id: root
    required property var dashState
    title: "POMODORO & TASK TIMER"

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 8

        Item { Layout.fillHeight: true }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: root.dashState.formatPomo(root.dashState.pomoRemainingSec)
            font.family: Theme.fontFamily
            font.pixelSize: 42
            font.weight: Font.Bold
            color: Theme.textBright
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: root.dashState.pomoBreakMode ? "Short Break" : "Focus Session"
            font.family: Theme.fontFamily
            font.pixelSize: 11
            color: Theme.textMuted
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 4
            spacing: 6

            PillButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                text: "▶ Start"
                active: root.dashState.pomoRunning
                pixelSize: 10
                padH: 4
                padV: 5
                onClicked: root.dashState.pomoStart()
            }
            PillButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                text: "⏸ Pause"
                pixelSize: 10
                padH: 4
                padV: 5
                onClicked: root.dashState.pomoPause()
            }
            PillButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                text: "Reset"
                pixelSize: 10
                padH: 4
                padV: 5
                onClicked: root.dashState.pomoReset()
            }
            PillButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                text: "Break: 5m"
                active: root.dashState.pomoBreakMode
                pixelSize: 10
                padH: 4
                padV: 5
                onClicked: root.dashState.pomoBreak()
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 2
            text: root.dashState.pomoCompletedToday + "/" + root.dashState.pomoDailyGoal + " Completed Today"
            font.family: Theme.fontFamily
            font.pixelSize: 10
            color: Theme.textMuted
        }

        Item { Layout.fillHeight: true }
    }
}
