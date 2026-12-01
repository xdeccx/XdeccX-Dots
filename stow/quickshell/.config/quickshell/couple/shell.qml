import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import QtQuick.Effects

// UMA janela POR MONITOR.
// Variants instancia o delegate uma vez por ecrã ligado e reage sozinho a
// `Quickshell.screensChanged` (monitores ligados/desligados em runtime):
// continua a ser UM processo `qs` a servir N ecrãs, sem duplicados.
ShellRoot {
Variants {
    model: Quickshell.screens
    PanelWindow {
    id: root
    required property var modelData
    screen: modelData

    anchors.bottom: true
    anchors.right: true

    // margens reduzidas em 20px para compensar a janela maior:
    // o card continua exatamente na mesma posição no ecrã
    margins.bottom: 20
    margins.right: 20

    readonly property var hyprMon: Hyprland.monitorFor(modelData)
    readonly property int activeWsId: (hyprMon && hyprMon.activeWorkspace) ? hyprMon.activeWorkspace.id : 0
    visible: activeWsId !== 10

    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "quickshell:couple"

    // janela um pouco maior para os corações poderem subir acima do card
    implicitWidth: 190
    implicitHeight: 190

    color: "transparent"

    readonly property int cardSize: 110
    readonly property int cardRadius: 24

    // =========================================================
    // WALLUST — CORES GERADAS PELO WALLPAPER
    // =========================================================

    FileView {
        id: wallustColors

        path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/quickshell/qml_color.json"

        watchChanges: true

        onFileChanged: reload()

        adapter: JsonAdapter {
            property string accentPrimary: "#ffffff"
            property string accentSecondary: "#ffffff"
            property string borderPrimary: "#ffffff"
            property string borderSecondary: "#ffffff"
            property string primaryText: "#ffffff"
            property string windowBackground: "#000000"
        }
    }

    // Cor principal usada na borda
    readonly property color accent: wallustColors.adapter.accentPrimary

    // Cores secundárias disponíveis
    readonly property color accentSecondary:
        wallustColors.adapter.accentSecondary

    readonly property color borderSecondary:
        wallustColors.adapter.borderSecondary

    readonly property color background:
        wallustColors.adapter.windowBackground

    readonly property color foreground:
        wallustColors.adapter.primaryText


    // =========================================================
    // CARD
    // =========================================================

    Item {
        id: card

        anchors.centerIn: parent

        width: root.cardSize
        height: root.cardSize

        scale: hover.hovered ? 1.05 : 1.0

        Behavior on scale {
            NumberAnimation {
                duration: 220
                easing.type: Easing.OutBack
            }
        }

        HoverHandler {
            id: hover
        }


        // =====================================================
        // CONTEÚDO — IMAGEM + VINHETA
        // =====================================================

        Item {
            id: content

            anchors.fill: parent

            layer.enabled: true
            layer.smooth: true

            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: mask
                maskSpreadAtMin: 1.0
                maskThresholdMin: 0.5
            }

            Rectangle {
                anchors.fill: parent
                color: "#111112"
            }

            Image {
                id: photo

                anchors.fill: parent

                source: Qt.resolvedUrl("foto.png")

                fillMode: Image.PreserveAspectCrop

                asynchronous: true
                cache: true
                smooth: true
                mipmap: true

                sourceSize.width: root.cardSize * 3
                sourceSize.height: root.cardSize * 3

                opacity: status === Image.Ready ? 1 : 0

                Behavior on opacity {
                    NumberAnimation {
                        duration: 300
                    }
                }

                scale: hover.hovered ? 1.08 : 1.0

                Behavior on scale {
                    NumberAnimation {
                        duration: 300
                        easing.type: Easing.OutCubic
                    }
                }
            }


            // =================================================
            // VINHETA
            // =================================================

            Rectangle {
                anchors.fill: parent

                gradient: Gradient {
                    GradientStop {
                        position: 0.0
                        color: "#00000000"
                    }

                    GradientStop {
                        position: 0.65
                        color: "#00000000"
                    }

                    GradientStop {
                        position: 1.0
                        color: "#66000000"
                    }
                }
            }
        }


        // =====================================================
        // MÁSCARA
        // =====================================================

        Item {
            id: mask

            anchors.fill: parent

            layer.enabled: true
            visible: false

            Rectangle {
                anchors.fill: parent

                radius: root.cardRadius

                color: "white"

                antialiasing: true
            }
        }


        // =====================================================
        // BRILHO INTERNO
        // =====================================================

        Rectangle {
            anchors.fill: parent

            anchors.margins: 2

            radius: root.cardRadius - 2

            color: "transparent"

            border.width: 1

            border.color: Qt.rgba(
                1,
                1,
                1,
                0.08
            )

            antialiasing: true
        }


        // =====================================================
        // BORDA — WALLPAPER DINÂMICO
        // =====================================================

        Rectangle {
            id: wallpaperBorder

            anchors.fill: parent

            radius: root.cardRadius

            color: "transparent"

            border.width: hover.hovered ? 6 : 5

            // ⭐ COR VEM DO WALLUST
            border.color: root.accent

            antialiasing: true

            Behavior on border.width {
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutCubic
                }
            }

            // Transição suave quando o wallpaper muda
            Behavior on border.color {
                ColorAnimation {
                    duration: 500
                    easing.type: Easing.InOutQuad
                }
            }
        }


        // =====================================================
        // SOMBRA
        // =====================================================

        layer.enabled: true

        layer.effect: MultiEffect {
            shadowEnabled: true

            shadowColor: "#B3000000"

            shadowBlur: 0.8

            shadowVerticalOffset: 6

            shadowHorizontalOffset: 0
        }
    }


    // =========================================================
    // CORAÇÕES — PARTÍCULAS NO HOVER (pool reutilizável)
    // =========================================================

    Item {
        id: heartLayer

        anchors.fill: parent

        // Nunca bloqueia o rato
        enabled: false

        z: 10

        // Posição do cursor convertida para coordenadas deste layer
        readonly property real cursorX:
            card.x + (hover.point.position.x || card.width / 2)

        readonly property real cursorY:
            card.y + (hover.point.position.y || card.height / 2)

        property int nextIndex: 0

        function spawn() {
            for (var i = 0; i < heartPool.count; i++) {
                var h = heartPool.itemAt((heartLayer.nextIndex + i) % heartPool.count);

                if (h && !h.running) {
                    heartLayer.nextIndex = (heartLayer.nextIndex + i + 1) % heartPool.count;
                    h.launch(heartLayer.cursorX, heartLayer.cursorY);
                    return;
                }
            }
        }

        Timer {
            id: spawnTimer

            // Só corre enquanto o rato está sobre o card
            running: hover.hovered

            repeat: true

            interval: 160

            onTriggered: {
                heartLayer.spawn();
                interval = 100 + Math.random() * 150;
            }
        }

        Repeater {
            id: heartPool

            model: 12

            delegate: Item {
                id: heart

                width: 1
                height: 1

                visible: running

                opacity: 0

                property bool running: false

                property real driftX: 0
                property real riseY: -46
                property real baseSize: 13

                function launch(px, py) {
                    life.stop();

                    // pequena dispersão à volta do cursor
                    heart.x = px + (Math.random() - 0.5) * 18;
                    heart.y = py + (Math.random() - 0.5) * 12;

                    heart.driftX = (Math.random() - 0.5) * 34;
                    heart.riseY = -(34 + Math.random() * 28);

                    // alvos calculados uma única vez (evita bindings dinâmicos)
                    riseAnim.from = heart.y;
                    riseAnim.to = heart.y + heart.riseY;

                    driftAnim.from = heart.x;
                    driftAnim.to = heart.x + heart.driftX;

                    heart.baseSize = 14 + Math.random() * 10;

                    glyph.rotation = (Math.random() - 0.5) * 30;
                    glyph.opacity = 0.75 + Math.random() * 0.25;

                    glyph.scale = 0.35;

                    life.duration = 700 + Math.random() * 700;

                    heart.running = true;

                    life.start();
                }

                Text {
                    id: glyph

                    anchors.centerIn: parent

                    text: "♥"

                    // ⭐ COR VEM DO WALLUST (root.accent)
                    color: Qt.darker(root.accent, 1.4)
                    font.pixelSize: heart.baseSize

                    renderType: Text.NativeRendering

                    antialiasing: true
                }

                ParallelAnimation {
                    id: life

                    property int duration: 1000

                    NumberAnimation {
                        id: riseAnim
                        target: heart
                        property: "y"
                        duration: life.duration
                        easing.type: Easing.OutCubic
                    }

                    NumberAnimation {
                        id: driftAnim
                        target: heart
                        property: "x"
                        duration: life.duration
                        easing.type: Easing.InOutSine
                    }

                    SequentialAnimation {
                        NumberAnimation {
                            target: glyph
                            property: "scale"
                            to: 1.0
                            duration: Math.round(life.duration * 0.32)
                            easing.type: Easing.OutBack
                        }

                        NumberAnimation {
                            target: glyph
                            property: "scale"
                            to: 0.82
                            duration: Math.round(life.duration * 0.68)
                            easing.type: Easing.OutQuad
                        }
                    }

                    SequentialAnimation {
                        // fade-in rápido
                        NumberAnimation {
                            target: heart
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: 140
                            easing.type: Easing.OutQuad
                        }

                        PauseAnimation {
                            duration: Math.round(life.duration * 0.25)
                        }

                        // fade-out mais lento
                        NumberAnimation {
                            target: heart
                            property: "opacity"
                            to: 0
                            duration: Math.max(200, life.duration - 140 - Math.round(life.duration * 0.25))
                            easing.type: Easing.InQuad
                        }
                    }

                    onFinished: {
                        heart.running = false;
                        heart.opacity = 0;
                    }
                }
            }
        }
    }
} // PanelWindow
    } // Variants
} // ShellRoot
