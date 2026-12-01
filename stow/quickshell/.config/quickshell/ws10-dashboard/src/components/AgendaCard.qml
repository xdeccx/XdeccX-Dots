import QtQuick
import QtQuick.Layouts
import ".."

GlassCard {
    id: root
    required property var dashState
    title: (root.dashState.config.agenda && root.dashState.config.agenda.card_title)
        ? root.dashState.config.agenda.card_title
        : "AGENDA & DELIVERABLES"

    property int viewYear: new Date().getFullYear()
    property int viewMonth: new Date().getMonth() // 0..11

    readonly property var monthNames: [
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December"
    ]

    readonly property var calendarCells: {
        let cells = [];
        let first = new Date(viewYear, viewMonth, 1);
        let startOffset = (first.getDay() + 6) % 7; // Monday = 0
        let daysInMonth = new Date(viewYear, viewMonth + 1, 0).getDate();
        let daysInPrev = new Date(viewYear, viewMonth, 0).getDate();

        let now = new Date();
        let todayY = now.getFullYear();
        let todayM = now.getMonth();
        let todayD = now.getDate();

        for (let i = startOffset - 1; i >= 0; i--) {
            cells.push({ day: daysInPrev - i, current: false, today: false });
        }
        for (let d = 1; d <= daysInMonth; d++) {
            cells.push({
                day: d,
                current: true,
                today: (viewYear === todayY && viewMonth === todayM && d === todayD)
            });
        }
        let targetCells = (startOffset + daysInMonth) <= 35 ? 35 : 42;
        let rem = targetCells - cells.length;
        for (let d = 1; d <= rem; d++) {
            cells.push({ day: d, current: false, today: false });
        }
        return cells;
    }

    function prevMonth() {
        if (viewMonth === 0) { viewMonth = 11; viewYear -= 1; }
        else { viewMonth -= 1; }
    }

    function nextMonth() {
        if (viewMonth === 11) { viewMonth = 0; viewYear += 1; }
        else { viewMonth += 1; }
    }

    function badgeBg(prio) {
        if (prio === "HIGH") return Theme.badgeHighBg;
        if (prio === "MED") return Theme.badgeMedBg;
        return Theme.badgeNormalBg;
    }
    function badgeText(prio) {
        if (prio === "HIGH") return Theme.badgeHighText;
        if (prio === "MED") return Theme.badgeMedText;
        return Theme.badgeNormalText;
    }
    function badgeBorder(prio) {
        if (prio === "HIGH") return Theme.badgeHighBorder;
        if (prio === "MED") return Theme.badgeMedBorder;
        return Theme.badgeNormalBorder;
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 10

        // Centered subtitle pill
        Rectangle {
            Layout.fillWidth: true
            height: 26
            radius: 7
            color: Theme.pillBg
            border.color: Theme.cardBorder
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: (root.dashState.config.agenda && root.dashState.config.agenda.subtitle)
                    ? root.dashState.config.agenda.subtitle
                    : "University / Work"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
                color: Theme.textPrimary
                elide: Text.ElideRight
            }
        }

        // Month Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            PillButton {
                text: "<"
                pixelSize: 11
                padH: 8
                padV: 3
                onClicked: root.prevMonth()
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: root.monthNames[root.viewMonth] + " " + root.viewYear
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: Theme.textBright
            }

            PillButton {
                text: ">"
                pixelSize: 11
                padH: 8
                padV: 3
                onClicked: root.nextMonth()
            }
        }

        // Weekday labels + 7x6 Grid
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            GridLayout {
                Layout.fillWidth: true
                columns: 7
                columnSpacing: 2

                Repeater {
                    model: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
                    delegate: Text {
                        required property string modelData
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        color: Theme.textMuted
                    }
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 7
                columnSpacing: 2
                rowSpacing: 3

                Repeater {
                    model: root.calendarCells
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        height: 24
                        radius: 6
                        color: modelData.today ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                        border.color: modelData.today ? Qt.rgba(1, 1, 1, 0.35) : "transparent"
                        border.width: modelData.today ? 1 : 0

                        Text {
                            anchors.centerIn: parent
                            text: String(modelData.day)
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.weight: modelData.today ? Font.Bold : Font.Normal
                            color: modelData.today
                                ? Theme.textBright
                                : (modelData.current ? Theme.textPrimary : Theme.textDim)
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.divider
        }

        // Deliverables / Exams List
        ListView {
            id: agendaList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 0
            model: root.dashState.agenda

            delegate: Item {
                required property var modelData
                required property int index
                width: agendaList.width
                height: Math.max(46, Math.floor(agendaList.height / Math.max(1, agendaList.count)))

                RowLayout {
                    anchors.fill: parent
                    anchors.topMargin: 6
                    anchors.bottomMargin: 6
                    spacing: 8

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2

                        Text {
                            Layout.fillWidth: true
                            text: modelData.subject || ""
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            text: modelData.title || ""
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.textMuted
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        property string prio: (modelData.priority || "NORMAL").toUpperCase()
                        implicitWidth: badgeLbl.implicitWidth + 12
                        implicitHeight: 20
                        radius: 5
                        Layout.alignment: Qt.AlignVCenter
                        color: root.badgeBg(prio)
                        border.color: root.badgeBorder(prio)
                        border.width: 1

                        Text {
                            id: badgeLbl
                            anchors.centerIn: parent
                            text: parent.prio
                            font.family: Theme.fontFamily
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            color: root.badgeText(parent.prio)
                        }
                    }
                }

                Rectangle {
                    visible: index < agendaList.count - 1
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: Theme.divider
                }
            }
        }
    }
}
