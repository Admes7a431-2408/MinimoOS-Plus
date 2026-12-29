# Novedades de MinimoOS+

Cada versión se divide en **Nuevas funciones**, **Correcciones** y **Optimizaciones**.
Ajustes › Actualizaciones muestra este archivo (y CHANGELOG.en.md en inglés). Al publicar una versión: renombrar
«Próxima versión» con el número y la fecha, subir `minimo-shell/VERSION` y crear la etiqueta `V.x.y.z` (p. ej. `V.0.1.0`, `V.0.4.3`).

## V.0.3.0 — 2026-12-29

### Nuevas funciones
- **Widgets adaptativos y editor visual de escritorio** estilo One UI: cuadrícula discreta solo en modo edición, arrastrar y soltar con ajuste a celda (*snap*), redimensionamiento por bordes y esquina con validación de superposición, barra superior flotante (*Añadir widget*, *Bloquear/Desbloquear*, *Restablecer*, *Cancelar*, *Guardar*) y soporte por monitor.
- **`ClockWidget` responsivo:** composiciones adaptativas según el formato de celda (`1×1`, `2×1`, `1×2`, `2×2`, `4×1`, `4×2`, `6×4`) con `SystemClock`.
- **Nuevo `CalendarWidget` responsivo:** tarjeta de calendario mensual/compacto según formato (`1×1`, `2×2`, `4×2`, `4×4`, `6×4`) reutilizando `Common/calendar.js`, con opción *Semana empieza en lunes*.
- **Persistencia `schemaVersion: 2` por monitor** en `widgets.json` con migración automática desde v1 (`layouts` aislados por monitor sin perder distribuciones al desconectar una pantalla) y comandos IPC (`edit`, `done`, `cancel`, `lock`, `unlock`).
- **Ajustes › Widgets** actualizado: accesos a *Editar escritorio* y *Bloquear distribución*, insignia de tamaño actual y formatos admitidos en lugar de zonas fijas, controles reales para **Reloj** y **Calendario**, y 6 categorías *Próximamente*.

## V.0.2.0 — 2026-12-29

### Nuevas funciones
- Base del sistema de **Widgets**: estado centralizado (`WidgetsState`), persistencia atómica en `~/.config/minimo-os/widgets.json` e IPC (`widgets`).
- Contenedor `WidgetHost` sobre `WlrLayer.Bottom` con zonas configurables (`top-left`, `top-right`, `bottom-left`, `bottom-right`, `center-dock`).
- Prototipo funcional del widget **Reloj** (`ClockWidget.qml`) usando `SystemClock` (ligero, sin subprocesos) con formato 24 h, segundos y fecha opcionales.
- Nueva 7ª categoría **Widgets** en Ajustes (debajo de **Pantalla**) con catálogo honesto que distingue el prototipo *Implementado* (`Reloj`) de los 7 widgets *Próximamente*.
- Pruebas unitarias para la lógica pura del sistema de Widgets (`tests/widgets.test.js`).

## V.0.1.0 — 2026-12-29

### Nuevas funciones
- Lanzamiento inicial de **MinimoOS+**, derivación independiente de Minimo OS (base: 1.2.10 beta / `bf9dcb8`, creado por Diego Ledesma / TRN1).
- Nuevo módulo **Monitor** (`MonitorWindow.qml`, `MonitorState.qml`, `monitor.py`) para supervisión de sistema y recursos.
- **Launcher** rediseñado con nueva vista de aplicaciones (`AppCell.qml`) y lógica compartida (`apps.js`).
- Nuevas subvistas integradas en la **isla dinámica**: Wi-Fi, Bluetooth, Audio y Dispositivos (`WifiView.qml`, `BluetoothView.qml`, `AudioView.qml`, `DevicesView.qml`).
- Selector de fondos animados desde **Workshop** (`WorkshopPicker.qml`, `workshop-videos.py`, `mpv-wall.sh`, `wpe-run.py`; dependencias opcionales: `Steam`, `linux-wallpaperengine` AUR y `mpvpaper` AUR).
- Mejoras en **Hyprland** (`popups_login.lua`, reglas, atajos y entrada) y temas claro/oscuro para **Ghostty**.
- Identidad de **MinimoOS+** en Ajustes (Acerca de y Actualizaciones) con versión `V.0.1.0`.
