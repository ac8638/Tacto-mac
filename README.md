<p align="center">
  <img src="Assets/tacto-icon.png" width="128" height="128" alt="Tacto Icon">
</p>

<h1 align="center">Tacto Studio · macOS</h1>

<p align="center">
  <strong>Macropad inalámbrico, monitor interactivo, consola Spotify &amp; YouTube y centro de control táctil para macOS</strong><br>
  <em>Wireless Web Macropad, Live Interactive Monitor, Spotify &amp; YouTube Deck &amp; Control Center for macOS</em>
</p>

<p align="center">
  <a href="#-español"><strong>🇪🇸 Documentación en Español</strong></a> &nbsp;·&nbsp;
  <a href="#-english-overview"><strong>🇬🇧 English Documentation</strong></a> &nbsp;·&nbsp;
  <a href="../../releases"><strong>⬇️ Descargar / Download Releases</strong></a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Versión-v1.1.0-3DDC84?style=flat-square" alt="v1.1.0">
  <img src="https://img.shields.io/badge/macOS-14.0%2B%20(Sonoma%20%2F%20Sequoia%20%2F%20Tahoe)-111111?style=flat-square&logo=apple" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Apple%20Silicon-arm64%20Nativo-FF4D2A?style=flat-square" alt="Apple Silicon">
  <img src="https://img.shields.io/badge/Idiomas-ES%20%7C%20EN%20%7C%20FR%20%7C%20DE%20%7C%20PT-2EE6D6?style=flat-square" alt="5 Languages">
  <img src="https://img.shields.io/badge/Licencia-MIT-EDEBE4?style=flat-square" alt="MIT License">
</p>

---

## 📸 Vista previa (Datos de demostración ficticios / Synthetic Demo Data)

> *Todas las capturas siguientes han sido generadas en un entorno aislado de demostración (`10.0.0.10:7341`, PIN `123456` e ISOs públicas de Linux).*

### Panel Principal en Tablet y Consola dedicada de Spotify & YouTube
<p align="center">
  <img src="Assets/screenshots/pad-principal-obsidiana.png" width="49%" alt="Panel Principal Obsidiana">
  <img src="Assets/screenshots/pad-spotify-youtube.png" width="49%" alt="Spotify y YouTube Studio">
</p>

### Colección de Temas Visuales de Tacto & Centro Multimedia / Discos
<p align="center">
  <img src="Assets/screenshots/temas-tacto-mosaico.png" width="49%" alt="Temas Tacto">
  <img src="Assets/screenshots/pad-multimedia-plex-qbit.png" width="49%" alt="Multimedia y Discos">
</p>

### Editor Nativo Tacto Studio en macOS, Menú Rápido y Modo Vertical en Móvil
<p align="center">
  <img src="Assets/screenshots/tacto-studio-mac.png" width="58%" alt="Tacto Studio en macOS">
  <img src="Assets/screenshots/tacto-menubar-mac.png" width="20%" alt="Menú de macOS">
  <img src="Assets/screenshots/movil-vertical-adaptativo.png" width="18%" alt="Modo Móvil Vertical">
</p>

---

## 🇪🇸 Español

### ¿Qué es Tacto?

**Tacto** es una aplicación nativa y ultraligera para la barra de menús de macOS (escrita en Swift puro, cero dependencias externas) que convierte cualquier **tablet Android, iPad (incluso antiguos con iOS 9+), móvil Android/iPhone u ordenador** en una superficie física de control táctil a través del navegador web, sin instalar ninguna aplicación en el dispositivo.

- **Multi-idioma integrado (`🌐 ES / EN / FR / DE / PT`)**: cambia de idioma en un toque tanto desde el icono de la barra de menús del Mac y *Tacto Studio* como desde el propio navegador del móvil/tablet (incluso antes de introducir el PIN).
- **100 % Modular y Portable**: detecta en el primer arranque qué aplicaciones están instaladas en ese Mac y oculta automáticamente las integraciones opcionales que no se usen (*qBittorrent*, *Plex*, etc.), permitiendo mostrarlas, ocultarlas (`👁️`) o reordenarlas (`↑` / `↓`) en un clic.

---

### Novedades y características clave

#### 1. Consola dedicada de Spotify & YouTube (`Spotify & YouTube Studio`)
- **Control nativo directo (sin perder pulsaciones)**: combina control directo por eventos de `Spotify.app`, `Apple Music`, canal `MediaRemote` de macOS (el mismo que utilizan los AirPods y el Centro de Control) y control directo sobre pestañas de **YouTube / YouTube Music** en *Brave, Chrome, Arc, Safari, Edge y Vivaldi*.
- **Panel dedicado con selector `AUTO` · `● SPOTIFY` · `▶ YOUTUBE`**:
  - **En Spotify**: título, artista, portada en directo, barra de tiempo deslizable, `⏮ Prev`, `⏪ −10s`, `⏯ Play/Pause`, `⏩ +10s`, `⏭ Next`, **`SHUFFLE` (Aleatorio)**, **`REPEAT` (Repetir)** y **volumen interno propio de Spotify (`VOL −` / `VOL +`)** en segundo plano sin cambiar de ventana.
  - **En YouTube**: detección automática del título del vídeo abierto, salto **`−10s` / `+10s`**, siguiente/anterior vídeo, **`CC SUBS` (Subtítulos)**, **`TEATRO`**, **`FULL` (Pantalla completa)** y selector de **velocidad (`1×` / `1.25×` / `1.5×` / `2×`)**.

#### 2. Botón «☀ Pantalla Activa» Inteligente (Restringido a tu Red Wi-Fi Local)
- Permite mantener encendida la pantalla de tu tablet o móvil (`Screen Wake Lock API` + pulso de mantenimiento para tablets antiguas) mientras trabajas en el escritorio.
- **Protección automática fuera de casa**: el servidor verifica en cada conexión si el dispositivo está en la **misma red Wi-Fi/LAN local** o entrando desde fuera (por ejemplo, vía 4G/5G con Tailscale). Si detecta acceso externo, **bloquea y desactiva automáticamente «Pantalla Activa» (`🔒 SOLO LAN`)** para que tu móvil nunca quede desbloqueado accidentalmente fuera de casa.

#### 3. Arquitectura de Seguridad Reforzada (Defensa en Profundidad)
- **Tokens criptográficos `CSPRNG` de 256 bits (`SecRandomCopyBytes`)** verificados en **tiempo constante** (protección frente a ataques de temporización) + limpieza inmediata de `?token=` en la barra de direcciones (`history.replaceState`).
- **PIN rotatorio de 6 dígitos con caducidad y bloqueo anti-fuerza bruta** tras intentos fallidos + botón de pánico **«🚨 Revocar Todos y Rotar PIN»**.
- **Cortafuegos TCP de Ámbito de Red**: rechaza cualquier IP pública a nivel de socket y permite elegir en 1 clic entre:
  1. *Wi-Fi Local + Tailscale Cifrado* (exige PIN siempre en accesos remotos).
  2. *Solo Red Local Wi-Fi / Ethernet* (bloquea cualquier conexión externa).
  3. *Solo este Mac (`127.0.0.1`)*.
- **Protección Anti-CSRF, Anti-CSWSH y Anti-DNS-Rebinding**: sin `Access-Control-Allow-Origin: *`, validación estricta de cabeceras `Host` y `Origin`, más `Content-Security-Policy`, `X-Frame-Options: DENY` y `X-Content-Type-Options: nosniff`.
- **Aislamiento de archivos y scripts**: las acciones solo ejecutan UUIDs preconfigurados localmente en el Mac (nunca comandos arbitrarios desde la red), bloquean cualquier ruta oculta (`.ssh`, `.config`, `~/Library`, `/System`, `/etc`) y permiten desactivar scripts personalizados o descargas desde **Tacto Studio → 04 · Pro y Seguridad**.

#### 4. Superficie Completa de Estudio, Monitor en Vivo y Módulos Opcionales
- **Faders deslizables continuos** con 5 paquetes de sonido mecánico (*Thock*, *Clicky*, *Analógico*, *Retro*, *Silencio*), **Rueda Giratoria (*Jog Dial*)**, **Trackpad Multitáctil + Teclado Remoto**, **Portapapeles en vivo** y **Gestor de Ventanas**.
- **Monitor Multi-Pantalla en Vivo (`ScreenCaptureKit`)** con control táctil directo, zoom `1×/2×/3×` para móvil, brillo por software y oscurecedor de 2.º monitor.
- **Discos (`POSIX statfs`), Tacto Drop bidireccional y Spotlight Remoto (`mdfind`)**.
- **qBittorrent (con activador WebUI v4/v5 en 1 clic) + Plex Media Server + Modo Cine + Tailscale QR**.
- **10 Temas Visuales Originales de Tacto**: *Obsidiana, Terracota, Neón K, Telemetría, Atelier, Fósforo, Tablero Mecánico, Válvula, Horizonte y Analógico 80* + Constructor de Tema Propio.
- **Actualizador integrado desde GitHub en 1 clic** (desde *Releases* empaquetadas o compilando la rama `main`).

---

### Diagrama de arquitectura

```mermaid
flowchart LR
    subgraph Cliente["Tablet / Móvil / PC (Navegador Web · ES/EN/FR/DE/PT)"]
        UI["Interfaz Táctil Adaptativa\nWakeLock solo en LAN"]
    end

    subgraph Mac["Tacto.app en macOS (Swift Nativo · Cero Dependencias)"]
        FW["Escudo PadWebServer\nFiltro IP · Anti-CSRF · Anti-Rebinding\nTokens CSPRNG 256-bit (:7341/:7342)"]
        STORE["AppStateStore + GitHubUpdater\nPerfiles, 10 Temas, Idiomas y Auto-Update"]
        ENG["MacSystemEngine\nCoreAudio · MediaRemote · Spotify/YouTube\nScreenCaptureKit · CGEvent · statfs"]
    end

    UI <-->|"WebSocket Tiempo Real"| FW
    FW <--> STORE
    FW <--> ENG
```

---

### Instalación en macOS

Requisitos: **macOS 14.0+** en Mac con **Apple Silicon (`arm64`)**.

#### Opción A · Descargar aplicación lista para usar (Releases)
1. Descarga **`Tacto-macOS.zip`** desde [**Releases**](../../releases), descomprímelo y arrastra **`Tacto.app`** a **`/Applications`**.
2. Al ser software libre sin certificado de pago de Apple Developer, autoriza el primer arranque en Gatekeeper ejecutando una sola vez en **Terminal**:
   ```bash
   xattr -cr /Applications/Tacto.app
   open /Applications/Tacto.app
   ```

#### Opción B · Compilar desde el código fuente
```bash
git clone https://github.com/ac8638/Tacto-mac.git
cd Tacto-mac
chmod +x build_app.sh
./build_app.sh
cp -R Tacto.app /Applications/Tacto.app && rm -rf Tacto.app
open /Applications/Tacto.app
```

---

## 🇬🇧 English Overview

**Tacto Studio** is a zero-dependency native macOS menu bar application (written in pure Swift) that turns any **Android tablet, iPad (including legacy iOS 9+ devices), iPhone, Android phone, or desktop browser** into a low-latency wireless macropad, interactive live screen monitor, and media studio controller — with zero client apps to install.

### Key Highlights
- **5 Built-In Languages (`🌐 Auto / ES / EN / FR / DE / PT`)**: switch languages with one tap from the macOS menu bar, *Tacto Studio*, or directly on the mobile/tablet web client.
- **Dedicated Spotify & YouTube Studio Deck**: native background control for **Spotify** (Play/Pause, Next/Prev, ±10s, Shuffle, Repeat, independent Spotify volume, draggable scrubber) and **YouTube / YouTube Music** across Brave, Chrome, Arc, Safari, Edge, and Vivaldi (±10s, Next/Prev video, Subtitles, Theater, Fullscreen, 1×–2× speed) powered by macOS `MediaRemote` + Apple Events.
- **LAN-Only Smart Screen Wake Lock (`☀ AWAKE` / `🔒 LAN ONLY`)**: keeps your docked tablet or phone screen awake while on your home Wi-Fi, and **automatically disables and locks out Wake Lock when connecting remotely** (e.g. over Tailscale / cellular) so your phone never stays unlocked away from home.
- **Hardened Local Security**: 256-bit `SecRandomCopyBytes` CSPRNG tokens with constant-time comparison, rotating 6-digit pairing PIN with brute-force lockout, configurable TCP network scope (*LAN + Tailscale*, *LAN Only*, or *Localhost Only*), strict `Host` & `Origin` validation against DNS Rebinding and CSRF, hidden/system path protection, and 1-click device revocation.
- **10 Original Hardware Themes + Custom Theme Builder**, **Live Multi-Monitor Capture (`ScreenCaptureKit`)**, **Multi-Touch Trackpad & Keyboard**, **Rotary Jog Dial**, **POSIX `statfs` Disk Telemetry**, **Tacto Drop**, **Optional Auto-Detected qBittorrent & Plex Modules**, and **1-Click GitHub Auto-Updater**.

### Quick Install
Download **`Tacto-macOS.zip`** from [**Releases**](../../releases), move **`Tacto.app`** to `/Applications`, and run once in Terminal:
```bash
xattr -cr /Applications/Tacto.app && open /Applications/Tacto.app
```

---

## Licencia / License

[MIT](LICENSE) © 2026 ac8638
