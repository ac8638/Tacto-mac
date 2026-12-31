<p align="center">
  <img src="Assets/tacto-icon.png" width="128" height="128" alt="Tacto Icon">
</p>

<h1 align="center">Tacto Studio · macOS</h1>

<p align="center">
  <strong>Stream Deck inalámbrico, centro de control Apple, consola OBS / Spotify / YouTube y monitor interactivo para macOS</strong><br>
  <em>Wireless Web Stream Deck, Live OBS &amp; Media Console, Smart Home &amp; Interactive Monitor for macOS</em>
</p>

<p align="center">
  <a href="#-español"><strong>🇪🇸 Documentación en Español</strong></a> &nbsp;·&nbsp;
  <a href="#-english-overview"><strong>🇬🇧 English Documentation</strong></a> &nbsp;·&nbsp;
  <a href="../../releases"><strong>⬇️ Descargar / Download Releases</strong></a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Versión-v1.2.0-0A84FF?style=flat-square" alt="v1.2.0">
  <a href="../../releases"><img src="https://img.shields.io/github/downloads/ac8638/Tacto-mac/total?style=flat-square&label=Descargas&color=FFB000" alt="Descargas Totales"></a>
  <img src="https://img.shields.io/badge/macOS-14.0%2B%20(Sonoma%20%2F%20Sequoia%20%2F%20Tahoe)-111111?style=flat-square&logo=apple" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Apple%20Silicon-arm64%20Nativo-FF4D2A?style=flat-square" alt="Apple Silicon">
  <img src="https://img.shields.io/badge/Idiomas-ES%20%7C%20EN%20%7C%20FR%20%7C%20DE%20%7C%20PT-2EE6D6?style=flat-square" alt="5 Languages">
  <img src="https://img.shields.io/badge/Licencia-MIT-EDEBE4?style=flat-square" alt="MIT License">
</p>

<p align="center">
  <img src="Assets/screenshots/tacto-studio-mac.png" width="100%" alt="Tacto Studio para macOS">
</p>

| **Mosaico de 6 Estéticas Distintas (13 Temas Incluidos)** | **Agenda, Recordatorios, OBS & AirPods (Tema Cupertino Cristal)** |
| :---: | :---: |
| <img src="Assets/screenshots/temas-tacto-mosaico.png" width="100%" alt="Mosaico de 6 Temas"> | <img src="Assets/screenshots/pad-agenda-obs-pro.png" width="100%" alt="Agenda OBS y Audio en Cupertino Cristal"> |
| *Cupertino Cristal, Cápsula Fluida, Aluminio Studio, Neón K, Analógico 80 y Atelier* (más otros 7 temas y Tema Propio) | Cristal translúcido estilo Control Center de Apple con citas, checklist de Recordatorios, escenas OBS y mezclador |

| **Panel Principal Curvo (Tema Cápsula Fluida)** | **Spotify & YouTube Studio (Tema Aluminio Studio · Claro)** |
| :---: | :---: |
| <img src="Assets/screenshots/pad-principal-obsidiana.png" width="100%" alt="Panel Principal en Cápsula Fluida"> | <img src="Assets/screenshots/pad-spotify-youtube.png" width="100%" alt="Spotify y YouTube en Aluminio Studio"> |
| Diseño orgánico sin cuadrados: botones `1×1` 100 % circulares con aro de color, cápsulas estadio y fader redondeado | Estética Apple Claro blanco porcelana con control directo de Spotify (*Shuffle, Repeat, Vol*) y YouTube (*±10s, Subs, Velocidad*) |

| **Cine, qBittorrent, Plex & Discos (Tema Telemetría)** | **Menú macOS (Obsidiana) y Móvil Vertical (Tema Terracota)** |
| :---: | :---: |
| <img src="Assets/screenshots/pad-multimedia-plex-qbit.png" width="100%" alt="Multimedia y Discos en Telemetría"> | <img src="Assets/screenshots/tacto-menubar-mac.png" width="49%" alt="Menú macOS"> <img src="Assets/screenshots/movil-vertical-adaptativo.png" width="38%" alt="Modo Móvil Vertical en Terracota"> |
| Instrumentación táctica en grafito oliva y ámbar con cola de descargas, sesiones Plex y espacio real de discos (`statfs`) | Menú rápido en barra de macOS (QR Wi-Fi + Tailscale) y vista vertical en móvil con el tema cálido mate *Terracota* |

> *Nota: Todas las imágenes anteriores muestran un entorno ficticio de demostración (`10.0.0.10:7341`, PIN `123456` e ISOs públicas).*

---

## 🇪🇸 Español

### ¿Qué es Tacto?

**Tacto** es una aplicación nativa y ultraligera para la barra de menús de macOS (escrita en Swift puro, cero dependencias externas) que convierte cualquier **iPad (incluso antiguos con iOS 9+), tablet Android, iPhone, móvil Android u ordenador** en una consola táctil inalámbrica tipo *Stream Deck* a través del navegador web, sin instalar ninguna aplicación en el dispositivo.

---

### Novedades destacadas de `v1.2.0`

1. **Perfiles Automáticos por Aplicación en Primer Plano (`Auto-Perfil`) + HUD Flotante Estilo Apple**
   - El panel cambia automáticamente al enfocar en tu Mac **Final Cut Pro, OBS Studio, DaVinci Resolve, Spotify, Navegador, PhotoCraft, VS Code, Obsidian** o varias apps agrupadas en un mismo perfil.
   - Incluye un **HUD flotante translúcido estilo OSD de Apple** en la pantalla del Mac que confirma visualmente las acciones y cambios de perfil durante `1,2 s` sin robar nunca el foco del teclado ni del ratón.
2. **3 Nuevos Temas Curvos y Estilo Apple (13 Temas Desbloqueados + Tema Propio)**
   - **Cupertino Cristal**: estética translúcida estilo *Control Center* de macOS / iPadOS con cristal esmerilado (`backdrop-filter: blur`), botones `1×1` tipo burbuja y deslizadores cápsula.
   - **Cápsula Fluida**: diseño orgánico moderno **sin esquinas cuadradas** (botones `1×1` 100 % circulares con doble aro y muelle elástico, tarjetas horizontales en cápsula estadio y carátulas circulares).
   - **Aluminio Studio**: modo claro minimalista en blanco porcelana, plata anodizada y acentos Azul Apple (`#007AFF`).
3. **Botones `1×1` con Estado en Vivo y Doble Acción (Toque Corto vs. Mantener `0,6 s`)**
   - Cada tecla individual puede mostrar en tiempo real **`CPU %`**, **`RAM %`**, **estado del micrófono**, **cronómetro `LIVE/REC` de OBS**, **salida de audio / AirPods activa**, **estado de luces de Home Assistant**, **batería** o **tamaño de la Papelera**.
   - **Doble acción por botón (`⏱`)**: asigna una acción principal al tocar y una acción secundaria al mantener pulsado `0,6 s` (por ejemplo: *tocar* = conectar AirPods / *mantener* = siguiente salida de audio; *tocar* = abrir Papelera / *mantener* = vaciar Papelera).
4. **Integración Nativa con OBS Studio (`WebSocket v5 :4455` + Miniatura en Vivo)**
   - Auto-configuración en 1 clic de `obs-websocket`, cambio instantáneo de escenas, mostrar/ocultar fuentes, Iniciar/Parar Directo y Grabación con cronómetro en tiempo real, Replay Buffer, Cámara Virtual y **vista previa en miniatura de la escena activa** directamente en la tablet.
5. **Home Assistant (Domótica desde la Tablet)**
   - Botones `1×1` y widget completo para encender/apagar luces inteligentes, ajustar brillo (`25 % – 100 %`), controlar enchufes y activar escenas de habitación.
6. **Calendario, Recordatorios (`EventKit`), Atajos de Siri (`Shortcuts.app`) y Notas Rápidas / Dictado**
   - **Widget de Calendario de macOS**: muestra tus próximas citas con cuenta atrás y botón directo en 1 toque para entrar a reuniones de **Zoom, Google Meet o Teams**.
   - **Widget de Recordatorios de macOS**: marca tareas como completadas o añade nuevos recordatorios al instante desde el móvil o iPad.
   - **Atajos de Siri / macOS (`Shortcuts.app`)** como acción nativa de botón con parámetro de entrada opcional.
   - **Nota Rápida / Dictado por Voz**: abre una hoja rápida en el móvil/tablet compatible con el dictado del teclado y guarda la nota al instante en **Notas de Apple (`Notes.app`)** o en tu bóveda de **Obsidian**.
7. **Audio & AirPods + Volumen Independiente por App y Utilidades Pro de Escritorio**
   - Conmutador de salida de audio en 1 toque (*Altavoces Mac ↔ AirPods ↔ Monitor*) y deslizadores independientes para el volumen de **Mac**, **Spotify** y **Apple Music**.
   - Acciones directas para **Modo Concentración (ocultar todas las apps salvo la activa)**, **Expulsar todos los discos externos de forma segura** y **Salvapantallas «Solo Reloj + Clima + Próxima Cita»** cuando no se toca la tablet en `X` minutos.
8. **Exportar e Importar Perfiles en 1 Clic (`.tactoprofile.json`)**
   - Exporta todo tu espacio de trabajo o una página individual en un único archivo limpio de contraseñas y tokens locales para llevar tu configuración a otro Mac o compartirla con un amigo en un clic.

---

### Seguridad Reforzada, Spotify/YouTube y Módulos Incluidos

- **Consola dedicada Spotify & YouTube Studio** (`MediaRemote` + eventos nativos en segundo plano), **Monitor Multi-Pantalla en Vivo (`ScreenCaptureKit`)**, **Trackpad Multitáctil + Teclado Remoto**, **Rueda Giratoria (*Jog Dial*)**, **Discos (`POSIX statfs`)**, **Tacto Drop + Spotlight** y módulos opcionales auto-detectados para **qBittorrent** y **Plex Media Server**.
- **5 Idiomas integrados (`🌐 Auto / ES / EN / FR / DE / PT`)** y **«☀ Pantalla Activa» restringida automáticamente a tu red Wi-Fi local (`🔒 SOLO LAN` fuera de casa)**.
- **Defensa en profundidad**: tokens `CSPRNG` de 256 bits en tiempo constante, PIN rotatorio de 6 dígitos con bloqueo anti-fuerza bruta, filtro TCP contra IPs públicas (*LAN + Tailscale*, *Solo LAN* o *Solo este Mac*), validación estricta `Host`/`Origin` contra CSRF y DNS Rebinding, bloqueo de rutas ocultas y **actualizador integrado desde GitHub** con insignia de versión visible (`v1.2.0`).

---

### Diagrama de arquitectura

```mermaid
flowchart LR
    subgraph Cliente["iPad / Tablet / Móvil (Navegador Web · 13 Temas · ES/EN/FR/DE/PT)"]
        UI["Superficie Táctil Curva o Industrial\nToque Corto + Mantener 0,6s · Salvapantallas"]
    end

    subgraph Mac["Tacto.app v1.2.0 en macOS (Swift Nativo · Cero Dependencias)"]
        FW["Escudo PadWebServer\nFiltro IP · Anti-CSRF · Tokens CSPRNG 256-bit"]
        HUD["Auto-Perfil + MacFloatingHUD\nPerfiles por App · Perfiles .tactoprofile"]
        ENG["Motores Nativos macOS\nCoreAudio/AirPods · EventKit · Shortcuts\nOBS WebSocket v5 · Home Assistant · MediaRemote"]
    end

    UI <-->|"WebSocket Tiempo Real"| FW
    FW <--> HUD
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
*(Si ya tenías una versión anterior instalada, también puedes actualizar directamente en 1 clic desde **Tacto Studio → 04 · Pro y Seguridad → Actualizar desde GitHub**).*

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

**Tacto Studio `v1.2.0`** is a zero-dependency native macOS menu bar application (written in pure Swift) that transforms any **iPad (including legacy iOS 9+ devices), Android tablet, iPhone, Android phone, or browser** into a Stream Deck–class wireless control surface, live screen monitor, and smart studio hub.

### What's New in `v1.2.0`
- **Automatic Foreground App Profiles + Apple OSD Floating HUD**: automatically switches your tablet deck as you focus Final Cut Pro, OBS, DaVinci Resolve, Browser, Spotify, PhotoCraft, VS Code, or Obsidian — with a non-activating translucent macOS HUD capsule confirming actions without stealing focus.
- **3 New Curved & Apple-Style Themes (13 Total + Custom Builder)**: *Cupertino Cristal* (frosted Liquid Glass Control Center aesthetic), *Cápsula Fluida* (100% circular keys & stadium capsules, zero square boxes), and *Aluminio Studio* (porcelain light Apple mode).
- **Live `1×1` Keycap Telemetry + Dual-Action Keys (Tap vs. `0.6s` Long-Press)**: display real-time CPU/RAM bars, mic mute state, OBS `LIVE/REC` timers, active AirPods/audio output, Home Assistant light state, or Trash size right inside single keys — and trigger a secondary action on hold.
- **Native OBS Studio WebSocket v5 (`:4455`) with Live Scene Thumbnail Preview**, **Home Assistant Smart Lights & Plugs**, **macOS Calendar & Interactive Reminders (`EventKit`)**, **Siri Shortcuts (`Shortcuts.app`)**, **AirPods / Audio Output & Per-App Volume Mixer**, **Quick Voice Dictation to Apple Notes or Obsidian**, **Tablet-Idle Clock + Weather Screensaver**, and **1-Click Portable Profile Export/Import (`.tactoprofile.json`)**.

### Quick Install
Download **`Tacto-macOS.zip`** from [**Releases**](../../releases), move **`Tacto.app`** to `/Applications`, and run once in Terminal:
```bash
xattr -cr /Applications/Tacto.app && open /Applications/Tacto.app
```

---

## Licencia / License

[MIT](LICENSE) © 2026 ac8638
