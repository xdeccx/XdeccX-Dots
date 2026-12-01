pragma Singleton
import QtQuick

QtObject {
    readonly property string fontFamily: "JetBrainsMono Nerd Font"

    readonly property color cardBg: Qt.rgba(12 / 255, 12 / 255, 16 / 255, 0.70)
    readonly property color cardBorder: Qt.rgba(1, 1, 1, 0.08)
    readonly property color cardBorderHover: Qt.rgba(1, 1, 1, 0.16)

    readonly property color pillBg: Qt.rgba(1, 1, 1, 0.045)
    readonly property color toggleBg: Qt.rgba(1, 1, 1, 0.035)
    readonly property color pillHover: Qt.rgba(1, 1, 1, 0.10)
    readonly property color pillActiveBg: Qt.rgba(1, 1, 1, 0.12)
    readonly property color pillActiveBorder: Qt.rgba(1, 1, 1, 0.28)
    readonly property color divider: Qt.rgba(1, 1, 1, 0.06)
    readonly property color dividerSubtle: Qt.rgba(1, 1, 1, 0.05)

    readonly property color inputBg: Qt.rgba(1, 1, 1, 0.04)
    readonly property color trackBg: Qt.rgba(1, 1, 1, 0.08)
    readonly property color barFill: "#CBD5E1"
    readonly property color sparkStroke: "#94A3B8"

    readonly property color titleColor: "#D4D4DC"
    readonly property color textPrimary: "#ECECF2"
    readonly property color textBright: "#F4F4F8"
    readonly property color textMuted: "#7E7E8C"
    readonly property color textDim: "#4A4A55"
    readonly property color textLog: "#A1A1B0"

    readonly property color statusOnline: "#4ADE80"
    readonly property color statusActive: "#38BDF8"
    readonly property color statusOffline: "#52525E"

    readonly property color badgeHighBg: Qt.rgba(239 / 255, 68 / 255, 68 / 255, 0.15)
    readonly property color badgeHighText: "#F87171"
    readonly property color badgeHighBorder: Qt.rgba(239 / 255, 68 / 255, 68 / 255, 0.28)

    readonly property color badgeMedBg: Qt.rgba(245 / 255, 158 / 255, 11 / 255, 0.15)
    readonly property color badgeMedText: "#FBBF24"
    readonly property color badgeMedBorder: Qt.rgba(245 / 255, 158 / 255, 11 / 255, 0.28)

    readonly property color badgeNormalBg: Qt.rgba(59 / 255, 130 / 255, 246 / 255, 0.15)
    readonly property color badgeNormalText: "#60A5FA"
    readonly property color badgeNormalBorder: Qt.rgba(59 / 255, 130 / 255, 246 / 255, 0.28)

    function statusColor(stateName) {
        if (stateName === "online") return statusOnline;
        if (stateName === "active") return statusActive;
        return statusOffline;
    }
}
