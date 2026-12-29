// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
pragma Singleton
import QtQuick
import Quickshell

// Tokens visuales de Minimo OS. Claro (blanco, estilo iOS) u oscuro (casi negro, estilo
// Apple). Todo color de la shell sale de acá; los
// cambios de tema los animan los consumidores (~250 ms).
// Sin dependencias a otros singletons: DisplayState empuja `dark` acá.
Singleton {
    id: t
    property bool dark: false
    property bool reduceMotion: false       // Accesibilidad: sin transiciones de la interfaz (lo fija DisplayState)
    property bool highContrast: false       // Accesibilidad: texto secundario más oscuro/claro              // lo fija DisplayState al cargar/cambiar

    function pick(light, darkc) { return t.dark ? darkc : light }

    // Superficies
    property color cardSolid: pick("#FFFFFF", "#1C1C1E")
    readonly property color card: cardSolid                             // isla, lanzador, ajustes
    property color field: pick("#F2F2F7", "#2C2C2E")                   // campos y filas
    // Superficies (tarjetas y botones) sobre fondo blanco/negro: mismo color que la tarjeta,
    // sin filete. El gris queda para campos de texto, pistas, barras y resaltados.
    readonly property color surface: cardSolid
    readonly property color surfaceBorder: "transparent"   // sin filetes: la separación la da el espaciado
    property color raised: pick("#FFFFFF", "#3A3A3C")                  // chips dentro de un campo
    property color subtle: pick("#F7F7FA", "#242426")                  // barra lateral, hover suave
    property color hover: pick("#E9E9EE", "#3A3A3C")
    property color track: pick("#E5E5EA", "#3A3A3C")                   // pistas y bordes
    property color dot: pick("#8E8E93", "#8E8E93")                   // puntos inactivos (≥3:1)
    property color scrim: pick(Qt.rgba(1, 1, 1, 0.6), Qt.rgba(0, 0, 0, 0.5))
    property color wallFallback: pick("#E9E9EC", "#121214")
    // Texto y acento
    // Contraste WCAG AA (≥4.5:1) verificado contra card/field/raised/subtle/hover/track.
    property color textPrimary: pick("#0A0A0B", "#F5F5F7")
    property color textSecondary: highContrast ? pick("#3A3A3C", "#D1D1D6") : pick("#636366", "#AEAEB2")             // ≥4.7:1 en todos los fondos
    readonly property color text: textPrimary
    readonly property color textDim: textSecondary
    property color fill: pick("#0A0A0B", "#F5F5F7")                    // relleno fuerte (activo)
    property color fillHover: pick("#2A2A2E", "#D1D1D6")
    property color onAccent: pick("#FFFFFF", "#0A0A0B")                // texto/ícono sobre `fill` (relleno invertido)
    readonly property color onFill: onAccent
    property color danger: pick("#D70015", "#FF6961")                  // texto de error (≥4.5:1)
    property color recording: pick("#FF3B30", "#FF453A")               // punto de grabación
    // Personaje: negro con ojos blancos (claro) / blanco con ojos negros (oscuro)
    property color sphere: pick("#0B0B0C", "#F5F5F7")
    property color eye: pick("#FFFFFF", "#0B0B0C")
    readonly property color shadow: Qt.rgba(0, 0, 0, dark ? 0.45 : 0.16)


    // Radios por tipo de componente
    readonly property int radiusCard: 28
    readonly property int radiusField: 12
    readonly property int radiusChip: 16
    readonly property int radiusPill: 20
    readonly property int radiusCircle: 999

    // Escala de espaciado (múltiplos de 4)
    readonly property int space1: 4
    readonly property int space2: 8
    readonly property int space3: 12
    readonly property int space4: 16
    readonly property int space5: 20
    readonly property int space6: 24
    readonly property int space8: 32
    readonly property int padPanel: 20          // margen interno de paneles de la isla
    readonly property int padSection: 18        // margen de tarjetas en Ajustes
    readonly property int padRow: 16            // filas de ajustes / switches

    // Tipografía
    readonly property string font: "Adwaita Sans"
    readonly property string emojiFont: "Noto Color Emoji"   // noto-fonts-emoji (install.sh); solo en el selector de emojis
    readonly property int fontTitle: 26
    readonly property int fontHeading: 17
    readonly property int fontBody: 14
    readonly property int fontCaption: 12
    readonly property int fontTiny: 11
    readonly property real lineBody: 1.25
    readonly property real lineCaption: 1.15

    // Iconos
    readonly property int iconSm: 16
    readonly property int iconMd: 22
    readonly property int iconLg: 28
    readonly property int hitMin: 44           // área clicable mínima recomendada

    // Controles equivalentes
    readonly property int controlH: 32
    readonly property int menuBtnSize: 80
    readonly property int menuBtnCircle: 52

    // Animaciones centralizadas
    readonly property int durFast: reduceMotion ? 0 : 160
    readonly property int durHover: 300          // pausa antes de mostrar detalles al pasar el mouse
    readonly property int durNormal: reduceMotion ? 0 : 360
    readonly property int durOpen: reduceMotion ? 0 : 360
    readonly property int durClose: reduceMotion ? 0 : 280
    readonly property int hideDelay: 900   // margen para salir un instante con el puntero sin que la isla se esconda
    readonly property int easeOpen: Easing.OutBack
    readonly property int easeClose: Easing.OutCubic
    readonly property int easeInOut: Easing.InOutCubic
    readonly property real overshootOpen: 0.45
    readonly property real overshootClose: 0.35

    // Tokens de la ronda 2 (aplicados en Ajustes / isla / tipografía compacta)
    readonly property int sidebarW: 200       // barra lateral de Ajustes (ronda 2 P2)
    readonly property color knob: "#FFFFFF"   // perilla del switch (siempre blanca, contraste en claro/oscuro)
    readonly property int radiusSection: 20     // tarjetas de sección en Ajustes
    readonly property int fontClock: 15         // reloj de la isla compacta
    readonly property int fontLabel: 13         // etiquetas de filas / metadatos
    readonly property int rowH: 56              // fila de ajustes con control a la derecha
    readonly property int fieldH: 40            // campos y desplegables
    readonly property int durColor: reduceMotion ? 0 : 250   // cambio de tema / color de superficie
    readonly property int durMicro: reduceMotion ? 0 : 120   // microfeedback (hover corto)
    readonly property int durStagger: reduceMotion ? 0 : 45  // escalonado de entrada del menú

    readonly property int compactW: 96
    readonly property int compactH: 36
    readonly property int expandedW: 400
    readonly property int maxExpandedH: 900
    readonly property int topMargin: 8          // separación de la isla con el borde superior
    readonly property int compactPadX: 11       // margen lateral de la isla compacta (proporción previa)

    // Sombra de paneles flotantes (los mismos valores que usa la isla)
    readonly property real shadowBlur: 0.85
    readonly property int shadowBlurMax: 20
    readonly property int shadowOffsetY: 6

    // Lanzador de aplicaciones (Launcher/Launcher.qml): todo valor de diseño del panel sale de acá.
    readonly property int launcherW: 760
    readonly property int launcherPad: 10             // margen interno de la tarjeta
    readonly property int launcherCols: 5
    readonly property int launcherRows: 3             // filas visibles de la cuadrícula (después, scroll)
    readonly property int launcherCircle: 58          // círculo de hover/selección detrás del icono
    readonly property int launcherIcon: 40            // icono de la app en la cuadrícula
    readonly property int launcherLabelH: 16          // una línea de etiqueta
    readonly property int launcherCellH: launcherCircle + space2 + launcherLabelH + space5
    readonly property int launcherSearchH: controlH + 12
    readonly property int launcherTabH: 32
    readonly property int launcherTabPad: space5      // margen lateral de cada pestaña
    readonly property int launcherFadeW: space6       // desvanecido de las pestañas que desbordan
    readonly property int launcherFrequent: 10       // apps en la pestaña Frecuentes
    readonly property int launcherResults: 7          // resultados máximos al buscar
    readonly property int launcherRowH: 44            // fila del modo lista (resultados)
    readonly property int launcherRowIcon: 28
    readonly property int launcherFooterH: 28
    readonly property int launcherEmptyH: 132         // pestaña sin apps
    readonly property int launcherMenuW: 220          // menú contextual (clic derecho)
    readonly property int launcherMenuRowH: 40
    readonly property int launcherFavMark: 12         // pin de favorita
    readonly property int launcherMaxH: 520           // alto reservado para no salirse de pantallas chicas
    readonly property real launcherTopRatio: 0.22     // posición vertical de la tarjeta (fracción de la pantalla)
    readonly property real launcherScaleFrom: 0.96    // escala inicial al abrir
    readonly property real launcherPressScale: 0.92   // al pulsar (igual que MenuButton)
    readonly property int launcherRing: 3             // aro de foco del buscador
    readonly property real launcherBorderAlpha: 0.20
    readonly property real launcherBorderFocusAlpha: 0.40
    readonly property real launcherRingAlpha: 0.08
}
