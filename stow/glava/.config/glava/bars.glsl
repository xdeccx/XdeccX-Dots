/* wallust template - colors-glava */
/* Gerado a cada wallpaper. NÃO editar bars.glsl diretamente:
   afina aqui (ex. AMPLIFY) e corre WallustSwww.sh. */

/* Faixa de 1px no topo: idle subtil + remate com a Waybar */
#define C_LINE 1
/* Barras finas e densas (condiz com pills + JetBrainsMono) */
#define BAR_WIDTH 2
/* Espaço entre barras */
#define BAR_GAP 2
/* Contorno (desligado: 0) */
#define BAR_OUTLINE #07080A
#define BAR_OUTLINE_WIDTH 0
/* Altura/pico das barras. Faixa tem 360px: 300 = presença forte,
   picos chegam ao fundo sem entupir. Sobe para ~380 se quiseres
   dramático, desce para ~200 se quiseres mais subtil. */
#define AMPLIFY 300
/* Alpha ligado (fundo native transparente no Hyprland) */
#define USE_ALPHA 1
/* Accent do wallpaper (mesma lógica da Waybar: color4) */
#define ACCENT #76C79D
/* Barras sólidas na raiz (topo) a desvanecer para transparente na ponta */
#define COLOR mix(ACCENT, #76C79D00, clamp(d / 340.0F, 0.0F, 1.0F))
/* Hairline do topo quando não há áudio (accent a ~25%, subtil) */
#define TOP_LINE mix(ACCENT, #76C79D00, 0.75)
/* Graves no centro (espelho stereo, igual ao cava) */
#define DIRECTION 0
/* Não trocar canais L/R */
#define INVERT 0
/* 1 = barras penduradas do topo para baixo */
#define FLIP 1
/* 0 = barras horizontais no topo (1 = lado esquerdo) */
#define MIRROR_YX 0
