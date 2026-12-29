# Novedades de MinimoOS+

Cada versión se divide en **Nuevas funciones**, **Correcciones** y **Optimizaciones**.
Ajustes › Actualizaciones muestra este archivo (y CHANGELOG.en.md en inglés). Al publicar una versión: renombrar
«Próxima versión» con el número y la fecha, subir `minimo-shell/VERSION` y crear la etiqueta `V.x.y.z` (p. ej. `V.0.1.0`, `V.0.4.3`).

## V.0.1.0 — 2026-12-29

### Nuevas funciones
- Lanzamiento inicial de **MinimoOS+**, derivación independiente de Minimo OS (base: 1.2.10 beta / `bf9dcb8`, creado por Diego Ledesma / TRN1).
- Nuevo módulo **Monitor** (`MonitorWindow.qml`, `MonitorState.qml`, `monitor.py`) para supervisión de sistema y recursos.
- **Launcher** rediseñado con nueva vista de aplicaciones (`AppCell.qml`) y lógica compartida (`apps.js`).
- Nuevas subvistas integradas en la **isla dinámica**: Wi-Fi, Bluetooth, Audio y Dispositivos (`WifiView.qml`, `BluetoothView.qml`, `AudioView.qml`, `DevicesView.qml`).
- Selector de fondos animados desde **Workshop** (`WorkshopPicker.qml`, `workshop-videos.py`, `mpv-wall.sh`, `wpe-run.py`; dependencias opcionales: `Steam`, `linux-wallpaperengine` AUR y `mpvpaper` AUR).
- Mejoras en **Hyprland** (`popups_login.lua`, reglas, atajos y entrada) y temas claro/oscuro para **Ghostty**.
- Identidad de **MinimoOS+** en Ajustes (Acerca de y Actualizaciones) con versión `V.0.1.0`.
