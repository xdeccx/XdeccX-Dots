import QtQuick
import QtQuick.Layouts
import ".."

GlassCard {
    id: root
    required property var dashState
    title: "AUDIO & MEDIA MATRIX"

    property int vizTick: 0

    Timer {
        interval: 140
        repeat: true
        running: root.dashState.activeOnAnyScreen && root.dashState.mediaPlaying
        onTriggered: root.vizTick = (root.vizTick + 1) % 1000
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 9

        // MPRIS Track Row
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                width: 44
                height: 44
                radius: 6
                color: Theme.pillBg
                border.color: Theme.cardBorder
                border.width: 1
                clip: true

                Image {
                    anchors.fill: parent
                    source: root.dashState.trackArtUrl
                    fillMode: Image.PreserveAspectCrop
                    visible: root.dashState.trackArtUrl !== ""
                    asynchronous: true
                }

                Text {
                    anchors.centerIn: parent
                    visible: root.dashState.trackArtUrl === ""
                    text: "♪"
                    font.family: Theme.fontFamily
                    font.pixelSize: 18
                    color: Theme.textMuted
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.dashState.mediaToggle()
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: root.dashState.trackDisplay
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Theme.textPrimary
                    elide: Text.ElideRight

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.dashState.mediaToggle()
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: root.dashState.mediaPlaying ? "PLAYING" : "PAUSED"
                        font.family: Theme.fontFamily
                        font.pixelSize: 9
                        color: root.dashState.mediaPlaying ? Theme.statusOnline : Theme.textMuted
                        Layout.fillWidth: true
                    }

                    PillButton {
                        text: "⏮"
                        pixelSize: 10
                        padH: 6
                        padV: 2
                        onClicked: root.dashState.mediaPrev()
                    }
                    PillButton {
                        text: root.dashState.mediaPlaying ? "⏸" : "▶"
                        pixelSize: 10
                        padH: 6
                        padV: 2
                        onClicked: root.dashState.mediaToggle()
                    }
                    PillButton {
                        text: "⏭"
                        pixelSize: 10
                        padH: 6
                        padV: 2
                        onClicked: root.dashState.mediaNext()
                    }
                }
            }
        }

        // Subtle Symmetrical Thin Waveform / Visualizer
        RowLayout {
            Layout.fillWidth: true
            height: 22
            spacing: 3

            Repeater {
                model: 40
                delegate: Item {
                    required property int index
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    readonly property real factor: {
                        let dist = Math.abs(index - 19.5) / 20.0;
                        let env = Math.max(0.16, 1.0 - dist * 0.72);
                        let idleWave = 0.25 + 0.50 * Math.abs(Math.sin(index * 0.62));
                        if (!root.dashState.mediaPlaying) {
                            return Math.max(0.16, env * idleWave);
                        }
                        let liveWave = 0.30 + 0.70 * Math.abs(Math.sin(root.vizTick * 0.55 + index * 0.48));
                        return Math.max(0.16, env * liveWave);
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: 2
                        height: Math.max(3, parent.height * parent.factor)
                        radius: 1
                        color: root.dashState.mediaPlaying ? Theme.barFill : Qt.rgba(148 / 255, 163 / 255, 184 / 255, 0.45)
                        Behavior on height { NumberAnimation { duration: 110 } }
                    }
                }
            }
        }

        // Volume Slider (PipeWire)
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: root.dashState.sinkMuted ? "󰝟" : "󰕾"
                font.family: Theme.fontFamily
                font.pixelSize: 13
                color: Theme.textPrimary
            }

            Item {
                id: volSlider
                Layout.fillWidth: true
                height: 18

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 4
                    radius: 2
                    color: Theme.trackBg

                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, root.dashState.volumePct / 100.0))
                        height: parent.height
                        radius: 2
                        color: Theme.barFill
                    }
                }

                Rectangle {
                    width: 10
                    height: 10
                    radius: 5
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.max(0, Math.min(volSlider.width - width, (volSlider.width - width) * (root.dashState.volumePct / 100.0)))
                    color: Theme.textBright
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    function applyPos(mx) {
                        let pct = Math.round(Math.max(0, Math.min(100, (mx / width) * 100)));
                        root.dashState.setVolume(pct);
                    }
                    onPressed: (mouse) => applyPos(mouse.x)
                    onPositionChanged: (mouse) => { if (pressed) applyPos(mouse.x); }
                }
            }

            Text {
                text: root.dashState.volumePct + "%"
                font.family: Theme.fontFamily
                font.pixelSize: 10
                color: Theme.textMuted
                Layout.preferredWidth: 34
                horizontalAlignment: Text.AlignRight
            }
        }

        // Audio Output Sinks (3 pills)
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            readonly property string cat: root.dashState.outputCategoryActive()

            PillButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                text: "Headphones"
                active: parent.cat === "headphones"
                pixelSize: 10
                padH: 4
                padV: 5
                onClicked: root.dashState.selectOutputCategory("headphones")
            }
            PillButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                text: "Speakers"
                active: parent.cat === "speakers"
                pixelSize: 10
                padH: 4
                padV: 5
                onClicked: root.dashState.selectOutputCategory("speakers")
            }
            PillButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                text: "Bluetooth"
                active: parent.cat === "bluetooth"
                pixelSize: 10
                padH: 4
                padV: 5
                onClicked: root.dashState.selectOutputCategory("bluetooth")
            }
        }

        // Mic Controls (2 pills)
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            PillButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                text: root.dashState.micMuted ? "🎙 Mic: MUTED" : "🎙 Mic Mute"
                active: root.dashState.micMuted
                pixelSize: 10
                padH: 6
                padV: 5
                onClicked: root.dashState.toggleMicMute()
            }
            PillButton {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                text: root.dashState.noiseSuppressOn ? "Noise Suppress: ON" : "Noise Suppress"
                active: root.dashState.noiseSuppressOn
                pixelSize: 10
                padH: 6
                padV: 5
                onClicked: root.dashState.runAction("toggle_noise_suppress")
            }
        }
    }
}
