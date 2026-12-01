import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import "ClockLogic.js" as Logic

ShellRoot {
    id: root

    // ── Typography ────────────────────────────────────────────────
    property int timeSize: 120
    property int secondsSize: 56
    property int cursorSize: 56
    property int dateSize: 20
    property int lineGap: 8
    property real glowOpacity: 0.45
    property int glowOffset: 1

    // Keeps the dot-matrix look and tabular digits.
    property var dotMatrixAxes: ({ "ROND": 0 })
    property var tabularFeatures: ({ "tnum": 1 })

    FontLoader {
        id: dotoLoader
        source: Qt.resolvedUrl("fonts/Doto-Variable.ttf")
    }

    readonly property string fontFamily: (dotoLoader.status === FontLoader.Ready
                                          && dotoLoader.name !== "")
                                         ? dotoLoader.name : "monospace"

    // ── Wallust colors (live, read-only) ──────────────────────────
    FileView {
        id: wallustFile
        path: Quickshell.env("HOME") + "/.config/quickshell/qml_color.json"
        watchChanges: true
        onFileChanged: reload()

        JsonAdapter {
            id: wallust
            property string background
            property string foreground
            property string primaryText
            property string secondaryText
            property string accentPrimary
            property string borderPrimary
            property string color15
            property string color1
            property string color8
        }
    }

    readonly property color bgColor: wallust.background || "#00000000"
    readonly property color fgColor: wallust.foreground || wallust.primaryText || "#e5e5e5"
    readonly property color mutedColor: wallust.secondaryText || wallust.color8
                                        || wallust.color15 || "#7a7a7a"
    readonly property color accentColor: wallust.accentPrimary || wallust.borderPrimary
                                         || wallust.color1 || "#ff2a2a"
    readonly property color glowColor: Qt.rgba(accentColor.r, accentColor.g,
                                               accentColor.b, glowOpacity)

    // ── Second animation state ────────────────────────────────────
    property string displayedSeconds: Logic.pad2(new Date().getSeconds())
    property string targetSeconds: displayedSeconds
    property bool typing: false
    property int transitionGeneration: 0
    property var timeline: []
    property int timelineIndex: 0
    property double transitionStartedAt: 0
    property bool cursorVisible: true

    function scheduleNextTick() {
        secondTimer.interval = Logic.nextSecondDelay(new Date());
        secondTimer.restart();
    }

    function tick() {
        var now = new Date();
        var seconds = Logic.pad2(now.getSeconds());
        if (seconds !== targetSeconds) {
            startTransition(seconds);
        }
        scheduleNextTick();
    }

    function startTransition(newSeconds) {
        if (typing) {
            finishTransition();
        }

        transitionGeneration += 1;
        animTimer.stop();
        targetSeconds = newSeconds;

        var diff = Logic.diffDigits(displayedSeconds, newSeconds);
        timeline = Logic.buildTimeline(diff.deleteCount, diff.insertText);
        timelineIndex = 0;

        if (timeline.length === 0) {
            finishTransition();
            return;
        }

        typing = true;
        cursorVisible = true;
        transitionStartedAt = Date.now();
        runNextStep(transitionGeneration);
    }

    function runNextStep(generation) {
        if (generation !== transitionGeneration) {
            return;
        }

        if (timelineIndex >= timeline.length) {
            finishTransition();
            return;
        }

        var step = timeline[timelineIndex];
        timelineIndex += 1;

        if (step.op === "delete") {
            displayedSeconds = displayedSeconds.slice(
                0, Math.max(0, displayedSeconds.length - 1));
        } else if (step.op === "insert") {
            displayedSeconds = displayedSeconds + String(step.char);
        } else if (step.op === "finish") {
            finishTransition();
            return;
        }

        if (timelineIndex >= timeline.length) {
            finishTransition();
            return;
        }

        var next = timeline[timelineIndex];
        var elapsed = Date.now() - transitionStartedAt;
        animTimer.interval = Math.max(0, next.at - elapsed);
        animTimer.restart();
    }

    function finishTransition() {
        animTimer.stop();
        displayedSeconds = targetSeconds;
        typing = false;
        cursorVisible = true;
        timeline = [];
        timelineIndex = 0;
    }

    Timer {
        id: secondTimer
        repeat: false
        interval: 1000
        onTriggered: root.tick()
    }

    Timer {
        id: animTimer
        repeat: false
        interval: 0
        onTriggered: root.runNextStep(root.transitionGeneration)
    }

    // Hard on/off blink (steps(1) equivalent), solid while typing.
    Timer {
        id: blinkTimer
        interval: 500
        repeat: true
        running: !root.typing
        onTriggered: root.cursorVisible = !root.cursorVisible
    }

    Component.onCompleted: {
        var now = new Date();
        displayedSeconds = Logic.pad2(now.getSeconds());
        targetSeconds = displayedSeconds;
        scheduleNextTick();
    }

    Component.onDestruction: {
        secondTimer.stop();
        animTimer.stop();
        blinkTimer.stop();
    }

    // One window per monitor, matching the position of the old modern-clock
    // (top center, 90px breathing room).
    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData
            screen: modelData

            anchors.top: true
            anchors.right: true
            anchors.left: true
            anchors.bottom: true
            margins.top: 0
            margins.right: 0
            margins.left: 0
            margins.bottom: 0

        readonly property var hyprMon: Hyprland.monitorFor(modelData)
        readonly property int activeWsId: (hyprMon && hyprMon.activeWorkspace) ? hyprMon.activeWorkspace.id : 0
        visible: activeWsId !== 10

        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "clock-widget"
        WlrLayershell.exclusiveZone: -1
        color: "transparent"

        SystemClock {
            id: clock
            precision: SystemClock.Seconds
        }

        // Optional local backdrop (never paints the whole screen).
        Rectangle {
            id: backdrop
            anchors.centerIn: container
            width: container.width + 32
            height: container.height + 24
            radius: 12
            color: root.bgColor
            opacity: 0.12
            visible: root.bgColor.a > 0
        }

        Column {
            id: container
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.topMargin: 90
            spacing: root.lineGap

            // ── Time line: HH:MM : SS █ ───────────────────────────
            Item {
                id: timeLine

                Accessible.role: Accessible.StaticText
                Accessible.name: Logic.formatTimeParts(clock.date).hoursMinutes
                                 + ":" + Logic.formatTimeParts(clock.date).seconds
                Accessible.description: dateLine.accessibleName

                readonly property real secondsWidth: secondsMetrics.advanceWidth
                readonly property real cursorWidth: cursorMetrics.advanceWidth

                implicitWidth: hoursMinutes.implicitWidth
                               + secondsColon.implicitWidth
                               + secondsWidth
                               + cursorWidth
                               + 4
                implicitHeight: Math.max(hoursMinutes.implicitHeight,
                                         secondsText.implicitHeight,
                                         cursor.implicitHeight)
                width: implicitWidth
                height: implicitHeight

                // Fixed "88" advance reserves tabular width. TextMetrics does not
                // accept font.features, so tnum is not applied to this measurement.
                TextMetrics {
                    id: secondsMetrics
                    font: secondsText.font
                    text: "88"
                }

                TextMetrics {
                    id: cursorMetrics
                    font: cursor.font
                    text: "█"
                }

                // Terminal glow: 1px offset accent copies (PLAN 4.3 fallback).
                // Text copies are used instead of MultiEffect because the effect
                // re-renders its source ignoring the source opacity, which froze
                // the cursor blink, and double-composited the glyph edges.
                Text {
                    id: colonGlow
                    z: -1
                    text: secondsColon.text
                    anchors.left: secondsColon.left
                    anchors.leftMargin: root.glowOffset
                    anchors.baseline: secondsColon.baseline
                    anchors.baselineOffset: root.glowOffset
                    font: secondsColon.font
                    color: root.glowColor
                }

                Text {
                    id: secondsGlow
                    z: -1
                    text: secondsText.text
                    anchors.left: secondsText.left
                    anchors.leftMargin: root.glowOffset
                    anchors.baseline: secondsText.baseline
                    anchors.baselineOffset: root.glowOffset
                    width: secondsText.width
                    horizontalAlignment: Text.AlignLeft
                    font: secondsText.font
                    color: root.glowColor
                }

                Text {
                    id: cursorGlow
                    z: -1
                    text: cursor.text
                    opacity: cursor.opacity
                    anchors.left: cursor.left
                    anchors.leftMargin: root.glowOffset
                    anchors.baseline: cursor.baseline
                    anchors.baselineOffset: root.glowOffset
                    width: cursor.width
                    horizontalAlignment: Text.AlignLeft
                    font: cursor.font
                    color: root.glowColor
                }

                Text {
                    id: hoursMinutes
                    x: 0
                    y: 0
                    text: Logic.formatTimeParts(clock.date).hoursMinutes
                    font.family: root.fontFamily
                    font.pixelSize: root.timeSize
                    font.weight: Font.Bold
                    font.variableAxes: root.dotMatrixAxes
                    font.features: root.tabularFeatures
                    font.letterSpacing: 0
                    color: root.fgColor
                }

                Text {
                    id: secondsColon
                    text: ":"
                    anchors.left: hoursMinutes.right
                    anchors.baseline: hoursMinutes.baseline
                    font.family: root.fontFamily
                    font.pixelSize: root.secondsSize
                    font.weight: Font.Bold
                    font.variableAxes: root.dotMatrixAxes
                    font.features: root.tabularFeatures
                    color: root.mutedColor
                }

                Text {
                    id: secondsText
                    text: root.displayedSeconds
                    anchors.left: secondsColon.right
                    anchors.baseline: hoursMinutes.baseline
                    width: timeLine.secondsWidth
                    horizontalAlignment: Text.AlignLeft
                    font.family: root.fontFamily
                    font.pixelSize: root.secondsSize
                    font.weight: Font.Bold
                    font.variableAxes: root.dotMatrixAxes
                    font.features: root.tabularFeatures
                    color: root.accentColor
                }

                Text {
                    id: cursor
                    text: "█"
                    anchors.left: secondsText.right
                    anchors.baseline: hoursMinutes.baseline
                    width: timeLine.cursorWidth
                    horizontalAlignment: Text.AlignLeft
                    font.family: root.fontFamily
                    font.pixelSize: root.cursorSize
                    font.weight: Font.Bold
                    font.variableAxes: root.dotMatrixAxes
                    color: root.accentColor
                    opacity: root.typing ? 1 : (root.cursorVisible ? 1 : 0)
                }
            }

            // ── Date line: weekday, DD ────────────────────────────
            Row {
                id: dateLine
                x: 0
                spacing: 0

                Accessible.role: Accessible.StaticText
                Accessible.name: accessibleName

                readonly property string accessibleName: weekdayText.text + dayText.text

                Text {
                    id: weekdayText
                    text: Logic.weekdayLower(clock.date)
                    font.family: root.fontFamily
                    font.pixelSize: root.dateSize
                    font.weight: Font.Medium
                    font.variableAxes: root.dotMatrixAxes
                    font.features: root.tabularFeatures
                    color: root.mutedColor
                }

                Text {
                    id: dayText
                    text: ", " + Logic.dayNumber(clock.date)
                    font.family: root.fontFamily
                    font.pixelSize: root.dateSize
                    font.weight: Font.Medium
                    font.variableAxes: root.dotMatrixAxes
                    font.features: root.tabularFeatures
                    color: root.accentColor
                }
            }
        }
    }
    }
}
