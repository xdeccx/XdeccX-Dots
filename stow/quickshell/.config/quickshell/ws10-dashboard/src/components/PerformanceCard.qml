import QtQuick
import QtQuick.Layouts
import ".."

GlassCard {
    id: root
    required property var dashState
    title: "SYSTEM PERFORMANCE & LOCAL AI"

    component ThinBar: Rectangle {
        property real ratio: 0
        Layout.fillWidth: true
        height: 5
        radius: 2.5
        color: Theme.trackBg

        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, parent.ratio))
            height: parent.height
            radius: 2.5
            color: Theme.barFill
            Behavior on width { NumberAnimation { duration: 250 } }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 0

        // 1. CPU Usage + Sparkline
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "CPU Usage"
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: Theme.textPrimary
                    Layout.fillWidth: true
                }
                Text {
                    text: Math.round(root.dashState.cpuPct) + "%"
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: Theme.textBright
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 54
                radius: 6
                color: Qt.rgba(1, 1, 1, 0.025)
                border.color: Theme.divider
                border.width: 1
                clip: true

                SparklineCanvas {
                    anchors.fill: parent
                    anchors.margins: 2
                    values: root.dashState.cpuHistory
                }
            }
        }

        Item { Layout.fillHeight: true }

        // 2. RAM Usage
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "RAM Usage"
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: Theme.textPrimary
                    Layout.fillWidth: true
                }
                Text {
                    text: (root.dashState.ram.percent || 0) + "% (" +
                          (root.dashState.ram.used_gb || 0).toFixed(1) + " / " +
                          (root.dashState.ram.total_gb || 0).toFixed(1) + " GB)"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textMuted
                    elide: Text.ElideRight
                }
            }

            ThinBar {
                ratio: (root.dashState.ram.percent || 0) / 100.0
            }
        }

        Item { Layout.fillHeight: true }

        // 3. GPU / VRAM
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "GPU / VRAM"
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: Theme.textPrimary
                    Layout.fillWidth: true
                }
                Text {
                    text: {
                        let g = root.dashState.gpu;
                        if (!g || !g.available) return "No telemetry";
                        let vram = (g.vram_used_mb !== null && g.vram_total_mb)
                            ? (" • " + g.vram_used_mb + "/" + g.vram_total_mb + " MB")
                            : "";
                        return g.busy + "% • " + g.temp + "°C" + vram;
                    }
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textMuted
                    elide: Text.ElideRight
                }
            }

            ThinBar {
                ratio: {
                    let g = root.dashState.gpu;
                    if (!g || !g.vram_total_mb) return 0;
                    return (g.vram_used_mb || 0) / g.vram_total_mb;
                }
            }
        }

        Item { Layout.fillHeight: true }

        // 4. Local AI (Ollama)
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: "Local AI (Ollama)"
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: Theme.textPrimary
                    Layout.fillWidth: true
                }
                Rectangle {
                    width: 7
                    height: 7
                    radius: 3.5
                    color: Theme.statusColor(root.dashState.services.ollama ? root.dashState.services.ollama.state : "offline")
                }
            }
            Text {
                Layout.fillWidth: true
                text: {
                    let o = root.dashState.services.ollama;
                    if (!o) return "Model: -- • OFFLINE";
                    return "Model: " + (o.model || "qwen3:8b") + " • " + (o.status_word || "IDLE");
                }
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.textMuted
                elide: Text.ElideRight
            }
        }

        Item { Layout.fillHeight: true }

        // 5. Disk Usage
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "Disk Usage"
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: Theme.textPrimary
                    Layout.fillWidth: true
                }
                Text {
                    text: "/: " + (root.dashState.disks.root_pct || 0) + "% • /home: " + (root.dashState.disks.home_pct || 0) + "%"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textMuted
                    elide: Text.ElideRight
                }
            }

            ThinBar {
                ratio: (root.dashState.disks.root_pct || 0) / 100.0
            }
        }
    }
}
