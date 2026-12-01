import QtQuick
import QtQuick.Layouts
import ".."

GlassCard {
    id: root
    required property var dashState
    title: "DEV SCRATCHPAD / TODO"

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 8

        ListView {
            id: todoList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 2
            model: root.dashState.todos

            delegate: Item {
                id: rowItem
                required property var modelData
                width: todoList.width
                height: 32

                RowLayout {
                    anchors.fill: parent
                    spacing: 8

                    // Interactive checkbox
                    Rectangle {
                        width: 14
                        height: 14
                        radius: 3
                        color: modelData.done ? Theme.pillActiveBg : "transparent"
                        border.color: modelData.done ? Theme.textPrimary : Qt.rgba(1, 1, 1, 0.28)
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            visible: Boolean(modelData.done)
                            text: "✓"
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.textBright
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: modelData.text || ""
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.strikeout: Boolean(modelData.done)
                        color: modelData.done ? Theme.textMuted : Theme.textPrimary
                        elide: Text.ElideRight
                    }

                    // Discrete delete button on hover
                    Text {
                        text: "×"
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        color: delMa.containsMouse ? Theme.badgeHighText : Theme.textMuted
                        opacity: (rowMa.containsMouse || delMa.containsMouse) ? 1.0 : 0.0
                        Behavior on opacity { NumberAnimation { duration: 120 } }

                        MouseArea {
                            id: delMa
                            anchors.fill: parent
                            anchors.margins: -4
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.dashState.deleteTodo(modelData.id)
                        }
                    }
                }

                MouseArea {
                    id: rowMa
                    anchors.fill: parent
                    anchors.rightMargin: 22
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.dashState.toggleTodo(modelData.id)
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: Theme.dividerSubtle
                }
            }
        }

        // Fixed footer note input
        Rectangle {
            Layout.fillWidth: true
            height: 32
            radius: 7
            color: Theme.inputBg
            border.color: noteInput.activeFocus ? Theme.pillActiveBorder : Theme.cardBorder
            border.width: 1

            HoverHandler {
                onHoveredChanged: root.dashState.scratchpadHovered = hovered
            }

            TextInput {
                id: noteInput
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                verticalAlignment: TextInput.AlignVCenter
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.textPrimary
                selectionColor: Theme.pillActiveBg
                clip: true

                onActiveFocusChanged: {
                    root.dashState.scratchpadFocused = activeFocus;
                }

                Keys.onReturnPressed: {
                    if (text.trim() !== "") {
                        root.dashState.addTodo(text);
                        text = "";
                    }
                    focus = false;
                    root.dashState.scratchpadFocused = false;
                    root.dashState.scratchpadHovered = false;
                }
                Keys.onEnterPressed: Keys.onReturnPressed(event)
                Keys.onEscapePressed: {
                    focus = false;
                    root.dashState.scratchpadFocused = false;
                    root.dashState.scratchpadHovered = false;
                }

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    text: "Type quick note..."
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textMuted
                    visible: !noteInput.text && !noteInput.activeFocus
                }
            }
        }
    }
}
