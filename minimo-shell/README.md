# MinimoOS+ — Minimo Shell

Shell de **MinimoOS+** (derivación independiente de Minimo OS) en Quickshell (QML).

## Estructura
- `shell.qml` — raíz (`ShellRoot`), crea una isla por monitor y carga Ajustes y Monitor.
- `Common/Theme.qml` — singleton con colores, radios, fuentes, duraciones y tamaños.
- `Common/MonitorState.qml` — estado e IPC (`monitor`) del módulo Monitor.
- `Common/LauncherState.qml` — estado e IPC (`launcher`) del lanzador.
- `Common/Apps.qml` y `Common/apps.js` — búsqueda, categorías, uso reciente y favoritas (`tests/apps.test.js`).
- `Island/Island.qml` — ventana layer-shell (arriba, capa overlay, `exclusiveZone: 0`), auto-ocultar y expansión.
- `Island/IslandCompact.qml` — estado compacto: personaje + hora (HH:mm).
- `Island/IslandMenu.qml` — menú con accesos rápidos y controles del sistema.
- `Island/MenuButton.qml` — botón icono+etiqueta; las acciones de energía piden un segundo clic ("¿Seguro?").
- `Island/sections/` — secciones y subvistas integradas de la isla: **Wi-Fi** (`WifiSection.qml`, `WifiView.qml`), **Bluetooth** (`BluetoothSection.qml`, `BluetoothView.qml`), **Audio** (`AudioSection.qml`, `AudioView.qml`), **Dispositivos** (`DevicesView.qml`), portapapeles, notas, calendario, emojis y escritorios.
- `Monitor/MonitorWindow.qml` — módulo Monitor (supervisión de CPU, memoria, red, almacenamiento y procesos vía `scripts/monitor.py`, requiere `python-psutil`; botón opcional para `btop`).
- `Launcher/Launcher.qml` y `Launcher/AppCell.qml` — lanzador tipo Spotlight con cuadrícula por pestañas (Favoritas, Frecuentes, Todas y categorías).
- `Settings/WorkshopPicker.qml` — selector de fondos animados de Steam Workshop (`scripts/workshop-videos.py`, `scripts/wpe-run.py`, `scripts/mpv-wall.sh`; requiere Steam / Wallpaper Engine `431960` y paquetes opcionales de AUR `mpvpaper` / `linux-wallpaperengine`).

## Comportamiento
- Se esconde 600 ms después de que el puntero sale; reaparece al tocar la franja de 3 px del borde superior.
- La máscara de input es UNA sola región (`hoverZone`) que cambia de tamaño: franja oculta ↔ píldora visible.
- Clic en la isla (o `Ctrl + Alt + B`): se expande. Escape o clic afuera (`HyprlandFocusGrab`): se colapsa.
- Capturas en `~/Imágenes/Capturas` (`grim` / `slurp`).

## Probar
```
./run-preview.sh
```

## Diseño
- Tarjeta blanca con sombra difusa (MultiEffect), texto #0A0A0B / #636366 (oscuro: #F5F5F7 / #AEAEB2), contraste AA, sin emojis.
- `Character/Character.qml`: personaje (esfera negra + ojos-cápsula) dibujado en QML. Mira al cursor, parpadea, respira, salta al aparecer, gira y rebota al abrir, gira de vuelta al cerrar.
- `Common/Cursor.qml`: posición global del cursor vía `hyprctl cursorpos` (~25 Hz), solo mientras el personaje está visible.
- `Common/Icon.qml` + `assets/icons/`: iconos Fluent UI System Icons (ver `assets/icons/README.md`).
- `Common/MSlider.qml`: sliders estilo Centro de Control. `Island/MenuButton.qml`: botones circulares.

## Lanzador (`Super + Espacio`)
- `Launcher/Launcher.qml`: tarjeta tipo Spotlight con cuadrícula por pestañas (Favoritas, Frecuentes, Todas y categorías según las apps instaladas). Al escribir muestra la lista de resultados. Teclado: flechas, Tab (cambia de pestaña), Enter, Ctrl+D (favorita), Esc. Clic derecho en una app: agregar o quitar de favoritas.
- `Common/apps.js`: lógica pura (categorías, uso con decaimiento de 30 días, favoritas; `tests/apps.test.js`). `favoriteApps` y `appUsage` se guardan en `~/.config/minimo-os/state.json`. Solo cuenta lo abierto desde el lanzador y la isla.
- IPC: `qs -p ~/Proyectos/minimo-os/minimo-shell ipc call launcher toggle`.
- Atajo en `hypr/minimo.lua`.
