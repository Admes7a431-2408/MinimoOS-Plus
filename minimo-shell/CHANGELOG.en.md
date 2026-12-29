# What's new in MinimoOS+

Each version is split into **New features**, **Fixes** and **Optimizations**.
Shown in Settings › Updates. The Spanish file (CHANGELOG.md) is the reference. When publishing a release, update
`minimo-shell/VERSION` and create a tag matching `V.x.y.z` (e.g. `V.0.1.0`, `V.0.4.3`).

## V.0.3.0 — 2026-12-29

### New features
- **Adaptive widgets and visual desktop editor** (One UI–style): discreet alignment grid visible only in edit mode, drag-and-drop cell snapping, edge and corner resizing with overlap validation, floating top toolbar (*Add widget*, *Lock/Unlock*, *Reset*, *Cancel*, *Save*), and per-monitor layout support.
- **Responsive `ClockWidget`:** adapts layout cleanly across grid formats (`1×1`, `2×1`, `1×2`, `2×2`, `4×1`, `4×2`, `6×4`) powered by `SystemClock`.
- **New responsive `CalendarWidget`:** adapts between compact and full monthly views (`1×1`, `2×2`, `4×2`, `4×4`, `6×4`) reusing `Common/calendar.js`, with a *Week starts on Monday* option.
- **Per-monitor `schemaVersion: 2` persistence** in `widgets.json` with automatic v1 migration (isolated `layouts` per monitor, preserving disconnected screen layouts) and editor IPC commands (`edit`, `done`, `cancel`, `lock`, `unlock`).
- **Settings › Widgets** updated with *Edit desktop* and *Lock layout* controls, current span/status pills and supported format lists replacing fixed zone pickers, real controls for **Clock** and **Calendar**, and 6 *Planned* catalog entries.

## V.0.2.0 — 2026-12-29

### New features
- Core **Widgets** foundation: centralized state (`WidgetsState`), atomic persistence in `~/.config/minimo-os/widgets.json`, and IPC (`widgets`).
- `WidgetHost` overlay on `WlrLayer.Bottom` with configurable zones (`top-left`, `top-right`, `bottom-left`, `bottom-right`, `center-dock`).
- Working **Clock** widget prototype (`ClockWidget.qml`) powered by `SystemClock` (lightweight, zero subprocesses) with configurable 24 h format, seconds, and date.
- New 7th **Widgets** category in Settings (below **Display**) featuring an honest catalog distinguishing the *Implemented* prototype (`Clock`) from the 7 *Planned* widgets.
- Unit tests for pure widget state/catalog logic (`tests/widgets.test.js`).

## V.0.1.0 — 2026-12-29

### New features
- Initial release of **MinimoOS+**, an independent derivative of Minimo OS (base: 1.2.10 beta / `bf9dcb8`, originally created by Diego Ledesma / TRN1).
- New **Monitor** module (`MonitorWindow.qml`, `MonitorState.qml`, `monitor.py`) for system and resource monitoring.
- Redesigned **Launcher** with a new app cell component (`AppCell.qml`) and shared helper logic (`apps.js`).
- New **Dynamic Island** subviews for Wi-Fi, Bluetooth, Audio, and Devices (`WifiView.qml`, `BluetoothView.qml`, `AudioView.qml`, `DevicesView.qml`).
- **Workshop** live wallpaper picker (`WorkshopPicker.qml`, `workshop-videos.py`, `mpv-wall.sh`, `wpe-run.py`; optional dependencies: `Steam`, `linux-wallpaperengine` AUR, and `mpvpaper` AUR).
- Updated **Hyprland** configuration (`popups_login.lua`, rules, shortcuts, input) and light/dark **Ghostty** themes.
- **MinimoOS+** branding in Settings (About and Updates) with version `V.0.1.0`.
