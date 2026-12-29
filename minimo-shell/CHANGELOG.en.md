# What's new in MinimoOS+

Each version is split into **New features**, **Fixes** and **Optimizations**.
Shown in Settings › Updates. The Spanish file (CHANGELOG.md) is the reference. When publishing a release, update
`minimo-shell/VERSION` and create a tag matching `V.x.y.z` (e.g. `V.0.1.0`, `V.0.4.3`).

## V.0.1.0 — 2026-12-29

### New features
- Initial release of **MinimoOS+**, an independent derivative of Minimo OS (base: 1.2.10 beta / `bf9dcb8`, originally created by Diego Ledesma / TRN1).
- New **Monitor** module (`MonitorWindow.qml`, `MonitorState.qml`, `monitor.py`) for system and resource monitoring.
- Redesigned **Launcher** with a new app cell component (`AppCell.qml`) and shared helper logic (`apps.js`).
- New **Dynamic Island** subviews for Wi-Fi, Bluetooth, Audio, and Devices (`WifiView.qml`, `BluetoothView.qml`, `AudioView.qml`, `DevicesView.qml`).
- **Workshop** live wallpaper picker (`WorkshopPicker.qml`, `workshop-videos.py`, `mpv-wall.sh`, `wpe-run.py`; optional dependencies: `Steam`, `linux-wallpaperengine` AUR, and `mpvpaper` AUR).
- Updated **Hyprland** configuration (`popups_login.lua`, rules, shortcuts, input) and light/dark **Ghostty** themes.
- **MinimoOS+** branding in Settings (About and Updates) with version `V.0.1.0`.
