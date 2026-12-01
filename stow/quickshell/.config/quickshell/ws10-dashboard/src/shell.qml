import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "components" as Components

ShellRoot {
    id: root

    // Evaluate whether any monitor currently shows Workspace 10
    property bool anyWs10Visible: false

    function recomputeAnyWs10() {
        let found = false;
        let screens = Quickshell.screens;
        for (let i = 0; i < screens.length; i++) {
            let mon = Hyprland.monitorFor(screens[i]);
            if (mon && mon.activeWorkspace && mon.activeWorkspace.id === 10) {
                found = true;
                break;
            }
        }
        if (anyWs10Visible !== found) {
            anyWs10Visible = found;
            if (!found) {
                appState.scratchpadFocused = false;
                appState.scratchpadHovered = false;
            }
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "workspace" || event.name === "workspacev2" || event.name === "focusedmon" || event.name === "focusedmonv2") {
                root.recomputeAnyWs10();
            }
        }
    }

    Component.onCompleted: recomputeAnyWs10()

    DashboardState {
        id: appState
        activeOnAnyScreen: root.anyWs10Visible
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            readonly property var hyprMon: Hyprland.monitorFor(modelData)
            readonly property int activeWsId: (hyprMon && hyprMon.activeWorkspace) ? hyprMon.activeWorkspace.id : 0
            readonly property bool isWs10: activeWsId === 10

            onIsWs10Changed: root.recomputeAnyWs10()

            visible: isWs10
            color: "transparent"

            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.namespace: "quickshell:ws10-dashboard"
            WlrLayershell.exclusiveZone: -1
            WlrLayershell.keyboardFocus: (isWs10 && (appState.scratchpadFocused || appState.scratchpadHovered))
                ? WlrKeyboardFocus.OnDemand
                : WlrKeyboardFocus.None

            HyprlandFocusGrab {
                id: focusGrab
                active: win.isWs10 && appState.scratchpadFocused
                windows: [win]
                onCleared: {
                    appState.scratchpadFocused = false;
                    gridRow.forceActiveFocus();
                }
            }

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            // Release scratchpad focus if clicking outside the note input
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                onPressed: (mouse) => {
                    if (!appState.scratchpadHovered) {
                        appState.scratchpadFocused = false;
                        gridRow.forceActiveFocus();
                    }
                    mouse.accepted = false;
                }
            }

            RowLayout {
                id: gridRow
                anchors.fill: parent
                anchors.topMargin: 50
                anchors.bottomMargin: 74
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                spacing: 16

                // COLUNA 1 (36% / 45% / 19%)
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.minimumWidth: 0
                    Layout.fillHeight: true
                    spacing: 14

                    Components.LabStatusCard {
                        dashState: appState
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 36
                    }
                    Components.ProjectsHubCard {
                        dashState: appState
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 45
                    }
                    Components.SystemLogsCard {
                        dashState: appState
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 19
                    }
                }

                // COLUNA 2 (48% / 52% com 26px de respiro para o pico da montanha)
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.minimumWidth: 0
                    Layout.fillHeight: true
                    spacing: 26

                    Components.PerformanceCard {
                        dashState: appState
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 48
                    }
                    Components.ScratchpadCard {
                        dashState: appState
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 52
                    }
                }

                // COLUNA 3 (68% / 32%)
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.minimumWidth: 0
                    Layout.fillHeight: true
                    spacing: 14

                    Components.AgendaCard {
                        dashState: appState
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 68
                    }
                    Components.PomodoroCard {
                        dashState: appState
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 32
                    }
                }

                // COLUNA 4 (26% / 38% / 36%)
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.minimumWidth: 0
                    Layout.fillHeight: true
                    spacing: 14

                    Components.WeatherCard {
                        dashState: appState
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 26
                    }
                    Components.AudioMediaCard {
                        dashState: appState
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 38
                    }
                    Components.QuickTogglesCard {
                        dashState: appState
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: 36
                    }
                }
            }
        }
    }
}
