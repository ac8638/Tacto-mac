# Arquitectura Portable de `Tacto-linux` (Especificación de Ingeniería Lista para Implementar)

Este documento recoge toda la arquitectura acordada, decisiones críticas, protocolo compartido y soluciones a los casos reales de Linux (Wayland, `/dev/uinput`, GNOME sin bandeja, PipeWire y MPRIS2) para construir **`Tacto-linux`** reutilizando al **100 %** el cliente web y los perfiles `.tactoprofile.json` de **`Tacto-mac` (`v1.3.0+`)**.

---

## 1. Filosofía y Portabilidad Universal entre Distros

El objetivo de **`Tacto-linux`** es funcionar como un **único binario nativo ultraportable en Rust (`x86_64` y `aarch64`)** en cualquier distribución moderna (**Ubuntu, Debian, Linux Mint, Fedora, Arch/EndeavourOS, openSUSE, Pop!_OS, Manjaro, SteamOS**), tanto en sesiones **Wayland** como **X11**, sin arrastrar dependencias frágiles de interfaz gráfica.

### Decisión clave: *Tacto Studio* servido como Web Local (Cero `WebKitGTK` / Tauri)
- En lugar de enlazar `Tauri` / `libwebkit2gtk-4.1` (que rompe binarios entre Ubuntu 22.04, 24.04, Fedora y Arch y pesa decenas de MB), **`tacto` sirve también el editor *Tacto Studio* como aplicación web local en `http://127.0.0.1:7341/studio`** (restringido estrictamente a `127.0.0.1` / sesión local autenticada).
- Al ejecutar `tacto studio` o hacer clic en el lanzador `.desktop` (*Tacto Studio*), el binario abre `xdg-open http://127.0.0.1:7341/studio` en el navegador del escritorio del usuario.
- **Resultado**: un único ejecutable compilado con `cargo build --release` (~5–8 MB), cero conflictos de librerías GTK/WebKit, funciona incluso en servidores multimedia Linux sin escritorio pesado (Mini-PC con Plex + qBittorrent) y se empaqueta fácilmente en **binario `.tar.gz` + `AppImage` + paquete `.deb` + servicio `systemd --user`**.

---

## 2. Reutilización Exacta con `Tacto-mac` (Cliente Web + Perfiles `.tactoprofile.json`)

1. **Cliente Web Táctil 100 % Compartido (`Resources/web/`)**:
   - Copiar o sincronizar directamente desde `Tacto-mac`:
     - `Resources/web/index.html`
     - `Resources/web/themes.css` (los 13 temas + constructor 100 % a medida + columna fija global *Split Deck* + salvapantallas «Pantalla de Salón»)
     - `Resources/web/pad.js` (cliente ES5 optimizado con diff `data-sig` sin *DOM thrashing*)
   - Se embeben dentro del binario Rust mediante `include_str!` / `rust-embed` para que `tacto` siga siendo un único archivo autónomo.
2. **Protocolo HTTP + WebSocket Idéntico (`:7341` + `:7342`)**:
   - `GET /`, `GET /themes.css`, `GET /pad.js`, `GET /manifest.json`, `GET /apple-touch-icon.png`
   - `POST /api/pair` (PIN rotatorio de 6 dígitos con bloqueo anti-fuerza bruta + emisión de token CSPRNG de 256 bits comparado en tiempo constante)
   - `GET /api/bootstrap`, `GET /api/state`, `POST /api/action`, `GET /ws?token=...`
   - `GET /api/screen?d=0&w=...&q=...` y `GET /api/screen-stream` (`multipart/x-mixed-replace; boundary=tactoframe` para stream MJPEG adaptativo)
   - `GET /api/app-icon?path=...`, `POST /api/upload` (*Tacto Drop* a `~/Downloads/TactoDrop`), `GET /api/search`, `GET /api/download-file`
   - `GET /studio` (Editor visual *Tacto Studio* en el propio PC Linux: cuadrícula drag-and-drop con intercambio de teclas, `Ctrl+Z` / `Ctrl+Shift+Z` / `Ctrl+D`, asistente inicial de 3 pasos, constructor de temas, copias de seguridad y diagnóstico).
3. **Compatibilidad Directa de Perfiles `.tactoprofile.json`**:
   - Mismo esquema JSON (`TactoPortableProfile`, `AppConfig`, `PadPage`, `PadItem`, `PadAction`, `WidgetConfig`).
   - **Traducción inteligente de modificadores al importar perfiles de Mac**: cuando `sourcePlatform == "macos"`, ofrecer (activado por defecto) convertir `cmd` (`⌘`) → `ctrl` (`Ctrl`) en atajos estándar (`⌘C/V/X/Z/T/W/L/F/S` → `Ctrl+C/V/X/Z/T/W/L/F/S`).
   - **Auto-Perfil multiplataforma (`crossPlatformAppSlug`)**: asociar automáticamente `"obs"`, `"spotify"`, `"browser"`, `"vscode"`, `"davinci-resolve"`, `"qbittorrent"`, `"plex"`, `"obsidian"`, `"photo-editor"` con el `app_id` de Wayland o `WM_CLASS` de X11.

---

## 3. Equivalencia de Motores Nativos: macOS → Linux (Rust Crates)

| Subsistema | En `Tacto-mac` (Swift) | En `Tacto-linux` (Rust Nativo) | Notas de Implementación |
| :--- | :--- | :--- | :--- |
| **Servidor HTTP/WS + Escudo** | `NWListener` (`PadWebServer`) | `axum` + `tokio` + `tower` | Mismo filtro IP (`localhost` / `LAN` / `tailscale0` `100.64.0.0/10`), validación `Host` + `Origin`, tokens CSPRNG 256-bit (`subtle::ConstantTimeEq`). |
| **Teclado y Trackpad 60 Hz** | `CGEvent` | Kernel **`/dev/uinput`** (`evdev` / `uinput`) | Funciona universalmente en **Wayland (GNOME, KDE, Hyprland, Sway)** y **X11** a nivel kernel sin depender del compositor. |
| **Audio General + Por App** | `CoreAudio` + AppleScript | **`PipeWire` / `PulseAudio`** (`libpulse-binding` o `wpctl`/`pactl`) | En Linux es aún más potente: permite faders reales de volumen **por aplicación** (Firefox, Spotify, Discord, VLC, juegos) y cambio instantáneo de salida Bluetooth/HDMI/USB. |
| **Multimedia + Carátulas** | `MediaRemote` + `NSAppleScript` | **`MPRIS2` sobre D-Bus** (`zbus`) | Estándar universal en Linux: controla Spotify, Firefox/Chrome (YouTube), VLC, MPV, Elisa y Rhythmbox en segundo plano con carátula, progreso y salto exacto (`Seek` / `SetPosition`). |
| **MIDI Virtual sin Drivers** | `CoreMIDI` (`MIDISourceCreate`) | **ALSA Sequencer** (`midir` / `alsa::seq`) | Crea el puerto virtual `"Tacto Virtual MIDI"` visible al instante en Ardour, Bitwig, Reaper, Carla, PipeWire-MIDI y Mixxx. |
| **Monitor en Vivo + MJPEG** | `ScreenCaptureKit` | **Wayland `xdg-desktop-portal` (`ashpd` + PipeWire)** / **X11 `XShm` (`xcap`)** | Ver sección 4.2 sobre persistencia del consentimiento `restore_token` en Wayland. |
| **Auto-Perfil + Apps Abiertas** | `NSWorkspace` + `AXUIElement` | **X11 `_NET_ACTIVE_WINDOW` (`x11rb`)** / **KDE/Sway/Hyprland IPC** / `/proc` + `.desktop` icons | Resolución de iconos reales desde `/usr/share/icons` y `~/.local/share/applications` cacheados en PNG. |
| **Telemetría + Reposo `0% CPU`** | `Mach` + `statfs` + `IOKit` | `/proc/stat`, `/proc/meminfo`, `/proc/net/dev`, `nix::sys::statvfs`, `/sys/class/power_supply` | Lectura directa en microsegundos sin lanzar procesos. **Modo reposo `0% CPU`** idéntico cuando `active_websockets == 0` y `/studio` no está abierto. |
| **Integraciones de Red** | `URLSession` / `URLSessionWebSocketTask` | `reqwest` + `tokio-tungstenite` | **OBS WebSocket v5 (`:4455`)**, **Home Assistant**, **qBittorrent API v2 (`:8080`, con auto-parche PBKDF2 en `~/.config/qBittorrent/qBittorrent.conf`)**, **Plex (`:32400`)** y **Tailscale (`tailscale0`)**. |
| **Bandeja de Sistema + Arranque** | `NSStatusItem` + `LaunchAgents` | **`ksni` (StatusNotifierItem D-Bus)** + `systemd --user` (`tacto.service`) | Ver sección 4.3 para degradación elegante en GNOME sin extensión AppIndicator. |

---

## 4. Tres Puntos Críticos de Linux que Deben Resolverse de Serie

### 4.1. Permisos de `/dev/uinput` sin ejecutar Tacto como `root`
Por defecto en muchas distros `/dev/uinput` pertenece a `root:root` (`0600`). **Nunca** se debe ejecutar `tacto` como `root` (rompería la sesión D-Bus de usuario de PipeWire, MPRIS2 y el portal de Wayland).
- **Solución integrada (`tacto setup-input` + Paso 1 del Asistente Inicial)**:
  1. Comprobar al arrancar si `OpenOptions::new().write(true).open("/dev/uinput")` tiene permiso.
  2. Si falla, el Paso 1 del Asistente en `http://127.0.0.1:7341/studio` muestra un comando claro de 1 línea (`sudo tacto setup-input`) que instala `/etc/udev/rules.d/99-tacto-uinput.rules`:
     ```udev
     KERNEL=="uinput", SUBSYSTEM=="misc", MODE="0660", GROUP="input", OPTIONS+="static_node=uinput", TAG+="uaccess"
     ```
     añade el usuario al grupo `input` si la distro no usa `uaccess` (`systemd-logind`), y ejecuta `udevadm control --reload-rules && udevadm trigger` para que funcione **al instante sin reiniciar**.

### 4.2. Consentimiento de Captura de Pantalla en Wayland (`xdg-desktop-portal`)
En Wayland, por diseño de seguridad, la aplicación no puede capturar el monitor silenciosamente: `org.freedesktop.portal.ScreenCast` muestra un diálogo nativo del escritorio para elegir qué monitor compartir.
- **Solución obligatoria**:
  1. Iniciar la sesión `ScreenCast` **únicamente** cuando el usuario pulse *«Conectar Monitor en Vivo»* (nunca al arrancar el demonio).
  2. Pasar **`persist_mode = 2` (`PersistMode::ExplicitlyRevoked`)** en `SelectSources` y guardar el **`restore_token`** devuelto por el portal en `~/.config/tacto/screencast_token`.
  3. En sesiones posteriores, pasar ese `restore_token` a `SelectSources`: tanto **GNOME (`xdg-desktop-portal-gnome`)** como **KDE (`xdg-desktop-portal-kde`)** restauran el monitor compartido sin volver a preguntar.
  4. En sesiones **X11**, usar directamente `XShm` / `xcap` sin diálogo.

### 4.3. GNOME Estándar sin Extensión de Bandeja de Sistema (*System Tray*)
GNOME puro (Fedora Workstation, Debian GNOME, Arch GNOME) no muestra iconos de bandeja salvo que el usuario tenga instalada la extensión *AppIndicator* (Ubuntu sí la trae de serie; KDE, Cinnamon, MATE y XFCE también).
- **Solución obligatoria**:
  1. Intentar registrar el icono StatusNotifierItem (`ksni`) en D-Bus de forma **no bloqueante**. Si el watcher D-Bus no existe, continuar con normalidad sin error ni aviso molesto.
  2. Instalar siempre `~/.local/share/applications/tacto-studio.desktop` (con el icono `Assets/tacto-icon.png`) de modo que abrir **Tacto** desde el cajón de aplicaciones de GNOME:
     - Si el demonio `tacto` aún no está corriendo, lo arranca en segundo plano y abre `http://127.0.0.1:7341/studio`.
     - Si ya está corriendo (vía `systemd --user enable --now tacto`), simplemente abre `http://127.0.0.1:7341/studio`.
  3. Incluir un botón *«Detener servidor Tacto»* y estado del servicio `systemd --user` dentro de la pestaña `04 · Conexión y Ajustes` de `/studio` para quienes no tengan bandeja de sistema.

---

## 5. Calidad Operativa, Copias de Seguridad, Diagnóstico y CI

`Tacto-linux` debe incluir desde su `v1.0.0` (equivalente funcional a `Tacto-mac v1.3.0`):
1. **Asistente Inicial de 3 Pasos en `/studio`**:
   - Paso 1: Verificación de `/dev/uinput` (`tacto setup-input`).
   - Paso 2: QR en vivo (LAN + `tailscale0` si existe) + PIN de 6 dígitos con confirmación en verde al vincular la tablet.
   - Paso 3: Selección de tema inicial (o importación de un `.tactoprofile.json` exportado desde `Tacto-mac`!).
2. **Copias Automáticas Fechadas**: en `~/.config/tacto/backups/` (conservando las últimas 12 antes de actualizar, importar o restaurar).
3. **Informe de Diagnóstico Seguro (`tacto diagnostics` y botón en `/studio`)**: exporta distro (`/etc/os-release`), tipo de sesión (`$XDG_SESSION_TYPE` Wayland/X11, `$XDG_CURRENT_DESKTOP`), acceso a `/dev/uinput`, PipeWire, MPRIS2, ALSA MIDI, portal ScreenCast y puertos activos, **sin incluir nunca tokens, PINs, IPs privadas ni rutas personales**.
4. **GitHub Actions CI (`Tacto-linux`)**: compilación automática en Ubuntu para `x86_64-unknown-linux-gnu` y `aarch64-unknown-linux-gnu`, tests `--self-test`, validación ES5 de `pad.js`, generación de `Tacto-linux-x86_64.tar.gz` + `.deb` + archivo `.sha256` en cada Release.
