<p align="center">
  <img src="assets/minimo-icon.png" width="128" alt="MinimoOS+">
</p>

<h1 align="center">MinimoOS+</h1>

<p align="center"><strong>MinimoOS+ is an independent derivative of Minimo OS, originally created by Diego Ledesma (TRN1).</strong></p>

<p align="center">Un escritorio Hyprland minimalista llevado más allá: más control, mejor flujo y herramientas integradas para Arch Linux y derivadas como CachyOS.</p>

<p align="center">
  <a href="https://github.com/Admes7a431-2408/MinimoOS-Plus/tree/minimoos-plus"><img src="https://img.shields.io/badge/versi%C3%B3n-V.0.1.0%20(dev)-000000?style=flat-square" alt="Versión V.0.1.0 (desarrollo)"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/licencia-MIT-000000?style=flat-square" alt="Licencia MIT"></a>
  <img src="https://img.shields.io/badge/Arch%20Linux%20%C2%B7%20CachyOS-000000?style=flat-square&logo=archlinux&logoColor=white" alt="Arch Linux y CachyOS">
  <img src="https://img.shields.io/badge/Hyprland-0.56+-000000?style=flat-square" alt="Hyprland 0.56+">
  <img src="https://img.shields.io/badge/Quickshell-QML-000000?style=flat-square" alt="Quickshell">
</p>

<p align="center">
  <a href="https://github.com/Admes7a431-2408/MinimoOS-Plus">Repositorio</a>
  &nbsp;·&nbsp;
  <a href="https://github.com/Diegolede/minimo-os">Minimo OS (upstream)</a>
  &nbsp;·&nbsp;
  <a href="minimo-shell/CHANGELOG.md">Novedades</a>
</p>

> [!NOTE]
> Este fork se encuentra en la rama de desarrollo inicial **`minimoos-plus`** (versión `V.0.1.0`). Todavía no hay un release publicado en GitHub hasta que se etiquete la primera versión.

---

## Contenido

- [Descripción](#descripción)
- [Novedades de MinimoOS+](#novedades-de-minimoos)
- [Compatibilidad](#compatibilidad)
- [Requisitos](#requisitos)
- [Instalación](#instalación)
- [Actualización](#actualización)
- [Desinstalación](#desinstalación)
- [Atajos de teclado](#atajos-de-teclado)
- [Configuración](#configuración)
- [Estructura del proyecto](#estructura-del-proyecto)
- [Novedades](#novedades)
- [Créditos y agradecimientos](#créditos-y-agradecimientos)
- [Licencia](#licencia)

## Descripción

**MinimoOS+** es una derivación independiente y ampliada de [Minimo OS](https://github.com/Diegolede/minimo-os) (base `1.2.10 beta` / commit `bf9dcb8`), construida para Arch Linux y derivadas como CachyOS sobre Hyprland (configuración en Lua) y una shell propia en Quickshell (QML).

Toda la interfaz principal vive en una isla dinámica flotante acompañada por Minimo, una esfera animada que reacciona al cursor, a la música y a la inactividad, e incorpora módulos adicionales de monitoreo, conectividad, lanzador rediseñado, temas para Ghostty y soporte opcional para fondos animados de Wallpaper Engine.

## Novedades de MinimoOS+

Sobre la base de Minimo OS (`1.2.10 beta` / `bf9dcb8`), esta rama incorpora:

- **Módulo Monitor (`MonitorWindow.qml`, `MonitorState.qml`, `monitor.py`):** supervisión de CPU, memoria, red, almacenamiento, procesos y recursos del sistema, accesible por IPC (`monitor toggle`).
- **Lanzador rediseñado (`Launcher.qml`, `AppCell.qml`, `apps.js`):** cuadrícula por pestañas (Favoritas, Frecuentes, Todas y categorías) con el campo vacío, búsqueda instantánea y clic derecho para fijar favoritas (`Super + Espacio`).
- **Subvistas integradas en la isla dinámica:**
  - **Wi-Fi** (`WifiSection.qml`, `WifiView.qml`)
  - **Bluetooth** (`BluetoothSection.qml`, `BluetoothView.qml`)
  - **Audio** (`AudioSection.qml`, `AudioView.qml`)
  - **Dispositivos** (`DevicesView.qml`)
- **Fondos animados y Workshop (`WorkshopPicker.qml`, `workshop-videos.py`, `wpe-run.py`, `mpv-wall.sh`):** lectura local de fondos de video/scene ya descargados del Workshop de Steam (Wallpaper Engine, app `431960`) sin copiar ni redistribuir contenido.
- **Ghostty con temas claro y oscuro:** extracción de paletas en `terminal/ghostty/claro.conf` y `oscuro.conf`, enlazadas mediante `~/.config/ghostty/theme.conf`.
- **Reglas de Hyprland y arranque:** `hypr/minimo/popups_login.lua`, ajustes de apariencia, entrada, atajos y limpieza en `systemd/minimo-shell.service` (`ExecStartPre`, `KillMode=control-group`).
- **Identidad MinimoOS+ en Ajustes:** páginas **Acerca de** y **Actualizaciones** actualizadas, registro de cambios propio y soporte para versiones `V.x.y.z`.

### Funcionalidades heredadas de Minimo OS

- Isla dinámica auto-ocultable con gestos (deslizar a izquierda/derecha/abajo y rueda), notificaciones propias, portapapeles con fijados (`Super + V`), notas, calendario, selector de emojis y gestión de escritorios.
- Personaje animado Minimo (mira al cursor, parpadea, baila con la música y se duerme por inactividad).
- Capturas de área o pantalla completa (`Print` / `Ctrl + Print`) y grabación de pantalla con audio (`wf-recorder`).
- Vista de ventanas tipo Exposé (`Super + Tab`), modo oscuro, atajo de rescate (`Super + Shift + Escape`), diálogo polkit estilizado y soporte de laptop (batería, brillo, tapa y perfiles de energía).
- Pantalla de inicio propia basada en `greetd`, `cage` y Quickshell ([greeter/README.md](greeter/README.md)).
- Iconos Fluent UI System Icons (Filled, licencia MIT).

## Compatibilidad

- Compatible con **Arch Linux** y derivadas como **CachyOS**.
- Si ya usás otro gestor de sesión (por ejemplo GDM o SDDM), `--no-greeter` lo conserva.

## Requisitos

### Paquetes obligatorios (repositorios oficiales)

```
hyprland xdg-desktop-portal-hyprland hyprpolkitagent quickshell qt6-declarative qt6-svg
qt6-wayland pipewire pipewire-pulse wireplumber cava playerctl ghostty grim slurp wf-recorder
zenity adwaita-fonts noto-fonts-emoji networkmanager wl-clipboard cliphist gnome-keyring
python python-psutil lua git
```

- `python-psutil` es necesario para el nuevo módulo **Monitor**.
- `dolphin` es el gestor de archivos enlazado a `Super + E` en `hypr/minimo/atajos.lua` (podés cambiarlo por tu favorito).
- `bluez` / `bluez-utils` (`bluetoothctl`) se usan si empleás la subvista de **Bluetooth**.

### Paquetes opcionales

- **Repositorios oficiales:**
  - `pacman-contrib` (`checkupdates`, para comprobar paquetes del sistema en Ajustes › Actualizaciones).
  - `btop` (para el botón de terminal avanzada en el módulo Monitor).
  - `github-cli` (`gh`) y `fuzzel`.
- **AUR:**
  - `mpvpaper` (fondos animados en video/GIF).
  - `linux-wallpaperengine` (reproducción de fondos tipo *scene* del Workshop).
  - `helium-browser-bin` (navegador opcional ofrecido por `install.sh`).
- **Steam (opcional):** para usar el selector de **Workshop**, se requiere tener instalado Steam con fondos de **Wallpaper Engine** (app `431960`) ya descargados localmente.

## Instalación

Cloná la rama de desarrollo `minimoos-plus` y ejecutá el instalador:

```bash
git clone -b minimoos-plus https://github.com/Admes7a431-2408/MinimoOS-Plus.git ~/Proyectos/minimo-os
~/Proyectos/minimo-os/install.sh
```

Una vez publicada la primera versión estable en la rama por defecto, también podrás usar la instalación en una sola línea:

```bash
curl -fsSL https://raw.githubusercontent.com/Admes7a431-2408/MinimoOS-Plus/minimoos-plus/install.sh | bash
```

> [!IMPORTANT]
> Ejecutá `install.sh` (y `greeter/install-greeter.sh`) con tu usuario normal, **sin `sudo`**. Los
> scripts piden la contraseña de administrador cuando la necesitan y se detienen si se ejecutan como root.

### Opciones

| Opción | Efecto |
|---|---|
| `--dry-run` | Muestra cada paso sin cambiar nada. |
| `--yes` | No hace preguntas. |
| `--no-greeter` | Conserva el gestor de sesión actual (GDM, SDDM...) en lugar de la pantalla de inicio de Minimo. |
| `--preview` | Muestra la interfaz del instalador sin comprobar ni cambiar nada. |

### Qué hace

- Instala los paquetes oficiales y los marca como instalados explícitamente.
- Respalda `~/.config/hypr` en `~/.config/hypr.bak-<fecha>` y enlaza la configuración del repositorio.
- Copia `minimo/monitores.lua` una sola vez (es propio de cada equipo) y los fondos a `~/Imágenes/Fondos`.
- Instala la configuración de Ghostty, el tema inicial (`~/.config/ghostty/theme.conf` → `claro.conf` si no existe) y el saludo de terminal.
- Habilita los servicios de usuario `minimo-shell`, `minimo-clipboard` y `hyprpolkitagent`.
- Instala la pantalla de inicio (salvo con `--no-greeter`).

El instalador es idempotente. Si la pantalla de inicio no arranca, cambiá a otra consola con `Ctrl + Alt + F3` y volvé al gestor anterior:

```bash
sudo systemctl disable greetd && sudo systemctl enable gdm && sudo reboot
```

Más detalles en [greeter/README.md](greeter/README.md).

## Actualización

**Ajustes › Actualizaciones** muestra la versión instalada, comprueba cambios en el remoto `origin` de tu clon local y muestra las novedades. Para actualizar manualmente:

```bash
git -C ~/Proyectos/minimo-os pull --ff-only && ~/Proyectos/minimo-os/install.sh --update
```

`git pull --ff-only` no pisa cambios locales: se detiene si no puede avanzar.

## Desinstalación

```bash
~/Proyectos/minimo-os/uninstall.sh
```

Desactiva la shell, quita los enlaces de la terminal y restaura el último respaldo de `~/.config/hypr`. No desinstala paquetes ni borra fondos. Acepta `--dry-run` y `--yes`.

## Atajos de teclado

`Super` es la tecla principal. La lista completa, con buscador, está en **Ajustes › Atajos** (`Super + F1` o `Super + /`). Estos reflejan los atajos reales definidos en [hypr/minimo/atajos.lua](hypr/minimo/atajos.lua) y [hypr/minimo.lua](hypr/minimo.lua):

| Atajo | Acción |
|---|---|
| `Super + Return` | Terminal (Ghostty) |
| `Super + E` | Gestor de archivos (Dolphin) |
| `Super + Espacio` | Lanzador de aplicaciones |
| `Ctrl + Alt + B` | Abrir o cerrar la isla |
| `Super + V` | Historial del portapapeles |
| `Super + Tab` | Vista de ventanas |
| `Super + ,` | Ajustes |
| `Super + F1` / `Super + /` | Ayuda: lista de atajos |
| `Super + N` / `Super + Shift + N` | No molestar / descartar todos los avisos |
| `Super + Shift + R` | Iniciar o detener la grabación de pantalla |
| `Impr Pant` | Captura de un área |
| `Ctrl + Impr Pant` | Captura de la pantalla completa |
| `Super + Q` | Cerrar ventana |
| `Super + F` | Alternar ventana flotante |
| `Super + Ctrl + F` | Maximizar |
| `Super + Shift + F` | Pantalla completa |
| `Super + W` | Agrupar ventanas |
| `Super + R` | Alternar división |
| `Super + [` / `Super + ]` | Preseleccionar división izquierda / derecha |
| `Super + Home` / `Super + End` | Enfocar primera / última ventana |
| `Super + Flechas` | Mover el foco |
| `Super + Alt + Flechas` o `H J K L` | Mover la ventana |
| `Super + Shift + Flechas` o `H J K L` | Redimensionar ventana |
| `Super + Shift + Ctrl + Flechas` o `H J K L` | Mover la ventana a otro monitor |
| `Super + Alt + S` | Intercambiar escritorios entre monitores (`eDP-1` / `HDMI-A-1`) |
| `Super + clic izquierdo` / `derecho` | Mover / redimensionar con el mouse |
| `Super + 1` ... `9` | Ir al escritorio |
| `Super + Shift + 1` ... `9` | Mover la ventana al escritorio |
| `Super + Re Pág` / `Av Pág` (o `Ctrl + Super + Izq/Der`) | Escritorio anterior / siguiente |
| `Super + Shift + Re Pág` / `Av Pág` (o `Super + Ctrl + rueda`) | Mover ventana al escritorio anterior / siguiente |
| `Super + rueda del mouse` | Escritorio anterior / siguiente |
| `Super + Shift + P` | Encender o apagar la pantalla (DPMS) |
| `Super + Shift + M` | Apagar pantalla (`pantalla-off.sh`) |
| `Super + Shift + Escape` | Reiniciar la interfaz y recargar Hyprland |
| `Super + Shift + E` | Salir de Hyprland |

Las teclas multimedia (volumen, silencio, micrófono, reproducir, siguiente, anterior) y de brillo funcionan según la configuración de `atajos.lua`.

## Configuración

Lo habitual se cambia desde **Ajustes** (botón en la isla o `Super + ,`):

- **Personalización:** fondo de pantalla (incluido selector de Workshop si está disponible), idioma, ocultar la isla automáticamente, personaje animado y tiempo para dormir.
- **Pantalla:** resolución, frecuencia y escala por monitor (se revierte en 15 s si no se confirma), brillo y saturación.
- **Atajos, Gestos, Actualizaciones y Acerca de.**

El estado local se guarda en `~/.config/minimo-os/state.json`. La shell también se controla por IPC:

```bash
qs -p ~/Proyectos/minimo-os/minimo-shell ipc call launcher toggle
qs -p ~/Proyectos/minimo-os/minimo-shell ipc call monitor toggle
qs -p ~/Proyectos/minimo-os/minimo-shell ipc call settings toggle
qs -p ~/Proyectos/minimo-os/minimo-shell ipc call recorder toggle
qs -p ~/Proyectos/minimo-os/minimo-shell ipc call character list
```

## Estructura del proyecto

| Ruta | Contenido |
|---|---|
| [install.sh](install.sh) / [uninstall.sh](uninstall.sh) | Instalación y desinstalación |
| [hypr/](hypr) | Configuración de Hyprland en Lua: apariencia, entrada, monitores, reglas, `popups_login.lua` y atajos |
| [minimo-shell/](minimo-shell) | Shell en Quickshell (QML): isla, subvistas, personaje, Monitor, lanzador, vista de ventanas, ajustes y fondos |
| [greeter/](greeter) | Pantalla de inicio (greetd + cage + Quickshell) |
| [terminal/](terminal) | Configuración de Ghostty (`config`, `claro.conf`, `oscuro.conf`) y saludo de terminal |
| [systemd/](systemd) | Servicios de usuario de la shell y del portapapeles |
| [assets/](assets) | Icono y fondos por defecto |
| [tests/](tests) | Pruebas automatizadas |

## Novedades

El historial de cambios está en [minimo-shell/CHANGELOG.md](minimo-shell/CHANGELOG.md)
([English](minimo-shell/CHANGELOG.en.md)).

## Créditos y agradecimientos

- **MinimoOS+ is an independent derivative of Minimo OS, originally created by Diego Ledesma (TRN1).**
- Proyecto original (upstream): [Diegolede/minimo-os](https://github.com/Diegolede/minimo-os) (base `1.2.10 beta` / commit `bf9dcb8`).
- Iconos: [Fluent UI System Icons](https://github.com/microsoft/fluentui-system-icons) de Microsoft, licencia MIT ([minimo-shell/assets/icons/fluent/LICENSE](minimo-shell/assets/icons/fluent/LICENSE)).
- Navegador opcional: [Helium](https://aur.archlinux.org/packages/helium-browser-bin) (AUR).
- Construido sobre [Hyprland](https://hyprland.org) y [Quickshell](https://quickshell.org).

## Licencia

Distribuido bajo la licencia [MIT](LICENSE). Se conserva el aviso de copyright original: © 2026 Diego Ledesma (TRN1).
