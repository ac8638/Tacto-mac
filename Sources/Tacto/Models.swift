import Foundation

// MARK: - Multi-Language & Network Security Scope (v8)

public enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case auto = "auto"
    case es = "es"
    case en = "en"
    case fr = "fr"
    case de = "de"
    case pt = "pt"

    public var id: String { rawValue }

    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? "auto"
        self = AppLanguage(rawValue: raw) ?? .auto
    }

    public var displayName: String {
        switch self {
        case .auto: return "🌐 Auto (Sistema / Web)"
        case .es: return "🇪🇸 Español"
        case .en: return "🇬🇧 English"
        case .fr: return "🇫🇷 Français"
        case .de: return "🇩🇪 Deutsch"
        case .pt: return "🇵🇹 Português"
        }
    }

    public var resolvedCode: String {
        if self != .auto { return rawValue }
        let sys = (Locale.preferredLanguages.first ?? "es").lowercased()
        if sys.hasPrefix("es") { return "es" }
        if sys.hasPrefix("fr") { return "fr" }
        if sys.hasPrefix("de") { return "de" }
        if sys.hasPrefix("pt") { return "pt" }
        if sys.hasPrefix("en") { return "en" }
        return "en"
    }
}

public enum TactoL10n {
    public static func tr(
        _ lang: AppLanguage,
        es: String,
        en: String,
        fr: String? = nil,
        de: String? = nil,
        pt: String? = nil
    ) -> String {
        switch lang.resolvedCode {
        case "es": return es
        case "fr": return fr ?? en
        case "de": return de ?? en
        case "pt": return pt ?? es
        default: return en
        }
    }
}

public enum NetworkSecurityScope: String, Codable, CaseIterable, Identifiable {
    case lanAndTailscale = "lanAndTailscale"
    case lanOnly = "lanOnly"
    case localhostOnly = "localhostOnly"

    public var id: String { rawValue }

    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? "lanAndTailscale"
        self = NetworkSecurityScope(rawValue: raw) ?? .lanAndTailscale
    }

    public var displayName: String {
        switch self {
        case .lanAndTailscale: return "Wi-Fi Local + Tailscale Cifrado (Recomendado)"
        case .lanOnly: return "Solo Red Local Wi-Fi / Ethernet (Bloquear exterior)"
        case .localhostOnly: return "Solo este Mac (127.0.0.1 · Máximo aislamiento)"
        }
    }
}

// MARK: - Themes (10 Original Tacto Hardware Themes + Custom Builder)

public enum ThemeID: String, Codable, CaseIterable, Identifiable {
    case obsidian = "obsidian"
    case terracota = "terracota"
    case neontokyo = "neontokyo"
    case telemetria = "telemetria"
    case atelier = "atelier"
    case fosforo = "fosforo"
    case solari = "solari"
    case valvula = "valvula"
    case horizonte = "horizonte"
    case casete = "casete"
    case cupertino = "cupertino"
    case capsula = "capsula"
    case aluminio = "aluminio"
    case custom = "custom"

    public var id: String { rawValue }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = (try? container.decode(String.self)) ?? "obsidian"
        switch raw {
        case "obsidian", "dots": self = .obsidian
        case "terracota", "paperCut": self = .terracota
        case "neontokyo", "cyberdeck": self = .neontokyo
        case "telemetria", "cockpit": self = .telemetria
        case "atelier", "bauhaus": self = .atelier
        case "fosforo", "terminal": self = .fosforo
        case "solari", "airport": self = .solari
        case "valvula", "nixie": self = .valvula
        case "horizonte", "sunset": self = .horizonte
        case "casete", "retro1984": self = .casete
        case "cupertino", "cupertinoGlass": self = .cupertino
        case "capsula", "capsulaFluida": self = .capsula
        case "aluminio", "aluminioStudio": self = .aluminio
        case "custom": self = .custom
        default: self = .obsidian
        }
    }

    public var displayName: String {
        switch self {
        case .obsidian: return "Obsidiana"
        case .terracota: return "Terracota"
        case .neontokyo: return "Neón K"
        case .telemetria: return "Telemetría"
        case .atelier: return "Atelier"
        case .fosforo: return "Fósforo"
        case .solari: return "Tablero Mecánico"
        case .valvula: return "Válvula"
        case .horizonte: return "Horizonte"
        case .casete: return "Analógico 80"
        case .cupertino: return "Cupertino Cristal"
        case .capsula: return "Cápsula Fluida"
        case .aluminio: return "Aluminio Studio"
        case .custom: return "Tema Propio"
        }
    }

    public var tagline: String {
        switch self {
        case .obsidian: return "Matriz oscura microperforada de estudio con indicadores LED"
        case .terracota: return "Capas táctiles mate en arcilla, arena cálida, salvia y ocre"
        case .neontokyo: return "Chasis biselado a 45° de alto contraste en cian eléctrico y fucsia"
        case .telemetria: return "Instrumentación táctica en grafito oliva, ámbar técnico y franjas"
        case .atelier: return "Geometría editorial de trazos puros en carmín, cobalto y marfil"
        case .fosforo: return "Monitor monocromo de laboratorio con barrido CRT esmeralda"
        case .solari: return "Tarjetas partidas electromecánicas con etiquetas de estación"
        case .valvula: return "Cápsulas incandescentes de cátodo cálido y latón sobre nogal"
        case .horizonte: return "Degradados nocturnos ultravioleta, turquesa y coral oblicuo"
        case .casete: return "Bastidor antracita con pantallas LCD reflectivas y pulsadores"
        case .cupertino: return "Cristal esmerilado estilo Control Center de Apple con píldoras y burbujas"
        case .capsula: return "Botones 100 % circulares, cápsulas estadio y halos modernos sin cuadrados"
        case .aluminio: return "Blanco porcelana, plata anodizada y sombras suaves estilo iPadOS Claro"
        case .custom: return "Tus propios colores, tipografía, bordes, radio, sombras y logo"
        }
    }

    /// Preview hex colors: (bg, keyBg, accent, text)
    public var previewHexColors: (String, String, String, String) {
        switch self {
        case .obsidian: return ("#0F1013", "#1A1C21", "#FF4D2A", "#F4F4F6")
        case .terracota: return ("#ECE2D2", "#F8F2E8", "#D47452", "#2D2722")
        case .neontokyo: return ("#060916", "#0D152A", "#00F0E0", "#E4FAFF")
        case .telemetria: return ("#171A1D", "#22262B", "#FFB000", "#FFE5A3")
        case .atelier: return ("#F1ECE0", "#FFFFFF", "#DF3426", "#141414")
        case .fosforo: return ("#040D06", "#09190D", "#33FF66", "#33FF66")
        case .solari: return ("#15171A", "#23262C", "#FFD000", "#F4F4F6")
        case .valvula: return ("#1C120C", "#2A1B12", "#FF7010", "#FFB770")
        case .horizonte: return ("#211036", "#391A52", "#FF6382", "#FFF0F6")
        case .casete: return ("#D6CEC0", "#E9E2D4", "#5A6A52", "#2A2824")
        case .cupertino: return ("#101B34", "#23365C", "#0A84FF", "#F5F8FF")
        case .capsula: return ("#110F18", "#1E1B2B", "#A78BFA", "#F8FAFC")
        case .aluminio: return ("#EDF1F7", "#FFFFFF", "#007AFF", "#1D1D1F")
        case .custom: return ("#18181B", "#27272A", "#6366F1", "#FAFAFA")
        }
    }
}

public struct CustomThemeSettings: Codable, Equatable {
    public var backgroundColor: String = "#14161A"
    public var backgroundSecondary: String = "#1F2430"
    public var keyBackground: String = "#252A36"
    public var keyBorderColor: String = "#3A4256"
    public var textColor: String = "#F3F4F6"
    public var accentColor: String = "#38BDF8"
    public var fontFamily: String = "system-ui"
    public var cornerRadius: Int = 16
    public var keyGap: Int = 12
    public var borderWidth: Int = 1
    public var shadowIntensity: Double = 0.35
    public var logoDataURL: String = ""
    public var brandTitle: String = ""

    public init() {}
}

public enum TransitionStyle: String, Codable, CaseIterable, Identifiable {
    case slide = "slide"
    case fade = "fade"
    case none = "none"

    public var id: String { rawValue }
    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? "slide"
        self = TransitionStyle(rawValue: raw) ?? .slide
    }
    public var displayName: String {
        switch self {
        case .slide: return "Deslizar"
        case .fade: return "Fundido"
        case .none: return "Instantáneo"
        }
    }
}

// MARK: - Mechanical Switch Sound Packs

public enum SoundPackID: String, Codable, CaseIterable, Identifiable {
    case thock = "thock"
    case clicky = "clicky"
    case analog = "analog"
    case retro = "retro"
    case silent = "silent"

    public var id: String { rawValue }
    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? "thock"
        self = SoundPackID(rawValue: raw) ?? .thock
    }
    public var displayName: String {
        switch self {
        case .thock: return "Mecánico Thock (Profundo)"
        case .clicky: return "Switch Clicky (Táctil)"
        case .analog: return "Relé Analógico Estudio"
        case .retro: return "Beep Retro 1984"
        case .silent: return "Silencio"
        }
    }
}

// MARK: - Window Manager Commands (Magnet / Rectangle Native Engine)

public enum WindowSnapCommand: String, Codable, CaseIterable, Identifiable {
    case leftHalf = "leftHalf"
    case rightHalf = "rightHalf"
    case topHalf = "topHalf"
    case bottomHalf = "bottomHalf"
    case maximize = "maximize"
    case center75 = "center75"
    case topLeft = "topLeft"
    case topRight = "topRight"
    case bottomLeft = "bottomLeft"
    case bottomRight = "bottomRight"
    case nextDisplay = "nextDisplay"

    public var id: String { rawValue }
    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? "leftHalf"
        self = WindowSnapCommand(rawValue: raw) ?? .leftHalf
    }
    public var displayName: String {
        switch self {
        case .leftHalf: return "Mitad Izquierda (50%)"
        case .rightHalf: return "Mitad Derecha (50%)"
        case .topHalf: return "Mitad Superior"
        case .bottomHalf: return "Mitad Inferior"
        case .maximize: return "Maximizar (Pantalla Completa)"
        case .center75: return "Centrar al 75%"
        case .topLeft: return "Cuarto Superior Izquierdo"
        case .topRight: return "Cuarto Superior Derecho"
        case .bottomLeft: return "Cuarto Inferior Izquierdo"
        case .bottomRight: return "Cuarto Inferior Derecho"
        case .nextDisplay: return "Mover al Otro Monitor"
        }
    }
}

// MARK: - qBittorrent & Plex Native Commands

public enum QBitCommand: String, Codable, CaseIterable, Identifiable {
    case toggleAltSpeed = "toggleAltSpeed"
    case pauseAll = "pauseAll"
    case resumeAll = "resumeAll"
    case addClipboardMagnet = "addClipboardMagnet"
    case openWebUI = "openWebUI"

    public var id: String { rawValue }
    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? "toggleAltSpeed"
        self = QBitCommand(rawValue: raw) ?? .toggleAltSpeed
    }
    public var displayName: String {
        switch self {
        case .toggleAltSpeed: return "Modo Tortuga / Límite Vel. (Sí/No)"
        case .pauseAll: return "Pausar Todos los Torrents"
        case .resumeAll: return "Reanudar Todos los Torrents"
        case .addClipboardMagnet: return "Añadir Magnet del Portapapeles"
        case .openWebUI: return "Abrir qBittorrent / WebUI"
        }
    }
}

public enum PlexCommand: String, Codable, CaseIterable, Identifiable {
    case scanAllLibraries = "scanAllLibraries"
    case cinemaMode = "cinemaMode"
    case openPlexApp = "openPlexApp"
    case skipForward30 = "skipForward30"
    case skipBack10 = "skipBack10"
    case toggleSubtitles = "toggleSubtitles"
    case cycleAudioTrack = "cycleAudioTrack"
    case toggleFullscreen = "toggleFullscreen"

    public var id: String { rawValue }
    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? "scanAllLibraries"
        self = PlexCommand(rawValue: raw) ?? .scanAllLibraries
    }
    public var displayName: String {
        switch self {
        case .scanAllLibraries: return "🔄 Escanear Bibliotecas de Plex"
        case .cinemaMode: return "🍿 Modo Cine (Tortuga qBit + Scan + Plex + DND)"
        case .openPlexApp: return "Abrir Plex en el Mac"
        case .skipForward30: return "Saltar +30 segundos (→)"
        case .skipBack10: return "Retroceder −10 segundos (←)"
        case .toggleSubtitles: return "Alternar Subtítulos (S)"
        case .cycleAudioTrack: return "Cambiar Pista de Audio (A)"
        case .toggleFullscreen: return "Pantalla Completa Plex"
        }
    }
}

// MARK: - OBS Studio WebSocket v5, Home Assistant & Live Keycap Telemetry Models (v1.2.0)

public enum OBSCommand: String, Codable, CaseIterable, Identifiable {
    case toggleStream = "toggleStream"
    case toggleRecord = "toggleRecord"
    case toggleRecordPause = "toggleRecordPause"
    case saveReplayBuffer = "saveReplayBuffer"
    case toggleVirtualCam = "toggleVirtualCam"
    case switchScene = "switchScene"
    case toggleSource = "toggleSource"
    case openOBSApp = "openOBSApp"

    public var id: String { rawValue }
    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? "toggleStream"
        switch raw {
        case "saveReplay", "saveReplayBuffer": self = .saveReplayBuffer
        case "setScene", "switchScene": self = .switchScene
        default: self = OBSCommand(rawValue: raw) ?? .toggleStream
        }
    }
    public var displayName: String {
        switch self {
        case .toggleStream: return "🔴 Empezar / Parar Directo (Stream)"
        case .toggleRecord: return "⏺ Empezar / Parar Grabación"
        case .toggleRecordPause: return "⏸ Pausar / Reanudar Grabación"
        case .saveReplayBuffer: return "💾 Guardar Replay Buffer"
        case .toggleVirtualCam: return "📷 Cámara Virtual (Sí/No)"
        case .switchScene: return "🎬 Cambiar a Escena de OBS"
        case .toggleSource: return "👁️ Mostrar / Ocultar Fuente de Escena"
        case .openOBSApp: return "Abrir OBS Studio"
        }
    }
}

public enum HomeAssistantOperation: String, Codable, CaseIterable, Identifiable {
    case toggle = "toggle"
    case turnOn = "turnOn"
    case turnOff = "turnOff"
    case activateScene = "activateScene"

    public var id: String { rawValue }
    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? "toggle"
        self = HomeAssistantOperation(rawValue: raw) ?? .toggle
    }
    public var displayName: String {
        switch self {
        case .toggle: return "💡 Alternar Encendido / Apagado (Toggle)"
        case .turnOn: return "☀️ Encender (con brillo opcional)"
        case .turnOff: return "🌑 Apagar"
        case .activateScene: return "✨ Activar Escena / Script"
        }
    }
}

public enum LiveKeyBadgeMode: String, Codable, CaseIterable, Identifiable {
    case auto = "auto"
    case cpu = "cpu"
    case ram = "ram"
    case cpuRam = "cpuRam"
    case micState = "micState"
    case obsRecStream = "obsRecStream"
    case audioDevice = "audioDevice"
    case trashState = "trashState"
    case vpnTailscale = "vpnTailscale"
    case battery = "battery"
    case none = "none"

    public var id: String { rawValue }
    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? "auto"
        self = LiveKeyBadgeMode(rawValue: raw) ?? .auto
    }
    public var displayName: String {
        switch self {
        case .auto: return "Automático (según acción del botón)"
        case .cpu: return "📊 CPU % en Tiempo Real (alerta si >80%)"
        case .ram: return "🧠 RAM % en Tiempo Real (con barra)"
        case .cpuRam: return "⚡ CPU + RAM en Tiempo Real"
        case .micState: return "🎙️ Estado Micro (Rojo si Silenciado)"
        case .obsRecStream: return "🔴 Estado Grabación / Directo OBS (Parpadeo)"
        case .audioDevice: return "🎧 Salida de Audio / AirPods Activa"
        case .trashState: return "🗑️ Estado y Tamaño de Papelera en Vivo"
        case .vpnTailscale: return "🌐 Estado Red Remota / Tailscale VPN"
        case .battery: return "🔋 Batería del Mac en Vivo"
        case .none: return "Sin indicador dinámico"
        }
    }
}

// MARK: - Actions & Macros

public enum ActionType: String, Codable, CaseIterable, Identifiable {
    case keyboardShortcut = "keyboardShortcut"
    case multiMacro = "multiMacro"
    case typeText = "typeText"
    case mediaControl = "mediaControl"
    case obsControl = "obsControl"
    case homeAssistant = "homeAssistant"
    case windowSnap = "windowSnap"
    case qbitControl = "qbitControl"
    case plexControl = "plexControl"
    case launchApp = "launchApp"
    case runShortcut = "runShortcut"
    case quickNote = "quickNote"
    case midiMessage = "midiMessage"
    case switchAudioOutput = "switchAudioOutput"
    case systemAction = "systemAction"
    case openURL = "openURL"
    case httpWebhook = "httpWebhook"
    case shellOrAppleScript = "shellOrAppleScript"
    case openPage = "openPage"
    case goBack = "goBack"

    public var id: String { rawValue }

    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? "keyboardShortcut"
        self = ActionType(rawValue: raw) ?? .keyboardShortcut
    }

    public var displayName: String {
        switch self {
        case .keyboardShortcut: return "Atajo de Teclado"
        case .multiMacro: return "Macro Multi-Paso"
        case .typeText: return "Escribir Texto / Plantilla"
        case .mediaControl: return "Multimedia y Volumen"
        case .obsControl: return "OBS Studio (Escenas, Fuentes, Directo, REC)"
        case .homeAssistant: return "Home Assistant (Luces, Enchufes y Escenas)"
        case .windowSnap: return "Gestor de Ventanas (Mitades / Maximizar)"
        case .qbitControl: return "qBittorrent (Tortuga, Pausar, Magnet)"
        case .plexControl: return "Plex (Escanear Biblioteca, Modo Cine, Mando)"
        case .launchApp: return "Abrir / Enfocar Aplicación"
        case .runShortcut: return "Atajos de Siri / macOS (Shortcuts.app)"
        case .quickNote: return "Nota Rápida / Dictado (Notas de Apple u Obsidian)"
        case .midiMessage: return "MIDI Virtual Nativo (Nota / Control CC)"
        case .switchAudioOutput: return "Cambiar Salida de Audio / AirPods"
        case .systemAction: return "Acción del Sistema (Captura, Reposo, Foco)"
        case .openURL: return "Abrir Web o Carpeta"
        case .httpWebhook: return "Webhook HTTP Personalizado"
        case .shellOrAppleScript: return "AppleScript / Comando Shell"
        case .openPage: return "Abrir Carpeta / Ir a Página"
        case .goBack: return "Volver a Página Superior"
        }
    }
}

public enum MediaCommand: String, Codable, CaseIterable, Identifiable {
    case playPause = "playPause"
    case nextTrack = "nextTrack"
    case previousTrack = "previousTrack"
    case volumeUp = "volumeUp"
    case volumeDown = "volumeDown"
    case muteOutput = "muteOutput"
    case muteMic = "muteMic"
    case brightnessUp = "brightnessUp"
    case brightnessDown = "brightnessDown"

    public var id: String { rawValue }
    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? "playPause"
        self = MediaCommand(rawValue: raw) ?? .playPause
    }
    public var displayName: String {
        switch self {
        case .playPause: return "Reproducir / Pausa"
        case .nextTrack: return "Siguiente Canción"
        case .previousTrack: return "Canción Anterior"
        case .volumeUp: return "Subir Volumen"
        case .volumeDown: return "Bajar Volumen"
        case .muteOutput: return "Silenciar Altavoz"
        case .muteMic: return "Silenciar Micrófono"
        case .brightnessUp: return "Subir Brillo"
        case .brightnessDown: return "Bajar Brillo"
        }
    }
}

public enum SystemCommand: String, Codable, CaseIterable, Identifiable {
    case screenshotInteractive = "screenshotInteractive"
    case screenshotFullscreen = "screenshotFullscreen"
    case screenshotClipboard = "screenshotClipboard"
    case keepMacAwake = "keepMacAwake"
    case displaySleep = "displaySleep"
    case toggleSecondMonitorBlackout = "toggleSecondMonitorBlackout"
    case cycleSleepTimer = "cycleSleepTimer"
    case toggleAutoPlexScan = "toggleAutoPlexScan"
    case toggleSleepOnDownloadsDone = "toggleSleepOnDownloadsDone"
    case lockScreen = "lockScreen"
    case missionControl = "missionControl"
    case showDesktop = "showDesktop"
    case toggleDarkMode = "toggleDarkMode"
    case toggleFocusDND = "toggleFocusDND"
    case toggleDesktopIcons = "toggleDesktopIcons"
    case singleAppFocusMode = "singleAppFocusMode"
    case ejectAllExternalDisks = "ejectAllExternalDisks"
    case emptyTrash = "emptyTrash"

    public var id: String { rawValue }
    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? "screenshotInteractive"
        self = SystemCommand(rawValue: raw) ?? .screenshotInteractive
    }
    public var displayName: String {
        switch self {
        case .screenshotInteractive: return "Captura de selección"
        case .screenshotFullscreen: return "Captura pantalla completa"
        case .screenshotClipboard: return "Captura al portapapeles"
        case .keepMacAwake: return "Mantener Mac despierto (Caffeinate Sí/No)"
        case .displaySleep: return "Apagar pantallas ahora"
        case .toggleSecondMonitorBlackout: return "🕶️ Oscurecer 2º Monitor (Cine Sí/No)"
        case .cycleSleepTimer: return "😴 Temporizador de Cine (Off / 30 / 60 / 90m)"
        case .toggleAutoPlexScan: return "🔄 Auto-Escanear Plex al acabar Torrent (Sí/No)"
        case .toggleSleepOnDownloadsDone: return "💤 Dormir Pantallas al acabar Torrents (Sí/No)"
        case .lockScreen: return "Bloquear pantalla"
        case .missionControl: return "Mission Control"
        case .showDesktop: return "Mostrar Escritorio"
        case .toggleDarkMode: return "Modo Oscuro (Sí/No)"
        case .toggleFocusDND: return "Concentración / No Molestar (Sí/No)"
        case .toggleDesktopIcons: return "Iconos del Escritorio (Sí/No)"
        case .singleAppFocusMode: return "🎯 Modo Concentración (Ocultar demás apps)"
        case .ejectAllExternalDisks: return "⏏ Expulsar Todos los Discos Externos"
        case .emptyTrash: return "🗑️ Finder: Vaciar Papelera"
        }
    }
}

public struct MacroStep: Codable, Equatable, Identifiable {
    public var id: UUID = UUID()
    public var stepType: String = "key"
    public var key: String = ""
    public var modifiers: [String] = []
    public var text: String = ""
    public var delayMs: Int = 150

    public init(id: UUID = UUID(), stepType: String = "key", key: String = "", modifiers: [String] = [], text: String = "", delayMs: Int = 150) {
        self.id = id
        self.stepType = stepType
        self.key = key
        self.modifiers = modifiers
        self.text = text
        self.delayMs = delayMs
    }
}

public struct PadAction: Codable, Equatable {
    public var type: ActionType
    public var key: String = ""
    public var modifiers: [String] = []
    public var text: String = ""
    public var mediaCommand: MediaCommand = .playPause
    public var systemCommand: SystemCommand = .screenshotInteractive
    public var appPath: String = ""
    public var appName: String = ""
    public var targetAppPath: String = ""
    public var shortcutName: String = ""
    public var audioDeviceName: String = ""
    public var urlOrPath: String = ""
    public var preferredBrowser: String = ""
    public var scriptKind: String = "applescript"
    public var scriptSource: String = ""
    public var targetPageId: UUID? = nil
    public var macroSteps: [MacroStep] = []

    // Pro Feature: Botón Sí/No (Stateful Latching Toggle Button)
    public var isToggleButton: Bool = false
    public var toggleStateOn: Bool = false
    public var toggleOnLabel: String = "ACTIVO"
    public var toggleOffLabel: String = "APAGADO"
    public var offKey: String = ""
    public var offModifiers: [String] = []
    public var offShortcutName: String = ""

    // v5/v6 Optional-backed fields for 100% backwards-compatible JSON decoding
    private var _windowSnap: WindowSnapCommand? = nil
    private var _qbitCmd: QBitCommand? = nil
    private var _plexCmd: PlexCommand? = nil
    private var _webhookURL: String? = nil
    private var _webhookMethod: String? = nil
    private var _webhookHeadersJSON: String? = nil
    private var _webhookBody: String? = nil

    public var windowSnapCommand: WindowSnapCommand {
        get { _windowSnap ?? .leftHalf }
        set { _windowSnap = newValue }
    }
    public var qbitCommand: QBitCommand {
        get { _qbitCmd ?? .toggleAltSpeed }
        set { _qbitCmd = newValue }
    }
    public var plexCommand: PlexCommand {
        get { _plexCmd ?? .scanAllLibraries }
        set { _plexCmd = newValue }
    }
    public var webhookURL: String {
        get { _webhookURL ?? "" }
        set { _webhookURL = newValue }
    }
    public var webhookMethod: String {
        get { _webhookMethod ?? "POST" }
        set { _webhookMethod = newValue }
    }
    public var webhookHeadersJSON: String {
        get { _webhookHeadersJSON ?? "" }
        set { _webhookHeadersJSON = newValue }
    }
    public var webhookBody: String {
        get { _webhookBody ?? "" }
        set { _webhookBody = newValue }
    }

    // v1.2.0 Optional-backed OBS Studio, Home Assistant & Siri Shortcut Input fields
    private var _obsCommand: OBSCommand? = nil
    private var _obsSceneName: String? = nil
    private var _obsSourceName: String? = nil
    private var _haEntityId: String? = nil
    private var _haOperation: HomeAssistantOperation? = nil
    private var _haBrightnessPct: Int? = nil
    private var _shortcutInput: String? = nil
    private var _noteTarget: String? = nil
    private var _midiKind: String? = nil
    private var _midiChannel: Int? = nil
    private var _midiNumber: Int? = nil
    private var _midiValue: Int? = nil

    public var obsCommand: OBSCommand {
        get { _obsCommand ?? .toggleStream }
        set { _obsCommand = newValue }
    }
    public var obsSceneName: String {
        get { _obsSceneName ?? "" }
        set { _obsSceneName = newValue }
    }
    public var obsSourceName: String {
        get { _obsSourceName ?? "" }
        set { _obsSourceName = newValue }
    }
    public var haEntityId: String {
        get { _haEntityId ?? "" }
        set { _haEntityId = newValue }
    }
    public var haOperation: HomeAssistantOperation {
        get { _haOperation ?? .toggle }
        set { _haOperation = newValue }
    }
    public var haBrightnessPct: Int {
        get { _haBrightnessPct ?? 100 }
        set { _haBrightnessPct = max(1, min(100, newValue)) }
    }
    public var shortcutInput: String {
        get { _shortcutInput ?? "" }
        set { _shortcutInput = newValue }
    }
    public var noteTarget: String {
        get { _noteTarget ?? "appleNotes" }
        set { _noteTarget = newValue }
    }
    public var midiKind: String {
        get { _midiKind ?? "cc" }
        set { _midiKind = newValue }
    }
    public var midiChannel: Int {
        get { max(1, min(16, _midiChannel ?? 1)) }
        set { _midiChannel = max(1, min(16, newValue)) }
    }
    public var midiNumber: Int {
        get { max(0, min(127, _midiNumber ?? 1)) }
        set { _midiNumber = max(0, min(127, newValue)) }
    }
    public var midiValue: Int {
        get { max(0, min(127, _midiValue ?? 127)) }
        set { _midiValue = max(0, min(127, newValue)) }
    }

    public init(type: ActionType = .keyboardShortcut) {
        self.type = type
    }
}

// MARK: - Widgets (All Basic + Pro + Hardware Controller Widgets Unlocked)

public enum WidgetType: String, Codable, CaseIterable, Identifiable {
    case clock = "clock"
    case weather = "weather"
    case nowPlaying = "nowPlaying"
    case mediaHub = "mediaHub"
    case audioMixer = "audioMixer"
    case volume = "volume"
    case monitorDimmer = "monitorDimmer"
    case micLevel = "micLevel"
    case levelMeter = "levelMeter"
    case screenMirror = "screenMirror"
    case obsStudio = "obsStudio"
    case homeAssistant = "homeAssistant"
    case calendarAgenda = "calendarAgenda"
    case macReminders = "macReminders"
    case runningApps = "runningApps"
    case midiFaderBank = "midiFaderBank"
    case qbittorrent = "qbittorrent"
    case plexNowPlaying = "plexNowPlaying"
    case storageDisks = "storageDisks"
    case dropAndSearch = "dropAndSearch"
    case rotaryDial = "rotaryDial"
    case remoteTrackpad = "remoteTrackpad"
    case clipboardHistory = "clipboardHistory"
    case numpad = "numpad"
    case timer = "timer"
    case pomodoro = "pomodoro"
    case worldClock = "worldClock"
    case photoSlideshow = "photoSlideshow"
    case systemStats = "systemStats"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .clock: return "Reloj"
        case .weather: return "Clima y Pronóstico"
        case .nowPlaying: return "Reproductor Compacto"
        case .mediaHub: return "Spotify & YouTube Studio (Control Completo)"
        case .audioMixer: return "Audio & AirPods (Salidas + Volumen por App)"
        case .volume: return "Fader de Volumen Deslizable"
        case .monitorDimmer: return "Brillo de Monitores & Modo Cine 2ª Pantalla"
        case .micLevel: return "Fader de Micro (Abierto/Cerrado)"
        case .levelMeter: return "Medidor de Nivel (VU)"
        case .screenMirror: return "Monitor en Vivo (Pantalla del Mac)"
        case .obsStudio: return "OBS Studio (Escenas, Fuentes, Directo y Grabación)"
        case .homeAssistant: return "Home Assistant (Luces, Enchufes y Escenas)"
        case .calendarAgenda: return "Calendario de macOS (Próximas Citas y Reuniones)"
        case .macReminders: return "Recordatorios de macOS (Checklist Interactivo)"
        case .runningApps: return "Apps Abiertas en el Mac (Conmutador Dinámico)"
        case .midiFaderBank: return "Mesa CoreMIDI Virtual (4 Faders CC + Pads)"
        case .qbittorrent: return "qBittorrent en Vivo (Torrents y Velocidad)"
        case .plexNowPlaying: return "Plex Server en Vivo (Sesiones y Streams)"
        case .storageDisks: return "Discos Duros y Espacio Libre"
        case .dropAndSearch: return "Tacto Drop (.torrent/Fotos) y Buscador Mac"
        case .rotaryDial: return "Rueda Giratoria (Jog Dial)"
        case .remoteTrackpad: return "Trackpad + Teclado Remoto"
        case .clipboardHistory: return "Portapapeles en Vivo"
        case .numpad: return "Teclado Numérico (Numpad)"
        case .timer: return "Temporizador"
        case .pomodoro: return "Pomodoro"
        case .worldClock: return "Husos Horarios"
        case .photoSlideshow: return "Pase de Fotos"
        case .systemStats: return "Estado del Sistema y Baterías"
        }
    }

    public var recommendedSpan: (Int, Int) {
        switch self {
        case .clock: return (2, 1)
        case .weather: return (1, 1)
        case .nowPlaying: return (2, 1)
        case .mediaHub: return (3, 2)
        case .audioMixer: return (2, 2)
        case .volume: return (1, 3)
        case .monitorDimmer: return (2, 1)
        case .micLevel: return (1, 1)
        case .levelMeter: return (2, 1)
        case .screenMirror: return (4, 3)
        case .obsStudio: return (3, 3)
        case .homeAssistant: return (3, 2)
        case .calendarAgenda: return (2, 2)
        case .macReminders: return (2, 2)
        case .runningApps: return (3, 2)
        case .midiFaderBank: return (3, 2)
        case .qbittorrent: return (3, 3)
        case .plexNowPlaying: return (3, 2)
        case .storageDisks: return (3, 2)
        case .dropAndSearch: return (2, 3)
        case .rotaryDial: return (2, 2)
        case .remoteTrackpad: return (3, 3)
        case .clipboardHistory: return (2, 2)
        case .numpad: return (2, 3)
        case .timer: return (2, 1)
        case .pomodoro: return (2, 1)
        case .worldClock: return (2, 2)
        case .photoSlideshow: return (2, 2)
        case .systemStats: return (2, 2)
        }
    }
}

public struct WorldClockEntry: Codable, Equatable, Identifiable {
    public var id: UUID = UUID()
    public var label: String
    public var timeZoneId: String

    public init(id: UUID = UUID(), label: String, timeZoneId: String) {
        self.id = id
        self.label = label
        self.timeZoneId = timeZoneId
    }
}

public struct WidgetConfig: Codable, Equatable {
    public var type: WidgetType
    public var visualStyle: String = "default"
    public var use24Hour: Bool = true
    public var showSeconds: Bool = true
    public var showDate: Bool = true
    public var weatherAutoLocate: Bool = true
    public var weatherCity: String = ""
    public var weatherLatitude: Double = 40.4168
    public var weatherLongitude: Double = -3.7038
    public var useFahrenheit: Bool = false
    public var timerDefaultSeconds: Int = 300
    public var pomodoroWorkMinutes: Int = 25
    public var pomodoroBreakMinutes: Int = 5
    public var worldClocks: [WorldClockEntry] = [
        WorldClockEntry(label: "Madrid", timeZoneId: "Europe/Madrid"),
        WorldClockEntry(label: "New York", timeZoneId: "America/New_York"),
        WorldClockEntry(label: "London", timeZoneId: "Europe/London"),
        WorldClockEntry(label: "Tokyo", timeZoneId: "Asia/Tokyo")
    ]
    public var slideshowIntervalSec: Int = 10
    public var numpadIncludeOperators: Bool = true

    // v5 Optional-backed Rotary Dial & Trackpad fields (backwards-compatible)
    public var dialMode: String? = nil // "brush", "zoom", "volume", "scrub", "scroll", "custom"
    public var dialTargetAppPath: String? = nil
    public var dialLeftKey: String? = nil
    public var dialLeftMods: [String]? = nil
    public var dialRightKey: String? = nil
    public var dialRightMods: [String]? = nil
    public var trackpadSensitivity: Double? = nil
    public var defaultDisplayIndex: Int? = nil

    public var effectiveDefaultDisplay: Int {
        get { max(0, defaultDisplayIndex ?? 0) }
        set { defaultDisplayIndex = max(0, newValue) }
    }

    public var effectiveDialMode: String {
        get { dialMode ?? "brush" }
        set { dialMode = newValue }
    }
    public var effectiveDialTargetApp: String {
        get { dialTargetAppPath ?? "" }
        set { dialTargetAppPath = newValue }
    }
    public var effectiveTrackpadSensitivity: Double {
        get { trackpadSensitivity ?? 1.5 }
        set { trackpadSensitivity = newValue }
    }

    public init(type: WidgetType) {
        self.type = type
    }
}

// MARK: - Grid Items & Pages

public enum PadItemKind: String, Codable {
    case button = "button"
    case widget = "widget"
}

public struct PadItem: Codable, Equatable, Identifiable {
    public var id: UUID = UUID()
    public var col: Int
    public var row: Int
    public var colSpan: Int = 1
    public var rowSpan: Int = 1
    public var kind: PadItemKind
    public var label: String
    public var subtitle: String = ""
    public var icon: String = "⚡"
    public var colorOverride: String = ""
    public var action: PadAction? = nil
    public var holdAction: PadAction? = nil
    public var holdLabel: String? = nil
    public var widget: WidgetConfig? = nil
    public var liveBadgeMode: LiveKeyBadgeMode? = nil

    public var effectiveHoldLabel: String {
        get { holdLabel ?? "" }
        set { holdLabel = newValue.isEmpty ? nil : newValue }
    }

    public var effectiveLiveBadgeMode: LiveKeyBadgeMode {
        get { liveBadgeMode ?? .auto }
        set { liveBadgeMode = (newValue == .auto) ? nil : newValue }
    }

    public init(
        id: UUID = UUID(),
        col: Int,
        row: Int,
        colSpan: Int = 1,
        rowSpan: Int = 1,
        kind: PadItemKind = .button,
        label: String,
        subtitle: String = "",
        icon: String = "⚡",
        colorOverride: String = "",
        action: PadAction? = nil,
        widget: WidgetConfig? = nil
    ) {
        self.id = id
        self.col = col
        self.row = row
        self.colSpan = colSpan
        self.rowSpan = rowSpan
        self.kind = kind
        self.label = label
        self.subtitle = subtitle
        self.icon = icon
        self.colorOverride = colorOverride
        self.action = action
        self.widget = widget
    }
}

public struct PadPage: Codable, Equatable, Identifiable {
    public var id: UUID = UUID()
    public var name: String
    public var icon: String = "🎛️"
    public var parentId: UUID? = nil
    public var columns: Int = 5
    public var rows: Int = 3
    public var themeOverride: ThemeID? = nil
    public var items: [PadItem] = []

    /// Auto-Profile: when this app path is frontmost on the Mac (supports single path or comma-separated paths/names, e.g. "/Applications/OBS.app"),
    /// connected tablets automatically switch to this page!
    public var autoSwitchAppPath: String? = nil
    /// Cross-platform app slug ("obs", "spotify", "browser", "vscode", "resolve", "vlc") so exported .tactoprofile files work seamlessly on Tacto-linux!
    public var crossPlatformAppSlug: String? = nil
    /// Allows hiding/disabling any page (e.g. Plex, OBS or qBittorrent) without deleting its configuration!
    public var isHidden: Bool? = nil

    public var effectiveAutoSwitchAppPath: String {
        get { autoSwitchAppPath ?? "" }
        set { autoSwitchAppPath = newValue.isEmpty ? nil : newValue }
    }
    public var effectiveCrossPlatformSlug: String {
        get {
            if let s = crossPlatformAppSlug, !s.isEmpty { return s }
            return Self.inferCrossPlatformSlug(from: autoSwitchAppPath ?? name)
        }
        set { crossPlatformAppSlug = newValue.isEmpty ? nil : newValue }
    }
    public var effectiveIsHidden: Bool {
        get { isHidden ?? false }
        set { isHidden = newValue ? true : nil }
    }

    public static func inferCrossPlatformSlug(from raw: String) -> String {
        let l = raw.lowercased()
        if l.contains("obs") && !l.contains("obsidian") { return "obs" }
        if l.contains("obsidian") { return "obsidian" }
        if l.contains("spotify") { return "spotify" }
        if l.contains("brave") || l.contains("chrome") || l.contains("chromium") || l.contains("safari") || l.contains("firefox") || l.contains("arc") || l.contains("navegador") || l.contains("browser") { return "browser" }
        if l.contains("final cut") { return "finalcut" }
        if l.contains("resolve") || l.contains("davinci") { return "davinci-resolve" }
        if l.contains("code") || l.contains("vscode") || l.contains("vscodium") { return "vscode" }
        if l.contains("photocraft") || l.contains("photoshop") || l.contains("gimp") || l.contains("krita") || l.contains("affinity") || l.contains("lightroom") || l.contains("photo") { return "photo-editor" }
        if l.contains("qbit") { return "qbittorrent" }
        if l.contains("plex") { return "plex" }
        if l.contains("reuniones") || l.contains("zoom") || l.contains("meet") || l.contains("meetings") { return "meetings" }
        if l.contains("slack") || l.contains("discord") || l.contains("teams") || l.contains("chat") { return "chat" }
        if l.contains("ventana") || l.contains("window") { return "windows" }
        if l.contains("figma") { return "figma" }
        if l.contains("home assistant") || l.contains("domótica") || l.contains("domotica") || l.contains("alexa") { return "homeassistant" }
        return ""
    }

    public init(
        id: UUID = UUID(),
        name: String,
        icon: String = "🎛️",
        parentId: UUID? = nil,
        columns: Int = 5,
        rows: Int = 3,
        themeOverride: ThemeID? = nil,
        autoSwitchAppPath: String? = nil,
        items: [PadItem] = []
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.parentId = parentId
        self.columns = columns
        self.rows = rows
        self.themeOverride = themeOverride
        self.autoSwitchAppPath = autoSwitchAppPath
        self.items = items
    }
}

// MARK: - Pairing & App Config

public struct PairedDevice: Codable, Equatable, Identifiable {
    public var id: UUID = UUID()
    public var name: String
    public var remoteAddress: String
    public var userAgent: String
    public var token: String
    public var pairedAt: Date

    private enum CodingKeys: String, CodingKey {
        case id, name, remoteAddress, userAgent, token, pairedAt
    }

    public init(id: UUID = UUID(), name: String, remoteAddress: String, userAgent: String, token: String, pairedAt: Date = Date()) {
        self.id = id
        self.name = name
        self.remoteAddress = remoteAddress
        self.userAgent = userAgent
        self.token = token
        self.pairedAt = pairedAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        self.name = (try? c.decode(String.self, forKey: .name)) ?? "Tablet"
        self.remoteAddress = (try? c.decode(String.self, forKey: .remoteAddress)) ?? ""
        self.userAgent = (try? c.decode(String.self, forKey: .userAgent)) ?? ""
        self.token = (try? c.decode(String.self, forKey: .token)) ?? ""
        if let d = try? c.decode(Date.self, forKey: .pairedAt) {
            self.pairedAt = d
        } else if let isoStr = try? c.decode(String.self, forKey: .pairedAt),
                  let parsed = ISO8601DateFormatter().date(from: isoStr) {
            self.pairedAt = parsed
        } else {
            self.pairedAt = Date()
        }
    }
}

public struct AppConfig: Codable, Equatable {
    public var schemaVersion: Int? = 7
    public var serverPort: UInt16 = 7341
    public var requirePairingPin: Bool = true
    public var activeTheme: ThemeID = .obsidian
    public var customTheme: CustomThemeSettings = CustomThemeSettings()
    public var transitionStyle: TransitionStyle = .slide
    public var soundFeedbackOnPad: Bool = true
    public var keepAwakeOnPad: Bool = true
    public var photoSlideshowFolder: String = ""
    public var pages: [PadPage] = []
    public var pairedDevices: [PairedDevice] = []

    // v5 Optional-backed Pro Settings (backwards-compatible with saved v4 configs!)
    public var autoSwitchPagesByApp: Bool? = true
    public var standbyEnabled: Bool? = true
    public var standbyTimeoutMinutes: Int? = 10
    public var soundPack: SoundPackID? = .thock

    public var effectiveAutoSwitch: Bool {
        get { autoSwitchPagesByApp ?? true }
        set { autoSwitchPagesByApp = newValue }
    }
    public var effectiveStandbyEnabled: Bool {
        get { standbyEnabled ?? true }
        set { standbyEnabled = newValue }
    }
    public var effectiveStandbyMinutes: Int {
        get { max(1, standbyTimeoutMinutes ?? 10) }
        set { standbyTimeoutMinutes = max(1, newValue) }
    }
    public var effectiveSoundPack: SoundPackID {
        get { soundPack ?? .thock }
        set { soundPack = newValue }
    }

    // v6 qBittorrent & Plex Server Local Integration Settings
    public var qbitURL: String? = nil
    public var qbitUsername: String? = nil
    public var qbitPassword: String? = nil
    public var plexURL: String? = nil
    public var plexToken: String? = nil

    public var effectiveQBitURL: String {
        get {
            let s = (qbitURL ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if s.isEmpty || s.hasSuffix(":5560") {
                return "http://127.0.0.1:8080"
            }
            return s
        }
        set { qbitURL = newValue }
    }
    public var effectiveQBitUsername: String {
        get { qbitUsername ?? "admin" }
        set { qbitUsername = newValue }
    }
    public var effectiveQBitPassword: String {
        get { qbitPassword ?? "" }
        set { qbitPassword = newValue }
    }
    public var effectivePlexURL: String {
        get {
            let s = (plexURL ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return s.isEmpty ? "http://127.0.0.1:32400" : s
        }
        set { plexURL = newValue }
    }
    public var effectivePlexToken: String {
        get { plexToken ?? "" }
        set { plexToken = newValue }
    }

    // v7 Auto-Bridge qBittorrent -> Plex & Optional Module Switches (Portable across any Mac!)
    public var qbitIntegrationEnabled: Bool? = nil
    public var plexIntegrationEnabled: Bool? = nil
    public var autoScanPlexOnTorrentComplete: Bool? = true
    public var sleepDisplaysWhenTorrentsFinish: Bool? = false

    public var effectiveQBitEnabled: Bool {
        get {
            if let explicit = qbitIntegrationEnabled { return explicit }
            return FileManager.default.fileExists(atPath: "/Applications/qbittorrent.app")
        }
        set { qbitIntegrationEnabled = newValue }
    }
    public var effectivePlexEnabled: Bool {
        get {
            if let explicit = plexIntegrationEnabled { return explicit }
            return FileManager.default.fileExists(atPath: "/Applications/Plex Media Server.app")
                || FileManager.default.fileExists(atPath: "/Applications/Plex.app")
        }
        set { plexIntegrationEnabled = newValue }
    }

    public var effectiveAutoScanPlex: Bool {
        get { autoScanPlexOnTorrentComplete ?? true }
        set { autoScanPlexOnTorrentComplete = newValue }
    }
    public var effectiveSleepWhenTorrentsDone: Bool {
        get { sleepDisplaysWhenTorrentsFinish ?? false }
        set { sleepDisplaysWhenTorrentsFinish = newValue }
    }

    // v8 Multi-Language & Security Hardening Settings
    public var language: AppLanguage? = .auto
    public var networkScope: NetworkSecurityScope? = .lanAndTailscale
    public var allowCustomScripts: Bool? = true
    public var allowRemoteFileDownloads: Bool? = true

    public var effectiveLanguage: AppLanguage {
        get { language ?? .auto }
        set { language = newValue }
    }
    public var effectiveNetworkScope: NetworkSecurityScope {
        get { networkScope ?? .lanAndTailscale }
        set { networkScope = newValue }
    }
    public var effectiveAllowCustomScripts: Bool {
        get { allowCustomScripts ?? true }
        set { allowCustomScripts = newValue }
    }
    public var effectiveAllowFileDownloads: Bool {
        get { allowRemoteFileDownloads ?? true }
        set { allowRemoteFileDownloads = newValue }
    }

    // v1.2.0 OBS Studio WebSocket v5, Home Assistant & Screensaver Settings
    public var obsIntegrationEnabled: Bool? = nil
    public var obsHost: String? = nil
    public var obsPort: Int? = nil
    public var obsPassword: String? = nil

    public var haIntegrationEnabled: Bool? = nil
    public var haURL: String? = nil
    public var haToken: String? = nil

    /// Screensaver trigger source: "pad" = when tablet hasn't been touched in X min (default!), "mac" = when Mac HID is idle
    public var standbyTriggerMode: String? = "pad"
    /// Show minimalist translucent Apple OSD HUD capsule on Mac display when executing actions / auto-switching profiles
    public var showMacHUD: Bool? = true

    public var effectiveShowMacHUD: Bool {
        get { showMacHUD ?? true }
        set { showMacHUD = newValue }
    }

    // v1.3.0 Dock Mode, Onboarding, Global Pinned Split-Deck Column & Adaptive Mirror Quality
    public var dockVisibilityMode: String? = "whenStudioOpen" // "whenStudioOpen", "always", "menuBarOnly"
    public var onboardingCompleted: Bool? = nil
    public var pinnedGlobalColumnEnabled: Bool? = false
    public var pinnedGlobalItems: [PadItem]? = nil
    public var mirrorQualityMode: String? = "auto" // "auto", "hd", "mjpeg", "lowData"

    public var effectiveDockMode: String {
        get { dockVisibilityMode ?? "whenStudioOpen" }
        set { dockVisibilityMode = newValue }
    }
    public var effectivePinnedColumnEnabled: Bool {
        get { pinnedGlobalColumnEnabled ?? false }
        set { pinnedGlobalColumnEnabled = newValue }
    }
    public var effectiveMirrorQualityMode: String {
        get { mirrorQualityMode ?? "auto" }
        set { mirrorQualityMode = newValue }
    }
    public var effectivePinnedItems: [PadItem] {
        get {
            if let items = pinnedGlobalItems, !items.isEmpty { return items }
            return Self.defaultPinnedGlobalColumnItems()
        }
        set { pinnedGlobalItems = newValue }
    }

    public static func defaultPinnedGlobalColumnItems() -> [PadItem] {
        var micAct = PadAction(type: .mediaControl)
        micAct.mediaCommand = .muteMic
        let mic = PadItem(col: 0, row: 0, kind: .button, label: "Micro", subtitle: "FIJO", icon: "svg:mic", colorOverride: "#FF3B1F", action: micAct)

        var audAct = PadAction(type: .switchAudioOutput)
        audAct.audioDeviceName = ""
        var aud = PadItem(col: 0, row: 1, kind: .button, label: "Salida", subtitle: "AUDIO", icon: "svg:headphones", colorOverride: "#0A84FF", action: audAct)
        aud.liveBadgeMode = .audioDevice

        var playAct = PadAction(type: .mediaControl)
        playAct.mediaCommand = .playPause
        var holdSp = PadAction(type: .launchApp)
        holdSp.appName = "Spotify"
        holdSp.appPath = "/Applications/Spotify.app"
        var play = PadItem(col: 0, row: 2, kind: .button, label: "Play/Pausa", subtitle: "MEDIA", icon: "svg:play", colorOverride: "#3DDC84", action: playAct)
        play.holdAction = holdSp
        play.holdLabel = "Abrir Spotify"

        return [mic, aud, play]
    }

    public var effectiveOBSEnabled: Bool {
        get {
            if let explicit = obsIntegrationEnabled { return explicit }
            return FileManager.default.fileExists(atPath: "/Applications/OBS.app")
        }
        set { obsIntegrationEnabled = newValue }
    }
    public var effectiveOBSHost: String {
        get {
            let h = (obsHost ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return h.isEmpty ? "127.0.0.1" : h
        }
        set { obsHost = newValue }
    }
    public var effectiveOBSPort: Int {
        get {
            let p = obsPort ?? 4455
            return (1...65535).contains(p) ? p : 4455
        }
        set { obsPort = newValue }
    }
    public var effectiveOBSPassword: String {
        get { obsPassword ?? "" }
        set { obsPassword = newValue }
    }

    public var effectiveHAEnabled: Bool {
        get {
            if let explicit = haIntegrationEnabled { return explicit }
            return !(haURL ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        set { haIntegrationEnabled = newValue }
    }
    public var effectiveHAURL: String {
        get { (haURL ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        set { haURL = newValue }
    }
    public var effectiveHAToken: String {
        get { (haToken ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        set { haToken = newValue }
    }
    public var effectiveStandbyTriggerMode: String {
        get { standbyTriggerMode ?? "pad" }
        set { standbyTriggerMode = newValue }
    }

    /// Returns a clean portable copy stripped of machine-specific tokens/passwords (ready to share or import into Tacto-linux!)
    public func sanitizedForPortableExport(includeSecrets: Bool = false) -> AppConfig {
        var copy = self
        for idx in copy.pages.indices {
            let slug = copy.pages[idx].effectiveCrossPlatformSlug
            if !slug.isEmpty { copy.pages[idx].crossPlatformAppSlug = slug }
        }
        if !includeSecrets {
            copy.pairedDevices = []
            copy.qbitPassword = nil
            copy.plexToken = nil
            copy.obsPassword = nil
            copy.haToken = nil
        }
        return copy
    }

    public init() {}
}

// MARK: - Live Telemetry Broadcast State

public struct AccessoryBattery: Codable, Equatable {
    public var name: String
    public var percent: Int

    public init(name: String, percent: Int) {
        self.name = name
        self.percent = percent
    }
}

public struct ClipboardEntry: Codable, Equatable, Identifiable {
    public var id: String
    public var preview: String
    public var timeLabel: String

    public init(id: String, preview: String, timeLabel: String) {
        self.id = id
        self.preview = preview
        self.timeLabel = timeLabel
    }
}

public struct QBitTorrentItem: Codable, Equatable, Identifiable {
    public var id: String { hash }
    public var hash: String
    public var name: String
    public var progressPct: Int
    public var dlspeedKBps: Double
    public var etaLabel: String
    public var stateLabel: String
    public var isPaused: Bool

    public init(hash: String, name: String, progressPct: Int, dlspeedKBps: Double, etaLabel: String, stateLabel: String, isPaused: Bool) {
        self.hash = hash
        self.name = name
        self.progressPct = progressPct
        self.dlspeedKBps = dlspeedKBps
        self.etaLabel = etaLabel
        self.stateLabel = stateLabel
        self.isPaused = isPaused
    }
}

public struct PlexSessionItem: Codable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var subtitle: String
    public var player: String
    public var state: String
    public var progressPct: Int
    public var qualityLabel: String

    public init(id: String, title: String, subtitle: String, player: String, state: String, progressPct: Int, qualityLabel: String) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.player = player
        self.state = state
        self.progressPct = progressPct
        self.qualityLabel = qualityLabel
    }
}

public struct DiskVolumeItem: Codable, Equatable, Identifiable {
    public var id: String { path }
    public var name: String
    public var path: String
    public var freeLabel: String
    public var totalLabel: String
    public var usedPct: Int
    public var ejectable: Bool

    public init(name: String, path: String, freeLabel: String, totalLabel: String, usedPct: Int, ejectable: Bool) {
        self.name = name
        self.path = path
        self.freeLabel = freeLabel
        self.totalLabel = totalLabel
        self.usedPct = usedPct
        self.ejectable = ejectable
    }
}

public struct LiveSystemState: Codable, Equatable {
    public var outputVolume: Int = 50
    public var outputMuted: Bool = false
    public var currentAudioDevice: String = "Default Output"
    public var audioDevices: [String] = []
    public var inputVolume: Int = 75
    public var inputMuted: Bool = false

    public var nowPlayingTitle: String = "Not Playing"
    public var nowPlayingArtist: String = ""
    public var nowPlayingApp: String = ""
    public var nowPlayingArtworkURL: String = ""
    public var isPlaying: Bool = false
    public var trackPosition: Double = 0
    public var trackDuration: Double = 0

    public var frontmostApp: String = "Finder"
    public var frontmostAppPath: String = ""
    public var macIdleSeconds: Int = 0
    public var clipboardItems: [ClipboardEntry] = []

    public var darkModeEnabled: Bool = true
    public var keepMacAwakeActive: Bool = false
    public var focusModeActive: Bool = false
    public var desktopIconsVisible: Bool = true
    public var micPeakLevel: Int = 0

    public var cpuUsage: Int = 0
    public var memoryUsage: Int = 0
    public var netRxKBps: Double = 0
    public var netTxKBps: Double = 0
    public var macBatteryPercent: Int = 100
    public var macBatteryCharging: Bool = false
    public var accessories: [AccessoryBattery] = []

    public var weatherTemp: Double = 19.0
    public var weatherTempMax: Double = 23.0
    public var weatherTempMin: Double = 12.0
    public var weatherWindKmh: Double = 9.0
    public var weatherHumidity: Int = 48
    public var weatherIconCode: String = "sun"
    public var weatherCondition: String = "Despejado"
    public var weatherCity: String = "Localizando..."
    public var weatherLoaded: Bool = false
    public var photoCount: Int = 0
    public var displayCount: Int = 1
    public var screenCaptureAuthorized: Bool = false
    public var accessibilityTrusted: Bool = false
    public var clientOnLocalLAN: Bool = true

    // Live Spotify & YouTube Dedicated Telemetry
    public var spotifyRunning: Bool = false
    public var spotifyPlaying: Bool = false
    public var spotifyShuffle: Bool = false
    public var spotifyRepeat: Bool = false
    public var spotifyVolume: Int = 80
    public var musicRunning: Bool = false
    public var musicVolume: Int = 80
    public var youtubeActive: Bool = false
    public var youtubeTitle: String = ""
    public var youtubeBrowser: String = ""

    // Live qBittorrent Telemetry
    public var qbitInstalled: Bool = false
    public var qbitOnline: Bool = false
    public var qbitWebUIDisabledInIni: Bool = false
    public var qbitAuthRequired: Bool = false
    public var qbitDlSpeedKBps: Double = 0
    public var qbitUpSpeedKBps: Double = 0
    public var qbitAltSpeedEnabled: Bool = false
    public var qbitActiveCount: Int = 0
    public var qbitTorrents: [QBitTorrentItem] = []

    // Live Plex Media Server Telemetry
    public var plexOnline: Bool = false
    public var plexTokenFound: Bool = false
    public var plexActiveStreams: Int = 0
    public var plexLibraryCount: Int = 0
    public var plexScanning: Bool = false
    public var plexSessions: [PlexSessionItem] = []

    // Live Tailscale Remote Access Telemetry
    public var tailscaleInstalled: Bool = false
    public var tailscaleConnected: Bool = false
    public var tailscaleIP: String = ""
    public var tailscaleDNS: String = ""
    public var tailscalePeerCount: Int = -1

    // v7 Dual-Monitor Dimmer, Storage Disks, Cinema Sleep Timer & Auto-Plex Toast
    public var secondMonitorBlackout: Bool = false
    public var monitorSoftwareBrightness: Int = 100
    public var sleepTimerRemainingSec: Int = 0
    public var mountedDisks: [DiskVolumeItem] = []
    public var latestToastId: String = ""
    public var latestToastMessage: String = ""

    // v1.2.0 / v1.3.1 OBS Studio, Home Assistant, Calendar, Reminders, Running Apps & CoreMIDI Telemetry
    public var appVersion: String = "1.3.1"
    public var runningApps: [RunningMacAppItem] = []
    public var midiReady: Bool = true

    public var obsInstalled: Bool = false
    public var obsConnected: Bool = false
    public var obsAuthFailed: Bool = false
    public var obsStreaming: Bool = false
    public var obsStreamTimecode: String = ""
    public var obsRecording: Bool = false
    public var obsRecordPaused: Bool = false
    public var obsRecordTimecode: String = ""
    public var obsVirtualCam: Bool = false
    public var obsCurrentScene: String = ""
    public var obsPreviewDataURL: String = ""
    public var obsScenes: [String] = []
    public var obsSources: [OBSSourceItem] = []

    public var haConfigured: Bool = false
    public var haOnline: Bool = false
    public var haEntities: [HomeAssistantEntityItem] = []

    public var calendarAuthState: String = "notDetermined" // "authorized", "denied", "notDetermined"
    public var calendarEvents: [CalendarAgendaItem] = []
    public var remindersAuthState: String = "notDetermined"
    public var reminderItems: [MacReminderItem] = []

    public var trashItemCount: Int = 0
    public var trashSizeLabel: String = "Vacía"
    public var obsidianInstalled: Bool = false

    public var serverBuildId: String = ""
    public var serverTimestamp: Double = Date().timeIntervalSince1970

    public init() {}
}

// MARK: - v1.2.0 Telemetry Item Structs & Cross-Platform Portable Profile Envelope

public struct OBSSourceItem: Codable, Equatable, Identifiable {
    public var id: Int { itemId }
    public var itemId: Int
    public var name: String
    public var enabled: Bool

    public init(itemId: Int, name: String, enabled: Bool) {
        self.itemId = itemId
        self.name = name
        self.enabled = enabled
    }
}

public struct HomeAssistantEntityItem: Codable, Equatable, Identifiable {
    public var id: String { entityId }
    public var entityId: String
    public var name: String
    public var domain: String
    public var state: String
    public var isOn: Bool
    public var brightnessPct: Int?

    public init(entityId: String, name: String, domain: String, state: String, isOn: Bool, brightnessPct: Int? = nil) {
        self.entityId = entityId
        self.name = name
        self.domain = domain
        self.state = state
        self.isOn = isOn
        self.brightnessPct = brightnessPct
    }
}

public struct CalendarAgendaItem: Codable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var timeLabel: String
    public var relativeLabel: String
    public var colorHex: String
    public var isNow: Bool
    public var meetingURL: String

    public init(id: String, title: String, timeLabel: String, relativeLabel: String, colorHex: String, isNow: Bool, meetingURL: String = "") {
        self.id = id
        self.title = title
        self.timeLabel = timeLabel
        self.relativeLabel = relativeLabel
        self.colorHex = colorHex
        self.isNow = isNow
        self.meetingURL = meetingURL
    }
}

public struct MacReminderItem: Codable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var dueLabel: String
    public var listName: String
    public var isOverdue: Bool
    public var priority: Int

    public init(id: String, title: String, dueLabel: String, listName: String, isOverdue: Bool, priority: Int = 0) {
        self.id = id
        self.title = title
        self.dueLabel = dueLabel
        self.listName = listName
        self.isOverdue = isOverdue
        self.priority = priority
    }
}

public struct RunningMacAppItem: Codable, Equatable, Identifiable {
    public var id: String { path.isEmpty ? name : path }
    public var name: String
    public var path: String
    public var bundleId: String
    public var isActive: Bool

    public init(name: String, path: String, bundleId: String, isActive: Bool) {
        self.name = name
        self.path = path
        self.bundleId = bundleId
        self.isActive = isActive
    }
}

public struct TactoPortableProfile: Codable {
    public var format: String = "tacto-portable-profile"
    public var formatVersion: Int = 1
    public var sourcePlatform: String = "macos"
    public var appVersion: String = "1.3.1"
    public var exportedAtISO: String
    public var kind: String // "workspace" or "singlePage"
    public var workspace: AppConfig?
    public var singlePage: PadPage?

    public init(kind: String, workspace: AppConfig? = nil, singlePage: PadPage? = nil) {
        let iso = ISO8601DateFormatter()
        self.exportedAtISO = iso.string(from: Date())
        self.kind = kind
        self.workspace = workspace
        self.singlePage = singlePage
    }

    // MARK: - Bidirectional Linux -> macOS Shortcut Conversion (Ctrl -> ⌘, Alt -> ⌥)

    public static func convertLinuxModifiersList(_ mods: inout [String]) -> Int {
        let alreadyHasCmd = mods.contains {
            let l = $0.lowercased()
            return l == "cmd" || l == "command" || l == "⌘"
        }
        var changed = 0
        for i in mods.indices {
            let l = mods[i].lowercased()
            if !alreadyHasCmd && (l == "ctrl" || l == "control" || l == "⌃") {
                mods[i] = "cmd"
                changed += 1
            } else if l == "alt" {
                mods[i] = "opt"
            }
        }
        return changed
    }

    public static func convertLinuxActionToMac(_ act: inout PadAction) -> Int {
        var c = convertLinuxModifiersList(&act.modifiers)
        c += convertLinuxModifiersList(&act.offModifiers)
        for i in act.macroSteps.indices {
            c += convertLinuxModifiersList(&act.macroSteps[i].modifiers)
        }
        return c
    }

    public static func prettifyLinuxSubtitleForMac(_ sub: String) -> String {
        guard sub.contains("CTRL+") || sub.contains("ALT+") || sub.contains("SH+") else {
            return sub
        }
        var s = sub
        s = s.replacingOccurrences(of: "CTRL+SH+ALT+", with: "⌥⇧⌘")
        s = s.replacingOccurrences(of: "CTRL+ALT+", with: "⌥⌘")
        s = s.replacingOccurrences(of: "CTRL+SH+", with: "⇧⌘")
        s = s.replacingOccurrences(of: "SH+ALT+", with: "⌥⇧")
        s = s.replacingOccurrences(of: "CTRL+", with: "⌘")
        s = s.replacingOccurrences(of: "ALT+", with: "⌥")
        s = s.replacingOccurrences(of: "SH+", with: "⇧")
        return s
    }

    public static func convertLinuxPageToMac(_ page: inout PadPage) -> Int {
        if (page.crossPlatformAppSlug ?? "").isEmpty {
            let slug = PadPage.inferCrossPlatformSlug(from: page.autoSwitchAppPath ?? page.name)
            if !slug.isEmpty { page.crossPlatformAppSlug = slug }
        }
        var count = 0
        for i in page.items.indices {
            if var a = page.items[i].action {
                let delta = convertLinuxActionToMac(&a)
                count += delta
                page.items[i].action = a
                if delta > 0 || page.items[i].subtitle.contains("ALT+") {
                    page.items[i].subtitle = prettifyLinuxSubtitleForMac(page.items[i].subtitle)
                }
            }
            if var h = page.items[i].holdAction {
                count += convertLinuxActionToMac(&h)
                page.items[i].holdAction = h
            }
            if var w = page.items[i].widget {
                if var lm = w.dialLeftMods {
                    count += convertLinuxModifiersList(&lm)
                    w.dialLeftMods = lm
                }
                if var rm = w.dialRightMods {
                    count += convertLinuxModifiersList(&rm)
                    w.dialRightMods = rm
                }
                page.items[i].widget = w
            }
        }
        return count
    }

    public static func convertLinuxConfigToMac(_ cfg: inout AppConfig) -> Int {
        var count = 0
        for i in cfg.pages.indices {
            count += convertLinuxPageToMac(&cfg.pages[i])
        }
        if var pinned = cfg.pinnedGlobalItems {
            for i in pinned.indices {
                if var a = pinned[i].action {
                    count += convertLinuxActionToMac(&a)
                    pinned[i].action = a
                }
                if var h = pinned[i].holdAction {
                    count += convertLinuxActionToMac(&h)
                    pinned[i].holdAction = h
                }
            }
            cfg.pinnedGlobalItems = pinned
        }
        return count
    }
}
