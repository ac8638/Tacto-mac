<p align="center">
  <img src="Assets/tacto-icon.png" width="128" height="128" alt="Tacto Icon">
</p>

<h1 align="center">Tacto Studio · macOS</h1>

<p align="center">
  <strong>Macropad inalámbrico, monitor interactivo en directo y centro de control táctil para macOS</strong><br>
  Funciona vía web en cualquier <strong>tablet Android, iPad (incluso antiguos con iOS 9+), móvil Android/iPhone u ordenador</strong> sin instalar ninguna app cliente.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14.0%2B%20(Sonoma%20%2F%20Sequoia%20%2F%20Tahoe)-111111?style=flat-square&logo=apple" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Arquitectura-Apple%20Silicon%20(arm64)-FF4D2A?style=flat-square" alt="Apple Silicon">
  <img src="https://img.shields.io/badge/Swift-Nativo%20Zero--Deps-F05138?style=flat-square&logo=swift" alt="Swift Nativo">
  <img src="https://img.shields.io/badge/Cliente%20Web-HTML5%20%2B%20ES5%20WebSockets-2EE6D6?style=flat-square" alt="Cliente Web Universal">
  <img src="https://img.shields.io/badge/Licencia-MIT-3DDC84?style=flat-square" alt="MIT License">
</p>

---

## ¿Qué es Tacto?

**Tacto** es una aplicación nativa y ultraligera para la barra de menús de macOS (cero dependencias externas, un único binario compilado en Swift) que levanta un servidor local HTTP + WebSocket de baja latencia (`:7341` / `:7342`). Al escanear su código QR e introducir el PIN temporal de 6 dígitos desde el navegador de cualquier tablet o móvil, el dispositivo se transforma en una consola física de estudio sincronizada en tiempo real con tu Mac.

Está diseñado para ser **100 % portable y modular**: al abrirse por primera vez en cualquier Mac, detecta qué programas están instalados y oculta automáticamente las pestañas opcionales que esa persona no utilice (por ejemplo, *qBittorrent* o *Plex*), permitiendo activarlas, ocultarlas (`👁️`) o reordenarlas (`↑` / `↓`) en un clic.

---

## Características principales

### 1. Superficie de Macros, Faders y Rueda Física (*Jog Dial*)
- **Rejillas ilimitadas y subcarpetas anidadas** con atajos de teclado, macros multipaso (con retardos y texto Unicode), ejecución de *Atajos de macOS*, scripts Shell/AppleScript, apertura de apps/URLs y **Webhooks HTTP** (Home Assistant, OBS, domótica).
- **Faders continuos deslizables al tacto** para volumen maestro (`CoreAudio`), ganancia de micrófono, brillo por software de pantallas y barra de progreso musical (Spotify / Apple Music), acompañados de botones `+` / `−`.
- **5 paquetes de sonido mecánico sintetizados en vivo** (Web Audio API): *Mecánico Thock*, *Switch Clicky*, *Relé Analógico*, *Beep Retro* y *Silencio*.
- **Dial Rotatorio (*Jog Dial*)** táctil para tamaño de pincel (`[` / `]`), zoom, volumen, avance fotograma a fotograma y scroll.
- **Auto-Perfil por Aplicación (`< 15 ms`)**: cambia automáticamente la página activa en tu tablet según la aplicación que tengas en primer plano en el Mac (bloqueable con el botón `AUTO` / `FIJO`).

### 2. Monitor Interactivo en Vivo + Trackpad desde el Sofá
- **Captura de pantalla en directo (`ScreenCaptureKit`)** compatible con múltiples monitores (`MONITOR 1/2 ↻`), cursor real, modo pantalla completa y zoom `1×` / `2×` / `3×` pensado para pantallas de móvil.
- **Control táctil directo sobre la imagen del Mac**: modos *Clic / Doble clic / Clic derecho*, *Arrastrar ventanas* y *Scroll*.
- **Trackpad Multitáctil dedicado + Teclado remoto** para escribir en el Mac desde el sofá, junto con **Historial de Portapapeles en vivo** para pegar textos recientes con un toque.
- **Gestor de Ventanas Nativo**: ajusta la ventana activa a mitades, cuartos, centrado al 75 %, maximizado o envíala al siguiente monitor usando la API nativa de Accesibilidad.

### 3. Discos, Tacto Drop y Buscador Spotlight Remoto
- **Telemetría real de discos (`POSIX statfs`)**: muestra la capacidad y el espacio libre exactos de `Macintosh HD` y de unidades externas (APFS, ExFAT / `fskit`, EXT, Time Machine) con botón de **expulsión segura (`⏏`)**.
- **Tacto Drop bidireccional**: envía archivos desde el móvil/tablet al Mac (archivos `.torrent` directos a la cola de descargas, fotos a tu editor o cualquier fichero a `~/Downloads/TactoDrop`) y descarga al móvil el archivo seleccionado en Finder o una captura instantánea del Mac.
- **Spotlight Remoto (`mdfind`)**: busca películas, carpetas, apps o documentos de tu Mac desde el móvil para abrirlos en el ordenador o descargarlos a tu dispositivo.

### 4. Módulos Multimedia Opcionales (qBittorrent + Plex + Modo Cine)
- **qBittorrent Web API v2**: velocímetro de bajada/subida en vivo, lista de torrents con progreso y pausado individual, *Modo Tortuga*, envío de enlaces Magnet y **auto-configurador en 1 clic** (compatible con qBittorrent v4 y v5 `PBKDF2-SHA512` sin tener que editar archivos `.ini` ni abrir preferencias manualmente).
- **Plex Media Server**: autodetección local de `PlexOnlineToken`, visor de reproducciones activas (*Direct Play* / *Transcode*), escaneo de bibliotecas en 1 toque, **puente automático `qBittorrent 100 % → Escaneo Plex`**, oscurecedor de 2.º monitor y **Temporizador de Cine (*Sleep Timer* 30/60/90 min)** con atenuación progresiva del volumen antes de pausar y apagar pantallas.

### 5. Diseño Adaptativo Móvil (Vertical ↔ Horizontal) y Acceso Remoto (Tailscale)
- **Modo Vertical y Horizontal automático**: en tablets muestra el lienzo completo; en móviles en vertical reorganiza botones y widgets en 2 columnas desplazables, y al girar el móvil en horizontal compacta las barras con botón `HUD` para aprovechar toda la pantalla.
- **Reloj de Escritorio *StandBy***: cuando el Mac entra en inactividad, la tablet pasa automáticamente a un reloj ambiental OLED de bajo brillo y despierta al instante al tocarla o mover el ratón.
- **Control fuera de casa por 4G/5G con Tailscale**: detecta automáticamente la interfaz privada `100.x.y.z` y MagicDNS de Tailscale, ofreciendo un conmutador **🏠 Wi-Fi Casa / 🌐 Fuera (Tailscale)** con su propio código QR sin abrir ningún puerto en tu router.

### 6. 10 Temas Visuales Originales + Constructor a Medida
Incluye 10 estilos completos desbloqueados de serie (**Obsidiana**, **Terracota**, **Neón K**, **Telemetría**, **Atelier**, **Fósforo**, **Tablero Mecánico**, **Válvula**, **Horizonte** y **Analógico 80**) más un **Constructor de Tema Propio** (colores hex, radio de esquinas, separación, grosor de borde, sombras, fuente y logotipo personalizado).

### 7. Actualizador Integrado desde GitHub en 1 Clic
- **Comprobación automática de nuevas versiones (`Releases`)**: Tacto consulta `ac8638/Tacto-mac` al iniciar y muestra un aviso verde en la barra de menús y en **Tacto Studio → 04 · Pro y Vincular** cuando hay una nueva versión publicada.
- **Dos modos de actualización en 1 clic**:
  1. **Actualizar desde Release oficial**: descarga `Tacto-macOS.zip`, limpia la cuarentena de Gatekeeper, sustituye `Tacto.app` y reinicia la aplicación automáticamente (sin necesitar compilador).
  2. **Actualizar desde rama `main`**: descarga los últimos cambios subidos al código fuente en GitHub, los compila localmente en modo Release (`arm64`) e instala la mejora al instante.

---

## Arquitectura

```mermaid
flowchart LR
    subgraph Cliente["Tablet / Móvil / PC (Navegador Web)"]
        UI["Interfaz Táctil Adaptativa\n(HTML5 + CSS3 + ES5 JS)"]
    end

    subgraph Mac["Tacto.app en macOS (Swift Nativo · Cero Dependencias)"]
        SRV["PadWebServer\nHTTP + RFC 6455 WebSocket\n(:7341 + :7342 · PIN Auth)"]
        STORE["AppStateStore\nPerfiles, Temas, QR y Auto-Switch"]
        ENG["MacSystemEngine\nCoreAudio · CGEvent · AXUIElement\nScreenCaptureKit · statfs · Spotlight"]
    end

    subgraph LocalApps["Integraciones Locales Opcionales"]
        QB["qBittorrent Web API\n(127.0.0.1:8080)"]
        PX["Plex Media Server\n(127.0.0.1:32400)"]
        TS["Tailscale VPN\n(100.x.y.z)"]
    end

    UI <-->|"WebSocket Tiempo Real + JPEG"| SRV
    TS -.->|"Acceso 4G/5G Cifrado"| SRV
    SRV <--> STORE
    SRV <--> ENG
    ENG <--> QB
    ENG <--> PX
```

---

## Instalación en cualquier Mac

Requisitos: **macOS 14.0 o superior** en Mac con **Apple Silicon (`arm64`)**.

### Opción A · Descargar la aplicación lista para usar (Releases)

1. Descarga **`Tacto-macOS.zip`** desde la sección [**Releases**](../../releases) del repositorio y descomprímelo.
2. Arrastra **`Tacto.app`** a tu carpeta **`/Applications`** (*Aplicaciones*).
3. **Primer inicio (aviso importante de macOS Gatekeeper):** al ser una aplicación gratuita de código abierto compilada sin certificado de pago de Apple Developer, macOS bloqueará el primer doble clic diciendo que *"no se puede verificar el desarrollador"*. Para abrirla sin problemas, ejecuta una sola vez en **Terminal**:
   ```bash
   xattr -cr /Applications/Tacto.app
   open /Applications/Tacto.app
   ```
   *(O haz **Clic derecho → Abrir** sobre `Tacto.app` en `/Applications` y confirma en **Ajustes del Sistema → Privacidad y seguridad → Abrir igualmente**).*

### Opción B · Compilar desde el código fuente (15 segundos)

No necesitas instalar Xcode completo; basta con las herramientas de línea de comandos de macOS (`xcode-select --install`):

```bash
git clone https://github.com/ac8638/Tacto-mac.git
cd Tacto-mac
chmod +x build_app.sh
./build_app.sh
cp -R Tacto.app /Applications/Tacto.app
rm -rf Tacto.app
open /Applications/Tacto.app
```

> **Consejo:** Ejecuta siempre Tacto desde `/Applications/Tacto.app` (y borra la copia temporal de la carpeta de compilación como en el comando anterior) para que macOS asocie los permisos a una única ruta limpia.

---

## Guía rápida de vinculación y permisos

### 1. Vincular tu tablet o teléfono
1. Haz clic en el icono de **Tacto** en la barra de menús superior del Mac.
2. Escanea el **código QR** con la cámara de tu tablet o móvil (o escribe la dirección `http://IP-DE-TU-MAC:7341` en cualquier navegador).
3. Introduce el **código PIN de 6 dígitos** que aparece en el Mac. Tu dispositivo quedará vinculado de forma persistente (en Safari/Chrome puedes pulsar *"Añadir a pantalla de inicio"* para abrirlo a pantalla completa como una app nativa).

### 2. Permisos opcionales de macOS (según qué funciones uses)

Tacto funciona desde el primer segundo para **volumen, clima, relojes, discos, Tacto Drop, Spotlight, Plex y qBittorrent** sin pedir ningún permiso especial. Solo dos funciones requieren autorización del sistema en **Ajustes del Sistema → Privacidad y seguridad**:

| Permiso de macOS | ¿Para qué sirve? | Comportamiento si no lo activas |
| :--- | :--- | :--- |
| **Accesibilidad** | Enviar atajos de teclado, usar el **Trackpad remoto** y mover ventanas. | El resto de paneles funcionan con normalidad; la tarjeta del menú te lleva directo al ajuste en 1 clic. |
| **Grabación de pantalla** | Ver el escritorio del Mac en directo en la pestaña **Monitor**. | Tacto **nunca** entra en bucle pidiendo permiso: realiza un único intento al abrir la pestaña *Monitor* y muestra un botón manual *Reintentar captura* para cuando actives el interruptor. |

### 3. ¿Qué ocurre si otra persona instala Tacto y NO usa qBittorrent o Plex?
- **No tiene que configurar ni desinstalar nada:** en el primer arranque, Tacto comprueba si existen `/Applications/qbittorrent.app` y `Plex` en ese Mac. Si no están instalados, **esas páginas quedan ocultas automáticamente** para mostrar una interfaz limpia.
- En cualquier momento, desde **Tacto Studio → barra lateral izquierda**, cualquier usuario puede **ocultar/mostrar (`👁️`)**, **reordenar (`↑` / `↓`)** o **añadir** cualquiera de las **27 librerías incluidas** (VS Code, DaVinci Resolve, Final Cut, Logic Pro, Photoshop, Affinity, Lightroom, Figma, Zoom, Meet, Teams, Slack, Obsidian, etc.).
- Y si esa persona **sí instala qBittorrent** (donde la WebUI viene desactivada de fábrica), no tendrá que editar archivos: basta con tocar **`⚡ ACTIVAR WEBUI (:8080) EN 1 CLIC`** desde el propio panel de Tacto y la app configurará automáticamente `qBittorrent.ini` (tanto en qBittorrent v4 como en v5).

---

## Estructura del código fuente

Todo el proyecto está contenido en Swift puro dentro de `Sources/Tacto/`, sin paquetes externos:

| Archivo | Responsabilidad |
| :--- | :--- |
| `Sources/Tacto/AppMain.swift` | Punto de entrada de la app, icono en barra de menús, ventana *Tacto Studio* y `--self-test` automático. |
| `Sources/Tacto/Models.swift` | Esquema `Codable` retrocompatible de páginas, botones, 22 tipos de widgets, 10 temas + tema propio y telemetría. |
| `Sources/Tacto/AppStateStore.swift` | Estado reactivo, rotación de PIN de 6 dígitos, gestión de tokens vinculados, códigos QR (Wi-Fi / Tailscale) y migraciones. |
| `Sources/Tacto/PadWebServer.swift` | Servidor HTTP/1.1 + WebSocket (`RFC 6455`) con `Network.framework`, doble puerto (`7341`/`7342`), *keep-alive* cada 15 s y limitador anti-fuerza bruta. |
| `Sources/Tacto/MacSystemEngine.swift` | Motor nativo de macOS: `CoreAudio`, `CGEvent`, `AXUIElement`, `ScreenCaptureKit`, `POSIX statfs`, Spotlight, qBittorrent API v2, Plex y Tailscale. |
| `Sources/Tacto/WebClientHTML.swift` | Cliente web SPA embebido en HTML5/CSS3/ES5 (compatible desde iPads antiguos con iOS 9 hasta tablets y móviles actuales). |
| `Sources/Tacto/StudioEditorView.swift` | Editor visual nativo en SwiftUI para personalizar botones, macros, temas, módulos e integraciones en el Mac. |
| `Sources/Tacto/MenuBarPopoverView.swift` | Panel rápido en la barra de menús con QR Wi-Fi / Tailscale, PIN de vinculación, selector de tema e inicio al arrancar sesión. |
| `Sources/Tacto/GitHubUpdater.swift` | Actualizador nativo en 1 clic conectado a GitHub Releases y a la rama `main` con reinicio automático. |
| `Sources/Tacto/LibrariesAndDefaults.swift` | Configuración inicial autoadaptativa y 27 plantillas de atajos listas para importar. |
| `build_app.sh` | Script de compilación Release (`arm64`) y empaquetado del bundle `Tacto.app`. |

---

## Privacidad y seguridad

- **100 % local, sin nube ni telemetría:** Tacto no envía ningún dato a servidores externos (la única consulta HTTP opcional es la previsión meteorológica pública de Open-Meteo si usas el widget de Clima).
- **Datos personales fuera del repositorio:** tu configuración, contraseñas locales y tokens de dispositivos vinculados se guardan exclusivamente en `~/Library/Application Support/Tacto/config.json` en tu Mac.
- **Protección por PIN rotatorio + bloqueo de intentos:** ningún navegador en tu red Wi-Fi puede ver ni pulsar tu panel sin validar antes el PIN temporal de 6 dígitos mostrado en la pantalla del Mac (con bloqueo automático tras intentos fallidos).

---

## Licencia

Distribuido bajo la licencia [MIT](LICENSE).
