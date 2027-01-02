<p align="center">
  <img src="Assets/tacto-icon.png" width="124" height="124" alt="Tacto Icon">
</p>

<h1 align="center">Tacto · Wireless Stream Deck for macOS</h1>

<p align="center">
  <strong>Turn any tablet or phone — even an old iPad on iOS 9 — into a free, open-source Stream Deck, virtual MIDI controller &amp; live monitor for your Mac.</strong><br>
  <em>Convierte cualquier iPad, tablet Android o móvil en un Stream Deck inalámbrico, controlador CoreMIDI y consola OBS / Spotify / Plex / Home Assistant desde el navegador, sin instalar nada en la tablet.</em>
</p>

<p align="center">
  <a href="#-instalación-en-1-minuto--1-minute-quick-start"><strong>⚡ Instalación en 1 Minuto</strong></a> &nbsp;·&nbsp;
  <a href="#-español"><strong>🇪🇸 Español</strong></a> &nbsp;·&nbsp;
  <a href="#-english-overview"><strong>🇬🇧 English</strong></a> &nbsp;·&nbsp;
  <a href="https://github.com/ac8638/Tacto-Linux"><strong>🐧 Tacto-Linux</strong></a> &nbsp;·&nbsp;
  <a href="../../releases/latest"><strong>⬇️ Download Latest Release (.zip)</strong></a>
</p>

<p align="center">
  <a href="../../releases/latest"><img src="https://img.shields.io/badge/Release-v1.3.1-0A84FF?style=flat-square" alt="v1.3.1"></a>
  <img src="https://img.shields.io/badge/macOS-14.0%2B%20(Sonoma%20%2F%20Sequoia%20%2F%20Tahoe)-111111?style=flat-square&logo=apple" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Apple%20Silicon-arm64%20Native-FF4D2A?style=flat-square" alt="Apple Silicon">
  <img src="https://img.shields.io/badge/Swift-Zero%20Dependencies-3DDC84?style=flat-square" alt="Pure Swift">
  <img src="https://img.shields.io/badge/Languages-ES%20%7C%20EN%20%7C%20FR%20%7C%20DE%20%7C%20PT-2EE6D6?style=flat-square" alt="5 Languages">
  <img src="https://img.shields.io/badge/License-MIT-EDEBE4?style=flat-square" alt="MIT License">
</p>

<p align="center">
  <img src="Assets/screenshots/tacto-demo.gif" width="100%" alt="Tacto en acción: toque en la tablet y respuesta instantánea en el Mac">
</p>

---

## ⚡ Instalación en 1 Minuto / 1-Minute Quick Start

> 🔒 **Privacidad 100 % local / Local-First Privacy**: Todo funciona dentro de tu red Wi-Fi local (o tu VPN cifrada Tailscale). **Sin cuentas, sin servidores externos y cero telemetría.** *(Everything stays on your local network — no accounts, no cloud, zero telemetry).*

### 🇪🇸 En Español (macOS 14+ · Apple Silicon)
1. **Descarga** [**`Tacto-macOS.zip`**](../../releases/latest), descomprímelo y arrastra **`Tacto.app`** a tu carpeta **`/Applications`**.
2. **Primer arranque** *(firma ad-hoc de código abierto)*: haz **clic derecho → Abrir** sobre `Tacto.app`, o ejecuta una sola vez en Terminal:
   ```bash
   xattr -cr /Applications/Tacto.app && open /Applications/Tacto.app
   ```
3. **Asistente de 3 pasos al abrir**:
   - **Paso 1**: Concede el permiso de **Accesibilidad** en macOS *(necesario para que Tacto pueda enviar atajos de teclado, mover el Trackpad y colocar ventanas)*.
   - **Paso 2**: Escanea el **código QR** con la cámara de tu tablet o móvil *(en la misma Wi-Fi, sin instalar ninguna app)* e introduce el **PIN de 6 dígitos**.
   - **Paso 3**: Elige uno de los **13 temas** (o diseña el tuyo) y empieza a usarlo.

### 🇬🇧 In English (macOS 14+ · Apple Silicon)
1. **Download** [**`Tacto-macOS.zip`**](../../releases/latest) (SHA-256 checksum attached on the release), unzip, and move **`Tacto.app`** to **`/Applications`**.
2. **First launch** *(open-source ad-hoc signed)*: **Right-click → Open** on `Tacto.app`, or run once in Terminal:
   ```bash
   xattr -cr /Applications/Tacto.app && open /Applications/Tacto.app
   ```
3. **Follow the 3-step first-run wizard**: grant macOS **Accessibility** permission *(required to synthesize shortcuts & trackpad input)* → scan the **QR code** from any tablet/phone browser & enter the **6-digit PIN** → pick your theme and go.

### 🌐 Uso fuera de casa por 4G / 5G (Remote Mobile Access via Tailscale)
En el Wi-Fi de casa **no necesitas instalar ninguna app en el móvil o tablet**. Si además quieres controlar tu Mac, Plex o qBittorrent desde la calle con datos móviles (`4G / 5G`) **sin abrir puertos en el router**:
1. Instala [**Tailscale**](https://tailscale.com/download) (gratuito) **tanto en tu Mac como en tu móvil/tablet** (App Store / Google Play).
2. Inicia sesión **con la misma cuenta en ambos dispositivos** y activa el interruptor VPN (**Connected**) en el móvil y en el Mac.
3. En el icono de Tacto en la barra de menús del Mac (o en `04 · Conexión y Ajustes`), cambia a la pestaña **`🌐 FUERA (TAILSCALE)`** y escanea **ese segundo QR (`http://100.x.x.x:7341`)** *(la dirección `192.168.x.x` solo existe dentro del Wi-Fi de casa)*.

> *English*: On home Wi-Fi, **zero apps** are needed on your tablet/phone. To connect remotely over **4G/5G** without port-forwarding, install the free **Tailscale** app on **both your Mac and your phone/tablet** under the same account, turn the VPN toggle **ON**, and scan the **`🌐 REMOTE (TAILSCALE)`** QR (`http://100.x.x.x:7341`) inside Tacto.

---

## 📸 Galería Visual / Visual Gallery

<p align="center">
  <img src="Assets/screenshots/tacto-studio-mac.png" width="100%" alt="Tacto Studio para macOS">
</p>

| **Mosaico de 6 Estéticas Distintas (13 Temas + Constructor 100 % a Medida)** | **Agenda, Recordatorios, OBS & AirPods (Tema Cupertino Cristal)** |
| :---: | :---: |
| <img src="Assets/screenshots/temas-tacto-mosaico.png" width="100%" alt="Mosaico de 6 Temas"> | <img src="Assets/screenshots/pad-agenda-obs-pro.png" width="100%" alt="Agenda OBS y Audio en Cupertino Cristal"> |
| *Cupertino Cristal, Cápsula Fluida, Aluminio Studio, Neón K, Analógico 80 y Atelier* + **Constructor 100 % configurable** | Cristal translúcido estilo Control Center con citas, checklist de Recordatorios, escenas OBS y salidas AirPods |

| **Panel Principal Curvo + Columna Fija (Tema Cápsula Fluida)** | **Spotify & YouTube Studio (Tema Aluminio Studio · Claro)** |
| :---: | :---: |
| <img src="Assets/screenshots/pad-principal-obsidiana.png" width="100%" alt="Panel Principal en Cápsula Fluida"> | <img src="Assets/screenshots/pad-spotify-youtube.png" width="100%" alt="Spotify y YouTube en Aluminio Studio"> |
| Diseño orgánico sin cuadrados: columna fija *Split Deck*, botones `1×1` circulares con aro de color y fader redondeado | Estética Apple Claro blanco porcelana con control directo de Spotify (*Shuffle, Repeat, Vol*) y YouTube (*±10s, Subs, Velocidad*) |

| **Cine, qBittorrent, Plex & Discos (Tema Telemetría)** | **Menú macOS (Obsidiana) y Móvil Vertical (Tema Terracota)** |
| :---: | :---: |
| <img src="Assets/screenshots/pad-multimedia-plex-qbit.png" width="100%" alt="Multimedia y Discos en Telemetría"> | <img src="Assets/screenshots/tacto-menubar-mac.png" width="49%" alt="Menú macOS"> <img src="Assets/screenshots/movil-vertical-adaptativo.png" width="38%" alt="Modo Móvil Vertical en Terracota"> |
| Instrumentación táctica en grafito oliva y ámbar con cola de descargas, sesiones Plex y espacio real de discos (`statfs`) | Menú rápido en barra de macOS (QR Wi-Fi + Tailscale) y vista vertical en móvil con el tema cálido mate *Terracota* |

> *Nota: Todas las imágenes muestran un entorno sintético de demostración (`10.0.0.10:7341`, PIN `123456` e ISOs públicas, sin datos personales).*

---

## 🇪🇸 Español

### ¿Por qué Tacto?

**Tacto** está escrito desde cero en **Swift nativo sin dependencias externas** para ser rápido, silencioso (`0 % de CPU` cuando no hay ninguna tablet conectada) y gratuito bajo licencia MIT. Funciona en cualquier navegador moderno o clásico — incluido **Safari en iPads antiguos con iOS 9+** — para darle una segunda vida real a cualquier tablet sobre tu escritorio.

### Novedades destacadas de `v1.3.1` / `v1.3.0`

- **Nuevo en `v1.3.1` (Paridad y Sincronización Bidireccional con [`Tacto-Linux`](https://github.com/ac8638/Tacto-Linux))**:
  - **Botones «Probar conexión» con diagnóstico inline (`✓` / `✗`)** en `04 · Conexión y Ajustes` para **OBS Studio WebSocket v5** (verificación SHA-256 + nº de escenas y escena activa), **qBittorrent API v2** (login y nº de torrents), **Plex Media Server** (`X-Plex-Token` y sesiones activas) y **Home Assistant** (`Bearer` token y entidades).
  - **Integración de Alexa y Plantilla Rápida de `Webhook HTTP`**: guía práctica y plantilla lista para disparar rutinas de Alexa mediante **Home Assistant** (`alexa_media` / `script.*`) o mediante **`Webhook HTTP`** (Voice Monkey, `/api/webhook/...` de HA y TriggerCMD).
  - **Plantillas ampliadas a 15 botones (`5×3`) con `crossPlatformAppSlug`**: *Slack / Discord / Teams* (`chat`), *Obsidian Notas* (`obsidian`), *Gestor de Ventanas* (`windows`), *PhotoCraft* (`photo-editor`) y *Reuniones: Meet / Zoom / Discord* (`meetings`).
  - **Conversión automática `⌘` ↔ `Ctrl` en perfiles `.tactoprofile.json`**: importa y exporta paneles entre `Tacto-mac` y `Tacto-Linux` convirtiendo modificadores y subtítulos automáticamente.

1. **Motor Ultraligero (`0 % de CPU` en Reposo) + Ocultado Automático del Dock**
   - Cuando no hay ninguna tablet conectada y cierras la ventana de *Tacto Studio*, Tacto detiene todos los sondeos en segundo plano (`0 % CPU`), desaparece limpiamente del Dock / `⌘+Tab` quedando solo en la barra de menús y despierta al instante cuando entra tu tablet.
   - Ejecución de `NSAppleScript` precompilado en memoria (cero subprocesos `/usr/bin/osascript`), cachés inteligentes de CoreAudio/discos y actualización diferencial `data-sig` en el navegador sin *DOM thrashing*.
2. **Asistente Inicial de 3 Pasos («Modo Solo Funciona»)**
   - Guía paso a paso en el primer arranque: permiso de Accesibilidad → QR + PIN en vivo con confirmación automática al vincular la tablet → elección de estética inicial.
3. **Columna Fija Global (*Split Deck*) y Conmutador Dinámico de Apps Abiertas**
   - **Columna Fija (`📌 Fija`)**: mantiene tus 3 controles clave (*Micro*, *Salida Audio/AirPods* y *Play/Pausa*) fijos a la izquierda aunque el panel principal cambie automáticamente de perfil al cambiar de app en el Mac.
   - **Widget «Apps Abiertas en el Mac»**: muestra en vivo las aplicaciones en ejecución con sus iconos reales; un toque las enfoca y mantener `0,6 s` las oculta.
4. **Controlador `CoreMIDI` Virtual Nativo sin Drivers (`Tacto Virtual MIDI`)**
   - Puerto MIDI virtual detectado al instante en **Logic Pro, Ableton Live, GarageBand, MainStage, Reaper y apps DJ**: pads de notas/CC, banco de **4 Faders CC continuos (`CC1`, `CC7`, `CC11`, `CC74`)** y modo **MIDI CC1** en la rueda *Jog Dial*.
5. **Monitor en Vivo Adaptativo a la Red (`RED: AUTO` + Stream `MJPEG` + Ahorro `4G/5G`)**
   - Adapta resolución y compresión midiendo la latencia real (LAN vs. Tailscale 4G/5G) o transmite vídeo continuo mediante `GET /api/screen-stream` (`MJPEG FLUIDO`), con zoom táctil y clic directo en tus monitores del Mac.
6. **Salvapantallas «Pantalla de Salón» con Carátula Grande + Botones con Estado Real**
   - Deja la tablet encendida en el escritorio como marco con **carátula grande del álbum en reproducción**, reloj, clima y próxima cita del calendario.
   - **Estados vivos expresivos**: micrófono silenciado en **rojo alerta**, grabación/directo OBS con **borde rojo parpadeante (*tally*)**, estado de **VPN Tailscale** y aviso de **CPU alta (`>80 %`)**.
7. **Editor Visual con `⌘Z` / `⇧⌘Z`, Duplicar (`⌘D`), Intercambio Directo y Constructor de Temas 100 % Configurable**
   - Arrastra una tecla sobre otra ocupada para **intercambiar sus posiciones**, duplica controles en 1 clic y elige entre **13 temas incluidos** o el **Constructor 100 % a Medida** (colores, fuentes, curvatura `0–48 px`, separación, borde, sombra y logo PNG).
8. **Perfiles Compartibles con Vista Previa (Archivo o URL), Copias Automáticas, Diagnóstico y `SHA-256`**
   - Importa perfiles `.tactoprofile.json` desde archivo o enlace `https://...` con **vista previa antes de aplicar**, copias automáticas fechadas en `~/Library/Application Support/Tacto/backups/`, **informe de diagnóstico sin datos privados** y compilación verificada en **GitHub Actions con suma `SHA-256`**.

### Integraciones nativas incluidas de serie
- **Perfiles automáticos por aplicación activa (`Auto-Perfil`)** + **HUD flotante estilo Apple** en pantalla sin robar foco.
- **OBS Studio (`WebSocket v5 :4455` + miniatura en vivo de escena)**, **Home Assistant** (luces, brillo, enchufes y escenas), **Spotify & YouTube Studio**, **AirPods / CoreAudio + volumen por app**, **qBittorrent API v2**, **Plex Media Server**, **Calendario de solo lectura + entrada en 1 toque a Zoom/Meet/Teams**, **Checklist de Recordatorios**, **Atajos de Siri (`Shortcuts.app`)**, **Notas Rápidas / Dictado a Notas de Apple u Obsidian**, **Gestor de Ventanas**, **Trackpad Multitáctil**, **Rueda Jog Dial** y **Tacto Drop + Spotlight**.

### Compilar desde el código fuente
```bash
git clone https://github.com/ac8638/Tacto-mac.git
cd Tacto-mac
chmod +x build_app.sh && ./build_app.sh
cp -R Tacto.app /Applications/Tacto.app && open /Applications/Tacto.app
```

---

## 🇬🇧 English Overview

I wanted a wireless macropad with **OBS Studio scenes & live thumbnails, a dedicated Spotify/YouTube console, virtual CoreMIDI faders, Plex & qBittorrent dashboards, Home Assistant lights, live screen mirroring, multi-touch trackpad, and per-app auto-profiles** — free, fast, and open source.

**Tacto (`v1.3.1`)** is built in pure native Swift with zero external dependencies (and 100% `.tactoprofile.json` `⌘` ↔ `Ctrl` profile-compatible with [**Tacto-Linux**](https://github.com/ac8638/Tacto-Linux)):
- **Works on any browser (even iOS 9+ Safari on old iPads)**: no companion app to install on your tablet or phone.
- **Zero-clutter & ultra-light**: `0% CPU` idle sleep when no tablet is connected, auto-hides from the macOS Dock when *Tacto Studio* closes, and runs pre-compiled in-memory `NSAppleScript` with differential DOM updates.
- **13 themes + 100% configurable Custom Theme Builder**, **Global Pinned Split-Deck Column**, **Dynamic Running Mac Apps Switcher**, **Zero-Driver `CoreMIDI` (`Tacto Virtual MIDI`)**, **Adaptive `MJPEG` / `AUTO` Screen Mirror**, **Large Album Cover Screensaver**, **Dual-Action Keys (tap vs. `0.6s` hold)**, **Undo/Redo/Duplicate/Drag-Swap Editor**, **Shareable `.tactoprofile.json` Profiles (file or URL with preview)**, **Automatic Backups**, and **1-Click Privacy-Safe Diagnostics**.
- **Local-first security**: 256-bit constant-time CSPRNG tokens, rotating 6-digit pairing PIN with brute-force lockout, public-WAN TCP drop filter (Local Wi-Fi + encrypted Tailscale support), strict `Host`/`Origin` anti-CSRF & anti-DNS-rebinding checks, and automated GitHub Actions builds with **`SHA-256` checksums**.

---

## Licencia / License

[MIT](LICENSE) © 2026 ac8638
